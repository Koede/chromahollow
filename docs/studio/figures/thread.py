"""Her scarf, for the game to hang on what scarf.gd simulates: a strip of knitting eight times as long as it is wide, which
repeats along its length, and under it the fringe at its end. python3 thread.py"""
import os
import numpy as np
from PIL import Image
import clay
from game import ART
from geom import unit, V, smooth
from looks import blur, down

S = 27                                     # samples to a game pixel; the sheet has nine
W, H = 32, 8                               # game pixels
y, x = np.mgrid[0:H * S, 0:W * S].astype(np.float32); u, v = (x + .5) / S, (y + .5) / S - H / 2
fib = clay.fibers((H * S, W * S), S / 1.6, 90)
rows, cols = 24, 5                         # stitches to a repeat, ribs across
half = 3.35 + .10 * np.sin(u / W * rows * 2 * np.pi)
a = (v / half * .5 + .5) * cols; e = np.abs(a % 1 - .5) * 2; q = (u / W * rows + e * .62) % 1
h = np.sqrt(np.clip(1 - ((q - .5) / .52) ** 2, 0, 1)) * np.sqrt(np.clip(1 - ((e - .55) / .62) ** 2, 0, 1))
roll = np.sqrt(np.clip(1 - (v / half) ** 4, 0, 1))
gy, gx = np.gradient(h * 1.1 + roll * 1.7 + fib * .18); n = unit(np.stack([-gx * S * .55, -gy * S * .55, np.ones_like(h)], -1))
d = np.clip((n * unit(V(.12, -.70, .70))).sum(-1) + .22, 0, 1.2)
c = (.50 + .46 * d) * (.80 + .20 * h) * (1 + .22 * fib)
al = np.clip((half - np.abs(v) + fib * .5) * 3.2 + .5, 0, 1)
strip = np.stack([c, al])
f = np.zeros((H * S, W * S), np.float32); g = np.zeros_like(f); r = np.random.RandomState(3)      # the fringe: seven strands, each a little its own length
for i in range(7):
    y0 = (i - 3) * .93; l = 5.2 + r.rand() * 2.2; b = (r.rand() - .5) * 1.2
    w = .50 * (1 - .35 * u / 8); m = y0 + b * smooth(u / 8) + .12 * np.sin(u * 3 + i)
    k = np.clip((w - np.abs(v - m)) * 5 + .5, 0, 1) * np.clip((l - u) * 3, 0, 1)
    z = np.sqrt(np.clip(1 - ((v - m) / w) ** 2, 0, 1)) * (.86 + .14 * np.sin(u * 7 + (v - m) * 5)) * (1 - .10 * (i % 2))
    f = f * (1 - k) + k * (.48 + .46 * z * np.clip(1 - (v - m) / w * .4, 0, 1)); g = np.maximum(g, k)
both = np.concatenate([strip, np.stack([f * (1 + .3 * fib), g])], 1)
o = np.stack([down(both[i], S // 9) for i in (0, 1)]); im = np.stack([o[0], o[0] * .995, o[0] * .98, o[1]], -1)
Image.fromarray((np.clip(im, 0, 1) * 255).round().astype("uint8"), "RGBA").save(os.path.join(ART, "felt_scarf.webp"), quality=92, method=6)
