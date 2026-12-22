#!/usr/bin/env python3
"""Writes the sounds of the leaning mixed colors' worlds and the Violet Hospice into godot/audio/ (mono, 22050 Hz, 16-bit), so
each of their pieces stops borrowing a bell, a tick or a creak. Run from the repo root (python3 godot/tools/make_sounds_mixed.py),
then `godot --headless --import` for the .import files.

  coil      a spring set in the ground: a tight metal wind-up and a latch
  boing     a spring thrown: a rising twang that wobbles
  drip      resin: a thick slow drip that sticks and lets go
  chain     a barge hauled: links dragging, one after another
  lullaby   an indigo cut: three soft falling notes, hushed
  crunch    a rust wall broken: flakes and a dull crack
  applause  magenta's ovation: a crowd of claps that swells and thins
  reed      a comb opening: a row of reeds that buzz in a ripple
  drape     a curtain drawn: a long cloth swish and rings on a rail
  gush      a sluice opened: water, rising and then settling
  clunk     a valve turned: an iron knock and a hollow ring
  drain     a dam let go: a low gurgle that falls away
"""
import os
import wave
import numpy as np

RATE = 22050
rng = np.random.default_rng(11)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")


def t_(n):
    return np.arange(int(RATE * n)) / RATE


def noise(n):
    return rng.standard_normal(int(RATE * n))


def lowpass(x, k):
    k = max(1, int(k))
    if k == 1:
        return x
    c = np.cumsum(np.insert(x, 0, 0.0))
    y = (c[k:] - c[:-k]) / k
    return np.concatenate([np.full(k - 1, y[0]), y])


def highpass(x, k):
    return x - lowpass(x, k)


def env(n, a, d):
    t = t_(n)
    return np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-t / max(d, 1e-4))


def at(x, y, start, gain=1.0):
    i = int(RATE * start)
    m = min(len(y), len(x) - i)
    if m > 0:
        x[i:i + m] += y[:m] * gain
    return x


def tone(n, f0, f1=None, decay=0.1, harm=(1.0,)):
    t = t_(n)
    f1 = f0 if f1 is None else f1
    ph = 2 * np.pi * np.cumsum(f0 + (f1 - f0) * t / n) / RATE
    y = sum(h * np.sin(ph * (k + 1)) for k, h in enumerate(harm))
    return y * env(n, 0.002, decay)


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


# coil: a ratchet of three clicks climbing, then a latch
n = 0.35
x = np.zeros(int(RATE * n))
for i, f in enumerate([900, 1200, 1600]):
    at(x, tone(0.05, f, f * 0.9, 0.012, (1.0, 0.4)), 0.03 + i * 0.05)
at(x, highpass(noise(0.04), 3) * env(0.04, 0.001, 0.01), 0.2, 0.8)
at(x, tone(0.12, 220, 160, 0.04), 0.2, 0.7)
save("coil", x)

# boing: a rising twang with a wobble
n = 0.55
t = t_(n)
wob = 1.0 + 0.06 * np.sin(2 * np.pi * 22 * t) * np.exp(-t / 0.3)
f = (260 + 520 * np.minimum(t / 0.12, 1.0) - 260 * np.clip((t - 0.12) / 0.4, 0, 1)) * wob
ph = 2 * np.pi * np.cumsum(f) / RATE
save("boing", (np.sin(ph) + 0.4 * np.sin(2 * ph)) * env(n, 0.004, 0.2), 0.75)

# drip: a thick drop that sticks, stretches and falls
n = 0.45
t = t_(n)
stretch = np.sin(2 * np.pi * (180 + 500 * np.clip(t / 0.3, 0, 1) ** 2) * t) * np.exp(-t / 0.2) * np.clip(t / 0.05, 0, 1)
plop = at(np.zeros(len(t)), tone(0.12, 520, 180, 0.03), 0.3)
save("drip", stretch * 0.5 + plop + lowpass(noise(n), 12) * env(n, 0.05, 0.12) * 0.15, 0.7)

