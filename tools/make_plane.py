"""The transport plane everybody jumps out of, and the poop parachute. PSX style, 64 pixel tiles.

Run:  blender --background --factory-startup --python-exit-code 1 --python tools/make_plane.py
Writes game/models/plane.glb and game/models/chute.glb.
All places are in metres as in the game: x right, y up, the nose looks along -z. The floor is at y 0.25.
"""
import math
import os

import bpy

BRUSHES = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_textures.py")).read().split("# ------------------------------------------------------------------ the ground")[0]
exec(BRUSHES)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
px, py = (X * N).astype(int), (Y * N).astype(int)


# ------------------------------------------------------------------- the picture
def metal(dark, mid, light, seed, rust=0.0):
    t = 0.5 + 0.34 * (cloudy(4, seed) - 0.5) + (np.random.default_rng(seed).random((N, N)) - 0.5) * 0.10
    c = ramp(t, dark, mid, light)
    if rust:
        c = mix(c, ramp(cloudy(5, seed + 9), "4a3626", "7a5636"), (cloudy(6, seed + 5) > 1.0 - rust) * 0.7)
    return c


def lines(c, every_x, every_y, off=(0, 0), deep=0.70):
    """Plates: a dark seam with a light edge under it, and rivets along it."""
    for along, across, every, start in [(px, py, every_x, off[0]), (py, px, every_y, off[1])]:
        if every:
            k = (along + start) % every
            c = np.where((k == 0)[..., None], c * deep, c)
            c = np.where((k == 1)[..., None], c * 1.10, c)
            c = np.where(((k == 3) & (across % 4 == 1))[..., None], c * 0.78, c)
    return c


GLYPHS = {"U": "10001 10001 10001 10001 10001 10001 01110", "S": "01111 10000 10000 01110 00001 00001 11110", "A": "01110 10001 10001 11111 10001 10001 10001",
          "R": "11110 10001 10001 11110 10100 10010 10001", "M": "10001 11011 10101 10101 10001 10001 10001", "Y": "10001 10001 01010 00100 00100 00100 00100", " ": "000 000 000 000 000 000 000"}


def words(text, big):
    rows = [[int(b) for ch in text for b in GLYPHS[ch].split()[y] + "0"] for y in range(7)]
    return np.kron(np.array(rows), np.ones((big[1], big[0]), int)).astype(bool)


def star(cx, cy, r, turn=0.0):
    x, y = X * N + 0.5 - cx, Y * N + 0.5 - cy
    a = (np.arctan2(x, -y) + turn) % (math.tau / 5)
    a = np.minimum(a, math.tau / 5 - a)
    far = np.hypot(x, y)
    inner = 0.40
    # the straight edge between a tip and the notch beside it
    ax, ay = 1.0, 0.0
    bx, by = inner * math.cos(math.tau / 10), inner * math.sin(math.tau / 10)
    qx, qy = far / r * np.cos(a), far / r * np.sin(a)
    return (bx - ax) * (qy - ay) - (by - ay) * (qx - ax) > 0


GREEN = ("474f3e", "5f6a52", "76816a")
hull = lines(metal(*GREEN, 21, 0.10), 32, 32)
hull = np.where(((py > 40) & (noise(16, 2, 31) > 0.72))[..., None], hull * 0.88, hull)  # dirt runs down
belly = lines(metal("565b56", "6f756e", "858b83", 22, 0.12), 32, 32)
top = lines(metal("3f4638", "545e49", "6a745d", 23, 0.06), 32, 32)
glass = lines(metal(*GREEN, 24), 0, 0)
pane = (py > 14) & (py < 52) & (px % 32 > 3) & (px % 32 < 30)
glass = np.where(pane[..., None], ramp(0.75 - Y * 0.8 + 0.25 * ((px + py) % 32 < 8), "18242b", "2f4a55", "7fa3a8"), glass)
frame = pane ^ ((py > 16) & (py < 50) & (px % 32 > 5) & (px % 32 < 28))
glass = np.where(frame[..., None], rgb("23281f"), glass)
nacelle = lines(metal("454b40", "5a6350", "707a62", 25), 32, 16)
nacelle = np.where(((px > 44) & (px < 58) & (py % 8 < 3))[..., None], nacelle * 0.45, nacelle)
nacelle = np.where((px < 5)[..., None], rgb("2a2c29"), nacelle)

