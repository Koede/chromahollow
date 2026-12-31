"""Gray Hollow in felt and card, for the game: every floor, ledge, wall and pit from godot/level.json, and nothing moved.
Doors, windows, posts and trees stand where the old pictures had them, because the game hangs lights, ivy and secrets on them.

    python3 village.py [sky far mid level fore props home]

Writes godot/art/felt_*.webp and the atlas entries that name them. A long picture is cut into pieces three times the
game's size, each trimmed to what is on it: {px, w, h, tiles: [[file, x, y, w, h]]}, in the game's pixels."""
import json, os, sys
os.environ.setdefault("OMP_NUM_THREADS", "1"); os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np
from multiprocessing import Pool
from PIL import Image
import geom, free, third, clay, scenery as S
from scenery import SMAT, fbm, TONE
from geom import V, unit, lerp, smooth, curve, Mesh
from looks import blur, LOOKS
from game import ART

LV = json.load(open(os.path.join(ART, "../level.json")))
G0, TOP, WIDE = LV["ground"], LV["top"], LV["width"]
VW, VH = 384, 180
TRAVEL = WIDE - VW
K = LOOKS[21]; PX = 3; SS = 2
L = np.array(K["light"]["gray"], float)
GREW = 1010                                # how much the village grew by, once (bake-gray.js)


def hash(x, y):
    n = np.sin(x * 127.1 + y * 311.7) * 43758.5453
    return float(n - np.floor(n))


def rnd(v):
    return int(np.floor(v + .5))


