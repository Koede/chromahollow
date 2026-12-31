"""What flies off a blow in Gray Hollow, in paper, thread and wool: the same ticks and the same reach as before.
python3 sparks.py CACHE"""
import json, os, sys
import numpy as np
from PIL import Image
import game, clay
from geom import smooth
from looks import blur, down

S = 9
cache = sys.argv[1]; os.makedirs(cache, exist_ok=True)


class Sheet:
    def __init__(self, x0, y0, w, h):
        self.box = (x0, y0, w, h); self.X, self.Y = np.meshgrid((np.arange(w * S) + .5) / S + x0, (np.arange(h * S) + .5) / S + y0)
        self.c = np.zeros((h * S, w * S)); self.a = np.zeros((h * S, w * S)); self.fib = clay.fibers((h * S, w * S), S, 90, (x0 + 200, y0 + 200))

    def lay(self, m, v, wool=.10):
        m = np.clip(m, 0, 1); v = v * (1 + wool * 3 * self.fib)
        t = m + self.a * (1 - m); self.c = np.where(t > 1e-4, (v * m + self.c * self.a * (1 - m)) / np.maximum(t, 1e-4), 0); self.a = t

    def sliver(self, a, r0, r1, w, v):
        """a narrow diamond of paper, pointing out from the middle"""
        u = self.X * np.cos(a) + self.Y * np.sin(a); d = -self.X * np.sin(a) + self.Y * np.cos(a); q = (u - r0) / max(r1 - r0, 1e-3)
        half = w * np.minimum(q / .22, (1 - q) / .78); self.lay((half - np.abs(d)) * 6 + .5 - 9 * ((q < 0) | (q > 1)), v * (1 - .16 * (d > 0)))

    def puff(self, x, y, rx, ry, v, k=1.):
        e = 1 - np.hypot((self.X - x) / rx, (self.Y - y) / ry); self.lay((e * min(rx, ry) + self.fib * 2.2) * 1.8 * k, v - .16 * (self.Y - y) / ry, .22)

    def thread(self, pts, w, v, dash=None):
        p = np.array(pts, float); l = 0
        for a, b in zip(p, p[1:]):
            d = b - a; n = np.hypot(*d) + 1e-6; u = np.clip(((self.X - a[0]) * d[0] + (self.Y - a[1]) * d[1]) / n, 0, n)
            self.lay((w - np.hypot(self.X - a[0] - d[0] / n * u, self.Y - a[1] - d[1] / n * u)) * 5 + .5, v); l += n

    def out(self, name, t):
        o = down(np.stack([self.c, self.c * .99, self.c * .965, self.a], -1) * np.concatenate([self.a[..., None].repeat(3, -1), np.ones_like(self.a)[..., None]], -1), S // game.PX)
        o[..., :3] /= np.maximum(o[..., 3:], 1e-5); Image.fromarray((np.clip(o, 0, 1) * 255).round().astype("uint8"), "RGBA").save("%s/%s_%03d.png" % (cache, name, t))
        return self.box


def star(t, n, turn=0.):
    G = Sheet(-20, -20, 40, 40); u = t / (n - 1.); r = np.random.RandomState(5)
    for i in range(12):
        long = i % 3 == 0; a = i * np.pi / 6 + .16 + turn + (r.rand() - .5) * .16; far = (17.5 if long else 11.) * (1 + .10 * u)
        near = lerp0(1.2, far * .97, smooth(np.array(u * 1.12)) ** 1.15); G.sliver(a, near, far, (1.55 if long else 1.15) * (1 - .55 * u), 1. if long else .90)
    if u < .42:
        G.puff(0, 0, 5.6 * (1 - u * 1.6), 5.4 * (1 - u * 1.6), 1.)
    return G


def lerp0(a, b, t):
    return float(a + (b - a) * t)


def make():
    I = {}
    for n in ("fx_hit", "fx_parry", "fx_hurt"):
        I[n] = [star(t, 22, {"fx_hit": 0., "fx_parry": .26, "fx_hurt": .5}[n]) for t in range(22)]
    N = 23; I["fx_toll"] = []
    for t in range(N):                                           # one round of running stitch, let out wider and wider
        G = Sheet(-68, -68, 136, 136); u = (t + 1.) / N; R = 6 + u * 58; d = np.hypot(G.X, G.Y); an = np.arctan2(G.Y, G.X); k = max(6, int(round(R * 2 * np.pi / 6.4)))
        on = np.clip((.31 - np.abs((an / (2 * np.pi) * k) % 1 - .5)) * R * 2 * np.pi / k * 4 + .5, 0, 1); fade = 1 - u * .62
        G.lay(np.clip((.95 - np.abs(d - R)) * 4 + .5, 0, 1) * on * fade, 1.); G.lay(np.clip(1 - np.abs(d - R + 3.4) / 3.0, 0, 1) * .20 * fade * (d < R - .8), .86); I["fx_toll"].append(G)
    N = 8; I["fx_bounce"] = []
    for t in range(N):
        G = Sheet(-26, -18, 52, 28); u = t / (N - 1.); r = 4 + u * 15; al = 1 if u < .45 else max(0, 1 - (u - .45) * 1.8)
        a = np.arctan2(G.Y / .5, G.X); e = np.hypot(G.X, G.Y / .5); q = (np.mod(a, 2 * np.pi) / np.pi - 1.12) / .76; w = np.where((q > 0) & (q < 1), (4.2 - 2.4 * u) * np.sin(np.pi * np.clip(q, 0, 1)) + .5, -9)
        G.lay((w / 2 - np.abs(e - r)) * 2.5 + .4, 1.); 
        for s in (-1, 1):
            G.thread([(s * (r * .8 + 1), 1 + u * 2), (s * (r * .8 + 4 + u * 4), 3 + u * 5)], .55, .95)
        G.a *= al; I["fx_bounce"].append(G)
    N = 14; I["fx_slam"] = []
    for t in range(N):
        G = Sheet(-50, -22, 100, 32); u = t / (N - 1.); o = 1 - (1 - u) ** 2.2; al = 1 if u < .4 else max(0, 1 - (u - .4) * 1.55); g = min(1, u * 4)
        for s in (-1, 1):                                        # two cracks, sewn in black
            p = [(0, 0), (s * 4, 2), (s * 7, 1.4), (s * 11, 3.2), (s * 15, 2.6), (s * 19, 4.4)][:1 + int(np.ceil(5 * g))]; G.thread(p, .75, .05)
        G.a *= min(1, max(0, 1 - (u - .6) * 2.2)); c, b = G.c, G.a; G.c, G.a = 0 * c, 0 * b
        for s in (-1, 1):
            for k in range(5):
                x = s * (4 + k * 7.5) * (.35 + .65 * o); y = -1.4 - (3.2 + k * 1.1) * np.sin(np.pi * min(1, u * 1.25)) * (1 - k * .12); q = (4.4 - k * .5) * (1 - .35 * u) + .5; G.puff(x, y, q * 1.3, q * .95, .74 if k % 2 else .97)
        G.a *= al; t_ = G.a + b * (1 - G.a); G.c = (G.c * G.a + c * b * (1 - G.a)) / np.maximum(t_, 1e-4); G.a = t_; I["fx_slam"].append(G)
    f = os.path.join(game.ART, "atlas.json"); A = json.load(open(f))
    for n, l in I.items():
        box = {t: G.out(n, t) for t, G in enumerate(l)}
        game.pack(n, {"loop": False, "frames": [{}] * len(l)}, list(range(len(l))), cache, box, {0: {}}, A)
    json.dump(A, open(f, "w"), separators=(",", ":"), ensure_ascii=False)


make()
