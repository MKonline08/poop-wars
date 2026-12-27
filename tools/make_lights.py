"""The house lantern and the headlamp made of trash, PSX style: few triangles, one small pixel texture.

Run:  blender --background --factory-startup --python-exit-code 1 --python tools/make_lights.py
Writes game/models/lights.glb. The headband is fitted round the real head and round each helmet in player.glb.
"""
import math
import pathlib

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = pathlib.Path(__file__).resolve().parent.parent
TAU = math.tau
bpy.ops.wm.read_factory_settings(use_empty=True)

# ------------------------------------------------------------------ the textures, sixteen squares of 16 pixels
rng = np.random.default_rng(7)
atlas = np.zeros((64, 64, 3))


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def grain(amount):
    return (rng.integers(0, 5, (16, 16)) / 4 - 0.5)[..., None] * amount


def cell(k, pixels):
    y, x = divmod(k, 4)
    atlas[y * 16:(y + 1) * 16, x * 16:(x + 1) * 16] = np.clip(pixels, 0, 1)


def flat(h, rough=0.14):
    return rgb(h) + grain(rough)


RUST, TIN, CLOTH, RUBBER, TAPE, LABEL, WIRE, CAP, GLASS = range(9)
p = flat("77716a", 0.18)
p[rng.random((16, 16)) < 0.24] = rgb("8a4f2c")
p[rng.random((16, 16)) < 0.08] = rgb("4e2c1a")
cell(RUST, p)
p = flat("a9a49a")
p[:, ::4] *= 0.78
cell(TIN, p)
p = flat("5d7a86", 0.12)
p[::3] *= 0.82
p[5:11] = rgb("9c4436") + grain(0.12)[5:11]
p[7:9, ::5] = rgb("d8c9a0")
cell(CLOTH, p)
cell(RUBBER, flat("2c2a28", 0.08))
p = flat("b9bcbd", 0.08)
p[2:4] *= 0.8
p[11:12] *= 0.85
cell(TAPE, p)
p = flat("a23a2e")
p[4:12] = rgb("e2d3ac") + grain(0.1)[4:12]
p[6:10, 2:14:3] = rgb("a23a2e")
p[rng.random((16, 16)) < 0.07] = rgb("8a4f2c")
cell(LABEL, p)
cell(WIRE, flat("4a3b2c", 0.1))
p = flat("c79a2c")
p[:, ::2] *= 0.72
cell(CAP, p)
yy, xx = np.mgrid[0:16, 0:16]
d = np.hypot(xx - 7.5, yy - 7.5) / 8
cell(GLASS, rgb("fff3c4") * (1 - d[..., None] * 0.45) + rgb("e8862a") * (d[..., None] * 0.45) + grain(0.08))

image = bpy.data.images.new("lights", 64, 64, alpha=True)
image.pixels.foreach_set(np.dstack([atlas, np.ones((64, 64))])[::-1].astype(np.float32).ravel())
image.pack()


def material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image, node.interpolation = image, "Closest"
    shader = m.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 1.0
    m.node_tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    return m


paint, glow = material("paint"), material("glow")