class Hollow(clay.Card):
    """the village's own houses: the wall and the ledge exactly where the rules have them"""

    def house(self, x, top, w, foot=G0, k=0, small=1., mat="roof", sill=True):
        n = k; r = np.random.RandomState(int(x) + 5); tall = foot - top; eave = top + min(22, tall * .40)
        self.cut([(x + .4, top + 6), (x + w - .4, top + 6), (x + w, foot), (x, foot)], 2, "plaster", .1 + .25 * (r.rand() - .5))
        self.cut([(x, top + 8), (x + w * .20, top + 8), (x + w * .20, foot), (x, foot)], 2.6, "plaster", -.7)          # a strip folded back round the corner
        for y in np.arange(top + 33 + rnd(hash(n, 3) * 6), foot - 24, 36):
            self.strip((x + .5, y + r.rand() * 1.4), (x + w - .5, y + r.rand() * 1.4), 3.4, 5, "beam", .5)
        dx = x + rnd(w * (.4 + hash(n, 60) * .12)); dh = min(22, tall - (eave - top) - 3); c = dx + 5.5
        f = 0
        for y in range(top + 18, foot - 24, 30):                 # its windows
            for on, q, lit in ((hash(n, f + 10) > .25, x + rnd(w * .12) + rnd(hash(n, f + 20) * 4) + 2.5, (f + n) % 3 == 0), (hash(n, f + 30) > .4, x + rnd(w * .72) - rnd(hash(n, f + 40) * 5) + 2.5, (f + n) % 4 == 1)):
                if on and y + 6 > eave + 3:
                    self.pane(np.clip(q, x + 8, x + w - 8), y + 6, lit, r, sill)
            f += 1
        self.door(c, foot, dh, r)
        self.roof(x, top, w, eave, 0, over=0 if any(s[0] + s[2] >= x > s[0] and s[1] < top for s in LV["solids"]) else 7, mat=mat)

    def pane(self, q, y, lit, r, sill=True):
        self.frame(q, y, 8, 11, 4, lit, "round" if r.rand() < .5 else "flat", 1.8)
        self.strip((q, y - 5.5), (q, y + 5.5), .9, 7, "tile"); self.strip((q - 4, y), (q + 4, y), .9, 7, "tile")
        if sill and r.rand() < .7:
            self.strip((q - 6.4, y + 8.2), (q + 6.4, y + 8.2), 3.4, 9, "wood", .4)
            for e in range(4):
                self.m.ball((q - 4.6 + e * 3.1, y + 6.0, 9), [1.9, 1.9 + r.rand(), 1.3], SMAT["grass"], tone=r.rand())

    def door(self, c, foot, dh, r):
        W = 5.2
        self.frame(c, foot - dh / 2, W * 2, dh, 5, False, "round", 2.0)
        self.cut([(c - W, foot)] + [(c + np.cos(a) * W, foot - dh + W + np.sin(a) * W) for a in np.linspace(np.pi, 2 * np.pi, 10)] + [(c + W, foot)], 6.4, "door", .6)
        for i in (-1, 1):
            self.strip((c - W + .4, foot - dh * .5 + i * dh * .24), (c + W - .4, foot - dh * .5 + i * dh * .24), 1.3, 7, "beam", .8)
        self.m.ball((c + 3.1, foot - dh * .46, 8), 1.1, SMAT["bone"])

    def roof(self, x, top, w, eave, s, over=7, mat="roof"):
        m = max(2, int(round((eave - top) / 5.4)))
        for i in range(m):
            u1 = (i + 1) / m; a, b = lerp(x + 1, x - over, u1), lerp(x + w - 1, x + w + max(over, 5), u1); n = max(3, int(round((b - a) / 8.6)))
            X = np.linspace(a, b, n * 10 + 1); low = lerp(top + 2, eave - 1, u1) + 3.0 * np.sqrt(np.clip(1 - (((X - a) / (b - a) * n + .5 * (i % 2)) % 1 * 2 - 1) ** 2, 0, 1))
            y0 = lerp(top + 1.5, eave, i / m) - 1; v = np.linspace(0, 1, 5)[:, None]
            self.m.grid(np.stack([np.broadcast_to(X, (5, len(X))), y0 * (1 - v) + low * v, 8 + i * 1.6 + v + 0 * X], 2), SMAT[mat], tone=(i % 2) * .9 - .4)
        self.strip((x, top + 1.9), (x + w, top + 1.9), 3.8, 19, "ridge" if mat == "roof" else mat, 1.9)     # the line she runs along

    def stones(self, x, top, w, foot, a=5.2, z=2, mat="stone", seed=6):
        """squares of paper glued on, no two alike"""
        r = np.random.RandomState(seed); y, i = foot - a, 0
        while y > top + a * .7:
            n = max(1, int(round(w / (a * 2.3)))) + i % 2
            for j in range(n):
                q = x + w * (j + .5) / n; e, h = w / n * (.41 + .06 * r.rand()), a * (.82 + .14 * r.rand()); t = (r.rand() - .5) * .12
                R = np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]])
                self.cut(np.array([(-e, -h), (e, -h), (e, h), (-e, h)]) @ R + (np.clip(q, x + e, x + w - e), max(y, top + h)), z + r.rand() * 1.2, mat, r.rand() * 1.8 - .7)
            y -= a * 1.92; i += 1

    def wall(self, x, top, w, foot=G0):
        self.cut([(x, top + 1), (x + w, top + 1), (x + w, foot), (x, foot)], 0, "stone", -.8)
        self.stones(x + .3, top + 3, w - .6, foot, 4.6, seed=int(x)); self.strip((x - .5, top + 2), (x + w + .5, top + 2), 4., 7, "cap", 1.1)
        self.rubble(x - 8, foot, w + 16, int(x))

    def rubble(self, x, foot, w, seed):
        r = np.random.RandomState(seed)
        for i in range(int(w / 3.4)):
            a = 1.6 + 2.6 * r.rand()
            self.m.ball((x + r.rand() * w, foot - a * .5, 9 + r.rand() * 3), [a, a * .72, a * .7], SMAT["stone"], tone=r.rand() * 1.8 - 1., seg=12, rows=9)

    def tower(self, x, top, w, foot=G0):
        c = x + w / 2
        self.cut([(x, top + 3), (x + w, top + 3), (x + w, foot), (x, foot)], -1, "stone", -.8); self.stones(x + .4, top + 5, w - .8, foot, 5.)
        self.cut([(x, top + 5), (x + w * .16, top + 5), (x + w * .16, foot), (x, foot)], 1.2, "stone", -1.6)
        for i, y in enumerate((top + 41, top + 99, top + 157)):
            self.frame(c, y, 10, 17, 5, i == 1, "round", 2.6)
        self.door(c, foot, 30, None)
        self.strip((x - 4, top + 2.4), (x + w + 4, top + 2.4), 4.8, 9, "ridge", 1.7)
        for q in (x + 2.6, x + w - 2.6):                         # the belfry, open to the wind
            self.strip((q, top - 52), (q, top), 3.4, -4, "stone", .5)
        m = 4
        for i in range(m):
            u0, u1 = i / m, (i + 1) / m; a, b = lerp(w * .04, w / 2 + 7, u0), lerp(w * .04, w / 2 + 7, u1)
            X = np.linspace(c - b, c + b, 61); n = 3 + 2 * i; low = lerp(top - 73, top - 51, u1) + 2.6 * np.sqrt(np.clip(1 - (((X - c + b) / (2 * b) * n) % 1 * 2 - 1) ** 2, 0, 1)); v = np.linspace(0, 1, 4)[:, None]
            self.m.grid(np.stack([c + (X - c) * lerp(a / b, 1, v), lerp(top - 73, top - 51, u0) * (1 - v) + low * v, 6 + i * 1.5 + 0 * X + v], 2), SMAT["roof"], tone=(i % 2) * .9 - .3)
        self.strip((c - 8, top - 46), (c + 8, top - 46), 2.4, -3, "beam", .6)
        self.m.tube(np.array([[c, top - 46, -2], [c + .5, top - 40, -2], [c - .4, top - 34, -2]]), .8, None, SMAT["rope"], n=8, seg=8)
        for i in (-1, 0, 1):
            self.m.tube(np.array([[c - .4, top - 34.4, -2], [c + i * 1.5, top - 30.5, -2]]), .4, None, SMAT["rope"], n=4, seg=6)

    def column(self, x, w, h, broken, foot=G0, mat="stone"):
        """rolled card, scored up and down"""
        c = x + w / 2; t = foot - h; r = np.random.RandomState(int(x)); q = np.linspace(0, 1, 12)
        top = lambda X: t + (4 * np.sin(X * 1.7 + x) + 3 * np.sin(X * .9) if broken else 0 * X)
        X = np.linspace(x + 1, x + w - 1, 25); v = np.linspace(0, 1, 20)[:, None]
        self.m.grid(np.stack([np.broadcast_to(X, (20, 25)), top(X) * (1 - v) + foot * v, w / 2 * np.sqrt(np.clip(1 - ((X - c) / (w / 2)) ** 2, .02, 1)) + .7 * np.cos((X - c) / w * 6 * np.pi) + 0 * v], 2), SMAT[mat], tone=.7 * np.cos((X - c) / w * 6 * np.pi)[None] - .1)
        self.strip((x - 1.6, foot - 2), (x + w + 1.6, foot - 2), 4, w / 2 + 2, mat, .4)
        if not broken:
            self.strip((x - 1.6, t + 1.6), (x + w + 1.6, t + 1.6), 3.4, w / 2 + 2, mat, 1.); self.strip((x - .4, t + 4.8), (x + w + .4, t + 4.8), 2.4, w / 2 + 1, mat, -.3)

    def arch(self, x, w, h, t, foot=G0):
        """the great arch, its stones cut one by one"""
        f = lambda q, W, H: V(x + w / 2 + (q - .5) * W, foot - H * (1 - abs(2 * q - 1) ** 2.1) ** .72)
        n = 27
        r = np.random.RandomState(2)
        for i in range(n):
            a, b = i / n + .002, (i + 1) / n - .002
            p = [f(a, w, h), f((a + b) / 2, w, h), f(b, w, h), f(b, w - 2 * t, h - t * 1.2), f((a + b) / 2, w - 2 * t, h - t * 1.2), f(a, w - 2 * t, h - t * 1.2)]
            self.cut(p, -4 + r.rand(), "stone", r.rand() * 1.6 - .8)

    def post(self, x, foot=G0):
        """a lantern post; the game lights it"""
        self.strip((x, foot), (x, foot - 31), 2.2, 5, "beam", 1.4); self.strip((x - 1, foot - 31.5), (x + 6.5, foot - 33), 1.8, 5, "beam", 1.4); self.strip((x, foot - 26), (x + 4, foot - 32), 1.1, 4.6, "beam", 1.)
        self.cut([(x + 1.6, foot - 31), (x + 8.4, foot - 31), (x + 7.6, foot - 23), (x + 2.4, foot - 23)], 6, "iron", .6); self.cut([(x + 3.2, foot - 29.8), (x + 6.8, foot - 29.8), (x + 6.4, foot - 24.4), (x + 3.6, foot - 24.4)], 7, "hole")
        self.cut([(x + .4, foot - 30.6), (x + 5, foot - 35.4), (x + 9.6, foot - 30.6)], 7, "ridge", .2)

    def ledge(self, x, y, w, foot=G0):
        """planks on posts"""
        for q in (x + 5, x + w - 5):
            self.strip((q, y + 3), (q, foot), 2.8, 0, "wood", -.2)
        self.strip((x + 5, y + 15), (x + w - 6, y + 4), 1.8, -1, "wood", -.6)
        n = max(3, int(w / 11))
        for i in range(n):
            self.cut([(x + w * i / n + .25, y + .2), (x + w * (i + 1) / n - .25, y + .2), (x + w * (i + 1) / n - .25, y + 4.4), (x + w * i / n + .25, y + 4.4)], 5, "wood", 1.1 - .7 * hash(i, x))
        self.strip((x, y + .8), (x + w, y + .8), 1.6, 7, "ridge", 1.9)

    def earth(self, x0, x1, y, foot, s=1.):
        """strata of card and felt; the uppermost is the paving she walks on, scalloped, pale along its edge"""
        self.ground(x0, x1, y, foot, True, s)
        X = np.linspace(x0, x1, max(4, int((x1 - x0) / 2))); self.m.grid(np.stack([X * np.ones((2, 1)), np.array([[y + .1], [y + 1.3]]) + 0 * X, 0 * X + np.array([[10.4], [10.4]])], 2), SMAT["ridge"], tone=2.)


