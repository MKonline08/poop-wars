"""Paints the skin of the clay vase a player turns into: 64x64 pixels, it goes round the vase twice.
Run:  blender --background --python tools/make_vase.py
Writes game/textures/vase.png. Where alpha is low the game puts the colour of his power."""
import os

# the brushes are the same as for the map
BRUSHES = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_textures.py")).read().split("# ------------------------------------------------------------------ the ground")[0]
exec(BRUSHES)

py = (Y * N).astype(int)  # 0 is the rim, 63 the foot
px = (X * N).astype(int)
t = 0.56 + 0.20 * (cloudy(5, 301) - 0.5) + 0.10 * np.sin(Y * N * np.pi / 2.0) * 0.5 - 0.22 * np.clip((Y - 0.72) * 3, 0, 1)
clay = ramp(t, "4e2817", "7d4327", "a5613b", "c4845a", "dca578")
paint = np.zeros((N, N), bool)
cream = np.zeros((N, N), bool)
dark = np.zeros((N, N), bool)


def band(mask, y0, y1):
    mask |= (py >= y0) & (py < y1)


band(dark, 0, 2)                                   # sooty rim
band(cream, 9, 11)                                 # neck
band(paint, 11, 14)
band(cream, 14, 15)
zig = np.abs((px % 16) - 8)                        # big triangles on the shoulder
paint |= (py >= 21) & (py < 30) & (py - 21 >= zig)
dark |= (py >= 20) & (py < 31) & (py - 20 == zig)
band(cream, 31, 33)
dots = ((px % 8 - 3.5) ** 2 + (py - 37.5) ** 2) < 5.0
cream |= dots
band(cream, 42, 44)
band(paint, 44, 47)
band(dark, 47, 48)
wear = noise(16, 16, 311) > 0.86                    # the paint has chipped off here and there
paint &= ~wear
cream &= ~wear
color = np.where(cream[..., None], rgb("e9d8b4") * (0.70 + 0.5 * t)[..., None], clay)
color = np.where(dark[..., None], rgb("3a2119") * (0.8 + 0.4 * t)[..., None], color)
crack = np.abs(X * N - 40 - 3 * np.sin(Y * 23) - 2 * np.sin(Y * 51)) < 0.55
color = np.where((crack & (Y > 0.45) & (Y < 0.86) & ~dark)[..., None], color * 0.55, color)
color = np.where(paint[..., None], np.repeat((0.62 + 0.5 * (t - 0.5))[..., None], 3, 2), color)
flat = few_colors(np.clip(color, 0, 1), 24, 0.03)
png(os.path.join(HERE, "game", "textures", "vase.png"), np.dstack([flat, np.where(paint, 0.4, 1.0)]))
print("VASE painted")