# ------------------------------------------------------------------ shapes
class Shape:
    def __init__(self):
        self.faces = []  # (points, uvs, glows)

    def face(self, points, skin, away=None):
        """A flat polygon that looks away from the point `away`."""
        points = [Vector(q) for q in points]
        n = (points[1] - points[0]).cross(points[2] - points[0])
        if away is not None and n.dot(sum(points, Vector()) / len(points) - Vector(away)) < 0:
            points.reverse()
        y, x = divmod(skin, 4)
        u0, v0 = x / 4 + 0.012, 1 - (y + 1) / 4 + 0.012
        corner = {3: [(0, 0), (1, 0), (0.5, 1)], 4: [(0, 0), (1, 0), (1, 1), (0, 1)]}.get(len(points)) or \
            [(0.5 + 0.5 * math.cos(TAU * i / len(points)), 0.5 + 0.5 * math.sin(TAU * i / len(points))) for i in range(len(points))]
        self.faces.append((points, [(u0 + a * 0.226, v0 + b * 0.226) for a, b in corner], skin == GLASS))

    def tube(self, a, b, r0, r1, n, skin, start=None, end=None):
        """A round thing from a to b. start and end are the skins of its lids."""
        a, b = Vector(a), Vector(b)
        way = (b - a).normalized()
        x = way.orthogonal().normalized()
        y = way.cross(x)
        ring = [[c + (x * math.cos(TAU * i / n) + y * math.sin(TAU * i / n)) * r for i in range(n)] for c, r in ((a, r0), (b, r1))]
        mid = a.lerp(b, 0.5)
        for i in range(n):
            j = (i + 1) % n
            self.face([ring[0][i], ring[0][j], ring[1][j], ring[1][i]], skin, mid)
        if start is not None:
            self.face(ring[0], start, mid)
        if end is not None:
            self.face(ring[1], end, mid)

    def rod(self, a, b, r, skin):
        self.tube(a, b, r, r, 3, skin)

    def make(self, name):
        verts, faces, uvs, glows = [], [], [], []
        for points, uv, shines in self.faces:
            faces.append(range(len(verts), len(verts) + len(points)))
            verts += points
            uvs += uv
            glows.append(shines)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(verts, [], faces)
        mesh.materials.append(paint)
        if any(glows):
            mesh.materials.append(glow)
            mesh.polygons.foreach_set("material_index", [int(g) for g in glows])
        mesh.uv_layers.new().data.foreach_set("uv", [c for uv in uvs for c in uv])
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        print(f"LIGHTS {name}: {sum(len(f) - 2 for f in faces)} triangles")
        return obj


def V(x, y, z):
    return Vector((x, y, z))


# ------------------------------------------------------------------ the lantern, hanging from its own top at zero
s = Shape()
s.tube(V(0, 0, -0.035), V(0, 0, 0), 0.008, 0.008, 4, WIRE)  # the hook
s.tube(V(0, 0, -0.095), V(0, 0, -0.035), 0.115, 0.018, 8, RUST, start=RUST, end=CAP)  # roof: the lid of a pot
s.tube(V(0, 0, -0.235), V(0, 0, -0.095), 0.062, 0.062, 8, GLASS)  # a jar
for i in range(4):
    a = TAU * (i + 0.5) / 4
    out = V(math.cos(a), math.sin(a), 0)
    s.rod(out * 0.078 + V(0, 0, -0.250), out * 0.086 + V(0, 0, -0.085), 0.007, WIRE)
s.tube(V(0, 0, -0.320), V(0, 0, -0.235), 0.088, 0.088, 8, LABEL, start=TIN, end=TIN)  # a tin can
s.tube(V(0, 0, -0.268), V(0, 0, -0.248), 0.092, 0.092, 8, TAPE)
s.make("lantern")
s = Shape()  # one metre of cord, the game stretches it up to the ceiling
s.rod(V(0, 0, 0), V(0, 0, 1), 0.006, WIRE)
s.make("cord")

# ------------------------------------------------------------------ the headlamp
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(ROOT / "game/models/player.glb"))
body = {o.name: o for o in set(bpy.data.objects) - before}


def tree(names):
    verts, faces = [], []
    for name in names:
        o = body[name]
        off = len(verts)
        verts += [o.matrix_world @ v.co for v in o.data.vertices]
        faces += [[off + i for i in f.vertices] for f in o.data.polygons]
    return BVHTree.FromPolygons(verts, faces)


MID = V(0, 0.008, 0)
N = 14
WIDE = 0.032


def height(angle):
    return 2.128 - 0.028 * (1 - math.cos(angle)) / 2  # a bit lower at the back


def way(angle):
    return V(math.sin(angle), -math.cos(angle), 0)  # 0 is the front


def fitted(solid):
    """How far out the band lies all the way round, just outside whatever he wears on his head."""
    reach = []
    for i in range(N):
        a = TAU * i / N
        best = 0.085
        for turn in (-0.14, 0, 0.14):
            for up in (-WIDE / 2, 0, WIDE / 2):
                d = way(a + turn)
                c = MID + V(0, 0, height(a) + up)
                hit = solid.ray_cast(c + d * 0.2, -d, 0.2)
                if hit[0]:
                    best = max(best, 0.2 - hit[3])
        reach.append(min(best, 0.165) + 0.006)
    return [max(r, (reach[i - 1] + r + reach[(i + 1) % N]) / 3) for i, r in enumerate(reach)]