def far_():
    P = Hollow(0, 1); w = VW + int(np.ceil(TRAVEL * .22)) + 2
    r = np.random.RandomState(7)
    P.hills(-20, w + 20, 126, 66, 182, 9.3, "hill", .013, True)
    Q = Hollow(0, 2); Q.hills(-20, w + 20, 134, 20, 182, 8.1, "bark", .05, False)
    for i in range(int(w / 13)):                                 # a line of firs, three snips each
        x = i * 13 + r.rand() * 9; h = 17 + r.rand() * 17
        for j in range(4):
            y = 141 - h * j / 4; q = h * .27 * (1 - j / 4.8); Q.cut([(x - q, y), (x, y - h * .40), (x + q, y)], 18 + j, "bark", .6 - .3 * j)
    return w, [(P, dict(far=.46), "far"), (Q, dict(far=.36), "far")]


def mid_():
    w = VW + int(np.ceil(TRAVEL * .5)) + 2; P = Hollow(0, 3); r = np.random.RandomState(5)
    X = np.linspace(-10, w + 10, int(w / 4)); v = np.linspace(0, 1, 4)[:, None]
    P.m.grid(np.stack([X * np.ones((4, 1)), (143 + 2 * np.sin(X * .02) + 1.5 * np.sin(X * .051)) * (1 - v) + 184 * v, 0 * X + v * 0 - 6], 2), SMAT["hill"], tone=-1.1)
    for i in range(13):
        x = 6 + i * 52 + hash(i, 3) * 14; h = 26 + (i * 11) % 24
        P.house(x, 148 - h - 14, 24 + (i % 3) * 5, 148, i + 40)
    P.house(462 + GREW / 2, 88, 36, 148, 61)
    for i in range(5):
        P.tree(84 + i * 131 + 20 * hash(i, 8), 148, 44 + 14 * hash(i, 9), 20 + i, z=-3)
    for i in range(11):
        P.tree(520 + GREW / 2 + i * 37 + hash(i, 9) * 18, 148, 38 + hash(i, 10) * 26, i * 7 + 3, lean=(hash(i, 11) - .5) * .3)
    for i in range(7):                                           # an arcade, half fallen
        x = 900 + GREW / 2 + i * 46; h = 62 + hash(i, 13) * 26; gone = i in (2, 5); P.column(x, 10, h * .5 if gone else h, gone, 148)
        if not gone and i < 6 and i not in (1, 4):
            a = np.linspace(0, 1, 14); q = np.c_[x + 8 + a * 40, 148 - h + 10 - 24 * np.sin(a * np.pi) ** .8]
            P.cut(np.concatenate([[(x + 2, 148 - h - 16), (x + 54, 148 - h - 16)], [(x + 54, 148 - h + 10)], q[::-1], [(x + 2, 148 - h + 10)]]), -2, "stone", -.4)
    cw = 1230 + GREW / 2; crest = [(0, 96), (8, 108), (20, 98), (32, 112), (50, 99), (70, 116), (92, 100), (116, 110), (132, 97), (154, 106), (170, 96)]
    P.cut([(cw + a, 148 - b) for a, b in crest] + [(cw + 170, 148), (cw, 148)], -5, "stone", -.2)
    P.stones(cw + 2, 50, 166, 148, 5.2, -4, seed=9)
    for i in range(3):                                           # blind arches in the wall of the court
        P.frame(cw + 31 + i * 52, 148 - 36, 30, 72, 0, False, "round", 3.)
    return w, [(P, dict(mid=.30), "mid")]


