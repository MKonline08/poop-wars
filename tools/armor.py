"""Three full armor sets that fit over the bare player: sticks, leather, trash.

make_character.py calls build(g), where g holds its helpers and measurements.
Every part follows the skeleton. Hard parts are rigid, so sticks and plates never bend.
"""
import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import psx

g = mats = None
rng = np.random.default_rng(11)
UP = Vector((0, 0, 1))
TAU = 2 * math.pi


# ------------------------------------------------------------------- textures
def noise(n, falloff, long_y=1.0):
    """Seamless noise, mean 0 and spread 1. long_y above 1 stretches it along y."""
    f = np.fft.fftfreq(n) * n
    r = np.hypot(f[None, :], f[:, None] * long_y)
    r[0, 0] = 1
    spectrum = np.fft.fft2(rng.normal(size=(n, n))) / r ** falloff
    spectrum[0, 0] = 0
    out = np.real(np.fft.ifft2(spectrum))
    return (out - out.mean()) / out.std()


def ramp(v, stops):
    at = [s[0] for s in stops]
    cols = np.array([g.rgb(s[1]) for s in stops])
    return np.dstack([np.interp(v, at, cols[:, c]) for c in range(3)])


def blend(a, b, mask):
    return a * (1 - mask[..., None]) + b * mask[..., None]