def headlamp(name, wears):
    reach = fitted(tree(wears))
    s = Shape()
    ring = []
    for i, r in enumerate(reach):
        a = TAU * i / N
        c = MID + V(0, 0, height(a))
        ring.append([c + way(a) * r + V(0, 0, -WIDE / 2), c + way(a) * r + V(0, 0, WIDE / 2),
                     c + way(a) * (r - 0.012) + V(0, 0, WIDE / 2), c + way(a) * (r - 0.012) + V(0, 0, -WIDE / 2)])
    for i in range(N):
        a, b = ring[i], ring[(i + 1) % N]
        inside = MID + V(0, 0, height(TAU * i / N))
        s.face([a[0], b[0], b[1], a[1]], CLOTH, inside)
        s.face([a[1], b[1], b[2], a[2]], CLOTH, inside)
        s.face([a[3], b[3], b[0], a[0]], CLOTH, inside + V(0, 0, 0.05))
    front = MID + V(0, -reach[0], height(0))
    fwd = V(0, -1, 0)
    # the lamp itself is an old tin can with a bottle bottom for a lens, held on with tape
    s.tube(front - fwd * 0.012, front + fwd * 0.050, 0.030, 0.033, 8, LABEL, start=TIN)
    s.tube(front + fwd * 0.048, front + fwd * 0.064, 0.037, 0.037, 8, RUST)
    s.tube(front + fwd * 0.050, front + fwd * 0.060, 0.028, 0.026, 8, TIN, end=GLASS)
    s.tube(front + fwd * 0.008, front + fwd * 0.024, 0.035, 0.035, 8, TAPE)
    s.tube(front + V(0, -0.02, 0.028), front + V(0, -0.02, 0.040), 0.013, 0.013, 6, CAP, end=CAP)  # a bottle cap for a switch
    # two old batteries taped to the side, wired to the can
    side = TAU / 4
    at = MID + way(side) * (reach[N // 4] + 0.012) + V(0, 0, height(side))
    for dy in (-0.017, 0.017):
        s.tube(at + V(0, dy, -0.028), at + V(0, dy, 0.026), 0.0145, 0.0145, 6, CAP if dy < 0 else RUBBER, start=TIN, end=TIN)
    s.tube(at + V(0.002, 0, -0.008), at + V(0.002, 0, 0.008), 0.031, 0.031, 6, TAPE)
    bend = MID + way(side / 2) * (reach[N // 8 + 1] + 0.014) + V(0, 0, height(side / 2) + 0.03)
    s.rod(at + V(0, -0.017, 0.028), bend, 0.004, RUBBER)
    s.rod(bend, front + V(0.028, -0.004, 0.012), 0.004, RUBBER)
    # the knot at the back, with two loose ends
    back = MID + V(0, reach[N // 2] + 0.006, height(math.pi))
    s.tube(back - V(0.018, 0, 0), back + V(0.018, 0, 0), 0.014, 0.014, 5, CLOTH, start=CLOTH, end=CLOTH)
    for x, fall in ((-0.014, 0.085), (0.012, 0.062)):
        tip = back + V(x * 2.6, 0.022, -fall)
        s.face([back + V(x - 0.011, 0.008, 0), back + V(x + 0.011, 0.008, 0), tip + V(0.008, 0, 0), tip - V(0.008, 0, 0)], CLOTH, MID + V(0, 0, 2.1))
    s.make(name)


headlamp("lamp_bare", ["body_main", "hair"])
for tier in ("sticks", "leather", "trash"):
    headlamp(f"lamp_{tier}", ["body_main", f"{tier}_helmet"])

for o in list(body.values()):
    bpy.data.objects.remove(o)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=str(ROOT / "game/models/lights.glb"), use_selection=True, export_animations=False, export_yup=True)