# chain: links dragged
n = 0.6
x = np.zeros(int(RATE * n))
for i in range(9):
    s = i * 0.058 + rng.uniform(0, 0.015)
    at(x, tone(0.07, rng.uniform(1500, 2600), None, 0.012, (1.0, 0.5, 0.3)), s, rng.uniform(0.4, 1.0))
    at(x, lowpass(noise(0.05), 6) * env(0.05, 0.002, 0.015), s, 0.5)
save("chain", x + lowpass(noise(n), 20) * 0.05, 0.7)

# lullaby: three falling soft notes
n = 0.9
x = np.zeros(int(RATE * n))
for i, f in enumerate([660, 587, 494]):
    at(x, tone(0.45, f, None, 0.18, (1.0, 0.25)), i * 0.22, 0.8 - i * 0.15)
save("lullaby", lowpass(x, 3), 0.55)

# crunch: flakes and a dull crack
n = 0.5
t = t_(n)
x = highpass(noise(n), 4) * env(n, 0.002, 0.07) * 0.6
x += lowpass(noise(n), 14) * env(n, 0.002, 0.09)
for i in range(14):
    at(x, tone(0.02, rng.uniform(300, 900), None, 0.005), rng.uniform(0.02, 0.35), rng.uniform(0.2, 0.6))
save("crunch", x, 0.85)

# applause: claps, many, swelling and thinning
n = 1.1
t = t_(n)
x = np.zeros(len(t))
dens = np.sin(np.pi * np.clip(t / n, 0, 1)) ** 1.5
for i in range(160):
    s = rng.uniform(0.0, n - 0.05)
    if rng.uniform() < dens[int(s * RATE)]:
        at(x, highpass(noise(0.03), 3) * env(0.03, 0.0005, 0.006), s, rng.uniform(0.2, 0.8))
save("applause", x, 0.7)

# reed: a row of buzzes in a ripple
n = 0.7
x = np.zeros(int(RATE * n))
for i in range(7):
    f = 140 + i * 30
    y = tone(0.2, f, None, 0.08, (1.0, 0.8, 0.6, 0.5, 0.4, 0.3))
    at(x, y, 0.04 * i, 0.9 - i * 0.07)
save("reed", x, 0.7)

# drape: cloth swish and rings on the rail
n = 0.9
t = t_(n)
cloth = lowpass(noise(n), 5) * np.sin(np.pi * np.clip(t / 0.7, 0, 1)) ** 2 * (t < 0.7) * 1.0
x = cloth + highpass(noise(n), 8) * 0.1 * (t < 0.7) * np.sin(np.pi * np.clip(t / 0.7, 0, 1))
for i in range(5):
    at(x, tone(0.1, 2200 + i * 150, None, 0.02), 0.05 + i * 0.12, 0.25)
save("drape", x, 0.65)

# gush: water, rising and settling
n = 0.9
t = t_(n)
rise = np.minimum(t / 0.25, 1.0) * np.exp(-np.maximum(t - 0.25, 0) / 0.4)
x = lowpass(noise(n), 4) * rise + highpass(noise(n), 6) * rise * 0.5
x += np.sin(2 * np.pi * (200 + 300 * np.sin(2 * np.pi * 7 * t)) * t) * rise * 0.12
save("gush", x, 0.7)

# clunk: iron knock and hollow ring
n = 0.5
x = tone(0.5, 120, 90, 0.05) + tone(0.5, 310, None, 0.14, (1.0, 0.5)) * 0.5 + highpass(noise(n), 6) * env(n, 0.001, 0.01) * 0.4
save("clunk", x, 0.85)

# drain: a gurgle that falls away
n = 0.9
t = t_(n)
f = 260 * np.exp(-t * 2.2) * (1 + 0.3 * np.sin(2 * np.pi * 11 * t))
x = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t / 0.45) + lowpass(noise(n), 10) * np.exp(-t / 0.3) * 0.5
save("drain", x, 0.7)
