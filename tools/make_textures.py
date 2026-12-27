"""Paints every map texture: 64x64 pixels and 16 colours each, like a PlayStation 1 game.
Run:  blender --background --python tools/make_textures.py
Writes game/textures/map.png (all tiles in one strip of rows), map.json (their names) and previews/textures.png."""
import json, os, struct, zlib
import numpy as np

N = 64
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
Y, X = np.mgrid[0:N, 0:N] / N
rng = np.random.default_rng(11)
tiles = {}


def png(path, a):
    a = np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)
    h, w, c = a.shape
    raw = b"".join(b"\0" + a[y].tobytes() for y in range(h))
    part = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6 if c == 4 else 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(raw, 9)) + part(b"IEND", b""))


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def noise(fx, fy=None, seed=0):
    """Smooth noise that repeats at the edges, 0 to 1."""
    fy = fy or fx
    g = np.random.default_rng(seed).random((fy, fx))
    x, y = X * fx, Y * fy
    x0, y0 = x.astype(int), y.astype(int)
    u, v = x - x0, y - y0
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    p = lambda i, j: g[(y0 + j) % fy, (x0 + i) % fx]
    return (p(0, 0) * (1 - u) + p(1, 0) * u) * (1 - v) + (p(0, 1) * (1 - u) + p(1, 1) * u) * v


def cloudy(f=4, seed=0, steps=4):
    a = sum(noise(f * 2 ** i, seed=seed + i) / 2 ** i for i in range(steps))
    return (a - a.min()) / (a.max() - a.min())


def cells(n, seed=0, sx=1.0, sy=1.0):
    """Distance to the nearest and second nearest point, and which point it is."""
    p = np.random.default_rng(seed).random((n, 2))
    d = []
    for q in p:
        dx, dy = np.abs(X - q[0]), np.abs(Y - q[1])
        d.append(np.hypot(np.minimum(dx, 1 - dx) * sx, np.minimum(dy, 1 - dy) * sy))
    d = np.array(d)
    order = np.sort(d, axis=0)
    return order[0], order[1], d.argmin(axis=0)


def ramp(t, *colors):
    """Colours from dark to light."""
    c = np.array([rgb(h) for h in colors])
    t = np.clip(t, 0, 1) * (len(c) - 1)
    i = np.minimum(t.astype(int), len(c) - 2)
    f = (t - i)[..., None]
    return c[i] * (1 - f) + c[i + 1] * f


def mix(a, b, m):
    m = np.clip(m, 0, 1)
    return a * (1 - m[..., None]) + b * m[..., None]


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.47


