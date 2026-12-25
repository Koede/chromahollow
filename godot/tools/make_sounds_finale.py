#!/usr/bin/env python3
"""Writes the sounds of the last keeper's fight and the endings into godot/audio/ (mono, 22050 Hz, 16-bit). Run from the repo
root (python3 godot/tools/make_sounds_finale.py), then `godot --headless --import` for the .import files.

  k_wake    the keeper rises: a deep toll over a groan of stone
  k_phase   it takes up the next color: a swelling chord and a glass shimmer
  k_sweep   the glaive swung flat: a long heavy rush of air
  k_slam    the butt brought down: a boom and stone breaking outward
  k_lash    a quick crack of light
  k_sunder  the two-handed blow: a rush, then a split
  k_still   it stands: everything hushes to one low note
  k_leave   a color leaves her: a glass bell (pitched up for each one)
  k_smile   three soft notes as it shuts its eyes
  k_bloom   the color comes back: a great rising major chord
  k_take    she cuts it and keeps the color: a dark struck cluster
  k_fall    it comes apart: shards and a long collapse
  k_drink   all the color running into her: a rising rush of glass, then a deep hit
  end_bloom, end_dawn, end_ash, end_keeper   a short tune under each ending's words
  hall      the hall's own music: a low drone and far bells, eight seconds, loops without a seam
"""
import os
import wave
import numpy as np

RATE = 22050
rng = np.random.default_rng(29)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")


def t_(n):
    return np.arange(int(RATE * n)) / RATE


def noise(n):
    return rng.standard_normal(int(RATE * n))


def lowpass(x, k):
    k = max(1, int(k))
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


def tone(n, f0, f1=None, decay=0.1, harm=(1.0,), attack=0.002):
    t = t_(n)
    f1 = f0 if f1 is None else f1
    ph = 2 * np.pi * np.cumsum(f0 + (f1 - f0) * t / n) / RATE
    y = sum(h * np.sin(ph * (k + 1)) for k, h in enumerate(harm))
    return y * env(n, attack, decay)


def bell(n, f, decay):
    """A struck bell: partials that are not whole multiples."""
    y = sum(g * tone(n, f * r, None, decay / (1 + i * 0.6)) for i, (r, g) in enumerate([(1.0, 1.0), (2.76, 0.45), (5.4, 0.2)]))
    return y


def rush(n, k, peak_at):
    t = t_(n)
    shape = np.where(t < peak_at, (t / peak_at) ** 2, np.exp(-(t - peak_at) / 0.09))
    return lowpass(noise(n), k) * shape


def chord(n, freqs, attack, decay):
    return sum(tone(n, f, None, decay, (1.0, 0.3, 0.1), attack) + 0.6 * tone(n, f * 1.004, None, decay, (1.0,), attack) for f in freqs)


def save(name, x, peak=0.8, fade=0.004):
    x = x / max(1e-9, np.max(np.abs(x))) * peak
    k = int(RATE * fade)
    if k:
        x[:k] *= np.linspace(0, 1, k)
        x[-k:] *= np.linspace(1, 0, k)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print("wrote", name, round(len(x) / RATE, 2), "s")


x = bell(2.2, 98, 1.1) + lowpass(noise(2.2), 40) * env(2.2, 0.3, 0.6) * 2.0
save("k_wake", x, 0.9, 0.02)

x = chord(1.4, [196, 294, 392], 0.35, 0.6)
for i in range(6):
    at(x, bell(0.5, 1200 + 190 * i, 0.15), 0.25 + 0.06 * i, 0.35)
save("k_phase", x, 0.75, 0.01)

save("k_sweep", rush(0.45, 9, 0.16) + tone(0.45, 150, 70, 0.2, attack=0.1) * 0.15, 0.85)

x = tone(0.9, 90, 35, 0.25) * 1.2 + lowpass(noise(0.9), 10) * env(0.9, 0.002, 0.18)
for i in range(18):
    at(x, highpass(noise(0.03), 4) * env(0.03, 0.001, 0.008), rng.uniform(0.03, 0.55), rng.uniform(0.15, 0.5))
save("k_slam", x, 0.95)

x = highpass(noise(0.3), 3) * env(0.3, 0.001, 0.03) + tone(0.3, 2400, 500, 0.07, (1.0, 0.4)) * 0.6
save("k_lash", x, 0.8)

x = rush(0.8, 7, 0.14)
at(x, tone(0.6, 120, 40, 0.18, (1.0, 0.6, 0.3)), 0.14, 1.0)
at(x, highpass(noise(0.2), 3) * env(0.2, 0.001, 0.04), 0.14, 0.8)
save("k_sunder", x, 0.95)

x = tone(3.0, 110, None, 1.3, (1.0, 0.2), 0.4) + bell(3.0, 440, 1.0) * 0.25
save("k_still", x, 0.6, 0.05)

