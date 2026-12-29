"""Other ways to build a village and a war: round and sagging, pointed and thin, or cut from great blocks. The line she
can stand on is always where the level has it; everything above that line stands behind it, and is only for the eye."""
import numpy as np
from geom import V, unit, lerp, smooth, curve
from scenery import Place, SMAT, fbm, cells, bricks, boards, hash2


def outline(points, z):
    p = np.array(points, float)
    return np.concatenate([p, np.full((len(p), 1), z)], 1)


class Shaped(Place):
    def opening(self, x, y, w, h, z, lit, top="round", frame="tile", thick=1.2, bars=True):
        """a window or a door with a round, a pointed or a flat head"""
        n = 9
        if top == "round":
            a = np.linspace(np.pi, 2 * np.pi, n); head = [(x + np.cos(q) * w / 2, y - h / 2 + w / 2 + np.sin(q) * w / 2) for q in a]
        elif top == "point":
            u = np.linspace(0, 1, n); arc = lambda t: (np.sin(t * np.pi / 2)) ** .8
            head = [(x - w / 2 + w * q, y - h / 2 + w * .9 * (1 - arc(1 - abs(2 * q - 1)))) for q in u]
        else:
            head = [(x - w / 2, y - h / 2), (x + w / 2, y - h / 2)]
        p = [(x - w / 2, y + h / 2)] + head + [(x + w / 2, y + h / 2)]
        c = outline(p + [p[0]], z + .5)
        mid = np.broadcast_to(V(x, y + h * .1, z + .5), c.shape)
        self.m.grid(np.array([c, mid]), SMAT["glow" if lit else "hole"])
        self.m.tube(outline(p, z + 1.2), thick, None, SMAT[frame], n=max(20, len(p) * 3), seg=6, caps=False, tone=.4)
        self.beam((x - w / 2 - 2, y + h / 2 + .6, z + 2), (x + w / 2 + 2, y + h / 2 + .6, z + 2), thick * 1.1, frame, tone=1)
        if bars:
            self.beam((x, y - h / 2 + 1, z + 1.3), (x, y + h / 2, z + 1.3), .5); self.beam((x - w / 2, y + h * .08, z + 1.3), (x + w / 2, y + h * .08, z + 1.3), .5)

    def ledge(self, x, w, top, mat="tile", r=1.6):
        """the line she runs along, plain and pale"""
        self.m.tube([[x - 1, top + r, 5], [x + w / 2, top + r, 5], [x + w + 1, top + r, 5]], r, 3., SMAT[mat], (0, 1, 0), n=int(w / 3), seg=8, tone=1.0, cap=.2)


