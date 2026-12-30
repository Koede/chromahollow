#!/usr/bin/env python3
"""Writes the sounds of moving and fighting into godot/audio/ (mono, 44100 Hz, 16-bit): run from the repo root
(python3 godot/tools/make_sounds_feel.py), then `godot --headless --import` for the .import files.

These are the sounds heard most, so each has a few takes (name.wav, name_2.wav, ...) that main.gd plays in turn,
and no blow sounds the same twice in a row. They replace the ones of the same names in docs/studio/tools/sounds.js.

  hit     her cut landing: a bright snap, a bite of noise and a short low punch
  heavy   the axe landing: the same, lower and longer, with a crack and a sub drop
  kill    a foe going down: a heavy blow and something coming apart after it
  parry   steel turning steel: a sharp strike and a ring that shimmers
  hurt    a blow taken: a dull crunch and a falling note
  swing   the blade through air, sweeping up and past
  dodge   the roll: cloth and air, then a soft touch of the ground
  jump    a push off the ground
  flip    the second jump: air turning over twice
  land    feet and weight
  step    one footfall on packed earth
"""
import os
import wave
import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(23)


def t_(sec):
    return np.arange(int(RATE * sec)) / RATE


def noise(sec):
    return rng.standard_normal(int(RATE * sec))


def band(x, lo, hi):
    """Keeps lo..hi Hz, with soft edges."""
    n = len(x) * 2
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    g = 1.0 / (1.0 + (f / hi) ** 4) * (1.0 - 1.0 / (1.0 + (f / lo) ** 4))
    return np.fft.irfft(np.fft.rfft(x, n) * g, n)[:len(x)]


