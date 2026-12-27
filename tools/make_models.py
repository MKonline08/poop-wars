"""Builds the first test models: aqal hut, clay vase, water pistol, armored player.

Run with:  blender --background --python tools/make_models.py
Writes one .glb per model into models/ and a picture into previews/.
"""
import math
import random
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parent.parent
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
materials = {}


def mat(name, hex_color, rough=0.85, alpha=1.0):
    if name in materials:
        return materials[name]
    srgb = [int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*linear, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Alpha"].default_value = alpha
    materials[name] = m
    return m


def finish(obj, material, group):
    obj.data.materials.clear()
    obj.data.materials.append(material)
    group.append(obj)
    return obj


def mesh_object(name, verts, faces, material, group):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    return finish(obj, material, group)


def box(size, loc, material, group, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    obj = bpy.context.object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return finish(obj, material, group)


def rod(start, end, radius, material, group, sides=8):
    a, b = Vector(start), Vector(end)
    direction = b - a
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=sides, radius=radius, depth=direction.length, location=(a + b) / 2)
    obj = bpy.context.object
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(direction.normalized())
    return finish(obj, material, group)


def ball(loc, scale, material, group):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1, location=loc)
    obj = bpy.context.object
    obj.scale = scale
    return finish(obj, material, group)


def lathe(profile, material_for_band, group, sides=20, origin=(0, 0, 0)):
    """Spins a list of (radius, height) points into rings, one object per band."""
    ox, oy, oz = origin
    for band, ((r0, z0), (r1, z1)) in enumerate(zip(profile, profile[1:])):
        verts, faces = [], []
        for r, z in ((r0, z0), (r1, z1)):
            for i in range(sides):
                a = 2 * math.pi * i / sides
                verts.append((ox + r * math.cos(a), oy + r * math.sin(a), oz + z))
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((i, j, sides + j, sides + i))
        mesh_object(f"band{band}", verts, faces, material_for_band(band), group)


def aqal(x):
    """Dome hut of woven mats over bent poles, with a doorway facing the camera."""
    group = []
    mats = [mat("mat_tan", "C79B5B"), mat("mat_straw", "D9B878"),
            mat("mat_brown", "A87741"), mat("mat_red", "9C4A2E")]
    radius, height, rings, sides = 1.6, 1.55, 9, 28
    door = math.radians(270)

    def point(ring, side, grow=1.0):
        t = ring / rings * math.pi / 2
        a = 2 * math.pi * side / sides
        return (x + radius * grow * math.cos(t) * math.cos(a),
                radius * grow * math.cos(t) * math.sin(a),
                height * grow * math.sin(t))

    for ring in range(rings):
        for side in range(sides):
            mid = 2 * math.pi * (side + 0.5) / sides
            off = math.atan2(math.sin(mid - door), math.cos(mid - door))
            if ring < 4 and abs(off) < math.radians(20):
                continue
            pick = 3 if ring == 4 else random.choice((0, 0, 1, 1, 2))
            verts = [point(ring, side), point(ring, side + 1),
                     point(ring + 1, side + 1), point(ring + 1, side)]
            mesh_object("panel", verts, [(0, 1, 2, 3)], mats[pick], group)

    wood = mat("wood", "6B4426")
    for side in range(0, sides, 4):
        for ring in range(rings):
            rod(point(ring, side, 1.02), point(ring + 1, side, 1.02), 0.025, wood, group, 6)
    for edge in (-1, 1):
        a = door + edge * math.radians(21)
        rod((x + radius * math.cos(a), radius * math.sin(a), 0),
            (x + radius * 0.8 * math.cos(a), radius * 0.8 * math.sin(a), 1.02),
            0.055, wood, group)
    ball((x, 0, 0), (1.45, 1.45, 0.02), mat("shade", "3A2716"), group)
    return group


def vase(x):
    group = []
    clay, dark, cream = mat("clay", "B9603A"), mat("clay_dark", "7A3820"), mat("cream", "EAD9B0")
    profile = [(0.0, 0.0), (0.22, 0.0), (0.40, 0.18), (0.48, 0.40), (0.47, 0.50),
               (0.43, 0.60), (0.30, 0.76), (0.18, 0.86), (0.17, 0.98), (0.25, 1.05),
               (0.17, 1.05), (0.0, 1.02)]
    bands = {3: cream, 4: dark, 8: dark, 9: dark}
    lathe(profile, lambda i: bands.get(i, clay), group, origin=(x, -0.4, 0))
    return group