class Round(Shaped):
    """houses like loaves: bellied walls, thatch that sags to its eyes, round doors"""
    curl, spread, stout = .50, .95, 1.35

    def house(self, x, top, w, foot=150, k=0, lit=.25, sign=False):
        r = np.random.RandomState(int(x) + 5); s = x * .13; c = x + w / 2; lean = (r.rand() - .5) * 5
        def fix(P):
            u = np.clip((P[..., 1] - top) / (foot - top), 0, 1)
            P[..., 0] = c + (P[..., 0] - c) * (.93 + .20 * np.sin(u ** 1.3 * np.pi) - .10 * u) + lean * np.sin(u * np.pi)
            return P
        at = lambda px, py: tuple(fix(np.array([[[px, py, 0.]]]))[0, 0][:2])
        rnd = lambda X: 9 * np.sqrt(np.clip(1 - ((X - c) / (w * .56)) ** 2, 0, 1))
        self.sheet(x, top + 8, x + w, foot, 0, "plaster", lambda X, Y: (rnd(X) + fbm(X * .2, Y * .2, s) * 1.6, (fbm(X * .05, Y * .08, s + 4) - .5) * 1.5 - .9 * smooth((Y - foot + 26) / 30)), fix=fix)
        self.sheet(x - 1, foot - 16, x + w + 1, foot, 1, "stone", lambda X, Y: (lambda q: (rnd(X) + q[0] * 2.4, (q[1] - .5) * 1.4))(cells(X, Y, 11, 7.5, s)), fix=fix)
        B = lambda pts, q, t=0.: self.m.tube(curve([[*at(a, b), rnd(a) + 1.6] for a, b in pts], 12), q, None, SMAT["beam"], n=12, seg=8, tone=t)
        H = foot - top
        rows = max(2, int(round((H - 34) / 44)))
        for i in range(1, rows + 1):                              # floors, each a little out of true
            y = top + 26 + (H - 42) * i / rows
            if i < rows:
                B([(x + 1, y + r.rand() * 4), (c, y + 3), (x + w - 1, y - r.rand() * 4)], 2.0, .5)
        for i in range(rows):
            y0 = top + 28 + (H - 42) * i / rows; h = (H - 42) / rows
            B([(c + (-1) ** (i + k) * w * .05, y0), (c + (-1) ** (i + k) * w * .12, y0 + h * .5), (c - (-1) ** (i + k) * w * .04, y0 + h)], 1.8)
            for j in (0, 1):
                if (i == rows - 1 and j == k % 2) or r.rand() < .22:
                    continue
                q = at(x + w * (.27 if j == 0 else .75), y0 + h * .46)
                self.opening(*q, 10.5, 14.5, rnd(q[0]) + .6, r.rand() < lit + .22, "round", "wood", 1.5)
        q = at(x + w * (.28 if k % 2 == 0 else .72), foot - 13)
        self.opening(q[0], foot - 13, 15, 26, rnd(q[0]) + 1.4, False, "round", "wood", 2.0, False)
        self.sheet(q[0] - 6.2, foot - 23, q[0] + 6.2, foot, rnd(q[0]) + 2.2, "wood", lambda X, Y: (lambda b: (b[0], b[1] - .5))(boards(X, 3.4, s)))
        self.m.ball((q[0] + 4, foot - 12, rnd(q[0]) + 4), 1.1, SMAT["bone"])
        # a crooked chimney, behind the ridge
        h = 20 + r.rand() * 12; px = x + w * (.74 if k % 2 == 0 else .24); l = (r.rand() - .5) * 12
        self.m.tube(curve([[px, top + 14, -9], [px + l * .4, top - h * .5, -9], [px + l, top - h, -9]], 9), np.linspace(5.2, 4., 9), None, SMAT["stone"], n=9, seg=8, tone=np.random.RandomState(3).rand(9, 1) * 1.4 - .7 + np.zeros((1, 8)))
        self.m.tube([[px + l, top - h, -9], [px + l, top - h - 3, -9]], 5.2, None, SMAT["tile"], n=3, seg=8)
        self.roof(x, top, w, top + 24, s)
        if sign:
            self.beam((x + w - 2, top + 48, 8), (x + w + 13, top + 45, 8), 1.0, "iron"); self.m.ball((x + w + 9, top + 54, 8), [6, 6, 1.4], SMAT["wood"], tone=.4); self.m.ball((x + w + 9, top + 54, 9.6), [2, 2.6, .6], SMAT["bone"])

    def roof(self, x, top, w, eave, s, over=12, mat="roof"):
        """thatch in thick courses, hanging lower at the middle than at the ends"""
        r = np.random.RandomState(int(x) + 9)
        for i in range(7):
            u0, u1 = i / 7, (i + 1.6) / 7
            a, b = lerp(x + 3, x - over, u1), lerp(x + w - 3, x + w + over, u1)
            n = 46
            X = np.linspace(a, b, n); t = np.linspace(-1, 1, n)
            low = lerp(top + 2, eave, min(1.05, u1)) + (1 - t ** 2) * 1.5 - 3.0 * np.abs(t) ** 9 + (r.rand(n) - .5) * 1.6
            high = np.full(n, lerp(top + 1.5, eave, u0))
            v = np.linspace(0, 1, 7)[:, None]
            Y = high * (1 - v) + low * v
            Z = 3 + i * 1.3 + np.sin(v * np.pi * .55) * 5 + (1 - t ** 2) * 4
            tone = (r.rand(n)[None] - .5) * 1.7 * np.ones((7, 1)) + .3 - .5 * v
            self.m.grid(np.stack([np.broadcast_to(X, Y.shape), Y, Z], 2), SMAT[mat], tone=tone)
        self.ledge(x + 1, w - 2, top, "tile", 1.9)

    def tower(self, x, top, w, foot=150):
        c, s = x + w / 2, x * .1
        rnd = lambda X: 14 * np.sqrt(np.clip(1 - ((X - c) / (w * .56)) ** 2, 0, 1))
        def fix(P):
            u = np.clip((P[..., 1] + 60) / (foot + 60), 0, 1); P[..., 0] = c + (P[..., 0] - c) * (.90 + .16 * u ** 3 + .03 * np.sin(u * 14)); return P
        self.sheet(x, max(top, -60), x + w, foot, 0, "stone", lambda X, Y: (lambda q: (rnd(X) + q[0] * 2.6, (q[1] - .5) * 1.7 - .8 * smooth((Y - foot + 40) / 50)))(cells(X + rnd(X) * .2, Y, 13, 9, s)), fix=fix)
        for y in (-8, 52, 104):
            self.opening(c + (4 if y == 52 else -3), y, 11, 18, 14.6, y == 52, "round", "tile", 2.0)
        self.opening(c, foot - 14, 20, 28, 14.8, False, "round", "tile", 2.6, False)
        self.sheet(c - 8, foot - 24, c + 8, foot, 15.6, "wood", lambda X, Y: (lambda b: (b[0], b[1] - .6))(boards(X, 4, s)))

    def keep(self, x, h, w):
        c = x + w / 2; w = w * 1.35; l = np.sin(x) * 5
        b = 150
        self.m.tube(curve([[c, b, 16], [c + l * .3, b - h * .5, 16], [c + l, b - h, 16]], 16), np.interp(np.linspace(0, 1, 16), [0, .3, .8, .85, 1], np.array([.62, .5, .46, .6, .58]) * w), None, SMAT["stone"], n=16, seg=16, cap=.05, tone=np.random.RandomState(int(x)).rand(16, 16) * 1.2 - .6)
        self.m.tube(curve([[c + l, b - h + 1, 16], [c + l * 1.3, b - h - 12, 16], [c + l * 1.9 + 2, b - h - 26, 16]], 10), np.interp(np.linspace(0, 1, 10), [0, .15, .5, 1], np.array([.74, .70, .36, .03]) * w), None, SMAT["roof"], n=10, seg=16, cap=.05, tone=.2)
        self.opening(c + l * .7, b - h * .72, 4.6, 8, 16 + w * .5, False, "round", "tile", .8, False)

    def siege(self, x, top, w, f):
        c = x + w / 2; r = np.random.RandomState(4)
        fix = lambda P: np.stack([c + (P[..., 0] - c) * (.92 + .20 * np.sin(np.clip((P[..., 1] - top) / (f - top), 0, 1) * np.pi)), P[..., 1], P[..., 2]], -1)
        rnd = lambda X: 8 * np.sqrt(np.clip(1 - ((X - c) / (w * .56)) ** 2, 0, 1))
        self.sheet(x + 2, top + 2, x + w - 2, f - 6, 0, "wood", lambda X, Y: (lambda b: (rnd(X) + b[0] * 1.2, b[1] - 1.1))(boards(X, 6, 1)), fix=fix)
        for i in range(5):                                       # hides thrown over it like quilts
            y = top + 8 + i * 23; a = x + (2 if i % 2 else w * .30); e = a + w * .66
            q, v = np.meshgrid(np.linspace(0, 1, 26), np.linspace(0, 1, 14))
            X = lerp(a, e, q); Y = y + v * 25 + np.sin(q * np.pi * 3 + i) * 2.4 * v
            self.m.grid(fix(np.stack([X, Y, rnd(X) + 2.4 + np.sin(q * 9 + i) * .8 * v], 2)), SMAT["cloth" if i in (1, 3) else "plaster"], tone=np.sin(q * 9 + i) * .7 - .3)
            for t in np.linspace(.08, .92, 5):
                p = fix(np.array([[[lerp(a, e, t), y + 1, rnd(lerp(a, e, t)) + 3.4]]]))[0, 0]; self.m.ball(p, 1.1, SMAT["bone"])
        for q in (top + 40, top + 88):
            p = fix(np.array([[[c + 10, q, 0.]]]))[0, 0]; self.opening(p[0], q, 9, 11, rnd(p[0]) + 3.4, False, "round", "wood", 1.6, False)
        self.m.tube([[x - 4, top + 2.2, 10], [x + w + 4, top + 2.2, 10]], 2.2, 3.4, SMAT["wood"], (0, 1, 0), n=9, seg=8, tone=1.0, cap=.2)
        for q in (x + 6, c + 2, x + w - 4):
            self.wheel(q, f - 10, 10.5, 13, spokes=6)