def sweep(sec, centre, width=1.0):
    """Noise through a band that moves: centre(u) in Hz over u = 0..1, `width` octaves to each side."""
    size, hop = 1024, 256
    n = int(RATE * sec)
    x = rng.standard_normal(n + size * 2)
    y = np.zeros_like(x)
    win = np.hanning(size)
    f = np.fft.rfftfreq(size, 1.0 / RATE)
    for i in range(0, len(x) - size, hop):
        u = min(1.0, max(0.0, (i - size / 2) / n))
        octaves = np.log2(np.maximum(f, 1.0) / centre(u))
        y[i:i + size] += np.fft.irfft(np.fft.rfft(x[i:i + size] * win) * np.exp(-(octaves / width) ** 2), size)
    return y[size // 2:size // 2 + n]


def env(sec, attack, decay):
    t = t_(sec)
    return np.minimum(t / attack, 1.0) * np.exp(-t / decay)


def hump(sec, peak):
    """Rises to its height at `peak` (0..1) and falls away: the shape of something passing."""
    u = t_(sec) / sec
    return np.sin(np.pi * np.where(u < peak, 0.5 * u / peak, 0.5 + 0.5 * (u - peak) / (1.0 - peak))) ** 2


def drop(sec, f0, f1, fall, decay):
    """A sine falling from f0 to f1 Hz: the weight under a blow."""
    t = t_(sec)
    f = f1 + (f0 - f1) * np.exp(-t / fall)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * env(sec, 0.001, decay)


def partials(sec, parts, shimmer=0.0):
    t = t_(sec)
    x = np.zeros_like(t)
    for hz, amp, decay in parts:
        x += amp * np.sin(2 * np.pi * hz * t + rng.uniform(0, 6.3)) * np.exp(-t / decay)
        if shimmer:
            x += amp * 0.6 * np.sin(2 * np.pi * (hz + shimmer) * t) * np.exp(-t / decay)
    return x * np.minimum(t / 0.0005, 1.0)


def mix(sec, *layers):
    """Each layer is (sound, gain) or (sound, gain, start in seconds)."""
    x = np.zeros(int(RATE * sec))
    for layer in layers:
        y, gain = layer[0], layer[1]
        i = int(RATE * (layer[2] if len(layer) > 2 else 0.0))
        m = min(len(y), len(x) - i)
        x[i:i + m] += y[:m] / max(1e-9, np.max(np.abs(y))) * gain
    return x


def save(name, x, peak, drive=0.0):
    x = x / max(1e-9, np.max(np.abs(x)))
    if drive:
        x = np.tanh(x * drive) / np.tanh(drive)   # squashed a little: louder and thicker without a higher peak
    x = x * peak
    a, b = int(RATE * 0.0005), int(RATE * 0.006)
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print("wrote", name, round(len(x) / RATE, 2), "s")


def takes(name, count, make, peak, drive=0.0):
    for k in range(count):
        # each take sits a little apart from the others
        save(name if k == 0 else "%s_%d" % (name, k + 1), make(1.0 + (k - (count - 1) / 2.0) * 0.07), peak, drive)


takes("hit", 3, lambda v: mix(0.18,
    (band(noise(0.012), 2500, 9000) * env(0.012, 0.0005, 0.004), 0.8),
    (band(noise(0.09), 700 * v, 3800 * v) * env(0.09, 0.001, 0.022), 0.9, 0.003),
    (drop(0.18, 260 * v, 75 * v, 0.022, 0.045), 1.0)), 0.7, 2.2)

takes("heavy", 3, lambda v: mix(0.45,
    (band(noise(0.015), 1800, 8000) * env(0.015, 0.0005, 0.005), 0.8),
    (band(noise(0.25), 200 * v, 2200 * v) * env(0.25, 0.001, 0.06), 0.9, 0.004),
    (drop(0.45, 180 * v, 42 * v, 0.045, 0.13), 1.2),
    (partials(0.3, [(410 * v, 1.0, 0.05), (655 * v, 0.6, 0.04)]), 0.25)), 0.9, 2.6)

takes("kill", 2, lambda v: mix(0.6,
    (drop(0.4, 220 * v, 38, 0.05, 0.11), 1.0),
    (band(noise(0.05), 1500, 7000) * env(0.05, 0.0005, 0.012), 0.7),
    (band(noise(0.45), 120, 1300 * v) * env(0.45, 0.012, 0.13), 0.7, 0.04),
    (sweep(0.4, lambda u: 2600 * v * 0.2 ** u, 0.7) * env(0.4, 0.02, 0.11), 0.45, 0.08)), 0.85, 2.0)

takes("parry", 2, lambda v: mix(0.8,
    (band(noise(0.01), 3000, 12000) * env(0.01, 0.0003, 0.003), 0.9),
    (partials(0.8, [(1568 * v, 1.0, 0.22), (2349 * v, 0.7, 0.17), (3729 * v, 0.5, 0.11), (5587 * v, 0.28, 0.07),
                    (7902 * v, 0.15, 0.04)], 7.0), 1.0),
    (drop(0.12, 320, 110, 0.015, 0.03), 0.55)), 0.75, 1.4)

takes("hurt", 2, lambda v: mix(0.4,
    (band(noise(0.14), 150, 1700 * v) * env(0.14, 0.001, 0.035) * (0.6 + 0.4 * np.sin(2 * np.pi * 90 * t_(0.14))), 0.9),
    (drop(0.4, 150 * v, 45, 0.06, 0.11), 1.1),
    (partials(0.3, [(233 * v, 1.0, 0.09), (247 * v, 0.9, 0.09)]), 0.4, 0.02)), 0.8, 2.4)

takes("swing", 3, lambda v: mix(0.19,
    (sweep(0.19, lambda u: 700 * v * 5.0 ** np.sin(np.pi * min(1.0, u * 0.85)), 0.55) * hump(0.19, 0.42), 1.0),
    (sweep(0.19, lambda u: 3500 * v + 2500 * u, 0.4) * hump(0.19, 0.5), 0.3)), 0.5)

takes("dodge", 2, lambda v: mix(0.3,
    (sweep(0.26, lambda u: 1400 * v * (1.0 - 0.7 * u), 0.9) * hump(0.26, 0.3), 1.0),
    (band(noise(0.26), 2500, 6000) * hump(0.26, 0.45) * (0.5 + 0.5 * np.sin(2 * np.pi * 27 * t_(0.26))), 0.22),
    (band(noise(0.06), 60, 500) * env(0.06, 0.002, 0.014), 0.45, 0.2)), 0.5)

takes("jump", 2, lambda v: mix(0.14,
    (band(noise(0.05), 100, 900 * v) * env(0.05, 0.001, 0.012), 0.8),
    (sweep(0.13, lambda u: 500 * v * 4.0 ** u, 0.7) * hump(0.13, 0.35), 0.8, 0.008)), 0.34)

takes("flip", 2, lambda v: mix(0.26,
    (sweep(0.26, lambda u: 900 * v * (1.0 + u) * 1.9 ** np.sin(4 * np.pi * u), 0.55)
        * hump(0.26, 0.4) * (0.55 + 0.45 * np.abs(np.sin(2 * np.pi * t_(0.26) / 0.26))), 1.0),
    (partials(0.2, [(880 * v, 1.0, 0.05), (1320 * v, 0.5, 0.04)]), 0.14)), 0.42)

takes("land", 2, lambda v: mix(0.16,
    (band(noise(0.1), 80, 750 * v) * env(0.1, 0.001, 0.022), 0.9),
    (drop(0.16, 130 * v, 55, 0.025, 0.04), 1.0),
    (band(noise(0.08), 1800, 5000) * env(0.08, 0.004, 0.016), 0.16, 0.012)), 0.5, 1.4)

takes("step", 4, lambda v: mix(0.07,
    (band(noise(0.045), 120, 800 * v ** 3) * env(0.045, 0.001, 0.009), 1.0),
    (band(noise(0.04), 1600 * v, 4200 * v) * env(0.04, 0.003, 0.007), 0.22, 0.012),
    (drop(0.05, 120 * v, 70, 0.012, 0.012), 0.5)), 0.19)
