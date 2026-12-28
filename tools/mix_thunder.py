# Thunder, cut from one real recording (CC0, see game/sounds/SOURCES.md).
# python tools/mix_thunder.py <438743.wav, 44100 Hz stereo> <where to write>
import os, sys
import numpy as np
from scipy.io import wavfile
R = 44100
x = wavfile.read(sys.argv[1])[1].astype(float).mean(1) / 32768


def low(a, hz):
    s = np.fft.rfft(a, len(a) + R); f = np.fft.rfftfreq(len(a) + R, 1 / R)
    return np.fft.irfft(s / np.sqrt(1 + (f / hz) ** 4), len(a) + R)[:len(a)]


def cut(name, start, dur, hz, rms):
    a = x[int(start * R):int((start + dur) * R)]
    a = a - a.mean()
    if hz:
        a = low(a, hz)
    loud = np.sqrt(np.convolve(a ** 2, np.ones(441) / 441, "same"))
    first = max(int(np.argmax(loud > loud.max() * 0.15)) - 900, 0)  # it starts right away
    a = a[first:]
    a[:600] *= np.linspace(0, 1, 600)
    n = int(2.5 * R)
    a[-n:] *= np.linspace(1, 0, n) ** 1.5
    a *= rms / np.sqrt((a[:4 * R] ** 2).mean())
    a = np.where(np.abs(a) > 0.55, np.sign(a) * (0.55 + 0.37 * np.tanh((np.abs(a) - 0.55) / 0.37)), a)
    wavfile.write(os.path.join(sys.argv[2], name + ".wav"), R, (a * 32767).astype(np.int16))
    print(name, round(len(a) / R, 1), "s, top", round(float(np.abs(a).max()), 2))


cut("thunder_1", 3.5, 13.0, 0, 0.17)
cut("thunder_2", 37.0, 14.0, 0, 0.17)
cut("thunder_3", 117.5, 15.0, 0, 0.17)
cut("rumble_1", 20.5, 13.5, 260, 0.13)  # far away only the deep part is left
cut("rumble_2", 96.5, 14.0, 220, 0.13)
cut("rumble_3", 71.5, 13.0, 300, 0.13)