class Gothic(Shaped):
    """all of it reaching up: pointed windows, buttresses, needles behind the roofs"""
    curl, spread, stout = -.30, .62, .8

    def gable(self, x0, x1, y0, y1, z, mat="roof", tone=0.):
        c = (x0 + x1) / 2
        v = np.linspace(0, 1, 12)[:, None]; u = np.linspace(-1, 1, 15)[None]
        X = c + u * (x1 - x0) / 2 * v ** 1.12; Y = lerp(y0, y1, v) * np.ones_like(u)
        self.m.grid(np.stack([X, Y, z + (1 - np.abs(u)) * 5 * v], 2), SMAT[mat], tone=(np.floor(v * 11) % 2 * .5 - .25 + (u > 0) * .0) + tone)

    def needle(self, x, y0, y1, r, z, mat="roof"):
        self.m.tube([[x, y0, z], [x, lerp(y0, y1, .55), z], [x, y1, z]], np.array([r, r * .42, .1]), None, SMAT[mat], n=12, seg=8, flat=True, cap=.05, tone=.2)
        self.beam((x, y1 + 2, z), (x, y1 - 6, z), .45, "iron"); self.beam((x - 1.8, y1 - 3, z), (x + 1.8, y1 - 3, z), .4, "iron")

    def house(self, x, top, w, foot=150, k=0, lit=.25, sign=False):
        r = np.random.RandomState(int(x) + 5); s = x * .13; c = x + w / 2
        # what stands above the ledge is a street further back
        g = 26 + r.rand() * 16
        self.gable(x + w * .10, x + w * .72, top - g, top + 6, -26, tone=-.2); self.needle(x + w * .82, top + 6, top - g * 1.7, w * .10, -24)
        self.sheet(x + 2, top + 3, x + w - 2, foot, 0, "plaster", lambda X, Y: (fbm(X * .3, Y * .1, s) * 1.0, (fbm(X * .05, Y * .05, s) - .5) * 1.4 - 1.0 * smooth((Y - foot + 34) / 40)))
        n = 2 if w < 70 else 3
        for i in range(n + 1):                                    # buttresses, stepping out as they come down
            q = x + 3 + (w - 6) * i / n
            for a, b, t in ((top + 4, lerp(top, foot, .45), 1.7), (lerp(top, foot, .45), lerp(top, foot, .78), 2.4), (lerp(top, foot, .78), foot, 3.3)):
                self.beam((q, a, 2 + t), (q, b, 2 + t), t * 1.15, "stone", tone=.2); self.beam((q - t, a, 3 + t), (q + t, a, 3 + t), 1.0, "tile", tone=.8)
        H = foot - top; rows = max(1, int(round(H / 74)))
        for i in range(rows):
            y0, y1 = top + 9 + (H - 14) * i / rows, top + 9 + (H - 14) * (i + 1) / rows
            self.beam((x + 1, y0 - 3, 4), (x + w - 1, y0 - 3, 4), 1.3, "tile", tone=.6)
            for j in range(n):
                q = x + 3 + (w - 6) * (j + .5) / n; h = (y1 - y0) * .74
                door = i == rows - 1 and j == k % n
                on = r.rand() < lit + .10
                self.opening(q, y0 + h * .58 if not door else foot - 17, (w - 6) / n * .50, h if not door else 34, 1.0, on and not door, "point", "tile", 1.1, not door)
                if door:
                    self.sheet(q - (w - 6) / n * .22, foot - 24, q + (w - 6) / n * .22, foot, 1.8, "wood", lambda X, Y: boards(X, 3, s)[0])
        self.gable_row(x, top, w)
        self.ledge(x - 2, w + 4, top, "tile", 1.6)
        if sign:
            self.beam((x + w, top + 40, 8), (x + w + 12, top + 40, 8), .8, "iron"); self.beam((x + w + 7, top + 40, 8), (x + w + 7, top + 47, 8), .4, "iron"); self.m.blade((x + w + 7, top + 47, 8), (x + w + 7, top + 62, 8), (1, 0, 0), 4.4, .8, SMAT["bone"], outline=[(0, .3), (.4, 1), (1, 0)])

    def gable_row(self, x, top, w):
        """a fringe of little arches hung under the ledge"""
        n = int(w / 7)
        for i in range(n):
            q = x + w * (i + .5) / n
            self.m.tube(curve([[q - 3.2, top + 9.5, 5], [q, top + 4, 5.4], [q + 3.2, top + 9.5, 5]], 7), .7, None, SMAT["tile"], n=7, seg=6, tone=.2)

    def tower(self, x, top, w, foot=150):
        s = x * .1
        self.sheet(x + 3, max(top, -60), x + w - 3, foot, 6, "stone", lambda X, Y: (lambda b: (b[0] * .7, (b[1] - .5) * 1.0 - .8 * smooth((Y - foot + 40) / 50)))(bricks(X, Y, 10, 7, s)))
        for q, t in ((x + 2, 4.6), (x + w / 2 - 8.5, 2.0), (x + w / 2 + 8.5, 2.0), (x + w - 2, 4.6)):
            self.m.tube([[q, -60, 10], [q, foot, 10]], t, None, SMAT["stone"], n=30, seg=12, tone=.3)
        for y in (-30, 34, 98):
            self.beam((x - 3, y, 16), (x + w + 3, y, 16), 2.0, "tile", tone=.6)
            if y < 98:
                for d in (-1, 1):
                    self.opening(x + w / 2 + d * 4.2, y + 34, 6.4, 46, 8, y == 34, "point", "tile", .9, False)
                self.m.tube(np.stack([x + w / 2 + np.cos(np.linspace(0, 6.3, 20)) * 5, y + 8.5 + np.sin(np.linspace(0, 6.3, 20)) * 5, np.full(20, 9.)], 1), 1., None, SMAT["tile"], n=20, seg=6, caps=False)
        self.opening(x + w / 2, foot - 20, 19, 40, 8, False, "point", "tile", 2.4, False); self.sheet(x + w / 2 - 7, foot - 28, x + w / 2 + 7, foot, 9, "wood", lambda X, Y: boards(X, 3, s)[0])

    def keep(self, x, h, w):
        c = x + w / 2; b = 150; w = w * .74
        self.sheet(c - w / 2, b - h, c + w / 2, b, 18, "stone", lambda X, Y: (fbm(X * .3, Y * .3, x), (bricks(X, Y, 5, 4, x)[1] - .5)))
        for q in (-1, 1):
            self.beam((c + q * w / 2, b - h - 4, 20), (c + q * w / 2, b, 20), 1.6, "stone", tone=.4); self.needle(c + q * w / 2, b - h - 2, b - h - 17, 2.0, 20)
        self.needle(c, b - h + 3, b - h - 44, w * .52, 18); self.opening(c, b - h * .72, 3.6, 17, 20, False, "point", "tile", .7, False)

    def siege(self, x, top, w, f):
        for q in (0, 1):
            z = q * 9
            for i, px in enumerate((x + 2, x + w * .34, x + w * .66, x + w - 2)):
                self.beam((px + (px - x - w / 2) * .10, f - 6, z), (px, top + 2, z), 1.8, "beam", tone=.3 if q else -.8)
            for y in (top + 36, top + 70, top + 104):
                self.beam((x - 3, y, z + 1), (x + w + 3, y, z + 1), 1.7, "beam", tone=.6 if q else -.8)
                for i in range(3):                                # pointed braces, like windows in a nave
                    a = x + 2 + (w - 4) * i / 3; e = x + 2 + (w - 4) * (i + 1) / 3
                    self.m.tube(curve([[a, y, z + 1], [a + 1, y - 18, z + 1], [(a + e) / 2, y - 31, z + 1]], 8), 1.1, None, SMAT["beam"], n=8, seg=6); self.m.tube(curve([[e, y, z + 1], [e - 1, y - 18, z + 1], [(a + e) / 2, y - 31, z + 1]], 8), 1.1, None, SMAT["beam"], n=8, seg=6)
        for i, (a, l) in enumerate(((x + 4, 84), (x + w * .40, 104), (x + w * .74, 70))):     # long banners down its face
            q, v = np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 1, 40))
            Y = top + 9 + v * l - np.where(v > .86, (1 - np.abs(q * 2 - 1)) * (v - .86) * 90, 0)
            self.m.grid(np.stack([a + q * 13 + np.sin(v * 5 + i) * 1.6 * v, Y, 12 + np.sin(q * 6 + v * 4) * 1.4], 2), SMAT["cloth"], tone=np.cos(q * 6 + v * 4) * .8 + .2)
        self.beam((x - 5, top + 1.8, 13), (x + w + 5, top + 1.8, 13), 1.9, "wood", tone=1.)
        for i in range(5):                                       # spikes to its sides, never on its top
            for q in (-1, 1):
                p = x + w / 2 + q * (w / 2 + 1); y = top + 18 + i * 22
                self.beam((p, y, 8), (p + q * 10, y - 7, 8), 1.0, "wood", tip=.1)
        for q in (x + 8, x + w - 8):
            self.wheel(q, f - 10, 10.5, 14, spokes=12)