def level_(home=False):
    """the strip the level is played on. home: with what has come back of the red and the blue"""
    P = Hollow(0, 4)
    for x0, l, s in ((556, 22, 3), (660, 24, 4), (772, 30, 9), (858, 22, 13), (1010, 28, 21), (1396, 26, 25), (2420, 18, 33)):
        P.tree(x0 + GREW + 1, G0, l * 2.5, s, z=-8, lean=.06 * (s % 3 - 1))
    x = 700 + GREW                                               # a well
    P.cut([(x, G0 - 10), (x + 18, G0 - 10), (x + 18, G0), (x, G0)], 0, "stone", -.5); P.stones(x, G0 - 11, 18, G0, 2.6, 1); P.strip((x - 1, G0 - 10.6), (x + 19, G0 - 10.6), 2.4, 4, "cap", .8)
    for q in (x + 2, x + 16):
        P.strip((q, G0 - 10), (q, G0 - 27), 1.7, -1, "wood", .4)
    P.cut([(x - 4, G0 - 25), (x + 9, G0 - 34), (x + 22, G0 - 25)], 3, "ridge", -.2); P.m.tube(np.array([[x + 9, G0 - 26, 0], [x + 9, G0 - 13, 0]]), .5, None, SMAT["rope"], n=6, seg=6)
    x = 806 + GREW                                               # a cart on one wheel
    P.cut([(x, G0 - 10), (x + 27, G0 - 12), (x + 28, G0 - 6), (x + 2, G0 - 4)], 1, "wood", .5); P.strip((x, G0 - 10.6), (x + 27, G0 - 12.6), 1.6, 3, "wood", 1.4); P.strip((x + 26, G0 - 9), (x + 41, G0 - 17), 1.7, 0, "wood", .6); P.wheel(x + 8, G0 - 5.4, 5.6, 5, spokes=6)
    x = 920 + GREW                                               # a rack with a little hay on it
    for q in (x, x + 22):
        P.strip((q, G0), (q + 2, G0 - 23), 2., 0, "wood", .5)
    P.strip((x, G0 - 18), (x + 24, G0 - 18), 1.7, 1, "wood", .8); P.strip((x, G0 - 10), (x + 24, G0 - 10), 1.7, 1, "wood", .3); P.tufts(x + 3, x + 22, G0 - 10, 0, 7, 2, 5)
    for q, h in ((962 + GREW, 12), (1612 + GREW, 14), (1806 + GREW, 11)):
        P.strip((q + 1, G0), (q + 1, G0 - h), 2.6, 1, "wood", .9)
    P.rubble(830 + GREW, G0, 22, 19)
    y0, y1 = LV["yard"]
    for q in range(y0, y1 + 1, 14):                              # the yard's fence
        h = 15 + hash(q, 60) * 5; P.strip((q + 1.2, G0), (q + 1.2, G0 - h), 2.8, 1, "wood", .5 + hash(q, 2))
        if q + 14 <= y1:
            P.strip((q + 1, G0 - h * .75), (q + 15, G0 - h * .72), 1.8, 0, "wood", .1); P.strip((q + 1, G0 - h * .4), (q + 15, G0 - h * .42), 1.8, 0, "wood", -.2)
    for q, w, h, b in ((1420, 11, 58, 1), (1548, 12, 74, 0), (1700, 11, 66, 1), (1790, 12, 46, 1), (1960, 13, 80, 0), (1988, 12, 40, 1)):
        P.column(q + GREW, w, h, b)
    for q, w, s in ((1556, 26, 31), (1766, 30, 37), (1950, 18, 41)):
        P.rubble(q + GREW, G0, w, s)
    a0, a1 = LV["arena"]
    for q, h, b in ((a0 + 4, 96, 0), (a0 + 36, 58, 1), (a0 + 150, 110, 0), (a0 + 182, 70, 1), (a1 - 60, 64, 1), (a1 - 24, 100, 0)):
        P.column(q, 13, h, b)
    P.arch(a0 + 14, 152, 132, 12); P.rubble(a0 + 60, G0, 34, 53); P.rubble(a1 - 110, G0, 30, 59)
    P.tree(LV["spark"] + 26, G0, 92, 77, z=-4, lean=-.05)
    for q in LV["lanterns"]:
        P.post(q)
    for n, (x, top, w, kind) in enumerate(LV["solids"]):
        if kind == "house": P.house(x, top, w, G0, n)
        elif kind == "tower": P.tower(x, top, w)
        elif kind == "wall": P.wall(x, top, w)
        else:
            under = min(s[1] for s in LV["solids"] if s[3] == "house" and s[0] <= x <= s[0] + s[2])
            P.cut([(x, top + 1), (x + w, top + 1), (x + w, under + 4), (x, under + 4)], 20, "stone", -.4); P.stones(x, top + 2, w, under + 4, 2.4, 21); P.strip((x - 1, top + 1.6), (x + w + 1, top + 1.6), 3.2, 24, "cap", 1.)
    for x, y, w in LV["platforms"]:
        P.ledge(x, y, w)
    at = LV["lake"][1]; solid = []
    for p0, p1 in LV["pits"]:
        solid.append((at, p0)); at = p1
    for x0, x1 in solid + [(at, WIDE)]:
        P.earth(x0, x1, G0, 184, x0 * .1); P.tufts(x0 + 2, x1 - 2, G0 + .6, 0, 5.4, 6, int(x0) + 90)
    for p0, p1 in LV["pits"]:                                    # a pit: torn card, going down into nothing
        for i, (d, t) in enumerate(((0, -.4), (5, -1.2), (11, -2.2))):
            X = np.linspace(p0 - 2, p1 + 2, 50); v = np.linspace(0, 1, 3)[:, None]
            P.m.grid(np.stack([X * np.ones((3, 1)), (G0 + 3 + d + np.sin(X * .5 + i * 2)) * (1 - v) + 186 * v, 0 * X - 9 + i + 0 * v], 2), SMAT["earth" if i < 2 else "hole"], tone=t)
        for s, e in ((p0, 1), (p1, -1)):
            for i in range(4):
                P.cut([(s - e * 2, G0 + 5 + i * 8), (s + e * (4.5 - i * .6), G0 + 6 + i * 8 + hash(i, s)), (s + e * (3.4 - i * .6), G0 + 13 + i * 8), (s - e * 2, G0 + 14 + i * 8)], 4, "stone", -.8 - i * .5)
        P.strip((p0 + 14, 180), (p0 + 36, 172), 2.4, -5, "wood", -1.); P.strip((p0 + 32, 181), (p0 + 60, 176), 2.4, -4, "wood", -1.2)
        for q, w in ((p0 - 11, 3), (p0 - 6, 4), (p1 + 5, 4), (p1 + 10, 3)):
            P.m.ball((q, G0 - .9, 12), [w * .6, 1.4, 1.2], SMAT["stone"], tone=.8, seg=12, rows=8)
    lake(P)
    if home:
        P.base = P.m.parts; (red_ if home == "red" else blue_)(P)
    return WIDE, [(P, dict(near=0.), "near")]


