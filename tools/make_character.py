"""Turns the free CC0 base character into a tall, lanky player: leaves only, armor goes on top.

Run with:  blender --background --python tools/make_character.py
Writes models/player_lanky.blend. live_view.py shows it, take_picture.py saves pictures.
"""
import json
import math
import random
import sys
from pathlib import Path
from types import SimpleNamespace

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import armor as armor_sets  # noqa: E402
import powers as power_items  # noqa: E402
import psx  # noqa: E402
PACK = ROOT / "downloads" / "base_characters" / "Universal Base Characters[Standard]"
ANIMS = ROOT / "downloads" / "animation_library" / "Universal Animation Library[Standard]" / "Unreal-Godot" / "UAL1_Standard.glb"
random.seed(4)
rng = np.random.default_rng(4)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


# ---------------------------------------------------------------- proportions
def proportions(bone):
    """How much each body part is scaled along world x, y, z in the T-pose."""
    base = bone.rsplit("_", 1)[0] if bone.endswith(("_l", "_r")) else bone
    table = {
        "root": (1, 1, 1), "pelvis": (0.80, 0.81, 1.0),
        "spine_01": (0.78, 0.80, 1.12), "spine_02": (0.77, 0.78, 1.12), "spine_03": (0.81, 0.76, 1.06),
        "neck_01": (0.74, 0.74, 1.45), "Head": (0.89, 0.92, 0.98),
        "clavicle": (0.85, 0.76, 0.84), "upperarm": (1.24, 0.67, 0.67), "lowerarm": (1.26, 0.69, 0.69),
        "thigh": (0.70, 0.71, 1.30), "calf": (0.72, 0.73, 1.32),
        "foot": (0.82, 1.04, 1.0), "ball": (0.82, 1.04, 1.0), "ball_leaf": (0.82, 1.04, 1.0),
    }
    return Vector(table.get(base, (1.12, 0.84, 0.84)))


