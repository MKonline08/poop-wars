# The plane, the jump, the parachute and the winds, from real recordings (all CC0, see game/sounds/SOURCES.md).
# python tools/mix_air.py <folder with the recordings as NUMBER.wav, 44100 Hz stereo> <where to write>
import os, sys
import numpy as np
from scipy.io import wavfile
SRC, OUT = sys.argv[1:3]
R = 44100

def load(n, start, dur, pitch=1.0):
    x = wavfile.read(os.path.join(SRC, "%d.wav" % n))[1].astype(float) / 32768
    x = x[int(start * R):int((start + dur * pitch) * R) + 2]
    if pitch != 1.0:
        t = np.arange(0, int(dur * R)) * pitch
        x = np.stack([np.interp(t, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    x = x[:int(dur * R)]
    return x - x.mean(0)

def band(a, lo=0, hi=0):
    n = len(a) + R // 2
    s = np.fft.rfft(a, n, axis=0); f = np.fft.rfftfreq(n, 1 / R)[:, None]
    if lo: s = s / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4)
    if hi: s = s / np.sqrt(1 + (f / hi) ** 4)
    return np.fft.irfft(s, n, axis=0)[:len(a)]

def even(a, sec, much=1.0):
    """Takes slow swells out of it. much 0.5 keeps half of them."""
    n = int(sec * R) | 1
    p = np.pad((a ** 2).mean(1), n // 2, "reflect")
    c = np.cumsum(np.insert(p, 0, 0.0)); e = np.sqrt((c[n:] - c[:-n]) / n + 1e-9)
    return a / (e ** much)[:, None]

def one(a): return a / np.sqrt((a ** 2).mean())

def loop(a, x):
    n = int(x * R); k = np.linspace(0, np.pi / 2, n)[:, None]
    out = a[:-n].copy(); out[:n] = a[:n] * np.sin(k) + a[-n:] * np.cos(k)
    return out

def fade(a, up, down):
    a = a.copy(); n, m = max(int(up * R), 2), max(int(down * R), 2)
    a[:n] *= np.linspace(0, 1, n)[:, None]; a[-m:] *= np.linspace(1, 0, m)[:, None] ** 1.5
    return a

def save(name, a, rms, mono=False):
    a = one(a) * rms
    top = 0.9; over = np.abs(a) > top * 0.6
    a = np.where(over, np.sign(a) * (top * 0.6 + top * 0.4 * np.tanh((np.abs(a) - top * 0.6) / (top * 0.4))), a)
    if mono: a = a.mean(1)
    wavfile.write(os.path.join(OUT, name + ".wav"), R, (a * 32767).astype(np.int16))

# four big propellers: the C-130 right overhead for the body, the skydiving plane for the air round it, two old engines for the beat
hull = one(even(load(239918, 15.5, 7.0), 1.5))
def long(a, dur, x=1.5):  # lays a piece after itself, turned round every second time, until it is long enough
    out = a; n = int(x * R); k = np.linspace(0, np.pi / 2, n)[:, None]; back = True
    while len(out) < dur * R:
        b = a[::-1] if back else a; back = not back
        out = np.concatenate([out[:-n], out[-n:] * np.cos(k) + b[:n] * np.sin(k), b[n:]])
    return out[:int(dur * R)]
D = 20.0
save("loop_plane", loop(long(hull, D) + 0.55 * one(even(band(load(483072, 17.0, D), 60, 2600), 2.0)) + 0.45 * one(band(load(437803, 20.0, D), 45, 2500)), 2.0), 0.20)
# falling: a low roar that pushes, with the rush of a hurricane over it
save("loop_air", loop(one(even(band(load(146914, 9.0, 16.0, 1.5), 50, 3500), 1.2, 0.8)) + 0.75 * one(even(band(load(438873, 15.0, 16.0, 1.25), 250, 7000), 1.0, 0.8)), 2.0), 0.13)
# the desert: real gusts from the Atacama, and dry sandy air
save("loop_wind", loop(one(even(band(load(146914, 3.0, 40.0), 90, 5000), 3.0, 0.55)) + 0.35 * one(even(band(load(438869, 12.0, 40.0), 200, 6000), 3.0, 0.5)), 4.0), 0.055)
save("loop_storm", loop(one(even(band(load(146914, 14.0, 24.0, 1.15), 55, 5000), 2.0, 0.7)) + 0.8 * one(band(load(438873, 30.0, 24.0), 120, 8000)), 3.0), 0.14)
# the parachute: the strongest snaps of a flag, played lower so it sounds big, and a rush of air that is cut short
flag = wavfile.read(os.path.join(SRC, "187364.wav"))[1].astype(float).mean(1) / 32768
hi = band(np.stack([flag, flag], 1), 300)[:, 0]
n = R // 25; e = np.sqrt((hi[:len(hi) // n * n].reshape(-1, n) ** 2).mean(1))
best = []
for i in np.argsort(-e):
    if all(abs(i - b) > 40 for b in best) and 10 < i < len(e) - 60: best.append(i)
    if len(best) == 6: break
print("snaps at", [round(b / 25, 1) for b in best])
for v in range(3):
    snap = lambda i, p, d: fade(load(187364, best[i] / 25 - 0.05, d, p), 0.01, d * 0.6)
    out = np.zeros((int(1.9 * R), 2))
    for a, t, g in [(fade(band(load(438873, 20.0 + 9 * v, 0.5, 1.3), 200), 0.3, 0.12), 0.0, 0.35), (snap(v, 0.55, 1.2), 0.34, 1.0), (snap(v + 3, 0.7, 0.9), 0.62, 0.55), (snap((v + 1) % 6, 0.9, 0.7), 1.0, 0.35)]:
        i = int(t * R); a = a / np.abs(a).max() * g; out[i:i + len(a)] += a[:len(out) - i]
    save("chute_%d" % (v + 1), band(out, 40), 0.095, True)
# hanging under it: cloth that moves in the wind
save("loop_flap", loop(even(band(load(187364, 8.0, 18.0, 0.7), 70, 3500), 2.0, 0.6), 2.0), 0.07)
# out of the ramp: the air hits him
save("leap", fade(band(load(438873, 40.0, 1.6, 1.2), 120) / 0.1 * np.interp(np.arange(int(1.6 * R)) / R, [0, 0.25, 0.6, 1.6], [0.1, 1, 0.6, 0.0])[:, None], 0.05, 0.6), 0.13)