def lake(P):
    l0, l1 = LV["lake"]; j0, j1 = LV["jetty"]; ws = G0 + 7
    X = np.linspace(l0 - 4, l1 + 1, 60); v = np.linspace(0, 1, 3)[:, None]
    for i in range(6):                                           # water in strips of felt, each lapping the next
        y = ws + i * 4.6; e = y + 1.3 * np.sin(X * .17 + i * 1.9)
        P.m.grid(np.stack([X * np.ones((3, 1)), e * (1 - v) + 186 * v, 0 * X - 10 + i * .8 + 0 * v], 2), SMAT["water"], tone=1.2 - i * .75)
    for k in range(7):                                           # the moon's road on it, in stitches
        w = 5 - k * .5; q = l0 + 32 + hash(k, 504) * 9; P.strip((q, ws + 3 + k * 3.7), (q + w, ws + 3 + k * 3.7), 1.1, -3, "bone", -.4)
    P.cut([(l1 - 2, G0 + 1), (l1 + 6, G0 + 1), (l1 + 6, 184), (l1 - 11, 184), (l1 - 7, ws + 3)], 3, "earth", -.4)
    for q in (j0 + 2, j0 + 21, j0 + 40, j1 - 3):
        P.strip((q, G0 + 3), (q, 184), 3., 1, "beam", 1.)
    P.strip((j0 + 3, G0 + 4), (j0 + 21, G0 + 13), 1.6, 0, "wood", -.4); P.strip((j0 + 22, G0 + 4), (j0 + 40, G0 + 13), 1.6, 0, "wood", -.4)
    for i in range(9):
        a = j0 + (j1 - j0) * i / 9.; P.cut([(a + .3, G0 + .2), (a + (j1 - j0) / 9. - .3, G0 + .2), (a + (j1 - j0) / 9. - .3, G0 + 4), (a + .3, G0 + 4)], 6, "wood", 1.2 - .8 * hash(i, 4))
    P.strip((j0, G0 + .8), (j1, G0 + .8), 1.5, 8, "ridge", 1.9)
    P.strip((j0 + .5, G0 - 14), (j0 + .5, 184), 3.4, 7, "beam", 1.2); P.m.ball((j0 + .5, G0 - 14, 7), [2.2, 1.6, 2], SMAT["cap"])
    P.cut([(j0 + 2, G0 - 13), (j0 + 6, G0 - 13), (j0 + 6, G0 - 8), (j0 + 2, G0 - 8)], 9, "iron", .6); P.m.ball((j0 + 4, G0 - 10.5, 10), 1.3, SMAT["glow"])
    b, w = l0 + 5, j0 - l0 - 12
    P.cut([(b, ws - 4), (b + w, ws - 5), (b + w - 3, ws + 4), (b + 4, ws + 4)], 5, "wood", -.2); P.strip((b - .5, ws - 4), (b + w + .5, ws - 5), 1.8, 7, "wood", 1.6); P.strip((b + w * .45, ws - 3), (b + w * .45, ws + 3), 1.2, 7, "wood", .6)
    P.m.tube(curve([[b + w, ws - 5, 8], [(b + w + j0) / 2, ws - 4.5, 8], [j0, G0 - 7, 8]], 10), .5, None, SMAT["rope"], n=10, seg=6)


def flower(P, x, y, h, mat, r):
    P.strip((x, y + .5), (x + .3, y - h), .7, 12, "grass", .4)
    for i in range(5):
        a = i * 1.257 + r; P.m.ball((x + .3 + np.cos(a) * 1.05, y - h - .8 + np.sin(a) * 1.05, 13), [.85, .85, .5], SMAT[mat], tone=.4 * (i % 2), seg=8, rows=6)
    P.m.ball((x + .3, y - h - .8, 14), .55, SMAT["bone"], seg=8, rows=6)


def blocked(x):
    return any(p[0] - 6 < x < p[1] + 6 for p in LV["pits"]) or any(s[0] - 4 < x < s[0] + s[2] + 4 for s in LV["solids"]) or x < LV["lake"][1] + 6


def flowers(P, mat, a, b, step, more):
    x = a
    while x < WIDE - 24:
        if not blocked(x):
            for j in range(1 + rnd(hash(x, b + 1) * 2)):
                q = x + j * 4 + rnd(hash(x + j, b + 2) * 3)
                if not blocked(q):
                    flower(P, q, G0, 2.4 + 2 * hash(q, b + 3), mat, hash(q, b))
        x += step + rnd(hash(x, b) * more)


