"""Live viewer: shows the newest character build, adding its parts one by one.

Run with:  blender --python tools/live_view.py
It reloads by itself whenever make_character.py saves a new build.
Changes made by hand in this window are replaced on the next reload.
"""
from pathlib import Path

import bpy
from bpy.app.handlers import persistent

BUILD = Path(__file__).resolve().parent.parent / "models" / "player_lanky.blend"
ORDER = ["body", "hair", "leaves", "sticks", "leather", "trash", "power", "water"]
STEP = 0.2
state = {"stamp": None, "queue": [], "ready": False}


def rank(obj):
    kind = next((i for i, key in enumerate(ORDER) if obj.name.startswith(key)), None)
    figure = obj.parent.location.x if obj.parent else 0.05
    return None if kind is None else (figure, kind, obj.name)


def say(text):
    for window in bpy.context.window_manager.windows:
        window.workspace.status_text_set(text)


@persistent
def loaded(_):
    parts = sorted((o for o in bpy.data.objects if o.type == "MESH" and rank(o) and rank(o)[0] < 20), key=rank)
    for obj in parts:
        obj.hide_viewport = True
    for obj in bpy.data.objects:
        if obj.type == "ARMATURE":
            obj.hide_viewport = False
            obj.hide_set(True)
    state["queue"] = [o.name for o in parts]
    state["ready"] = True


def tick():
    stamp = BUILD.stat().st_mtime if BUILD.exists() else None
    if stamp and stamp != state["stamp"]:
        state["stamp"], state["ready"] = stamp, False
        try:
            bpy.ops.wm.open_mainfile(filepath=str(BUILD), load_ui=True)
        except RuntimeError:
            state["stamp"] = None
        return 0.8
    if state["ready"] and state["queue"]:
        name = state["queue"].pop(0)
        obj = bpy.data.objects.get(name)
        if obj:
            obj.hide_viewport = False
        say(f"Live view: adding {name.split('.')[0]}   ({len(state['queue'])} parts to go)"
            if state["queue"] else "Live view: done, waiting for the next build")
        return STEP
    return 1.0


bpy.context.preferences.view.show_splash = False
bpy.app.handlers.load_post.append(loaded)
bpy.app.timers.register(tick, first_interval=1.0, persistent=True)
