"""The end of a match: the general, his soldiers, their cars and the bag of money. PSX style.

Run:  blender --background --factory-startup --python-exit-code 1 --python tools/make_convoy.py
Writes game/models/general.glb, soldier.glb and jeep.glb. The people are built on the skeleton and the skin of
player.glb, so every animation of the game fits them.
Cars: metres as in the game, x right, y up, the nose looks along -z, the ground is at y 0.
People: metres as in Blender, z up, they look along -y.
"""
import math
import os

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

TOOLS = os.path.dirname(os.path.abspath(__file__))
plane = open(os.path.join(TOOLS, "make_plane.py")).read()
exec(open(os.path.join(TOOLS, "make_textures.py")).read().split("# ------------------------------------------------------------------ the ground")[0])
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
px, py = (X * N).astype(int), (Y * N).astype(int)
exec(plane.split("# ------------------------------------------------------------------- the picture\n")[1].split("GREEN = ")[0])
exec("def paint(" + plane.split("def paint(")[1].split("# -------------------------------------------------------------------- the shapes")[0])
exec("class Part:" + plane.split("class Part:")[1].split("# ---------------------------------------------------------------------- outside")[0])


# ------------------------------------------------------------------- the picture
def camo(seed, a, b, c, d):
    one, two, three = cloudy(4, seed), cloudy(5, seed + 1), cloudy(6, seed + 2)
    t = np.where((one > 0.56)[..., None], rgb(b), rgb(a))
    t = np.where((two > 0.60)[..., None], rgb(c), t)
    t = np.where((three > 0.66)[..., None], rgb(d), t)
    return t * (0.93 + 0.12 * np.random.default_rng(seed).random((N, N)))[..., None]


