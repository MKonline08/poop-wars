"""Saves pictures of the newest character build.

Run with:  blender --background models/player_lanky.blend --python tools/take_picture.py
Add  -- quick  for small fast ones, and words like  powers  to only take pictures with that in the name.
"""
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parent.parent / "previews"
WORDS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
QUICK, ONLY = "quick" in WORDS, [w for w in WORDS if w != "quick"]
ROW, POWERS, PICKUPS = 40.0, 80.0, 120.0
PIXEL = 2  # every rendered pixel becomes this many, for the PSX look
scene, cam = bpy.context.scene, bpy.context.scene.camera
if QUICK:
    scene.eevee.taa_render_samples = 1


def shot(name, size, target, distance, lens, height=1.55, side=0.0):
    if ONLY and not any(w in name for w in ONLY):
        return
    target = Vector(target)
    cam.data.lens = lens
    cam.location = target + Vector((side, -distance, 0))
    cam.location.z = height
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = [n // PIXEL for n in size]
    scene.render.filepath = str(OUT / name)
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(str(OUT / name), check_existing=False)
    w, h = image.size
    pixels = np.empty(w * h * 4, np.float32)
    image.pixels.foreach_get(pixels)
    big = bpy.data.images.new("big", w * PIXEL, h * PIXEL)
    big.pixels.foreach_set(pixels.reshape(h, w, 4).repeat(PIXEL, 0).repeat(PIXEL, 1).ravel())
    big.filepath_raw, big.file_format = str(OUT / name), "PNG"
    big.save()


shot("armor_sets.png", (1700, 900), (0, 0, 1.10), 9.0, 58)
shot("armor_moving.png", (1500, 900), (ROW, 0, 1.05), 9.0, 70)
shot("armor_close.png", (1800, 700), (0.75, 0, 1.72), 9.0, 85, 1.9)
shot("armor_feet.png", (1800, 600), (0.75, 0, 0.35), 9.0, 85, 0.9)
shot("armor_trash.png", (1100, 1100), (2.25, 0, 1.66), 6.0, 150, 1.7)
shot("powers_front.png", (2000, 760), (POWERS, 0, 1.28), 11.0, 41)
shot("powers_back.png", (2000, 760), (POWERS, 0, 1.28), -11.0, 41)
shot("powers_close.png", (1800, 800), (POWERS - 2.3, 0, 1.62), 8.0, 75, 1.65)
shot("pickups.png", (1900, 800), (PICKUPS, 0, 1.25), 11.0, 52)