wall = lines(metal("5d6660", "7b857c", "949d92", 26), 16, 32, deep=0.62)
wall = np.where(((py > 27) & (py < 31))[..., None], ramp(X * 0 + 0.5 + 0.3 * (px % 8 < 2), "3b3a36", "6a665c"), wall)  # pipes
wall = np.where(((py > 9) & (py < 12))[..., None], wall * np.array([1.25, 0.85, 0.5]), wall)
floor = lines(metal("474a48", "62665f", "7b7d74", 27, 0.18), 16, 16, deep=0.6)
floor = np.where(((px % 16 > 6) & (px % 16 < 10) & (py % 16 > 6) & (py % 16 < 10))[..., None], floor * 0.6, floor)
seat = ramp(0.5 + 0.25 * np.sin(px * math.pi / 4) + 0.2 * (cloudy(5, 28) - 0.5), "64201b", "93332a", "b85343")
seat = np.where((py % 16 < 2)[..., None], seat * 0.6, seat)
web = ((px % 10 < 3) | (py % 10 < 3))
net = np.where(web[..., None], ramp(0.4 + 0.4 * ((px + py) % 5 < 2), "5e4a2c", "8d713f", "b39455"), 0.0)
crate = lines(metal("4b4a2f", "656440", "7d7b52", 29, 0.10), 0, 21, deep=0.55)
crate = np.where(((px < 5) | (px > 58) | (py < 4) | (py > 59))[..., None], crate * 0.72, crate)
stencil = words("US", (2, 2))
crate[25:25 + 14, 21:21 + stencil.shape[1]][stencil] = rgb("d6cba0")
ramp_top = floor.copy()
warn = (px + py) % 16 < 8
ramp_top = np.where((py > 55)[..., None], np.where(warn[..., None], rgb("d2a32c"), rgb("2b2a27")), ramp_top)
ramp_top = np.where((((px > 6) & (px < 10)) | ((px > 53) & (px < 57)))[..., None], rgb("8b8a80") * (0.8 + 0.3 * (py % 4 < 2))[..., None], ramp_top)
blade = ramp(0.5 + 0.3 * (X - 0.5), "1f2020", "3a3c3a", "565852")
blade = np.where((py < 9)[..., None], rgb("d9a92f") * 0.95, blade)
band = lines(metal(*GREEN, 21, 0.10), 32, 32)
roundel = band.copy()
ring_ = np.hypot(X * N - 31.5, Y * N - 31.5)
roundel = np.where((ring_ < 27)[..., None], rgb("33424d"), roundel)
roundel = np.where(((ring_ > 24.5) & (ring_ < 27))[..., None], rgb("d9d8c8"), roundel)
roundel = np.where(star(32, 33.5, 24)[..., None], rgb("e4e2d2") * (0.92 + 0.12 * cloudy(6, 33))[..., None], roundel)
text = words("US ARMY", (3, 3))
name = np.concatenate([band, band], 1)
at = (128 - text.shape[1]) // 2 + 1
name[21:21 + 21, at:at + text.shape[1]][text] = rgb("e4e2d2")
name *= (0.94 + 0.10 * np.concatenate([cloudy(6, 34)] * 2, 1))[..., None]
lamp = np.ones((N, N, 3)) * 0.92
lamp = np.where(((px % 16 < 2) | (py % 16 < 2))[..., None], 0.62, lamp)

# the club inside: padded walls with buttons, a roof with stars, velvet, and speakers
u_, v_ = (px + py) % 32, (px - py) % 32
puff = np.minimum(np.minimum(u_, 32 - u_), np.minimum(v_, 32 - v_)) / 16.0
club = ramp(0.12 + 0.95 * puff ** 0.6 + 0.10 * (cloudy(6, 61) - 0.5), "170d24", "38204f", "5b3680")
dot = np.minimum(np.hypot((px % 32) - 0, (py % 32) - 0), np.hypot((px % 32) - 32, (py % 32) - 32))
dot = np.minimum(dot, np.minimum(np.hypot((px % 32) - 32, py % 32), np.hypot(px % 32, (py % 32) - 32)))
dot = np.minimum(dot, np.hypot((px % 32) - 16, (py % 32) - 16))
club = np.where((dot < 2.3)[..., None], rgb("d8a640"), club)
roof = ramp(0.3 + 0.5 * (cloudy(3, 62) - 0.5), "0b0b18", "16152e", "26204a")
spark = np.random.default_rng(63).random((N, N))
roof = np.where((spark > 0.988)[..., None], rgb("ffffff"), np.where((spark > 0.972)[..., None], rgb("8f8bd0"), roof))
velvet = ramp(0.45 + 0.42 * np.sin(px * math.tau / 16) * 0.8 + 0.15 * (cloudy(5, 64) - 0.5), "4a0f3c", "8e2070", "d0489c")
velvet = np.where((py < 5)[..., None], rgb("d8a640") * (0.8 + 0.25 * (px % 4 < 2))[..., None], velvet)
box_ = ramp(0.4 + 0.3 * (noise(24, 2, 65) - 0.5), "14151a", "1f2128", "2f323c")
box_ = np.where(((px < 2) | (px > 61) | (py < 2) | (py > 61))[..., None], rgb("565b68"), box_)
for cy, big in ((17, 10), (43, 18)):
    far = np.hypot(px - 31.5, py - cy)
    box_ = np.where((far < big)[..., None], ramp(0.3 + 0.7 * (far / big) ** 2, "0a0a0d", "24262e", "50545f"), box_)
    box_ = np.where(((far < big) & (far > big - 2))[..., None], rgb("aeb4c4"), box_)
    box_ = np.where((far < big * 0.32)[..., None], rgb("767c8c"), box_)

