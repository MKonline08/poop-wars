"""The bigger buildings of the desert town: coral stone house, market hall, water tower, old fort,
fuel stop, school, fishing boat and a wrecked pickup.

Run:  blender --background --factory-startup --python-exit-code 1 --python tools/make_buildings.py
      add  -- quick  to skip the pictures, or names like  -- fort boat  to only take those pictures
Writes game/models/buildings.glb and previews/buildings_*.png.

Everything is measured like in the game: x to the right, y up, z to the front (the door side), in metres.
Every object is one part of a building, called building__kind__number. Kinds that are in KINDS in damage.gd can break,
"stay" always stays, "ramp" is an unseen slope over stairs. Material names are the texture names of kit.gd.
The light painted into the corners is baked here with rays, so things sit on the ground and rooms have dark corners.
"""
import json
import math
import pathlib
import re
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = pathlib.Path(__file__).resolve().parent.parent
WORDS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SKINS = {m[0]: (m[1], float(m[2]), m[3]) for m in re.findall(r'"(\w+)": \["(\w+)", ([\d.]+)(?:, "(\w+)")?\]', (ROOT / "game/scripts/kit.gd").read_text())}
GRAIN = ("wood", "poles")
INNER = dict(re.findall(r'"(\w+)": "(\w+)"', re.search(r"const INNER := \{(.*?)\}", (ROOT / "game/scripts/map.gd").read_text(), re.S)[1]))
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
UP = Vector((0, 1, 0))

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()


def V(x, y, z):
    return Vector((x, y, z))


def at(x=0.0, y=0.0, z=0.0, turn=0.0, tilt=0.0, lean=0.0):
    """A place: turned round y, then tilted round x and leaned round z."""
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Rotation(lean, 4, "Z")


def metres(skin):
    return 1.0 if skin.startswith("#") else SKINS[skin][1]


def dim(y):
    return 0.74 + 0.26 * y / 3.3  # the same light as the walls in map.gd, so broken walls still match


class Part:
    def __init__(self, kind, place, data):
        self.kind, self.place, self.data = kind, place, data
        self.faces = []  # (points, uvs, lights, normals, skin)