class Slab(Shaped):
    """cut from great blocks and never meant to be pretty: battered walls, heavy lids, few windows"""
    curl, spread, stout = .1, 1.25, 1.7

    def house(self, x, top, w, foot=150, k=0, lit=.25, sign=False):
        r = np.random.RandomState(int(x) + 5); s = x * .13; c = x + w / 2
        def fix(P):
            u = np.clip((P[..., 1] - top) / (foot - top), 0, 1); P[..., 0] = c + (P[..., 0] - c) * (.86 + .20 * u); return P
        def wall(X, Y):
            b, i = bricks(X, Y, 19, 12.5, s)
            return np.minimum(b * 1.2, 1) * 2.4 + fbm(X * .15, Y * .15, s) * 1.2, (i - .5) * 2.0 - .8 * smooth((Y - foot + 30) / 40)
        side = w * .30
        self.sheet(x + side, top + 8, x + w, foot, 0, "plaster", wall, fix=fix); self.sheet(x, top + 8, x + side, foot, 0, "plaster", wall, dz=(-side * 1.7, 0), fix=fix)
        H = foot - top; rows = max(1, int(round((H - 30) / 52)))
        for i in range(rows):
            y = top + 34 + (H - 62) * i / max(1, rows - 1) if rows > 1 else top + H * .42
            q = x + w * (.52 if (i + k) % 2 else .80)
            on = r.rand() < lit + .35
            self.opening(q, y, 11, 13, 4.2, on, "flat", "beam", 1.8); self.beam((q - 10, y - 9, 6), (q + 10, y - 9, 6), 2.8, "tile", tone=.6)
            if i % 2 == 0:                                        # a gallery on brackets
                a, b = x + side + 2, x + w + 3
                self.beam((a, y + 13, 9), (b, y + 13, 9), 1.9, "wood", tone=.5)
                for t in np.linspace(a + 3, b - 3, 3):
                    self.beam((t, y + 13, 8), (t - 1, y + 23, 2), 1.5, "wood")
        q = x + w * (.48 if k % 2 == 0 else .80)
        self.opening(q, foot - 13, 15, 26, 2.4, False, "flat", "beam", 2.6, False); self.sheet(q - 7, foot - 25, q + 7, foot, 3.4, "wood", lambda X, Y: (lambda b: (b[0] * 1.3, b[1] - .7))(boards(X, 4.6, s)))
        self.roof(x, top, w, top + 15, s)
        px = x + w * (.24 if k % 2 else .72); self.block3(px - 6, top - 17, px + 6, top + 6, -12, "stone"); self.block3(px - 7.5, top - 20, px + 7.5, top - 16, -11, "tile")
        if sign:
            self.beam((x + w, top + 40, 5), (x + w + 12, top + 40, 5), 1.4, "iron"); self.block3(x + w + 3, top + 43, x + w + 13, top + 55, 5, "wood")

    def block3(self, x0, y0, x1, y1, z, mat, tone=0.):
        self.sheet(x0 + (x1 - x0) * .3, y0, x1, y1, z, mat, lambda X, Y: (0 * X, 0 * X + tone + .3), res=2); self.sheet(x0, y0, x0 + (x1 - x0) * .3, y1, z, mat, lambda X, Y: (0 * X, 0 * X + tone - .5), res=2, dz=(-6, 0))

    def roof(self, x, top, w, eave, s, over=8, mat="roof"):
        r = np.random.RandomState(int(x) + 9)
        n = max(3, int(w / 17))
        for i in range(2):
            y0, y1 = (top + 1, top + 9) if i == 0 else (top + 8, eave + 3)
            a, b = (x + 1, x + w - 1) if i == 0 else (x - over, x + w + over)
            for j in range(n):
                q0, q1 = lerp(a, b, j / n), lerp(a, b, (j + 1) / n) - .9
                d = r.rand() * 1.4
                self.m.grid(np.array([[[q0, y0, 3 + i * 4], [q1, y0, 3 + i * 4]], [[q0 - (i == 1) * 1.5, y1 + d, 9 + i * 4], [q1, y1 + d, 9 + i * 4]], [[q0 - (i == 1), y1 + d + 2.4, 6 + i * 4], [q1, y1 + d + 2.4, 6 + i * 4]]], float), SMAT[mat], tone=(r.rand() - .5) * 1.8, flat=True)
        self.ledge(x, w, top, "tile", 1.9)

    def tower(self, x, top, w, foot=150):
        c, s = x + w / 2, x * .1
        def fix(P):
            u = np.clip((P[..., 1] + 60) / (foot + 60), 0, 1); P[..., 0] = c + (P[..., 0] - c) * (.90 + .14 * u); return P
        wall = lambda X, Y: (lambda b: (np.minimum(b[0] * 1.2, 1) * 3, (b[1] - .5) * 2 - .8 * smooth((Y - foot + 40) / 50)))(bricks(X, Y, 24, 16, s))
        self.sheet(x + w * .3, -60, x + w, foot, 0, "stone", wall, fix=fix); self.sheet(x, -60, x + w * .3, foot, 0, "stone", wall, dz=(-22, 0), fix=fix)
        for y in (-22, 62):
            self.beam((x - 3, y, 7), (x + w + 4, y, 7), 4.2, "tile", tone=.5)
        for y in (18, 92):
            self.opening(x + w * .64, y, 9, 20, 3, y == 18, "flat", "beam", 2.2)
        self.opening(x + w * .6, foot - 17, 20, 34, 3.4, False, "flat", "tile", 3.4, False); self.sheet(x + w * .6 - 9, foot - 32, x + w * .6 + 9, foot, 4.6, "wood", lambda X, Y: (lambda b: (b[0], b[1] - .6))(boards(X, 5, s)))

    def keep(self, x, h, w):
        b = 150; w = w * 1.5
        wall = lambda X, Y: (lambda q: (q[0] * 1.6, (q[1] - .5) * 1.4))(bricks(X, Y, 12, 8, x))
        self.sheet(x + w * .3, b - h * .8, x + w, b, 18, "stone", wall); self.sheet(x, b - h * .8, x + w * .3, b, 18, "stone", wall, dz=(-8, 0))
        for i, d in enumerate((0, 14, 5)):                       # broken off, a block at a time
            self.block3(x + w * i / 3, b - h * .8 - d, x + w * (i + 1) / 3 - .6, b - h * .8 + 2, 19, "stone", .2)
        self.opening(x + w * .62, b - h * .55, 5, 8, 20, False, "flat", "tile", 1, False)

    def siege(self, x, top, w, f):
        fix = lambda P: np.stack([x + w / 2 + (P[..., 0] - x - w / 2) * (.96 + .14 * np.clip((P[..., 1] - top) / (f - top), 0, 1)), P[..., 1], P[..., 2]], -1)
        for i in range(5):                                       # planks as thick as doors, lapped like armor
            y0, y1 = top + 4 + i * 23.5, top + 4 + (i + 1.12) * 23.5
            self.sheet(x, y0, x + w, y1, 4 - i * .2, "wood" if i % 2 else "plaster", lambda X, Y: (lambda b: (b[0] * 1.6 + (Y - y0) * .16, b[1] * 1.6 - 1.4))(boards(X + i * 5, 10, i)), fix=fix)
            for q in np.linspace(x + 4, x + w - 4, 6):
                p = fix(np.array([[[q, y1 - 4, 9.]]]))[0, 0]; self.m.ball(p, 1.5, SMAT["iron"], tone=1.2)
        for y in (top + 42, top + 89):
            self.opening(x + w * .5, y, 22, 7, 9.5, False, "flat", "iron", 1.8, False)
        self.beam((x - 5, top + 2.4, 13), (x + w + 5, top + 2.4, 13), 3.0, "wood", tone=1.)
        self.wheel(x + 14, f - 13, 13.5, 14, spokes=6); self.wheel(x + w - 14, f - 13, 13.5, 14, spokes=6)


class Bent(Place):
    """timber houses grown tall and tired: every storey steps out past the one under it"""
    curl, spread, stout = .35, 1.1, 1.0

    def bend(self, P, x, top, foot):
        u = np.clip((P[..., 1] - top - 14) / max(1, foot - top - 14), 0, 1)
        n = 3.
        q = u * n; step = (np.floor(q) + smooth((q - np.floor(q) - .86) / .14)) / n       # storeys
        P[..., 0] += self.crook * np.sin(u * np.pi * 1.5) * np.sign(np.sin(x * 3.1)) - (step * 5.0) * np.sign(np.sin(x * 1.7 + 1))
        return P
