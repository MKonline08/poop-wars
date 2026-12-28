# Adds the tiles of the town to game/textures/map.png: python tools/make_town_tiles.py   (needs ffmpeg)
import json, subprocess, os
import numpy as np
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "textures")
W, H = 512, 512
NEW = ["asphalt", "paving", "brick", "poster", "rollup"]
names = [n for n in json.load(open(os.path.join(T, "map.json"))) if n not in NEW]
assert len(names) + len(NEW) <= 64
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(T, "map.png"), "-f", "rawvideo", "-pix_fmt", "rgba", "-"], capture_output=True, check=True).stdout
old = np.frombuffer(raw, np.uint8).reshape(-1, W, 4)
sheet = np.zeros((H, W, 4), np.uint8); sheet[:old.shape[0]] = old[:H]
r = np.random.default_rng(5)

def noise(cells, seed):  # soft and it repeats at the edges
    g = np.random.default_rng(seed).random((cells, cells))
    t = np.arange(64) / 64 * cells; i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f); j = (i + 1) % cells
    a = g[i][:, i] * (1 - f)[None] + g[i][:, j] * f[None]; b = g[j][:, i] * (1 - f)[None] + g[j][:, j] * f[None]
    return a * (1 - f)[:, None] + b * f[:, None]

def flat(c): return np.tile(np.array(c, float)[None, None], (64, 64, 1))
def grime(a, seed, much=0.35): return a * (1 - much * np.clip(noise(4, seed) * 0.6 + noise(9, seed + 1) * 0.4 - 0.35, 0, 1) * 1.8)[..., None]

def asphalt():
    a = flat([92, 88, 86]) + (r.random((64, 64, 1)) - 0.5) * 26
    a[r.random((64, 64)) < 0.03] += 34
    a = grime(a, 1, 0.5)
    for s in range(3):  # cracks
        x, y = r.integers(0, 64, 2).astype(float); d = r.random() * 6.28
        for k in range(46):
            a[int(y) % 64, int(x) % 64] = [44, 40, 40]
            if k % 9 == 0: d += r.normal() * 0.9
            x += np.cos(d + r.normal() * 0.3); y += np.sin(d + r.normal() * 0.3)
    return a

def paving():
    a = flat([158, 149, 136]) + (r.random((64, 64, 1)) - 0.5) * 14
    for y in range(4):
        for x in range(4):
            a[y * 16:y * 16 + 16, x * 16:x * 16 + 16] *= 0.86 + r.random() * 0.2
            a[y * 16 + 15, x * 16:x * 16 + 16] *= 0.55; a[y * 16:y * 16 + 16, x * 16 + 15] *= 0.55
            a[y * 16, x * 16:x * 16 + 15] *= 1.12
    a = grime(a, 5, 0.55)
    for k in range(7):  # old gum
        y, x = r.integers(1, 62, 2); a[y:y + 2, x:x + 2] *= 0.6
    return a

def brick():
    a = flat([176, 160, 142]) * (0.8 + 0.2 * r.random((64, 64, 1)))
    for row in range(8):
        off = 8 if row % 2 else 0
        for c in range(4):
            tone = np.array([150, 78, 58]) * (0.78 + 0.42 * r.random()) + r.random(3) * 10
            for yy in range(row * 8, row * 8 + 7):
                for xx in range(c * 16 + off, c * 16 + off + 15):
                    a[yy, xx % 64] = tone * (0.9 + 0.2 * r.random()) * (1.13 if yy == row * 8 else 0.82 if yy == row * 8 + 6 else 1)
    return grime(a, 9, 0.35)

def poster():
    a = grime(flat([188, 176, 156]), 13, 0.4)
    def paper(x, y, w, h, c, d):
        a[y:y + h, x:x + w] = np.array(c, float) * (0.9 + 0.12 * r.random((h, w, 1)))
        a[y:y + h, x + w - 1] *= 0.7; a[y + h - 1, x:x + w] *= 0.7
        for k in range(3): a[y + h - 6 + k * 2, x + 3:x + w - 3 - k * 2] = d
    paper(3, 5, 26, 38, [214, 74, 52], [250, 230, 190]); paper(33, 2, 27, 30, [240, 196, 70], [70, 40, 30]); paper(35, 35, 24, 26, [70, 130, 160], [235, 235, 220]); paper(6, 46, 22, 15, [230, 224, 206], [80, 70, 60])
    # a pile on the red one, a skull-like face on the yellow one, a drop on the blue one
    for k, (w) in enumerate([3, 5, 8, 10, 13, 16, 18]):
        yy = 11 + k * 3; a[yy:yy + 3, 16 - w // 2:16 + (w + 1) // 2] = [92, 52, 28] if k % 2 else [118, 70, 38]
    for x in (12, 18): a[22:25, x:x + 3] = [250, 250, 240]; a[23, x + 1] = [20, 20, 20]
    yy, xx = np.mgrid[0:64, 0:64]
    a[((xx - 46) ** 2 + (yy - 13) ** 2) < 64] = [60, 36, 28]
    for x in (42, 48): a[10:14, x:x + 3] = [240, 196, 70]
    a[17:19, 42:51:2] = [240, 196, 70]
    a[(np.abs(xx - 47) < (yy - 38) * 0.45) & (yy < 50) & (yy > 37)] = [235, 245, 250]
    for k in range(9):  # torn off
        x, y = r.integers(0, 58, 2); w, h = r.integers(2, 7, 2); a[y:y + h, x:x + w] = a[1, 1]
    return a

def rollup():
    a = flat([140, 146, 146])
    for y in range(64): a[y] *= [1.18, 1.05, 0.95, 0.85, 0.74, 0.55, 0.9, 1.0][y % 8]
    a = grime(a, 21, 0.4)
    rust = np.clip(noise(6, 30) * 0.6 + noise(13, 31) * 0.4 - 0.55, 0, 1)[..., None] * 3.2
    a = a * (1 - np.clip(rust, 0, 0.9)) + np.array([128, 70, 40]) * np.clip(rust, 0, 0.9)
    a[:, :2] *= 0.6; a[:, 62:] *= 0.6
    return a

for n in NEW:
    i = len(names); names.append(n)
    a = np.clip(globals()[n](), 0, 255) // 8 * 8 + 3
    sheet[i // 8 * 64:i // 8 * 64 + 64, i % 8 * 64:i % 8 * 64 + 64] = np.dstack([a, np.full((64, 64), 255.0)]).astype(np.uint8)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", "%dx%d" % (W, H), "-i", "-", os.path.join(T, "map.png")], input=sheet.tobytes(), check=True)
json.dump(names, open(os.path.join(T, "map.json"), "w"))
print(len(names), "tiles")
