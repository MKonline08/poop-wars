# Cuts, layers and levels the recorded sounds. Every recording is CC0, see game/sounds/SOURCES.md.
# blender -b -P tools/mix_sounds.py -- <folder with the downloads> <folder with the old sounds, for their loudness> <where to write>
import aud, glob, os, sys, wave
import numpy as np

SRC, OLD, OUT = sys.argv[sys.argv.index("--") + 1:][:3]
R = 44100
RNG = np.random.default_rng(7)
cache, used = {}, {}

def load(name):
    if name not in cache:
        hits = glob.glob(os.path.join(glob.escape(SRC), "**", name), recursive=True)
        if not hits:
            raise Exception("no recording " + name)
        if len({os.path.basename(os.path.dirname(h)) for h in hits}) > 1:
            raise Exception("which one? " + str(hits))
        a = np.asarray(aud.Sound.file(sorted(hits)[0]).resample(R, 0).data())
        a = a.mean(1).astype(np.float64)
        cache[name] = a - a.mean()
        used[name] = True
    return cache[name]

def loud(a, ms=50):
    """The loudest 50 ms, in decibels."""
    n = R * ms // 1000
    if len(a) < n:
        a = np.pad(a, (0, n - len(a)))
    p = np.convolve(a ** 2, np.ones(n) / n, "valid")
    return 10 * np.log10(p.max() + 1e-12)

def band(a, lo=0, hi=0):
    """Takes away what lies under lo and over hi (hertz), softly."""
    n = len(a) + R // 4
    s = np.fft.rfft(a, n); f = np.fft.rfftfreq(n, 1 / R)
    if lo: s *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 4)
    if hi: s *= 1 / np.sqrt(1 + (f / hi) ** 4)
    return np.fft.irfft(s, n)[:len(a)]

def cut(name, start=None, dur=0.5, pitch=1.0, lo=0, hi=0, fade=0.35, soft=0.002):
    """A piece of a recording. Without a start it begins right before the first hit."""
    a = load(name)
    if start is None:
        e = np.abs(a); start = max(0, np.argmax(e > e.max() * 0.12) / R - 0.004)
    a = a[int(start * R):int((start + dur * pitch) * R)].copy()
    if pitch != 1.0:
        x = np.arange(0, len(a) - 1, pitch); a = np.interp(x, np.arange(len(a)), a)
    if lo or hi: a = band(a, lo, hi)
    n = max(int(soft * R), 2); a[:n] *= np.linspace(0, 1, n)
    n = max(int(len(a) * fade), 2); a[-n:] *= np.linspace(1, 0, n) ** 1.5
    return a / (np.abs(a).max() + 1e-9)

def mix(*parts):
    """(sound, seconds, how loud) on top of each other."""
    out = np.zeros(max(int(t * R) + len(a) for a, t, g in parts))
    for a, t, g in parts:
        i = int(t * R); out[i:i + len(a)] += a * g
    return out

