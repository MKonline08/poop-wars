"""Prints what is inside the downloaded packs."""
from pathlib import Path
import bpy
D = Path(__file__).resolve().parent.parent / "downloads"
bpy.ops.wm.read_factory_settings(use_empty=True)
bc = D / "base_characters" / "Universal Base Characters[Standard]"
bpy.ops.import_scene.gltf(filepath=str(bc / "Base Characters" / "Godot - UE" / "Superhero_Male_FullBody.gltf"))
for o in bpy.data.objects:
    print("OBJ", o.name, o.type, [round(v, 3) for v in o.dimensions], [round(v, 3) for v in o.scale], [m.name for m in getattr(o.data, "materials", []) if m], len(getattr(o.data, "vertices", [])))
    if o.type == "ARMATURE":
        for b in o.data.bones:
            h, t = o.matrix_world @ b.head_local, o.matrix_world @ b.tail_local
            print("BONE", b.name, "<", b.parent.name if b.parent else "-", [round(v, 3) for v in h], [round(v, 3) for v in t])
for m in bpy.data.materials:
    print("MAT", m.name, [n.image.name for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image])
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(D / "animation_library" / "Universal Animation Library[Standard]" / "Unreal-Godot" / "UAL1_Standard.glb"))
arm = [o for o in set(bpy.data.objects) - before if o.type == "ARMATURE"][0]
print("ANIMBONES", len(arm.data.bones), sorted(b.name for b in arm.data.bones)[:12])
print("ACTIONS", [(a.name, [round(f) for f in a.frame_range]) for a in bpy.data.actions])
