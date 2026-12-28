"""Every water gun in PSX style, all on one small texture. The game's gun.gdshader repaints it for the rarities.

Run:  blender --background --factory-startup --python-exit-code 1 --python tools/make_guns.py
Each gun has its grip at the origin. f is metres towards the muzzle, z is up.
"""
import math
import pathlib

import bpy
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent
BIG = 1.15  # a little chunky, to fit the tall player
# the shader knows these by their place, so only add new ones at the end
SKINS = ["metal", "rubber", "wood", "orange", "water", "green", "grey", "steel",
         "yellow", "tape", "rust", "cloth", "glass", "red", "hose", "rope"]
W, H = 64, 32  # pixels per skin

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
rng = np.random.default_rng(5)


def soft(h, w, across):
    n = rng.random((h, w))
    for _ in range(2):
        n = (n + np.roll(n, 1, 0) + np.roll(n, -1, 0)) / 3
    for _ in range(across):
        n = (n + np.roll(n, 1, 1) + np.roll(n, -1, 1)) / 3
    return (n - n.min()) / (n.max() - n.min())


def skin(name):
    base = dict(metal="50555b", rubber="35332f", wood="96602f", orange="e8701c", water="4aa9e0", green="5f6b3a", grey="8b9097", steel="9aa0a2",
                yellow="d9a520", tape="a9aca6", rust="8a5233", cloth="b5483a", glass="2c4256", red="b23a2c", hose="4f8a45", rope="b59a68")[name]
    c = np.ones((H, W, 3)) * [int(base[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    light = np.linspace(0.74, 1.14, H)[:, None]  # painted light: darker below
    c *= (light * (0.86 + 0.28 * soft(H, W, 3)))[..., None]
    if name == "wood":
        x, y = np.meshgrid(np.arange(W), np.arange(H))
        c *= (0.86 + 0.16 * np.sin(y * 1.5 + 1.6 * np.sin(x * 0.13) + 4 * soft(H, W, 12)))[..., None]
    if name in ("metal", "green", "steel", "red", "grey"):
        scratches = soft(H, W, 1) > 0.80
        c[scratches] = c[scratches] * 0.6 + np.array([0.62, 0.58, 0.52]) * 0.4
        c[:, [15, 47]] *= 0.72
        for x in (10, 20, 42, 53):
            c[24:26, x:x + 2] *= 1.35
    if name in ("green", "red", "metal"):
        rust = soft(H, W, 2) > 0.74
        c[rust] = c[rust] * 0.35 + np.array([0.45, 0.24, 0.12]) * 0.65
    if name == "water":
        c[22:25] = c[22:25] * 0.4 + np.array([0.86, 0.96, 1.0]) * 0.6  # the water line
        c[25:] = c[25:] * 0.6 + np.array([0.75, 0.88, 0.94]) * 0.4
        for _ in range(16):
            x, y = rng.integers(2, W - 3), rng.integers(3, 20)
            c[y:y + 2, x:x + 2] = [0.80, 0.94, 1.0]
    x, y = np.meshgrid(np.arange(W), np.arange(H))
    if name == "yellow":  # a jerrycan: pressed ribs, dust and scuffs
        c[(x % 16 == 3) & (y > 5) & (y < 27)] *= 0.74
        c[(x % 16 == 4) & (y > 5) & (y < 27)] *= 1.12
        dust = soft(H, W, 2) > 0.72
        c[dust] = c[dust] * 0.6 + np.array([0.60, 0.47, 0.32]) * 0.4
    if name == "tape":  # torn layers going round
        c[:, ::8] *= 0.68
        c[:, 1::8] *= 1.10
        c[(soft(H, W, 0) > 0.72)] *= 0.86
    if name == "rust":
        pits = soft(H, W, 1) > 0.66
        c[pits] = c[pits] * 0.4 + np.array([0.74, 0.42, 0.20]) * 0.6
        c[soft(H, W, 1) > 0.80] *= 0.55
    if name == "cloth":  # a woven scarf
        c[(x // 4) % 4 == 1] = np.array([0.92, 0.80, 0.52])
        c[(y // 4) % 4 == 2] *= np.array([0.45, 0.55, 0.75])
        c *= (0.84 + 0.16 * ((x + y) % 2))[..., None]
    if name == "glass":  # a lens with a shine across it
        c[abs(x * 0.5 - y - 2) < 4] = [0.55, 0.78, 0.90]
        c[abs(x * 0.5 - y - 9) < 1.5] = [0.80, 0.93, 1.0]
    if name == "hose":
        c[(x + y // 3) % 6 == 0] *= 0.70
        c[(y > 20) & (y < 24)] *= 1.30
    if name == "rope":
        c *= (0.62 + 0.42 * (((x + y) // 2) % 3) / 2)[..., None]
    c[0] *= 0.6
    c[-1] *= 1.18
    return c


ROWS = len(SKINS) // 2
sheet = np.zeros((H * ROWS, W * 2, 3))
for i, name in enumerate(SKINS):
    sheet[(i // 2) * H:(i // 2 + 1) * H, (i % 2) * W:(i % 2 + 1) * W] = skin(name)
order = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.47
sheet = np.clip(np.round(np.clip(sheet, 0, 1) * 31 + np.tile(order, (H * ROWS // 4, W // 2))[..., None] * 0.8), 0, 31) / 31
image = bpy.data.images.new("guns", W * 2, H * ROWS)
image.pixels.foreach_set(np.dstack([sheet, np.ones(sheet.shape[:2])]).astype(np.float32).ravel())
# how bright each skin is on average: goes into BRIGHT in guns.gd, so new paint keeps the scratches
print("BRIGHT", [round(float(np.mean(sheet[(i // 2) * H:(i // 2 + 1) * H, (i % 2) * W:(i % 2 + 1) * W] ** 2.2 @ [0.21, 0.72, 0.07])), 3) for i in range(len(SKINS))])
image.pack()
paint = bpy.data.materials.new("guns")
paint.use_nodes = True
node = paint.node_tree.nodes.new("ShaderNodeTexImage")
node.image, node.interpolation = image, "Closest"
paint.node_tree.links.new(node.outputs["Color"], paint.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
paint.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1.0


class Gun:
    def __init__(self):
        self.v, self.f, self.uv = [], [], []

    def face(self, pts, skin_name, box=None):
        """Fits the face to its skin, so every part gets a light top edge and a dark bottom edge."""
        at = len(self.v)
        self.v += pts
        self.f.append(tuple(range(at, at + len(pts))))
        if box is None:
            p = np.array(pts)
            size = np.ptp(p, axis=0)
            up = 2 if size[2] > 1e-5 and sorted(size)[1] <= size[2] * 40 and size[2] >= min(s for s in size if s > 1e-5) else 0
            along = max((k for k in range(3) if k != up), key=lambda k: size[k])
            box = [((q[along] - p[:, along].min()) / max(size[along], 1e-6), (q[up] - p[:, up].min()) / max(size[up], 1e-6)) for q in p]
        i = SKINS.index(skin_name)
        for a, b in box:
            self.uv.append(((i % 2 + (1 + a * (W - 2)) / W) / 2, (i // 2 + (0.5 + b * (H - 1)) / H) / ROWS))

    def plate(self, profile, half, skin_name, x=0.0):
        """A flat side shape with thickness."""
        n = len(profile)
        area = sum(profile[i][0] * profile[(i + 1) % n][1] - profile[(i + 1) % n][0] * profile[i][1] for i in range(n))
        if area < 0:
            profile = profile[::-1]
        side = [[(x + s * half, -f, z) for f, z in profile] for s in (-1, 1)]
        self.face(side[0][::-1], skin_name)
        self.face(side[1], skin_name)
        for i in range(n):
            j = (i + 1) % n
            self.face([side[0][i], side[0][j], side[1][j], side[1][i]], skin_name)

    def box(self, f0, f1, z0, z1, half, skin_name, x=0.0, lean=0.0):
        """A block, or tape round something. lean moves its lower edge forward."""
        self.plate([(f0 + lean, z0), (f1 + lean, z0), (f1, z1), (f0, z1)], half, skin_name, x)

    def round(self, rings, z, skin_name, sides=6, x=0.0, back="", front=""):
        """Rings of (f, radius) around the barrel line. back and front are the skins of the ends."""
        def ring(f, r):
            return [(x + r * math.sin(math.tau * (i + 0.5) / sides), -f, z - r * math.cos(math.tau * (i + 0.5) / sides)) for i in range(sides)]
        rows = [ring(*r) for r in rings]
        lo, span = rings[0][0], rings[-1][0] - rings[0][0]
        height = [(1 - math.cos(math.tau * (i + 0.5) / sides)) / 2 for i in range(sides)]
        for k in range(len(rows) - 1):
            a, b = [(rings[k + d][0] - lo) / span for d in (0, 1)]
            for i in range(sides):
                j = (i + 1) % sides
                self.face([rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i]], skin_name, [(a, height[i]), (a, height[j]), (b, height[j]), (b, height[i])])
        if rings[0][1] > 0.004:
            self.face(rows[0][::-1], back or skin_name)
        if rings[-1][1] > 0.004:
            self.face(rows[-1], front or skin_name)

    def build(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(c * BIG for c in p) for p in self.v], [], self.f)
        layer = mesh.uv_layers.new(name="UVMap")
        for d, uv in zip(layer.data, self.uv):
            d.uv = uv
        mesh.materials.append(paint)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        count = sum(len(f) - 2 for f in self.f)
        print("GUN", name, count, "triangles", "" if count <= 300 else "TOO MANY")
        return obj


uzi = Gun()
uzi.plate([(-0.10, 0.04), (0.20, 0.04), (0.20, 0.105), (-0.10, 0.105)], 0.025, "metal")
uzi.plate([(-0.032, 0.04), (0.036, 0.04), (0.030, -0.10), (-0.032, -0.10)], 0.020, "rubber")
uzi.plate([(-0.022, -0.10), (0.022, -0.10), (0.022, -0.23), (-0.022, -0.23)], 0.014, "water")
uzi.plate([(-0.026, -0.23), (0.026, -0.23), (0.026, -0.25), (-0.026, -0.25)], 0.018, "orange")
uzi.plate([(0.05, 0.04), (0.10, 0.04), (0.10, 0.005), (0.092, 0.005), (0.092, 0.032), (0.05, 0.032)], 0.006, "steel")
uzi.plate([(0.05, 0.105), (0.09, 0.105), (0.08, 0.128), (0.06, 0.128)], 0.010, "steel")
uzi.plate([(0.17, 0.105), (0.19, 0.105), (0.186, 0.135), (0.176, 0.135)], 0.006, "metal")
uzi.plate([(-0.10, 0.095), (-0.10, 0.078), (-0.26, 0.052), (-0.26, 0.0), (-0.28, 0.0), (-0.28, 0.072)], 0.010, "steel")
uzi.round([(0.20, 0.014), (0.27, 0.014)], 0.073, "steel")
uzi.round([(0.255, 0.019), (0.31, 0.019)], 0.073, "orange")
uzi.box(-0.018, 0.018, -0.185, -0.150, 0.017, "tape")
uzi.box(0.125, 0.150, 0.036, 0.109, 0.0275, "tape")
uzi.box(-0.055, -0.020, 0.060, 0.085, 0.0265, "rust")
uzi.box(-0.23, -0.17, 0.052, 0.078, 0.013, "cloth")
uzi.build("uzi")

smg = Gun()
smg.plate([(-0.14, 0.05), (0.12, 0.045), (0.12, 0.115), (-0.14, 0.112)], 0.021, "metal")
smg.plate([(0.12, 0.038), (0.30, 0.050), (0.30, 0.100), (0.12, 0.113)], 0.026, "rubber")
smg.plate([(-0.035, 0.048), (0.022, 0.046), (-0.005, -0.088), (-0.055, -0.080)], 0.017, "rubber")
smg.plate([(0.055, 0.045), (0.105, 0.045), (0.120, -0.07), (0.145, -0.155), (0.092, -0.168), (0.070, -0.07)], 0.014, "water")
smg.plate([(0.088, -0.162), (0.148, -0.150), (0.152, -0.168), (0.090, -0.182)], 0.018, "orange")
smg.plate([(-0.14, 0.107), (-0.14, 0.060), (-0.37, 0.030), (-0.38, -0.030), (-0.41, -0.030), (-0.40, 0.107)], 0.015, "rubber")
smg.round([(-0.10, 0.020), (-0.085, 0.036), (0.045, 0.036), (0.06, 0.020)], 0.150, "water", 7)
smg.round([(0.055, 0.018), (0.085, 0.018)], 0.150, "orange")
smg.plate([(0.275, 0.10), (0.30, 0.10), (0.295, 0.145), (0.28, 0.145)], 0.007, "metal")
smg.round([(0.30, 0.013), (0.38, 0.013)], 0.076, "steel")
smg.round([(0.36, 0.019), (0.42, 0.019)], 0.076, "orange")
smg.box(-0.055, -0.030, 0.108, 0.190, 0.040, "tape")
smg.box(-0.30, -0.235, 0.040, 0.112, 0.0185, "cloth")
smg.box(0.150, 0.175, 0.040, 0.112, 0.028, "tape")
smg.box(-0.06, 0.02, 0.066, 0.090, 0.0225, "rust")
smg.build("smg")

ak = Gun()
ak.plate([(-0.13, 0.040), (0.17, 0.035), (0.17, 0.100), (0.12, 0.128), (-0.11, 0.128), (-0.13, 0.100)], 0.022, "metal")
ak.plate([(-0.035, 0.040), (0.020, 0.040), (-0.010, -0.092), (-0.060, -0.082)], 0.016, "wood")
ak.plate([(-0.13, 0.108), (-0.13, 0.048), (-0.41, -0.035), (-0.43, 0.090)], 0.019, "wood")
ak.plate([(-0.43, 0.092), (-0.41, -0.038), (-0.425, -0.038), (-0.445, 0.092)], 0.021, "steel")
ak.plate([(0.17, 0.036), (0.38, 0.050), (0.38, 0.084), (0.17, 0.094)], 0.025, "wood")
ak.plate([(0.17, 0.100), (0.36, 0.100), (0.36, 0.128), (0.17, 0.128)], 0.017, "wood")
ak.plate([(0.055, 0.040), (0.135, 0.038), (0.150, -0.050), (0.200, -0.135), (0.140, -0.165), (0.080, -0.070)], 0.016, "water")
ak.plate([(0.136, -0.160), (0.204, -0.128), (0.212, -0.144), (0.142, -0.178)], 0.020, "orange")
ak.plate([(0.045, 0.036), (0.052, 0.036), (0.040, 0.004), (-0.01, 0.004), (-0.01, 0.010), (0.034, 0.010)], 0.005, "steel")
ak.plate([(0.13, 0.112), (0.18, 0.128), (0.18, 0.142), (0.15, 0.142)], 0.009, "metal")
ak.round([(0.36, 0.012), (0.60, 0.012)], 0.076, "steel")
ak.round([(0.36, 0.011), (0.46, 0.011)], 0.112, "metal")
ak.plate([(0.455, 0.070), (0.475, 0.070), (0.470, 0.122), (0.455, 0.122)], 0.010, "metal")
ak.plate([(0.540, 0.080), (0.570, 0.080), (0.560, 0.140), (0.548, 0.140)], 0.006, "metal")
ak.round([(0.590, 0.019), (0.660, 0.019)], 0.076, "orange")
ak.plate([(0.060, 0.000), (0.139, 0.000), (0.146, -0.028), (0.068, -0.030)], 0.018, "tape")
ak.plate([(-0.33, 0.102), (-0.27, 0.106), (-0.27, 0.000), (-0.33, -0.018)], 0.022, "cloth")
ak.box(0.215, 0.245, 0.034, 0.132, 0.027, "rope")
ak.box(-0.08, 0.02, 0.058, 0.082, 0.0232, "rust")
ak.build("ak")

rocket = Gun()
rocket.round([(-0.55, 0.043), (0.40, 0.043)], 0.15, "green", 8)
rocket.round([(-0.12, 0.054), (0.17, 0.054)], 0.15, "wood", 8)
rocket.round([(-0.73, 0.088), (-0.55, 0.042)], 0.15, "steel", 8)
rocket.round([(0.37, 0.052), (0.43, 0.052)], 0.15, "orange", 8)
rocket.plate([(-0.028, 0.110), (0.028, 0.110), (0.010, -0.070), (-0.048, -0.060)], 0.017, "wood")
rocket.plate([(0.200, 0.115), (0.245, 0.115), (0.238, -0.020), (0.196, -0.020)], 0.016, "rubber")
rocket.plate([(-0.02, 0.170), (0.13, 0.170), (0.13, 0.235), (-0.02, 0.235)], 0.018, "metal", 0.066)
rocket.plate([(0.30, 0.190), (0.32, 0.190), (0.315, 0.250), (0.305, 0.250)], 0.007, "metal")
rocket.round([(-0.36, 0.047), (-0.31, 0.047)], 0.15, "tape", 8)
rocket.round([(0.255, 0.047), (0.285, 0.047)], 0.15, "tape", 8)
rocket.build("rocket")

P = 1 / BIG  # the small squirt pistol keeps its old size
pistol = Gun()
pistol.plate([(f * P, z * P) for f, z in [(-0.055, 0.046), (-0.062, 0.096), (-0.030, 0.108), (0.150, 0.104), (0.172, 0.090), (0.172, 0.060), (0.070, 0.044)]], 0.021 * P, "grey")
pistol.plate([(f * P, z * P) for f, z in [(-0.050, 0.055), (0.012, 0.050), (-0.010, -0.070), (-0.062, -0.062)]], 0.0165 * P, "grey")
pistol.plate([(f * P, z * P) for f, z in [(0.024, 0.044), (0.034, 0.044), (0.040, 0.014), (0.028, 0.006)]], 0.006 * P, "orange")
pistol.round([(0.165 * P, 0.018 * P), (0.200 * P, 0.018 * P), (0.222 * P, 0.012 * P)], 0.078 * P, "orange")
pistol.round([(-0.030 * P, 0.012 * P), (-0.018 * P, 0.034 * P), (0.080 * P, 0.034 * P), (0.098 * P, 0.012 * P)], 0.128 * P, "water", 7)
pistol.round([(-0.052 * P, 0.018 * P), (-0.026 * P, 0.018 * P)], 0.128 * P, "orange")
pistol.box(0.108 * P, 0.134 * P, 0.050 * P, 0.108 * P, 0.0235 * P, "tape")
pistol.plate([(f * P, z * P) for f, z in [(-0.052, 0.010), (0.004, 0.006), (-0.002, -0.026), (-0.056, -0.020)]], 0.0185 * P, "rope")
pistol.build("pistol")

# a long bolt gun: a plastic bottle under the barrel, held on with tape
sniper = Gun()
sniper.plate([(-0.47, 0.082), (-0.47, -0.050), (-0.40, -0.052), (-0.13, 0.034), (0.34, 0.046), (0.34, 0.072), (-0.11, 0.082)], 0.021, "wood")
sniper.plate([(-0.040, 0.045), (0.018, 0.045), (-0.012, -0.088), (-0.062, -0.078)], 0.016, "wood")
sniper.plate([(-0.485, 0.086), (-0.468, 0.086), (-0.468, -0.054), (-0.485, -0.050)], 0.023, "rubber")
sniper.box(-0.12, 0.17, 0.066, 0.102, 0.018, "metal")
sniper.round([(0.17, 0.012), (0.88, 0.011)], 0.082, "steel")
sniper.round([(0.86, 0.021), (0.93, 0.021)], 0.082, "orange")
sniper.round([(0.17, 0.016), (0.20, 0.036), (0.42, 0.036), (0.46, 0.014)], 0.012, "water", 7, front="orange")
sniper.round([(0.225, 0.040), (0.250, 0.040)], 0.022, "tape")
sniper.box(0.375, 0.400, -0.028, 0.098, 0.020, "tape")
sniper.round([(-0.13, 0.023), (-0.085, 0.017), (0.07, 0.017), (0.10, 0.028), (0.16, 0.028)], 0.168, "metal", 6, back="glass", front="glass")
sniper.box(-0.03, 0.03, 0.100, 0.156, 0.007, "steel")
sniper.plate([(-0.34, 0.086), (-0.27, 0.086), (-0.27, -0.016), (-0.34, -0.038)], 0.024, "cloth")
sniper.build("sniper")
bolt = Gun()
bolt.box(-0.085, -0.070, 0.082, 0.094, 0.020, "steel", -0.034)
bolt.box(-0.092, -0.062, 0.070, 0.096, 0.011, "rubber", -0.060)
bolt.build("sniper_pump")

# the heavy one: a water pipe with a pump bottle under it and two legs folded along the barrel. Three shots
heavy = Gun()
heavy.plate([(-0.50, 0.090), (-0.50, -0.070), (-0.43, -0.076), (-0.30, -0.020), (-0.14, 0.030), (-0.14, 0.100), (-0.40, 0.112)], 0.025, "wood")
heavy.plate([(-0.530, 0.100), (-0.500, 0.100), (-0.500, -0.080), (-0.530, -0.074)], 0.030, "rubber")
heavy.plate([(-0.040, 0.045), (0.022, 0.045), (-0.012, -0.092), (-0.066, -0.082)], 0.018, "wood")
heavy.box(-0.15, 0.24, 0.036, 0.110, 0.028, "metal")
heavy.round([(0.24, 0.024), (0.30, 0.018), (0.94, 0.016)], 0.082, "steel", 8)
heavy.round([(0.93, 0.030), (0.96, 0.034), (1.05, 0.034), (1.07, 0.026)], 0.082, "orange", 8)
heavy.box(0.975, 1.035, 0.040, 0.124, 0.024, "rubber")
heavy.round([(0.22, 0.020), (0.255, 0.052), (0.55, 0.052), (0.60, 0.018)], -0.004, "water", 8, front="orange")
heavy.round([(0.285, 0.056), (0.310, 0.056)], -0.004, "tape", 8)
heavy.round([(0.495, 0.056), (0.520, 0.056)], -0.004, "tape", 8)
heavy.box(0.290, 0.305, 0.030, 0.112, 0.022, "tape")
heavy.box(0.500, 0.515, 0.030, 0.108, 0.022, "tape")
for s in (-1, 1):
    heavy.box(0.62, 0.90, 0.036, 0.050, 0.007, "steel", 0.024 * s)
heavy.box(0.60, 0.63, 0.032, 0.092, 0.032, "metal")
heavy.round([(-0.17, 0.030), (-0.11, 0.021), (0.10, 0.021), (0.14, 0.036), (0.23, 0.036)], 0.186, "metal", 7, back="glass", front="glass")
heavy.box(-0.06, -0.02, 0.106, 0.170, 0.010, "steel")
heavy.box(0.07, 0.11, 0.106, 0.170, 0.010, "steel")
heavy.plate([(-0.40, 0.116), (-0.30, 0.110), (-0.30, -0.026), (-0.40, -0.066)], 0.028, "cloth")
heavy.build("heavy")
bolt = Gun()
bolt.box(-0.120, -0.095, 0.080, 0.098, 0.028, "steel", -0.042)
bolt.box(-0.130, -0.088, 0.064, 0.100, 0.014, "rubber", -0.078)
bolt.build("heavy_pump")

# the half automatic one, with a hole in its stock
dmr = Gun()
dmr.plate([(-0.13, 0.044), (0.17, 0.038), (0.17, 0.100), (0.11, 0.122), (-0.11, 0.122), (-0.13, 0.100)], 0.021, "metal")
dmr.plate([(-0.12, 0.104), (-0.12, 0.066), (-0.42, 0.040), (-0.42, 0.088)], 0.018, "wood")
dmr.plate([(-0.050, 0.046), (0.016, 0.046), (-0.012, -0.090), (-0.066, -0.080)], 0.016, "wood")
dmr.plate([(-0.055, -0.082), (-0.030, -0.052), (-0.36, -0.028), (-0.42, -0.060)], 0.015, "wood")
dmr.plate([(-0.42, 0.090), (-0.42, -0.062), (-0.445, -0.058), (-0.445, 0.086)], 0.021, "rubber")
dmr.plate([(0.17, 0.040), (0.44, 0.052), (0.44, 0.104), (0.17, 0.118)], 0.024, "wood")
dmr.round([(0.44, 0.012), (0.74, 0.011)], 0.078, "steel")
dmr.round([(0.72, 0.017), (0.80, 0.019)], 0.078, "orange")
dmr.plate([(0.062, 0.040), (0.140, 0.038), (0.158, -0.090), (0.082, -0.100)], 0.015, "water")
dmr.plate([(0.078, -0.096), (0.162, -0.086), (0.164, -0.104), (0.080, -0.116)], 0.018, "orange")
dmr.round([(-0.15, 0.021), (-0.10, 0.016), (0.06, 0.016), (0.09, 0.025), (0.13, 0.025)], 0.172, "metal", 6, back="glass", front="glass")
dmr.box(-0.035, 0.030, 0.122, 0.160, 0.008, "steel")
dmr.box(-0.030, -0.002, 0.150, 0.206, 0.011, "metal")
dmr.box(0.270, 0.300, 0.042, 0.114, 0.0265, "tape")
dmr.box(0.665, 0.685, 0.084, 0.128, 0.006, "metal")
dmr.box(-0.300, -0.225, 0.046, 0.100, 0.021, "rope")
dmr.build("dmr")

# the pump slides along a see-through tube full of water
shotgun = Gun()
shotgun.plate([(-0.13, 0.036), (0.15, 0.024), (0.15, 0.104), (-0.09, 0.108), (-0.13, 0.090)], 0.022, "metal")
shotgun.plate([(-0.115, 0.094), (-0.10, 0.030), (-0.42, -0.055), (-0.44, 0.062)], 0.020, "wood")
shotgun.plate([(-0.040, 0.040), (0.018, 0.040), (-0.012, -0.088), (-0.062, -0.078)], 0.017, "wood")
shotgun.plate([(-0.44, 0.064), (-0.418, -0.057), (-0.440, -0.057), (-0.462, 0.064)], 0.022, "rubber")
shotgun.round([(0.15, 0.018), (0.60, 0.018)], 0.084, "steel")
shotgun.round([(0.58, 0.022), (0.61, 0.024), (0.67, 0.036)], 0.084, "orange", front="rubber")
shotgun.round([(0.15, 0.019), (0.55, 0.019)], 0.042, "water")
shotgun.round([(0.54, 0.022), (0.575, 0.022)], 0.042, "orange")
shotgun.box(0.485, 0.505, 0.018, 0.106, 0.021, "tape")
shotgun.box(-0.05, 0.075, 0.054, 0.092, 0.006, "rubber", 0.026)
for i in range(4):
    shotgun.box(-0.045 + i * 0.030, -0.024 + i * 0.030, 0.046, 0.108, 0.008, ["red", "red", "yellow", "red"][i], 0.036)
shotgun.plate([(-0.33, 0.084), (-0.27, 0.088), (-0.27, -0.018), (-0.33, -0.034)], 0.023, "tape")
shotgun.plate([(0.045, 0.034), (0.052, 0.034), (0.040, 0.004), (-0.012, 0.004), (-0.012, 0.010), (0.034, 0.010)], 0.005, "steel")
shotgun.build("shotgun")
slide = Gun()
slide.round([(0.255, 0.030), (0.27, 0.034), (0.40, 0.034), (0.415, 0.030)], 0.046, "wood")
slide.build("shotgun_pump")

# belly of a machine gun, with a whole jerrycan of water under it
lmg = Gun()
lmg.plate([(-0.15, 0.030), (0.22, 0.030), (0.22, 0.118), (0.16, 0.140), (-0.12, 0.140), (-0.15, 0.110)], 0.027, "metal")
lmg.plate([(-0.050, 0.034), (0.012, 0.034), (-0.018, -0.094), (-0.068, -0.084)], 0.017, "rubber")
lmg.plate([(-0.15, 0.114), (-0.15, 0.058), (-0.42, -0.030), (-0.44, 0.092)], 0.020, "wood")
lmg.plate([(-0.44, 0.095), (-0.42, -0.034), (-0.438, -0.034), (-0.458, 0.095)], 0.022, "steel")
lmg.box(0.045, 0.235, -0.165, 0.028, 0.050, "water")
lmg.box(0.038, 0.242, -0.182, -0.158, 0.053, "yellow")
lmg.box(0.038, 0.242, 0.010, 0.034, 0.053, "yellow")
lmg.box(0.120, 0.146, -0.160, 0.012, 0.052, "tape")
lmg.round([(0.22, 0.024), (0.44, 0.024)], 0.080, "rust")
lmg.round([(0.44, 0.014), (0.72, 0.013)], 0.080, "steel")
lmg.round([(0.70, 0.018), (0.80, 0.026)], 0.080, "orange", front="rubber")
lmg.box(0.24, 0.34, 0.020, 0.056, 0.022, "wood")
for s in (-1, 1):
    lmg.plate([(0.60, 0.066), (0.62, 0.066), (0.34, 0.026), (0.34, 0.012)], 0.005, "steel", 0.026 * s)
lmg.box(0.20, 0.215, 0.138, 0.182, 0.006, "steel")
lmg.box(0.11, 0.235, 0.176, 0.200, 0.013, "wood")
lmg.box(0.655, 0.675, 0.088, 0.140, 0.006, "metal")
lmg.box(-0.315, -0.235, -0.010, 0.114, 0.023, "cloth", 0.0, 0.008)
lmg.build("lmg")

# a big hand cannon with water in its drum
revolver = Gun()
revolver.plate([(-0.060, 0.050), (0.090, 0.034), (0.090, 0.108), (-0.045, 0.112), (-0.075, 0.088)], 0.018, "steel")
revolver.plate([(-0.060, 0.066), (0.000, 0.046), (-0.030, -0.070), (-0.092, -0.074), (-0.084, -0.010)], 0.018, "wood")
revolver.round([(-0.030, 0.030), (-0.018, 0.042), (0.056, 0.042), (0.068, 0.030)], 0.074, "water", 8, back="orange", front="orange")
revolver.round([(0.080, 0.024), (0.255, 0.022)], 0.088, "steel")
revolver.box(0.090, 0.225, 0.040, 0.066, 0.010, "metal")
revolver.box(0.075, 0.250, 0.108, 0.120, 0.007, "metal")
revolver.box(0.228, 0.246, 0.118, 0.138, 0.004, "orange")
revolver.round([(0.235, 0.028), (0.275, 0.030)], 0.088, "orange", front="rubber")
revolver.plate([(-0.082, 0.092), (-0.060, 0.106), (-0.078, 0.140), (-0.098, 0.132)], 0.006, "steel")
revolver.plate([(0.012, 0.040), (0.054, 0.040), (0.048, 0.002), (0.004, 0.006), (0.006, 0.012), (0.042, 0.010)], 0.005, "steel")
revolver.box(-0.078, -0.022, -0.034, -0.004, 0.020, "tape")
revolver.round([(0.150, 0.026), (0.180, 0.026)], 0.088, "tape")
revolver.build("revolver")

# a garden hose on a jerrycan
hose = Gun()
hose.box(-0.02, 0.21, -0.150, 0.026, 0.058, "yellow")
hose.box(0.00, 0.045, 0.026, 0.050, 0.020, "red")
hose.box(0.035, 0.190, -0.116, -0.050, 0.0605, "water")
hose.box(-0.10, 0.21, 0.060, 0.090, 0.010, "wood")
hose.box(0.185, 0.205, -0.010, 0.064, 0.012, "tape")
hose.plate([(-0.105, 0.088), (-0.045, 0.088), (-0.070, -0.088), (-0.122, -0.078)], 0.016, "wood")
hose.round([(0.12, 0.017), (0.36, 0.017)], 0.082, "hose")
hose.round([(0.34, 0.022), (0.40, 0.022), (0.43, 0.034), (0.47, 0.034), (0.51, 0.016)], 0.082, "orange", front="rubber")
hose.box(0.265, 0.290, 0.060, 0.104, 0.021, "tape")
loop = [(0.105 + 0.078 * math.cos(math.tau * i / 9), -0.040 + 0.088 * math.sin(math.tau * i / 9)) for i in range(9)]
for i in range(9):  # the rest of the hose hangs in a coil on its side
    a, b = loop[i], loop[(i + 1) % 9]
    inner = [(0.105 + (p[0] - 0.105) * 0.74, -0.040 + (p[1] + 0.040) * 0.74) for p in (a, b)]
    hose.face([(0.084, -a[0], a[1]), (0.084, -b[0], b[1]), (0.084, -inner[1][0], inner[1][1]), (0.084, -inner[0][0], inner[0][1])], "hose")
    hose.face([(0.060, -a[0], a[1]), (0.060, -b[0], b[1]), (0.084, -b[0], b[1]), (0.084, -a[0], a[1])], "hose")
hose.build("hose")

# a bucket on a plank, thrown by rubber bands
bucket = Gun()
bucket.plate([(-0.36, 0.060), (-0.36, -0.050), (-0.30, -0.050), (-0.10, 0.026), (0.16, 0.030), (0.16, 0.060)], 0.020, "wood")
bucket.plate([(-0.040, 0.040), (0.018, 0.040), (-0.012, -0.088), (-0.062, -0.078)], 0.016, "wood")
bucket.round([(0.10, 0.074), (0.33, 0.104), (0.35, 0.112)], 0.110, "red", 8, front="water")
bucket.round([(0.335, 0.116), (0.352, 0.116)], 0.110, "steel", 8, front="water")
bucket.round([(0.165, 0.087), (0.200, 0.092)], 0.110, "tape", 8)
for s in (-1, 1):
    bucket.plate([(-0.14, 0.074), (-0.14, 0.092), (0.30, 0.128), (0.30, 0.104)], 0.004, "rubber", 0.112 * s)
    bucket.box(0.290, 0.312, 0.090, 0.140, 0.008, "steel", 0.112 * s)
bucket.box(-0.160, -0.135, 0.064, 0.102, 0.118, "wood")
bucket.box(-0.170, -0.125, 0.040, 0.070, 0.024, "rope")
bucket.box(0.100, 0.150, 0.020, 0.064, 0.024, "rope")
bucket.box(-0.30, -0.24, -0.042, 0.064, 0.022, "cloth", 0.0, 0.006)
bucket.build("bucket")

balloon = Gun()  # what it shoots: a big water balloon, its middle at the origin
balloon.round([(-0.20, 0.030), (-0.17, 0.014), (-0.15, 0.024)], 0.0, "orange")
balloon.round([(-0.16, 0.020), (-0.09, 0.076), (0.01, 0.100), (0.10, 0.074), (0.16, 0.0)], 0.0, "water", 8)
balloon.build("balloon")

out = ROOT / "game" / "models" / "guns.glb"
bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_yup=True, export_apply=True)
print("SAVED", out, out.stat().st_size)

# a picture of all of them, side on
scene = bpy.context.scene
for i, name in enumerate(("heavy", "sniper", "dmr", "rocket", "lmg", "ak", "shotgun", "smg", "bucket", "hose", "uzi", "revolver", "pistol")):
    for part in (name, name + "_pump"):
        if part in bpy.data.objects:
            bpy.data.objects[part].location = (0, -1.75 * (i % 3), -0.55 * (i // 3))
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
cam.data.type, cam.data.ortho_scale = "ORTHO", 5.4
cam.location, cam.rotation_euler = (6.0, -1.95, 0.6), (math.radians(78), 0, math.radians(90))
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy, sun.rotation_euler = 3.0, (math.radians(40), math.radians(35), 0)
scene.collection.objects.link(sun)
scene.world = bpy.data.worlds.new("w")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.66, 0.56, 0.42, 1)
scene.camera = cam
scene.view_settings.view_transform = "Standard"
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x, scene.render.resolution_y = 1500, 700
scene.render.filepath = str(ROOT / "previews" / "guns.png")
bpy.ops.render.render(write_still=True)