def red_(P):
    """what has come back of the red: cottages under the ledges, a rag on the fence, flowers, berries on the last tree"""
    for x, w, h, n in ((2750, 44, 20, 1), (2834, 48, 24, 2), (2920, 40, 20, 3)):
        top = G0 - h; r = np.random.RandomState(n)
        P.cut([(x, top), (x + w, top), (x + w, G0), (x, G0)], 10, "plaster", .2)
        dx = x + rnd(w * .62) + 4; P.frame(dx, G0 - 7.5, 8, 15, 12, False, "round", 1.4); P.cut([(dx - 4, G0)] + [(dx + np.cos(a) * 4, G0 - 11 + np.sin(a) * 4) for a in np.linspace(np.pi, 2 * np.pi, 9)] + [(dx + 4, G0)], 13, "door", .6); P.m.ball((dx + 2.2, G0 - 6.5, 14), .9, SMAT["bone"])
        wx = x + rnd(w * .18) + 3.5; P.frame(wx, top + 10, 6, 7, 12, True, "flat", 1.3); P.strip((wx, top + 6.5), (wx, top + 13.5), .8, 15, "tile")
        for i in range(3):
            u0, u1 = i / 3, (i + 1) / 3; b = lerp(4, w / 2 + 4, u1); c = x + w / 2; X = np.linspace(c - b, c + b, 61); k = 4 + 2 * i; v = np.linspace(0, 1, 4)[:, None]
            low = lerp(top - 11, top + 2, u1) + 2 * np.sqrt(np.clip(1 - (((X - c + b) / (2 * b) * k) % 1 * 2 - 1) ** 2, 0, 1))
            P.m.grid(np.stack([c + (X - c) * lerp(lerp(4, w / 2 + 4, u0) / b, 1, v), lerp(top - 11, top + 2, u0) * (1 - v) + low * v, 14 + i * 1.4 + 0 * X + v], 2), SMAT["roof"], tone=(i % 2) * .9 - .2)
    y0, y1 = LV["yard"]; post = y0 + 14 * (rnd((LV["sable"] - y0) / 14) - 1)
    for k, x in enumerate(range(y0, y1 + 1, 14)):                # knots round the rail; the game blows the ends about
        if x == post or k % 3 == 1:
            P.m.ball((x + 1.2, G0 - (15 + hash(x, 60) * 5) + 2.6, 4), [2.3, 2.0, 2.], SMAT["red"], seg=12, rows=9); P.m.ball((x + 1.6, G0 - (15 + hash(x, 60) * 5) + 4.6, 4), [1.7, 1.3, 1.6], SMAT["red"], tone=-1, seg=12, rows=9)
    flowers(P, "red", 24, 71, 34, 52)
    r = np.random.RandomState(4); t = LV["spark"] + 26
    for i in range(9):
        a = r.rand() * 3.4 - 1.7 - np.pi / 2; q = 18 + 16 * r.rand(); c = V(t + np.cos(a) * q * .9, G0 - 58 + np.sin(a) * q * .7)
        for dx, dy in ((0, 0), (2.4, .8), (.9, 2.4)):
            P.m.ball((c[0] + dx, c[1] + dy, 8), 1.5, SMAT["red"], tone=r.rand(), seg=10, rows=8)


def blue_(P):
    """what has come back of the blue: glass in a window of every house, puddles, water down the tower, flowers"""
    def pane(x, y, w, h):
        P.frame(x + w / 2, y + h / 2, w, h, 27, False, "flat", 1.4); P.cut([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], 28.4, "pane", .2); P.strip((x + 1, y + h * .62), (x + w * .62, y + 1), 1.1, 29, "pane", 2.2)
    def puddle(c, w):
        a = np.linspace(0, 2 * np.pi, 24); P.cut(np.c_[c + np.cos(a) * w / 2, G0 + 1.6 + np.sin(a) * 2.0], 24, "blue", -.2); P.strip((c - w * .28, G0 + 1.1), (c - w * .02, G0 + 1.1), .7, 25, "bone")
    for n, (x, top, w, kind) in enumerate(LV["solids"]):
        if kind == "house":
            y = top + min(22, (G0 - top) * .40) + 5; a = x + rnd(w * (.14 + hash(n, 160) * .12))
            if y + 9 < G0 - 4:
                pane(a, y, 7, 8)
                if w >= 46: pane(x + w - rnd(w * .26), y, 7, 8)
            puddle(x + rnd(w * .5) + rnd(hash(n, 162) * 8), 12 + rnd(hash(n, 163) * 6))
        elif kind == "tower":
            b = x + w / 2; pane(b - 3.5, top + 10, 7, 10); y = np.linspace(top + 22, G0 - 1, 60)
            P.m.tube(np.c_[b + .7 * np.sin(y * .11), y, 0 * y + 30], .9, None, SMAT["blue"], n=60, seg=8, tone=.5 * np.sin(y * .6)[:, None] * np.ones((1, 8)), caps=False); puddle(b + 2, 24)
    flowers(P, "blue", 40, 171, 38, 58)


def fore_():
    w = VW + int(np.ceil(TRAVEL * 1.35)) + 2; P = Hollow(0, 6); x = 30 + hash(0, 301) * 120; i = 0
    while x < w:
        q = 26 + hash(i, 302) * 40; r = np.random.RandomState(300 + i * 7)
        for j in range(int(q / 6)):
            a = 4 + 6 * r.rand(); P.m.ball((x + r.rand() * q, 182 - a * .3, 5 + r.rand() * 4), [a, a * .8, a * .6], SMAT["ink"], tone=r.rand() * 1.5, seg=18, rows=12)
        for j in range(4 + int(hash(i, 303) * 5)):               # blades of felt, long ones
            c = x - 8 + r.rand() * (q + 16); l = 10 + 13 * r.rand(); b = (r.rand() - .5) * 9
            P.cut([(c - 1.8, 184), (c - 1.2 + b * .3, 184 - l * .5), (c + b, 184 - l), (c + 1.4 + b * .3, 184 - l * .5), (c + 2, 184)], 10 + j * .2, "ink", r.rand() * 1.8)
        x += q + 150 + hash(i, 304) * 190; i += 1
    return w, [(P, dict(near=0.), "fore")]


