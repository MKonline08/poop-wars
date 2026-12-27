"""Paints the small pictures of the powers: puffs, stink, rings, water, litter and glitter.

Run with:  blender -b -P tools/make_puffs.py     Writes game/textures/puffs.png, 4 x 2 pictures of 64 pixels.
The colour is only light and shade, the game paints it. The alpha is how thick it is: thin parts vanish first.
"""
import os
import struct
import zlib

import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = 64
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.47
D = np.tile(BAYER, (N // 4, N // 4))
Y, X = (np.mgrid[0:N, 0:N] + 0.5) / N * 2 - 1


def png(path, pixels):
    h, w = pixels.shape[:2]
    raw = (np.clip(pixels, 0, 1) * 255 + 0.5).astype(np.uint8)
    rows = b"".join(b"\0" + r.tobytes() for r in raw)
    chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def steps(v, n=5):
    return np.clip(np.round((v + D * 0.55 / n) * n) / n, 0, 1)


def noise(seed, cells):
    g = np.random.default_rng(seed).random((cells + 1, cells + 1))
    x, y = (X + 1) / 2 * cells, (Y + 1) / 2 * cells
    x0, y0 = np.minimum(x.astype(int), cells - 1), np.minimum(y.astype(int), cells - 1)
    u, v = x - x0, y - y0
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (g[y0, x0] * (1 - u) + g[y0, x0 + 1] * u) * (1 - v) + (g[y0 + 1, x0] * (1 - u) + g[y0 + 1, x0 + 1] * u) * v


def lumps(seed, count):
    """A heap of balls, lit from above."""
    r = np.random.default_rng(seed)
    high, light = np.zeros((N, N)), np.zeros((N, N))
    for i in range(count):
        a, far = i * 2.4 + r.random(), 0.50 * (i / count) ** 0.6
        cx, cy, big = np.cos(a) * far, np.sin(a) * far * 0.9, r.uniform(0.27, 0.46)
        d2 = ((X - cx) ** 2 + (Y - cy) ** 2) / big ** 2
        z = np.sqrt(np.clip(1 - d2, 0, 1)) * big + 0.25 * (1 - far)
        z[d2 > 1] = 0
        lit = 0.66 - 0.34 * (Y - cy) / big - 0.12 * (X - cx) / big
        light = np.where(z > high, lit, light)
        high = np.maximum(high, z)
    thick = np.clip(high * 1.45 + (noise(seed + 5, 9) - 0.5) * 0.5, 0, 1) * (high > 0)
    return light + (noise(seed + 9, 12) - 0.5) * 0.25, thick


def both(light, thick, dark=0.0):
    light = steps(np.clip(light, dark, 1), 5)
    return np.dstack([light, light, light, np.where(thick > 0.06, np.clip(thick, 0.06, 1), 0)])


def dust(seed):
    light, thick = lumps(seed, 11)
    return both(0.52 + light * 0.50, thick, 0.45)


def stink():
    light, thick = lumps(31, 10)
    far, turn = np.hypot(X, Y), np.arctan2(Y, X)
    curl = np.abs(((turn + far * 7.5) / (2 * np.pi)) % 1 - 0.5)
    light = 0.45 + light * 0.5 - 0.30 * (curl < 0.10) * (far < 0.72)
    return both(light, thick * 0.95, 0.25)


def wave():
    far = np.hypot(X, Y) + (noise(3, 10) - 0.5) * 0.07
    band = np.clip(1 - np.abs(far - 0.80) / 0.15, 0, 1)
    return both(0.72 + 0.35 * (far < 0.80), band, 0.6)


def streak():
    wide = 0.62 * np.sqrt(np.clip((Y + 1) / 2, 0, 1)) * np.sqrt(np.clip((1 - Y) * 3.0, 0, 1))
    body = np.clip(1 - np.abs(X) / np.maximum(wide, 1e-3), 0, 1)
    return both(0.62 + 0.55 * (np.abs(X + wide * 0.3) < wide * 0.28), np.clip(body * 2.2, 0, 1), 0.55)


def drops():
    r = np.random.default_rng(8)
    light, thick = np.zeros((N, N)), np.zeros((N, N))
    for _ in range(9):
        cx, cy, big = r.uniform(-0.65, 0.65), r.uniform(-0.65, 0.65), r.uniform(0.10, 0.25)
        d = np.hypot(X - cx, Y - cy) / big
        light = np.where(d < 1, 0.68 + 0.4 * (np.hypot(X - cx + big * 0.3, Y - cy + big * 0.35) < big * 0.35), light)
        thick = np.maximum(thick, np.where(d < 1, r.uniform(0.5, 1), 0))
    return both(light, thick, 0.5)


def litter():
    """A crumpled bit of rubbish."""
    a, b = X * 0.92 + Y * 0.38, Y * 0.92 - X * 0.38
    inside = (np.abs(a) < 0.52 + 0.10 * np.sin(b * 7)) & (np.abs(b) < 0.36 + 0.09 * np.sin(a * 9))
    light = 0.80 - 0.30 * (a + b * 0.7 > 0.12) + 0.18 * (np.abs(a - b * 0.6) < 0.07)
    return both(light, inside * 1.0, 0.4)


def glitter():
    star = np.maximum(1 - np.abs(X) * (1 + 7 * np.abs(Y)) * 1.05 - np.abs(Y) * 0.9, 1 - np.abs(Y) * (1 + 7 * np.abs(X)) * 1.05 - np.abs(X) * 0.9)
    return both(0.75 + 0.4 * (star > 0.45), np.clip(star * 1.6, 0, 1), 0.7)


pictures = [dust(1), dust(4), stink(), wave(), streak(), drops(), litter(), glitter()]
sheet = np.vstack([np.hstack(pictures[:4]), np.hstack(pictures[4:])])
png(os.path.join(HERE, "game", "textures", "puffs.png"), sheet)
back = np.ones_like(sheet[..., :3]) * np.array([0.35, 0.45, 0.6])
show = sheet[..., :3] * np.array([0.95, 0.80, 0.55]) * (sheet[..., 3:] > 0.1) + back * (sheet[..., 3:] <= 0.1)
png(os.path.join(HERE, "previews", "puffs.png"), np.dstack([show, np.ones(show.shape[:2])]).repeat(3, 0).repeat(3, 1))
print("PUFFS", sheet.shape)