def water_pistol(x):
    """Grey tier: a small squirt pistol with a see-through tank, shown floating."""
    group = []
    grey, orange = mat("grey", "8C9096", 0.5), mat("orange", "F0731F", 0.45)
    tank = mat("tank", "58B7EE", 0.15, 0.65)
    z, y = 0.95, -0.6
    box((0.95, 0.20, 0.24), (x, y, z), grey, group, bevel=0.04)
    box((0.22, 0.17, 0.46), (x + 0.24, y, z - 0.30), grey, group, rot=(0, math.radians(-16), 0), bevel=0.04)
    rod((x - 0.47, y, z + 0.02), (x - 0.68, y, z + 0.02), 0.065, orange, group, 14)
    rod((x - 0.05, y, z - 0.14), (x - 0.01, y, z - 0.29), 0.025, orange, group)
    rod((x - 0.10, y, z + 0.27), (x + 0.36, y, z + 0.27), 0.17, tank, group, 18)
    rod((x + 0.36, y, z + 0.27), (x + 0.43, y, z + 0.27), 0.09, orange, group, 14)
    for i, (dx, dz) in enumerate(((0.83, 0.02), (0.99, 0.0), (1.13, -0.05), (1.25, -0.12))):
        ball((x - dx, y, z + dz), (0.055 - i * 0.008,) * 3, mat("water", "7FD0FF", 0.1), group)
    return group


def player(x):
    """A player in a macawiis with grey-tier armor: sticks tied together."""
    group = []
    skin, shirt = mat("skin", "7A4A2C"), mat("shirt", "F2EEE4")
    cloth, stripe = mat("macawiis", "1F6F73"), mat("macawiis_stripe", "E3B23C")
    hair, rope = mat("hair", "1B120D"), mat("rope", "D8C08A")
    stick_mats = [mat("stick", "9A9187"), mat("stick_dark", "776E66")]

    for side in (-1, 1):
        rod((x + side * 0.14, 0, 0.06), (x + side * 0.14, 0, 0.5), 0.085, skin, group, 12)
        box((0.20, 0.34, 0.10), (x + side * 0.14, -0.05, 0.05), mat("sandal", "5B3A22"), group, bevel=0.03)
    cloth_profile = [(0.33, 0.30), (0.325, 0.38), (0.32, 0.43), (0.29, 0.78), (0.27, 0.88)]
    lathe(cloth_profile, lambda i: stripe if i == 1 else cloth, group, origin=(x, 0, 0))
    lathe([(0.27, 0.86), (0.31, 1.20), (0.30, 1.34), (0.12, 1.46), (0.0, 1.47)],
          lambda i: shirt, group, origin=(x, 0, 0))
    for side in (-1, 1):
        shoulder, hand = (x + side * 0.31, 0, 1.30), (x + side * 0.50, -0.04, 0.82)
        rod(shoulder, hand, 0.075, skin, group, 12)
        ball(shoulder, (0.11,) * 3, shirt, group)
        ball(hand, (0.09,) * 3, skin, group)
    ball((x, 0, 1.66), (0.22, 0.21, 0.23), skin, group)
    ball((x, 0.05, 1.76), (0.235, 0.225, 0.17), hair, group)
    for side in (-1, 1):
        ball((x + side * 0.075, -0.20, 1.68), (0.028,) * 3, hair, group)

    for face in (-1, 1):
        for i in range(9):
            dx = -0.24 + i * 0.06
            depth = face * math.sqrt(max(0.345 ** 2 - dx ** 2, 0.02))
            top = 1.30 + random.uniform(-0.03, 0.04)
            rod((x + dx, depth, 0.88), (x + dx, depth * 0.96, top), 0.028, random.choice(stick_mats), group, 7)
    for height in (0.97, 1.20):
        lathe([(0.355, height), (0.355, height + 0.035)], lambda i: rope, group, sides=28, origin=(x, 0, 0))
    return group


models = {
    "aqal_hut": (aqal(-2.6), -2.6, 0),
    "player_stick_armor": (player(0.1), 0.1, 0),
    "clay_vase": (vase(1.5), 1.5, -0.4),
    "water_pistol_grey": (water_pistol(3.1), 3.1, -0.6),
}
bpy.context.view_layer.update()

for name, (group, x, y) in models.items():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in group:
        obj.location -= Vector((x, y, 0))
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(ROOT / "models" / f"{name}.glb"),
                              use_selection=True, export_apply=True)
    for obj in group:
        obj.location += Vector((x, y, 0))
    tris = 0
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in group:
        mesh = obj.evaluated_get(depsgraph).to_mesh()
        mesh.calc_loop_triangles()
        tris += len(mesh.loop_triangles)
    print(f"MODEL {name}: {tris} triangles")

ground = []
box((40, 40, 0.1), (0, 0, -0.051), mat("sand", "E4C98F"), ground)

world = bpy.data.worlds.new("sky")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes["Background"]
background.inputs["Color"].default_value = (0.45, 0.65, 0.85, 1)
background.inputs["Strength"].default_value = 0.75

sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.0
sun.data.color = (1.0, 0.93, 0.80)
sun.data.angle = math.radians(3)
sun.rotation_euler = (math.radians(48), 0, math.radians(32))
scene.collection.objects.link(sun)

camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
camera.data.lens = 43
camera.location = (0.1, -10.2, 3.6)
camera.rotation_euler = (Vector((0.1, 0, 0.8)) - camera.location).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(camera)
scene.camera = camera

scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1400
scene.render.resolution_y = 650
scene.view_settings.view_transform = "Standard"
scene.render.filepath = str(ROOT / "previews" / "first_models.png")
bpy.ops.render.render(write_still=True)
print("DONE")