PARTS = {"far": far_, "mid": mid_, "level": level_, "home": lambda: level_("red"), "blue": lambda: level_("blue"), "fore": fore_}


# ---------------------------------------------------------------- the pictures
def piece(m, x0, x1):
    """what of a mesh lies between two places"""
    q = Mesh(); q.count = 0
    c = 0
    for v, n, a, t, mt, p in zip(m.v, m.n, m.a, m.t, m.m, m.p):
        f = t - t.min() if False else t
        lo = c; c += len(v)
        if v[:, 0].max() >= x0 and v[:, 0].min() <= x1:
            q.v.append(v); q.n.append(n); q.a.append(a); q.t.append(t - lo + q.count); q.m.append(mt); q.p.append(p); q.count += len(v)
    return q


STOPS = {"home": [(0, (34, 6, 6)), (.25, (112, 22, 18)), (.45, (168, 40, 31)), (.65, (229, 69, 58)), (.85, (255, 128, 118)), (1, (255, 200, 190))],
         "blue": [(0, (9, 20, 58)), (.25, (22, 52, 122)), (.45, (44, 96, 190)), (.65, (84, 152, 240)), (.85, (150, 200, 255)), (1, (214, 234, 255))]}
MADE = {}
tone_ = np.zeros(max(len(S.SM), 60))
for a_, b_ in TONE["gray"].items():
    tone_[SMAT[a_]] = b_