body = lines(metal("5d5a3c", "76724e", "8d8963", 71, 0.05), 32, 32)
patch = cloudy(3, 72)
body = np.where((patch > 0.60)[..., None], body * np.array([0.62, 0.66, 0.60]), body)
body = np.where((py > 50)[..., None], mix(body, rgb("a58a5c") * np.ones((N, N, 3)), 0.45 * (cloudy(5, 73) > 0.45)), body)  # dust
plain = lines(metal("5d5a3c", "76724e", "8d8963", 74, 0.04), 0, 0)
star_ = plain.copy()
star_ = np.where(star(32, 33, 24)[..., None], rgb("e4e2d2") * (0.86 + 0.2 * cloudy(6, 75))[..., None], star_)
grille = plain * 0.8
grille = np.where(((px % 9 < 5) & (py > 14) & (py < 52))[..., None], rgb("1b1b17"), grille)
light = plain * 0.7
far_ = np.hypot(px - 31.5, py - 31.5)
light = np.where((far_ < 26)[..., None], rgb("2a2a26"), light)
light = np.where((far_ < 21)[..., None], ramp(1.0 - far_ / 40.0, "e8c878", "fff0c0", "ffffff"), light)
tail_ = np.where((far_ < 24)[..., None], ramp(1.0 - far_ / 36.0, "7a1410", "d02c20", "ff7a5a"), plain * 0.7)
tyre = ramp(0.35 + 0.3 * (noise(20, 2, 76) - 0.5), "151514", "24231f", "38362f")
tyre = np.where(((px % 8 < 2) | ((py + (px // 8 % 2) * 4) % 8 < 1))[..., None], rgb("0c0c0b"), tyre)
rim_ = np.where((far_ < 30)[..., None], ramp(0.3 + 0.7 * (1.0 - far_ / 30.0), "45432e", "76724e", "8d8963"), rgb("1c1b18"))
rim_ = np.where(((np.abs(far_ - 17) < 3) & ((np.arctan2(py - 31.5, px - 31.5) * 8 / math.tau) % 1 < 0.42))[..., None], rgb("1c1b18"), rim_)
rim_ = np.where((far_ < 7)[..., None], rgb("2c2b26"), rim_)
seat_ = ramp(0.4 + 0.25 * (cloudy(5, 77) - 0.5), "2e2c22", "4a4736", "66624a")
seat_ = np.where((px % 16 < 1)[..., None], seat_ * 0.6, seat_)
black = ramp(0.35 + 0.35 * (noise(16, 2, 78) - 0.5), "111112", "1d1e20", "35373a")
dash = black.copy()
for cx in (12, 28, 44):
    d = np.hypot(px - cx, py - 28)
    dash = np.where((d < 7)[..., None], rgb("e8e4d0"), dash)
    dash = np.where(((d < 6) & (d > 1.2) & ~((px > cx - 1) & (px < cx + 1) & (py < 28)))[..., None], rgb("14181a"), dash)
cash = ramp(0.45 + 0.3 * (cloudy(5, 79) - 0.5), "3f6b3c", "6d9a5c", "a9c890")
cash = np.where((py % 5 == 0)[..., None], cash * 0.72, cash)
cash = np.where(((px > 25) & (px < 39))[..., None], rgb("e9dcb0") * (0.92 + 0.08 * (py % 5 > 0))[..., None], cash)
note_ = np.where(((px < 3) | (px > 60) | (py < 6) | (py > 57))[..., None], rgb("d8e2bc"), rgb("6f9a5e"))
note_ = np.where((np.hypot((px - 31.5) / 1.0, (py - 31.5) / 1.3) < 13)[..., None], rgb("cfdcae"), note_)
note_ = np.where((np.hypot((px - 31.5) / 1.0, (py - 31.5) / 1.3) < 9)[..., None], rgb("4c7446"), note_)
bag_ = ramp(0.4 + 0.4 * (cloudy(4, 80) - 0.5), "242a22", "39422f", "535d42")
bag_ = np.where((np.abs(px - 32) < 2)[..., None], rgb("b9a45c"), bag_)
flag_ = np.where((py % 10 < 5)[..., None], rgb("a83228"), rgb("e4dfd0"))
flag_ = np.where(((px < 28) & (py < 35))[..., None], np.where(((px % 7 == 3) & (py % 7 == 3))[..., None], rgb("ffffff"), rgb("2c3a60")), flag_)

# clothes
field = camo(81, "8d835c", "6a6a44", "5a4a32", "a89b72")
green = ramp(0.5 + 0.30 * (cloudy(4, 82) - 0.5) + 0.12 * (noise(40, 2, 83) - 0.5), "39422c", "4c573a", "65714e")
green = np.where((py % 32 == 0)[..., None], green * 0.7, green)
boot = ramp(0.35 + 0.45 * (cloudy(4, 84) - 0.5), "0e0d0c", "1f1c19", "443d36")
boot = np.where(((py % 7 < 2) & (px > 24) & (px < 40))[..., None], rgb("5a5148"), boot)
vest = ramp(0.45 + 0.3 * (cloudy(5, 85) - 0.5), "57503a", "746b4e", "8f8663")
vest = np.where((py % 8 < 2)[..., None], vest * 0.72, vest)
gold = ramp(0.5 + 0.35 * np.sin((px + py) * 0.45) * 0.6, "8a6420", "d8a640", "ffe89a")
stars = np.ones((N, N, 3)) * rgb("39422c")
for cy in (10, 24, 38, 52):
    stars = np.where(star(32, cy, 8)[..., None], rgb("ffdf7a"), stars)
bars = np.ones((N, N, 3)) * rgb("1d1e20")
colors = ["c0392b", "2c5aa0", "e0b030", "3c7a4a", "e4dfd0", "7a3a8a", "d2691e", "2a8a8a", "a83228"]
for k in range(9):
    x0, y0 = 2 + k % 3 * 21, 2 + k // 3 * 21
    inside = (px >= x0) & (px < x0 + 19) & (py >= y0) & (py < y0 + 18)
    third = (px - x0) // 4 % 3
    bars = np.where(inside[..., None], np.where((third == 1)[..., None], rgb(colors[(k + 4) % 9]), rgb(colors[k])), bars)
gun_ = ramp(0.4 + 0.3 * (noise(24, 2, 86) - 0.5), "17181a", "2b2d30", "4a4d52")
gun_ = np.where((py % 16 < 2)[..., None], gun_ * 0.6, gun_)
ember = np.ones((N, N, 3)) * rgb("ff7a2a")
leaf = ramp(0.45 + 0.4 * (noise(20, 2, 87) - 0.5), "4a2f1c", "6b4628", "8a5f38")
shade = ramp(0.2 + 0.8 * np.clip(1 - np.abs((px - py) / 30.0), 0, 1), "08090c", "10141c", "42506a")

ALL = {"body": body, "plain": plain, "star": star_, "grille": grille, "light": light, "tail": tail_, "tyre": tyre, "rim": rim_, "seat": seat_, "black": black, "dash": dash,
       "cash": cash, "note": note_, "bag": bag_, "flag": flag_, "field": field, "green": green, "boot": boot, "vest": vest, "gold": gold, "stars": stars, "bars": bars, "gun": gun_,
       "ember": ember, "leaf": leaf, "shade": shade}
ROWS = 7
NAMES = list(ALL)
sheet = np.ones((N * ROWS, N * 4, 4))
for i, key in enumerate(NAMES):
    sheet[i // 4 * N:i // 4 * N + N, i % 4 * N:i % 4 * N + N, :3] = few_colors(np.clip(ALL[key], 0, 1), 16, 0.03)
HERE = os.path.dirname(TOOLS)
MODELS = os.path.join(HERE, "game", "models")


# ------------------------------------------------------------------------ the car
def ring(part, at, axis, radius, wide, tile_side, tile_round, sides=12):
    """A wheel or a pipe along x or z."""
    pts = [(math.cos(math.tau * i / sides) * radius, math.sin(math.tau * i / sides) * radius) for i in range(sides)]

    def put(u, v, w):
        return (at[0] + w, at[1] + v, at[2] + u) if axis == "x" else (at[0] + u, at[1] + v, at[2] + w)
    for i in range(sides):
        a, b = pts[i], pts[(i + 1) % sides]
        part.face([put(*a, -wide / 2), put(*b, -wide / 2), put(*b, wide / 2), put(*a, wide / 2)], tile_round, at, [(0, 0), (0.33, 0), (0.33, 1), (0, 1)])
    for s in (-1, 1):
        part.face([put(*q, s * wide / 2) for q in pts], tile_side, at, [(0.5 + q[0] / radius / 2, 0.5 - q[1] / radius / 2) for q in pts])


def wall(part, corners, tile, mid, thick=None, spots=None):
    part.face(corners, tile, mid, spots)


WIDE, NOSE, TAIL = 1.32, -2.95, 2.95
car = Part("car")
car.box((-0.86, 0.50, NOSE), (0.86, 0.80, TAIL), "black")
for s in (-1, 1):
    x0, x1 = sorted((s * 0.86, s * WIDE))
    car.box((x0, 0.55, -1.22), (x1, 0.80, 1.22), "plain")  # the step under the doors
    car.box((x0, 1.24, NOSE), (x1, 1.32, -1.22), "body")  # over the front wheel
    car.box((x0, 1.24, 1.22), (x1, 1.62, TAIL), "body")  # over the back wheel
    car.box((x0, 0.80, 2.62), (x1, 1.24, TAIL), "plain")
    car.box((x0, 0.80, -1.30), (x1, 1.24, -1.22), "plain")
    car.box((x0, 0.80, 1.18), (x1, 1.24, 1.28), "plain")
    # the front pillar, the one in the middle and the one behind
    car.box(*[tuple(map(min, zip(*q))) if k == 0 else tuple(map(max, zip(*q))) for k, q in enumerate([[(s * WIDE, 1.24, 0.10), (s * 1.24, 1.24, 0.10)], [(s * WIDE, 2.28, 0.20), (s * 1.24, 2.28, 0.20)]])], "plain")
    car.box(*[tuple(map(min, zip(*q))) if k == 0 else tuple(map(max, zip(*q))) for k, q in enumerate([[(s * WIDE, 1.24, 1.42), (s * 1.24, 1.24, 1.42)], [(s * WIDE, 2.28, 1.60), (s * 1.24, 2.28, 1.60)]])], "plain")
    for a, b in [((-1.12, 1.45), (-0.88, 2.28))]:  # along the front window
        q = [(s * WIDE, a[1], a[0]), (s * WIDE, a[1], a[0] - 0.09), (s * WIDE, b[1], b[0] - 0.09), (s * WIDE, b[1], b[0])]
        car.face(q, "plain", (0, 1.8, -0.9))
        car.face([(s * 1.22, *c[1:]) for c in q], "plain", (s * 3, 1.8, -0.9))
        car.face([q[1], q[2], (s * 1.22, *q[2][1:]), (s * 1.22, *q[1][1:])], "plain", (0, 1.8, 2.0))
        car.face([q[0], q[3], (s * 1.22, *q[3][1:]), (s * 1.22, *q[0][1:])], "plain", (0, 1.8, -4.0))
    # lamps, mirrors, steps
    car.box(tuple(min(a, b) for a, b in zip((s * 0.98, 0.92, NOSE - 0.04), (s * 1.28, 0.92, NOSE - 0.04))), (max(s * 0.98, s * 1.28), 1.22, NOSE + 0.02), "plain", tiles={"f": "light"})
    car.box((min(s * 1.02, s * 1.26), 1.30, TAIL - 0.02), (max(s * 1.02, s * 1.26), 1.50, TAIL + 0.03), "plain", tiles={"b": "tail"})
    car.box((min(s * 1.34, s * 1.60), 1.62, -1.12), (max(s * 1.34, s * 1.60), 1.92, -1.05), "black")
    car.box((min(s * 1.20, s * 1.40), 1.56, -1.10), (max(s * 1.20, s * 1.40), 1.62, -1.06), "black")
# the nose: a sloping lid, the grille and the bumper with a winch
lid = [(-WIDE + 0.12, 1.32, NOSE), (WIDE - 0.12, 1.32, NOSE), (WIDE - 0.12, 1.50, -1.10), (-WIDE + 0.12, 1.50, -1.10)]
car.face(lid, "star", (0, 0, -2), [(0, 1), (1, 1), (1, 0), (0, 0)])
for s in (-1, 1):
    car.face([(s * (WIDE - 0.12), 1.24, NOSE), (s * (WIDE - 0.12), 1.24, -1.10), (s * (WIDE - 0.12), 1.50, -1.10), (s * (WIDE - 0.12), 1.32, NOSE)], "plain", (0, 1.2, -2))
car.face([(-0.98, 0.80, NOSE), (0.98, 0.80, NOSE), (0.98, 1.32, NOSE), (-0.98, 1.32, NOSE)], "grille", (0, 1, 0))
for s in (-1, 1):
    car.face([(s * 0.98, 1.20, NOSE), (s * WIDE, 1.20, NOSE), (s * WIDE, 1.32, NOSE), (s * 0.98, 1.32, NOSE)], "plain", (0, 1, 0))
car.box((-0.86, 0.80, NOSE + 0.02), (0.86, 1.24, -1.24), "black", skip="f")
car.box((-1.25, 0.58, NOSE - 0.28), (1.25, 0.86, NOSE - 0.02), "black")
ring(car, (0, 0.96, NOSE - 0.14), "x", 0.10, 0.5, "black", "gun", 8)
for s in (-1, 1):
    car.box((s * 0.75 - 0.04, 0.80, NOSE - 0.26), (s * 0.75 + 0.04, 1.42, NOSE - 0.18), "black")
car.box((-0.79, 1.36, NOSE - 0.26), (0.79, 1.42, NOSE - 0.18), "black")
# inside: floor, dash, wheel, four seats and the hump in the middle
car.box((-1.24, 0.78, -1.22), (1.24, 0.82, 1.60), "black")
car.box((-1.24, 0.82, -1.22), (1.24, 1.44, -0.98), "black", tiles={"b": "dash"})
car.box((-0.22, 0.82, -0.98), (0.22, 1.10, 1.5), "plain")
for x in (-0.68, 0.68):
    for z in (-0.12, 1.12):
        car.box((x - 0.36, 0.82, z - 0.34), (x + 0.36, 1.04, z + 0.24), "seat")
        car.box((x - 0.34, 1.04, z + 0.18), (x + 0.34, 1.66, z + 0.30), "seat")
for i in range(8):  # the steering wheel
    a, b = math.tau * i / 8, math.tau * (i + 1) / 8
    c = lambda t, r: (-0.68 + math.cos(t) * r, 1.46 + math.sin(t) * r * 0.82, -0.74 + math.sin(t) * r * -0.45)
    car.face([c(a, 0.20), c(b, 0.20), c(b, 0.165), c(a, 0.165)], "black", (-0.68, 1.3, -1.2))
    car.face([c(a, 0.20), c(b, 0.20), c(b, 0.165), c(a, 0.165)], "black", (-0.68, 1.6, 0.4))
car.box((-0.71, 1.30, -0.98), (-0.65, 1.48, -0.74), "black")
# the roof and the slanted back
car.box((-WIDE, 2.26, -0.97), (WIDE, 2.36, 1.62), "body", tiles={"d": "black", "u": "star"})
for s in (-1, 1):
    side = [(s * WIDE, 1.62, 1.60), (s * WIDE, 1.62, TAIL), (s * WIDE, 1.72, TAIL), (s * WIDE, 2.36, 1.62)]
    car.face(side, "body", (0, 1.8, 2))
car.face([(-WIDE, 2.36, 1.62), (WIDE, 2.36, 1.62), (WIDE, 1.72, TAIL), (-WIDE, 1.72, TAIL)], "body", (0, 1, 1.6))
car.face([(-WIDE, 1.62, TAIL), (WIDE, 1.62, TAIL), (WIDE, 1.72, TAIL), (-WIDE, 1.72, TAIL)], "plain", (0, 1.6, 0))
car.face([(-0.86, 0.80, TAIL), (0.86, 0.80, TAIL), (0.86, 1.62, TAIL), (-0.86, 1.62, TAIL)], "plain", (0, 1, 0))
car.box((-1.24, 0.82, 1.60), (1.24, 2.26, 1.66), "black", skip="b")
ring(car, (0, 1.24, TAIL + 0.16), "z", 0.50, 0.30, "rim", "tyre", 12)
car.box((1.12, 1.62, 2.55), (1.15, 3.6, 2.58), "black")  # the aerial

wheels = []
for i, (x, z) in enumerate([(-1.09, -2.08), (1.09, -2.08), (-1.09, 1.95), (1.09, 1.95)]):
    w = Part("wheel_%d" % i, (x, 0.58, z))
    ring(w, (x, 0.58, z), "x", 0.58, 0.42, "rim", "tyre", 14)
    wheels.append(w)
doors = []
for name, s, z0, z1 in [("door_fl", -1, -1.12, 0.10), ("door_fr", 1, -1.12, 0.10), ("door_bl", -1, 0.20, 1.42), ("door_br", 1, 0.20, 1.42)]:
    d = Part(name, (s * WIDE, 0, z0))
    x0, x1 = sorted((s * 1.25, s * 1.335))
    d.box((x0, 0.80, z0), (x1, 1.52, z1), "plain", tiles={"l" if s < 0 else "r": "star" if "f" in name[5] else "body"})
    slant = 0.24 if name[5] == "f" else 0.0  # beside the front window
    for a, b in [((x0, 2.20, z0 + slant), (x1, 2.26, z1)), ((x0, 1.52, z1 - 0.07), (x1, 2.20, z1))]:
        d.box(a, b, "plain")
    d.face([(s * 1.335, 1.52, z0), (s * 1.335, 1.52, z0 + 0.09), (s * 1.335, 2.22, z0 + slant + 0.09), (s * 1.335, 2.22, z0 + slant)], "plain", (0, 1.8, z0))
    d.face([(s * 1.25, 1.52, z0), (s * 1.25, 1.52, z0 + 0.09), (s * 1.25, 2.22, z0 + slant + 0.09), (s * 1.25, 2.22, z0 + slant)], "plain", (s * 3, 1.8, z0))
    d.box((min(s * 1.335, s * 1.37), 1.34, z1 - 0.24), (max(s * 1.335, s * 1.37), 1.39, z1 - 0.08), "black")
    doors.append(d)
turret = Part("turret", (0, 2.36, 0.35))
ring_pts = [(math.cos(math.tau * i / 10) * 0.52, math.sin(math.tau * i / 10) * 0.52) for i in range(10)]
for i in range(10):
    a, b = ring_pts[i], ring_pts[(i + 1) % 10]
    high = 0.42 if -0.8 < math.sin(math.tau * (i + 0.5) / 10) < 0.99 else 0.18
    turret.face([(a[0], 2.36, 0.35 + a[1]), (b[0], 2.36, 0.35 + b[1]), (b[0], 2.36 + high, 0.35 + b[1]), (a[0], 2.36 + high, 0.35 + a[1])], "plain", (0, 2.4, 0.35))
    turret.face([(a[0], 2.36, 0.35 + a[1]), (b[0], 2.36, 0.35 + b[1]), (b[0], 2.36 + high, 0.35 + b[1]), (a[0], 2.36 + high, 0.35 + a[1])], "black", (a[0] * 9, 2.4, 0.35 + a[1] * 9))
turret.box((-0.07, 2.68, -0.42), (0.07, 2.84, 0.30), "gun")
ring(turret, (0, 2.77, -0.86), "z", 0.035, 0.95, "black", "gun", 6)
turret.box((0.07, 2.62, -0.25), (0.25, 2.80, 0.02), "field")
flags = Part("flags")
for s in (-1, 1):
    flags.box((s * 1.18 - 0.012, 1.32, NOSE + 0.10), (s * 1.18 + 0.012, 2.12, NOSE + 0.124), "gold")
    for k in range(3):
        z0, z1 = NOSE + 0.124 + k * 0.16, NOSE + 0.124 + (k + 1) * 0.16
        w0, w1 = [0.03 * math.sin(k_ * 1.9) for k_ in (k, k + 1)]
        q = [(s * 1.18 + w0, 1.80, z0), (s * 1.18 + w1, 1.80, z1), (s * 1.18 + w1, 2.10, z1), (s * 1.18 + w0, 2.10, z0)]
        for side in (-9, 9):
            flags.face(q, "flag", (side, 1.9, z0), [(k / 3, 1), ((k + 1) / 3, 1), ((k + 1) / 3, 0), (k / 3, 0)])
money = Part("money")
for i in range(8):  # an open bag full of it
    a, b = math.tau * i / 8, math.tau * (i + 1) / 8
    p = lambda t, r, y: (math.cos(t) * 0.42 * r, y, math.sin(t) * 0.25 * r)
    money.face([p(a, 0.9, 0), p(b, 0.9, 0), p(b, 1.08, 0.24), p(a, 1.08, 0.24)], "bag", (0, 0.1, 0))
    money.face([p(a, 1.08, 0.24), p(b, 1.08, 0.24), p(b, 0.92, 0.30), p(a, 0.92, 0.30)], "bag", (0, 0.1, 0))
rng = np.random.default_rng(9)
for i in range(16):
    x, z, y = rng.uniform(-0.27, 0.27), rng.uniform(-0.13, 0.13), 0.24 + 0.028 * (i % 4) + 0.02 * rng.random()
    turn = rng.uniform(-0.7, 0.7)
    c, s = math.cos(turn), math.sin(turn)
    put = lambda u, v, w: (x + u * c - w * s, y + v, z + u * s + w * c)
    w, h, l = 0.115, 0.045, 0.055
    mid = put(0, h / 2, 0)
    money.face([put(-w, h, l), put(w, h, l), put(w, h, -l), put(-w, h, -l)], "note", mid)
    for q in [[(-w, 0, l), (w, 0, l), (w, h, l), (-w, h, l)], [(-w, 0, -l), (w, 0, -l), (w, h, -l), (-w, h, -l)], [(-w, 0, -l), (-w, 0, l), (-w, h, l), (-w, h, -l)], [(w, 0, -l), (w, 0, l), (w, h, l), (w, h, -l)]]:
        money.face([put(*e) for e in q], "cash", mid)
skin_ = paint("convoy", sheet)
save(os.path.join(MODELS, "jeep.glb"), [p.build(skin_) for p in [car, *wheels, *doors, turret, flags, money]])


# --------------------------------------------------------------------- the people
def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def hill(x, at, wide):
    return math.exp(-((x - at) / wide) ** 2)


def flex(v, w, k):
    """k is how strong he is: 0 the thin body of the players, 1 the general."""
    out = v.copy()
    side = 1 if v.x > 0 else -1
    chest = w["spine_02"] + w["spine_03"]
    clav = w["clavicle"]
    waist = w["pelvis"] + w["spine_01"]
    if waist:
        out += Vector((v.x * 0.22 * k, (v.y - 0.01) * 0.25 * k, 0)) * waist
    if chest + clav:
        high = smooth(1.42, 1.68, v.z)
        by = (0.24 + 0.34 * high) * k
        out += Vector((v.x * by, (v.y - 0.02) * (0.25 + 0.35 * high) * k, 0)) * (chest + clav)
        if v.y < 0.0:  # two big chest muscles and a line between them
            out.y -= 0.075 * k * hill(v.z, 1.68, 0.09) * hill(abs(v.x), 0.09, 0.075) * (chest + clav)
        else:
            out.y += 0.03 * k * hill(v.z, 1.66, 0.12) * hill(abs(v.x), 0.09, 0.08) * (chest + clav)
        out.z += 0.050 * k * hill(abs(v.x), 0.10, 0.06) * smooth(1.76, 1.82, v.z) * (chest + clav)  # from the neck to the shoulders
    if w["neck_01"]:
        out += Vector((v.x * 0.75 * k, (v.y - 0.02) * 0.45 * k, 0)) * w["neck_01"]
    arm = w["upperarm"]
    if arm:
        x = abs(v.x)
        by = k * (0.45 + 0.75 * hill(x, 0.22, 0.09) + 0.75 * hill(x, 0.38, 0.075))
        up = 1.15 if v.z > 1.776 else 0.95
        out += Vector((0, (v.y - 0.06) * by * 0.95, (v.z - 1.776) * by * up)) * arm
    low = w["lowerarm"]
    if low:
        by = k * (0.25 + 0.75 * hill(abs(v.x), 0.58, 0.10))
        out += Vector((0, (v.y - 0.058) * by, (v.z - 1.776) * by)) * low
    if w["hand"]:
        out += Vector((0, (v.y - 0.055) * 0.22 * k, (v.z - 1.772) * 0.22 * k)) * w["hand"]
    if w["thigh"]:
        by = k * (0.30 + 0.35 * hill(v.z, 1.0, 0.18))
        out += Vector(((v.x - side * 0.091) * by, (v.y - 0.037) * by, 0)) * w["thigh"]
    if w["calf"]:
        by = k * (0.15 + 0.45 * hill(v.z, 0.50, 0.13))
        out += Vector(((v.x - side * 0.091) * by, (v.y - 0.07) * by, 0)) * w["calf"]
    if w["Head"] and k > 0.5:  # a square jaw
        out += Vector((v.x * 0.16 * smooth(2.06, 1.98, v.z), 0, 0)) * w["Head"]
    return out


GROUPS = ["pelvis", "spine_01", "spine_02", "spine_03", "clavicle", "neck_01", "Head", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot"]


def sort_of(bone):
    for g in GROUPS:
        if bone.startswith(g):
            return g
    return "hand" if bone[:4] in ("inde", "midd", "ring", "pink", "thum") else "foot" if bone.startswith("ball") else "pelvis"


class Person:
    def __init__(self, strong):
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.object.delete()
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "player.glb"))
        self.rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        base = [o for o in bpy.data.objects if o.type == "MESH" and (o.name.startswith("body_") or o.name == "hair")]
        self.v, self.f, self.uv, self.w, self.cloth = [], [], [], [], []
        self.k = strong
        normal = {}
        for o in base:
            first = len(self.v)
            names = [g.name for g in o.vertex_groups]
            for v in o.data.vertices:
                self.v.append(v.co.copy())
                self.w.append([(names[g.group], g.weight) for g in v.groups if g.weight > 0.001])
            layer = o.data.uv_layers[0].data
            for p in o.data.polygons:
                self.f.append([first + i for i in p.vertices])
                self.uv.append([tuple(layer[i].uv) for i in p.loop_indices])
                self.cloth.append(None)
        self.skin = next(m for m in base[0].data.materials)
        for o in [o for o in bpy.data.objects if o.type == "MESH"]:
            bpy.data.objects.remove(o)
        self.split()
        self.v = [flex(v, self.held(i), strong) for i, v in enumerate(self.v)]
        self.n = self.normals()
        self.bare = len(self.f)
        self.tree = BVHTree.FromPolygons(self.v, self.f)

    def held(self, i):
        out = dict.fromkeys(GROUPS, 0.0)
        for bone, w in self.w[i]:
            out[sort_of(bone)] += w
        return out

    def split(self):
        """Every face of the body into four, so muscles have something to be made of."""
        between = {}

        def middle(a, b):
            key = (min(a, b), max(a, b))
            if key not in between:
                w = {}
                for i in key:
                    for bone, much in self.w[i]:
                        w[bone] = w.get(bone, 0) + much / 2
                best = sorted(w.items(), key=lambda q: -q[1])[:4]
                total = sum(q[1] for q in best)
                self.v.append((self.v[a] + self.v[b]) / 2)
                self.w.append([(q[0], q[1] / total) for q in best])
                between[key] = len(self.v) - 1
            return between[key]
        faces, uvs = [], []
        for f, uv in zip(self.f, self.uv):
            held = max(self.held(f[0]).items(), key=lambda q: q[1])[0]
            if held in ("Head", "hand", "foot"):
                faces.append(f)
                uvs.append(uv)
                continue
            for i in range(1, len(f) - 1):
                t, q = [f[0], f[i], f[i + 1]], [uv[0], uv[i], uv[i + 1]]
                m = [middle(t[a], t[(a + 1) % 3]) for a in range(3)]
                u = [tuple((q[a][c] + q[(a + 1) % 3][c]) / 2 for c in range(2)) for a in range(3)]
                faces += [[t[0], m[0], m[2]], [m[0], t[1], m[1]], [m[2], m[1], t[2]], m]
                uvs += [[q[0], u[0], u[2]], [u[0], q[1], u[1]], [u[2], u[1], q[2]], u]
        self.f, self.uv, self.cloth = faces, uvs, [None] * len(faces)

    def normals(self):
        """The same on both sides of a seam, or the clothes would tear."""
        soft = {}
        key = lambda v: tuple(round(c * 2000) for c in v)
        for f in self.f:
            p = [self.v[i] for i in f]
            n = (p[1] - p[0]).cross(p[2] - p[0])
            for q in p:
                soft[key(q)] = soft.get(key(q), Vector()) + n
        return [soft.get(key(v), Vector((0, 0, 1))).normalized() for v in self.v]

    def tile(self, name, spots):
        i = NAMES.index(name)
        return [((i % 4 + (0.5 + min(max(a, 0), 1) * (N - 1)) / N) / 4, 1 - (i // 4 + (0.5 + min(max(b, 0), 1) * (N - 1)) / N) / ROWS) for a, b in spots]

    def wear(self, name, inside, out, scale=1.5, hide=True):
        """Cloth over every face whose corners are all inside, out is how far away from the skin."""
        copy = {}
        for k in range(self.bare):
            f = self.f[k]
            if not all(inside(self.v[i], self.held(i)) for i in f):
                continue
            for i in f:
                if i not in copy:
                    copy[i] = len(self.v)
                    much = out(self.v[i]) if callable(out) else out
                    self.v.append(self.v[i] + self.n[i] * much)
                    self.w.append(self.w[i])
            p = [self.v[i] for i in f]
            n = (p[1] - p[0]).cross(p[2] - p[0])
            flat = [((q.y if abs(n.x) > abs(n.y) else q.x) * scale, -q.z * scale) if abs(n.z) < max(abs(n.x), abs(n.y)) * 1.5 else (q.x * scale, q.y * scale) for q in p]
            low = [math.floor(min(q[c] for q in flat)) for c in range(2)]
            flat = [(q[0] - low[0], q[1] - low[1]) for q in flat]
            over = [max(max(q[c] for q in flat) - 1, 0) for c in range(2)]
            self.f.append([copy[i] for i in f])
            self.uv.append(self.tile(name, [(q[0] - over[0], q[1] - over[1]) for q in flat]))
            self.cloth.append(name)
            if hide:
                self.cloth[k] = "gone"

    def face(self, pts, bone, name, mid, spots=None):
        p = [Vector(q) for q in pts]
        spots = spots or [(0, 1), (1, 1), (1, 0), (0, 0)][:len(p)]
        if (p[1] - p[0]).cross(p[2] - p[0]).dot(sum(p, Vector()) / len(p) - Vector(mid)) < 0:
            p, spots = p[::-1], spots[::-1]
        first = len(self.v)
        self.v += p
        self.w += [[(bone, 1.0)]] * len(p)
        self.f.append(list(range(first, first + len(p))))
        self.uv.append(self.tile(name, spots))
        self.cloth.append(name)

    def box(self, at, size, bone, name, front=None, turn=None):
        """turn is a matrix or nothing. front is another tile for the side that looks along -y."""
        at, h = Vector(at), [s / 2 for s in size]
        for axis in range(3):
            for s in (-1, 1):
                q = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    c = [0, 0, 0]
                    c[axis] = s * h[axis]
                    u, v = [k for k in range(3) if k != axis]
                    c[u], c[v] = a * h[u], b * h[v]
                    q.append(at + (turn @ Vector(c) if turn else Vector(c)))
                self.face(q, bone, front if front and axis == 1 and s < 0 else name, at)

    def loft(self, rings, bone, name, mid, lid=True, sides=14, spots=1.0):
        """rings: (middle, radius x, radius y)"""
        rows = [[Vector(c) + Vector((math.cos(math.tau * i / sides) * a, math.sin(math.tau * i / sides) * b, 0)) for i in range(sides)] for c, a, b in rings]
        for r, (one, two) in enumerate(zip(rows, rows[1:])):
            for i in range(sides):
                j = (i + 1) % sides
                u = [(i % 4) / 4, (i % 4 + 1) / 4]
                self.face([one[i], one[j], two[j], two[i]], bone, name, mid, [(u[0], 1), (u[1], 1), (u[1], 0.6), (u[0], 0.6)])
        if lid:
            c = Vector(rings[-1][0])
            self.face(rows[-1], bone, name, c - (Vector(rings[-1][0]) - Vector(mid)), [(0.5 + 0.5 * math.cos(math.tau * i / sides), 0.5 + 0.5 * math.sin(math.tau * i / sides)) for i in range(sides)])

    def cuff(self, s, x0, x1, bone, name, out, sides=12):
        """The rolled up end of a sleeve, all the way round his arm."""
        tree = BVHTree.FromPolygons(self.v, self.f)
        rows = []
        for x in (x0, x1):
            c, row = Vector((s * x, 0.057, 1.776)), []
            for i in range(sides):
                way = Vector((0, math.cos(math.tau * i / sides), math.sin(math.tau * i / sides)))
                hit = tree.ray_cast(c + way * 0.24, -way, 0.24)
                row.append((hit[0] - c).length if hit[0] else 0.09)
            row = [sorted((row[i - 1], row[i], row[(i + 1) % sides]))[1] for i in range(sides)]
            rows.append([[c + Vector((0, math.cos(math.tau * i / sides), math.sin(math.tau * i / sides))) * (row[i] + o) for i in range(sides)] for o in (out, -0.01)])
        mid = Vector((s * (x0 + x1) / 2, 0.057, 1.776))
        for i in range(sides):
            j = (i + 1) % sides
            self.face([rows[0][0][i], rows[0][0][j], rows[1][0][j], rows[1][0][i]], bone, name, mid, [(0, i % 4 / 4), (0, i % 4 / 4 + 0.25), (0.5, i % 4 / 4 + 0.25), (0.5, i % 4 / 4)])
            for one, two in rows:
                self.face([one[i], one[j], two[j], two[i]], bone, name, mid, [(0, 0), (0.25, 0), (0.25, 0.2), (0, 0.2)])

    def rod(self, a, b, r, bone, name, sides=6):
        a, b = Vector(a), Vector(b)
        way = (b - a).normalized()
        side = way.cross(Vector((0.3, 0.2, 0.9))).normalized()
        up = way.cross(side)
        ring_ = lambda c: [c + (side * math.cos(math.tau * i / sides) + up * math.sin(math.tau * i / sides)) * r for i in range(sides)]
        p, q = ring_(a), ring_(b)
        for i in range(sides):
            j = (i + 1) % sides
            self.face([p[i], p[j], q[j], q[i]], bone, name, (a + b) / 2, [(0, 0), (0.3, 0), (0.3, 1), (0, 1)])
        for c, e in ((p, a), (q, b)):
            self.face(c, bone, name, (a + b) / 2, [(0.5, 0.5)] * sides)

    def skin_at(self, x, z, front=True):
        """How far out his clothes are here, as a place on them."""
        tree = BVHTree.FromPolygons(self.v, [f for f, c in zip(self.f, self.cloth) if c != "gone"])
        hit = tree.ray_cast(Vector((x, -1 if front else 1, z)), Vector((0, 1 if front else -1, 0)))
        return hit[0], hit[1]

    def on(self, x, z, size, bone, name, front=None, deep=0.0, back=False):
        """A flat thing on his chest or back, turned the way the cloth looks."""
        at, n = self.skin_at(x, z, not back)
        n = Vector((n.x, n.y, n.z * 0.5)).normalized()
        turn = n.to_track_quat("-Y", "Z").to_matrix()
        self.box(at + n * (size[1] / 2 - deep), size, bone, name, front, turn)

    def save(self, name):
        keep = [k for k, c in enumerate(self.cloth) if c != "gone"]
        used = {i: n for n, i in enumerate(sorted({i for k in keep for i in self.f[k]}))}
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([self.v[i] for i in used], [], [[used[i] for i in self.f[k]] for k in keep])
        layer = mesh.uv_layers.new(name="UVMap")
        spots = [q for k in keep for q in self.uv[k]]
        for d, uv in zip(layer.data, spots):
            d.uv = uv
        mesh.materials.append(self.skin)
        mesh.materials.append(paint(name + "_cloth", sheet))
        soft = {None, "field", "green", "boot", "vest"}
        for p, k in zip(mesh.polygons, keep):
            p.material_index = 0 if self.cloth[k] is None else 1
            p.use_smooth = self.cloth[k] in soft
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        for i, n in used.items():
            for bone, w in self.w[i]:
                (obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)).add([n], w, "REPLACE")
        obj.parent = self.rig
        obj.modifiers.new("rig", "ARMATURE").object = self.rig
        print("CONVOY", name, "triangles", sum(len(p.vertices) - 2 for p in mesh.polygons))
        for o in [o for o in bpy.data.objects if o.type == "MESH" and o is not obj]:
            bpy.data.objects.remove(o)
        bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS, name + ".glb"), export_format="GLB", export_yup=True, export_animations=False)
        shot(name)


def shot(name):
    """Two pictures to look at."""
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light, scene.display.shading.color_type = "STUDIO", "TEXTURE"
    scene.render.resolution_x, scene.render.resolution_y = 900, 900
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    for label, at, to, lens in [("front", (0.9, -4.2, 1.7), (0, 0, 1.15), 50), ("face", (0.55, -1.5, 1.95), (0, 0, 1.86), 60), ("back", (-1.6, 3.9, 1.9), (0, 0, 1.15), 50)]:
        cam.location = at
        cam.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        scene.render.filepath = os.path.join(HERE, "previews", "convoy_%s_%s.png" % (name, label))
        bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)


def most(w):
    return max(w.items(), key=lambda q: q[1])[0]


def legs(p, high=0.40):
    p.wear("field", lambda v, w: most(w) in ("pelvis", "thigh", "calf") and v.z > high - 0.16 and v.z < 1.40, 0.020)
    p.wear("boot", lambda v, w: most(w) in ("calf", "foot") and v.z < high + 0.14, 0.032, hide=False)


# the general: rolled up sleeves over big arms, medals, a cap with a gold edge, dark glasses and a cigar
g = Person(1.0)
legs(g)
g.wear("green", lambda v, w: most(w) in ("pelvis", "spine_01", "spine_02", "spine_03", "clavicle", "upperarm") and v.z > 1.24 and abs(v.x) < 0.33 and not (abs(v.x) < 0.075 and v.z > 1.86), 0.016)
for s in (-1, 1):
    g.cuff(s, 0.255, 0.335, "upperarm_l" if s > 0 else "upperarm_r", "green", 0.016)
    top, _ = BVHTree.FromPolygons(g.v, g.f).ray_cast(Vector((s * 0.19, 0.055, 3)), Vector((0, 0, -1)))[:2]
    g.box(top + Vector((0, 0, 0.012)), (0.15, 0.085, 0.022), "clavicle_l" if s > 0 else "clavicle_r", "gold")
    q = [top + Vector((x, y, 0.025)) for x, y in ((-0.068, -0.035), (0.068, -0.035), (0.068, 0.035), (-0.068, 0.035))]
    g.face(q, "clavicle_l" if s > 0 else "clavicle_r", "stars", top, [(0.3, 1), (0.3, 0), (0.7, 0), (0.7, 1)])
g.on(0.105, 1.70, (0.125, 0.012, 0.085), "spine_03", "black", "bars", 0.004)
for k in range(3):  # medals on ribbons
    g.on(0.065 + 0.042 * k, 1.625, (0.026, 0.010, 0.045), "spine_03", "bars", "bars", 0.002)
    g.on(0.065 + 0.042 * k, 1.592, (0.034, 0.014, 0.034), "spine_03", "gold", None, 0.002)
g.on(-0.105, 1.70, (0.10, 0.010, 0.026), "spine_03", "gold", "black", 0.003)
ring_at = [((0, 0.03, z), 0.185, 0.128) for z in (1.255, 1.315)]
g.loft(ring_at, "pelvis", "boot", (0, 0.03, 1.28), lid=False)
g.box((0, -0.105, 1.285), (0.075, 0.022, 0.058), "pelvis", "gold")
g.box((-0.215, 0.03, 1.10), (0.06, 0.10, 0.20), "thigh_r", "boot")
g.box((-0.225, 0.045, 1.215), (0.04, 0.055, 0.09), "thigh_r", "gun")
hat = (0, 0.012, 2.15)
g.loft([((0, 0.014, 2.125), 0.088, 0.108), ((0, 0.014, 2.165), 0.090, 0.110)], "Head", "black", hat, lid=False)
g.loft([((0, 0.014, 2.165), 0.092, 0.112), ((0, 0.010, 2.175), 0.092, 0.112)], "Head", "gold", hat, lid=False)
g.loft([((0, 0.010, 2.175), 0.092, 0.112), ((0, -0.002, 2.225), 0.140, 0.158), ((0, 0.004, 2.245), 0.134, 0.150), ((0, 0.010, 2.250), 0.06, 0.07)], "Head", "green", hat)
for i in range(6):  # the peak of the cap
    a, b = [math.pi * (1.14 + 0.72 * k / 6) for k in (i, i + 1)]
    inner = lambda t: Vector((math.cos(t) * 0.088, 0.014 + math.sin(t) * 0.108, 2.137))
    outer = lambda t: Vector((math.cos(t) * 0.112, 0.004 + math.sin(t) * 0.175, 2.108))
    for side in (3.0, 0.0):
        g.face([inner(a), inner(b), outer(b), outer(a)], "Head", "black", (0, 0, side))
    g.face([outer(a), outer(b), outer(b) + Vector((0, 0, 0.007)), outer(a) + Vector((0, 0, 0.007))], "Head", "gold", (0, 0, 2.1))
g.face([(-0.026, -0.138, 2.185), (0.026, -0.138, 2.185), (0.026, -0.158, 2.232), (-0.026, -0.158, 2.232)], "Head", "stars", (0, 0, 2.2), [(0.3, 0.27), (0.7, 0.27), (0.7, 0.04), (0.3, 0.04)])
eyes, _ = g.skin_at(0.028, 2.062)
for s in (-1, 1):
    y = eyes.y - 0.014
    lens = [(s * 0.008, y, 2.080), (s * 0.058, y + 0.010, 2.082), (s * 0.060, y + 0.012, 2.056), (s * 0.034, y + 0.002, 2.040), (s * 0.010, y, 2.054)]
    g.face(lens, "Head", "shade", (0, 0.1, 2.06), [(0, 0), (1, 0), (1, 0.6), (0.5, 1), (0, 0.6)])
    g.rod((s * 0.058, y + 0.010, 2.078), (s * 0.074, y + 0.09, 2.074), 0.0035, "Head", "gold", 4)
g.rod((-0.060, eyes.y - 0.006, 2.084), (0.060, eyes.y - 0.006, 2.084), 0.0035, "Head", "gold", 4)
lips, _ = g.skin_at(-0.018, 1.995)
g.rod(lips + Vector((0, 0.01, 0)), lips + Vector((-0.030, -0.085, -0.004)), 0.0105, "Head", "leaf")
g.rod(lips + Vector((-0.030, -0.085, -0.004)), lips + Vector((-0.034, -0.097, -0.0045)), 0.0108, "Head", "ember")
g.save("general")

# a soldier: helmet, goggles, a vest with pouches, long sleeves, gloves and a rifle on a strap
p = Person(0.34)
legs(p)
p.wear("field", lambda v, w: most(w) in ("pelvis", "spine_01", "spine_02", "spine_03", "clavicle", "upperarm", "lowerarm") and v.z > 1.24 and abs(v.x) < 0.80 and not (abs(v.x) < 0.06 and v.z > 1.85), 0.018)
p.wear("boot", lambda v, w: most(w) in ("hand", "lowerarm") and abs(v.x) > 0.765, 0.005)
p.wear("vest", lambda v, w: most(w) in ("spine_01", "spine_02", "spine_03", "clavicle") and 1.36 < v.z < 1.84 and abs(v.x) < 0.20, 0.048, hide=False)
for x in (-0.095, 0.0, 0.095):
    p.on(x, 1.47, (0.082, 0.045, 0.125), "spine_02", "vest", None, 0.006)
p.on(0.075, 1.69, (0.075, 0.03, 0.05), "spine_03", "flag", "flag", 0.004)
p.box((0, 0.235, 1.62), (0.30, 0.17, 0.42), "spine_03", "field")
p.box((0, 0.235, 1.86), (0.36, 0.11, 0.11), "spine_03", "vest")
for s in (-1, 1):
    knee, _ = p.skin_at(s * 0.095, 0.70)
    p.box(knee + Vector((0, -0.004, 0)), (0.105, 0.035, 0.12), "calf_l" if s > 0 else "calf_r", "black")
p.loft([((0, 0.028, 2.085), 0.112, 0.135), ((0, 0.024, 2.13), 0.114, 0.137), ((0, 0.018, 2.19), 0.104, 0.122), ((0, 0.014, 2.235), 0.072, 0.085), ((0, 0.012, 2.252), 0.030, 0.036)], "Head", "field", (0, 0.02, 2.12))
p.loft([((0, 0.022, 2.150), 0.1155, 0.1365), ((0, 0.022, 2.172), 0.1145, 0.1335)], "Head", "black", (0, 0.02, 2.12), lid=False)
p.box((0, -0.118, 2.165), (0.13, 0.030, 0.048), "Head", "black", "shade")
for s in (-1, 1):  # the strap under his chin
    p.face([(s * 0.092, 0.02, 2.10), (s * 0.092, 0.036, 2.10), (s * 0.052, -0.035, 1.955), (s * 0.052, -0.052, 1.958)], "Head", "black", (0, 0, 2.0))
from mathutils import Matrix  # noqa: E402
tilt = Matrix.Rotation(0.62, 3, "Y")
mid = p.skin_at(0.0, 1.50)[0] + Vector((0.0, -0.045, 0.02))
for at, size, name in [((0, 0, 0), (0.30, 0.040, 0.062), "gun"), ((0.24, 0, 0.004), (0.20, 0.034, 0.044), "gun"), ((-0.24, 0, -0.012), (0.17, 0.032, 0.075), "black"), ((-0.02, 0, -0.085), (0.045, 0.028, 0.115), "black"),
                       ((-0.115, 0, -0.065), (0.035, 0.028, 0.075), "black"), ((0.02, 0, 0.050), (0.13, 0.022, 0.028), "black")]:
    p.box(mid + tilt @ Vector(at), size, "spine_03", name, None, tilt)
p.rod(mid + tilt @ Vector((0.34, 0, 0.006)), mid + tilt @ Vector((0.50, 0, 0.006)), 0.011, "spine_03", "black")
p.save("soldier")
png(os.path.join(HERE, "previews", "convoy_paint.png"), np.kron(sheet[..., :3], np.ones((3, 3, 1))))