x = bell(1.3, 660, 0.45) + 0.4 * bell(1.3, 990, 0.3)
save("k_leave", x, 0.7)

x = np.zeros(int(RATE * 2.2))
for i, f in enumerate([523, 659, 784]):
    at(x, tone(1.4, f, None, 0.6, (1.0, 0.15), 0.08), 0.35 * i)
save("k_smile", x, 0.55, 0.02)

x = chord(5.0, [130.8, 196, 261.6, 329.6, 392, 523.3], 1.2, 2.2)
for i, f in enumerate([523, 659, 784, 1047, 1319, 1568, 2093]):
    at(x, bell(1.6, f, 0.5), 0.5 + 0.22 * i, 0.5)
save("k_bloom", x, 0.85, 0.05)

x = tone(1.2, 73, None, 0.5, (1.0, 0.7, 0.5, 0.3)) + tone(1.2, 77.8, None, 0.5, (1.0, 0.6)) + highpass(noise(1.2), 5) * env(1.2, 0.001, 0.05)
save("k_take", x, 0.95)

x = lowpass(noise(2.4), 25) * env(2.4, 0.1, 0.8) * 2.5 + tone(2.4, 80, 30, 0.9) * 0.6
for i in range(40):
    at(x, bell(0.25, rng.uniform(900, 3000), 0.05), rng.uniform(0.0, 1.8) ** 1.2 * 0.9, rng.uniform(0.05, 0.3))
save("k_fall", x, 0.9, 0.02)

# (its own random numbers, so that the sounds after it come out as they did)
own = np.random.default_rng(31)
n = 4.0
t = t_(n)
x = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 2.0 * (t / n) ** 2)) / RATE) for f in [110, 165, 220.5]) * np.clip(t / 3.2, 0, 1) ** 2 * (t < 3.3)
for i in range(70):
    s = 3.1 * (i / 70.0) ** 0.7
    at(x, bell(0.4, own.uniform(500, 900) * (1 + s * 0.8), 0.09), s, 0.2 + s * 0.15)
at(x, tone(0.7, 70, 40, 0.3, (1.0, 0.5)), 3.25, 3.0)
save("k_drink", x, 0.85, 0.02)


def tune(name, notes, pad, step, peak=0.7):
    n = step * len(notes) + 2.4
    x = chord(n, pad, 0.8, n * 0.45) * 0.25
    for i, f in enumerate(notes):
        if f:
            at(x, bell(2.0, f, 0.7) + tone(2.0, f, None, 0.6, attack=0.02) * 0.6, i * step)
    save(name, x, peak, 0.05)


tune("end_bloom", [523, 659, 784, 1047, 880, 784, 1047, 1319], [130.8, 196, 329.6], 0.42)
tune("end_dawn", [440, 554, 659, 880, 0, 740, 659], [110, 164.8, 277.2], 0.55, 0.65)
tune("end_ash", [440, 0, 415, 330, 0, 294], [110, 130.8], 0.7, 0.55)
tune("end_keeper", [330, 311, 0, 233, 0, 220], [55, 82.4, 116.5], 0.75, 0.7)

# the hall: a lopsided carnival of the odd kingdom. A whole-tone tune on a sour music box over a bending drone, in seven
# uneven beats. Every held tone turns a whole number of times in the loop and the notes ring round into its start.
LOOP = 8.4
t = t_(LOOP)
x = np.zeros(len(t))


def whole(f):
    return round(f * LOOP) / LOOP


for f, g, swell in [(65.41, 0.55, 1), (92.5, 0.3, 3), (131.0, 0.14, 2)]:
    bend = 0.9 * np.sin(2 * np.pi * swell * t / LOOP)
    x += g * np.sin(2 * np.pi * whole(f) * t + bend * 3.0) * (0.75 + 0.25 * np.cos(2 * np.pi * swell * t / LOOP))


def ring(y, start, g):
    np.add.at(x, (np.arange(len(y)) + int(RATE * start)) % len(x), y * g)


def box(f, n=1.2):
    y = tone(n, f * 1.03, f, 0.35, (1.0, 0.1, 0.35)) + 0.7 * tone(n, f * 1.012, None, 0.3)
    return y * np.clip((n - t_(n)) / 0.2, 0, 1)


beat = LOOP / 14
scale = [523.25, 587.33, 659.26, 739.99, 830.61, 932.33, 1046.5]
for i, k in enumerate([0, 4, 2, 6, 3, None, 5, 1, 4, None, 6, 2, 3, None]):
    if k is not None:
        ring(box(scale[k]), i * beat, 0.3)
for i in range(14):
    if i % 7 in (0, 3, 5):
        ring(tone(0.3, 185, 110, 0.07, (1.0, 0.4)), i * beat, 0.55)
    ring(highpass(noise(0.05), 3) * env(0.05, 0.001, 0.012), i * beat + beat * 0.5, 0.07)
save("hall", x, 0.7, 0.0)
