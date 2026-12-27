"""One big back item and one face paint colour per power, so players can tell powers apart.

make_character.py calls build(g, armor) after the armor sets. Items hang on the upper back and fit over any armor.
"""
import math
import random

import numpy as np
from mathutils import Matrix, Vector

import psx

TAU = 2 * math.pi
COLORS = {"trash thrower": "8A3FC0", "sand burrower": "0FB59A", "water flyer": "1F8BF0", "stink breath": "8EDB1F",
          "camel caller": "F7BE1E", "mirage maker": "F04BAA", "sand kicker": "C8141C", "cloud maker": "F4F6F8",
          "goat herder": "9FE3EC", "beard swinger": "F2661A", "dust spinner": "98A2AC", "scrap magnet": "5A55E0",
          "loud shouter": "FF8F80", "thorn grower": "2E9E48", "termite builder": "A8623A", "mango trapper": "FFB77A"}
BACK = [("spine_03", 1.0)]
HEAD = [("Head", 1.0)]


def glass_image(n=128):
    """Sky blue with bright slanted streaks, so it reads as a mirror."""
    y, x = np.mgrid[0:n, 0:n] / n
    slant = x + y
    streak = ((np.abs(slant - 0.72) < 0.07) | (np.abs(slant - 0.93) < 0.03) | (np.abs(slant - 1.42) < 0.05)) * 1.0
    sky = np.dstack([0.30 + 0.25 * y, 0.52 + 0.22 * y, 0.70 + 0.18 * y])
    return np.clip(sky + streak[..., None] * 0.35, 0, 1)