def old_level(name):
    f = os.path.join(OLD, name + ".wav")
    if not os.path.exists(f): f = os.path.join(OLD, name + "_1.wav")
    w = wave.open(f); a = np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768.0
    return loud(np.repeat(a, R // w.getframerate()))

def save(name, a, more=0.0, level=None):
    """As loud as the sound it replaces, never over the top."""
    a = a * 10 ** (((old_level(name) if level is None else level) + more - loud(a)) / 20)
    top = 0.92
    over = np.abs(a) > top * 0.6  # only the highest peaks are rounded off
    a = np.where(over, np.sign(a) * (top * 0.6 + top * 0.4 * np.tanh((np.abs(a) - top * 0.6) / (top * 0.4))), a)
    w = wave.open(os.path.join(OUT, name + ".wav"), "wb")
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
    w.writeframes((a * 32767).astype(np.int16).tobytes()); w.close()

def many(name, sounds, more=0.0):
    level = old_level(name)
    for i, a in enumerate(sounds):
        save("%s_%d" % (name, i + 1), a, more, level)

def even(a, ms=400):
    """Takes the swells out of a long recording."""
    n = R * ms // 1000
    e = np.sqrt(np.convolve(np.pad(a ** 2, n // 2, "reflect"), np.ones(n) / n, "same")[n // 2:n // 2 + len(a)] + 1e-9)
    return a / (e + np.median(e) * 0.3)

def loop(name, a, x=0.6, more=0.0):
    """The end flows into the beginning."""
    n = int(x * R); k = np.linspace(0, np.pi / 2, n)
    out = a[:-n].copy(); out[:n] = a[:n] * np.sin(k) + a[-n:] * np.cos(k)
    save("loop_" + name, out, more)

def piece(name, start, dur, pitch=1.0, lo=0, hi=0):
    a = load(name)[int(start * R):int((start + dur * pitch) * R)].copy()
    if pitch != 1.0: a = np.interp(np.arange(0, len(a) - 1, pitch), np.arange(len(a)), a)
    if lo or hi: a = band(a, lo, hi)
    a = np.resize(a, int(dur * R)) if len(a) < int(dur * R) and int(dur * R) - len(a) < 9 else a[:int(dur * R)]
    return a / np.abs(a).max()

os.makedirs(OUT, exist_ok=True)
SP = lambda n, **k: cut("water-splash-slime-sfx/splash_%02d.ogg" % n, **k)

# -------------------------------------------------------------------- guns
def shot(file, t, dur, pitch=1.0, hi=9000, lo=45):
    """One real shot: from just before the bang at t."""
    a = load(file); i = int((t - 0.04) * R); near = np.abs(a[i:i + int(0.16 * R)])
    return cut(file, (i + np.argmax(near > near.max() * 0.2)) / R - 0.002, dur, pitch, lo, hi, fade=0.6)

def gun(name, old, shots, water, wet=0.45, more=0.0):
    """A real gun with water on top."""
    level = old_level(old)
    for i, a in enumerate(shots):
        w = SP(water[i % len(water)], dur=0.36, pitch=1.0 + 0.08 * i)
        save("shot_%s_%d" % (name, i + 1), mix((a, 0, 1), (w[:max(len(a), R // 5)], 0.012, wet)), more, level)

gun("pistol", "shot_mid", [shot("A_34P.wav", 1.54, 0.34), shot("A_34P.wav", 6.65, 0.34), shot("X_31P.wav", 1.08, 0.34)], [6, 15, 14], 0.5)
gun("revolver", "shot_heavy", [shot("B_16P.wav", 0.6, 0.6), shot("B_16P.wav", 5.97, 0.6), shot("V_22P.wav", 0.67, 0.6, pitch=0.88)], [8, 13, 6])
gun("uzi", "shot_light", [shot("G_20P.wav", t, 0.2, pitch=1.1) for t in (0.34, 2.25, 5.26)] + [shot("G_31P.wav", 3.5, 0.2, pitch=1.1)], [14, 15, 6], 0.5)
gun("smg", "shot_light", [shot("P_16P.wav", t, 0.24) for t in (0.29, 5.25, 9.04, 13.0)], [15, 6, 14], 0.5, 1.0)
gun("ak", "shot_mid", [shot("C_34P.wav", t, 0.32) for t in (0.74, 5.17, 9.11, 13.56)], [6, 8, 15], 0.4, 1.0)
gun("lmg", "shot_mid", [shot("D_24P.wav", 0.54, 0.28, pitch=0.86), shot("D_24P.wav", 3.91, 0.12, pitch=0.86), shot("D_32P.wav", 0.7, 0.28, pitch=0.86), shot("D_32P.wav", 5.64, 0.28, pitch=0.86)], [8, 13, 6], 0.4, 1.0)
gun("dmr", "shot_heavy", [shot("U_19P.wav", t, 0.6) for t in (2.61, 8.01, 12.78)], [8, 13, 15], 0.35)
gun("shotgun", "shot_big", [mix((shot("N_26P.wav", t, 0.8), 0, 1), (cut("shotguncock_0.wav", 0.05, 0.3), 0.42, 0.10)) for t in (0.78, 4.57, 7.94)], [11, 7, 13], 0.5, -1.0)
gun("sniper", "shot_big", [shot("W_24P.wav", 0.75, 1.1), shot("W_24P.wav", 5.37, 1.1), shot("E_18P.wav", 0.38, 1.1)], [7, 8, 11], 0.3)
gun("rocket", "shot_rocket", [mix((cut("cannon_03.ogg", dur=0.7, pitch=0.8), 0, 1), (cut("1169.wav", 0.12, 0.8, soft=0.03), 0.02, 0.5), (cut("1796.wav", 0.25, 0.5, pitch=0.7), 0, 0.6)),
    mix((cut("cannon_05.ogg", dur=0.7, pitch=0.8), 0, 1), (cut("1169.wav", 1.42, 0.8, soft=0.03), 0.02, 0.5), (cut("1796.wav", 0.25, 0.5, pitch=0.7), 0, 0.6))], [7, 11], 0.5)
for i, (n, t) in enumerate([("0324.wav", 0.9), ("0324.wav", 3.96), ("0325.wav", 1.4), ("0325.wav", 2.81), ("0326.wav", 0.95)]):  # a real water gun
    save("shot_hose_%d" % (i + 1), cut(n, t - 0.02, 0.24, soft=0.01), 0, old_level("shot_hose"))
for i, n in enumerate([7, 11, 4]):
    save("shot_bucket_%d" % (i + 1), mix((SP(n, dur=0.8), 0, 1), (cut("bfh1_hit_07.ogg", dur=0.25), 0, 0.4), (cut("1796.wav", 0.25, 0.3), 0, 0.4)), 4.0, old_level("shot_hose"))

# ------------------------------------------------------------------- water
many("splash", [SP(6, dur=0.36), SP(8, dur=0.36), SP(13, dur=0.36), SP(14, dur=0.3), SP(15, dur=0.36)])
many("wet", [mix((SP(9, dur=0.12), 0, 1), (SP(3, dur=0.2), 0, 0.5)), mix((SP(10, dur=0.12), 0, 1), (SP(12, dur=0.2), 0, 0.5)), mix((cut("bfh1_wood_hit_01.ogg", dur=0.1, hi=900), 0, 0.8), (SP(14, dur=0.2), 0, 0.7))])
many("boom", [mix((cut("cannon_01.ogg", dur=1.2, pitch=0.8), 0, 1), (cut("bang_03.ogg", dur=1.2, pitch=0.7), 0, 0.8), (SP(4, dur=0.8), 0.05, 0.7), (SP(7, dur=1.1), 0.12, 0.5)),
    mix((cut("bang_01.ogg", dur=1.2, pitch=0.7), 0, 1), (cut("cannon_02.ogg", dur=1.4, pitch=0.8), 0, 0.8), (SP(1, dur=0.8), 0.04, 0.6), (SP(11, dur=1.1), 0.1, 0.5))])
many("step_water", [SP(14, dur=0.3), SP(15, dur=0.36), cut("water_splash-05.flac", dur=0.14), SP(2, dur=0.36, pitch=1.15)])
save("gulp", mix((cut("swallow-04.flac", 0.06, 0.26, lo=90), 0, 1), (cut("swallow-01.flac", 0.03, 0.14, lo=90), 0.27, 1)))
# --------------------------------------------------------------- breaking
many("break_stone", [mix((cut("bfh1_rock_breaking_01.ogg", dur=0.8), 0, 1), (cut("bfh1_hit_02.ogg", dur=0.4), 0, 0.6), (cut("bfh1_rock_falling_01.ogg", dur=0.8), 0.12, 0.7)),
    mix((cut("bfh1_rock_breaking_02.ogg", 0.4, 0.45), 0, 1), (cut("bfh1_hit_07.ogg", dur=0.3), 0, 0.6), (cut("bfh1_rock_falling_03.ogg", dur=0.7), 0.1, 0.7)),
    mix((cut("bfh1_hit_06.ogg", dur=0.4), 0, 0.8), (cut("bfh1_rock_breaking_03.ogg", 0.18, 0.28), 0, 1), (cut("bfh1_rock_falling_02.ogg", dur=0.4), 0.1, 0.7), (cut("bfh1_rock_falling_09.ogg", dur=0.6), 0.2, 0.5))])
many("break_wood", [mix((cut("wood_breaking_01.ogg", dur=0.45), 0, 1), (cut("wood_falling_05.ogg", dur=0.6), 0.1, 0.5)), mix((cut("wood_breaking_02.ogg", dur=0.45), 0, 1), (cut("wood_falling_03.ogg", dur=0.4), 0.1, 0.5)),
    mix((cut("bfh1_wood_breaking_03.ogg", dur=0.4), 0, 1), (cut("wood_hit_04.ogg", dur=0.25), 0, 0.6), (cut("bfh1_wood_falling_01.ogg", dur=0.5), 0.1, 0.5))])
many("break_pot", [mix((cut("dishes_01.ogg", dur=0.6), 0, 1), (cut("bfh1_rock_falling_04.ogg", dur=0.25), 0.08, 0.5)), mix((cut("dishes_03.ogg", dur=0.6), 0, 1), (cut("pot_02.ogg", dur=0.3), 0, 0.5)), mix((cut("dishes_02.ogg", dur=0.5), 0, 1), (cut("bfh1_glass_falling_04.ogg", dur=0.4, hi=5000), 0.06, 0.4))])
many("break_soft", [mix((cut("wood_cracking_02.ogg", dur=0.2), 0, 1), (cut("paper_02.ogg", dur=0.5), 0, 0.7)), mix((cut("wood_cracking_03.ogg", dur=0.25), 0, 1), (cut("paper_04.ogg", dur=0.5), 0, 0.8))])
save("tree", mix((cut("wood_cracking_04.ogg", dur=0.2, pitch=0.7), 0, 0.8), (cut("wood_squeak_01.ogg", dur=0.5, pitch=0.55), 0.15, 0.6), (cut("wood_cracking_03.ogg", dur=0.3, pitch=0.7), 0.5, 0.8), (cut("wood_breaking_01.ogg", dur=0.6, pitch=0.7), 0.75, 1),
    (cut("wood_slam_03.ogg", dur=0.5, pitch=0.65), 1.2, 1.2), (cut("paper_02.ogg", dur=0.5), 1.2, 0.5), (cut("wood_falling_05.ogg", dur=0.6), 1.35, 0.5)))
save("vase", mix((cut("dishes_01.ogg", dur=0.7, pitch=0.8), 0, 1), (cut("pot_02.ogg", dur=0.5, pitch=0.8), 0, 0.7), (cut("bfh1_rock_falling_01.ogg", dur=0.7), 0.15, 0.5), (cut("dishes_03.ogg", 0.33, 0.35), 0.35, 0.4)))
# ------------------------------------------------------------------- walking
sand = load("sand_footsteps_0.mp3")
many("step_sand", [cut("sand_footsteps_0.mp3", t - 0.03, 0.24, hi=6000, soft=0.01) for t in (0.88, 1.47, 2.06, 2.67, 3.28)])
many("step_stone", [cut("wood_hit_06.ogg", dur=0.1, hi=2600), cut("bfh1_hit_08.ogg", dur=0.1, hi=2600), cut("bfh1_hit_03.ogg", dur=0.12, hi=2600), cut("hit_02.ogg", dur=0.1, hi=2400)])
save("jump", cut("1795.wav", 0.24, 0.2, soft=0.02))
save("land", mix((cut("bfh1_hit_07.ogg", dur=0.2, hi=700), 0, 0.8), (cut("sand_footsteps_0.mp3", 0.85, 0.24, hi=5000), 0, 0.8)))
# ------------------------------------------------------------------- things
save("pickup", mix((cut("paper_01.ogg", 0.04, 0.2), 0, 0.7), (cut("plop_02.ogg", dur=0.12), 0.05, 0.8)))
save("equip", mix((cut("keys_02.ogg", dur=0.25), 0, 0.6), (cut("100-CC0-SFX_0/tools_02.ogg", dur=0.35), 0.03, 0.8)))
save("chest", mix((cut("lock_open_01.ogg", 0.03, 0.15), 0, 0.5), (cut("wood_squeak_01.ogg", dur=0.4, pitch=0.7), 0.1, 0.7), (cut("wooded_box_open.ogg", dur=0.3), 0.08, 1)))
many("crunch", [mix((cut("1113.wav", 0.59, 0.24), 0, 1), (cut("eat_01.ogg", dur=0.36), 0.28, 0.6)), mix((cut("eat_04.ogg", dur=0.27), 0, 1), (cut("eat_01.ogg", dur=0.36), 0.3, 0.8))])
save("empty", cut("switch_01.ogg", dur=0.12))
save("pump", cut("shotguncock_0.wav", 0.05, 0.3))
save("click", cut("switch_02.ogg", dur=0.07, hi=5000))
# ------------------------------------------------------------------- powers
save("throw", cut("1796.wav", 0.25, 0.28, soft=0.03))
save("bag", mix((cut("metal_falling_02.ogg", dur=0.6), 0, 0.8), (cut("paper_02.ogg", dur=0.5), 0, 0.8), (cut("bfh1_metal_hit_05.ogg", dur=0.3), 0, 0.6)))
save("sand", mix((cut("sand_footsteps_0.mp3", 0.85, 0.3, pitch=0.7), 0, 1), (cut("sand_footsteps_0.mp3", 2.03, 0.4, pitch=0.6), 0.12, 0.9), (cut("1796.wav", 0.2, 0.5, pitch=0.7), 0, 0.6), (cut("sand_footsteps_0.mp3", 3.25, 0.4, pitch=0.7), 0.35, 0.6)))
many("stink", [cut("2364.wav", 0.27, 1.1), cut("burp_02.ogg", dur=0.7), cut("burp_01.ogg", dur=0.45, pitch=0.8)])
save("shimmer", mix((cut("bell_03.ogg", dur=0.9, fade=0.7), 0, 0.7), (cut("bell_01.ogg", dur=0.8, fade=0.7), 0.1, 0.5)))
many("camel", [cut("camel_01.ogg", 0.09, 1.7, fade=0.3, soft=0.03), cut("camel_02.ogg", 0.1, 1.9, fade=0.3, soft=0.03)])
many("goat", [cut("1378.wav", 0.1, 0.56, fade=0.15), cut("1379.wav", 0.1, 0.64, fade=0.15), cut("1381.wav", 0.04, 1.3, fade=0.2), cut("0279.wav", 0.22, 0.65, fade=0.15)])
many("chicken", [cut("0453.wav", 0.03, 0.8, fade=0.15), cut("0453.wav", 1.17, 0.75, fade=0.15), cut("1040.wav", 0.25, 0.9), cut("1039.wav", 1.05, 0.85, fade=0.15)])
many("bird", [cut("1055.wav", 0.57, 0.55, fade=0.2), cut("1055.wav", 1.86, 0.62, fade=0.2), cut("1055.wav", 3.0, 0.5, fade=0.2)])
save("shout", mix((cut("scream_02.ogg", dur=0.8, pitch=0.72), 0, 1), (cut("roar_01.ogg", dur=0.8), 0, 0.6)))
save("grow", mix((cut("wood_squeak_01.ogg", dur=0.3, pitch=0.8), 0, 0.6), (cut("wood_cracking_01.ogg", dur=0.14), 0.05, 0.7), (cut("wood_cracking_03.ogg", dur=0.2), 0.2, 0.8), (cut("wood_cracking_02.ogg", dur=0.2), 0.36, 0.9), (cut("paper_04.ogg", dur=0.5), 0, 0.5)))
save("build", mix((cut("bfh1_rock_falling_01.ogg", dur=0.7), 0, 1), (cut("bfh1_hit_07.ogg", dur=0.3), 0.1, 0.6), (cut("sand_footsteps_0.mp3", 1.44, 0.4, pitch=0.7), 0.1, 0.8), (cut("bfh1_hit_02.ogg", dur=0.3), 0.45, 0.5), (cut("bfh1_rock_falling_03.ogg", dur=0.6), 0.3, 0.7)))
save("magnet", mix((cut("metal_sheet_03.ogg", dur=0.5, pitch=0.7), 0, 0.8), (cut("metal_falling_01.ogg", dur=1.0), 0.15, 0.8), (cut("bfh1_metal_falling_02.ogg", dur=0.6), 0.35, 0.6)))
many("squelch", [cut("slime_05.ogg", dur=0.5), cut("slime_09.ogg", dur=0.5)])
many("cough", [cut("2181.wav", 0.02, 0.75, fade=0.2), cut("cough_01.ogg", dur=0.36), cut("cough_03.ogg", 0.03, 0.7), cut("2188.wav", 0.05, 0.55)])
many("boing", [cut("spring_01.ogg", dur=0.75), cut("spring_02.ogg", dur=0.65)])
many("chute", [mix((cut("1787.wav", 0.28, 0.5), 0, 1), (cut("1796.wav", 0.2, 0.5, pitch=0.6), 0, 0.7), (cut("1788.wav", 0.16, 0.25), 0.4, 0.6))])
# ----------------------------------------------------------------- the match
save("hit", cut("bfh1_hit_05.ogg", dur=0.08))
save("knock", mix((cut("bell_02.ogg", dur=0.5, fade=0.7), 0, 0.7), (cut("bfh1_metal_hit_05.ogg", dur=0.3), 0, 0.8)))
many("hurt", [cut("hurt_03.ogg", dur=0.24), cut("hurt_05.ogg", dur=0.3), cut("grunt_04.ogg", dur=0.34), cut("hurt_01.ogg", dur=0.3)])
save("warn", cut("1048.wav", 0.06, 2.3, pitch=0.8, fade=0.2))
save("comeback", cut("1483.wav", 0.12, 4.0, fade=0.7))
save("win", cut("3263.wav", 0.0, 6.3, fade=0.12))
save("lose", cut("1482.wav", 0.08, 4.0, pitch=0.75, fade=0.7))
save("rise", cut("1169.wav", 0.12, 1.25, fade=0.5, soft=0.1))
many("firework", [mix((cut("fw_04.ogg", dur=1.9, pitch=0.9), 0, 1), (cut("bang_03.ogg", dur=0.9, pitch=0.8), 0, 0.6)), mix((cut("fw_03.ogg", dur=1.2, pitch=0.9), 0, 1), (cut("bang_09.ogg", dur=0.9, pitch=0.8), 0, 0.6)),
    mix((cut("fw_06.ogg", dur=1.2, pitch=0.8), 0, 1), (cut("fw_02.ogg", 0.16, 0.9), 0.15, 0.4)), mix((cut("bang_07.ogg", dur=0.9, pitch=0.8), 0, 1), (cut("fw_01.ogg", dur=1.0), 0.1, 0.6))])
# ------------------------------------------------------------ without an end
one, two = even(piece("Wind.ogg", 0.8, 6.4, pitch=0.6, lo=60)), even(piece("Wind2.ogg", 0.8, 7.2, pitch=0.6, lo=60))[::-1]
k = np.linspace(0, np.pi / 2, R)
loop("wind", np.concatenate([one[:-R], one[-R:] * np.cos(k) + two[:R] * np.sin(k), two[R:]]), 1.5)
loop("storm", even(piece("Wind.ogg", 0.8, 4.0, pitch=0.95, lo=60)) + 0.5 * even(piece("sfx_loops/noise_01.ogg", 0.1, 4.0, pitch=0.9, hi=3500)), 1.0)
loop("plane", even(piece("0724.wav", 2.0, 12.0, pitch=0.75), 900), 2.0)
loop("air", even(piece("Wind.ogg", 0.8, 3.6, pitch=1.2, lo=80)) + 0.35 * even(piece("sfx_loops/noise_02.ogg", 0.0, 3.6, hi=4500)), 1.0)
loop("jet", even(piece("0710.wav", 3.0, 5.0, pitch=1.3)), 0.8)
loop("rain", piece("Rain_OGG/3.ogg", 4.0, 9.0), 1.5)
loop("fire", piece("fire-1.wav", 0.0, 2.85, lo=60), 0.35)
loop("whirl", even(piece("Wind.ogg", 0.8, 3.4, pitch=1.35, lo=80)) + 0.3 * even(piece("sfx_loops/noise_02.ogg", 0.2, 3.4, pitch=1.0, hi=5000)), 0.8)
print("MIXED", len(glob.glob(os.path.join(glob.escape(OUT), "*.wav"))), "sounds from", len(used), "recordings")
open(os.path.join(OUT, "used.txt"), "w").write("\n".join(sorted(used)))