def step(v, lo, hi):
    t = np.clip((v - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def surface(name, color, height, bump, rough, metallic=0.0):
    """A material with colour, bumps and roughness stored as pictures, so Godot can use it."""
    m = g.material(name, image=np.clip(color, 0, 1))
    tree, shader = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * bump
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * bump
    normal = np.dstack([-dx, -dy, np.ones_like(dx)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)

    def picture(suffix, pixels):
        n = pixels.shape[0]
        img = bpy.data.images.new(name + suffix, n, n, is_data=True)
        img.pixels.foreach_set(np.dstack([pixels, np.ones((n, n))]).astype(np.float32).ravel())
        img.pack()
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = img
        return node

    nmap = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(picture("_normal", normal * 0.5 + 0.5).outputs["Color"], nmap.inputs["Color"])
    tree.links.new(nmap.outputs["Normal"], shader.inputs["Normal"])
    if np.ndim(rough):
        tree.links.new(picture("_rough", np.repeat(np.clip(rough, 0, 1)[..., None], 3, 2)).outputs["Color"],
                       shader.inputs["Roughness"])
    else:
        shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metallic
    return m


def make_materials(n=512):
    m = {}
    grain, ridge, patch = noise(n, 0.9, 7), noise(n, 1.1, 5), noise(n, 1.7)
    crack = 1 - step(np.abs(ridge), 0.02, 0.22)
    bark = ramp(grain * 0.55 + patch * 0.35, [(-1.6, "3F2A1A"), (-0.4, "71502F"), (0.5, "98724A"), (1.6, "BE9A6C")])
    bark = blend(bark, np.broadcast_to(g.rgb("8F9382"), bark.shape), 0.65 * step(patch, 0.9, 1.7))
    bark = blend(bark, np.broadcast_to(g.rgb("22150C"), bark.shape), 0.85 * crack)
    m["bark"] = surface("bark", bark, 0.5 * grain - 1.7 * crack, 0.85, 0.92)

    yy, xx = np.mgrid[0:128, 0:128] / 127 - 0.5
    rings = np.hypot(xx, yy)
    m["cut"] = g.material("cut_wood", image=ramp(np.sin(rings * 75), [(-1, "B98A55"), (1, "E3C08C")]), rough=0.9)

    def hide(name, stops):
        fine, crease, wear = noise(n, 0.7), noise(n, 1.25), noise(n, 1.9)
        fold = 1 - step(np.abs(crease), 0.0, 0.20)
        color = ramp(0.4 * fine + 0.7 * wear, stops) * (1 - 0.38 * fold[..., None])
        return surface(name, color, 0.35 * fine - 0.9 * fold, 0.55, 0.62 + 0.10 * fold + 0.05 * wear)

    m["green"] = hide("green_leather", [(-2, "2B3F1C"), (0, "4B6B2C"), (1.2, "658640"), (2.4, "8C9A5B")])
    m["brown"] = hide("brown_leather", [(-2, "35200F"), (0, "5E3B1F"), (1.2, "7C5230"), (2.4, "A07A4E")])

    def scrap(name, paint, chipped):
        big, small = noise(n, 1.7), noise(n, 0.8)
        wear = big + 0.28 * small
        color = ramp(small * 0.4 + noise(n, 2.0) * 0.6, paint)
        chips, rust = step(wear, chipped, chipped + 0.12), step(wear, chipped - 0.35, chipped - 0.05)
        steel = ramp(small, [(-2, "6B7076"), (2, "A9AEB3")])
        oxide = ramp(small, [(-2, "5B2A12"), (0, "8C4A20"), (2, "B56A32")])
        color = blend(blend(color, oxide, rust), steel, chips * step(noise(n, 1.5), -0.6, 0.4))
        height = -0.9 * chips + 0.45 * rust * small + 0.9 * noise(n, 2.6)
        return surface(name, color, height, 0.7, 0.42 + 0.45 * rust - 0.40 * chips * 0.5, 0.45)

    m["steel"] = scrap("bare_scrap", [(-2, "6A7077"), (0, "8B9198"), (2, "ADB2B7")], 0.95)

    def weave(name, dark, light):
        i, j = np.mgrid[0:256, 0:256]
        thread = 0.5 + 0.5 * np.where((i // 4 + j // 4) % 2, np.sin(i * math.pi / 4) ** 2, np.sin(j * math.pi / 4) ** 2)
        return surface(name, ramp(thread + 0.18 * noise(256, 1.4), [(0.3, dark), (1.1, light)]), thread, 0.8, 0.95)

    m["grey_cloth"] = weave("grey_cloth", "4A4640", "7C766C")
    # ---- junk
    crinkle = np.abs(noise(n, 1.5)) + 0.5 * np.abs(noise(n, 1.1))
    m["bag"] = surface("bin_bag", ramp(crinkle, [(0, "2B2D31"), (2, "121316")]), 1.1 * crinkle, 0.9, 0.30)
    m["burlap"] = weave("burlap", "6E5535", "B59A6B")
    m["barrel"] = scrap("oil_barrel", [(-2, "1B4680"), (0, "2B67B1"), (2, "4C88C8")], 1.05)
    m["roof"] = scrap("roof_sheet", [(-2, "74706A"), (0, "96938C"), (2, "B4B1AA")], 0.75)
    m["pot"] = scrap("cooking_pot", [(-2, "4A4846"), (-0.4, "85837F"), (2, "B9B7B2")], 2.1)

    row, col = np.mgrid[0:n, 0:n]
    block = ((col + 22 * ((row // 64) % 2)) % 128 > 14) & (row % 64 > 12) & (np.abs(col % 256 - 128) > 8)
    dust = step(noise(n, 1.6), 0.2, 1.8)
    rubber = blend(ramp(noise(n, 0.8), [(-2, "1C1C1D"), (2, "343435")]), np.broadcast_to(g.rgb("8A775A"), (n, n, 3)), 0.45 * dust)
    m["tire"] = surface("tire", rubber * (0.55 + 0.45 * block[..., None]), 2.2 * block + 0.15 * noise(n, 0.8), 0.9, 0.88)

    card = ramp(noise(n, 1.8) + 0.25 * np.sin(col * TAU / 16), [(-2, "8A6538"), (0, "B08A56"), (2, "C9A671")])
    card = blend(card, np.broadcast_to(g.rgb("5D4021"), card.shape), 0.6 * step(noise(n, 1.9), 1.0, 1.4))
    tape = np.abs(row / n - 0.52 - 0.05 * (col / n - 0.5)) < 0.075
    arrows = np.zeros((n, n), bool)
    for x in (0.30, 0.44):
        u, v = np.abs(col / n - x), row / n - 0.66
        arrows |= ((u < 0.016) & (v > 0) & (v < 0.12)) | ((v >= 0.10) & (v < 0.18) & (u < (0.18 - v) * 0.62))
    card = blend(card, np.broadcast_to(g.rgb("33251A"), card.shape), 0.85 * arrows)
    card = blend(card, ramp(noise(n, 1.0), [(-2, "8E9296"), (2, "C2C6C9")]), 1.0 * tape)
    m["cardboard"] = surface("cardboard", card, 0.5 * np.sin(col * TAU / 16) * ~tape + 1.2 * tape, 0.6, 0.92 - 0.45 * tape)

    def can(name, label, stripe):
        i, j = np.mgrid[0:256, 0:256] / 256
        ends = (i < 0.10) | (i > 0.90)
        tin = ramp(noise(256, 1.0), [(-2, "7C8085"), (2, "C0C4C8")])
        art = np.broadcast_to(g.rgb(label), tin.shape) * (1 + 0.06 * noise(256, 1.4)[..., None])
        spots = np.hypot((j * 3 % 1 - 0.5) / 3 * 1.6, i - 0.52) < 0.14
        art = blend(art, np.broadcast_to(g.rgb(stripe), tin.shape), 1.0 * (spots | (np.abs(i - 0.22) < 0.035) | (np.abs(i - 0.82) < 0.02)))
        worn = step(noise(256, 1.6), 1.1, 1.3)
        art = blend(art, ramp(noise(256, 0.9), [(-2, "6B3316"), (2, "A8622F")]), worn)
        return surface(name, blend(art, tin, 1.0 * ends), 0.3 * noise(256, 1.2), 0.4, 0.38 + 0.4 * worn * ~ends, 0.35)
    m["can_red"] = can("can_red", "B3261E", "F0E4C8")
    m["can_yellow"] = can("can_yellow", "E0A21B", "8E1F1A")
    m["can_green"] = can("can_green", "2F7D46", "F2E7B8")

    i, j = np.mgrid[0:128, 0:512]
    paint = np.broadcast_to(g.rgb("E3B52A"), (128, 512, 3)) * (1 + 0.05 * rng.normal(size=(128, 512, 1)))
    letters = {"T": "111010010010010", "R": "110101110101101", "4": "101101111001001", "S": "111100111001111", "H": "101101111101101"}
    ink = (i < 6) | (i > 121) | (j < 6) | (j > 505)
    for k, ch in enumerate("TR4SH"):
        for cell, on in enumerate(letters[ch]):
            if on == "1":
                y, x = 104 - 17 * (cell // 3), 40 + 92 * k + 21 * (cell % 3)
                ink[y - 17:y, x:x + 21] = True
    paint = blend(paint, np.broadcast_to(g.rgb("1D1B18"), paint.shape), 1.0 * ink)
    m["number"] = g.material("number_plate", image=np.clip(np.repeat(paint, 4, 0), 0, 1), rough=0.5)

    yy, xx = np.mgrid[0:256, 0:256] / 255 - 0.5
    ring = np.hypot(xx, yy)
    white = ((np.abs(xx) < 0.075) & (np.abs(yy) < 0.32)) | (ring > 0.44)
    face = blend(np.broadcast_to(g.rgb("C2241D"), (256, 256, 3)), np.broadcast_to(g.rgb("EDEAE2"), (256, 256, 3)), 1.0 * white)
    face = blend(face, np.broadcast_to(g.rgb("7A3E1C"), face.shape), 0.9 * step(noise(256, 1.6), 1.2, 1.5))
    m["sign"] = g.material("road_sign", image=face, rough=0.45)
    m["cap_red"] = g.material("cap_red", "B5231C", rough=0.4)
    m["cap_yellow"] = g.material("cap_yellow", "E2B021", rough=0.4)
    return m


# -------------------------------------------------------- measuring the body
class Limb:
    """A body part seen as a tube: t runs along it, a goes around it."""

    def __init__(self, centre, direction, along, limit, tree, inward=False):
        self.centre, self.direction, self.along = centre, direction, along
        self.limit, self.tree, self.inward = limit, tree, inward

    def reach(self, t, a):
        c, d = self.centre(t), self.direction(a)
        if self.inward:
            hit = self.tree.ray_cast(c + d * 0.45, -d, 0.45)
            return 0.45 - hit[3] if hit[0] else None
        hit = self.tree.ray_cast(c, d, self.limit)
        return hit[3] if hit[0] else None

    def grid(self, ts, angles, closed=False, blur=4):
        r = np.array([[self.reach(t, a) or np.nan for a in angles] for t in ts], dtype=float)
        good = ~np.isnan(r)
        if not good.any():
            raise ValueError("no body found")
        for row in range(len(ts)):
            ok = np.flatnonzero(good[row])
            r[row] = np.interp(np.arange(len(angles)), ok, r[row, ok]) if len(ok) else np.nanmean(r[good])
        soft = r.copy()
        for _ in range(blur):
            p = np.pad(soft, ((1, 1), (0, 0)), "edge")
            p = np.concatenate([p[:, -1:], p, p[:, :1]], 1) if closed else np.pad(p, ((0, 0), (1, 1)), "edge")
            soft = (p[1:-1, 1:-1] * 2 + p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 6
        return np.maximum(r, soft)

    def point(self, t, a, r):
        return self.centre(t) + self.direction(a) * r


def between(points, t):
    """Follows a chain of (t, Vector) stops."""
    points = sorted(points, key=lambda p: p[0])
    if t <= points[0][0]:
        return points[0][1]
    for (t0, p0), (t1, p1) in zip(points, points[1:]):
        if t <= t1:
            return p0.lerp(p1, (t - t0) / (t1 - t0))
    return points[-1][1]


def make_limbs():
    h, tree = g.new_heads, g.skin_tree
    limbs = {"torso": Limb(lambda z: Vector((0, g.axis_y, z)), lambda a: Vector((math.sin(a), -math.cos(a), 0)),
                           UP, 0.225, tree)}
    for side, s in (("l", 1), ("r", -1)):
        leg = [(h[b + side].z, h[b + side]) for b in ("thigh_", "calf_", "foot_")]
        limbs["leg_" + side] = Limb(
            lambda z, leg=leg: Vector((*between(leg, z).xy, z)),
            lambda a, s=s: Vector((s * math.sin(a), -math.cos(a), 0)), UP, 0.15, tree)
        arm = [(abs(h[b + side].x), h[b + side]) for b in ("upperarm_", "lowerarm_", "hand_")]
        limbs["arm_" + side] = Limb(
            lambda x, arm=arm, s=s: Vector((s * x, *between(arm, x).yz)),
            lambda a: Vector((0, -math.sin(a), math.cos(a))), Vector((s, 0, 0)), 0.10, tree)
    verts, polys = [], []
    for o in (g.body, g.meshes["Hair"]):
        off = len(verts)
        verts += [v.co.copy() for v in o.data.vertices]
        on_head = [o is not g.body or sum(w for b, w in g.body_w[v.index] if b == "Head") > 0.6 for v in o.data.vertices]
        polys += [[i + off for i in p.vertices] for p in o.data.polygons if all(on_head[i] for i in p.vertices)]
    head_tree = BVHTree.FromPolygons(verts, polys)
    hair = [v.co for v in g.meshes["Hair"].data.vertices]
    mid_y = (min(v.y for v in hair) + max(v.y for v in hair)) / 2
    brow = max(v.co.z for v in g.meshes["Eyebrows"].data.vertices)
    top = max(v.z for v in hair)
    limbs["head"] = Limb(lambda z: Vector((0, mid_y, z)), lambda a: Vector((math.sin(a), -math.cos(a), 0)),
                         UP, 0.3, head_tree, inward=True)
    return limbs, head_tree, Vector((0, mid_y, brow)), top


# ------------------------------------------------------------ building pieces
class Pile:
    """Collects many small pieces into one mesh."""

    def __init__(self, name, mats):
        self.name, self.mats = name, mats
        self.v, self.f, self.uv, self.w, self.m = [], [], [], [], []

    def add(self, verts, faces, uvs, weights, mats=0):
        off = len(self.v)
        self.v += verts
        self.f += [tuple(i + off for i in f) for f in faces]
        self.uv += uvs
        self.w += [weights] * len(verts)
        self.m += mats if isinstance(mats, list) else [mats] * len(faces)

    def done(self):
        return g.skinned(self.name, self.v, self.f, self.w, self.mats, self.uv, self.m)


def rod(pile, pts, radii, weights, sides=8, repeat=4.0, caps=1, side_mat=0):
    """A stick, cord or rail with wrapped texture and cut ends."""
    psx.rod(pts, radii, weights)
    v, f = g.tube(pts, radii, sides)
    n, shift = len(pts), random.random()
    run = np.concatenate([[0], np.cumsum([(Vector(b) - Vector(a)).length for a, b in zip(pts, pts[1:])])]) * repeat
    uvs, mats = [], []
    for i, face in enumerate(f):
        if i < (n - 1) * sides:
            k, s = divmod(i, sides)
            u0, u1 = shift + 0.42 * s / sides, shift + 0.42 * (s + 1) / sides
            uvs += [(u0, shift + run[k]), (u1, shift + run[k]), (u1, shift + run[k + 1]), (u0, shift + run[k + 1])]
            mats.append(side_mat)
        else:
            uvs += [(0.5 + 0.48 * math.cos(TAU * s / sides), 0.5 + 0.48 * math.sin(TAU * s / sides)) for s in range(sides)]
            mats.append(caps)
    pile.add(v, f, uvs, weights, mats)


def cord(pile, path, weights, closed=True, thick=0.0055, pitch=0.034, mat=0, simple=None):
    """Two twisted strands along a path."""
    path = [Vector(p) for p in path]
    if simple or simple is None and sum((b - a).length for a, b in zip(path, path[1:])) > 0.5:
        psx.ribbon(path, thick * 3.4, weights, closed)
    n = len(path)
    seg = [(path[(i + 1) % n] - path[i]).length for i in range(n)]
    turns = max(1, round(sum(seg if closed else seg[:-1]) / pitch))
    for strand in (0, math.pi):
        pts = []
        for i, p in enumerate(path):
            a = path[(i - 1) % n] if closed or i else p
            b = path[(i + 1) % n] if closed or i < n - 1 else p
            d = (b - a).normalized()
            u = d.cross(Vector((0.21, 0.17, 0.96))).normalized()
            w = d.cross(u)
            ang = strand + TAU * turns * i / n
            pts.append(p + (u * math.cos(ang) + w * math.sin(ang)) * thick * 0.62)
        v, f = g.tube(pts, [thick] * n, 5, closed)
        pile.add(v, f, [(0.5, 0.5)] * sum(len(x) for x in f), weights, mat)


def knot(pile, p, weights, size=0.012, mat=0):
    for _ in range(3):
        d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1))).normalized() * size
        with psx.mute():
            rod(pile, [p - d, p + d * 0.2, p + d], [size * 0.55, size * 0.62, size * 0.5], weights, 5, caps=mat, side_mat=mat)


def bundle(pile, ropes, limb, lo, hi, a0, a1, size, weights, cords, gap=0.003, shell=False):
    """Sticks around a limb. With shell, the simple version is one band with the sticks painted on."""
    if not shell:
        return tied_sticks(pile, ropes, limb, lo, hi, a0, a1, size, weights, cords, gap)
    with psx.mute():
        placed = tied_sticks(pile, ropes, limb, lo, hi, a0, a1, size, weights, cords, gap)
    closed = a1 - a0 > TAU - 0.01
    angles, first = [p[0] for p in placed], placed[0]
    if closed:
        placed = placed + [(first[0] + TAU, *first[1:])]
        angles.append(first[0] + TAU)

    def place(v, u):
        a, t = a0 + (a1 - a0) * u, lo + (hi - lo) * v
        return limb.point(t, a, float(np.interp(a, angles, [p[1] * t + p[2] for p in placed])))
    psx.sheet("stick shell", place, weights, closed, 7, 2, lambda v: limb.centre(lo + (hi - lo) * v))
    return placed


def tied_sticks(pile, ropes, limb, lo, hi, a0, a1, size, weights, cords, gap):
    """Straight sticks standing side by side around a limb, tied with cord."""
    placed, a, full = [], a0, a1 - a0 > TAU - 0.01
    lo_of, hi_of = (x if callable(x) else (lambda _, x=x: x) for x in (lo, hi))
    while a < a1 - (0.05 if full else 0):
        radius = random.uniform(*size)
        t0, t1 = lo_of(a) + random.uniform(-1, 1) * 0.35 * size[1], hi_of(a) + random.uniform(-1.3, 1.3) * size[1]
        ts = np.linspace(t0, t1, 5)
        rs = [limb.reach(t, a) for t in ts]
        known = [(t, r) for t, r in zip(ts, rs) if r]
        if len(known) < 2:
            a += 0.12
            continue
        kt, kr = np.array(known).T
        slope, base = np.polyfit(kt, kr, 1)
        base += max(kr - (slope * kt + base)) * 0.9 + gap + radius
        side = limb.direction(a + math.pi / 2)
        lean = random.uniform(-0.35, 0.35) * radius
        pts = [limb.point(t, a, slope * t + base) + side * lean * (2 * k / 4 - 1) for k, t in enumerate(ts)]
        rad = [radius * random.uniform(0.90, 1.10) for _ in ts]
        rad[-1] *= 0.86
        rod(pile, pts, rad, weights)
        if random.random() < 0.22:
            k = random.choice((1, 2, 3))
            out = (limb.direction(a) + limb.along * 0.9 + side * random.uniform(-0.5, 0.5)).normalized()
            rod(pile, [pts[k], pts[k] + out * radius * 2.6], [radius * 0.48, radius * 0.36], weights, 6)
        placed.append((a, slope, base + radius))
        a += (2 * radius + 0.0015) / max(slope * ts.mean() + base, 0.02)
    angles = np.array([p[0] for p in placed])
    for t in cords:
        path = []
        for i in range(72):
            a = a0 + TAU * i / 72
            if full:
                r = np.interp(a, np.append(angles, angles[0] + TAU), [p[1] * t + p[2] for p in placed + placed[:1]])
            elif a <= angles[-1]:
                r = np.interp(a, angles, [p[1] * t + p[2] for p in placed])
            else:
                r = (limb.reach(t, a) or 0.05) + 0.006
            path.append(r)
        path = np.array(path)
        path = np.maximum(path, (np.roll(path, 1) + path + np.roll(path, -1)) / 3) + 0.004
        pts = [limb.point(t + 0.002 * math.sin(3 * TAU * i / 72), a0 + TAU * i / 72, r) for i, r in enumerate(path)]
        cord(ropes, pts, weights)
        knot(ropes, pts[int(np.argmin([abs(math.remainder(a0 + TAU * i / 72 - 0.5, TAU)) for i in range(72)]))]
             + limb.direction(0.5) * 0.006, weights)
    return placed


def finish_plate(obj, thick, soft=0.0025, segments=2):
    mod = obj.modifiers.new("thickness", "SOLIDIFY")
    mod.thickness, mod.offset = thick, 1
    if soft:
        mod = obj.modifiers.new("edge", "BEVEL")
        mod.width, mod.segments, mod.limit_method, mod.angle_limit = soft, segments, "ANGLE", math.radians(50)
    arm = obj.modifiers["Armature"]
    obj.modifiers.move(list(obj.modifiers).index(arm), len(obj.modifiers) - 1)
    return obj


def plate(name, limb, t0, t1, a0, a1, weights, mat, gap=0.006, thick=0.005, bulge=0.0, corner=0.0,
          flare0=0.0, flare1=0.0, nt=7, na=15, scale=3.5, blur=5, soft=0.0025, wave=None, fit=False):
    """A curved plate, or a closed band when it goes all the way round. Returns it and a surface function."""
    closed = a1 - a0 > TAU - 0.01
    angles = [a0 + (a1 - a0) * i / (na if closed else na - 1) for i in range(na)]
    ts = [t0 + (t1 - t0) * k / (nt - 1) for k in range(nt)]
    r = limb.grid(ts, angles, closed, blur)

    def place(v, u, lift=0.0):
        k, i = v * (nt - 1), u * (na if closed else na - 1)
        k0, i0 = min(int(k), nt - 2), min(int(i), na - (1 if closed else 2))
        i1, fk, fi = (i0 + 1) % na, k - k0, i - i0
        rad = ((r[k0, i0] * (1 - fi) + r[k0, i1] * fi) * (1 - fk) + (r[k0 + 1, i0] * (1 - fi) + r[k0 + 1, i1] * fi) * fk)
        x = 0 if closed else 2 * u - 1
        squeeze = corner * abs(x) ** 4
        t = t0 + squeeze + (t1 - t0 - 2 * squeeze) * v
        rad += gap + lift + bulge * (1 - x * x) * (1 - (2 * v - 1) ** 2) + flare0 * (1 - v) ** 3 + flare1 * v ** 3
        if wave and not lift == thick + 1e-6:
            rad += wave(v, u)
        return limb.point(t, a0 + (a1 - a0) * u, rad)

    verts, faces, uvs = [], [], []
    mean, shift = float(r.mean()) + gap, (random.random(), random.random())
    for k in range(nt):
        for i in range(na):
            verts.append(place(k / (nt - 1), i / (na if closed else na - 1)))
    # keep the outside facing out whichever way this limb runs
    flip = limb.direction(0).cross(limb.direction(math.pi / 2)).dot(limb.along) < 0
    for k in range(nt - 1):
        for i in range(na if closed else na - 1):
            j = (i + 1) % na
            quad = [(k, i, i), (k, j, i + 1), (k + 1, j, i + 1), (k + 1, i, i)]
            if flip:
                quad.reverse()
            faces.append(tuple(q[0] * na + q[1] for q in quad))
            if fit:  # one whole picture stretched over the piece
                uvs += [(q[2] / (na if closed else na - 1), q[0] / (nt - 1)) for q in quad]
                continue
            uvs += [(shift[0] + (a1 - a0) * mean * scale * q[2] / na, shift[1] + (t1 - t0) * scale * q[0] / (nt - 1))
                    for q in quad]
    around = (10 if r.mean() > 0.085 else 7) if closed else (6 if a1 - a0 > 2.4 else 5)
    psx.sheet(name, lambda v, u: place(v, u, thick + 1e-6), weights, closed, around, 3 if bulge > 0.01 else 2,
              lambda v: limb.centre(t0 + (t1 - t0) * v), density=3.0 if "number" in name else 1.0)
    obj = g.skinned(name, verts, faces, [weights] * len(verts), [mat], uvs)
    return finish_plate(obj, thick, soft), lambda v, u, lift=0.0: place(v, u, thick + lift)


def rivets(pile, surf, spots, weights, size=0.0065, mat=0):
    for v, u in spots:
        p, out = surf(v, u), surf(v, u, 0.01)
        n = (out - p).normalized()
        with psx.mute():
            rod(pile, [p - n * 0.002, p + n * size * 0.35, p + n * size * 0.75], [size, size * 0.92, size * 0.45],
                weights, 7, caps=mat, side_mat=mat)


def edge_spots(across, down, inset=0.08):
    spots = [(v, u) for u in np.linspace(inset, 1 - inset, across) for v in (inset * 1.3, 1 - inset * 1.3)]
    return spots + [(v, u) for v in np.linspace(inset * 1.3, 1 - inset * 1.3, down + 2)[1:-1] for u in (inset, 1 - inset)]


def garment(name, wanted, gap, mat, trim=None, smooth=12, uv_scale=6.0, thick=0.004, fold=0.0, target=150):
    """Clothing cut from the body's own surface, so it moves exactly with the skin."""
    obj = g.body.copy()
    obj.data = g.body.data.copy()
    obj.name = name
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    tag = bm.verts.layers.int.new("source")
    for v in bm.verts:
        v[tag] = v.index
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not all(wanted(v.index) for v in f.verts)], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for _ in range(smooth):
        moved = {}
        for v in bm.verts:
            near = [e.other_vert(v) for e in v.link_edges if e.is_boundary or not v.is_boundary]
            if near:
                moved[v] = v.co.lerp(sum((n.co for n in near), Vector()) / len(near), 0.55)
        for v, co in moved.items():
            v.co = co
    bm.normal_update()
    for v, n in [(v, v.normal.copy()) for v in bm.verts]:
        v.co += n * (gap + fold * math.sin(v.co.z * 95 + 5 * math.sin(v.co.x * 40)))
    for v in bm.verts:
        near, n, _, _ = g.skin_tree.find_nearest(v.co)
        inside = (v.co - near).dot(n)
        if inside < gap * 0.7:
            v.co += n * (gap * 0.7 - inside)
    parts = [obj]
    if trim:
        todo, pile = {v for v in bm.verts if v.is_boundary}, Pile(name + " trim", [trim])
        weights = []
        while todo:
            loop = [todo.pop()]
            while True:
                step_to = [e.other_vert(loop[-1]) for e in loop[-1].link_edges
                           if e.is_boundary and e.other_vert(loop[-1]) in todo]
                if not step_to:
                    break
                loop.append(step_to[0])
                todo.discard(step_to[0])
            if len(loop) < 12:
                continue
            v, f = g.tube([x.co + x.normal * thick * 0.5 for x in loop], [0.0062] * len(loop), 6, closed=True)
            pile.add(v, f, [(0.1 * k, 0.1 * j) for k in range(len(f)) for j in (0, 1, 1, 0)], None)
            weights += [g.body_w[loop[i // 6][tag]] for i in range(len(v))]
        pile.w = weights
        parts.append(pile.done())
    layer = bm.loops.layers.uv.active
    bm.verts.index_update()
    psx.note(name, [v.co + v.normal * (thick + 0.006) for v in bm.verts], [tuple(v.index for v in face.verts) for face in bm.faces],
             [tuple(c[layer].uv) for face in bm.faces for c in face.loops], [g.body_w[v[tag]] for v in bm.verts], target=target, under=True)
    for face in bm.faces:
        face.material_index = 0
        for corner in face.loops:
            corner[layer].uv *= uv_scale
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    mod = obj.modifiers.new("thickness", "SOLIDIFY")
    mod.thickness, mod.offset = thick, 1
    obj.modifiers.move(len(obj.modifiers) - 1, 0)
    return parts


def dome(name, tree, centre, lowest, gap, mat, weights, thick=0.004, rows=9, cols=32, scale=3.0, blur=3):
    """A cap over the hair. lowest(a) says how far down it reaches at each angle, in radians."""
    def ray(a, e):
        return Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))

    r = np.zeros((rows, cols))
    for k in range(rows):
        for i in range(cols):
            a = TAU * i / cols
            d = ray(a, lowest(a) + (math.pi / 2 - lowest(a)) * k / rows)
            hit = tree.ray_cast(centre + d * 0.45, -d, 0.45)
            r[k, i] = 0.45 - hit[3] if hit[0] else 0.085
    soft = r.copy()
    for _ in range(blur):
        p = np.pad(np.concatenate([soft[:, -1:], soft, soft[:, :1]], 1), ((1, 1), (0, 0)), "edge")
        soft = (2 * p[1:-1, 1:-1] + p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 6
    r = np.maximum(r, soft) + gap

    def at(a, v, lift=0.0):
        k, i = min(max(v, 0), 1) * rows, (a % TAU) / TAU * cols
        k0, i0 = min(int(k), rows - 1), int(i) % cols
        fk, fi, i1 = k - k0, i - int(i), (i0 + 1) % cols
        crown = float(r[-1].mean())
        up0 = r[k0, i0] * (1 - fi) + r[k0, i1] * fi
        up1 = crown if k0 == rows - 1 else r[k0 + 1, i0] * (1 - fi) + r[k0 + 1, i1] * fi
        return centre + ray(a, lowest(a) + (math.pi / 2 - lowest(a)) * v) * (up0 * (1 - fk) + up1 * fk + lift)

    verts = [at(TAU * i / cols, k / rows) for k in range(rows) for i in range(cols)] + [at(0, 1.0)]
    faces, uvs = [], []
    for k in range(rows):
        for i in range(cols):
            j = (i + 1) % cols
            if k < rows - 1:
                faces.append((k * cols + i, k * cols + j, (k + 1) * cols + j, (k + 1) * cols + i))
                corners = [(k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i)]
            else:
                faces.append((k * cols + i, k * cols + j, rows * cols))
                corners = [(k, i), (k, i + 1), (k + 1, i + 0.5)]
            uvs += [(0.75 * scale * q / cols, 0.25 * scale * p / rows) for p, q in corners]
    obj = g.skinned(name, verts, faces, [weights] * len(verts), [mat], uvs)
    psx.cup(name + " helmet", [[at(TAU * i / 8, v, thick) for i in range(8)] for v in (0.0, 0.42, 0.80)], weights)
    return finish_plate(obj, thick, 0.0), lambda a, v, lift=0.0: at(a, v, thick + lift)


def foot_weights(side):
    ball = g.new_heads["ball_" + side].y

    def weights(v):
        toe = g.smoothstep((ball - v.y) / 0.05 + 0.5)
        return [("ball_" + side, toe), ("foot_" + side, 1 - toe)]
    return weights


def foot_ring(s, grow):
    """The outline of one foot, seen from above."""
    foot = [v.co for i, v in enumerate(g.body.data.vertices) if g.body_old[i].z < 0.05 and g.body_old[i].x * s > 0]
    pts = sorted({(round(c.x, 4), round(c.y, 4)) for c in foot})

    def half(seq):
        out = []
        for p in seq:
            while len(out) > 1 and ((out[-1][0] - out[-2][0]) * (p[1] - out[-2][1])
                                    - (out[-1][1] - out[-2][1]) * (p[0] - out[-2][0])) <= 0:
                out.pop()
            out.append(p)
        return out[:-1]
    ring = [Vector(p) for p in half(pts) + half(pts[::-1])]
    mid = sum(ring, Vector((0, 0))) / len(ring)
    ring = [p + (p - mid).normalized() * grow for p in ring]
    return ring


def soles(name, mat, thick, grow):
    pile = Pile(name, [mat])
    for side, s in (("l", 1), ("r", -1)):
        ring = foot_ring(s, grow)
        psx.slab(name, ring, thick, foot_weights(side))
        n = len(ring)
        verts = [Vector((p.x, p.y, z)) for z in (-thick, 0.004) for p in ring]
        faces = [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + [
            (i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
        uvs = [(verts[i].x * 5, verts[i].y * 5 + verts[i].z * 5) for f in faces for i in f]
        off, ball = len(pile.v), g.new_heads["ball_" + side].y
        pile.add(verts, faces, uvs, None)
        for i, v in enumerate(verts):
            toe = g.smoothstep((ball - v.y) / 0.05 + 0.5)
            pile.w[off + i] = [("ball_" + side, toe), ("foot_" + side, 1 - toe)]
    obj = pile.done()
    obj.data.shade_flat()
    return obj


def shoe(name, mat, gap):
    """A closed shoe wrapped tightly around the whole foot, so no toes show."""
    pile = Pile(name, [mat])
    for side, s in (("l", 1), ("r", -1)):
        ball = g.new_heads["ball_" + side].y
        bm = bmesh.new()
        for i, v in enumerate(g.body.data.vertices):
            if g.body_old[i].z < 0.105 and 0 < g.body_old[i].x * s < 0.30:
                bm.verts.new(v.co)
        out = bmesh.ops.convex_hull(bm, input=list(bm.verts))
        extra = {v for v in out["geom_interior"] + out["geom_unused"] if isinstance(v, bmesh.types.BMVert)}
        bmesh.ops.delete(bm, geom=list(extra), context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(9), verts=list(bm.verts), edges=list(bm.edges))
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.022], cuts=2, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.normal_update()
        for v, n in [(v, v.normal.copy()) for v in bm.verts]:
            v.co += n * gap
        for _ in range(4):
            bmesh.ops.smooth_vert(bm, verts=list(bm.verts), factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
        bm.verts.index_update()
        verts, off = [v.co.copy() for v in bm.verts], len(pile.v)
        faces = [tuple(v.index for v in f.verts) for f in bm.faces]
        pile.add(verts, faces, [(verts[i].y * 4, (verts[i].z + abs(verts[i].x)) * 4) for f in faces for i in f], None)
        for i, v in enumerate(verts):
            pile.w[off + i] = foot_weights(side)(v)
        psx.note(name, verts, faces, psx.box_layout(verts, faces), pile.w[off:], target=44)
        bm.free()
    return pile.done()


# ----------------------------------------------------------------- the sets
CHEST = [("spine_02", 0.55), ("spine_03", 0.45)]
BELLY = [("spine_01", 0.5), ("spine_02", 0.5)]
HEAD = [("Head", 1.0)]


def over_shoulders(pile, height, lift, thick, weights_side, maker, at=0.60, base=0.007):
    """Straps from the front of the chest over each shoulder to the back."""
    x = g.new_heads["upperarm_l"].x * at
    for side, s in (("l", 1), ("r", -1)):
        origin, path = Vector((s * x, g.axis_y, height)), []
        for i in range(34):
            a = -0.22 + (math.pi + 0.44) * i / 33
            d = Vector((0, -math.cos(a), math.sin(a)))
            hit = g.skin_tree.ray_cast(origin + d * 0.40, -d, 0.40)
            ends = g.smoothstep((0.30 - math.sin(min(max(a, 0), math.pi))) / 0.30)
            path.append(origin + d * ((0.40 - hit[3] if hit[0] else 0.1) + base + lift * ends))
        maker(pile, path, weights_side)


def stick_set(limbs, m, centre, top):
    wood, ropes = Pile("Sticks wood", [m["bark"], m["cut"]]), Pile("Sticks rope", [g.rope_mat])
    parts = []
    z = g.torso_z
    chest, side_top, low = z(1.462), z(1.300), z(1.100)

    def chest_top(a):
        return side_top + (chest - side_top) * g.smoothstep((abs(math.cos(a)) - 0.50) / 0.22)
    bundle(wood, ropes, limbs["torso"], low, chest_top, -math.pi, math.pi, (0.0115, 0.0165), CHEST,
           (low + 0.045, side_top - 0.035))
    over_shoulders(ropes, chest - 0.035, 0.034, 0.006, CHEST, lambda p, path, w: cord(p, path, w, closed=False))
    parts.append(plate("Sticks belt cloth", limbs["torso"], low - 0.050, low - 0.012, -math.pi, math.pi, [("pelvis", 0.6), ("spine_01", 0.4)],
                       m["grey_cloth"], gap=0.012, thick=0.006, nt=3, na=36, scale=6)[0])

    old = g.body_old
    parts += garment("Sticks shorts", lambda i: 0.70 < old[i].z < 1.08 and abs(old[i].x) < 0.30, 0.006, m["grey_cloth"], None, 8, 8, fold=0.0016, target=90)
    cord(ropes, [limbs["torso"].point(low - 0.031, x, (limbs["torso"].reach(low - 0.031, x) or 0.1) + 0.024)
                 for x in np.linspace(-math.pi, math.pi, 73)[:-1]], [("pelvis", 0.6), ("spine_01", 0.4)])

    # helmet: a ring of upright sticks with a lid of sticks laid across the top
    head = limbs["head"]

    def brim(a):
        face = g.smoothstep((math.cos(a) - 0.42) / 0.25)
        return centre.z + 0.020 * face - 0.080 * (1 - face)
    ring = bundle(wood, ropes, head, brim, lambda a: top + 0.004 + 0.022 * random.random(), -math.pi, math.pi, (0.0100, 0.0140),
                  HEAD, (centre.z + 0.048, top - 0.030), gap=0.004)
    walls = [head.point(top, a, slope * top + base - 0.012) for a, slope, base in ring]
    x = min(p.x for p in walls) + 0.012
    while x < max(p.x for p in walls) - 0.008:
        radius = random.uniform(0.0105, 0.0135)
        near = [p.y for p in walls if abs(p.x - x) < 0.022] or [centre.y]
        y0, y1 = min(near) - 0.004, max(near) + 0.004
        if y1 - y0 > 0.03:
            rod(wood, [Vector((x + random.uniform(-0.003, 0.003), y0 + (y1 - y0) * k / 3, top + 0.010 + 0.007 * math.sin(math.pi * k / 3)))
                       for k in range(4)], [radius] * 4, HEAD)
        x += 2 * radius + 0.001

    for side, s in (("l", 1), ("r", -1)):
        h = g.new_heads
        arm, leg = limbs["arm_" + side], limbs["leg_" + side]
        shoulder, elbow, wrist = (abs(h[b + side].x) for b in ("upperarm_", "lowerarm_", "hand_"))
        hip, knee, ankle = (h[b + side].z for b in ("thigh_", "calf_", "foot_"))
        upper, fore = [("upperarm_" + side, 1.0)], [("lowerarm_" + side, 1.0)]
        thigh, shin = [("thigh_" + side, 1.0)], [("calf_" + side, 1.0)]
        bundle(wood, ropes, arm, shoulder + 0.030, shoulder + 0.165, -1.35, 1.35, (0.0085, 0.0120), upper, (shoulder + 0.125,), gap=0.005, shell=True)
        bundle(wood, ropes, arm, elbow + 0.050, wrist - 0.025, -math.pi, math.pi, (0.0070, 0.0098), fore, (elbow + 0.085, wrist - 0.060), shell=True)
        thigh_top = knee + (hip - knee) * 0.66
        bundle(wood, ropes, leg, knee + 0.075, thigh_top, -0.95, math.pi + 0.95, (0.0095, 0.0135), thigh, (knee + 0.115, thigh_top - 0.065), gap=0.012, shell=True)
        bundle(wood, ropes, leg, ankle + 0.045, knee - 0.060, -math.pi, math.pi, (0.0085, 0.0120), shin, (ankle + 0.095, knee - 0.105), shell=True)
        joint = [("thigh_" + side, 0.45), ("calf_" + side, 0.55)]
        for k in range(4):
            t = knee - 0.030 + 0.021 * k
            r = (leg.reach(t, 0) or 0.05) + 0.013
            wide = random.uniform(0.050, 0.060)
            c = leg.centre(t) + leg.direction(0) * r
            rod(wood, [c + Vector((x, 0.016 * (x / wide) ** 2, 0)) for x in (-wide, 0, wide)], [0.0095, 0.0105, 0.0095], joint, 7)
        cord(ropes, [leg.point(knee + 0.002, x, (leg.reach(knee, x) or 0.05) + (0.026 if math.cos(x) > 0.45 else 0.006))
                     for x in np.linspace(0, TAU, 49)[:-1]], joint)
        # sandals: sticks under the foot
        foot = [v.co for i, v in enumerate(g.body.data.vertices) if g.body_old[i].z < 0.05 and g.body_old[i].x * s > 0]
        heel, toe = max(c.y for c in foot), min(c.y for c in foot)
        x0, x1 = min(c.x for c in foot), max(c.x for c in foot)
        ball = h["ball_" + side].y
        for k in range(7):
            x = x0 + 0.004 + (x1 - x0 - 0.008) * k / 6
            near = [c.y for c in foot if abs(c.x - x) < 0.012]
            f0, f1 = max(near) + 0.008, min(near) - 0.010
            base = len(wood.v)
            rod(wood, [Vector((x, f0 + (f1 - f0) * j / 4, -0.0095)) for j in range(5)], [0.0098] * 5, None, 7)
            for i in range(base, len(wood.v)):
                bend = g.smoothstep((ball - wood.v[i].y) / 0.04 + 0.5)
                wood.w[i] = [("ball_" + side, bend), ("foot_" + side, 1 - bend)]
        psx.slab("stick soles", foot_ring(s, 0.008), 0.019, foot_weights(side))
        for y, bone in ((ball + 0.012, "foot_"), (ball + 0.055, "foot_")):
            line = []
            for x in np.linspace(x0 - 0.010, x1 + 0.010, 15):
                hit = g.skin_tree.ray_cast(Vector((x, y, 0.20)), Vector((0, 0, -1)), 0.2)
                line.append(Vector((x, y, (hit[0].z if hit[0] else -0.006) + 0.007)))
            cord(ropes, line, [(bone + side, 1.0)], closed=False, simple=True)
    return parts + [wood.done(), ropes.done()]


def leather_set(limbs, m, centre, top, head_tree):
    old, z, h = g.body_old, g.torso_z, g.new_heads
    neck = [sum(w for b, w in ws if b in ("neck_01", "Head")) for ws in g.body_w]
    parts = garment("Leather vest", lambda i: old[i].z > 0.985 and abs(old[i].x) < 0.215 and neck[i] < 0.42, 0.014, m["green"], m["brown"], 16, target=150)
    parts += garment("Leather pants", lambda i: 0.17 < old[i].z < 1.06 and abs(old[i].x) < 0.30, 0.010, m["green"], None, 10, fold=0.0016, target=230)
    parts += garment("Leather boots", lambda i: 0.055 < old[i].z < 0.30 and abs(old[i].x) < 0.30, 0.016, m["brown"], m["brown"], 26, target=56)
    parts.append(shoe("Leather shoe", m["brown"], 0.013))
    parts.append(soles("Leather soles", m["brown"], 0.016, 0.016))
    bits = Pile("Leather straps", [m["brown"], m["steel"]])

    def lowest(a):
        front = g.smoothstep((math.cos(a) - 0.45) / 0.30)
        ear = math.exp(-((abs(math.remainder(a, TAU)) - 1.72) / 0.34) ** 2)
        return 0.16 * front - (0.42 + 0.26 * ear) * (1 - front)
    cap, on_cap = dome("Leather cap", head_tree, centre, lowest, 0.007, m["green"], HEAD, thick=0.006, cols=40, rows=10)
    parts.append(cap)
    rod_ring = [on_cap(TAU * i / 48, 0.0, 0.001) for i in range(48)]
    v, f = g.tube(rod_ring, [0.007] * 48, 6, closed=True)
    bits.add(v, f, [(0.1 * k, 0.1 * j) for k in range(len(f)) for j in (0, 1, 1, 0)], HEAD)
    for a in (0.0, math.pi / 3, -math.pi / 3):
        seam = [on_cap(a, x, 0.0) for x in np.linspace(0.02, 1, 12)] + [on_cap(a + math.pi, x, 0.0) for x in np.linspace(0.95, 0.02, 12)]
        rod(bits, seam, [0.0050] * len(seam), HEAD, 6, caps=0)
    rod(bits, [on_cap(0, 1.0), on_cap(0, 1.0, 0.012)], [0.016, 0.010], HEAD, 10, caps=0)

    def belt(limb, t, weights, wide=0.020, gap=0.013, buckle=0.0, na=32):
        ring, surf = plate("Leather belt", limb, t - wide / 2, t + wide / 2, -math.pi, math.pi, weights, m["brown"],
                           gap=gap, thick=0.005, nt=2, na=na, scale=5)
        parts.append(ring)
        u, size = (buckle + math.pi) / TAU, wide * 0.72
        c, out = surf(0.5, u, 0.003), limb.direction(buckle)
        side = limb.along.cross(out).normalized()
        corners = [c + side * size * x + limb.along * size * y for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for p, q in zip(corners, corners[1:] + corners[:1]):
            rod(bits, [p, q], [0.0032, 0.0032], weights, 6, caps=1, side_mat=1)
        rod(bits, [c - side * size, c + side * size * 0.9], [0.0024, 0.0024], weights, 5, caps=1, side_mat=1)
    belt(limbs["torso"], z(1.075), BELLY, wide=0.040, gap=0.016)
    belt(limbs["torso"], z(1.275), CHEST, wide=0.026, gap=0.016, buckle=0.55)

    # lacing down the front of the vest
    torso = limbs["torso"]
    rows = np.linspace(z(1.31), z(1.44), 5)
    eyes = [[torso.point(t, a, (torso.reach(t, a) or 0.1) + 0.017) for a in (-0.17, 0.17)] for t in rows]
    for low_eye, high_eye in zip(eyes, eyes[1:]):
        for a, b in ((0, 1), (1, 0)):
            rod(bits, [low_eye[a], high_eye[b]], [0.0030, 0.0030], CHEST, 5, caps=0)
    for pair in eyes:
        for p in pair:
            rod(bits, [p - Vector((0, 0.003, 0)), p - Vector((0, -0.003, 0)) + Vector((0, -0.008, 0))], [0.0062, 0.0050], CHEST, 8, caps=1, side_mat=1)

    for side in ("l", "r"):
        arm, leg = limbs["arm_" + side], limbs["leg_" + side]
        shoulder, elbow, wrist = (abs(h[b + side].x) for b in ("upperarm_", "lowerarm_", "hand_"))
        knee, ankle = h["calf_" + side].z, h["foot_" + side].z
        upper, fore, shin = [("upperarm_" + side, 1.0)], [("lowerarm_" + side, 1.0)], [("calf_" + side, 1.0)]
        for k, (t0, t1, gap) in enumerate(((0.100, 0.180, 0.012), (0.050, 0.130, 0.020), (0.000, 0.080, 0.028))):
            pad, surf = plate("Leather shoulder", arm, shoulder + t0, shoulder + t1, -1.35, 1.35, upper, m["green" if k != 1 else "brown"],
                              gap=gap, thick=0.006, corner=0.020, bulge=0.006, flare1=0.010, nt=6, na=13)
            parts.append(pad)
            rivets(bits, surf, [(0.78, 0.10), (0.78, 0.90)], upper, 0.0055, 1)
        parts.append(plate("Leather bracer", arm, elbow + 0.045, wrist - 0.020, -math.pi, math.pi, fore, m["green"],
                           gap=0.007, thick=0.005, flare0=0.008, flare1=0.003, nt=7, na=20)[0])
        belt(arm, elbow + 0.085, fore, 0.016, 0.0145, 0.0, 20)
        belt(arm, wrist - 0.060, fore, 0.016, 0.0125, 0.0, 20)
        joint = [("thigh_" + side, 0.45), ("calf_" + side, 0.55)]
        patch, surf = plate("Leather knee", leg, knee - 0.065, knee + 0.060, -1.05, 1.05, joint, m["brown"],
                            gap=0.016, thick=0.006, bulge=0.012, corner=0.022, nt=7, na=11)
        parts.append(patch)
        rivets(bits, surf, [(0.18, 0.18), (0.82, 0.18), (0.18, 0.82), (0.82, 0.82)], joint, 0.0052, 1)
        belt(leg, ankle + 0.105, shin, 0.018, 0.026, 0.9, 20)
    return parts + [bits.done()]


def trash_set(limbs, m, centre, top, head_tree):
    """Armor made of junk: cooking pot, oil barrel, tires, tin cans, cardboard and roof sheet."""
    old, z, h, torso = g.body_old, g.torso_z, g.new_heads, limbs["torso"]
    neck = [sum(w for b, w in ws if b in ("neck_01", "Head")) for ws in g.body_w]
    parts = garment("Trash bag shirt", lambda i: old[i].z > 1.03 and abs(old[i].x) < 0.27 and neck[i] < 0.42, 0.007, m["bag"], None, 12, 5, fold=0.0022, target=130)
    parts += garment("Trash sack pants", lambda i: 0.24 < old[i].z < 1.07 and abs(old[i].x) < 0.30, 0.009, m["burlap"], None, 10, 9, fold=0.0020, target=210)
    ropes = Pile("Trash rope", [g.rope_mat])
    bits = Pile("Trash bits", [m["steel"], m["cap_red"], m["cap_yellow"], m["sign"], m["tire"]])

    def add(name, limb, t0, t1, a0, a1, weights, mat, **kw):
        kw.setdefault("thick", 0.005)
        obj, surf = plate("Trash " + name, limb, t0, t1, a0, a1, weights, m[mat], **kw)
        parts.append(obj)
        return surf, t0, t1, a0, a1

    def tie(limb, t, weights, pieces, bare=0.012, n=64):
        """Rope pulled around a limb, on top of any junk it crosses."""
        r = []
        for i in range(n):
            a, best = -math.pi + TAU * i / n, 0
            for surf, t0, t1, a0, a1 in pieces:
                turn = (a - a0) % TAU
                if t0 <= t <= t1 and turn <= a1 - a0:
                    p = surf((t - t0) / (t1 - t0), turn / (a1 - a0)) - limb.centre(t)
                    best = max(best, (p - limb.along * p.dot(limb.along)).length + 0.004)
            r.append(best or (limb.reach(t, a) or 0.05) + bare)
        r = np.array(r)
        r = np.maximum(r, (np.roll(r, 1) + r + np.roll(r, -1)) / 3)
        pts = [limb.point(t, -math.pi + TAU * i / n, x) for i, x in enumerate(r)]
        cord(ropes, pts, weights)
        knot(ropes, pts[int(n * 0.58)], weights)

    def disc(p, n, profile, weights, sides, side_mat, cap):
        rod(bits, [p + n * x for x, _ in profile], [r for _, r in profile], weights, sides, caps=cap, side_mat=side_mat)

    def hubcap(p, n, r, weights):
        disc(p, n, [(-0.004, r), (0.006, r), (0.007, r * 0.86), (0.003, r * 0.80), (0.004, r * 0.52), (0.016, r * 0.42), (0.020, r * 0.24)], weights, 20, 0, 0)

    def bottle_caps(surf, spots, weights):
        for k, (v, u) in enumerate(spots):
            p, out = surf(v, u), surf(v, u, 0.01)
            n = (out - p).normalized()
            with psx.mute():
                disc(p, n, [(-0.002, 0.0125), (0.004, 0.0118), (0.006, 0.0100)], weights, 11, 1 + k % 2, 1 + k % 2)

    # chest: a cut oil barrel front and back, with a road sign and a hubcap
    def ribs(v, u):
        return 0.009 * max(math.exp(-((v - x) / 0.045) ** 2) for x in (0.30, 0.70))

    def corrugated(count, deep):
        return lambda v, u: deep * math.sin(TAU * count * u)
    front = add("barrel front", torso, z(1.165), z(1.455), -1.12, 1.12, CHEST, "barrel", gap=0.018, corner=0.012, bulge=0.012, nt=23, na=21, wave=ribs, soft=0)
    back = add("barrel back", torso, z(1.165), z(1.455), math.pi - 1.12, math.pi + 1.12, CHEST, "barrel", gap=0.018, corner=0.012, nt=23, na=21, wave=ribs, soft=0)
    belly = add("roof belt", torso, z(1.050), z(1.180), -math.pi, math.pi, BELLY, "roof", gap=0.016, nt=4, na=88, wave=corrugated(22, 0.0045), thick=0.003, soft=0)
    for t in (z(1.225), z(1.355)):
        tie(torso, t, CHEST, (front, back), n=96)
    for t in (z(1.066), z(1.12)):
        tie(torso, t, BELLY, (belly,), n=96)
    over_shoulders(ropes, z(1.435), 0.030, 0.006, CHEST, lambda p, path, w: cord(p, path, w, closed=False, thick=0.0065))
    at = front[0](0.60, 0.36, 0.013)
    n = (front[0](0.60, 0.36, 0.05) - at).normalized()
    disc(at, n, [(-0.004, 0.058), (0.001, 0.058)], CHEST, 24, 0, 3)
    at = back[0](0.55, 0.5, 0.010)
    hubcap(at, Vector((0, 1, 0)), 0.082, CHEST)
    number = add("number plate", torso, z(1.095), z(1.150), -0.52, 0.52, BELLY, "number", gap=0.030, nt=3, na=9, thick=0.003, fit=True, soft=0)
    bottle_caps(front[0], [(0.93, x) for x in (0.12, 0.88)] + [(0.07, x) for x in (0.12, 0.34, 0.66, 0.88)], CHEST)

    # helmet: a dented cooking pot, upside down and a bit crooked
    head = limbs["head"]
    angles = np.linspace(-math.pi, math.pi, 37)[:-1]
    around = [Vector((*(head.direction(a) * (head.reach(t, a) or 0)).xy, 0)) for t in np.linspace(centre.z + 0.02, top - 0.02, 7) for a in angles]
    wide, deep = max(abs(p.x) for p in around) + 0.017, max(abs(p.y) for p in around) + 0.013
    rim, lid = centre.z + 0.028, top + 0.020
    rows = [(rim, 1.09), (rim + 0.005, 1.09), (rim + 0.007, 1.02)] + [(rim + (lid - rim) * k, 1.02 - 0.03 * k) for k in (0.25, 0.45, 0.65, 0.82, 0.93)] + [(lid, 0.90), (lid + 0.002, 0.55)]
    cols, lean = 36, math.radians(7)

    def pot(row, a):
        t, r = rows[row]
        dent = 1 - 0.085 * math.exp(-((a - 0.75) / 0.38) ** 2 - ((t - rim - 0.10) / 0.035) ** 2)
        x, y = math.sin(a) * wide * r * dent, -math.cos(a) * deep * r * dent
        up = t - rim
        return Vector((x * math.cos(lean) + up * math.sin(lean), centre.y + y, rim + up * math.cos(lean) - x * math.sin(lean) + 0.006))
    grid = [-math.pi + TAU * i / cols for i in range(cols)]
    verts = [pot(k, a) for k in range(len(rows)) for a in grid]
    verts.append(sum(verts[-cols:], Vector()) / cols)
    faces, uvs = [], []
    for k in range(len(rows) - 1):
        for i in range(cols):
            j = (i + 1) % cols
            faces.append((k * cols + i, k * cols + j, (k + 1) * cols + j, (k + 1) * cols + i))
            uvs += [(1.5 * q / cols, 3 * rows[p][0]) for p, q in ((k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i))]
    for i in range(cols):
        faces.append(((len(rows) - 1) * cols + i, (len(rows) - 1) * cols + (i + 1) % cols, len(verts) - 1))
        uvs += [(0.5 + 0.2 * math.cos(x), 0.5 + 0.2 * math.sin(x)) for x in (grid[i], grid[i] + TAU / cols)] + [(0.5, 0.5)]
    psx.cup("pot helmet", [[pot(k, TAU * i / 9) for i in range(9)] for k in (0, 8)], HEAD)
    parts.append(finish_plate(g.skinned("Trash cooking pot", verts, faces, [HEAD] * len(verts), [m["pot"]], uvs), 0.003, 0.0))
    side = 2.05
    grip, out = pot(3, side), Vector((math.sin(side), -math.cos(side), 0.10)).normalized()
    rod(bits, [grip - out * 0.004, grip + out * 0.03], [0.012, 0.007], HEAD, 8, caps=0)
    rod(bits, [grip + out * x for x in (0.028, 0.06, 0.12, 0.165)], [0.0085, 0.0105, 0.0115, 0.0095], HEAD, 10, caps=4, side_mat=4)
    chin = min(v.co.z for v, ws in zip(g.body.data.vertices, g.body_w) if sum(w for b, w in ws if b == "Head") > 0.8)
    origin, strap = Vector((0, centre.y - 0.030, chin + 0.055)), []
    for a in np.linspace(-1.75, 1.75, 25):
        d = Vector((math.sin(a), 0, -math.cos(a)))
        hit = head_tree.ray_cast(origin + d * 0.3, -d, 0.3)
        strap.append(origin + d * ((0.3 - hit[3] if hit[0] else 0.05) + 0.005))
    ends = [Vector((s * wide * 0.99, origin.y, rim + 0.012)) for s in (-1, 1)]
    cord(ropes, [ends[0]] + strap + [ends[1]], HEAD, closed=False, thick=0.0035, pitch=0.022, simple=True)

    for side, s in (("l", 1), ("r", -1)):
        arm, leg, left = limbs["arm_" + side], limbs["leg_" + side], side == "l"
        shoulder, elbow, wrist = (abs(h[b + side].x) for b in ("upperarm_", "lowerarm_", "hand_"))
        hip, knee, ankle = (h[b + side].z for b in ("thigh_", "calf_", "foot_"))
        upper, fore = [("upperarm_" + side, 1.0)], [("lowerarm_" + side, 1.0)]
        thigh, shin = [("thigh_" + side, 1.0)], [("calf_" + side, 1.0)]
        joint = [("thigh_" + side, 0.45), ("calf_" + side, 0.55)]

        # shoulders: pieces of tire. arms: tin cans
        tire = add("tire shoulder", arm, shoulder - 0.005, shoulder + 0.105, -1.55, 1.55, upper, "tire", gap=0.022, bulge=0.012, corner=0.004, thick=0.013, nt=7, na=17, scale=5, soft=0.004)
        tie(arm, shoulder + 0.080, upper, (tire,), n=40)

        def can(t0, t1, weights, mat, gap):
            add("tin can", arm, t0, t1, -math.pi, math.pi, weights, mat, gap=gap, thick=0.003, nt=13, na=20, blur=14, fit=True, soft=0,
                wave=lambda v, u: 0.004 * (v < 0.05 or v > 0.95) + 0.0018 * math.cos(v * 12 * math.pi))
        can(shoulder + 0.125, shoulder + 0.200, upper, "can_yellow" if left else "can_red", 0.012)
        mid = (elbow + 0.045 + wrist - 0.020) / 2
        can(elbow + 0.045, mid - 0.004, fore, "can_red" if left else "can_green", 0.012)
        can(mid + 0.004, wrist - 0.020, fore, "can_green" if left else "can_yellow", 0.009)

        # legs: roof sheet and barrel on one, cardboard and tire on the other
        t0, t1 = knee + 0.080, knee + (hip - knee) * 0.70
        if left:
            piece = add("roof thigh", leg, t0, t1, -1.05, 1.95, thigh, "roof", gap=0.016, nt=6, na=49, wave=corrugated(12, 0.0048), thick=0.003, soft=0)
        else:
            piece = add("cardboard thigh", leg, t0, t1, -1.10, 2.00, thigh, "cardboard", gap=0.014, nt=7, na=17, thick=0.007, flare0=0.006, flare1=0.010, fit=True, soft=0)
        for t in (t0 + 0.045, t1 - 0.055):
            tie(leg, t, thigh, (piece,), n=48)
        t0, t1 = ankle + 0.075, knee - 0.060
        if left:
            piece = add("barrel shin", leg, t0, t1, -1.45, 1.45, shin, "barrel", gap=0.016, corner=0.014, nt=19, na=15, wave=ribs, soft=0)
        else:
            piece = add("tire shin", leg, t0, t1, -1.30, 1.30, shin, "tire", gap=0.014, corner=0.006, thick=0.012, nt=9, na=13, scale=5, soft=0.004)
        for t in (t0 + 0.050, t1 - 0.050):
            tie(leg, t, shin, (piece,), n=48)
        reach = leg.reach(knee, 0) or 0.05
        hubcap(leg.point(knee - 0.002, 0.0, reach + 0.017), leg.direction(0), 0.054, joint)
        cord(ropes, [leg.point(knee - 0.002, x, (leg.reach(knee, x) or 0.05) + (0.014 if math.cos(x) < 0.5 else 0.020)) for x in np.linspace(0, TAU, 41)[:-1]], joint)

        # sandals cut from a tire
        foot = [v.co for i, v in enumerate(g.body.data.vertices) if g.body_old[i].z < 0.05 and g.body_old[i].x * s > 0]
        x0, x1, ball = min(c.x for c in foot), max(c.x for c in foot), h["ball_" + side].y
        for y, skew in ((ball + 0.000, 0.020), (ball + 0.038, -0.020)):
            verts, uvs = [], []
            for i, x in enumerate(np.linspace(x0 - 0.008, x1 + 0.008, 17)):
                for off in (-0.011, 0.011):
                    yy = y + off + skew * (i / 8 - 1)
                    hit = g.skin_tree.ray_cast(Vector((x, yy, 0.20)), Vector((0, 0, -1)), 0.2)
                    verts.append(Vector((x, yy, (hit[0].z if hit[0] else -0.008) + 0.004)))
            faces = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(16)]
            uvs = [(verts[i].x * 5, verts[i].y * 5) for f in faces for i in f]
            psx.note("sandal strap", *(lambda rows: ([p for r in rows for p in r], *psx.grid(rows, False)))(
                [[verts[i + e] + Vector((0, 0, 0.007)) for i in (0, 8, 16, 24, 32)] for e in (0, 1)]), [("foot_" + side, 1.0)])
            parts.append(finish_plate(g.skinned("Trash sandal strap", verts, faces, [[("foot_" + side, 1.0)]] * 34, [m["tire"]], uvs), 0.005, 0.0))
    parts.append(soles("Trash soles", m["tire"], 0.020, 0.010))
    return parts + [ropes.done(), bits.done()]


def build(helpers):
    global g, mats
    g = psx.g = helpers
    random.seed(21)
    m = mats = make_materials()
    limbs, head_tree, centre, top = make_limbs()
    sets = {}
    for tier, make in (("sticks", lambda: stick_set(limbs, m, centre, top)), ("leather", lambda: leather_set(limbs, m, centre, top, head_tree)),
                       ("trash", lambda: trash_set(limbs, m, centre, top, head_tree))):
        psx.state["group"] = tier
        sets[tier] = make()
    return sets