def import_gltf(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [o for o in bpy.data.objects if o not in before]


def drop(obj):
    bpy.data.objects.remove(obj, do_unlink=True)


def weld(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(obj.data)
    bm.free()
    bpy.context.view_layer.objects.active = obj
    if obj.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    obj.data.shade_smooth()


parts = import_gltf(PACK / "Base Characters" / "Godot - UE" / "Superhero_Male_FullBody.gltf")
rig = next(o for o in parts if o.type == "ARMATURE")
meshes = {o.name: o for o in parts if o.type == "MESH"}
drop(meshes.pop("Icosphere"))
body = meshes["SuperHero_Male"]
hair_parts = import_gltf(PACK / "Hairstyles" / "Rigged to Head Bone" / "glTF (Godot -Unreal)" / "Hair_Buzzed.gltf")
for o in hair_parts:
    if o.type == "MESH" and "Icosphere" not in o.name:
        o.parent = rig
        for m in o.modifiers:
            if m.type == "ARMATURE":
                m.object = rig
        meshes["Hair"] = o
for o in hair_parts:
    if o is not meshes.get("Hair"):
        drop(o)
for o in meshes.values():
    weld(o)

for img in bpy.data.images:
    if img.filepath.endswith("_Normal_png.png"):
        img.filepath = img.filepath.replace("_Normal_png.png", "_Normal.png")
        img.reload()


def tint(mat, color, strength=1.0):
    """Multiplies the colour texture of a downloaded material."""
    tree = mat.node_tree
    socket = tree.nodes["Principled BSDF"].inputs["Base Color"]
    mix = tree.nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    mix.inputs[0].default_value = strength
    if socket.links:
        tree.links.new(socket.links[0].from_socket, mix.inputs[6])
    else:
        mix.inputs[6].default_value = socket.default_value
    mix.inputs[7].default_value = (*color, 1)
    tree.links.new(mix.outputs[2], socket)


for m in bpy.data.materials:
    if m.name.startswith("MI_Hair"):
        tint(m, (0.035, 0.028, 0.025))
    elif m.name.startswith("MI_Superhero"):
        tint(m, (0.27, 0.215, 0.20))

old_heads = {b.name: b.head_local.copy() for b in rig.data.bones}
scales = {b.name: proportions(b.name) for b in rig.data.bones}
new_heads = {}
for b in rig.data.bones:
    if b.parent is None:
        new_heads[b.name] = old_heads[b.name].copy()
    else:
        p = b.parent.name
        new_heads[b.name] = new_heads[p] + (old_heads[b.name] - old_heads[p]) * scales[p]
lift = old_heads["foot_l"].z - new_heads["foot_l"].z
for name in new_heads:
    if name != "root":
        new_heads[name].z += lift


def warp(co, weights):
    total, out = 0.0, Vector()
    for bone, w in weights:
        out += w * (new_heads[bone] + (co - old_heads[bone]) * scales[bone])
        total += w
    return out / total if total else co


def bone_weights(obj):
    names = [g.name for g in obj.vertex_groups]
    return [[(names[g.group], g.weight) for g in v.groups if g.weight > 0 and names[g.group] in new_heads]
            for v in obj.data.vertices]


brow_z = max(v.co.z for v in meshes["Eyebrows"].data.vertices) - 0.004
crown = max(v.co.z for v in body.data.vertices) - brow_z


def forehead(co):
    """Raises everything above the eyebrows, hairline included, and rounds it forward."""
    h = co.z - brow_z
    if h <= 0:
        return co
    t = min(h / crown, 1.0)
    front = smoothstep((0.03 - co.y) / 0.10)
    return Vector((co.x * (1 + 0.10 * math.sin(math.pi * t * 0.6)), co.y - 0.026 * front * math.sin(math.pi * t),
                   co.z + 0.72 * h * smoothstep(t * 3 + 0.25)))


def smoothstep(x):
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def raise_hairline():
    """Slides the front of the hair up the skull so the forehead shows."""
    skull = BVHTree.FromPolygons([v.co for v in body.data.vertices], [p.vertices for p in body.data.polygons])
    hair = meshes["Hair"].data
    for v in hair.vertices:
        t = (v.co.z - brow_z) / crown
        front = smoothstep((0.015 - v.co.y) / 0.05)
        if front <= 0 or t < -0.1:
            continue
        near, normal, _, _ = skull.find_nearest(v.co)
        gap = (v.co - near).dot(normal)
        t = max(t, 0.0)
        goal = Vector((v.co.x * (1 - 0.10 * front * (1 - t)), v.co.y, brow_z + crown * (t + front * 0.42 * (1 - t))))
        centre = Vector((0, 0.02, brow_z + 0.01))
        ray = (goal - centre).normalized()
        hit = skull.ray_cast(centre + ray * 0.4, -ray, 0.4)
        if hit[0]:
            v.co = hit[0] + hit[1] * max(gap, 0.0015)


raise_hairline()
face_w = bone_weights(body)
chin_z = min(v.co.z for v, w in zip(body.data.vertices, face_w)
             if sum(x for b, x in w if b == "Head") > 0.8 and v.co.y < -0.05)
jaw_top = chin_z + 0.95 * (brow_z - chin_z)
print("FACE brow", round(brow_z, 3), "jaw top", round(jaw_top, 3), "chin", round(chin_z, 3))


def small_jaw(co, weights):
    """Narrows and shortens everything on the head from the cheeks down."""
    head = sum(w for b, w in weights if b == "Head")
    t = smoothstep((jaw_top - co.z) / (jaw_top - chin_z)) * smoothstep(head * 1.6 - 0.4)
    front = smoothstep((0.05 - co.y) / 0.09)
    return Vector((co.x * (1 - 0.24 * t), co.y + 0.007 * t * front, co.z + 0.007 * t * front))


body_old = [v.co.copy() for v in body.data.vertices]
body_w = bone_weights(body)
for o in meshes.values():
    for v, w in zip(o.data.vertices, bone_weights(o)):
        v.co = warp(small_jaw(forehead(v.co), w), w)

bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
frames = {b.name: (b.matrix.to_3x3().copy(), b.length) for b in rig.data.edit_bones}
for b in rig.data.edit_bones:
    b.use_connect = False
for b in rig.data.edit_bones:
    axes, length = frames[b.name]
    b.head = new_heads[b.name]
    b.tail = new_heads[b.name] + axes.col[1] * length
    b.align_roll(axes.col[2])
bpy.ops.object.mode_set(mode="OBJECT")


# ------------------------------------------------------------------ materials
def linear(hex_color):
    c = [int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


def material(name, color=None, image=None, rough=0.85, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    shader = m.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Alpha"].default_value = alpha
    if color:
        shader.inputs["Base Color"].default_value = (*linear(color), 1)
    if image is not None:
        h, w = image.shape[:2]
        img = bpy.data.images.new(name, w, h)
        img.pixels.foreach_set(np.dstack([image, np.ones((h, w))]).astype(np.float32).ravel())
        img.pack()
        node = m.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = img
        m.node_tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    return m


def rgb(hex_color):
    return np.array([int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)])


rope_mat = material("rope", "B99A63", rough=1.0)


# ------------------------------------------------------------ building helpers
def skinned(name, verts, faces, weights, mats, uvs=None, face_mats=None):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    for m in mats:
        mesh.materials.append(m)
    if face_mats:
        mesh.polygons.foreach_set("material_index", face_mats)
    if uvs:
        layer = mesh.uv_layers.new(name="UVMap")
        for loop, uv in zip(layer.data, uvs):
            loop.uv = uv
    mesh.update()
    mesh.shade_smooth()
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    attach(obj, weights)
    return obj


def attach(obj, weights):
    obj.parent = rig
    groups = {}
    for i, ws in enumerate(weights):
        total = sum(w for _, w in ws)
        for bone, w in ws:
            if w > 1e-4:
                if bone not in groups:
                    groups[bone] = obj.vertex_groups.new(name=bone)
                groups[bone].add([i], w / total, "REPLACE")
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig


def tube(points, radii, sides, closed=False):
    """Mesh data for a round tube along a list of points."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    verts, faces = [], []
    ref = Vector((0.123, 0.456, 0.88)).normalized()
    for i, p in enumerate(pts):
        a = pts[(i - 1) % n] if closed or i else pts[0]
        b = pts[(i + 1) % n] if closed or i < n - 1 else pts[-1]
        d = (b - a).normalized()
        u = (ref - d * ref.dot(d)).normalized()
        w = d.cross(u)
        ref = u
        for s in range(sides):
            ang = 2 * math.pi * s / sides
            verts.append(p + (u * math.cos(ang) + w * math.sin(ang)) * radii[i])
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for s in range(sides):
            t = (s + 1) % sides
            faces.append((i * sides + s, i * sides + t, j * sides + t, j * sides + s))
    if not closed:
        faces.append(tuple(reversed(range(sides))))
        faces.append(tuple(range((n - 1) * sides, n * sides)))
    return verts, faces


SPINE = ["pelvis", "spine_01", "spine_02", "spine_03"]
spine_z = [new_heads["pelvis"].z + 0.03, new_heads["spine_01"].z + 0.05,
           new_heads["spine_02"].z + 0.07, new_heads["spine_03"].z + 0.09]


def spine_weights(z):
    if z <= spine_z[0]:
        return [(SPINE[0], 1.0)]
    for k in range(3):
        if z < spine_z[k + 1]:
            t = (z - spine_z[k]) / (spine_z[k + 1] - spine_z[k])
            return [(SPINE[k], 1 - t), (SPINE[k + 1], t)]
    return [(SPINE[3], 1.0)]


def torso_z(old_z):
    """Where a height on the original body ends up on the lanky one."""
    return warp(Vector((0, old_heads["spine_02"].y, old_z)), [(b, w) for b, w in _orig_spine(old_z)]).z


def _orig_spine(z):
    zs = [old_heads[b].z for b in SPINE]
    k = max(i for i in range(4) if z >= zs[i] or i == 0)
    return [(SPINE[k], 1.0)]


# ------------------------------------------------------------------- hips
waist_z = torso_z(1.045)
hem_z = warp(Vector((0.114, 0.06, 0.235)), [("calf_l", 1.0)]).z
hip = np.array([v.co[:] for i, v in enumerate(body.data.vertices)
                if 0.86 < body_old[i].z < 1.06 and abs(body_old[i].x) < 0.25])
centre_y = (hip[:, 1].min() + hip[:, 1].max()) / 2
hip_x, hip_y = np.abs(hip[:, 0]).max(), (hip[:, 1].max() - hip[:, 1].min()) / 2
knee_z = new_heads["calf_l"].z


def skirt_point(t, a):
    grow = smoothstep(t / 0.22)
    rx = hip_x * (0.90 + 0.17 * grow) + 0.012 + 0.012 * t
    ry = hip_y * (0.93 + 0.15 * grow) + 0.014 + 0.024 * t
    fold = (0.50 * math.sin(7 * a + 0.6) + 0.30 * math.sin(11 * a + 2.1 + t) + 0.20 * math.sin(17 * a))
    k = 1 + (0.012 + 0.060 * t) * fold
    z = waist_z + (hem_z - waist_z) * t + 0.012 * t * math.sin(2 * a + 0.5)
    return Vector((rx * k * math.cos(a), centre_y + ry * k * math.sin(a), z))


def skirt_weights(p):
    drop_t = (waist_z - p.z) / (waist_z - knee_z)
    legs = 0.90 * smoothstep((drop_t - 0.05) / 0.60)
    left = 0.5 + 0.97 * (smoothstep((p.x / hip_x + 1) / 2) - 0.5)
    shin = 0.55 * smoothstep((knee_z + 0.10 - p.z) / 0.35)
    out = [("pelvis", 1 - legs)]
    for side, share in (("l", left), ("r", 1 - left)):
        out += [(f"thigh_{side}", legs * share * (1 - shin)), (f"calf_{side}", legs * share * shin)]
    return out


# --------------------------------------------------------------------- armor
bpy.context.view_layer.update()
skin_tree = BVHTree.FromPolygons([v.co for v in body.data.vertices], [p.vertices for p in body.data.polygons])
axis_y = new_heads["spine_02"].y + 0.012


helpers = SimpleNamespace(**globals())
helpers.axis_head = (min(v.co.y for v in meshes["Hair"].data.vertices) + max(v.co.y for v in meshes["Hair"].data.vertices)) / 2
helpers.brow_line = warp(Vector((0, -0.05, brow_z)), [("Head", 1.0)]).z
armor_by_tier = armor_sets.build(helpers)
items_by_power = power_items.build(helpers, armor_sets)


# ------------------------------------------------- starting outfit: only leaves
def leaf_image(n=256):
    y, x = np.mgrid[0:n, 0:n] / n
    side = np.abs(x - 0.5)
    vein = np.exp(-(side / 0.018) ** 2) + 0.45 * np.exp(-((((y * 9 - side * 7) % 1) - 0.5) / 0.09) ** 2)
    shade = 0.80 + 0.35 * y + rng.normal(0, 0.02, (n, n))
    vein = np.clip(vein, 0, 1)[..., None]
    return np.clip(rgb("3F7A2C") * shade[..., None] * (1 - vein * 0.6) + rgb("A9C865") * vein * 0.6, 0, 1)


leaf_mats = [material("leaf", image=leaf_image(), rough=0.8)]
for shift in ((0.75, 0.85, 0.6), (1.15, 1.0, 0.6)):
    m = leaf_mats[0].copy()
    tint(m, shift)
    leaf_mats.append(m)

lv, lf, luv, lw, lm = [], [], [], [], []
ROWS, COLS = 8, 4
for layer, (count, length, width, gap, height) in enumerate((
        (17, 0.27, 0.098, 0.008, -0.010), (15, 0.25, 0.105, 0.016, 0.022), (12, 0.21, 0.105, 0.024, 0.046))):
    for k in range(count):
        a = 2 * math.pi * (k + 0.5 * (layer % 2)) / count - math.pi / 2 + random.uniform(-0.05, 0.05)
        long, wide = length * random.uniform(0.9, 1.12), width * random.uniform(0.9, 1.1)
        out, along = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        lean, flare = random.uniform(-0.14, 0.14), random.uniform(0.02, 0.07)
        off = len(lv)
        for r in range(ROWS + 1):
            t = r / ROWS
            half = wide / 2 * (math.sin(math.pi * min(t * 0.80 + 0.13, 1.0)) ** 0.8)
            z = waist_z + height - long * t
            base = skirt_point(max(0.0, (waist_z - z) / (waist_z - hem_z)), a)
            for c in range(COLS + 1):
                u = c / COLS * 2 - 1
                p = Vector((base.x, base.y, z)) + out * (gap + flare * t * t - 0.016 * (1 - abs(u)) - 0.010 * u * u)
                lv.append(p + along * (u * half + lean * long * t * 0.5))
                lw.append(skirt_weights(lv[-1]))
        for r in range(ROWS):
            for c in range(COLS):
                i = off + r * (COLS + 1) + c
                lf.append((i, i + COLS + 1, i + COLS + 2, i + 1))
                luv += [(c / COLS, 1 - r / ROWS), (c / COLS, 1 - (r + 1) / ROWS),
                        ((c + 1) / COLS, 1 - (r + 1) / ROWS), ((c + 1) / COLS, 1 - r / ROWS)]
                lm.append((k + layer) % 3)
        corners = [lv[off + r * (COLS + 1) + c] for r, c in ((0, 0), (0, COLS), (3, COLS), (3, 0), (ROWS, COLS // 2))]
        corners[4] = corners[4].lerp((corners[2] + corners[3]) / 2, -0.06)
        psx.state["group"] = "leaves"
        psx.note("leaf", corners, [(3, 2, 1, 0), (4, 2, 3)], [(x * wide, -y * long) for x, y in ((0, 0.4), (1, 0.4), (1, 0), (0, 0), (0.5, 1), (1, 0.4), (0, 0.4))],
                 [skirt_weights(p) for p in corners], density=0.8, piece="leaves")
# the base body has black shorts painted on: turn them leaf green
painted = next(n.image for n in body.data.materials[0].node_tree.nodes
               if n.type == "TEX_IMAGE" and n.image and n.image.name.startswith("T_Superhero_Male_Dark"))
pw, ph = painted.size
pixels = np.empty(pw * ph * 4, dtype=np.float32)
painted.pixels.foreach_get(pixels)
pixels = pixels.reshape(ph, pw, 4)
body.data.materials.append(material("shorts", "2C5A1E", rough=0.9))
uv = body.data.uv_layers.active.data
shorts = 0
for p in body.data.polygons:
    mid = sum((body_old[i] for i in p.vertices), Vector()) / len(p.vertices)
    if 0.66 < mid.z < 1.10 and abs(mid.x) < 0.30:
        u = sum((uv[i].uv for i in p.loop_indices), Vector((0, 0))) / p.loop_total
        if pixels[int(u.y % 1 * ph) % ph, int(u.x % 1 * pw) % pw, :3].mean() < 0.30:
            p.material_index = len(body.data.materials) - 1
            shorts += 1
print("SHORTS faces", shorts)
leaves = skinned("Leaves", lv, lf, lw, leaf_mats, luv, lm)
vine_pile = armor_sets.Pile("Vine belt", [material("vine", "6E7F3A", rough=0.9)])
armor_sets.cord(vine_pile, [skirt_point(0, 2 * math.pi * i / 90) + Vector((math.cos(2 * math.pi * i / 90), math.sin(2 * math.pi * i / 90), 0)) * 0.018
                            + Vector((0, 0, 0.044)) for i in range(90)], [("pelvis", 0.8), ("spine_01", 0.2)])
psx.entries[-1]["piece"] = "leaves"
vine = vine_pile.done()

for m in body.data.materials:
    for node in m.node_tree.nodes:
        if node.type == "NORMAL_MAP":
            node.inputs["Strength"].default_value = 1.4  # painted on, so it can be strong

# --------------------------------------------------------------- water pistol
def make_pistol():
    HAND = [("hand_r", 1.0)]
    psx.state["group"] = "gun"
    plastic, trim = material("pistol_grey", "8B9097", rough=0.35), material("pistol_orange", "F06A1D", rough=0.35)
    water = material("tank_water", "4FB6F0", rough=0.08, alpha=0.55)

    def extrude(profile, half, mat, bevel):
        mesh = bpy.data.meshes.new("pistol")
        n = len(profile)
        verts = [(s * half, -y, z) for s in (-1, 1) for y, z in profile]
        psx.note("gun", verts, [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)][::-1],
                 psx.box_layout([Vector(v) for v in verts], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)][::-1]), HAND, flat=True)
        mesh.from_pydata(verts, [], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
                         + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)])
        obj = bpy.data.objects.new("pistol", mesh)
        scene.collection.objects.link(obj)
        b = bmesh.new()
        b.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        b.to_mesh(mesh)
        b.free()
        mesh.materials.append(mat)
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width, mod.segments, mod.limit_method = bevel, 3, "ANGLE"
        mesh.shade_smooth()
        return obj

    def turned(points, mat, z, sides=20):
        way, size = psx.simplify([Vector((0, -y, z)) for y, _ in points], [r for _, r in points], 0.006)
        rings = [tube(way, [r * 1.08 for r in size], 6)[0][6 * k:6 * k + 6] for k in range(len(way))]
        shape, flat_uv = psx.grid(rings, True)
        shape += [tuple(range(6))[::-1], tuple(range(6 * len(way) - 6, 6 * len(way)))]
        psx.note("gun", [v for r in rings for v in r], shape, flat_uv + psx.fan(rings[0][::-1]) + psx.fan(rings[-1]), HAND)
        v, f = tube([(0, -y, z) for y, _ in points], [r for _, r in points], sides)
        mesh = bpy.data.meshes.new("pistol_round")
        mesh.from_pydata([tuple(p) for p in v], [], f)
        mesh.materials.append(mat)
        obj = bpy.data.objects.new("pistol_round", mesh)
        scene.collection.objects.link(obj)
        b = bmesh.new()
        b.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        b.to_mesh(mesh)
        b.free()
        mesh.shade_smooth()
        obj.modifiers.new("edges", "EDGE_SPLIT").split_angle = math.radians(40)
        return obj

    return [
        extrude([(-0.055, 0.048), (-0.062, 0.098), (-0.030, 0.108), (0.150, 0.104), (0.172, 0.090),
                 (0.172, 0.062), (0.070, 0.046), (0.020, 0.040)], 0.021, plastic, 0.006),
        extrude([(-0.050, 0.055), (0.012, 0.050), (0.006, -0.010), (-0.012, -0.066), (-0.062, -0.060), (-0.044, 0.0)], 0.0165, plastic, 0.006),
        extrude([(0.024, 0.044), (0.034, 0.044), (0.040, 0.020), (0.033, 0.006), (0.027, 0.008), (0.031, 0.022)], 0.006, trim, 0.002),
        turned([(0.165, 0.017), (0.182, 0.019), (0.200, 0.016), (0.214, 0.011), (0.222, 0.012)], trim, 0.078),
        turned([(-0.030, 0.012), (-0.024, 0.028), (-0.008, 0.034), (0.075, 0.034), (0.092, 0.028), (0.098, 0.012)], water, 0.126),
        turned([(-0.050, 0.013), (-0.046, 0.019), (-0.030, 0.019), (-0.026, 0.013)], trim, 0.126),
    ]


# ----------------------------------------------------------------- PSX versions
PISTOL = make_pistol()
near_body = KDTree(len(body_old))
for i, v in enumerate(body.data.vertices):
    near_body.insert(v.co, i)
near_body.balance()


def body_piece(e, face):
    """Names the part of the body a face belongs to, so covered skin can be switched off."""
    near = [near_body.find(e["verts"][i])[1] for i in face]
    old = sum((body_old[i] for i in near), Vector()) / len(face)
    neck = max(sum(w for b, w in body_w[i] if b in ("neck_01", "Head")) for i in near)
    if abs(old.x) < 0.30:
        if old.z < 0.24:
            return "body_feet"
        if 0.32 < old.z < 0.80:
            return "body_legs"
        if 0.80 <= old.z < 1.02:
            return "body_hips"
        if old.z > 1.10 and neck < 0.25 and abs(old.x) < 0.245:
            return "body_torso" if abs(old.x) < 0.185 else "body_shoulders"
    return "body_main"


def simple_copy(obj, target, density, piece, grow=0.0):
    mesh = obj.data
    layer = mesh.uv_layers.active.data
    psx.note(piece if isinstance(piece, str) else "body", [v.co + v.normal * grow for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons],
             [tuple(layer[i].uv) for p in mesh.polygons for i in p.loop_indices], bone_weights(obj), target=target, density=density, piece=piece)


psx.state["group"] = "body"
neck_z = new_heads["Head"].z + 0.01
simple_copy(body, 1150, lambda p: 2.3 if p.z > neck_z else 1.0, body_piece)
simple_copy(meshes["Hair"], 90, 1.2, "hair", 0.002)
high = {"body": [body, meshes["Eyes"], meshes["Eyebrows"], meshes["Hair"]], "leaves": [leaves, vine], **armor_by_tier,
        **{"power_" + p.replace(" ", "_"): parts for p, parts in items_by_power.items()}, "gun": PISTOL}
pieces = psx.run(helpers, high, {"body": rgb("3A2317"), "leaves": rgb("2F5A20"),
                                 **{"power_" + p.replace(" ", "_"): rgb(c) for p, c in power_items.COLORS.items()}})
for o in {o for parts in high.values() for o in parts}:
    drop(o)
print("TRIANGLES", {name: psx.triangles(o) for name, o in pieces.items()})

SLOTS = ("helmet", "chest", "arms", "pants", "boots")
HIDES = {"hair": {"helmet": ("sticks", "leather", "trash")}, "leaves": {"pants": ("sticks", "leather", "trash")},
         "body_hips": {"pants": ("sticks", "leather", "trash")}, "body_legs": {"pants": ("leather", "trash")},
         "body_shoulders": {"chest": ("trash",)}, "body_torso": {"chest": ("leather", "trash")}, "body_feet": {"boots": ("leather",)}}


def wear(outfit, power=None):
    """The pieces to show for {slot: tier}. Everyone starts with nothing but leaves."""
    show = [n for n in pieces if n.startswith("body_") or n in ("hair", "leaves")]
    show = [n for n in show if not any(outfit.get(slot) in tiers for slot, tiers in HIDES.get(n, {}).items())]
    return show + [f"{tier}_{slot}" for slot, tier in outfit.items()] + (["power_" + power.replace(" ", "_")] if power else [])


gun = pieces.pop("gun")
gun.parent = None
gun.modifiers.clear()
gun.vertex_groups.clear()
GAME = ROOT / "models" / "game"
GAME.mkdir(exist_ok=True)


def export(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(GAME / name), use_selection=True, export_animations=False, export_yup=True)


export("player.glb", [rig, *pieces.values()])
export("water_pistol.glb", [gun])
(GAME / "player_pieces.json").write_text(json.dumps({"slots": SLOTS, "tiers": ["sticks", "leather", "trash"], "hidden_by": HIDES,
                                                     "powers": [p.replace(" ", "_") for p in items_by_power]}, indent=1))

# ---------------------------------------------------------------------- poses
anim_parts = import_gltf(ANIMS)
anim_rig = next(o for o in anim_parts if o.type == "ARMATURE")
worst = max((max(abs(x) for row in (anim_rig.data.bones[b.name].matrix_local.to_3x3() - b.matrix_local.to_3x3()) for x in row), b.name)
            for b in rig.data.bones if b.name in anim_rig.data.bones)
print("REST ORIENTATION worst difference", round(worst[0], 4), worst[1])


def read_pose(action_name, frame):
    action = bpy.data.actions[action_name]
    data = anim_rig.animation_data or anim_rig.animation_data_create()
    data.action = action
    data.action_slot = action.slots[0]
    scene.frame_set(frame)
    return {b.name: b.matrix_basis.copy() for b in anim_rig.pose.bones}


ROW = 40.0  # the running figures stand far to the side, for a second picture
POWERS = 80.0  # and one player per power stands even further out
PICKUPS = 120.0  # and here he picks up one item after another


def full(tier):
    return {slot: tier for slot in SLOTS}


FIGURES = [({}, "Idle_Loop", 0, -2.25, 12, None), (full("sticks"), "Idle_Loop", 20, -0.75, 14, None),
           (full("leather"), "Idle_Loop", 40, 0.75, -10, None), (full("trash"), "Idle_Loop", 60, 2.25, -14, None),
           (full("sticks"), "Jog_Fwd_Loop", 5, ROW - 1.7, 50, None), (full("leather"), "Sprint_Loop", 4, ROW, 40, None),
           (full("trash"), "Jog_Fwd_Loop", 12, ROW + 1.7, 50, None)]
FIGURES += [(full(("", "sticks", "leather", "trash")[i % 4]) if i % 4 else {}, "Idle_Loop", 10 * i, POWERS + 1.15 * (i - 3.5), 0, power)
            for i, power in enumerate(items_by_power)]
found = [{}, {"helmet": "trash"}, {"boots": "leather"}, {"chest": "sticks"}, {"pants": "leather"}, {"arms": "trash"}]
for i in range(len(found)):
    outfit = {k: v for step in found[:i + 1] for k, v in step.items()}
    FIGURES.append((outfit, "Pistol_Aim_Neutral" if i == 5 else "Idle_Loop", 2 if i == 5 else 9 * i, PICKUPS + 1.15 * (i - 2.5), 35 if i == 5 else 0, None))
poses = [read_pose(name, frame) for _, name, frame, _, _, _ in FIGURES]
for o in anim_parts:
    if o.name in bpy.data.objects:
        drop(o)

figures = []
for i, ((outfit, name, _, x, turn, power), pose) in enumerate(zip(FIGURES, poses)):
    figure = rig.copy()
    scene.collection.objects.link(figure)
    members = []
    for piece in wear(outfit, power):
        c = pieces[piece].copy()
        scene.collection.objects.link(c)
        c.parent = figure
        c.modifiers[0].object = figure
        members.append(c)
    print("FIGURE", i, "triangles", sum(psx.triangles(o) for o in members), "pieces", len(members))
    figures.append((figure, members, x, turn, pose, name))
for o in [*pieces.values(), rig]:
    drop(o)
for i, (figure, members, x, turn, pose, name) in enumerate(figures):
    figure.name = f"player {i} {name}"
    for b in figure.pose.bones:
        loc, rot, _ = pose[b.name].decompose() if b.name in pose else (Vector(), Matrix().to_quaternion(), None)
        b.matrix_basis = Matrix.LocRotScale(loc * 1.25 if b.name == "pelvis" else Vector(), rot, None)
    if "Idle" in name or "Aim" in name:
        # long legs exaggerate the wide stance of the animation, so bring the feet in
        for side, sign in (("l", 1), ("r", -1)):
            for bone, angle in ((f"thigh_{side}", 7.5), (f"foot_{side}", -7.5)):
                bpy.context.view_layer.update()
                b = figure.pose.bones[bone]
                head = b.matrix.translation.copy()
                turn_in = Matrix.Rotation(math.radians(angle * sign), 4, "Y")
                b.matrix = Matrix.Translation(head) @ turn_in @ Matrix.Translation(-head) @ b.matrix
    figure.rotation_mode = "XYZ"
    figure.rotation_euler = (0, 0, math.radians(turn))
    figure.location = (x, 0, 0)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    lowest = min((o.matrix_world @ v.co).z for o in members
                 for v in o.evaluated_get(dg).data.vertices)
    if "Idle" in name or "Aim" in name:
        figure.location.z -= lowest


# ------------------------------------------------------------ water pistol in hand
def hold(figure):
    """Puts a water pistol in the right hand."""
    bones = figure.pose.bones
    wrist, knuckle = bones["hand_r"].head, bones["middle_01_r"].head
    index, pinky = bones["index_01_r"].head, bones["pinky_01_r"].head
    up = (index - pinky).normalized()
    across = (knuckle - wrist).normalized()
    forward = (across - up * across.dot(up)).normalized()
    side = up.cross(forward).normalized()
    tip = bones["middle_03_r"].head
    palm_side = side if (tip - knuckle).dot(side) > 0 else -side
    basis = Matrix((side, -forward, up)).transposed().to_4x4()
    basis.translation = wrist.lerp(knuckle, 0.82) + palm_side * 0.030 - up * 0.004
    held = gun.copy()
    held.name = "water pistol"
    scene.collection.objects.link(held)
    held.matrix_world = figure.matrix_world @ basis


hold(figures[-1][0])
drop(gun)

# ---------------------------------------------------------------------- scene
bpy.ops.mesh.primitive_plane_add(size=400)
ground = bpy.context.object
sand = material("sand", "D9BC86", rough=1.0)
nodes, links = sand.node_tree.nodes, sand.node_tree.links
noise, bump = nodes.new("ShaderNodeTexNoise"), nodes.new("ShaderNodeBump")
noise.inputs["Scale"].default_value = 55
bump.inputs["Strength"].default_value = 0.25
links.new(noise.outputs[0], bump.inputs["Height"])
links.new(bump.outputs["Normal"], nodes["Principled BSDF"].inputs["Normal"])
ground.data.materials.append(sand)

world = bpy.data.worlds.new("sky")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.50, 0.66, 0.86, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.75


def light(kind, name, energy, color, rotation, angle=0.05):
    data = bpy.data.lights.new(name, kind)
    data.energy, data.color, data.angle = energy, color, angle
    obj = bpy.data.objects.new(name, data)
    obj.rotation_euler = [math.radians(r) for r in rotation]
    scene.collection.objects.link(obj)


light("SUN", "sun", 3.6, (1.0, 0.91, 0.78), (52, 0, -38))
light("SUN", "rim", 1.6, (0.75, 0.87, 1.0), (-60, 0, 25), 0.2)

cam = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
cam.data.lens = 58
cam.location = (0.0, -9.0, 1.55)
cam.rotation_euler = (Vector((0.0, 0, 1.10)) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(cam)
scene.camera = cam

scene.render.engine = "BLENDER_EEVEE"
scene.eevee.taa_render_samples = 8
scene.render.filter_size = 0.01  # hard pixels
scene.render.resolution_x, scene.render.resolution_y = 1700, 900
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.render.filepath = str(ROOT / "previews" / "player_lanky.png")

# take_picture.py makes the pictures. Use ARM Blender on this PC: the x64 one crashes with the live view open.
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces[0].shading.type = "MATERIAL"
            area.spaces[0].region_3d.view_perspective = "CAMERA"
cam.data.lens = 58
cam.location = (0.0, -9.0, 1.55)
cam.rotation_euler = (Vector((0.0, 0, 1.10)) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.render.resolution_x, scene.render.resolution_y = 1700, 900
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / "models" / "player_lanky.blend"), compress=True)
print("DONE")