def few_colors(a, count=16, grain=0.035):
    """Down to 16 colours with a little dithering, like a 4-bit PS1 palette."""
    d = np.tile(BAYER, (N // 4, N // 4))[..., None]
    px = np.clip(a + d * grain, 0, 1).reshape(-1, 3)
    order = px @ [0.3, 0.6, 0.1]
    c = px[np.argsort(order)[np.linspace(0, len(px) - 1, count).astype(int)]].copy()
    for _ in range(14):
        near = ((px[:, None] - c[None]) ** 2).sum(-1).argmin(1)
        for k in range(count):
            if (near == k).any():
                c[k] = px[near == k].mean(0)
    near = ((px[:, None] - c[None]) ** 2).sum(-1).argmin(1)
    return (np.round(c[near] * 31) / 31).reshape(N, N, 3)


def tile(name, color, alpha=None, count=16, grain=0.035):
    a = np.ones((N, N)) if alpha is None else (alpha > 0.5).astype(float)
    if alpha is not None:  # no dark or light edges round cut-out leaves
        inside = color[a > 0].mean(0)
        color = np.where(a[..., None] > 0, color, inside)
    tiles[name] = np.dstack([few_colors(np.clip(color, 0, 1), count, grain), a])


def shift(a, dy, dx=0):
    return np.roll(a, (dy, dx), (0, 1))


def relief(h, power=1.0):
    """Light from the top left on a height map."""
    return np.clip(((h - shift(h, 1)) + (h - shift(h, 0, 1)) * 0.7) * power, -0.5, 0.5)


def bricks(rows, cols, seed, gap=1.2, wob=0.6):
    """Rows of blocks: mortar mask, tone of each block and a bevel."""
    r = np.random.default_rng(seed)
    y = Y * N + (noise(5, seed=seed) - 0.5) * 2 * wob
    x = X * N + (noise(5, seed=seed + 1) - 0.5) * 2 * wob
    high, wide = N / rows, N / cols
    row = (np.floor(y / high) % rows).astype(int)
    off = np.where(row % 2 == 0, 0, 0.5) * wide
    col = (np.floor((x + off) / wide) % cols).astype(int)
    fy, fx = y % high, (x + off) % wide
    edge = np.minimum(np.minimum(fy, high - fy), np.minimum(fx, wide - fx))
    tone = r.random((rows, cols))[row, col]
    bevel = np.where(fy < gap + 1.2, 0.10, 0) + np.where(fx < gap + 1.2, 0.05, 0) - np.where(high - fy < gap + 1.4, 0.14, 0) - np.where(wide - fx < gap + 1.2, 0.07, 0)
    return edge < gap, tone, bevel


# ------------------------------------------------------------------ the ground
wave = np.sin(2 * np.pi * (5 * Y + 1.1 * (noise(3, seed=1) - 0.5) + 0.5 * (noise(6, seed=2) - 0.5)))
t = 0.52 + 0.17 * wave + 0.22 * (cloudy(4, 3) - 0.5) + (rng.random((N, N)) - 0.5) * 0.16
sand = ramp(t, "a07c4e", "bb965f", "cfab74", "dcbd88", "ead2a2")
tile("sand", sand)

d1, d2, who = cells(26, 5)
t = 0.45 + 0.42 * (cloudy(5, 7) - 0.5) + (rng.random((N, N)) - 0.5) * 0.14
dirt = ramp(t, "5f4530", "7b5b3e", "93704d", "a9855d", "bd9a70")
stones = (d1 < 0.018 + 0.010 * (who % 3)) & (who % 2 == 0)
dirt = np.where(shift(stones, 1, 1)[..., None], dirt * 0.62, dirt)
dirt = np.where(stones[..., None], ramp(0.45 + relief(-d1 * 12) + (who % 5) * 0.09, "6e5a47", "8a7259", "a68c6e", "bba283"), dirt)
tile("dirt", dirt)

d1, d2, who = cells(17, 9)
crack = d2 - d1 + (noise(16, seed=4) - 0.5) * 0.03
t = 0.50 + ((who * 7) % 5 - 2) * 0.05 + 0.25 * (cloudy(6, 12) - 0.5) + np.clip(0.09 - d1, -0.1, 0.1) * 0.8
mud = ramp(t, "6b4f39", "85654a", "9c7b5a", "b3926d", "c6a880")
mud = np.where((crack < 0.040)[..., None], mud * 0.80, mud)
mud = np.where((crack < 0.017)[..., None], rgb("3e2c20") + (rng.random((N, N, 1)) - 0.5) * 0.04, mud)
tile("mud", mud)

t = 0.40 + 0.35 * (cloudy(5, 21) - 0.5)
grass = ramp(t, "3f5a2c", "587838", "6f9044", "88a556")
r = np.random.default_rng(3)
for i in range(330):
    x, y, long = r.integers(N), r.integers(N), r.integers(3, 8)
    c = [rgb("4c6a33"), rgb("7f9f4c"), rgb("9ab65e"), rgb("b6c670"), rgb("5f803c")][r.integers(5)]
    lean = r.choice([-1, 0, 0, 1])
    for k in range(long):
        grass[(y - k) % N, (x + lean * k // 3) % N] = c * (0.72 + 0.4 * k / long)
tile("grass", grass)

# ---------------------------------------------------------------------- stone
warp = (noise(4, seed=31) - 0.5) * 0.16 + (noise(9, seed=32) - 0.5) * 0.05
band = Y + warp
layers = 0.5 + 0.20 * np.sin(2 * np.pi * band * 3) + 0.12 * np.sin(2 * np.pi * band * 8 + 1) + 0.07 * np.sin(2 * np.pi * band * 15)
d1, d2, who = cells(6, 33, 1.0, 0.35)
split = d2 - d1
t = layers + 0.25 * (cloudy(6, 34) - 0.5) + ((who * 5) % 4 - 1.5) * 0.05
rock = ramp(t, "5d4030", "80593f", "9f7350", "b98c64", "cfa67c", "dfbf95")
rock = np.where((split < 0.030)[..., None], rock * 0.84, rock)
rock = np.where((split < 0.012)[..., None], rock * 0.60, rock)
rock = np.where((shift(split, 0, 2) < 0.018)[..., None] & (split > 0.045)[..., None], rock * 1.14, rock)
tile("rock", rock)

# cliffs: long flat layers with a few deep cracks
band = Y + (noise(3, seed=35) - 0.5) * 0.07 + (noise(12, 6, 36) - 0.5) * 0.02
step = np.random.default_rng(37).random(16)[(np.floor(band * 16) % 16).astype(int)]
edge = (band * 16) % 1
t = 0.28 + 0.44 * step + 0.30 * (cloudy(5, 38) - 0.5) + 0.10 * (noise(16, 40, 39) - 0.5) - 0.12 * edge
cliff = ramp(t, "6d4833", "8f6245", "ad7c57", "c4966c", "d6ae84", "e3c39b")
cliff = np.where((edge > 0.86)[..., None], cliff * 0.80, cliff)
split = np.abs(X + 0.10 * (noise(5, 7, 40) - 0.5) - 0.30)
split2 = np.abs(X + 0.12 * (noise(5, 6, 44) - 0.5) - 0.78)
crack = np.where(noise(1, 4, 45) > 0.35, split, 1) < 0.014
crack |= np.where(noise(1, 4, 46) > 0.45, split2, 1) < 0.012
cliff = np.where(crack[..., None], cliff * 0.50, cliff)
cliff = np.where((shift(crack, 0, 1) & ~crack)[..., None], cliff * 1.12, cliff)
tile("cliff", cliff)

gap, tone, bevel = bricks(4, 3, 41, 1.3, 1.3)
t = 0.40 + 0.30 * tone + bevel + 0.35 * (cloudy(7, 42) - 0.5)
stone = ramp(t, "5a4a3d", "7b6856", "988470", "b3a088", "cbbba2")
stone = np.where(gap[..., None], ramp(0.3 + 0.3 * noise(16, seed=43), "33271f", "4d3d31"), stone)
tile("stone", stone)

# ---------------------------------------------------------------------- walls
gap, tone, bevel = bricks(8, 4, 51, 0.9, 0.7)
t = 0.42 + 0.26 * tone + bevel * 0.8 + 0.25 * (cloudy(8, 52) - 0.5)
brick = ramp(t, "6b3f2a", "8b5539", "a66b48", "bd8259", "cf9a70")
brick = np.where(gap[..., None], ramp(0.5 + 0.4 * (noise(16, seed=53) - 0.5), "5a3a29", "80583f"), brick)

stain = cloudy(4, 61)
t = 0.62 + 0.34 * (stain - 0.5) + (rng.random((N, N)) - 0.5) * 0.07
plaster = ramp(t, "9c8763", "b9a37c", "cdb992", "dbcaa6", "e6d8b8")
chip = cloudy(5, 63)
hole = chip > 0.93
rim = (chip > 0.88) & ~hole
plaster = np.where(rim[..., None], plaster * np.where(shift(hole, -2)[..., None], 1.06, 0.84), plaster)
plaster = np.where(hole[..., None], brick * 0.92, plaster)
r = np.random.default_rng(6)
for i in range(1):  # a thin crack
    x, y = r.integers(N), r.integers(N)
    for k in range(r.integers(12, 26)):
        plaster[y % N, x % N] *= 0.80
        y += 1
        x += r.choice([-1, 0, 0, 1])
tile("plaster", plaster)

daub_t = 0.5 + 0.4 * (cloudy(5, 71) - 0.5) + (rng.random((N, N)) - 0.5) * 0.08
daub = ramp(daub_t, "85523a", "a26a4a", "b87f5b", "ca9671")
bare = cloudy(4, 73)
clay = np.where((bare > 0.52)[..., None], brick, daub)
clay = np.where(((bare > 0.47) & (bare <= 0.52))[..., None], daub * 0.78, clay)
tile("clay", clay)


def low(wall, paint, seed):
    """The bottom half of a wall: an old painted band, dirt and splashes near the ground."""
    top = 0.26 + 0.02 * (noise(8, 1, seed) - 0.5)
    worn = cloudy(6, seed + 1)
    a = wall.copy()
    p = rgb(paint) * (0.80 + 0.36 * cloudy(5, seed + 3))[..., None]
    a = np.where(((Y > top) & (worn < 0.74))[..., None], p, a)
    a = np.where((np.abs(Y - top - 0.012) < 0.012)[..., None], a * 0.74, a)
    grime = np.clip((Y - 0.62 + 0.30 * (noise(9, 3, seed + 5) - 0.5)) / 0.38, 0, 1)
    return mix(a, np.broadcast_to(rgb("6e5138"), a.shape), grime * 0.75)


tile("plaster_low", low(plaster, "4f9a98", 81))
tile("plaster_low2", low(plaster, "c98a3f", 84))
tile("clay_low", low(clay, "e0d2b2", 87))

# ----------------------------------------------------------------------- wood
def planks(count, seed, *colors):
    r = np.random.default_rng(seed)
    wide = N / count
    who = np.floor(X * N / wide).astype(int)
    fx = X * N % wide
    grain = np.zeros((N, N))
    for i in range(count):
        g = noise(count * 5, 3, seed + i) * 0.6 + noise(32, 2, seed + 20 + i) * 0.4
        grain = np.where(who == i, shift(g, int(r.integers(N))), grain)
    t = 0.18 + 0.62 * grain + (r.random(count)[who] - 0.5) * 0.26
    a = ramp(t, *colors)
    a = np.where((fx < 1)[..., None], a * 0.38, a)
    a = np.where(((fx >= 1) & (fx < 2))[..., None], a * 1.16, a)
    for i in range(count):  # nails, and the end of a plank
        end = int(r.integers(6, N - 6))
        x0 = int(i * wide)
        a[end, x0:x0 + int(wide)] *= 0.42
        a[(end + 1) % N, x0 + 1:x0 + int(wide)] *= 1.12
        for dy in (-3, 4):
            for dx in (int(wide * 0.3), int(wide * 0.7)):
                a[(end + dy) % N, x0 + dx] = rgb("2c211a")
    return a


WOOD = ("3e2918", "5c3e25", "7a5535", "966d46", "b08659")
wood = planks(4, 91, *WOOD)
tile("wood", wood)

crate = planks(5, 95, "4a3118", "7a5330", "9c7043", "ba8d59", "cfa56f")
for (m, l) in (((Y < 0.14) | (Y > 0.86), "y"), ((X < 0.14) | (X > 0.86), "x")):
    g = noise(3, 24, 96) if l == "y" else noise(24, 3, 97)
    crate = np.where(m[..., None], ramp(0.35 + 0.6 * g, "5c3d20", "8a6038", "ad7f4e", "c89c66"), crate)
slant = np.abs((X - Y)) < 0.075
crate = np.where((slant & (X > 0.14) & (X < 0.86) & (Y > 0.14) & (Y < 0.86))[..., None], ramp(0.35 + 0.5 * noise(20, seed=98), "5c3d20", "8a6038", "b08250"), crate)
for a0 in (0.14, 0.86):
    for line in (np.abs(X - a0) < 0.010, np.abs(Y - a0) < 0.010):
        crate = np.where(line[..., None], crate * 0.45, crate)
edge = np.minimum(np.minimum(X, 1 - X - 1 / N), np.minimum(Y, 1 - Y - 1 / N)) < 0.02
crate = np.where(edge[..., None], crate * 0.62, crate)
for cx in (0.07, 0.92):
    for cy in (0.07, 0.92):
        crate = np.where((np.hypot(X - cx, Y - cy) < 0.022)[..., None], rgb("2b2420"), crate)
tile("crate", crate)

METAL = ("37332f", "5b554e", "7f776b", "a59b89")


def bands(a, marks):
    for m in marks:
        a = np.where(shift(m, 1)[..., None] & ~m[..., None], a * 0.5, a)
        a = np.where(m[..., None], ramp(0.45 + 0.5 * (noise(12, seed=101) - 0.5) + relief(m.astype(float), 0.4), *METAL), a)
    return a


CHEST = ("3d2110", "63371b", "844c27", "a2643a")
front = shift(planks(4, 111, *CHEST).transpose(1, 0, 2), 0)
frame = (Y < 0.08) | (Y > 0.92) | (X < 0.06) | (X > 0.94)
front = bands(front, [frame, (np.abs(X - 0.25) < 0.045) | (np.abs(X - 0.75) < 0.045)])
for cx in (0.25, 0.75, 0.03, 0.97):
    for cy in (0.15, 0.5, 0.85):
        front = np.where((np.hypot(X - cx, Y - cy) < 0.02)[..., None], rgb("c9bd9f"), front)
tile("chest", front)
lock = np.broadcast_to(rgb("c9a24a"), (N, N, 3)) * (0.75 + 0.5 * (1 - Y))[..., None]
lock = np.where((np.hypot(X - 0.5, Y - 0.45) < 0.13)[..., None] | ((np.abs(X - 0.5) < 0.06) & (Y > 0.45) & (Y < 0.78))[..., None], rgb("2a2016"), lock)
lock = np.where((np.minimum(np.minimum(X, 1 - X), np.minimum(Y, 1 - Y)) < 0.08)[..., None], lock * 0.6, lock)
tile("lock", lock)

drawer = shift(planks(3, 115, "4a2f1a", "6f4a2a", "91653c", "ae8252").transpose(1, 0, 2), 0)
inner = np.minimum(np.minimum(X, 1 - X), np.minimum(Y, 1 - Y) )
drawer = np.where((inner < 0.05)[..., None], drawer * 0.55, drawer)
drawer = np.where(((inner > 0.12) & (inner < 0.16))[..., None], drawer * 0.6, drawer)
knob = (np.abs(X - 0.5) < 0.16) & (np.abs(Y - 0.5) < 0.07)
drawer = np.where(shift(knob, 3)[..., None], drawer * 0.55, drawer)
drawer = np.where(knob[..., None], ramp(1.1 - Y * 1.1, "5b4a2c", "a98a4d", "e0c784"), drawer)
tile("drawer", drawer)

shutter = planks(1, 118, "24504f", "3a7170", "549190", "77adab")
slat = (Y * N % 7)
shutter = np.where((slat < 1.5)[..., None], shutter * 0.5, shutter)
shutter = np.where(((slat >= 1.5) & (slat < 3))[..., None], shutter * 1.2, shutter)
frame = (X < 0.12) | (X > 0.88) | (Y < 0.09) | (Y > 0.91) | (np.abs(Y - 0.5) < 0.045)
shutter = np.where(frame[..., None], ramp(0.35 + 0.6 * noise(10, seed=119), "2c5b5a", "447f7d", "66a09e"), shutter)
shutter = np.where((cloudy(7, 120) > 0.80)[..., None], wood * 1.15, shutter)
tile("shutter", shutter)

poles = X * N % 8
t = 0.95 - np.abs(poles - 3.4) / 4.4 + 0.3 * (noise(8, 5, 125) - 0.5) + 0.12 * (np.random.default_rng(1).random(8)[(X * 8).astype(int)] - 0.5)
roof = ramp(t, "1f150d", "4c3620", "6f5232", "8d6d45", "a88657")
tile("poles", roof)

# ---------------------------------------------------------------------- trees
rows = Y * 7
f = rows % 1
zig = np.abs((X * 5 + 0.5 * (np.floor(rows) % 2)) % 1 - 0.5)
t = 0.30 + 0.62 * f - 0.35 * zig + 0.25 * (noise(16, seed=131) - 0.5)
bark = ramp(t, "3b2819", "5e432b", "80603f", "a07e56", "bd9b6f")
bark = np.where((f > 0.90 - 0.25 * zig)[..., None], rgb("2f1f13"), bark)
tile("palm_bark", bark)

ridge = np.abs(((X + 0.035 * (noise(4, 5, 135) - 0.5)) * 8) % 1 - 0.5) * 2
t = 0.85 - ridge * 0.75 + 0.35 * (noise(14, 6, 136) - 0.5)
tile("bark", ramp(t, "2a1c14", "46321f", "654a32", "836447", "9d7d5b"))


def leaves(count, seed, where, size, *colors):
    """Lots of small leaves with their own light, only where the shape says so."""
    r = np.random.default_rng(seed)
    col, a = np.zeros((N, N, 3)), np.zeros((N, N))
    c = [rgb(h) for h in colors]
    spots = []
    while len(spots) < count:
        x, y = r.random(2)
        if where(x, y):
            spots.append((x, y))
    spots.sort(key=lambda p: -p[1] + r.random() * 0.25)  # lower and darker ones first
    for x, y in spots:
        ang = r.random() * np.pi
        light = np.clip(1.05 - y * 1.05 + (r.random() - 0.5) * 0.7, 0, 0.999)
        dx, dy = (X - x) * N, (Y - y) * N
        u, v = dx * np.cos(ang) + dy * np.sin(ang), -dx * np.sin(ang) + dy * np.cos(ang)
        s = size * (0.7 + 0.6 * r.random())
        m = (np.abs(u) / s + np.abs(v) / (s * 0.45)) < 1
        base = c[int(light * len(c))]
        col[m] = base * 0.9
        col[m & (v < 0)] = np.minimum(base * 1.14, 1)
        a[m] = 1
    return col, a


GREEN = ("24361a", "36502a", "4b6a31", "64843c", "82a04c", "a3b963")
c, a = leaves(420, 141, lambda x, y: 0.10 < y < 0.80 and abs(x - 0.5) < 0.46 * (1 - ((y - 0.42) / 0.40) ** 2 * 0.85) ** 0.5 and (y < 0.62 or (x * 7) % 1 < 0.6), 3.4, *GREEN)
tile("acacia_side", c, a)
c, a = leaves(620, 142, lambda x, y: np.hypot(x - 0.5, y - 0.5) < 0.40 + 0.07 * np.sin(np.arctan2(y - 0.5, x - 0.5) * 7), 3.3, *GREEN[1:])
tile("acacia_top", c, a)
c, a = leaves(420, 143, lambda x, y: y > 0.12 and abs(x - 0.5) < 0.46 * np.sin(np.pi * min(0.5, (y - 0.05) * 0.75)), 3.6, *GREEN)
tile("bush", c, a)
c, a = leaves(170, 144, lambda x, y: y > 0.25 and abs(x - 0.5) < 0.44 * np.sin(np.pi * min(0.5, (y - 0.15) * 0.8)), 2.4, "5a4a2c", "7c6a3e", "9b874f", "b8a566", "8e9a52")
r = np.random.default_rng(9)
for i in range(26):  # dry twigs
    x, y, dx = 0.5 + (r.random() - 0.5) * 0.2, 0.99, (r.random() - 0.5) * 1.1
    for k in range(int(r.integers(26, 52))):
        px, py = int(x * N), int(y * N)
        if 0 <= px < N and 0 <= py < N and not a[py, px]:
            c[py, px], a[py, px] = rgb("6a5236") * (0.8 + 0.4 * r.random()), 1
        x, y = x + dx / N, y - 0.95 / N
tile("dry_bush", c, a)

# palm frond: the stem goes up the middle, leaflets hang off both sides
c, a = np.zeros((N, N, 3)), np.zeros((N, N))
r = np.random.default_rng(15)
for side in (-1, 1):
    for i in range(17):
        y = 0.97 - i / 17 * 0.93
        reach = 0.47 * np.sin(np.pi * min(1, 0.16 + (0.97 - y) * 0.98)) ** 0.6
        tone = [rgb(h) for h in ("36532a", "4a6d31", "63873b", "7fa04a", "9cb65c")][int(r.integers(1, 5))]
        for k in range(int(reach * N)):
            px, py = int(N / 2 + side * k), int(y * N - k * 0.52 + (k / 16) ** 2)
            for w in range(2 if k < reach * N * 0.75 else 1):
                if 0 <= px < N and 0 <= py + w < N:
                    c[py + w, px], a[py + w, px] = tone * (1.08 if w == 0 else 0.74), 1
for y in range(2, N):
    c[y, N // 2 - 1:N // 2 + 1], a[y, N // 2 - 1:N // 2 + 1] = rgb("b3ad62") * (0.8 + 0.2 * (y % 3 == 0)), 1
tile("frond", c, a)


def blades(count, seed, tall, spread, *colors):
    r = np.random.default_rng(seed)
    c, a = np.zeros((N, N, 3)), np.zeros((N, N))
    for i in range(count):
        x0 = 0.5 + (r.random() - 0.5) * 0.62
        h = tall * (0.45 + 0.55 * r.random())
        lean = (x0 - 0.5) * spread + (r.random() - 0.5) * 0.25
        tone = rgb(colors[int(r.integers(len(colors)))])
        for k in range(int(h * N)):
            f = k / (h * N)
            x = (x0 + lean * f * f) * N
            for w in range(3 if f < 0.35 else 2 if f < 0.75 else 1):
                px, py = int(x + w), N - 1 - k
                if 0 <= px < N:
                    c[py, px], a[py, px] = tone * (0.55 + 0.6 * f) * (1.1 if w == 0 else 0.86), 1
    return c, a


tile("tuft", *blades(34, 151, 0.80, 1.1, "4c6d30", "67893d", "86a34c", "a5b95f"))
tile("dry_tuft", *blades(30, 152, 0.74, 1.3, "97803f", "b59b57", "cdb572", "a48f52"))
c, a = blades(17, 153, 0.98, 0.35, "4a6a35", "5f8040", "7b984c")
r = np.random.default_rng(4)
for i in range(5):  # cattails
    x, y = int((0.2 + 0.15 * i) * N), int(r.integers(4, 22))
    c[y:y + 11, x:x + 3], a[y:y + 11, x:x + 3] = rgb("6b4326"), 1
    c[y:y + 11, x] = rgb("8c5d38")
    c[y + 11:, x + 1], a[y + 11:, x + 1] = rgb("6d8543"), 1
tile("reeds", c, a)

# ------------------------------------------------------------- straw and cloth
f = (Y * 4 + 0.10 * noise(16, 1, 161)) % 1
strand = noise(32, 8, 162) * 0.6 + noise(64, 4, 163) * 0.4
t = 0.22 + 0.62 * strand + 0.24 * (1 - f) - 0.1
straw = ramp(t, "5a4320", "84683a", "a98a4f", "c7a968", "dfc78a")
straw = np.where((f > 0.90)[..., None], straw * 0.52, straw)
tile("straw", straw)

weave = ((X * N // 2 + Y * N // 2) % 2) * 0.16
mat = ramp(0.45 + weave + 0.35 * (cloudy(6, 171) - 0.5), "7d6034", "a4824c", "c4a56a", "dcc48d")
for y0, tone in ((0.16, "8e3327"), (0.24, "2e2320"), (0.66, "8e3327"), (0.74, "2e2320")):
    mat = np.where((np.abs(Y - y0) < 0.028)[..., None], rgb(tone) * (0.85 + weave * 1.8)[..., None], mat)
zig = np.abs((X * 4) % 1 - 0.5) * 2
mat = np.where((np.abs(Y - 0.45 - (zig - 0.5) * 0.16) < 0.035)[..., None], rgb("a5442f") * (0.85 + weave * 1.8)[..., None], mat)
tile("mat", mat)


def rug(ground, second, light, dark, seed):
    thread = 0.86 + 0.22 * ((Y * N) % 2 >= 1) + 0.12 * (noise(20, seed=seed) - 0.5)
    inner = np.minimum(np.minimum(X, 1 - X), np.minimum(Y, 1 - Y))
    a = np.broadcast_to(rgb(ground), (N, N, 3)).copy()
    dia = np.abs((X * 3) % 1 - 0.5) + np.abs((Y * 3) % 1 - 0.5)
    a[dia < 0.40] = rgb(second)
    a[dia < 0.26] = rgb(light)
    a[dia < 0.13] = rgb(dark)
    a[inner < 0.17] = rgb(dark)
    tri = np.abs(((X + Y) * 8) % 1 - 0.5) * 2
    a[(inner < 0.15) & (inner > 0.07) & (tri > 0.45)] = rgb(light)
    a[inner < 0.055] = rgb(second)
    a[(X < 0.025) | (X > 0.975)] = rgb(light)
    return a * thread[..., None]


tile("rug_red", rug("8c2f28", "c0853a", "e4d3a6", "2e2230", 181))
tile("rug_blue", rug("2f5f74", "c78a45", "ead9ae", "232a3a", 182))


def stripes(one, two, seed):
    fold = 0.88 + 0.20 * noise(9, 2, seed)
    s = (X * 4 % 1) < 0.5
    a = np.where(s[..., None], rgb(one), rgb(two)) * fold[..., None]
    line = np.abs((X * 4 % 0.5) - 0.02) < 0.03
    a = np.where(line[..., None], a * 0.8, a)
    a *= (0.93 + 0.10 * ((Y * N) % 2 >= 1))[..., None]
    return mix(a, np.broadcast_to(rgb("7d6547"), a.shape), np.clip(cloudy(5, seed + 2) - 0.62, 0, 1) * 1.5)


tile("awning_red", stripes("a8483a", "e6d6b4", 191))
tile("awning_teal", stripes("3f8583", "e6d6b4", 192))
tile("blanket", stripes("96403a", "b8694a", 193))
tile("linen", ramp(0.6 + 0.35 * (cloudy(4, 195) - 0.5) + 0.05 * ((X * N + Y * N) % 2 >= 1), "a8987c", "cabc9e", "e4d9c0", "f4ecd9"))

# ----------------------------------------------------------------- everything else
gap, tone, bevel = bricks(4, 4, 201, 0.8, 1.0)
t = 0.40 + 0.22 * tone + bevel * 0.5 + 0.35 * (cloudy(6, 202) - 0.5)
floor = ramp(t, "5a4230", "775840", "917053", "a98868")
tile("floor", np.where(gap[..., None], floor * 0.6, floor))

t = 0.55 + 0.30 * np.cos((X - 0.3) * 2 * np.pi) + 0.25 * (cloudy(6, 211) - 0.5)
pot = ramp(t, "6d3a22", "934f2e", "b56a40", "d08a5a")
for y0, y1, tone in ((0.24, 0.29, "ead8b0"), (0.50, 0.55, "ead8b0"), (0.0, 0.07, "4b2817")):
    pot = np.where(((Y >= y0) & (Y < y1))[..., None], rgb(tone) * (0.75 + 0.35 * t)[..., None], pot)
zig = np.abs((X * 8) % 1 - 0.5) * 2
pot = np.where((np.abs(Y - 0.40 - (zig - 0.5) * 0.09) < 0.02)[..., None], rgb("3a231c"), pot)
tile("pot", pot)

wave = np.sin(2 * np.pi * (3 * Y + 1.4 * noise(4, seed=221) + X)) * 0.5 + np.sin(2 * np.pi * (5 * Y - 1.2 * noise(5, seed=222) - 2 * X)) * 0.5
t = 0.42 + 0.22 * wave + 0.2 * (cloudy(5, 223) - 0.5)
sea = ramp(t, "2b5f6b", "3b7c84", "559a9c", "7bb8b4")
tile("water", np.where((wave > 0.80)[..., None], rgb("cfe9e0"), sea))

f = np.clip(1 - np.abs(X - 0.5 - 0.09 * np.sin(Y * 9)) / (0.42 * np.clip(Y, 0.02, 1) ** 0.75 * (1.02 - 0.25 * Y)) + 0.45 * (noise(9, 5, 231) - 0.5), 0, 1)
tile("flame", ramp(f * 1.1, "8f2412", "d4491a", "f08a24", "fbc84a", "fff0b0"), (f > 0.10) & (Y > 0.03))

plain = 0.5 + 0.16 * (cloudy(6, 241) - 0.5) + (np.random.default_rng(2).random((N, N)) - 0.5) * 0.06
tile("plain", np.dstack([plain] * 3))
fur = 0.5 + 0.22 * (noise(28, 7, 251) - 0.5) + 0.14 * (cloudy(4, 252) - 0.5)
tile("fur", np.dstack([fur] * 3))
fold = cloudy(4, 261)
bag = 0.46 + relief(fold, 2.6) * 0.9 + np.where(relief(fold, 6) > 0.46, 0.14, 0)
tile("bag", np.dstack([bag] * 3))

# ------------------------------------------------ the bigger buildings (tools/make_buildings.py)
own = lambda seed: (np.random.default_rng(seed).random((N, N)) - 0.5)

# coral stone: pale rough lumps set in lime
d1, d2, who = cells(26, 301, 1.0, 1.5)
gap = d2 - d1 + (noise(16, seed=302) - 0.5) * 0.02
t = 0.52 + ((who * 7) % 6 - 2.5) * 0.07 + 0.30 * (cloudy(8, 303) - 0.5) + relief(np.clip(gap, 0, 0.06) * 9) * 0.7
coral = ramp(t, "7d6a55", "a28d72", "c2ae8f", "d8c7a8", "ebdec2")
coral = np.where((gap < 0.030)[..., None], ramp(0.5 + 0.8 * own(304), "7f6c52", "99866a"), coral)
coral = np.where((shift(gap, 1, 1) < 0.030)[..., None] & (gap >= 0.030)[..., None], coral * 1.10, coral)
pits = (np.random.default_rng(305).random((N, N)) > 0.965) & (gap > 0.05)
coral = np.where(pits[..., None], coral * 0.62, coral)
tile("coral", coral)

# whitewash with grey streaks where the rain ran down
streak = noise(18, 2, 311) * 0.6 + noise(40, 3, 312) * 0.4
t = 0.80 + 0.26 * (cloudy(4, 313) - 0.5) - 1.5 * np.clip(streak - 0.58, 0, 1) - 0.30 * np.clip(cloudy(5, 316) - 0.6, 0, 1) + own(314) * 0.05
lime = ramp(t, "998c76", "c3b69c", "dfd5bd", "efe8d5", "f7f2e4")
flake = cloudy(6, 315)
lime = np.where((flake > 0.93)[..., None], coral * 0.94, lime)
lime = np.where(((flake > 0.89) & (flake <= 0.93))[..., None], lime * 0.88, lime)
tile("lime", lime)

t = 0.55 + 0.34 * (cloudy(4, 321) - 0.5) + own(322) * 0.10 - 0.25 * np.clip(noise(12, 2, 323) - 0.66, 0, 1)
cement = ramp(t, "7c7263", "9c9180", "b8ad99", "cdc3ae")
for y0 in (0.0, 0.5):  # courses of blocks show through
    cement = np.where((np.abs(Y - y0 - 0.008) < 0.009)[..., None], cement * 0.82, cement)
for (x0, a0, b0) in ((0.25, 0.0, 0.5), (0.75, 0.0, 0.5), (0.0, 0.5, 1.0), (0.5, 0.5, 1.0)):
    cement = np.where(((np.abs(X - x0 - 0.008) < 0.009) & (Y >= a0) & (Y < b0))[..., None], cement * 0.84, cement)
tile("cement", cement)
tile("cement_low", low(cement, "5f93b0", 325))

# corrugated roof sheets
wave = np.sin(X * 2 * np.pi * 8)
t = 0.55 + 0.30 * wave + 0.16 * (cloudy(4, 331) - 0.5)
tin = ramp(t, "4f5354", "7d8382", "a3a8a2", "c9cbc0")
rust = cloudy(4, 333) + 0.12 * noise(24, 3, 334)
tin = np.where((rust > 0.80)[..., None], ramp(t + 0.15 * own(335), "53362a", "7d5138", "a07052", "b58c6c"), tin)
tin = np.where(((rust > 0.72) & (rust <= 0.80))[..., None], tin * np.array([0.94, 0.80, 0.66]), tin)
seam = (np.abs(Y - 0.5) < 0.012)
tin = np.where(seam[..., None], tin * 0.55, tin)
tin = np.where(shift(seam, 2)[..., None], tin * 1.14, tin)
tile("tin", tin)

# a carved band: little arches with diamonds in between
u = (X * 4) % 1 - 0.5
arch = np.where(Y > 0.46, np.abs(u) < 0.30, np.hypot(u * 1.0, (Y - 0.46) * 2.6) < 0.30)
gem = (np.abs(((X * 4 + 0.5) % 1) - 0.5) + np.abs(Y - 0.22) * 2.6) < 0.17
line = (np.abs(Y - 0.06) < 0.025) | (np.abs(Y - 0.93) < 0.03)
carve = np.where(arch, 0.0, 0.55) - np.where(gem, 0.32, 0) + np.where(line, -0.30, 0)
t = 0.62 + relief(carve, 0.9) + 0.22 * (cloudy(5, 341) - 0.5) - np.where(arch, 0.24, 0) - np.where(gem | line, 0.14, 0)
tile("frieze", ramp(t, "6f614c", "a39378", "cdbfa1", "e6dcc4", "f6f0df"))

# a carved double door with brass studs
door = planks(2, 351, "17333f", "23505c", "33707a", "4c8f93")
box = np.maximum(np.abs((X * 2 % 1) - 0.5) * 2.0, np.abs((Y * 3 % 1) - 0.5) * 2.0)
door = np.where(((box > 0.60) & (box < 0.70))[..., None], door * 0.55, door)
door = np.where(((box > 0.70) & (box < 0.78))[..., None], door * 1.28, door)
star = (np.abs((X * 2 % 1) - 0.5) + np.abs((Y * 3 % 1) - 0.5)) < 0.20
door = np.where(star[..., None], ramp(0.6 + 0.5 * own(352), "8a5a2c", "c08a44"), door)
door = np.where((np.abs(X - 0.5) < 0.014)[..., None], door * 0.30, door)
for cx in (0.06, 0.44, 0.56, 0.94):
    for cy in (0.03, 0.34, 0.66, 0.97):
        door = np.where((np.hypot(X - cx, Y - cy) < 0.022)[..., None], rgb("e0bf6a"), door)
tile("carved", door)

# letters painted by hand, 5 pixels wide and 7 high
FONT = {"A": "0e11111f111111", "B": "1e11111e11111e", "C": "0f10101010100f", "D": "1e11111111111e", "E": "1f10101e10101f", "G": "0f10101311110f", "H": "1111111f111111",
        "I": "1f04040404041f", "K": "11121418141211", "L": "1010101010101f", "O": "0e11111111110e", "Q": "0e11111115120d", "S": "0f10100e01011e", "U": "1111111111110e",
        "X": "11110a040a1111", "Y": "11110a04040404", "1": "040c040404040e", "2": "0e11010204081f", "3": "1e01010e01011e", "+": "0004041f040400", "=": "00001f001f0000", " ": "00000000000000"}


def write(a, text, x, y, color, big=1):
    for ch in text:
        rows = FONT[ch]
        for j in range(7):
            bits = int(rows[j * 2:j * 2 + 2], 16)
            for i in range(5):
                if bits >> (4 - i) & 1:
                    a[y + j * big:y + (j + 1) * big, x + i * big:x + (i + 1) * big] = color
        x += 6 * big
    return a


# four signs of 64 x 16 pixels: fuel, school, market, water
signs = np.zeros((N, N, 3))
for i, (text, ground, ink) in enumerate((("SHIDAAL", "b8452f", "f2e6c6"), ("DUGSI", "e9dfc4", "2f6a92"), ("SUUQ", "d9a441", "4a2314"), ("BIYO", "3f7f95", "f2ecd8"))):
    part = np.broadcast_to(rgb(ground), (16, N, 3)) * (0.82 + 0.30 * cloudy(6, 361 + i)[:16])[..., None]
    part[[0, 15]] *= 0.55
    part[:, [0, 63]] *= 0.55
    part[2, 2:62] = part[13, 2:62] = rgb(ink) * 0.92
    part = write(part.copy(), text, (N - 6 * len(text) + 1) // 2, 4, rgb(ink))
    part = np.where((cloudy(7, 371 + i)[:16] > 0.86)[..., None], rgb("8d7354"), part)
    signs[i * 16:i * 16 + 16] = part
tile("signs", signs)

# the blackboard of the school
board = ramp(0.42 + 0.5 * (cloudy(3, 381) - 0.5) + own(382) * 0.05, "22302a", "31443b", "44594e", "5c7064")
chalk = rgb("e8ead9")
board = write(board, "A B C D", 11, 10, chalk)
board = write(board, "1+1=2", 7, 24, rgb("f0dc9a"))
board = write(board, "2+1=3", 7, 36, chalk)
for (cx, cy) in ((50, 27),):  # somebody drew a goat
    for (x, y, w, h) in ((cx - 7, cy, 11, 5), (cx + 3, cy - 4, 5, 4), (cx - 6, cy + 5, 1, 5), (cx - 3, cy + 5, 1, 5), (cx + 1, cy + 5, 1, 5), (cx + 3, cy + 5, 1, 5), (cx + 4, cy - 7, 1, 3), (cx + 6, cy - 7, 1, 3)):
        board[y:y + h, x:x + w] = rgb("cfe3e0")
edge = np.minimum(np.minimum(X, 1 - X - 1 / N), np.minimum(Y, 1 - Y - 1 / N)) < 0.05
board = np.where(edge[..., None], ramp(0.4 + 0.5 * noise(20, seed=383), "4a2f1a", "7d5630", "a87c48"), board)
tile("board", board)

# old car paint, painted metal plates with rivets, and a tyre
t = 0.62 + 0.30 * (cloudy(3, 391) - 0.5) + own(392) * 0.04
rust = cloudy(7, 397) * 0.75 + 0.25 * noise(18, 5, 395) + 0.10 * (Y - 0.5)
paint_ = ramp(t, "9a9078", "c2b89c", "ddd4b9", "ece5cd")
paint_ = np.where((rust > 0.76)[..., None], ramp(0.5 + 0.6 * (cloudy(8, 394) - 0.5), "4b2413", "7d3f20", "a9602f"), paint_)
paint_ = np.where(((rust > 0.70) & (rust <= 0.76))[..., None], paint_ * np.array([0.86, 0.72, 0.56]), paint_)
tile("truck", paint_)

t = 0.52 + 0.30 * (cloudy(4, 401) - 0.5) + own(402) * 0.04
tank = ramp(t, "2f5a5c", "45797a", "679a97", "8fbab2")
run = noise(14, 2, 403) * 0.55 + noise(30, 4, 404) * 0.45
tank = np.where((run + 0.25 * (Y % 0.5) > 0.70)[..., None], ramp(0.45 + 0.7 * (cloudy(8, 405) - 0.5), "5a2c17", "8a4a27", "b06d3c"), tank)
for line in ((np.abs(Y % 0.5 - 0.02) < 0.012), (np.abs(X % 0.5 - 0.02) < 0.012)):
    tank = np.where(line[..., None], tank * 0.60, tank)
    tank = np.where(shift(line, 1, 1)[..., None] & ~line[..., None], tank * 1.16, tank)
rivet = (np.hypot((X * 8 % 1) - 0.5, (Y % 0.5 - 0.075) * 8) < 0.20) | (np.hypot((X % 0.5 - 0.075) * 8, (Y * 8 % 1) - 0.5) < 0.20)
tank = np.where(rivet[..., None], tank * 1.32, tank)
tank = np.where(shift(rivet, 1)[..., None] & ~rivet[..., None], tank * 0.68, tank)
tile("tank", tank)

tread = np.abs(((X * 8 + np.abs(Y - 0.5) * 3) % 1) - 0.5)
t = 0.36 + 0.30 * (tread > 0.17) + 0.22 * (cloudy(6, 411) - 0.5) - 0.22 * (np.abs(Y - 0.5) > 0.44)
tile("tyre", ramp(t, "171514", "2c2927", "443f3a", "6b6257"))

# a painted boat, from the rail at the top to the tarred bottom
hull = planks(7, 421, *WOOD).transpose(1, 0, 2)
for y0, y1, c in ((0.0, 0.14, "ece2c6"), (0.14, 0.28, "b8452f"), (0.28, 0.43, "3c8a93"), (0.43, 0.50, "ece2c6")):
    m = (Y >= y0) & (Y < y1) & (cloudy(7, 422) < 0.80)
    hull = np.where(m[..., None], rgb(c) * (0.72 + 0.45 * noise(6, 20, 423))[..., None], hull)
hull = np.where((Y > 0.80)[..., None], hull * 0.45, hull)
hull = np.where((np.abs(Y * 7 % 1) < 0.12)[..., None], hull * 0.62, hull)
tile("hull", hull)

# grain sacks, and a tray of fruit from above
t = 0.55 + 0.34 * (cloudy(3, 441) - 0.5) + 0.12 * (((X * 32).astype(int) + (Y * 32).astype(int)) % 2 - 0.5) + relief(cloudy(3, 442), 1.6)
sack = ramp(t, "6b4f30", "957347", "b8945f", "d3b27c")
sack = np.where(((np.abs(X - 0.30) < 0.035) | (np.abs(X - 0.70) < 0.035))[..., None], sack * np.array([0.72, 0.42, 0.34]), sack)
sack = np.where((np.abs(Y - 0.04) < 0.02)[..., None], sack * 0.55, sack)
tile("sack", sack)

d1, d2, who = cells(46, 451)
t = 0.98 - d1 * 6.2 + 0.1 * own(452)
fruit = np.zeros((N, N, 3))
for k, c in enumerate((("5c1712", "a8321f", "de6a3c"), ("7a4a10", "d08a24", "f3c457"), ("3c5218", "76923a", "b5c765"), ("6e2410", "c25a24", "ef9a4e"))):
    fruit = np.where(((who % 4) == k)[..., None], ramp(t, *c), fruit)
fruit = np.where((d2 - d1 < 0.012)[..., None], fruit * 0.45, fruit)
tile("fruit", fruit)

names = list(tiles)
wide = 8
high = -(-len(names) // wide)
sheet = np.zeros((high * N, wide * N, 4))
for i, n in enumerate(names):
    y, x = i // wide * N, i % wide * N
    sheet[y:y + N, x:x + N] = tiles[n]
png(os.path.join(HERE, "game", "textures", "map.png"), sheet)
json.dump(names, open(os.path.join(HERE, "game", "textures", "map.json"), "w"))
back = np.where(((np.mgrid[0:high * N, 0:wide * N].sum(0) // 8) % 2)[..., None], 0.45, 0.55)
show = sheet[..., :3] * sheet[..., 3:] + back * (1 - sheet[..., 3:])
png(os.path.join(HERE, "previews", "textures.png"), show.repeat(3, 0).repeat(3, 1))

# the sky: a band of pixel clouds all the way round, 512 x 96
W, H = 512, 96
def wrap(fx, fy, seed):
    g = np.random.default_rng(seed).random((fy + 1, fx))
    yy, xx = np.mgrid[0:H, 0:W]
    x, y = xx / W * fx, yy / H * fy
    x0, y0 = x.astype(int), y.astype(int)
    u, v = x - x0, y - y0
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (g[y0, x0 % fx] * (1 - u) + g[y0, (x0 + 1) % fx] * u) * (1 - v) + (g[y0 + 1, x0 % fx] * (1 - u) + g[y0 + 1, (x0 + 1) % fx] * u) * v
puff = wrap(14, 5, 1) * 0.55 + wrap(34, 12, 2) * 0.28 + wrap(80, 26, 3) * 0.17
yy = np.mgrid[0:H, 0:W][0] / H
cover = np.clip((puff - 0.50 - 0.16 * np.abs(yy - 0.58)) * 7, 0, 1)
light = np.clip(0.55 + (puff - np.roll(puff, -5, 0)) * 5, 0, 1)
d = np.tile(BAYER, (H // 4, W // 4))
cover = np.where(cover > 0.12, np.clip(np.round((cover + d * 0.22) * 5) / 5, 0, 1), 0)
light = np.clip(np.round((light + d * 0.22) * 5) / 5, 0, 1)
png(os.path.join(HERE, "game", "textures", "clouds.png"), np.dstack([light, light, light, cover]))

# soft noise without seams: big shapes in red, small ones in green. The moving clouds and their shadows come from it
def smooth(size, low, seed):
    f = np.fft.fftfreq(size) * size
    r = np.hypot(*np.meshgrid(f, f))
    grain = np.fft.fft2(np.random.default_rng(seed).normal(size=(size, size)))
    n = np.fft.ifft2(np.where(r >= low, grain / np.maximum(r, 1) ** 1.9, 0)).real
    return np.argsort(np.argsort(n.ravel())).reshape(size, size) / (size * size - 1)  # every grey equally often
drift = np.dstack([smooth(256, 2, 11), smooth(256, 7, 12), np.zeros((256, 256)), np.ones((256, 256))])
png(os.path.join(HERE, "game", "textures", "drift.png"), drift)
print("TEXTURES", len(names), sheet.shape)