ALL = {"hull": hull, "belly": belly, "top": top, "glass": glass, "nacelle": nacelle, "wall": wall, "floor": floor, "seat": seat, "net": net, "crate": crate, "ramp": ramp_top,
       "blade": blade, "roundel": roundel, "name": name[:, :64], "name2": name[:, 64:], "lamp": lamp,
       "club": club, "roof": roof, "velvet": velvet, "speaker": box_}
ROWS = 5
NAMES = list(ALL)
sheet = np.ones((N * ROWS, N * 4, 4))
for i, key in enumerate(NAMES):
    col = few_colors(np.clip(ALL[key], 0, 1), 16, 0.03)
    a = web.astype(float) if key == "net" else np.ones((N, N))
    sheet[i // 4 * N:i // 4 * N + N, i % 4 * N:i % 4 * N + N] = np.dstack([col, a])


def paint(label, pixels, alpha=False):
    h, w = pixels.shape[:2]
    image = bpy.data.images.new(label, w, h, alpha=True)
    image.pixels.foreach_set(np.flipud(pixels).astype(np.float32).ravel())
    image.pack()
    m = bpy.data.materials.new(label)
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image, node.interpolation = image, "Closest"
    m.node_tree.links.new(node.outputs["Color"], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    if alpha:
        m.node_tree.links.new(node.outputs["Alpha"], m.node_tree.nodes["Principled BSDF"].inputs["Alpha"])
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1.0
    return m


# -------------------------------------------------------------------- the shapes
class Part:
    """Faces with a tile each. pivot is the place the part turns round."""

    def __init__(self, label, pivot=(0, 0, 0)):
        self.label, self.pivot = label, np.array(pivot, float)
        self.v, self.f, self.uv = [], [], []

    def face(self, pts, tile, mid, spots=None):
        """mid is a point behind the face. spots go from the top left of the tile, 0 to 1."""
        p = [np.array(q, float) for q in pts]
        if spots is None:
            spots = [(0, 1), (1, 1), (1, 0), (0, 0)][:len(p)]
        n = np.cross(p[1] - p[0], p[2] - p[0])
        if np.dot(n, sum(p) / len(p) - np.array(mid, float)) < 0:
            p, spots = p[::-1], spots[::-1]
        first = len(self.v)
        self.v += [q - self.pivot for q in p]
        self.f.append(tuple(range(first, first + len(p))))
        i = NAMES.index(tile) if tile else 0
        for a, b in spots:
            if tile:
                self.uv.append(((i % 4 + (0.5 + a * (N - 1)) / N) / 4, 1 - (i // 4 + (0.5 + b * (N - 1)) / N) / ROWS))
            else:
                self.uv.append((a, 1 - b))

    def box(self, lo, hi, tile, skip="", tiles={}):
        x0, y0, z0 = lo
        x1, y1, z1 = hi
        mid = [(a + b) / 2 for a, b in zip(lo, hi)]
        for side, q in {"l": [(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], "r": [(x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0)],
                        "f": [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)], "b": [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
                        "u": [(x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0)], "d": [(x0, y0, z1), (x1, y0, z1), (x1, y0, z0), (x0, y0, z0)]}.items():
            if side not in skip:
                self.face(q, tiles.get(side, tile), mid)

    def build(self, material):
        mesh = bpy.data.meshes.new(self.label)
        mesh.from_pydata([(q[0], -q[2], q[1]) for q in self.v], [], self.f)
        layer = mesh.uv_layers.new(name="UVMap")
        for d, uv in zip(layer.data, self.uv):
            d.uv = uv
        mesh.materials.append(material)
        obj = bpy.data.objects.new(self.label, mesh)
        obj.location = (self.pivot[0], -self.pivot[2], self.pivot[1])
        bpy.context.scene.collection.objects.link(obj)
        self.count = sum(len(f) - 2 for f in self.f)
        return self


def save(path, parts):
    print("PLANE", os.path.basename(path), {p.label: p.count for p in parts}, "together", sum(p.count for p in parts))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


# ---------------------------------------------------------------------- outside
#        z      half   top   bottom
RINGS = [(-13.5, 0.40, 1.95, 1.25), (-12.6, 1.30, 2.60, 0.55), (-11.2, 1.90, 3.05, 0.10), (-10.0, 2.20, 4.20, -0.10), (-8.4, 2.30, 4.40, -0.20), (-5.0, 2.30, 4.40, -0.20),
         (-1.6, 2.30, 4.40, -0.20), (1.7, 2.30, 4.40, -0.20), (5.0, 2.30, 4.40, -0.20), (10.6, 1.95, 4.40, 1.90), (14.2, 0.55, 4.25, 3.30)]


def section(z, half, up, low):
    tall = up - low
    right = [(0.50 * half, up), (0.92 * half, up - 0.16 * tall), (half, up - 0.50 * tall), (0.90 * half, low + 0.13 * tall), (0.62 * half, low)]
    return [(x, y, z) for x, y in right] + [(-x, y, z) for x, y in right[::-1]]


body = Part("hull")
rows = [section(*r) for r in RINGS]
SKIN = ["hull", "hull", "hull", "belly", "belly", "belly", "hull", "hull", "hull", "top"]
for k in range(len(rows) - 1):
    a, b = rows[k], rows[k + 1]
    mid = (0, sum(q[1] for q in a + b) / 20, (a[0][2] + b[0][2]) / 2)
    for i in range(10):
        j = (i + 1) % 10
        if k == 8 and i == 4:  # the ramp goes here
            continue
        skin = SKIN[i]
        if k == 2 and i in (0, 8, 9):
            skin = "glass"
        if k == 1 and i == 9:
            skin = "glass"
        # the top of the tile is up on the sides, and the front of it is the nose
        q = [a[i], b[i], b[j], a[j]]
        if i < 5:
            spots = [(0, 0), (1, 0), (1, 1), (0, 1)]
        else:
            spots = [(0, 1), (1, 1), (1, 0), (0, 0)]
        if skin == "glass" and i == 9:
            spots = [(1, 0), (1, 1), (0, 1), (0, 0)][::-1]
            spots = [(0, 1), (0, 0), (1, 0), (1, 1)]
        body.face(q, skin, mid, spots)
body.face(rows[0][1:4] + rows[0][6:9], "belly", (0, 1.6, -12), [(0.2, 0), (0, 0.5), (0.2, 1), (0.8, 1), (1, 0.5), (0.8, 0)])
body.face([rows[-1][0], rows[-1][2], rows[-1][7], rows[-1][9]], "hull", (0, 3.8, 13))

# wings, with a little sweep and thinner tips
for s in (-1, 1):
    ribs = [(0.0, -2.3, 2.3, 4.30, 4.85), (6.0, -2.1, 2.0, 4.45, 4.92), (12.0, -1.7, 1.5, 4.62, 4.98), (18.0, -1.2, 0.9, 4.80, 5.02)]
    for a, b in zip(ribs, ribs[1:]):
        ring = lambda r: [(s * r[0], r[3] + 0.18, r[1]), (s * r[0], r[4], r[1] * 0.45), (s * r[0], r[4] - 0.12, r[2]), (s * r[0], r[3], r[1] * 0.3)]
        p, q = ring(a), ring(b)
        mid = (s * (a[0] + b[0]) / 2, (a[3] + a[4]) / 2, 0.0)
        for i, skin in enumerate(["top", "top", "belly", "belly"]):
            j = (i + 1) % 4
            body.face([p[i], q[i], q[j], p[j]], skin, mid)
    body.face(q, "top", (0, 4.9, 0))

    # four engines
    for x in (5.4, 10.6):
        up = 4.42 + x * 0.012
        rings = [(-5.0, 0.50), (-3.6, 0.72), (0.6, 0.44)]
        ring = lambda z, r: [(s * x + r * math.sin(math.tau * (i + 0.5) / 6), up - 0.12 + r * 1.1 * math.cos(math.tau * (i + 0.5) / 6), z) for i in range(6)]
        for (z0, r0), (z1, r1) in zip(rings, rings[1:]):
            p, q = ring(z0, r0), ring(z1, r1)
            for i in range(6):
                j = (i + 1) % 6
                body.face([p[i], q[i], q[j], p[j]], "nacelle", (s * x, up - 0.12, (z0 + z1) / 2), [(0, 0.15 * i), (1, 0.15 * i), (1, 0.15 * i + 0.15), (0, 0.15 * i + 0.15)])
        body.face(ring(*rings[0]), "blade", (s * x, up, 0), [(0.3, 0.4), (0.6, 0.4), (0.7, 0.6), (0.6, 0.9), (0.3, 0.9), (0.2, 0.6)])

    # tail wings
    p = [(s * 0.3, 4.15, 10.4), (s * 0.3, 4.38, 11.4), (s * 0.3, 4.22, 13.6)]
    q = [(s * 6.6, 4.28, 11.8), (s * 6.6, 4.40, 12.4), (s * 6.6, 4.32, 13.5)]
    for i, skin in enumerate(["top", "top", "belly"]):
        j = (i + 1) % 3
        body.face([p[i], q[i], q[j], p[j]], skin, (s * 3, 4.27, 12.2))
    body.face(q, "top", (0, 4.3, 12.5))

    # the bulge for the wheels
    prof = [(1.95, -0.35, -2.6), (2.95, -0.25, -1.6), (2.95, -0.25, 3.6), (1.95, -0.35, 5.0)]
    upper = [(1.95, 1.35, -2.6), (2.80, 1.10, -1.6), (2.80, 1.10, 3.6), (1.95, 1.35, 5.0)]
    for i in range(3):
        body.face([(s * prof[i][0], prof[i][1], prof[i][2]), (s * prof[i + 1][0], prof[i + 1][1], prof[i + 1][2]), (s * upper[i + 1][0], upper[i + 1][1], upper[i + 1][2]), (s * upper[i][0], upper[i][1], upper[i][2])], "hull", (0, 0.4, 1))
        body.face([(s * upper[i][0], upper[i][1], upper[i][2]), (s * upper[i + 1][0], upper[i + 1][1], upper[i + 1][2]), (s * 1.95, 1.55, upper[i + 1][2]), (s * 1.95, 1.55, upper[i][2])], "hull", (s * 2.2, -1, 1))
    body.face([(s * q_[0], q_[1], q_[2]) for q_ in prof], "belly", (s * 2, 1, 1))

    # words and stars. The left side reads from the nose back, the right side from the tail
    lower, higher = (2.30 + 0.03, 2.10), (2.30 * 0.92 + 0.03, 3.66)
    on = lambda y, z: (s * (lower[0] + (higher[0] - lower[0]) * (y - lower[1]) / (higher[1] - lower[1])), y, z)
    z0, z1 = (-8.2, -2.6)
    start, end = (z0, z1) if s < 0 else (z1, z0)
    half = (z0 + z1) / 2
    cut = (18 / 64, 46 / 64)
    for tile, a, b in [("name", start, half), ("name2", half, end)]:
        body.face([on(2.22, a), on(2.22, b), on(3.46, b), on(3.46, a)], tile, (0, 2.8, half), [(0, cut[1]), (1, cut[1]), (1, cut[0]), (0, cut[0])])
    a, b = (6.0, 7.9) if s < 0 else (7.9, 6.0)
    back = lambda y, z: (s * (2.36 - (z - 5.0) * 0.062 - max(y - 2.9, 0) * 0.13), y, z)
    body.face([back(2.35, a), back(2.35, b), back(4.0, b), back(4.0, a)], "roundel", (0, 3, 7))
    a, b = (-0.9, 1.3)
    body.face([(s * 14.0, 5.035, b * 0.9), (s * 16.2, 5.06, b * 0.9), (s * 16.2, 5.06, a * 0.9), (s * 14.0, 5.035, a * 0.9)], "roundel", (s * 15, 0, 0))

# the fin
fin = [(4.30, 7.2), (5.1, 9.4), (9.4, 12.2), (9.4, 14.3), (4.25, 14.0)]
for s in (-1, 1):
    side = [(s * (0.20 if y < 6 else 0.10), y, z) for y, z in fin]
    body.face([side[1], side[4], side[3], side[2]], "hull", (0, 7, 12), [(0, 1), (1, 1), (1, 0), (0.3, 0)])
    body.face([side[0], side[4], side[1]], "hull", (0, 7, 12), [(0, 1), (1, 1), (0.4, 0.6)])
    a, b = (12.3, 13.9) if s < 0 else (13.9, 12.3)
    body.face([(s * 0.17, 6.6, a), (s * 0.17, 6.6, b), (s * 0.14, 8.2, b), (s * 0.14, 8.2, a)], "roundel", (0, 7, 13))
for (y0, z0), (y1, z1) in zip(fin[:4], fin[1:4]):
    w0, w1 = [0.20 if y < 6 else 0.10 for y in (y0, y1)]
    body.face([(-w0, y0, z0), (w0, y0, z0), (w1, y1, z1), (-w1, y1, z1)], "top", (0, 6, 12.8))
body.face([(-0.2, 4.25, 14.0), (0.2, 4.25, 14.0), (0.1, 9.4, 14.3), (-0.1, 9.4, 14.3)], "top", (0, 6, 12.8))

# ----------------------------------------------------------------------- inside
room = Part("inside")
SHAPE = [(1.98, 0.25), (2.12, 1.90), (1.95, 3.25), (1.20, 3.95)]
shape = SHAPE + [(-x, y) for x, y in SHAPE[::-1]]
cuts = [-8.2, -6.0, -3.8, -1.6, 0.6, 2.8, 5.0]
for z0, z1 in zip(cuts, cuts[1:]):
    for i in range(7):
        (x0, y0), (x1, y1) = shape[i], shape[i + 1]
        # seen from inside, so the point behind it is far out
        out = ((x0 + x1) * 4, 2 + ((y0 + y1) / 2 - 2) * 6 + (9 if i == 3 else 0), (z0 + z1) / 2)
        room.face([(x0, y0, z0), (x0, y0, z1), (x1, y1, z1), (x1, y1, z0)], "roof" if i in (2, 3, 4) else "club", out)
    room.face([(-1.98, 0.25, z1), (1.98, 0.25, z1), (1.98, 0.25, z0), (-1.98, 0.25, z0)], "floor", (0, -5, z0))
room.face([(x, y, -8.2) for x, y in shape], "roof", (0, 2, -20), [(0.95, 1), (1, 0.5), (0.95, 0.2), (0.8, 0), (0.2, 0), (0.05, 0.2), (0, 0.5), (0.05, 1)])
room.face([(-0.55, 0.25, -8.15), (0.55, 0.25, -8.15), (0.55, 2.7, -8.15), (-0.55, 2.7, -8.15)], "crate", (0, 2, -20))
# hoops along the hull
for z in (-6.0, -3.8, -1.6, 0.6, 2.8, 4.95):
    for i in range(7):
        (x0, y0), (x1, y1) = shape[i], shape[i + 1]
        ins = lambda x, y: (x * 0.945, 2.0 + (y - 2.0) * 0.94)
        (u0, w0), (u1, w1) = ins(x0, y0), ins(x1, y1)
        if i in (0, 6):
            w0, w1 = max(w0, 0.25), max(w1, 0.25)
        room.face([(u0, w0, z - 0.11), (u0, w0, z + 0.11), (u1, w1, z + 0.11), (u1, w1, z - 0.11)], "belly", (x0 * 9, 2 + (y0 + y1 - 4) * 9 + (9 if i == 3 else 0), z), [(0, 1), (0.12, 1), (0.12, 0), (0, 0)])
# benches with red webbing
for s in (-1, 1):
    for z0, z1 in [(-4.9, -2.8), (-2.8, 1.0), (1.0, 4.8)]:
        room.face([(s * 1.42, 0.80, z0), (s * 1.42, 0.80, z1), (s * 1.92, 0.74, z1), (s * 1.92, 0.74, z0)], "velvet", (0, -9, 0), [(0, 0.1), (1, 0.1), (1, 1), (0, 1)])
        # a long velvet couch: a front down to the floor and a fat cushion behind the back
        room.face([(s * 1.42, 0.25, z0), (s * 1.42, 0.25, z1), (s * 1.42, 0.80, z1), (s * 1.42, 0.80, z0)], "velvet", (s * 9, 0.7, 0), [(0, 1), (1, 1), (1, 0), (0, 0)])
        room.face([(s * 1.80, 0.76, z0), (s * 1.80, 0.76, z1), (s * 1.84, 1.48, z1), (s * 1.84, 1.48, z0)], "velvet", (s * 9, 1.4, 0), [(0, 1), (1, 1), (1, 0), (0, 0)])
        room.face([(s * 1.84, 1.48, z0), (s * 1.84, 1.48, z1), (s * 2.10, 1.50, z1), (s * 2.10, 1.50, z0)], "velvet", (s * 1.9, -9, 0), [(0, 0.04), (1, 0.04), (1, 0), (0, 0)])
# two towers of speakers beside the music
for s in (-1, 1):
    lo, hi = sorted((s * 1.02, s * 1.88))
    for y0, y1, z in [(0.25, 1.35, -6.0), (1.35, 2.35, -6.1), (2.35, 3.05, -6.25)]:
        room.box((lo, y0, z - 0.7), (hi, y1, z), "belly", "df", {"b": "speaker"})
# the hull above the ramp
for i in range(1, 6):
    (x0, y0), (x1, y1) = shape[i], shape[i + 1]
    up = lambda y: max(y, 2.6)
    room.face([(x0, y0, 5.0), (x0 * 0.86, up(y0), 10.5), (x1 * 0.86, up(y1), 10.5), (x1, y1, 5.0)], "roof" if i in (2, 3, 4) else "club", (x0 * 9, 2 + (y0 + y1 - 4) * 9 + (9 if i == 3 else 0), 7))
tail = [(x * 0.86, max(y, 2.6), 10.45) for x, y in shape[1:7]]
room.face(tail, "club", (0, 3, 40), [(0.95, 1), (0.9, 0.4), (0.7, 0), (0.3, 0), (0.1, 0.4), (0.05, 1)])
# boxes the lamps sit in
for z in (4.6, -2.0):
    room.box((-0.42, 3.62, z - 0.12), (0.42, 3.90, z + 0.12), "belly", "u")

red, green = Part("lamp_red"), Part("lamp_green")
for z in (4.6, -2.0):
    for part, x in ((red, -0.2), (green, 0.2)):
        part.box((x - 0.14, 3.50, z - 0.15), (x + 0.14, 3.74, z + 0.15), "lamp", "u")

# ------------------------------------------------------------------ what moves
door = Part("ramp", (0, 0.25, 5.0))
L = 5.95
lo, hi = [(-1.42, 0.25, 5.0), (1.42, 0.25, 5.0), (1.18, 0.25, 5.0 + L), (-1.18, 0.25, 5.0 + L)], []
hi = [(x, -0.20 if z < 6 else 0.10, z) for x, y, z in lo]
door.face([lo[3], lo[2], lo[1], lo[0]], "ramp", (0, -9, 8))
door.face([hi[0], hi[1], hi[2], hi[3]], "belly", (0, 9, 8))
for i in (1, 2, 3):
    j = (i + 1) % 4
    door.face([lo[i], lo[j], hi[j], hi[i]], "ramp" if i == 2 else "belly", (0, 0.1, 8), [(0, 0.88), (1, 0.88), (1, 1), (0, 1)])
props, discs = [], []
n = 0
for x in (-10.6, -5.4, 5.4, 10.6):
    up = 4.42 + abs(x) * 0.012 - 0.12
    hub = Part("prop_%d" % n, (x, up, -5.05))
    for i in range(5):
        a, b = [(x + 0.30 * math.sin(math.tau * k / 5), up + 0.30 * math.cos(math.tau * k / 5), -5.0) for k in (i, i + 1)]
        hub.face([a, b, (x, up, -5.75)], "nacelle", (x, up, -5.0), [(0.2, 0.2), (0.4, 0.2), (0.3, 0.5)])
    for i in range(4):
        d = np.array([math.sin(math.tau * i / 4), math.cos(math.tau * i / 4), 0])
        w = np.array([d[1], -d[0], 0]) * 0.20
        c = np.array([x, up, -5.30])
        t = np.array([0, 0, 0.09])
        hub.face([c + d * 0.2 - w * 0.7 - t, c + d * 0.2 + w * 0.7 + t, c + d * 2.05 + w - t * 0.5, c + d * 2.05 - w + t * 0.5], "blade", (x, up, 0))
    props.append(hub)
    disc = Part("disc_%d" % n, (x, up, -5.30))
    pts = [(x + 2.05 * math.sin(math.tau * k / 10), up + 2.05 * math.cos(math.tau * k / 10), -5.30) for k in range(10)]
    disc.face(pts, None, (x, up, 0), [(0.5 + 0.5 * math.sin(math.tau * k / 10), 0.5 - 0.5 * math.cos(math.tau * k / 10)) for k in range(10)])
    discs.append(disc)
    n += 1
skin = paint("plane", sheet, True)
save(os.path.join(HERE, "game", "models", "plane.glb"), [p.build(skin) for p in [body, room, red, green, door] + props + discs])

# ------------------------------------------------------------- the poop parachute
# the picture: brown on the left three quarters, the right quarter has white, black, rope and the colour of the team (see-through)
brown = 0.55 + 0.30 * np.sin((X * 4 / 3 * 2 + Y * 0.0) * math.tau) * 0.25 + 0.26 * (cloudy(4, 41) - 0.5) - 0.34 * np.cos((Y * 3) * math.tau)
brown = ramp(brown, "3a2114", "5a3520", "7b4b2c", "9a6540", "b98455")
gloss = (np.hypot((X * 4 / 3 % 0.5 - 0.18) * 1.2, ((Y * 3) % 1 - 0.52) / 3 * 2.4) < 0.06)
brown = np.where(gloss[..., None], rgb("d9ab7c"), brown)
cloth = np.dstack([brown, np.ones((N, N))])
cloth[:, 48:] = [*rgb("f3efe4"), 1]
cloth[16:32, 48:] = [*rgb("1b1512"), 1]
cloth[32:48, 48:] = [*rgb("c9b68c"), 1]
cloth[48:, 48:] = [0.62, 0.62, 0.62, 0.3]
cloth[48:, 48:][:, ::4] *= [0.85, 0.85, 0.85, 1]
flat = few_colors(cloth[..., :3], 24, 0.03)
flat[:, 48:] = cloth[:, 48:, :3]
cloth = np.dstack([flat, cloth[..., 3]])
WHITE, BLACK, ROPE, TEAM = [[(0.80, y), (0.95, y), (0.95, y + 0.15), (0.80, y + 0.15)] for y in (0.05, 0.30, 0.55, 0.78)]

poop = Part("canopy")
SIDES = 8
# half a turn of the profile is a roll, the other half the crease above it: one long sausage that winds up to the tip
TURNS = [(0.86, 0.00), (1.14, 0.30), (0.76, 0.60), (0.88, 0.88), (0.50, 1.14), (0.58, 1.38), (0.22, 1.60), (0.24, 1.76), (0.00, 2.10)]
WIDE, TALL = 2.15, 1.75


def on_poop(t, k):
    t = min(max(t, 0.0), len(TURNS) - 1.0)
    i = min(int(t), len(TURNS) - 2)
    r = TURNS[i][0] + (TURNS[i + 1][0] - TURNS[i][0]) * (t - i)
    y = TURNS[i][1] + (TURNS[i + 1][1] - TURNS[i][1]) * (t - i)
    a = math.tau * k / SIDES
    lean = 0.10 * max(y - 1.2, 0) ** 1.0
    return np.array([(math.cos(a) * r + lean) * WIDE, y * TALL, math.sin(a) * r * WIDE])


for r in range(-1, len(TURNS)):
    for k in range(SIDES):
        # every ring climbs two rows on its way round, so the end of one is the start of the next but one
        t = [r + 2 * k / SIDES - 0.6, r + 2 * (k + 1) / SIDES - 0.6]
        q = [on_poop(t[0], k), on_poop(t[1], k + 1), on_poop(t[1] + 1, k + 1), on_poop(t[0] + 1, k)]
        spots = [(0.74 * k / SIDES, t[0] % 6 / 6), (0.74 * (k + 1) / SIDES, t[0] % 6 / 6 + 0.037), (0.74 * (k + 1) / SIDES, t[0] % 6 / 6 + 0.16), (0.74 * k / SIDES, t[0] % 6 / 6 + 0.16)]
        spots = [(a, min(b, 0.99)) for a, b in spots]
        keep = []
        for i in range(4):
            if np.linalg.norm(q[i] - q[i - 1]) > 0.02:
                keep.append(i)
        if len(keep) >= 3:
            poop.face([q[i] for i in keep], None, (0, q[0][1] * 0.8 - 0.2, 0), [spots[i] for i in keep])
# the dark hollow under it and a ribbon in the colour of the team
rim = [on_poop(0, k) for k in range(SIDES)]
for k in range(SIDES):
    a, b = rim[k], rim[(k + 1) % SIDES]
    poop.face([a, b, np.array([0, 0.75, 0])], None, (0, 9, 0), [(0.1, 0.10), (0.2, 0.10), (0.15, 0.005)])
    down = np.array([0, -0.20, 0])
    poop.face([a * 1.015 + down, b * 1.015 + down, b * 1.015, a * 1.015], None, (0, 0, 0), TEAM)
# eyes: big, round and friendly. The front is -z
for s in (-1, 1):
    way = np.array([s * 0.34, 0.10, -1.0])
    way /= np.linalg.norm(way)
    side = np.cross([0, 1, 0], way)
    side /= np.linalg.norm(side)
    high = np.cross(way, side)
    c = np.array([s * 0.60, 1.50, -1.66])
    for r, tall, off, colour, move, n in [(0.44, 1.22, 0.10, WHITE, (0, 0), 8), (0.24, 1.2, 0.14, BLACK, (-s * 0.06, -0.04), 6), (0.08, 1.0, 0.17, WHITE, (0.07, 0.10), 4)]:
        poop.face([c + way * off + side * (move[0] + r * math.sin(math.tau * i / n)) + high * (move[1] + r * tall * math.cos(math.tau * i / n)) for i in range(n)], None, c - way, [colour[i % 4] for i in range(n)])
# a small smile
smile = [np.array([x, 0.50 - 0.12 * math.cos(x * 3.2), -2.50 + 0.41 * abs(x)]) for x in (-0.34, -0.12, 0.12, 0.34)]
for a, b in zip(smile, smile[1:]):
    poop.face([a, b, b + [0, 0.09, 0], a + [0, 0.09, 0]], None, (0, 0.4, 0), BLACK)
# strings down to his shoulders, which are at the origin of the part
cords = Part("cords")
for k in range(0, SIDES * 2, 3):
    top = on_poop(0, k / 2.0) * 0.99
    s = 1 if top[0] > 0 else -1
    end = np.array([s * 0.26, -3.4, 0.0])
    w = np.cross(top - end, [0, 1, 0])
    w = w / np.linalg.norm(w) * 0.022
    cords.face([end - w, end + w, top + w, top - w], None, end + np.cross(w, [0, 1, 0]), ROPE)
print("PLANE chute is", poop.v and max(v[0] for v in poop.v) * 2, "wide")
save(os.path.join(HERE, "game", "models", "chute.glb"), [p.build(paint("chute", cloth, True)) for p in [poop, cords]])
os.makedirs(os.path.join(HERE, "previews"), exist_ok=True)
png(os.path.join(HERE, "previews", "plane_paint.png"), np.kron(sheet[..., :3], np.ones((3, 3, 1))))
png(os.path.join(HERE, "previews", "chute_paint.png"), np.kron(cloth[..., :3], np.ones((6, 6, 1))))