def build(g, armor):
    random.seed(5)
    m, noise, ramp = armor.mats, armor.noise, armor.ramp
    limbs, _, _, _ = armor.make_limbs()
    torso, z = limbs["torso"], g.torso_z
    level = z(1.35)
    wall = g.axis_y + max(torso.reach(t, math.pi) or 0 for t in np.linspace(z(1.24), z(1.44), 6)) + 0.040

    def at(x, y, up):
        return Vector((x, wall + y, level + up))

    n = 256
    fishy = g.material("fish_skin", image=np.clip(ramp(noise(n, 1.4), [(-2, "4C5F4A"), (0, "7F9477"), (2, "B9C4A0")]), 0, 1), rough=0.35)
    clay = g.material("clay", image=np.clip(ramp(noise(n, 1.6), [(-2, "7E4326"), (2, "B96F45")]), 0, 1), rough=0.9)
    horn = g.material("horn", image=np.clip(ramp(noise(n, 1.0, 5), [(-2, "7A5F3E"), (0, "CDB68A"), (2, "EFE3C6")]), 0, 1), rough=0.45)
    sand = armor.surface("loose_sand", ramp(noise(n, 0.8), [(-2, "BF9A5E"), (2, "E8CD94")]), noise(n, 0.5), 0.5, 0.97)
    plain = {k: g.material(k, c, rough=r, alpha=a) for k, c, r, a in (
        ("white", "F4F6F8", 0.95, 1), ("black", "141416", 0.5, 1), ("orange", "F06A1D", 0.4, 1), ("stink", "9BE02A", 1.0, 0.55),
        ("bottle", "49A9F2", 0.08, 0.62), ("banana", "EFCB2D", 0.6, 1), ("rain", "3F9DEB", 0.1, 1),
        ("brown", "7A4E30", 0.9, 1), ("red", "C9252B", 0.4, 1), ("pink", "F25C9A", 0.8, 1), ("mango", "F08A24", 0.5, 1))}
    goatskin = g.material("goat fur", image=np.clip(ramp(noise(n, 1.8), [(-0.4, "E9DEC9"), (0.0, "D8C6A8"), (0.25, "8A5A38"), (1, "6E4429")]), 0, 1), rough=0.95)
    cactus = g.material("cactus", image=np.clip(ramp(noise(n, 1.0, 6), [(-2, "2C6B33"), (0, "4F9A49"), (2, "8CC46A")]), 0, 1), rough=0.8)
    mudskin = g.material("mud", image=np.clip(ramp(noise(n, 1.1), [(-2, "6E3A20"), (0, "A0603A"), (2, "D0946A")]), 0, 1), rough=0.98)
    gold, mirror = g.material("gold", "E0A52E", rough=0.28), g.material("mirror", image=glass_image(), rough=0.04)
    for metal, amount in ((gold, 0.9), (mirror, 1.0)):
        metal.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = amount

    def blob(pile, centre, size, mat, lump=0.0, rot=None, shape=None, sides=16, rows=9):
        """A lumpy ball. shape(v) scales its width from bottom (-1) to top (1)."""
        phase, rot = [random.uniform(0, TAU) for _ in range(4)], rot or Matrix.Identity(3)
        verts, faces, uvs = [], [], []

        def spot(a, e):
            d = Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)))
            r = 1 + lump * (math.sin(3 * a + phase[0]) * math.cos(2 * e + phase[1]) + 0.6 * math.sin(5 * a + 4 * e + phase[2]) * math.cos(e))
            w = shape(d.z) if shape else 1
            return centre + rot @ Vector((d.x * size[0] * r * w, d.y * size[1] * r * w, d.z * size[2] * r))
        for k in range(rows + 1):
            verts += [spot(TAU * i / sides, math.pi * (k / rows - 0.5)) for i in range(sides)]
        if max(size) > 0.028:
            psx.blob([[spot(TAU * i / 6, e) for i in range(6)] for e in (-1.05, -0.1, 0.85)], BACK)
        for k in range(rows):
            for i in range(sides):
                j = (i + 1) % sides
                faces.append((k * sides + i, k * sides + j, (k + 1) * sides + j, (k + 1) * sides + i))
                uvs += [(q / sides * 1.5, p / rows) for p, q in ((k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i))]
        pile.add(verts, faces, uvs, BACK, mat)

    def ring(pile, centre, r, thick, mat, u=Vector((1, 0, 0)), w=Vector((0, 1, 0)), sides=26, weights=BACK):
        v, f = g.tube([centre + u * math.cos(TAU * i / sides) * r + w * math.sin(TAU * i / sides) * r for i in range(sides)],
                      [thick] * sides, 7, closed=True)
        pile.add(v, f, [(0.1 * k, 0.1 * j) for k in range(len(f)) for j in (0, 1, 1, 0)], weights, mat)

    def turned(pile, base, axis, profile, mat, cap=None, sides=18):
        armor.rod(pile, [base + axis * h for h, _ in profile], [r for _, r in profile], BACK, sides,
                  caps=mat if cap is None else cap, side_mat=mat)

    def bar(pile, a, b, r0, r1, mat, sides=9):
        armor.rod(pile, [a, a.lerp(b, 0.5), b], [r0, (r0 + r1) / 2, r1], BACK, sides, caps=mat, side_mat=mat)

    up = Vector((0, 0, 1))

    # every item function gets a pile whose material 0 is the power's own colour
    def trash(p, mat):
        bag, can1, can2, peel, card = mat(m["bag"]), mat(m["can_red"]), mat(m["can_green"]), mat(plain["banana"]), mat(m["cardboard"])
        blob(p, at(0, 0.105, 0.00), (0.185, 0.125, 0.205), bag, 0.055, shape=lambda v: 1 - 0.28 * max(v, 0) ** 2, sides=24, rows=14)
        turned(p, at(0, 0.10, 0.175), up, [(0, 0.075), (0.035, 0.034), (0.050, 0.030), (0.075, 0.055), (0.095, 0.085)], bag)
        ring(p, at(0, 0.10, 0.218), 0.036, 0.010, 0)
        for x, y, tilt, m_i in ((-0.135, 0.09, -0.5, can1), (0.125, 0.13, 0.45, can2)):
            axis = Vector((tilt, 0.1, 1)).normalized()
            turned(p, at(x, y, 0.115), axis, [(0, 0.037), (0.095, 0.037), (0.100, 0.034)], m_i)
        for a in (0.3, 2.2, 4.2):
            c = at(0.02, 0.10, 0.285)
            out = Vector((math.cos(a), math.sin(a), 0))
            armor.rod(p, [c, c + out * 0.045 + up * 0.012, c + out * 0.085 - up * 0.030], [0.013, 0.015, 0.005], BACK, 7, caps=peel, side_mat=peel)

    def burrow(p, mat):
        wood, steel = mat(m["bark"]), mat(m["steel"])
        low, high = at(-0.17, 0.035, -0.34), at(0.15, 0.035, 0.34)
        d = (high - low).normalized()
        side = d.cross(Vector((0, 1, 0))).normalized()
        bar(p, low, high, 0.0165, 0.0175, wood)
        bar(p, low - side * 0.060, low + side * 0.060, 0.0165, 0.0165, wood)
        turned(p, high - d * 0.05, d, [(0, 0.022), (0.09, 0.024)], steel)
        rows, cols, verts, faces, uvs = 9, 9, [], [], []
        for layer in (0.0, 0.007):
            for k in range(rows):
                v = k / (rows - 1)
                half = 0.098 * (1 - max(0, (v - 0.52) / 0.48) ** 2.2) + 0.004
                for i in range(cols):
                    x = 2 * i / (cols - 1) - 1
                    verts.append(high + d * (0.02 + 0.27 * v) + side * x * half + Vector((0, layer - 0.035 * x * x * (1 - 0.5 * v) + 0.012, 0)))
        off = rows * cols
        for k in range(rows - 1):
            for i in range(cols - 1):
                q = (k * cols + i, k * cols + i + 1, (k + 1) * cols + i + 1, (k + 1) * cols + i)
                faces += [q[::-1], tuple(off + j for j in q)]
        edge = [i for i in range(cols)] + [k * cols + cols - 1 for k in range(1, rows)] + [off - 1 - i for i in range(1, cols)] + [k * cols for k in range(rows - 2, 0, -1)]
        faces += [(b, a, a + off, b + off) for a, b in zip(edge, edge[1:] + edge[:1])]
        uvs = [(verts[i].x * 3, verts[i].z * 3) for f in faces for i in f]
        blade = [[verts[k * cols + i] for i in (0, 4, 8)] for k in (0, 4, 6, 8)]
        psx.note("blade", [v for r in blade for v in r], *psx.outward([v for r in blade for v in r], *psx.grid(blade, False), lambda p: Vector((0, 1, 0))), BACK)
        p.add(verts, faces, uvs, BACK, steel)
        for t in (0.50, 0.545, 0.59):
            ring(p, low.lerp(high, t), 0.021, 0.0125, 0, side, Vector((0, 1, 0)), 14)
        bar(p, low.lerp(high, 0.5) + Vector((0, 0.03, 0)), low.lerp(high, 0.5) + Vector((-0.05, 0.05, -0.16)), 0.014, 0.022, 0)

    def flyer(p, mat):
        def high(x, y, up):
            return at(x, y, up + 0.09)
        water, orange, steel = mat(plain["bottle"]), mat(plain["orange"]), mat(m["steel"])
        for s in (-1, 1):
            c = high(s * 0.115, 0.082, 0)
            turned(p, c, up, [(-0.175, 0.024), (-0.145, 0.040), (-0.105, 0.076), (-0.04, 0.080), (-0.03, 0.073), (-0.02, 0.080), (0.06, 0.080),
                              (0.07, 0.073), (0.08, 0.080), (0.18, 0.080), (0.225, 0.066), (0.245, 0.036)], water, sides=20)
            turned(p, c, up, [(-0.285, 0.062), (-0.225, 0.034), (-0.170, 0.030)], orange)
            for h in (-0.075, 0.125):
                ring(p, c + up * h, 0.082, 0.0085, 0)
        bar(p, high(-0.09, 0.03, 0.125), high(0.09, 0.03, 0.125), 0.012, 0.012, steel)
        bar(p, high(-0.09, 0.03, -0.075), high(0.09, 0.03, -0.075), 0.012, 0.012, steel)

    def stink(p, mat):
        skin, fog, white, black = mat(fishy), mat(plain["stink"]), mat(plain["white"]), mat(plain["black"])
        rot = Matrix.Rotation(math.radians(24), 3, "Y")
        c = at(0.02, 0.065, 0.06)
        blob(p, c, (0.105, 0.062, 0.265), skin, 0.0, rot, lambda v: (1 - 0.62 * max(-v, 0)) * (1 - 0.18 * max(v, 0)), 20, 14)
        for s in (-1, 1):
            blob(p, c + rot @ Vector((s * 0.050, 0, -0.305)), (0.030, 0.010, 0.085), skin, 0, rot @ Matrix.Rotation(math.radians(s * -38), 3, "Y"))
            blob(p, c + rot @ Vector((s * 0.108, 0, 0.0)), (0.040, 0.009, 0.080), skin, 0, rot @ Matrix.Rotation(math.radians(s * 18), 3, "Y"))
        eye = c + rot @ Vector((0.022, 0.050, 0.170))
        blob(p, eye, (0.030, 0.014, 0.030), white, 0)
        for s in (-1, 1):
            bar(p, eye + rot @ Vector((-0.016, 0.015, -0.016 * s)), eye + rot @ Vector((0.016, 0.015, 0.016 * s)), 0.004, 0.004, black, 6)
        for h in (-0.10, -0.085):
            ring(p, c + rot @ Vector((0, 0, h)), 0.082, 0.009, 0, rot @ Vector((1, 0, 0)), Vector((0, 0.75, 0)))
        for x, y, h, r in ((-0.15, 0.10, 0.18, 0.050), (-0.10, 0.09, 0.30, 0.066), (-0.17, 0.08, 0.41, 0.054), (0.24, 0.07, 0.40, 0.056), (0.29, 0.08, 0.28, 0.040), (-0.10, 0.07, 0.50, 0.036)):
            blob(p, at(x, y, h), (r, r, r * 0.9), fog, 0.06, sides=14, rows=8)

    def camel(p, mat):
        ivory, black, wood = mat(horn), mat(plain["black"]), mat(m["bark"])
        pts, rad = [], []
        for i in range(26):
            t = i / 25
            a = math.radians(165 + 205 * t)
            r = 0.215 + 0.055 * t
            pts.append(at(r * math.cos(a), 0.055 + 0.02 * t, 0.10 + r * math.sin(a)))
            rad.append(0.012 + 0.046 * t ** 1.3 + (0.030 * ((t - 0.9) / 0.1) ** 2 if t > 0.9 else 0))
        end = (pts[-1] - pts[-2]).normalized()
        armor.rod(p, pts, rad, BACK, 14, caps=black, side_mat=ivory)
        ring(p, pts[-1], rad[-1] * 0.98, 0.009, 0, end.cross(Vector((0, 1, 0))).normalized(), Vector((0, 1, 0)))
        for k in (6, 12, 13, 19):
            d = (pts[k + 1] - pts[k - 1]).normalized()
            ring(p, pts[k], rad[k] + 0.002, 0.010, 0, d.cross(Vector((0, 1, 0))).normalized(), Vector((0, 1, 0)))
        bell = at(0.0, 0.085, 0.06)
        turned(p, bell, up, [(-0.135, 0.074), (-0.125, 0.078), (-0.04, 0.060), (0.0, 0.040), (0.010, 0.020)], wood, black)
        ring(p, bell - up * 0.10, 0.076, 0.009, 0)
        bar(p, bell, bell + Vector((0, -0.03, 0.13)), 0.009, 0.009, 0)
        bar(p, bell - up * 0.13, bell - up * 0.175, 0.010, 0.020, wood)

    def mirage(p, mat):
        glass, frame = mat(mirror), mat(gold)
        c, out = at(0, 0.030, 0.135), Vector((0, 1, 0))
        turned(p, c, out, [(0, 0.185), (0.022, 0.185), (0.024, 0.172)], frame, glass, 32)
        ring(p, c + out * 0.022, 0.183, 0.015, 0, Vector((1, 0, 0)), up, 36)
        for i in range(16):
            a = TAU * i / 16
            d = Vector((math.cos(a), 0, math.sin(a)))
            bar(p, c + d * 0.190 + out * 0.012, c + d * (0.305 if i % 2 else 0.255) + out * 0.012, 0.0165, 0.004, frame, 7)

    def kicker(p, mat):
        def high(x, y, up):
            return at(x, y, up + 0.15)
        sack, grain, wood = mat(m["burlap"]), mat(sand), mat(m["bark"])
        blob(p, high(0, 0.110, -0.02), (0.165, 0.120, 0.185), sack, 0.045, shape=lambda v: 1 + 0.10 * max(v, 0), sides=24, rows=12)
        turned(p, high(0, 0.11, 0.075), up, [(0, 0.120), (0.05, 0.118), (0.085, 0.135), (0.092, 0.128)], sack, sides=24)
        blob(p, high(0, 0.11, 0.150), (0.150, 0.125, 0.125), grain, 0.05, sides=20, rows=10)
        ring(p, high(0, 0.11, 0.120), 0.124, 0.0125, 0, sides=30)
        for x, y, h, sx, sz in ((0.115, 0.17, 0.10, 0.034, 0.080), (0.125, 0.19, -0.01, 0.024, 0.090), (-0.09, 0.20, 0.13, 0.030, 0.050)):
            blob(p, high(x, y, h), (sx, sx * 0.8, sz), grain, 0.05, sides=12, rows=8)
        bar(p, high(-0.05, 0.11, 0.17), high(-0.19, 0.11, 0.43), 0.013, 0.015, wood)
        blob(p, high(-0.045, 0.11, 0.175), (0.045, 0.030, 0.050), wood, 0)

    def cloud(p, mat):
        pot, white, rain = mat(clay), mat(plain["white"]), mat(plain["rain"])
        turned(p, at(0, 0.10, -0.20), up, [(0, 0.050), (0.03, 0.090), (0.09, 0.118), (0.15, 0.105), (0.20, 0.062), (0.225, 0.060), (0.245, 0.078)], pot, sides=22)
        ring(p, at(0, 0.10, -0.105), 0.119, 0.009, 0)
        for x, y, h, r in ((0, 0.10, 0.075, 0.055), (0.015, 0.10, 0.150, 0.075), (-0.10, 0.10, 0.260, 0.105), (0.10, 0.10, 0.255, 0.110), (0, 0.11, 0.330, 0.130),
                           (-0.225, 0.10, 0.270, 0.080), (0.230, 0.10, 0.275, 0.085), (-0.12, 0.10, 0.360, 0.095), (0.13, 0.10, 0.365, 0.090), (-0.31, 0.10, 0.255, 0.050), (0.32, 0.10, 0.260, 0.052)):
            blob(p, at(x, y, h), (r, r * 0.85, r * 0.88), white, 0.035, sides=18, rows=10)
        for x, h in ((-0.22, 0.125), (-0.15, 0.055), (0.16, 0.105), (0.235, 0.065), (0.29, 0.140)):
            blob(p, at(x, 0.10, h), (0.012, 0.012, 0.024), rain, 0, shape=lambda v: 1 - 0.55 * max(v, 0), sides=8, rows=6)

    def goat(p, mat):
        """A kid goat riding in a cloth sling. It looks over his shoulder."""
        fur, brown, dark, white = mat(goatskin), mat(plain["brown"]), mat(plain["black"]), mat(plain["white"])
        blob(p, at(0, 0.115, -0.02), (0.185, 0.105, 0.150), 0, 0.02, sides=20, rows=10)
        blob(p, at(0, 0.115, 0.075), (0.170, 0.095, 0.100), fur, 0.03, sides=20, rows=10)
        for x in (-0.13, 0.13):  # the ends of the sling
            bar(p, at(x, 0.09, 0.03), at(x * 1.15, 0.01, 0.20), 0.040, 0.018, 0)
        neck, head = at(0.075, 0.120, 0.13), at(0.105, 0.130, 0.315)
        bar(p, neck, head, 0.062, 0.050, brown)
        blob(p, head, (0.062, 0.070, 0.070), brown, 0)
        nose = head + Vector((0.035, 0.095, -0.030))
        bar(p, head + Vector((0.01, 0.03, -0.01)), nose, 0.050, 0.034, brown)
        blob(p, nose, (0.034, 0.026, 0.030), white, 0)
        for s in (-1, 1):
            bar(p, head + Vector((s * 0.030, 0.0, 0.045)), head + Vector((s * 0.050, -0.050, 0.135)), 0.016, 0.005, dark)
            blob(p, head + Vector((s * 0.098, 0.0, 0.010)), (0.055, 0.012, 0.024), fur, 0, Matrix.Rotation(s * 0.5, 3, "Y"))
            blob(p, head + Vector((s * 0.052 + 0.01, 0.045, 0.022)), (0.012, 0.010, 0.014), dark, 0)
            bar(p, at(s * 0.12, 0.17, 0.02), at(s * 0.10, 0.235, -0.10), 0.021, 0.018, fur)  # hooves hang out
            bar(p, at(s * 0.10, 0.235, -0.10), at(s * 0.098, 0.240, -0.135), 0.023, 0.021, dark)
        for h in (-0.06, 0.0):
            ring(p, at(0, 0.115, h), 0.186, 0.008, white, w=Vector((0, 0.57, 0)))

    def beard(p, mat):
        """Metres of orange beard, plaited, rolled up and with a hook at the end."""
        steel, wood = mat(m["steel"]), mat(m["bark"])
        for k, (r, y, h) in enumerate(((0.170, 0.045, 0.02), (0.150, 0.095, 0.035), (0.125, 0.140, 0.02))):
            c = at(0, y, h)
            loop = [c + Vector((math.cos(a) * r, 0, math.sin(a) * r * 1.12)) for a in (TAU * i / 10 for i in range(11))]
            armor.rod(p, loop, [0.040] * 11, BACK, 9, caps=0, side_mat=0)
            for i in range(0, 40):  # the plait
                a = TAU * i / 40
                blob(p, c + Vector((math.cos(a) * r, 0.026, math.sin(a) * r * 1.12)), (0.017, 0.016, 0.027), 0, 0,
                     Matrix.Rotation(-a + (0.6 if i % 2 else -0.6), 3, "Y"), sides=6, rows=4)
        bar(p, at(-0.10, 0.10, 0.17), at(0.16, 0.06, 0.40), 0.036, 0.030, 0)
        bar(p, at(0.10, 0.10, -0.15), at(0.20, 0.10, -0.27), 0.034, 0.016, 0)
        for a, b in ((at(0.16, 0.06, 0.40), at(0.185, 0.06, 0.47)), (at(0.185, 0.06, 0.47), at(0.255, 0.06, 0.50)),
                     (at(0.255, 0.06, 0.50), at(0.300, 0.06, 0.44)), (at(0.300, 0.06, 0.44), at(0.275, 0.06, 0.385))):
            bar(p, a, b, 0.017, 0.015, steel)
        for h in (0.0, 0.09):
            bar(p, at(-0.04, 0.17, h - 0.08), at(0.04, 0.17, h - 0.08), 0.012, 0.012, wood)

    def spinner(p, mat):
        """A big wooden spinning top with a whirl painted on it."""
        wood, steel = mat(m["bark"]), mat(m["steel"])
        shape_ = [(-0.30, 0.010), (-0.27, 0.020), (-0.22, 0.040), (-0.10, 0.115), (0.03, 0.190), (0.10, 0.205), (0.14, 0.180), (0.17, 0.070), (0.20, 0.034), (0.31, 0.030)]
        c = at(0, 0.16, 0.05)
        turned(p, c, (up + Vector((0.16, 0, 0))).normalized(), shape_, wood, sides=20)
        axis = (up + Vector((0.16, 0, 0))).normalized()
        side = axis.cross(Vector((0, 1, 0))).normalized()
        for h, r in ((-0.17, 0.078), (-0.10, 0.118), (-0.03, 0.160), (0.045, 0.197), (0.11, 0.204)):
            ring(p, c + axis * h, r, 0.0135, 0, side, axis.cross(side))
        turned(p, c + axis * 0.30, axis, [(0, 0.034), (0.03, 0.045), (0.06, 0.030)], 0, sides=10)
        turned(p, c - axis * 0.33, axis, [(0, 0.004), (0.05, 0.022)], steel, sides=8)

    def magnet(p, mat):
        """A horseshoe magnet with junk stuck to it."""
        red, steel, can, green = mat(plain["red"]), mat(m["steel"]), mat(m["can_red"]), mat(m["can_green"])
        c = at(0, 0.075, 0.02)
        arch = [c + Vector((-math.cos(a) * 0.150, 0, -math.sin(a) * 0.165)) for a in np.linspace(0, math.pi, 7)]
        arch = [arch[0] + up * 0.13] + arch + [arch[-1] + up * 0.13]
        armor.rod(p, arch, [0.056] * 9, BACK, 12, caps=red, side_mat=red)
        for s in (-1, 1):
            top = c + Vector((s * 0.150, 0, 0.13))
            bar(p, top, top + up * 0.115, 0.060, 0.060, steel, 12)
            ring(p, top, 0.060, 0.009, 0)
            ring(p, top + up * 0.03, 0.061, 0.006, 0)
        tilt = Vector((0.8, 0.1, 0.6)).normalized()
        turned(p, c + Vector((-0.205, 0.02, 0.265)), tilt, [(0, 0.038), (0.105, 0.038)], can, steel)
        turned(p, c + Vector((0.120, 0.03, 0.265)), Vector((0.2, 0.2, 1)).normalized(), [(0, 0.036), (0.10, 0.036)], green, steel)
        bar(p, c + Vector((0.18, 0.065, 0.15)), c + Vector((0.31, 0.075, 0.08)), 0.014, 0.012, steel)
        bar(p, c + Vector((0.05, 0.03, 0.225)), c + Vector((-0.03, 0.06, 0.36)), 0.010, 0.010, steel)

    def shouter(p, mat):
        """A dented megaphone."""
        white, black, steel = mat(plain["white"]), mat(plain["black"]), mat(m["steel"])
        axis = Vector((0.62, 0.10, 0.78)).normalized()
        c = at(-0.13, 0.11, -0.12)
        turned(p, c, axis, [(-0.09, 0.050), (-0.06, 0.062), (0.0, 0.062), (0.02, 0.046), (0.10, 0.058), (0.24, 0.098), (0.33, 0.150), (0.37, 0.185), (0.385, 0.188)], 0, black, 20)
        side = axis.cross(Vector((0, 1, 0))).normalized()
        ring(p, c + axis * 0.38, 0.187, 0.014, white, side, axis.cross(side))
        ring(p, c + axis * 0.10, 0.060, 0.012, white, side, axis.cross(side))
        turned(p, c + axis * 0.30, axis, [(0, 0.030), (0.045, 0.050), (0.055, 0.035)], steel, sides=10)
        grip = c + axis * 0.0 - side * 0.05
        bar(p, grip, grip - side * 0.13 - axis * 0.03, 0.026, 0.022, black)

    def thorns(p, mat):
        """A cactus in a pot, longer in the desert than he is."""
        pot, green, spike, flower = mat(clay), mat(cactus), mat(plain["white"]), mat(plain["pink"])
        turned(p, at(0, 0.11, -0.25), up, [(0, 0.070), (0.10, 0.105), (0.115, 0.122), (0.155, 0.122)], pot, sides=18)
        ring(p, at(0, 0.11, -0.115), 0.123, 0.010, 0)
        parts = [(at(0, 0.11, -0.10), at(0, 0.11, 0.38), 0.072, 0.062), (at(-0.05, 0.11, 0.06), at(-0.185, 0.11, 0.09), 0.042, 0.046), (at(-0.185, 0.11, 0.07), at(-0.195, 0.11, 0.27), 0.047, 0.040),
                 (at(0.05, 0.11, 0.14), at(0.165, 0.11, 0.17), 0.040, 0.043), (at(0.165, 0.11, 0.15), at(0.180, 0.11, 0.36), 0.044, 0.036)]
        for a, b, r0, r1 in parts:
            bar(p, a, b, r0, r1, green, 12)
            blob(p, b, (r1, r1, r1 * 0.75), green, 0, sides=12, rows=6)
            d = (b - a).normalized()
            u = d.cross(Vector((0.1, 0.9, 0.2))).normalized()
            w = d.cross(u)
            for k in range(int((b - a).length / 0.035)):
                for i in range(6):
                    way = u * math.cos(TAU * (i + k % 2 * 0.5) / 6) + w * math.sin(TAU * (i + k % 2 * 0.5) / 6)
                    foot = a + d * (0.02 + 0.035 * k) + way * r1
                    v, f = g.tube([foot, foot + way * 0.035], [0.005, 0.001], 4)
                    p.add(v, f, [(0.5, 0.5)] * sum(len(x) for x in f), BACK, spike)
        blob(p, at(0.0, 0.11, 0.435), (0.040, 0.040, 0.028), flower, 0.10)
        blob(p, at(0.182, 0.11, 0.395), (0.030, 0.030, 0.022), flower, 0.10)

    def termites(p, mat):
        """A termite mound with a door."""
        mud, dark = mat(mudskin), mat(plain["black"])
        for x, y, h0, h1, r in ((0, 0.11, -0.26, 0.46, 0.115), (-0.12, 0.10, -0.26, 0.22, 0.085), (0.13, 0.11, -0.26, 0.29, 0.080), (0.055, 0.15, -0.26, 0.10, 0.080), (-0.06, 0.15, -0.26, 0.05, 0.075)):
            pts = [at(x * (1 - 0.25 * t), y, h0 + (h1 - h0) * t) for t in (0, 0.3, 0.6, 0.85, 1.0)]
            armor.rod(p, pts, [r, r * 0.95, r * 0.66, r * 0.42, r * 0.18], BACK, 12, caps=mud, side_mat=mud)
        for x, h, r in ((0.0, -0.13, 0.030), (-0.115, 0.02, 0.017), (0.10, 0.08, 0.019), (0.02, 0.20, 0.015)):
            blob(p, at(x, 0.225 if h < 0 else 0.175, h), (r, 0.018, r * 1.35), dark, 0)
        for h in (-0.20, -0.235):
            ring(p, at(0, 0.115, h), 0.185, 0.011, 0, w=Vector((0, 0.66, 0)))
        for x, h in ((0.07, -0.05), (-0.05, 0.10), (0.03, 0.30)):  # termites out for a walk
            blob(p, at(x, 0.19 - 0.12 * max(h, 0), h), (0.014, 0.012, 0.022), 0, 0, sides=8, rows=5)

    def mangos(p, mat):
        """A basket of mangoes, far too ripe."""
        weave, orange, yellow, leaf = mat(m["burlap"]), mat(plain["mango"]), mat(plain["banana"]), mat(cactus)
        turned(p, at(0, 0.12, -0.23), up, [(0, 0.105), (0.10, 0.145), (0.21, 0.165), (0.225, 0.172)], weave, sides=20)
        for h, r in ((-0.17, 0.127), (-0.10, 0.150), (-0.02, 0.170)):
            ring(p, at(0, 0.12, h), r, 0.0115, 0)
        for i, (x, y, h, r) in enumerate(((-0.085, 0.10, 0.045, 0.080), (0.080, 0.08, 0.050, 0.082), (0.0, 0.19, 0.050, 0.078), (0.0, 0.10, 0.145, 0.085), (0.105, 0.17, 0.125, 0.062), (-0.10, 0.17, 0.120, 0.060))):
            blob(p, at(x, y, h), (r * 0.86, r * 0.80, r * 1.08), orange if i % 3 else yellow, 0.015, Matrix.Rotation(0.5 * (i - 2), 3, "Y"), sides=14, rows=8)
        for a in (0.4, 2.3, 4.3):
            blob(p, at(0.055 * math.cos(a), 0.10 + 0.03 * math.sin(a), 0.245), (0.060, 0.022, 0.024), leaf, 0, Matrix.Rotation(a, 3, "Z") @ Matrix.Rotation(-0.5, 3, "Y"))
        for x in (-0.13, 0.05):  # it drips
            bar(p, at(x, 0.27, -0.01), at(x, 0.265, -0.13), 0.016, 0.011, orange)

    makers = dict(zip(COLORS, (trash, burrow, flyer, stink, camel, mirage, kicker, cloud, goat, beard, spinner, magnet, shouter, thorns, termites, mangos)))
    result = {}
    front = limbs["head"]
    for power, make in makers.items():
        paint = g.material("power " + power, COLORS[power], rough=0.6)
        item = armor.Pile("Power item " + power, [paint])
        psx.state["group"] = "power_" + power.replace(" ", "_")

        def mat(material, item=item):
            item.mats.append(material)
            return len(item.mats) - 1
        # a wooden pad sits between the back and the item, held by straps in the power's colour
        board = mat(m["bark"])
        for x in (-0.055, 0.055):
            armor.rod(item, [at(x, -0.012, h) for h in (-0.11, 0.0, 0.12)], [0.026] * 3, BACK, 8, caps=board, side_mat=board)
        armor.over_shoulders(item, level, 0.0, 0.009, BACK, lambda p, path, w: armor.rod(p, path, [0.0105] * len(path), w, 8, caps=0, side_mat=0), at=0.40, base=0.019)
        make(item, mat)
        parts = [item.done()]
        # two stripes on each cheek
        verts, faces = [], []
        for s in (-1, 1):
            for drop in (0.026, 0.045):
                first = len(verts)
                for i in range(8):
                    a = s * (0.34 + 0.62 * i / 7)
                    for edge in (0.0, 0.0125):
                        t = g.brow_line - drop - edge * (1 - 0.5 * i / 7) - 0.006 * i / 7
                        verts.append(front.point(t, a, (front.reach(t, a) or 0.06) + 0.0014))
                simple = [[verts[first + 2 * i + e] for i in (0, 3, 7)] for e in (0, 1)]
                psx.note("face paint", [v for r in simple for v in r], *psx.outward([v for r in simple for v in r], *psx.grid(simple, False), lambda p: Vector((0, -1, 0))), HEAD, density=1.6)
                psx.entries[-1]["project"] = g.axis_head
                for i in range(7):
                    q = (first + 2 * i, first + 2 * i + 1, first + 2 * i + 3, first + 2 * i + 2)
                    faces.append(q if s > 0 else q[::-1])
        parts.append(g.skinned("Power paint " + power, verts, faces, [HEAD] * len(verts), [paint], [(0, 0)] * (4 * len(faces))))
        result[power] = parts
    return result
