#!/usr/bin/env python3
"""Writes the raven's two sounds into godot/audio/ (mono, 22050 Hz, 16-bit). Run from the repo root
(python3 godot/tools/make_sounds_raven.py), then `godot --headless --import` for the .import files.

  wing   two soft wing beats: filtered air, nothing sharp (it sounds often, so it is quiet and short)
  croak  one low rough croak that sinks (rare: when it has shown her something for a while)
"""
import os
import wave
import numpy as np

RATE = 22050
rng = np.random.default_rng(23)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")


def t_(n):
    return np.arange(int(RATE * n)) / RATE


def lowpass(x, k):
    k = max(1, int(k))
    c = np.cumsum(np.insert(x, 0, 0.0))
    if k <= 1:
        return x
    y = (c[k:] - c[:-k]) / k
    return np.concatenate([np.full(k - 1, y[0]), y])


def save(name, x, peak=0.8):
    x = x / max(1e-9, np.max(np.abs(x))) * peak
    fade = int(RATE * 0.004)
    x[:fade] *= np.linspace(0, 1, fade)
    x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("wrote", name, round(len(x) / RATE, 2), "s")


# wing: two beats of low-passed noise, the second a little softer
n = int(RATE * 0.22)
wing = np.zeros(n)
for start, g in ((0.0, 1.0), (0.09, 0.7)):
    m = int(RATE * 0.08)
    burst = lowpass(rng.standard_normal(m), 9) * np.hanning(m) * g
    s = int(RATE * start)
    wing[s:s + m] += burst[: n - s]
save("wing", wing, 0.5)

# croak: a falling pulse train (the rasp) shaped by a low formant
dur = 0.38
t = t_(dur)
f = 190 - 70 * t / dur
ph = 2 * np.pi * np.cumsum(f) / RATE
buzz = np.sign(np.sin(ph)) * 0.6 + np.sin(ph * 2) * 0.3 + rng.standard_normal(len(t)) * 0.15
croak = lowpass(buzz, 4) * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
save("croak", croak, 0.6)