def paint(a):
    name, x0, wide, y0, high, path = a
    if name not in MADE:
        MADE[name] = PARTS[name]()
    pad = 12; s = PX * SS; box = (x0 - pad, y0 - pad, wide + 2 * pad, high + 2 * pad); res = None
    for place, mist, nm in MADE[name][1]:
        m = piece(place.m, box[0], box[0] + box[2])
        if not m.v:
            continue
        G = geom.draw(m, box, s, L, K["soft"]); H, W = G["hit"].shape
        X, Y = np.meshgrid((np.arange(W) + .5) / s + box[0], (np.arange(H) + .5) / s + box[1])
        G.update(name=nm, px=PX, b=tone_[G["m"]], glow=np.isin(G["m"], [SMAT["glow"], SMAT["ember"]]), X=X, Y=Y + 36, kind="gray", L=L); G["from"] = (box[0], box[1])
        o = clay.felt_land(G, "gray", nm if nm != "fore" else "near", dict(K, mist=dict(K["mist"], **mist)))
        if name in STOPS:
            reds = [SMAT[q] for q in (("roof", "door", "cap", "red") if name == "home" else ("blue", "pane"))]
            on = np.isin(G["m"], reds) & G["hit"]; more = G["p"] > place.base
            if name == "home":                                   # the roofs' own ledges stay pale, to be seen by
                on &= ~((G["m"] == SMAT["cap"]) & (Y > G0 - 2))
            from looks import down
            al = down((on | more).astype(np.float32), SS); c = down(on.astype(np.float32), SS)[..., None]
            lum = np.clip(o[..., :3] @ np.array([.3, .59, .11]) * 1.15 + .20, 0, 1); v, q = zip(*STOPS[name])
            col = np.stack([np.interp(lum, v, [e[i] / 255. for e in q]) for i in range(3)], -1)
            g = o[..., :3] * .30 + (o[..., :3] @ np.array([.3, .59, .11]))[..., None] * .70
            k = c / np.maximum(al, 1e-3)[..., None]; o[..., :3] = g * (1 - k) + col * k; o[..., 3] *= al
        else:
            o = free.hush(o, .30)
        if res is None:
            res = o
        else:
            t = o[..., 3:] + res[..., 3:] * (1 - o[..., 3:]); res[..., :3] = (o[..., :3] * o[..., 3:] + res[..., :3] * res[..., 3:] * (1 - o[..., 3:])) / np.maximum(t, 1e-6); res[..., 3:] = t
    if res is None:
        return None
    p = pad * PX; res = res[p:-p, p:-p]; res[..., 3] = np.where(res[..., 3] < .02, 0, res[..., 3])
    im = Image.fromarray((np.clip(res, 0, 1) * 255).round().astype("uint8"), "RGBA"); b = im.getchannel("A").getbbox()
    if not b:
        return None
    b = (b[0] // PX * PX, b[1] // PX * PX, min(im.width, -(-b[2] // PX) * PX), min(im.height, -(-b[3] // PX) * PX))
    im.crop(b).save(os.path.join(ART, path), quality=86, alpha_quality=90, method=6)
    return [path, x0 + b[0] // PX, y0 + b[1] // PX - TOPS[name], (b[2] - b[0]) // PX, (b[3] - b[1]) // PX]


TOPS = {"far": 0, "mid": 0, "level": TOP, "home": TOP, "blue": TOP, "fore": 150}
SLIDE = {"far": .22, "mid": .5, "fore": 1.35}
TILE = 340


def sky():
    """the sky, taller than the screen, because the camera climbs the bell tower; the moon where the tower's title wants it"""
    rise = 34; w, h = VW + int(np.ceil(TRAVEL * .015)) + 2, 228; mx, my = 236, 60; s = PX * SS
    X, Y = np.meshgrid((np.arange(int(w * s)) + .5) / s, (np.arange(int(h * s)) + .5) / s - rise); X, Y = X + clay.MOON[0] - mx, Y + clay.MOON[1] - my
    G = dict(scale=s, px=PX, X=X, Y=Y, md=np.hypot(X - clay.MOON[0], Y - clay.MOON[1]), face=S.moon(X - clay.MOON[0], Y - clay.MOON[1], clay.MOON[2]))
    o = free.hush(free.out(clay.felt_sky(G, "gray", clay.SKYR["gray"], L, clay.SET["gray"]), np.ones(X.shape), SS), .30)
    Image.fromarray((np.clip(o[..., :3], 0, 1) * 255).round().astype("uint8")).save(os.path.join(ART, "felt_sky.webp"), quality=88, method=6)
    return {"file": "felt_sky.webp", "px": PX, "w": w, "h": h, "slide": .015, "rise": rise, "tiles": [["felt_sky.webp", 0, 0, w, h]]}


def one(name, mesh, box, save, glow=False):
    s = PX * SS; G = geom.draw(mesh, box, s, L, K["soft"]); H, W = G["hit"].shape
    X, Y = np.meshgrid((np.arange(W) + .5) / s + box[0], (np.arange(H) + .5) / s + box[1])
    G.update(name=name, px=PX, b=tone_[G["m"]], glow=np.isin(G["m"], [SMAT["glow"]]), X=X, Y=Y, kind="gray", L=L)
    o = free.hush(clay.felt_land(G, "gray", "near", K), .30)
    if glow:
        d = np.hypot(X, Y)[::SS, ::SS]; h = .62 * np.clip(1 - d / 17., 0, 1) ** 1.7; a = o[..., 3]; t = a + h * (1 - a); c = np.array([1., .95, .82])
        o[..., :3] = (o[..., :3] * a[..., None] + c * (h * (1 - a))[..., None]) / np.maximum(t, 1e-6)[..., None]; o[..., 3] = t
    Image.fromarray((np.clip(o, 0, 1) * 255).round().astype("uint8"), "RGBA").save(os.path.join(ART, save), quality=92, method=6)
    return {"file": save, "px": PX, "w": box[2], "h": box[3], "tiles": [[save, 0, 0, box[2], box[3]]]}


def props():
    P = Hollow(0, 1); P.cut([(-1.9, -2.8), (1.9, -2.8), (1.5, 2.6), (-1.5, 2.6)], 0, "glow")
    lamp = one("lamp", P.m, (-17, -17, 34, 34), "felt_lantern.webp", True)
    P = Hollow(0, 1); d = unit(V(23, -2, 0)); a = V(3, 9, 2)     # the axe where it fell: its head to the right, half in the grass
    P.m.tube(np.array([a, a + d * 25]), 1.1, None, SMAT["beam"], n=8, seg=10, tone=1.2); e = a + d * 21.5
    for i in (-1, 1):
        n = V(-d[1], d[0], 0) * i; P.cut([(e + d * p + n * q)[:2] for p, q in ((-1.8, .6), (-2.8, 2.2), (-6.2, 4.6), (-3.6, 6.2), (0, 6.8), (4.0, 5.6), (5.8, 4.4), (2.6, 2.4), (1.6, .6))], 2.6, "iron", -.9)
        P.m.tube(curve([[*(e + d * p + n * q)[:2], 3.] for p, q in ((-6.0, 4.6), (-3.4, 6.1), (0, 6.6), (3.8, 5.5), (5.6, 4.4))], 14), .42, None, SMAT["bone"], n=14, seg=8, tone=-.6)
    P.m.ball(e + V(0, 0, 1.5), 1.6, SMAT["bone"], tone=-1.)
    P.tufts(4, 32, 12, 0, 3.4, 5, 3)
    return lamp, one("axe", P.m, (0, 0, 34, 12), "felt_axe.webp")


if __name__ == "__main__":
    want = sys.argv[1:] or ["sky", "far", "mid", "level", "fore", "props", "home"]
    if "home" in want:
        want.append("blue")
    geom.lib(); clay.fibers((10, 10), 9., 90); jobs = []
    for n in want:
        if n in PARTS:
            MADE[n] = PARTS[n](); w = MADE[n][0]; t = TOPS[n]; tile = TILE if n != "fore" else 256
            for x in range(0, w, tile):
                v = [q for pl in MADE[n][1] for q in pl[0].m.v if q[:, 0].max() >= x and q[:, 0].min() <= x + tile]
                if v:
                    y = max(t, int(min(q[:, 1].min() for q in v)) - 4); jobs.append((n, x, min(tile, w - x), y, VH - y, "felt_%s_%d.webp" % (n, x // tile)))
    if os.environ.get("ONLY"):
        i = [int(q) for q in os.environ["ONLY"].split(",")]; jobs = [j for j in jobs if j[1] // TILE in i]
    out = {n: [] for n in want}
    with Pool(int(os.environ.get("CORES", 4))) as p:
        for j, r in zip(jobs, p.imap(paint, jobs)):
            print(j[0], j[1], r, flush=True)
            if r: out[j[0]].append(r)
    f = os.path.join(ART, "atlas.json"); A = json.load(open(f))
    if os.environ.get("ONLY"): sys.exit()
    for n in want:
        if n == "sky": A["gray"]["sky"] = sky()
        elif n == "props": A["lantern"], A["axe"] = props()
        else:
            e = {"file": out[n][0][0], "px": PX, "w": MADE[n][0], "h": VH - TOPS[n], "tiles": out[n]}
            if n in SLIDE: e["slide"] = SLIDE[n]
            if n in ("level", "home", "blue", "fore"): e["top"] = TOPS[n]
            if n == "home": A["home"]["accents"] = e
            elif n == "blue": A["home_blue"]["accents"] = e
            else: A["gray"][n] = e
    json.dump(A, open(f, "w"), separators=(",", ":"), ensure_ascii=False)