class Building:
    all = {}

    def __init__(self, name, shift=(0.0, 0.0)):
        self.name, self.parts, self.home = name, [], at(shift[0], 0, shift[1])
        self.info = {"doors": [], "loot": [], "guns": [], "climbs": [], "also": [], "taps": [], "prints": []}
        Building.all[name] = self
        self.part("stay")

    # ------------------------------------------------------------------ parts
    def part(self, kind, place=None, **data):
        """What comes next belongs to a new part. place moves its own zero point."""
        self.now = Part(kind, place or Matrix(), data)
        self.parts.append(self.now)
        return self.now

    def face(self, points, skin, mid=None, uvs=None, lights=None, normals=None):
        """A flat polygon that looks away from mid. Without uvs the texture is laid over it in metres."""
        points = [Vector(p) for p in points]
        n = (points[1] - points[0]).cross(points[2] - points[0])
        if n.length < 1e-9:
            n = (points[2] - points[0]).cross(points[-1] - points[0])
        n.normalize()
        lights = list(lights or [1.0] * len(points))
        if mid is not None and n.dot(sum(points, Vector((0, 0, 0))) / len(points) - Vector(mid)) < 0:
            n = -n
            points.reverse()
            lights.reverse()
            uvs = list(reversed(uvs)) if uvs else None
            normals = list(reversed(normals)) if normals else None
        if uvs is None:
            big = metres(skin) or 1.0
            if abs(n.y) > 0.7:
                uvs = [(p.x / big, p.z / big) for p in points]
            else:
                across = UP.cross(n).normalized()
                uvs = [(p.dot(across) / big, -p.y / big) for p in points]
        self.now.faces.append((points, uvs, lights, normals or [n] * len(points), skin))

    def foot(self, m, wide, deep, y0, y1):
        """Remembers what a walking person bumps into, for map.blocked()."""
        if self.now.kind in ("wall", "ramp") or "soft" in self.now.data:
            return
        w = self.home @ self.now.place @ m
        y0, y1 = (w @ V(0, y0, 0)).y, (w @ V(0, y1, 0)).y
        if min(y0, y1) < 1.9 and max(y0, y1) > 0.5:
            c, way = w @ V(0, 0, 0), w.to_3x3() @ V(1, 0, 0)
            self.info["prints"].append([round(v, 3) for v in (c.x, c.z, wide / 2, deep / 2, math.atan2(-way.z, way.x))])

    def plank(self, skin, wide, tall):
        big = metres(skin)
        a = (1.0, 1.0) if big == 0 else (wide / big, tall / big)
        if skin in GRAIN and wide > tall:
            return [(0, 0), (0, a[0]), (a[1], a[0]), (a[1], 0)]
        return [(0, 0), (a[0], 0), (a[0], -a[1]), (0, -a[1])]

    def box(self, m, size, skin, top=None, under=None, bottom=False, sides="blfr", low=1.0, high=1.0, taper=1.0):
        """Stands on its own zero point. sides: b back, r right, f front, l left. Leave out what nobody sees."""
        w, h, d = size[0] / 2, size[1], size[2] / 2
        self.foot(m, size[0], size[2], 0, h)
        p = [m @ V(x * w * k, y, z * d * k) for y, k in ((0, 1.0), (h, taper)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        mid = m @ V(0, h / 2, 0)
        for i, s in enumerate("brfl"):
            if s in sides:
                j = (i + 1) % 4
                self.face([p[i], p[j], p[j + 4], p[i + 4]], skin, mid, self.plank(skin, size[2] if i % 2 else size[0], h), [low, low, high, high])
        if top != "":
            self.face(p[4:], top or skin, mid, None if metres(top or skin) and not (top or skin) in GRAIN else self.plank(top or skin, size[0], size[2]), [high] * 4)
        if bottom or under:
            self.face(p[:4], under or skin, mid, self.plank(under or skin, size[0], size[2]), [low] * 4)

    def slab(self, x0, x1, z0, z1, y0, y1, skin="wood", top="floor", under="poles", sides="blfr"):
        """A floor or roof: poles below, stone on top."""
        self.box(at((x0 + x1) / 2, y0, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), skin, top, under, True, sides)

    def tube(self, m, r0, r1, h, n, skin, lid=None, low=1.0, high=1.0, turn=0.0, arc=1.0, rounds=None):
        """A round thing, a cone when r1 is 0. Soft light all round."""
        big = metres(skin)
        along = m.to_3x3() @ UP
        if abs(along.y) < 0.3:  # lying down
            c = m @ V(0, h / 2, 0)
            self.foot(at(c.x, c.y, c.z, math.atan2(-along.z, along.x)), h, r0 * 2, -r0, r0)
        else:
            self.foot(m, r0 * 1.8, r0 * 1.8, 0, h)
        rounds = rounds or (1.0 if big == 0 else max(round(math.tau * max(r0, r1) / big), 1))
        tall = 1.0 if big == 0 else h / big
        a, b, out = [], [], []
        for i in range(n + 1):
            t = math.tau * (i / n * arc) + turn
            d = V(math.cos(t), 0, math.sin(t))
            a.append(m @ (d * r0))
            b.append(m @ (d * r1 + UP * h))
            out.append((m.to_3x3() @ (d * h + UP * (r0 - r1))).normalized())
        mid = m @ V(0, h * 0.4, 0)
        for i in range(n):
            j, u, v = i + 1, i * rounds / n, (i + 1) * rounds / n
            if r1 > 0:
                self.face([a[i], a[j], b[j], b[i]], skin, mid, [(u, 0), (v, 0), (v, -tall), (u, -tall)], [low, low, high, high], [out[i], out[j], out[j], out[i]])
            else:
                self.face([a[i], a[j], b[i]], skin, mid, [(u, 0), (v, 0), ((u + v) / 2, -tall)], [low, low, high], [out[i], out[j], (out[i] + out[j]).normalized()])
        if lid and r1 > 0:
            self.face(b[:n], lid, mid, [(0.5 + 0.5 * math.cos(math.tau * i / n), 0.5 + 0.5 * math.sin(math.tau * i / n)) for i in range(n)] if metres(lid) == 0 else None, [high] * n)

    # ------------------------------------------------------------------ walls
    def wall(self, a, b, y=0.0, tall=3.3, holes=(), skin="plaster", foot=None, shutter="shutter", door="wood", beam=2.9):
        """From a to b, outdoors on the right hand side when you walk from b to a. holes: [where, wide, bottom, top, look]."""
        foot = foot or skin
        a, b = Vector((a[0], a[1])), Vector((b[0], b[1]))
        way = (b - a).normalized()
        place = at(a.x, y, a.y, -math.atan2(way.y, way.x))
        self.wall_look = (skin, foot, beam)
        x = -0.175
        for h in list(holes) + [None]:
            stop = h[0] - h[1] / 2 if h else (b - a).length + 0.175
            if stop - x > 0.01:
                self.panel(place, x, stop, 0.0, tall)
            if h:
                x = stop + h[1]
                look = h[4] if len(h) > 4 else ""
                if h[2] > 0:
                    self.panel(place, stop, x, 0.0, h[2])
                if look == "arch":
                    self.arch(place, stop, x, h[3], tall)
                else:
                    self.panel(place, stop, x, h[3], tall)
                    self.opening(place, stop, x, h[2], h[3], shutter if h[2] > 0 else door, look)

    def panel(self, place, x0, x1, y0, y1):
        skin, foot, beam = self.wall_look
        self.part("wall", place, x0=x0, x1=x1, y0=y0, y1=y1, skin=skin, foot=foot, beam=beam)
        if foot == skin:
            self.sheet(x0, x1, y0, y1, 0.175, skin)
        else:
            if y0 < 1.65:
                self.sheet(x0, x1, y0, min(y1, 1.65), 0.175, foot)
            if y1 > 1.65:
                self.sheet(x0, x1, max(y0, 1.65), y1, 0.175, skin)
        self.sheet(x0, x1, y0, y1, -0.175, INNER.get(skin, "plaster"))

    def sheet(self, x0, x1, y0, y1, z, skin, lights=None, uvs=None):
        """An upright rectangle that looks along +z when z is positive, or -z."""
        big = metres(skin)
        p = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        uvs = uvs or ([(x / big, -y / big) for x, y in p] if big else [((x - x0) / (x1 - x0), 1 - (y - y0) / (y1 - y0)) for x, y in p])
        self.face([(x, y, z) for x, y in p], skin, ((x0 + x1) / 2, (y0 + y1) / 2, z - math.copysign(1, z)), uvs, lights or [dim(y0), dim(y0), dim(y1), dim(y1)])

    def opening(self, place, x0, x1, y0, y1, leaf, look=""):
        """The lining of a window or door, with shutters or an open door."""
        self.part("frame", place @ at((x0 + x1) / 2, (y0 + y1) / 2, 0), hole_x=(x1 - x0) / 2, hole_y=(y1 - y0) / 2)
        w, h, k = (x1 - x0) / 2, (y1 - y0) / 2, 0.2
        c = [(-w, -h), (w, -h), (w, h), (-w, h)]
        for i in range(4):
            if i == 0 and y0 == 0:
                continue
            p, q = c[i], c[(i + 1) % 4]
            self.face([(p[0], p[1], -k), (q[0], q[1], -k), (q[0], q[1], k), (p[0], p[1], k)], "wood", (p[0] * 2 + q[0] * 2, p[1] * 2 + q[1] * 2, 0), self.plank("wood", 2 * (w if i % 2 == 0 else h), 0.4), [0.8] * 4)
        if not leaf or look == "bare":
            return
        self.part("frame", place @ at((x0 + x1) / 2, (y0 + y1) / 2, 0), soft=1)
        if y0 > 0:
            for s in (-1, 1):  # flat shutters, a little open
                m = at(s * w, -h - 0.03, 0.20, -0.28 * s)
                self.face([m @ V(0, 0, 0), m @ V(s * w, 0, 0), m @ V(s * w, 2 * h + 0.06, 0), m @ V(0, 2 * h + 0.06, 0)], leaf, m @ V(0, h, -1), [(0, 1), (1, 1), (1, 0), (0, 0)], [0.9, 0.9, 1, 1])
        else:
            for s in ((-1, 1) if look == "double" else (-1,)):
                long = w * (0.96 if look == "double" else 1.84)
                m = at(s * w, -h + 0.07, 0.2, (math.pi + 0.42) if s < 0 else -0.42)
                self.box(m @ at(long / 2, 0, 0), (long, 2 * h - 0.2, 0.07), leaf, "wood", low=0.85, sides="fr")

    def arch(self, place, x0, x1, top, tall, steps=4):
        """An open round arch: the stone above it, and the inside of the opening."""
        skin, foot, beam = self.wall_look
        r, mid = (x1 - x0) / 2, (x0 + x1) / 2
        curve = [(mid - r * math.cos(math.pi * i / steps), top - r + r * math.sin(math.pi * i / steps)) for i in range(steps + 1)]
        self.part("arch", place @ at(mid, 0, 0))
        big = metres(skin)
        for z, s in ((0.175, skin), (-0.175, INNER.get(skin, "plaster"))):
            half = steps // 2
            corners = [(x0, tall)] * half + [(x1, tall)] * half
            tris = [(corners[i], curve[i], curve[i + 1]) for i in range(steps)] + [((x0, tall), curve[half], (x1, tall))]
            for t in tris:
                self.face([(x - mid, y, z) for x, y in t], s, (0, tall / 2, z - math.copysign(1, z)), [(x / big, -y / big) for x, y in t], [dim(y) for x, y in t])
        for i in range(steps):
            (xa, ya), (xb, yb) = curve[i], curve[i + 1]
            self.face([(xa - mid, ya, -0.175), (xb - mid, yb, -0.175), (xb - mid, yb, 0.175), (xa - mid, ya, 0.175)], skin, (xa + xb - 2 * mid, (ya + yb) * 2 - top, 0), self.plank(skin, 0.35, 0.7), [0.72] * 4)
        for x in (x0, x1):
            self.foot(at(x - mid), 0.1, 0.35, 0, 1)
        for x in (x0, x1):  # the sides go with the stone next to them, but they are only two flat faces
            self.face([(x - mid, 0, -0.175), (x - mid, 0, 0.175), (x - mid, top - r, 0.175), (x - mid, top - r, -0.175)], foot, ((x - mid) * 2, 0.5, 0), [(0, 0), (0.35 / big, 0), (0.35 / big, -(top - r) / big), (0, -(top - r) / big)], [0.72, 0.72, 0.82, 0.82])

    # ----------------------------------------------------------------- stairs
    def stairs(self, m, wide, rise, run, steps, skin="stone", top="floor", solid=True, show="lr", deep=0.6, landing=0.0):
        """Goes up from its zero point towards -z. The steps are only for the eye, an unseen slope carries people."""
        h, s = rise / steps, run / steps
        self.part("stay", soft=1)
        w = wide / 2
        base = -0.25 if solid else 0.0
        for i in range(steps):
            z0, z1, y = -i * s, -(i + 1) * s, (i + 1) * h
            self.face([m @ V(-w, y - h if i else base, z0), m @ V(w, y - h if i else base, z0), m @ V(w, y, z0), m @ V(-w, y, z0)], skin, m @ V(0, y - h, z0 - 1), self.plank(skin, wide, h), [0.70, 0.70, 0.95, 0.95])
            self.face([m @ V(-w, y, z0), m @ V(w, y, z0), m @ V(w, y, z1), m @ V(-w, y, z1)], top, m @ V(0, y - 1, z0), None, [1.0, 1.0, 0.8, 0.8])
        # a board along each side covers the ends of the steps
        line = [(0, base), (0, h + 0.04), (-run + s, rise + 0.04), (-run, rise + 0.04)] + ([(-run, base)] if solid else [(-run, rise - 0.34), (-1.2 * s, 0)])
        big = metres(skin)
        for k, side in ((-1, "l"), (1, "r")):
            if side in show:
                uv = [(y / big, z / big) if skin == "wood" else (z / big, -y / big) for z, y in line]
                self.face([m @ V(k * (w + 0.02), y, z) for z, y in line], skin, m @ V(0, rise * 0.4, -run * 0.6), uv, [0.72 + 0.28 * max(y, 0) / rise if solid else 0.95 for z, y in line])
        if not solid:
            self.face([m @ V(-w, 0, -1.2 * s), m @ V(w, 0, -1.2 * s), m @ V(w, rise - 0.30, -run), m @ V(-w, rise - 0.30, -run)], "poles" if skin == "wood" else skin, m @ V(0, rise, -run / 2), None, [0.6] * 4)
        # the unseen slope, closed all round so nobody gets inside it
        self.part("ramp")
        z0, z1 = 0.5 * s + deep, -run + 0.5 * s
        y0 = -deep * rise / run
        low = (lambda y, z: y0 - 0.05) if solid else (lambda y, z: y - 0.42)
        line = [(y0, z0), (rise, z1), (rise, -run - landing)]
        for (ya, za), (yb, zb) in zip(line, line[1:]):
            self.face([m @ V(-w, ya, za), m @ V(w, ya, za), m @ V(w, yb, zb), m @ V(-w, yb, zb)], "plain")
            self.face([m @ V(-w, low(ya, za), za), m @ V(w, low(ya, za), za), m @ V(w, low(yb, zb), zb), m @ V(-w, low(yb, zb), zb)], "plain")
            for k in (-w, w):
                self.face([m @ V(k, low(ya, za), za), m @ V(k, low(yb, zb), zb), m @ V(k, yb, zb), m @ V(k, ya, za)], "plain")
        near, far = 0.45 * run / rise, run if solid else min(run, 2.2 * run / rise)
        self.now = Part("stay", Matrix(), {})
        self.foot(m @ at(0, 0, -(near + far) / 2), wide, far - near, 0, 1)
        self.climb(m @ V(0, 0, 0.55), m @ V(0, rise, -run - 0.45))

    # ------------------------------------------------------------- the things
    def spot(self, p):
        return [round(c, 3) for c in self.home @ Vector(p)]

    def climb(self, foot, top):
        self.info["climbs"].append([self.spot(foot), self.spot(top)])

    def door(self, outside, inside):
        self.info["doors"].append([self.spot(outside), self.spot(inside)])

    def loot(self, kind, x, y, z, turn=0.0):
        self.info["loot"].append([kind] + self.spot((x, y, z)) + [turn])

    def gun(self, x, y, z):
        self.info["guns"].append(self.spot((x, y + 0.05, z)))

    def crate(self, x, y, z, size=0.8, turn=0.0, top="crate", inside=1):
        self.part("crate", at(x, y, z, turn), inside=inside)
        self.box(at(), (size, size, size), "crate", top, low=0.75)

    def sack(self, x, y, z, turn=0.0, tall=0.55):
        self.part("basket", at(x, y, z, turn), inside=1)
        self.box(at(), (0.62, tall, 0.46), "sack", low=0.7, taper=0.72)

    def barrel(self, x, y, z, skin="tank", lid="#4a5a58"):
        self.part("barrel", at(x, y, z), inside=1)
        self.tube(at(), 0.31, 0.31, 0.92, 7, skin, lid, 0.7, 1.0, rounds=1.0)

    def rug(self, x, y, z, wide, deep, skin="rug_red", turn=0.0):
        self.part("stay", at(x, y + 0.02, z, turn), soft=1, inside=1)
        w, d = wide / 2, deep / 2
        self.face([(-w, 0, -d), (w, 0, -d), (w, 0, d), (-w, 0, d)], skin, (0, -1, 0), [(0, 0), (1, 0), (1, 1), (0, 1)] if metres(skin) == 0 else None, [0.95] * 4)

    def table(self, x, y, z, wide, deep, turn=0.0, cloth=None, goods=None):
        self.part("bench", at(x, y, z, turn), inside=1)
        if cloth:
            self.box(at(), (wide, 0.86, deep), cloth, "wood", low=0.7, high=0.95)
        else:
            self.plankway(wide, 0.86, deep)
        if goods:
            self.box(at(0, 0.86, 0), (wide * 0.86, 0.13, deep * 0.72), "wood", goods, sides="fb")

    def plankway(self, wide, tall, deep):
        """A thick plank on two boards: tables and benches."""
        self.foot(at(), wide, deep, 0, tall + 0.1)
        self.box(at(0, tall - 0.08, 0), (wide, 0.08, deep), "wood", sides="fb", under="wood")
        for s in (-1, 1):
            x, d = s * (wide / 2 - 0.10), deep / 2 - 0.04
            self.face([(x, 0, -d), (x, 0, d), (x, tall, d), (x, tall, -d)], "wood", (0, tall / 2, 0), None, [0.6, 0.6, 0.85, 0.85])

    def rail(self, x0, z0, x1, z1, y, tall=0.85, thick=0.10, skin="frieze", kind="rail", top=None, ends=False, **more):
        """A low wall round a roof or balcony. Friezes repeat every so many metres."""
        a, b = Vector((x0, z0)), Vector((x1, z1))
        long, way = (b - a).length, (b - a).normalized()
        self.part(kind, at((x0 + x1) / 2, y, (z0 + z1) / 2, -math.atan2(way.y, way.x)), **more)
        self.foot(at(), long, thick, 0, tall)
        k = max(round(long / (tall * 1.5)), 1)
        for z in (-thick / 2, thick / 2):
            uv = [(0, 1), (k, 1), (k, 0), (0, 0)] if skin in ("frieze", "shutter", "crate") else None
            self.face([(-long / 2, 0, z), (long / 2, 0, z), (long / 2, tall, z), (-long / 2, tall, z)], skin, (0, tall / 2, 0), uv, [0.8, 0.8, 1.0, 1.0])
        w = thick / 2
        self.face([(-long / 2, tall, -w), (long / 2, tall, -w), (long / 2, tall, w), (-long / 2, tall, w)], top or ("lime" if skin == "frieze" else skin if skin != "shutter" else "wood"), (0, 0, 0))
        for x in (-long / 2, long / 2) if ends else ():
            self.face([(x, 0, -w), (x, 0, w), (x, tall, w), (x, tall, -w)], top or ("lime" if skin == "frieze" else skin if skin != "shutter" else "wood"), (0, tall / 2, 0), None, [0.8, 0.8, 1, 1])

    def sign(self, m, wide, row, thick=0.08):
        """One of the four painted signs: 0 fuel, 1 school, 2 market, 3 water."""
        tall = wide / 4
        self.part("frame", m, soft=1)
        self.box(at(), (wide, tall, thick), "wood", "", sides="lr")
        for z in (thick / 2, -thick / 2):
            s = 1 if z > 0 else -1
            self.face([(-wide / 2 * s, 0, z), (wide / 2 * s, 0, z), (wide / 2 * s, tall, z), (-wide / 2 * s, tall, z)], "signs", (0, tall / 2, 0), [(0, (row + 1) / 4 - 0.002), (1, (row + 1) / 4 - 0.002), (1, row / 4 + 0.002), (0, row / 4 + 0.002)], [1] * 4)

    def awning(self, x0, x1, z0, z1, y0, y1, skin="cloth", posts=True, y=0.0):
        """Cloth on two poles, higher at the wall (z0, y1) than at the front (z1, y0)."""
        self.part("awning", at((x0 + x1) / 2, 0, (z0 + z1) / 2), soft=1)
        w, d = (x1 - x0) / 2, (z1 - z0) / 2
        big = metres(skin)
        self.face([(-w, y1, -d), (w, y1, -d), (w, y0, d), (-w, y0, d)], skin, (0, -9, 0), [(0, 0), (2 * w / big, 0), (2 * w / big, 2 * d / big), (0, 2 * d / big)], [0.9, 0.9, 1.05, 1.05])
        self.face([(-w, y0, d), (w, y0, d), (w, y0 - 0.26, d + 0.02), (-w, y0 - 0.26, d + 0.02)], skin, (0, y0, d - 1), [(0, 0), (2 * w / big, 0), (2 * w / big, 0.16), (0, 0.16)], [1, 1, 0.85, 0.85])
        if posts:
            for s in (-1, 1):
                self.tube(at(s * (w - 0.08), y, d - 0.08), 0.06, 0.06, y0 - y, 3, "wood")

    def floor(self, x0, x1, z0, z1, skin="stone"):
        self.part("stay")
        self.box(at((x0 + x1) / 2, -1.6, (z0 + z1) / 2), (x1 - x0, 1.66, z1 - z0), skin, "floor", low=0.7, high=0.85)


# ==================================================================== the coral stone house
def coral_house():
    b = Building("coral_house")
    w, d, up, roof = 4.0, 3.5, 3.55, 7.10
    b.floor(-4.3, 4.3, -3.8, 3.8)
    low = dict(skin="coral", foot="coral", door="carved")
    b.wall((-w, d), (w, d), holes=[(2.5, 1.1, 1.2, 2.3), (4.9, 1.8, 0, 2.75, "double"), (7.0, 1.0, 1.2, 2.3)], **low)
    b.wall((w, d), (w, -d), holes=[(3.5, 1.2, 1.2, 2.3)], **low)
    b.wall((w, -d), (-w, -d), holes=[(2.4, 1.4, 0, 2.6)], **low)
    b.wall((-w, -d), (-w, d), **low)
    high = dict(skin="lime", foot="lime", door="carved", y=up)
    b.wall((-w, d), (w, d), holes=[(2.5, 1.1, 1.0, 2.3), (4.9, 1.5, 0, 2.6)], **high)
    b.wall((w, d), (w, -d), holes=[(1.9, 1.1, 1.0, 2.3), (5.1, 1.1, 1.0, 2.3)], **high)
    b.wall((w, -d), (-w, -d), holes=[(2.4, 1.1, 1.0, 2.3), (5.6, 1.1, 1.0, 2.3)], **high)
    b.wall((-w, -d), (-w, d), holes=[(3.5, 0.9, 1.6, 2.6)], **high)
    for y in (3.3, 6.85):  # floors with a hole for the stairs
        b.part("stay")
        b.slab(-2.55, 4.25, -3.75, 3.75, y, y + 0.25)
        b.slab(-4.25, -2.55, 2.3, 3.75, y, y + 0.25, sides="blf")
        b.slab(-4.25, -2.55, -3.75, -2.2, y, y + 0.25, sides="blf")
        b.slab(-4.25, -3.825, -2.2, 2.3, y, y + 0.25, sides="lr")
    b.stairs(at(-3.19, 0.06, 2.3), 1.27, 3.49, 4.5, 7, "wood", "wood", solid=False, show="r")
    b.stairs(at(-3.19, up, 2.3), 1.27, 3.55, 4.5, 7, "wood", "wood", solid=False, show="r", deep=0.1)
    b.rail(-2.48, -2.2, -2.48, 2.3, up, 0.8, 0.08, "wood", ends=True)
    b.rail(-2.48, -2.2, -2.48, 2.3, roof, 0.8, 0.08, "wood", ends=True)
    b.rail(-3.8, 2.38, -2.52, 2.38, roof, 0.8, 0.08, "wood")
    for (x0, z0, x1, z1) in ((-4.25, 3.6, 4.25, 3.6), (-4.25, -3.6, 4.25, -3.6), (-4.1, -3.45, -4.1, 3.45), (4.1, -3.45, 4.1, 3.45)):
        b.rail(x0, z0, x1, z1, roof, 0.75, 0.28)
    b.part("stay")  # the balcony over the door
    b.slab(-1.3, 3.1, 3.75, 5.05, 3.3, up, "wood", "wood")
    for x in (-1.1, 2.9):
        b.box(at(x, 2.75, 4.0, 0, 0.72), (0.14, 1.05, 0.14), "wood", "")
    for (x0, z0, x1, z1) in ((-1.3, 5.0, 3.1, 5.0), (-1.25, 3.75, -1.25, 4.95), (3.05, 3.75, 3.05, 4.95)):
        b.rail(x0, z0, x1, z1, up, 0.9, 0.07, "shutter")
    b.awning(-1.0, 3.4, -2.6, 0.6, 9.0, 9.5, "teal", y=roof)
    b.part("awning", at(1.2, roof, -2.5), soft=1)
    for x in (-2.1, 2.1):
        b.tube(at(x), 0.06, 0.06, 2.36, 3, "wood")
    b.rug(0.9, 0.06, 0.4, 2.6, 1.8, "rug_blue")
    b.rug(0.9, up, 0.2, 2.6, 1.8, "rug_red")
    b.rug(1.2, roof, -1.0, 2.4, 1.6, "mat")
    b.table(0.0, 0.06, -2.75, 1.7, 0.8, 0, None, None)
    b.crate(-3.1, 0.06, -0.9, 0.75, 0.2)
    b.sack(-1.75, 0.06, -2.9, 0.3)
    b.barrel(-1.9, roof, 2.9)
    b.crate(3.4, roof, 2.8, 0.7, 0.3)
    b.door((0.9, 0.3, 6.4), (0.9, 0.3, 1.0))
    b.door((1.6, 0.3, -6.2), (1.7, 0.3, -1.6))
    b.loot("chest", 3.03, 0.06, -2.6, -0.5)
    b.loot("drawers", 3.42, 0.06, 1.9, -math.pi / 2)
    b.loot("bed", 3.0, up, -0.1, 0.0)
    b.loot("chest", -1.2, up, -2.8, 0.15)
    b.gun(0.9, 0.09, 0.4)
    b.gun(1.2, roof + 0.02, -1.0)
    b.info.update(size=[8.6, 7.6], half=6.6, clear=7.6)


# ============================================================================ the market hall
def market():
    b = Building("market")
    w, d = 6.5, 4.0
    b.floor(-6.8, 6.8, -4.3, 4.3)
    skin = dict(skin="lime", foot="plaster_low2")
    bays = [(1.8 + i * 3.133, 2.3, 0, 2.8, "arch") for i in range(4)]
    b.wall((-w, d), (w, d), holes=bays, **skin)
    b.wall((w, d), (w, -d), holes=[(4.0, 2.3, 0, 2.8, "arch")], **skin)
    b.wall((w, -d), (-w, -d), holes=bays, **skin)
    b.wall((-w, -d), (-w, d), holes=[(4.0, 2.3, 0, 2.8, "arch")], **skin)
    b.part("stay")
    b.slab(-6.75, 6.75, -4.25, 4.25, 3.3, 3.55)
    for x in (-2.1, 2.1):
        b.box(at(x, 0.05, 0), (0.30, 2.95, 0.30), "wood", "", low=0.7)
        b.box(at(x, 3.0, 0), (0.26, 0.3, 8.0), "wood", "", sides="lr", bottom=True)
    for (x0, z0, x1, z1) in ((-6.75, 4.12, 6.75, 4.12), (-6.75, -4.12, 6.75, -4.12), (-6.62, -4.0, -6.62, 4.0), (6.62, -2.4, 6.62, 4.0)):
        b.rail(x0, z0, x1, z1, 3.55, 0.7, 0.26, ends=x0 == 6.62)
    b.stairs(at(7.5, 0, 2.3), 1.3, 3.55, 4.9, 7, "lime", show="r")
    b.part("stay")
    b.box(at(7.5, -0.3, -3.2), (1.3, 3.85, 1.2), "lime", "floor", low=0.75, sides="rb")
    b.sign(at(0, 3.62, 4.32), 3.4, 2)
    b.awning(-6.1, -3.3, 4.2, 6.0, 2.35, 2.9, "cloth")
    b.awning(3.3, 6.1, 4.2, 6.0, 2.35, 2.9, "teal")
    b.table(-4.7, 0.06, 1.6, 2.2, 0.9, 0.0, "blanket", "fruit")
    b.table(-4.4, 0.06, -1.8, 2.2, 0.9, 0.0, "teal", "straw")
    b.table(4.7, 0.06, 1.5, 2.2, 0.9, 0.0, "cloth", "fruit")
    b.table(0.0, 0.06, 0.2, 2.4, 1.0, 0.0, None, "rug_blue")
    for (x, y, z, t) in ((4.0, 0.06, -1.4, 0.2), (4.7, 0.06, -1.1, 1.3), (4.05, 0.61, -1.36, 0.7), (-0.6, 0.06, 2.7, 0.4), (0.4, 0.06, -2.7, 2.0)):
        b.sack(x, y, z, t)
    b.crate(-5.8, 0.06, -3.3, 0.8, 0.2)
    b.crate(2.4, 0.06, -3.1, 0.7, -0.3, "fruit")
    b.crate(-4.6, 0, 5.4, 0.7, 0.1, "fruit")
    b.crate(4.8, 0, 5.3, 0.6, 0.5, "straw")
    b.crate(5.6, 3.55, -3.2, 0.9, 0.1)
    b.door((1.57, 0.3, 6.6), (1.57, 0.3, 1.6))
    b.door((-1.57, 0.3, -6.6), (-1.57, 0.3, -1.6))
    b.door((-9.0, 0.3, 0.0), (-5.9, 0.3, 0.0))
    b.loot("chest", 5.55, 0.06, -3.1, -0.6)
    b.loot("chest", -5.55, 0.06, 3.1, 2.6)
    b.loot("chest", -5.4, 3.55, 0.0, math.pi / 2)
    b.gun(1.6, 0.06, 1.7)
    b.gun(-2.6, 0.06, -0.4)
    b.gun(0.5, 3.55, 0.5)
    b.info.update(size=[13.6, 8.6], half=9.0, clear=9.6)


# ============================================================================ the water tower
def water_tower():
    b = Building("water_tower")
    h1, h2, top = 3.2, 5.6, 8.3
    b.part("stay")
    for x in (-1, 1):
        for z in (-1, 1):
            b.box(at(x * 1.42, -1.0, z * 1.42), (0.50, top + 0.8, 0.50), "cement", "", low=0.72)
    for z in (-1, 1):
        b.box(at(0, h2 - 0.1, z * 1.42), (2.4, 0.34, 0.30), "cement", low=0.8, bottom=True, sides="fb")
        b.box(at(z * 1.42, h2 - 0.1, 0), (0.30, 0.34, 2.4), "cement", low=0.8, bottom=True, sides="lr")
    b.stairs(at(2.9, 0, 2.25, math.pi / 2), 1.1, h1, 4.6, 7, "wood", "wood", solid=False, show="lr")
    b.part("stay")
    b.slab(-2.8, -1.7, 1.7, 2.8, h1 - 0.2, h1, "wood", "wood")
    b.box(at(-2.7, -0.5, 2.7), (0.14, h1 + 0.3, 0.14), "wood", "", low=0.7)
    b.stairs(at(-2.25, h1, 1.7), 1.1, h2 - h1, 3.4, 6, "wood", "wood", solid=False, show="lr", deep=0.1)
    b.part("stay")
    b.slab(-2.8, -1.7, -2.8, -1.7, h2 - 0.2, h2, "wood", "wood")
    b.box(at(-2.7, -0.5, -2.7), (0.14, h2 + 0.3, 0.14), "wood", "", low=0.7)
    b.stairs(at(-1.7, h2, -2.25, -math.pi / 2), 1.1, top - h2, 3.4, 6, "wood", "wood", solid=False, show="lr", deep=0.1)
    b.part("stay")
    b.slab(-2.8, 2.8, -1.7, 2.8, top - 0.22, top, "wood", "wood")
    b.slab(1.7, 2.8, -2.8, -1.7, top - 0.22, top, "wood", "wood", sides="lrb")
    for (x0, z0, x1, z1) in ((-2.8, 2.75, 2.8, 2.75), (2.75, -2.8, 2.75, 2.7), (-2.75, -1.7, -2.75, 2.7)):
        b.rail(x0, z0, x1, z1, top, 0.85, 0.06, "tin")
    b.part("stay", at(0, top, 0))
    for x in (-0.8, 0.8):
        b.box(at(x), (0.26, 0.40, 2.9), "cement", "", low=0.7)
    b.tube(at(0, 0.40, 0), 1.58, 1.58, 2.7, 10, "tank", low=0.72, high=1.0, rounds=5)
    b.tube(at(0, 3.08, 0), 1.80, 0.0, 0.85, 10, "tin", low=0.9)
    b.face([V(math.cos(math.tau * i / 10) * 1.58, 0.40, math.sin(math.tau * i / 10) * 1.58) for i in range(10)], "tank", (0, 1, 0), None, [0.5] * 10)
    b.tube(at(0, -top + 0.7, 0), 0.13, 0.13, top - 0.3, 5, "tank", low=0.7)
    # the trough where people fetch water
    b.part("stay")
    b.box(at(0, -0.2, 0), (2.0, 0.82, 1.0), "cement", "", low=0.7)
    b.face([(-1.0, 0.62, -0.5), (1.0, 0.62, -0.5), (1.0, 0.62, 0.5), (-1.0, 0.62, 0.5)], "cement", (0, 0, 0))
    b.face([(-0.84, 0.63, -0.34), (0.84, 0.63, -0.34), (0.84, 0.63, 0.34), (-0.84, 0.63, 0.34)], "water", (0, 0, 0))
    b.sign(at(1.72, 1.75, 0, math.pi / 2), 2.2, 3)
    b.info["taps"].append([0.0, 0.0])
    b.barrel(2.3, 0, -1.2)
    b.barrel(2.9, 0, -0.75, "tyre", "#2a2522")
    b.crate(2.4, 0, -2.4, 0.8, 0.3)
    b.loot("chest", 2.2, top, 0.6, -math.pi / 2)
    b.gun(-2.2, top, 0.9)
    b.info.update(size=[5.6, 5.6], half=5.2, clear=6.4)


# ============================================================================ the old fort
def fort():
    b = Building("fort", (0.4, -0.3))
    H, T, up = 8.0, 1.5, 3.55
    skin = "stone"
    b.part("stay")
    foot, tall = -1.4, up + 1.4
    wall = lambda x0, x1, z0, z1, sides: b.box(at((x0 + x1) / 2, foot, (z0 + z1) / 2), (x1 - x0, tall, z1 - z0), skin, "floor", sides=sides, low=0.66)
    wall(-4.3, -1.5, H - T, H, "fbr")
    wall(1.5, H, H - T, H, "fbl")
    wall(H - T, H, -H, H - T, "lrb")
    wall(-H, -H + T, -H, 4.3, "lrb")
    wall(-H + T, 1.2, -H, -H + T, "fbr")
    wall(4.6, H - T, -H, -H + T, "fbl")
    b.slab(-1.5, 1.5, H - T, H, 2.95, up, skin, under="poles", sides="fb")
    # the gate: a round arch in front, two heavy pillars
    b.part("stay", at(0, 0, H))
    curve = [(-1.5 * math.cos(math.pi * i / 6), 1.75 + 1.2 * math.sin(math.pi * i / 6)) for i in range(7)]
    for z in (0.02,):
        for i in range(6):
            c = (-1.5, 2.96) if i < 3 else (1.5, 2.96)
            b.face([(c[0], c[1], z), (*curve[i], z), (*curve[i + 1], z)], skin, (0, 2, -1), None, [0.95] * 3)
        b.face([(-1.5, 2.96, z), (*curve[3], z), (1.5, 2.96, z)], skin, (0, 2, -1), None, [0.95] * 3)
    for x in (-1, 1):
        b.box(at(x * 2.04, foot, 0.0), (1.0, 6.3, 0.8), skin, low=0.66, taper=0.94, sides="blfr")
    # broken ends beside the gap in the back wall
    b.part("stay")
    for (x, y, z, sx, sy, t) in ((1.55, foot, -7.3, 0.9, 2.9, 0.1), (4.15, foot, -7.2, 1.1, 3.6, -0.12), (2.3, foot, -7.6, 1.0, 1.9, 0.5), (3.3, foot, -8.5, 0.9, 1.9, 0.9), (1.7, foot, -9.2, 0.8, 1.7, 0.3)):
        b.box(at(x, y, z, t, 0.05), (sx, sy, 1.3 if sx > 0.95 else 0.9), skin, low=0.66, taper=0.86)
    b.part("bench", at(2.9, up, -7.2), inside=0)  # planks over the gap
    b.box(at(0, -0.02, -0.18), (4.2, 0.07, 0.42), "wood", under="wood", bottom=True)
    b.box(at(0.1, -0.02, 0.28), (4.0, 0.07, 0.36), "wood", under="wood", bottom=True)
    # low walls on top, with teeth
    edge = 0.18
    for (x0, z0, x1, z1) in ((-4.5, H - edge, H, H - edge), (H - edge, -H, H - edge, H - 0.36), (-H + edge, -H, -H + edge, 4.5), (-H + 0.36, -H + edge, 1.0, -H + edge), (4.8, -H + edge, H - 0.36, -H + edge)):
        b.rail(x0, z0, x1, z1, up, 0.50, 0.36, skin, "block", ends=x1 == 1.0 or x0 in (4.8, -4.5))
        long = math.hypot(x1 - x0, z1 - z0)
        n = max(int(long / 3.6), 1)
        for i in range(n):
            t = (i + 0.5) / n
            b.part("block", at(x0 + (x1 - x0) * t, up + 0.5, z0 + (z1 - z0) * t, 0 if x0 != x1 else math.pi / 2))
            b.box(at(), (1.0, 0.48, 0.36), skin, sides="fb")
    # the corner tower: two rooms and a lookout
    tx, tz, r = -6.75, 6.75, 2.25
    b.part("stay")
    b.box(at(tx, -1.6, tz), (5.1, 1.66, 5.1), skin, "floor", low=0.7, high=0.85)
    look = dict(skin="coral", foot="coral", shutter=None, door="wood")
    slit = (2.25, 0.5, 1.3, 2.4)
    b.wall((tx - r, tz + r), (tx + r, tz + r), holes=[slit], **look)
    b.wall((tx + r, tz + r), (tx + r, tz - r), holes=[(3.6, 1.3, 0, 2.5)], **look)
    b.wall((tx + r, tz - r), (tx - r, tz - r), **look)
    b.wall((tx - r, tz - r), (tx - r, tz + r), holes=[slit], **look)
    look["y"] = up
    b.wall((tx - r, tz + r), (tx + r, tz + r), holes=[(2.25, 0.9, 1.0, 2.2)], **look)
    b.wall((tx + r, tz + r), (tx + r, tz - r), **look)
    b.wall((tx + r, tz - r), (tx - r, tz - r), holes=[(3.6, 1.2, 0, 2.5, "bare")], **look)
    b.wall((tx - r, tz - r), (tx - r, tz + r), holes=[(2.25, 0.9, 1.0, 2.2)], **look)
    b.part("stay")
    b.slab(tx - r - 0.25, tx + r + 0.2, tz - r - 0.2, tz + r + 0.25, 3.3, up)
    b.slab(tx - r - 0.45, tx + r + 0.30, tz - r - 0.45, tz + r + 0.45, 6.85, 7.1)
    q = r + 0.30
    for (x0, z0, x1, z1) in ((tx - q - 0.15, tz + q, tx + q + 0.15, tz + q), (tx - q, tz - q, tx - q, tz + q - 0.15), (tx - q - 0.15, tz - q, tx + q + 0.15, tz - q), (tx + q, tz - q + 0.15, tx + q, 6.55)):
        b.rail(x0, z0, x1, z1, 7.1, 0.80, 0.30, "coral", "block", ends=z1 == 6.55)
    b.stairs(at(-0.55, up, 7.12, math.pi / 2), 1.0, 7.1 - up, 3.65, 7, skin, solid=True, show="lr", deep=0.1)
    # up from the yard
    b.stairs(at(5.85, 0, 5.4), 1.3, up, 5.0, 7, skin, show="l")
    b.part("stay")
    b.box(at(5.85, -0.3, -0.25), (1.3, up + 0.3, 1.3), skin, "floor", sides="lb", low=0.7)
    # an old cannon in the yard
    b.part("stay", at(-1.2, 0, 1.2, 0.5))
    b.tube(at(0, 0.85, -0.9, 0, math.pi / 2 - 0.10), 0.27, 0.19, 2.3, 7, "#4a4a46", "#191715", 0.9, 1.0)
    for x in (-0.48, 0.48):
        b.tube(at(x - 0.06, 0.52, 0, 0, 0, -math.pi / 2), 0.52, 0.52, 0.12, 8, "wood", "wood", 0.8, 0.9)
    b.box(at(0, 0.42, -0.65, 0, 0.18), (0.42, 0.24, 1.9), "wood", low=0.8)
    b.awning(-4.6, -1.6, -6.5, -4.0, 2.3, 2.9, "cloth")
    b.rug(-3.1, 0.0, -4.75, 2.0, 1.3, "mat")
    b.crate(-0.8, 0, -5.7, 0.9, 0.1)
    b.crate(0.2, 0, -5.4, 0.7, -0.4)
    b.crate(3.4, 0, 5.8, 0.9, 0.0)
    b.barrel(2.4, 0, 5.9, "wood", "wood")
    b.barrel(-5.9, 0, 0.6, "wood", "wood")
    b.door((0, 0.3, 11.0), (0, 0.3, 4.4))
    b.door((-2.6, 0.3, 5.4), (-5.9, 0.3, 5.7))
    b.loot("chest", -7.6, 0.06, 8.0, 2.2)
    b.loot("chest", -5.6, up, 8.2, math.pi)
    b.loot("chest", -3.2, 0.0, -5.9, 0.0)
    b.loot("chest", 6.85, up, -6.8, -0.8)
    b.gun(-6.9, 0.06, 6.4)
    b.gun(-6.8, 7.1, 6.8)
    b.gun(2.4, 0.0, 0.5)
    b.gun(-6.9, up, 0.0)
    b.info.update(size=[16.0, 16.0], half=12.6, clear=12.4)


# ============================================================================ the fuel stop
def fuel_stop():
    b = Building("fuel_stop")
    x0, x1, z0, z1 = -6.6, -1.8, -4.4, -0.4
    b.floor(x0 - 0.3, x1 + 0.3, z0 - 0.3, z1 + 0.3, "cement")
    skin = dict(skin="cement", foot="plaster_low2")
    b.wall((x0, z1), (x1, z1), holes=[(1.4, 1.5, 0, 2.6), (3.5, 1.3, 1.1, 2.3)], **skin)
    b.wall((x1, z1), (x1, z0), holes=[(2.0, 1.5, 1.1, 2.3, "bare")], **skin)
    b.wall((x1, z0), (x0, z0), holes=[(1.3, 1.3, 0, 2.5)], **skin)
    b.wall((x0, z0), (x0, z1), holes=[(2.0, 1.1, 1.2, 2.3)], **skin)
    b.part("stay")
    b.slab(x0 - 0.45, x1 + 0.45, z0 - 0.45, z1 + 0.9, 3.3, 3.46, "tin", "tin", "poles")
    for z in (z0 + 0.6, z1 - 0.4):  # stones keep the roof down
        b.box(at(x0 + 1.4 + z * 0.3, 3.46, z, z), (0.45, 0.26, 0.35), "stone")
    # the roof over the pumps
    b.part("stay")
    b.slab(-0.9, 6.7, -1.2, 3.8, 3.75, 4.10, "#b9503a", "tin", "tin")
    for x in (0.0, 5.8):
        b.box(at(x, 0, 1.3), (0.28, 3.75, 0.28), "tank", "", low=0.7)
    b.box(at(2.9, -0.3, 1.3), (4.4, 0.44, 1.1), "cement", low=0.8)
    b.sign(at(2.9, 3.62, 3.86), 2.6, 0)
    for x in (1.7, 4.1):  # the old pumps
        b.part("pump", at(x, 0.14, 1.3))
        b.box(at(), (0.72, 1.25, 0.46), "#b04a34", low=0.75)
        b.box(at(0, 1.25, 0), (0.80, 0.50, 0.52), "truck")
        for z in (-0.27, 0.27):
            b.face([(-0.28, 1.34, z), (0.28, 1.34, z), (0.28, 1.66, z), (-0.28, 1.66, z)], "#26302f", (0, 1.5, 0))
            b.face([(-0.24, 0.45, z * 0.87), (0.24, 0.45, z * 0.87), (0.24, 0.95, z * 0.87), (-0.24, 0.95, z * 0.87)], "#e8dcc0", (0, 0.7, 0))
        b.box(at(0.44, 0.75, 0, 0, 0, 0.2), (0.10, 0.42, 0.10), "#2a2623", bottom=True)
    for (x, y, z, n) in ((-0.9, 0, -2.6, 3), (-0.2, 0, -3.4, 2), (-0.7, 0, 0.2, 1)):  # tyres
        b.part("tyres", at(x, y, z), inside=1)
        for i in range(n):
            b.tube(at(0.05 * (i % 2), i * 0.27, 0.04 * i), 0.46, 0.46, 0.26, 8, "tyre", "#1b1816" if i == n - 1 else None, 0.8, 1.0, rounds=3)
    b.barrel(-1.15, 0, -4.2, "tank", "#4a5a58")
    b.barrel(0.55, 0, -4.4, "truck", "#8a4a27")
    b.table(-2.5, 0.06, -2.05, 1.7, 0.8, math.pi / 2, None, None)
    b.crate(-5.93, 0.06, -3.75, 0.8, 0.1)
    b.crate(-5.98, 0.86, -3.78, 0.55, 0.5)
    b.rug(-4.4, 0.06, -2.2, 1.9, 1.3, "blanket", 0.2)
    b.info["also"].append(["truck", 4.1, -3.4, 1.9])
    b.door((-5.2, 0.3, 2.4), (-5.2, 0.3, -1.6))
    b.door((-3.1, 0.3, -7.0), (-3.1, 0.3, -3.6))
    b.loot("drawers", -6.05, 0.06, -1.32, math.pi / 2)
    b.loot("chest", -4.65, 0.06, -3.76, 0.0)
    b.gun(-4.4, 0.08, -2.2)
    b.gun(2.9, 0.14, 1.3)
    b.info.update(size=[13.4, 9.0], half=8.4, clear=9.2)


def truck():
    """A pickup that will never drive again. Its nose points to +z."""
    b = Building("truck")
    b.part("stay", at(0, 0, 0, 0, 0.03, 0.05))
    glass = "#2c3a3c"
    b.box(at(0, 0.52, 1.72), (1.72, 0.58, 1.25), "truck", low=0.75, taper=0.97)  # bonnet
    b.box(at(0, 0.52, 0.42), (1.80, 0.66, 1.45), "truck", "", low=0.75)
    low, high = [(-0.90, 1.18, 1.14), (0.90, 1.18, 1.14), (0.90, 1.18, -0.30), (-0.90, 1.18, -0.30)], [(-0.74, 1.86, 0.62), (0.74, 1.86, 0.62), (0.74, 1.86, -0.20), (-0.74, 1.86, -0.20)]
    mid = (0, 1.4, 0.4)
    for i in range(4):  # windows all round
        j = (i + 1) % 4
        b.face([low[i], low[j], high[j], high[i]], glass, mid, None, [0.8, 0.8, 1.15, 1.15])
    for (p, q) in ((0, 0), (1, 1), (2, 2), (3, 3)):  # window posts
        a, c = Vector(low[p]), Vector(high[q])
        s = 0.09 if a.x > 0 else -0.09
        b.face([a + V(0, 0, 0.01), a + V(-s, 0, 0.02 if a.z > 0 else -0.02), c + V(-s, 0, 0.02 if a.z > 0 else -0.02), c + V(0, 0, 0.01)], "truck", mid)
    b.face(high, "truck", mid)
    b.box(at(0, 0.52, -1.32), (1.70, 0.16, 2.05), "truck", "tin", low=0.7, sides="lrb")  # the bed
    for (x, z, w_, turn) in ((-0.86, -1.32, 2.05, math.pi / 2), (0.86, -1.32, 2.05, math.pi / 2)):
        b.box(at(x, 0.52, z, turn), (w_, 0.72, 0.06), "truck", low=0.75)
    b.box(at(0, 0.40, -2.42, 0, -1.9), (1.60, 0.62, 0.05), "truck", bottom=True)  # the tailgate hangs open
    b.face([(-0.72, 0.62, 2.36), (0.72, 0.62, 2.36), (0.72, 0.98, 2.345), (-0.72, 0.98, 2.345)], "#241f1c", (0, 0.8, 0))
    for x in (-0.62, 0.62):
        b.face([(x - 0.15, 0.70, 2.38), (x + 0.15, 0.70, 2.38), (x + 0.15, 0.94, 2.365), (x - 0.15, 0.94, 2.365)], "#efe4b8" if x > 0 else "#15110f", (0, 0.8, 0))
    b.box(at(0, 0.38, 2.42), (1.84, 0.20, 0.14), "#6b6459", bottom=True)
    b.part("stay")
    for (x, z, flat) in ((-0.78, 1.65, 0), (0.78, 1.65, 1), (0.78, -1.35, 0)):  # the fourth wheel is gone
        r = 0.30 if flat else 0.40
        b.tube(at(x - 0.13, r - 0.02, z, 0, 0, -math.pi / 2), 0.40, 0.40, 0.26, 8, "tyre", "#8b8272" if x > 0 else None, 0.85, 0.85, rounds=3)
        if x < 0:
            b.face([(x - 0.135, r - 0.02 + 0.40 * math.sin(math.tau * i / 8), z + 0.40 * math.cos(math.tau * i / 8)) for i in range(8)], "#8b8272", (0, r, z))
    b.box(at(-0.70, -0.1, -1.35, 0.3), (0.42, 0.55, 0.42), "stone", low=0.7)
    b.info.update(size=[2.0, 5.0], half=3.0, clear=3.2)


# ============================================================================ the school
def school():
    b = Building("school")
    w, back, front = 6.5, -3.4, 2.0
    b.floor(-w - 0.3, w + 0.3, back - 0.3, front + 2.4, "cement")
    skin = dict(skin="cement", foot="cement_low")
    b.wall((-w, front), (w, front), holes=[(1.3, 1.2, 1.1, 2.3), (4.0, 1.5, 0, 2.6), (8.4, 1.5, 0, 2.6), (11.3, 1.3, 1.1, 2.3)], **skin)
    b.wall((w, front), (w, back), holes=[(2.7, 1.3, 1.1, 2.3)], **skin)
    b.wall((w, back), (-w, back), holes=[(2.0, 1.3, 1.1, 2.3), (4.7, 1.3, 1.1, 2.3), (9.0, 1.4, 0, 2.5)], **skin)
    b.wall((-w, back), (-w, front), **skin)
    b.wall((0.3, back + 0.175), (0.3, front - 0.175), holes=[(4.1, 1.3, 0, 2.5, "bare")], **skin)
    b.part("stay")  # tin roof with a ridge
    top, eave, ridge = 4.95, 3.28, 0.45
    for (za, zb) in ((front + 2.6, ridge), (back - 0.55, ridge)):
        for (y, light) in ((0.0, 0.62), (0.09, 1.0)):
            uv = [(0, 3.2), (8.8, 3.2), (8.8, 0), (0, 0)]
            b.face([(-w - 0.6, eave + y, za), (w + 0.6, eave + y, za), (w + 0.6, top + y, zb), (-w - 0.6, top + y, zb)], "tin", (0, 9 if y == 0 else -9, 0), uv, [light, light, light * 0.95, light * 0.95])
        b.face([(-w - 0.6, eave, za), (w + 0.6, eave, za), (w + 0.6, eave + 0.09, za), (-w - 0.6, eave + 0.09, za)], "wood", (0, eave, 0))
    slope = lambda z: eave + (top - eave) * ((front + 2.6 - z) / (front + 2.6 - ridge) if z > ridge else (z - back + 0.55) / (ridge - back + 0.55)) - 0.02
    for x in (-w, w):  # the triangles at both ends
        for s in (0.175, -0.175):
            b.face([(x + s, 3.3, back - 0.17), (x + s, 3.3, front + 0.17), (x + s, slope(front + 0.17), front + 0.17), (x + s, slope(ridge), ridge), (x + s, slope(back - 0.17), back - 0.17)], "cement", (x, 3.9, 0))
    for (z, s) in ((front, 1), (back, -1)):
        b.face([(-w, 3.3, z + 0.17 * s), (w, 3.3, z + 0.17 * s), (w, slope(z), z + 0.17 * s), (-w, slope(z), z + 0.17 * s)], "cement", (0, 3.4, 0))
    for x in (-3.2, 3.4):
        b.box(at(x, 3.05, (front + back) / 2), (0.2, 0.25, 5.2), "wood", bottom=True, sides="lr")
    for x in (-6.3, -4.2, -0.35, 3.6, 6.3):  # the porch, no post in front of a door
        b.box(at(x, 0.05, front + 2.1), (0.18, 3.32, 0.18), "wood", "", low=0.75)
    b.box(at(0, 3.18, front + 2.1), (12.9, 0.16, 0.16), "wood", bottom=True, sides="fb")
    b.sign(at(-0.4, 2.55, front + 2.24), 2.4, 1)
    # blackboards, benches and a desk
    for (x, z, turn) in ((-6.29, -0.8, math.pi / 2), (0.51, -1.3, math.pi / 2)):
        b.part("frame", at(x, 1.05, z, turn), soft=1, inside=1)
        wide = 1.0 if x < 0 else 0.85
        b.box(at(), (wide * 2, 1.15, 0.04), "wood", "wood", sides="lr")
        b.face([(-wide, 0, 0.025), (wide, 0, 0.025), (wide, 1.15, 0.025), (-wide, 1.15, 0.025)], "board", (0, 0.5, 0), [(0, 1), (1, 1), (1, 0), (0, 0)], [1] * 4)
    for (x, z) in ((-4.4, -2.0), (-4.4, -0.4), (-3.45, -2.0), (-3.45, -0.4), (2.9, -2.4), (2.9, -0.8), (4.5, -2.4), (4.5, -0.8)):
        b.part("bench", at(x, 0.06, z, math.pi / 2), inside=1)
        b.plankway(1.45, 0.46, 0.36)
    b.table(-0.7, 0.06, -2.7, 1.3, 0.75, 0, None, None)
    b.crate(-0.4, 0.06, 1.35, 0.6, 0.3)
    b.rug(-5.3, 0.06, -0.8, 1.4, 1.0, "rug_blue", math.pi / 2)
    b.part("stay", at(-4.6, 0, 7.0))  # the flag
    b.tube(at(0, -0.4, 0), 0.06, 0.045, 5.9, 5, "#d8d2c2", "#e0bf6a")
    b.part("line", at(-4.6, 0, 7.0), soft=1)
    f = [[V(0.05, y, 0), V(0.75, y - 0.05, 0.14), V(1.5, y - 0.12, -0.05)] for y in (4.25, 5.4)]
    for i in range(2):
        b.face([f[0][i], f[0][i + 1], f[1][i + 1], f[1][i]], "#5b97cf", (0.7, 4.8, -5))
    c = V(0.75, 4.775, 0.155)
    star = [c + V(math.sin(math.tau * i / 10), math.cos(math.tau * i / 10), 0) * (0.30 if i % 2 == 0 else 0.115) for i in range(10)]
    for z in (0.012, -0.034):
        out = (0.75, 4.8, 9 if z < 0 else -9)
        for i in range(0, 10, 2):
            b.face([star[i - 1] + V(0, 0, z), star[i] + V(0, 0, z), star[i + 1] + V(0, 0, z)], "#f4f1e6", out)
        b.face([star[i] + V(0, 0, z) for i in range(1, 10, 2)], "#f4f1e6", out)
    b.crate(5.5, 0.06, 3.5, 0.7, 0.2, inside=1)
    b.door((-2.5, 0.3, 6.6), (-2.5, 0.3, 0.6))
    b.door((1.9, 0.3, 6.6), (1.9, 0.3, 0.6))
    b.door((-2.5, 0.3, -6.2), (-2.45, 0.3, -1.4))
    b.loot("chest", -5.55, 0.06, -2.62, 0.25)
    b.loot("drawers", 5.6, 0.06, 1.5, math.pi)
    b.loot("chest", 5.58, 0.06, -2.5, -0.5)
    b.gun(-1.1, 0.06, -1.2)
    b.gun(3.7, 0.06, 0.4)
    b.info.update(size=[13.6, 8.0], half=8.6, clear=9.4)


# ============================================================================ the fishing boat
def boat():
    b = Building("boat")
    #        z     half    rail  deck  keel
    rows = [(-4.3, 0.95, 2.75, 1.75, 1.05), (-2.9, 1.28, 2.45, 1.75, 0.62), (-0.6, 1.42, 2.25, 1.75, 0.50), (1.6, 1.30, 2.35, 1.75, 0.55), (3.2, 0.82, 2.70, 1.75, 0.80), (4.6, 0.06, 3.35, 1.75, 1.75)]
    shape = []
    for z, w, rail, deck, keel in rows:
        shape.append([V(w, rail, z), V(w * 1.0, keel + (rail - keel) * 0.55, z), V(w * 0.62, keel + (rail - keel) * 0.16, z), V(0, keel, z)])
    b.part("stay")
    v = (0.0, 0.45, 0.82, 1.0)
    u = [0.0]
    for i in range(1, len(rows)):
        u.append(u[-1] + (rows[i][0] - rows[i - 1][0]) / 1.6)
    soft = lambda p: (p - V(0, 1.75, p.z * 0.85)).normalized()
    for s in (-1, 1):
        side = lambda p: V(p.x * s, p.y, p.z)
        for i in range(len(rows) - 1):
            for k in range(3):
                q = [side(shape[i][k]), side(shape[i + 1][k]), side(shape[i + 1][k + 1]), side(shape[i][k + 1])]
                light = [1.02 - 0.12 * k] * 2 + [0.90 - 0.12 * k] * 2
                b.face(q, "hull", (0, 1.6, q[0].z), [(u[i], v[k]), (u[i + 1], v[k]), (u[i + 1], v[k + 1]), (u[i], v[k + 1])], light, [soft(p) for p in q])
            # inside: the rail down to the deck
            wa, wb = rows[i][1] - 0.09, max(rows[i + 1][1] - 0.09, 0.02)
            q = [V(s * wa, rows[i][2], rows[i][0]), V(s * wb, rows[i + 1][2], rows[i + 1][0]), V(s * wb, 1.75, rows[i + 1][0]), V(s * wa, 1.75, rows[i][0])]
            b.face(q, "wood", (s * 9, 2, q[0].z), [(rows[i][2] / 1.1, u[i] * 1.4), (rows[i + 1][2] / 1.1, u[i + 1] * 1.4), (1.6, u[i + 1] * 1.4), (1.6, u[i] * 1.4)], [0.95, 0.95, 0.68, 0.68])
            b.face([side(shape[i][0]), side(shape[i + 1][0]), q[1], q[0]], "#7a4a2c", (0, 0, q[0].z))
    t = [V(x * w, y, rows[0][0]) for (x, w, y) in ((-1, 0.95, 2.75), (1, 0.95, 2.75), (1, 0.95, 1.985), (1, 0.59, 1.32), (0, 0, 1.05), (-1, 0.59, 1.32), (-1, 0.95, 1.985))]
    b.face(t, "hull", (0, 2, 0), [(p.x / 1.6, (2.75 - p.y) / 1.7) for p in t], [1, 1, 0.9, 0.8, 0.7, 0.8, 0.9])
    b.face([(-0.88, 2.75, -4.21), (0.88, 2.75, -4.21), (0.88, 1.75, -4.21), (-0.88, 1.75, -4.21)], "wood", (0, 2, -9))
    b.face([(-0.95, 2.75, -4.3), (0.95, 2.75, -4.3), (0.88, 2.75, -4.21), (-0.88, 2.75, -4.21)], "#7a4a2c", (0, 0, -4))
    for i in range(len(rows) - 1):
        wa, wb = rows[i][1] - 0.08, max(rows[i + 1][1] - 0.08, 0.02)
        b.face([(-wa, 1.75, rows[i][0]), (wa, 1.75, rows[i][0]), (wb, 1.75, rows[i + 1][0]), (-wb, 1.75, rows[i + 1][0])], "wood", (0, 0, 0))
    b.foot(at(0, 0, 0), 2.6, 8.4, 0, 2)
    b.foot(at(2.6, 0, -0.6), 2.5, 0.85, 0, 2)  # the high part of the gangplank
    # the mast with its long yard, the sail rolled up
    b.tube(at(0, 1.7, 0.7, 0, 0.05), 0.12, 0.07, 6.0, 6, "wood", "wood", 0.8)
    b.part("stay", soft=1)
    spar = at(0.16, 4.15, 3.6, 0, -1.02)
    b.tube(spar, 0.07, 0.04, 7.2, 4, "wood")
    b.tube(spar @ at(0, 0.7, -0.13), 0.10, 0.24, 2.6, 6, "cream", low=0.8)
    b.tube(spar @ at(0, 3.3, -0.13), 0.24, 0.07, 2.6, 6, "cream")
    for (x, z, lean) in ((-1, -2.6, -0.42), (1, -2.6, 0.42), (-1, 0.4, -0.42), (1, 0.8, 0.42), (-1, 2.6, -0.52), (1, 2.6, 0.52)):  # props
        b.part("stay")
        b.box(at(x * 1.95, -0.4, z, 0, 0, lean), (0.15, 2.05, 0.15), "bark", "", low=0.7)
    b.part("stay")
    for z in (-2.2, 1.4):
        b.box(at(0, -0.3, z), (1.3, 0.92, 0.36), "bark", low=0.65)
    # a gangplank over the side
    b.part("stay", soft=1)
    m = at(4.55, 0.0, -0.6, math.pi / 2, math.atan2(2.32, 3.2))
    long = math.hypot(2.32, 3.2)
    b.box(m @ at(0, -0.05, -long / 2), (0.85, 0.08, long), "wood", "wood", "wood", True)
    for i in range(5):
        b.box(m @ at(0, 0.03, -0.55 - i * 0.68), (0.85, 0.05, 0.08), "bark", sides="fb")
    b.part("ramp")
    slope = 2.32 / 3.2
    for (xa, ya, xb, yb) in ((4.95, -0.4 * slope, 1.35, 2.32), (1.35, 2.32, 1.15, 2.32), (1.15, 2.32, 0.45, 1.75)):
        b.face([(xa, ya, -1.02), (xa, ya, -0.18), (xb, yb, -0.18), (xb, yb, -1.02)], "plain")
        for z in (-1.02, -0.18):
            if xa > 1.4:
                b.face([(xa, ya, z), (xb, yb, z), (xb, yb - 0.3, z), (xa, ya - 0.3, z)], "plain")
    b.climb((5.2, 0, -0.6), (0.2, 1.75, -0.6))
    b.sack(-0.75, 1.75, 1.7, 0.2, 0.5)
    b.part("basket", at(-2.2, 0, -3.6), inside=1)  # fishing nets in a heap
    b.tube(at(), 0.75, 0.30, 0.42, 7, "#7b8a72", "#8c9a80", 0.6, 1.0)
    b.barrel(2.6, 0, 2.9, "wood", "wood")
    b.crate(2.3, 0, -3.3, 0.7, 0.4, "straw")
    b.loot("chest", 0.0, 1.75, -3.6, 0.0)
    b.gun(0.15, 1.75, 2.1)
    b.info.update(size=[2.8, 9.0], half=5.6, clear=6.2)


for make in (coral_house, market, water_tower, fort, fuel_stop, truck, school, boat):
    make()


# ================================================================= painted light and export
def bake(building):
    """Darker where things meet: rays from every corner, only up to two metres."""
    verts, tris = [], []
    for p in building.parts:
        if p.kind == "ramp":
            continue
        for points, *_ in p.faces:
            n = len(verts)
            verts += [p.place @ q for q in points]
            tris += [(n, n + i, n + i + 1) for i in range(1, len(points) - 1)]
    n = len(verts)
    verts += [V(-30, 0, -30), V(30, 0, -30), V(30, 0, 30), V(-30, 0, 30)]
    tris += [(n, n + 1, n + 2), (n, n + 2, n + 3)]
    tree = BVHTree.FromPolygons(verts, tris)
    ways = []
    for i in range(28):
        y, a = 1 - (i + 0.5) / 28, i * 2.399963
        r = math.sqrt(1 - y * y)
        ways.append(V(math.cos(a) * r, y, math.sin(a) * r))
    for p in building.parts:
        if p.kind in ("wall", "ramp", "arch"):
            continue
        turn = p.place.to_3x3()
        for f, (points, uvs, lights, normals, skin) in enumerate(p.faces):
            world = [p.place @ q for q in points]
            mid = sum(world, V(0, 0, 0)) / len(world)
            n = (world[1] - world[0]).cross(world[2] - world[0]).normalized()
            longest = max((world[i] - world[i - 1]).length for i in range(len(world)))
            strength = min(max(2.6 / longest, 0.3), 1.0)
            spin = UP.rotation_difference(n)
            new = []
            for q, light in zip(world, lights):
                start = q + (mid - q) * 0.12 + n * 0.02
                dark = 0.0
                for d in ways:
                    hit = tree.ray_cast(start, spin @ d, 2.0)
                    if hit[3] is not None:
                        dark += 1 - hit[3] / 2.0
                new.append(light * (1 - 0.62 * strength * dark / len(ways)))
            p.faces[f] = (points, uvs, new, normals, skin)


materials = {}


def material(skin):
    if skin not in materials:
        materials[skin] = bpy.data.materials.new(skin)
    return materials[skin]


totals = {}
for b in Building.all.values():
    bake(b)
    root = bpy.data.objects.new(b.name, None)
    root["info"] = json.dumps(b.info)
    bpy.context.scene.collection.objects.link(root)
    count = 0
    for i, p in enumerate(q for q in b.parts if q.faces):
        me = bpy.data.meshes.new(f"{b.name}{i}")
        verts, polys, uvs, lights, normals, skins = [], [], [], [], [], []
        flat = TO_BLENDER.to_3x3()
        for points, uv, light, normal, skin in p.faces:
            polys.append(list(range(len(verts), len(verts) + len(points))))
            verts += [flat @ q for q in points]
            uvs += uv
            lights += light
            normals += [flat @ q for q in normal]
            skins.append(skin)
            count += (len(points) - 2) if p.kind != "ramp" else 0
        me.from_pydata(verts, [], polys)
        used = sorted(set(skins))
        for s in used:
            me.materials.append(material(s))
        me.polygons.foreach_set("material_index", [used.index(s) for s in skins])
        layer = me.uv_layers.new(name="UVMap")
        layer.uv.foreach_set("vector", np.array([(u, 1 - v) for u, v in uvs], np.float32).ravel())
        paint = me.color_attributes.new("light", "FLOAT_COLOR", "CORNER")
        paint.data.foreach_set("color", np.array([(l / 2, l / 2, l / 2, 1) for l in lights], np.float32).ravel())
        me.color_attributes.active_color = paint
        me.color_attributes.render_color_index = 0
        me.normals_split_custom_set(normals)
        o = bpy.data.objects.new(f"{b.name}__{p.kind}__{i}", me)
        o.matrix_world = TO_BLENDER @ b.home @ p.place @ TO_BLENDER.inverted()
        for k, v in p.data.items():
            o[k] = v
        o.parent = root
        bpy.context.scene.collection.objects.link(o)
    totals[b.name] = count
    kinds = {}
    for p in b.parts:
        kinds[p.kind] = kinds.get(p.kind, 0) + sum(len(f[0]) - 2 for f in p.faces)
    print("PARTS", b.name, count, kinds)
print("TRIANGLES", totals)

out = ROOT / "game" / "models" / "buildings.glb"
bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_yup=True, export_extras=True, export_vertex_color="ACTIVE", export_animations=False, export_image_format="NONE")
print("SAVED", out, out.stat().st_size)

if "quick" in WORDS:
    sys.exit()

# =================================================================================== pictures
names = json.loads((ROOT / "game/textures/map.json").read_text())
sheet = bpy.data.images.load(str(ROOT / "game/textures/map.png"))
sheet.colorspace_settings.name = "Non-Color"
W, H = sheet.size
all_tiles = np.array(sheet.pixels[:], np.float32).reshape(H, W, 4)[::-1]
for skin, m in materials.items():
    tile_, tint = (skin.split("#")[0] or "plain", skin.split("#")[1]) if "#" in skin else (SKINS[skin][0], SKINS[skin][2])
    i = names.index(tile_)
    a = all_tiles[i // 8 * 64:i // 8 * 64 + 64, i % 8 * 64:i % 8 * 64 + 64].copy()
    if tint:
        a[..., :3] *= [int(tint[k:k + 2], 16) / 255 * (2 if "#" in skin else 1) for k in (0, 2, 4)]
    img = bpy.data.images.new(skin, 64, 64)
    img.pixels.foreach_set(np.clip(a[::-1], 0, 1).ravel())
    img.pack()
    m.use_nodes = True
    t = m.node_tree
    tex, attr, mul, bsdf = t.nodes.new("ShaderNodeTexImage"), t.nodes.new("ShaderNodeVertexColor"), t.nodes.new("ShaderNodeVectorMath"), t.nodes["Principled BSDF"]
    tex.image, tex.interpolation, attr.layer_name, mul.operation = img, "Closest", "light", "MULTIPLY"
    twice = t.nodes.new("ShaderNodeVectorMath")
    twice.operation, twice.inputs[1].default_value = "SCALE", (0, 0, 0)
    twice.inputs["Scale"].default_value = 2.0
    t.links.new(attr.outputs["Color"], twice.inputs[0])
    t.links.new(tex.outputs["Color"], mul.inputs[0])
    t.links.new(twice.outputs[0], mul.inputs[1])
    t.links.new(mul.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 1.0
    bsdf.inputs["Specular IOR Level"].default_value = 0.0

scene = bpy.context.scene
ground = bpy.data.meshes.new("ground")
ground.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
sand = bpy.data.materials.new("ground")
sand.use_nodes = True
sand.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.60, 0.42, 0.22, 1)
ground.materials.append(sand)
scene.collection.objects.link(bpy.data.objects.new("ground", ground))
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy, sun.rotation_euler, sun.data.color = 3.4, (math.radians(52), 0, math.radians(38)), (1.0, 0.92, 0.78)
scene.collection.objects.link(sun)
scene.world = bpy.data.worlds.new("w")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.62, 0.70, 0.78, 1)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera, cam.data.lens = cam, 32
scene.view_settings.view_transform = "Standard"
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x, scene.render.resolution_y = 960, 640
FAR = {"coral_house": 20, "market": 22, "water_tower": 21, "fort": 29, "fuel_stop": 20, "truck": 8, "school": 21, "boat": 15}
for b in Building.all.values():
    if WORDS and b.name not in WORDS:
        continue
    for o in scene.objects:
        if "__" in o.name:
            o.hide_render = not o.name.startswith(b.name + "__") or "__ramp__" in o.name
    far, aim = FAR[b.name], Vector((0, 0, {"water_tower": 5, "boat": 2.4, "truck": 0.8}.get(b.name, 2.5)))
    cam.location = aim + Vector((0.62, -1.0, 0.42)).normalized() * far
    cam.rotation_euler = (aim - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = str(ROOT / "previews" / f"buildings_{b.name}.png")
    bpy.ops.render.render(write_still=True)
