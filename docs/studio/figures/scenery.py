"""Scenery with depth: walls with timber and plaster on them, roofs of tiles, coursed stone, bare trees,
earth with stones in it, drawn from the same solid shapes as the figures and painted by the same looks.
Places are the level's own (godot/level.json, red.json): nothing here moves a floor or a ledge."""
import numpy as np
import geom
from geom import Mesh, V, unit, lerp, smooth, curve

SM = ["none", "plaster", "beam", "roof", "stone", "earth", "grass", "bark", "iron", "cloth", "glow", "hole", "wood", "hill", "snow", "rope", "tile", "bone", "ember", "door", "ridge", "cap", "water", "red", "blue", "pane", "ink"]
SMAT = {n: i for i, n in enumerate(SM)}
#          gray: as moonlit stone and slate           red: as a field under a low sun
TONE = {
    "gray": dict(plaster=.44, beam=.13, roof=.23, stone=.40, earth=.17, grass=.24, bark=.12, iron=.17, cloth=.52, glow=1.0, hole=.015, wood=.24, hill=.34, snow=.62, rope=.4, tile=.42, bone=.8, ember=.9, door=.22, ridge=.23, cap=.46, water=.40, red=.62, blue=.62, pane=.55, ink=.035),
    "red": dict(plaster=.34, beam=.17, roof=.18, stone=.30, earth=.19, grass=.22, bark=.09, iron=.12, cloth=.50, glow=1.0, hole=.01, wood=.27, hill=.28, snow=.4, rope=.42, tile=.36, bone=.84, ember=.98),
}


def hash2(a, b, s=0.):
    v = np.sin(np.asarray(a) * 12.9898 + np.asarray(b) * 78.233 + s * 37.7) * 43758.5453
    return v - np.floor(v)


def fbm(x, y, s=0., octaves=4):
    out, amp, f = 0., .5, 1.
    for i in range(octaves):
        a, b = x * f, y * f
        ix, iy = np.floor(a), np.floor(b)
        u, v = smooth(a - ix), smooth(b - iy)
        q = lambda p, r: hash2(ix + p, iy + r, s + i)
        out = out + amp * ((q(0, 0) * (1 - u) + q(1, 0) * u) * (1 - v) + (q(0, 1) * (1 - u) + q(1, 1) * u) * v)
        amp *= .5; f *= 2.03
    return out


def cells(x, y, w, h, s=0., jitter=.8):
    """rounded lumps packed together: (height 0..1, a number for each lump)"""
    a, b = x / w, y / h
    ix, iy = np.floor(a), np.floor(b)
    d1 = np.full(np.shape(x), 9.); d2 = d1.copy(); idn = np.zeros(np.shape(x))
    for i in (-1, 0, 1):
        for j in (-1, 0, 1):
            cx, cy = ix + i, iy + j
            px = cx + .5 + (hash2(cx, cy, s) - .5) * jitter; py = cy + .5 + (hash2(cx, cy, s + 1) - .5) * jitter
            d = np.hypot(a - px, b - py)
            n = hash2(cx, cy, s + 2)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d)); idn = np.where(near, n, idn); d1 = np.where(near, d, d1)
    return smooth((d2 - d1) * 2.6), idn


def bricks(x, y, w, h, s=0.):
    r = np.floor(y / h)
    a = x / w + (r % 2) * .5 + (hash2(r, 1, s) - .5) * .3
    c = np.floor(a)
    e = np.minimum(np.minimum(a - c, 1 - (a - c)) * w, np.minimum(y / h - r, 1 - (y / h - r)) * h)
    return smooth(e / 1.3), hash2(c, r, s)


def boards(x, w, s=0.):
    c = np.floor(x / w); f = x / w - c
    return smooth(np.minimum(f, 1 - f) * w / .9), hash2(c, 3, s)


class Place:
    """a layer of scenery in world pixels"""

    curl, spread, stout = 0., 1., 1.          # how a tree's branches turn, part and thicken
    mesh = Mesh                               # what it is built of

    def __init__(self, crook=0., seed=1, plain=1.):
        self.m, self.crook, self.plain = self.mesh(), crook, plain
        self.rng = np.random.RandomState(seed)

    def bend(self, P, x, top, foot):
        """houses that sag and lean, but never at the ledge they are stood on or at the ground"""
        if self.crook:
            u = np.clip((P[..., 1] - top - 14) / max(1, foot - top - 14), 0, 1)
            P[..., 0] += self.crook * np.sin(u * np.pi) * (1.6 + np.sin(x)) * np.sign(np.sin(x * 3.1))
        return P

    def sheet(self, x0, y0, x1, y1, z, mat, height=None, tone=None, res=.8, dz=(0, 0), fix=None):
        nx, ny = max(2, int((x1 - x0) / res) + 1), max(2, int((y1 - y0) / res) + 1)
        x, y = np.meshgrid(np.linspace(x0, x1, nx), np.linspace(y0, y1, ny))
        h = height(x, y) if height else 0
        t = None
        if isinstance(h, tuple):
            h, t = h
        if tone is not None:
            t = tone(x, y)
        zz = z + h + lerp(dz[0], dz[1], np.linspace(0, 1, nx)[None])
        P = np.stack([x, y, np.broadcast_to(zz, x.shape)], 2).astype(float)
        if fix:
            P = fix(P)
        return self.m.grid(P, SMAT[mat], tone=t)

    def beam(self, a, b, r, mat="beam", tone=0., n=4, square=True, tip=None):
        r = r if tip is None else np.array([r, tip])
        return self.m.tube([V(*a), V(*b)], r, None, SMAT[mat], (0, 0, 1), n=n, seg=4 if square else 8, twist=np.pi / 4 if square else 0, tone=tone, flat=square, cap=.05)

    def block(self, x0, y0, x1, y1, z, d, mat, tone=0.):
        """a box: its face, its top and the side the light side shows"""
        k = .35 * d
        f = np.array([[[x0, y0, z], [x1, y0, z]], [[x0, y1, z], [x1, y1, z]]], float)
        self.m.grid(f, SMAT[mat], tone=tone, flat=True)

    # ------------------------------------------------------------ buildings
    def window(self, x, y, w, h, lit, z, shutters=True, arch=False, fix=None):
        f = fix or (lambda P: P)
        r = self.rng
        if arch:
            an = np.linspace(np.pi, 2 * np.pi, 14)
            o = lambda k, zz: np.concatenate([[[x - w * k, y + h * .5 * 1., zz]], np.stack([x + np.cos(an) * w * k, y - h * .2 + np.sin(an) * w * k, np.full(14, zz)], 1), [[x + w * k, y + h * .5, zz]]])
            c = np.broadcast_to(V(x, y + h * .5, z + .3), (16, 3))
            self.m.grid(np.array([o(.8, z + .3), c]), SMAT["glow" if lit else "hole"])
            self.m.tube(o(.95, z + .6), 1.3, None, SMAT["tile"], n=16, seg=6, caps=False)
            return
        a = lambda dx, dy, dz: tuple(f(np.array([[[x + dx, y + dy, z + dz]]], float))[0, 0])
        self.sheet(x - w / 2, y - h / 2, x + w / 2, y + h / 2, z + .4, "glow" if lit else "hole", fix=fix, res=2)
        for s in (-1, 1):
            self.beam(a(s * w / 2, -h / 2 - 1, 1), a(s * w / 2, h / 2 + .5, 1), .85)
            self.beam(a(-w / 2 - 1.4, s * h / 2, 1.2), a(w / 2 + 1.4, s * h / 2 + r.rand() * .4, 1.2), .9 if s < 0 else 1.2, tone=.8 if s > 0 else 0)
        self.beam(a(0, -h / 2, .9), a(0, h / 2, .9), .4); self.beam(a(-w / 2, 0, .9), a(w / 2, 0, .9), .4)
        if shutters:
            for s in (-1, 1):
                q = w * .52
                x0 = x + s * (w / 2 + 1.4 + q / 2)
                if r.rand() < .85:
                    t = (r.rand() - .5) * 1.4
                    self.sheet(x0 - q / 2, y - h / 2 + t * .3, x0 + q / 2, y + h / 2 + t * .3, z + 1.4, "wood", lambda X, Y: (np.abs(((Y - y) / 1.7) % 1 - .5) * .9, np.zeros_like(X) - .4), fix=fix, res=.5)

    def house(self, x, top, w, foot=150, k=0, lit=.25, sign=False):
        """timber frame and plaster on stone feet; k turns which side shows"""
        r = self.rng = np.random.RandomState(int(x) + 5)
        fix = lambda P: self.bend(P, x, top, foot)
        side = w * .24
        eave = top + 13
        s = x * .13
        def wall(X, Y):
            n = fbm(X * .09, Y * .09, s)
            bare = smooth((n - .60) * 14) * (self.plain < 1.5)                     # where plaster has come away from the brick
            b, i = bricks(X, Y, 5.5, 2.7, s)
            return (fbm(X * .5, Y * .5, s) * .5 * (1 - bare) + bare * (b * .9 - 1.1)), (fbm(X * .06, Y * .2, s + 4) - .5) * 1.6 * (1 - bare) + bare * (i - .9) * 1.2 - 1.2 * smooth((Y - foot + 30) / 40)
        self.sheet(x + side, eave - 2, x + w, foot, 0, "plaster", wall, fix=fix)
        self.sheet(x, eave - 2, x + side, foot, 0, "plaster", wall, dz=(-side * 1.5, 0), fix=fix)
        base = lambda X, Y: (lambda c: (c[0] * 1.6, (c[1] - .5) * 1.5 - .3))(cells(X, Y, 6.5 * self.plain, 4.2 * self.plain, s))
        self.sheet(x + side, foot - 13, x + w + 1, foot, 1.2, "stone", base, fix=fix); self.sheet(x - 1, foot - 13, x + side, foot, 1.2, "stone", base, dz=(-side * 1.5, 0), fix=fix)
        # the frame
        H = foot - 13 - eave
        n = max(1, int(round(H / 29)))
        ys = [eave + H * i / n for i in range(n + 1)]
        B = lambda x0, y0, x1, y1, q, t=0.: self.beam(*[tuple(fix(np.array([[[a, b, c]]], float))[0, 0]) for a, b, c in ((x0, y0, 1.6), (x1, y1, 1.6))], q, tone=t)
        cols = [x + side + 1, x + side + (w - side) * .5, x + w - 1]
        for y in ys:
            B(x + side - .5, y + r.rand() - .5, x + w + .8, y + r.rand() - .5, 1.7, .6)
            self.beam(tuple(fix(np.array([[[x - .5, y, -side * 1.5 + 1.4]]], float))[0, 0]), tuple(fix(np.array([[[x + side, y, 1.4]]], float))[0, 0]), 1.6)
        for i in range(n):
            y0, y1 = ys[i], ys[i + 1]
            for c in cols:
                B(c, y0, c, y1, 1.6)
            if (i + k) % 2 == 0:
                B(cols[1], y1, cols[2], y0, 1.15)
            else:
                B(cols[0], y0, cols[1], y1, 1.15)
            for j in range(2):
                cx, cy = (cols[j] + cols[j + 1]) / 2, y0 + (y1 - y0) * .5
                braced = ((i + k) % 2 == 0) == (j == 1)
                if not braced or i % 3 == 1:
                    if i == n - 1 and j == k % 2:
                        continue
                    self.window(cx, cy - 1, 7.5, 10.5, r.rand() < lit, .8, shutters=(cols[1] - cols[0]) > 19, fix=fix)
            self.window(x + side * .5, (y0 + y1) / 2, 4, 9, r.rand() < lit * .5, -side * .75 + 1.4, False, fix=fix)
        # the door, up a step
        dx = (cols[k % 2] + cols[k % 2 + 1]) / 2
        self.sheet(dx - 5.5, foot - 23, dx + 5.5, foot, 2.6, "wood", lambda X, Y: (lambda b: (b[0] * .8, b[1] - .8))(boards(X - dx, 2.4, s)), res=.5)
        for q in (-1, 1):
            self.beam((dx + q * 6.4, foot - 24, 3.4), (dx + q * 6.4, foot, 3.4), 1.3)
        self.beam((dx - 8.6, foot - 24.4, 4), (dx + 8.6, foot - 24.4, 4), 1.7, tone=.9)
        for q in (foot - 18, foot - 7):
            self.beam((dx - 5, q, 3.8), (dx + 2, q, 3.8), .55, "iron", tone=1.5)
        self.m.ball((dx + 3.8, foot - 11.5, 4), .8, SMAT["bone"])
        self.roof(x, top, w, eave, s)
        if sign:
            hx = x + w + 1
            self.beam((hx - 2, eave + 26, 3), (hx + 12, eave + 24, 3), .8, "iron")
            for q in (3, 10):
                self.beam((hx + q, eave + 25, 3), (hx + q, eave + 30, 3), .3, "iron")
            self.sheet(hx + 1, eave + 30, hx + 12, eave + 39, 3.4, "wood", lambda X, Y: (lambda b: (b[0] * .5, b[1] * .5))(boards(Y, 3.2, s)), res=.5)
            self.m.tube(curve([[hx + 3.5, eave + 36.5, 4.4], [hx + 6.5, eave + 32, 4.4], [hx + 9.5, eave + 36.5, 4.4]], 9), .7, None, SMAT["bone"], n=9, seg=6)

    def roof(self, x, top, w, eave, s, over=6.5, mat="roof"):
        r = np.random.RandomState(int(x) + 9)
        rows = 5 if self.plain < 1.5 else 3
        self.sheet(x + 5, top + 1, x + w - 2, eave, -.5, "hole", res=4)
        for i in range(rows):
            u0, u1 = i / rows, (i + 1.35) / rows
            y0, y1 = lerp(top + .6, eave + 1.5, u0), lerp(top + .6, eave + 1.5, min(1.1, u1))
            a0, a1 = lerp(x + 6, x - over, u0), lerp(x + w - 6, x + w + over, u0)
            b0, b1 = lerp(x + 6, x - over, min(1.05, u1)), lerp(x + w - 6, x + w + over, min(1.05, u1))
            tw = 4.6 * self.plain
            n = int((b1 - b0) / tw)
            for j in range(n):
                q = (j + (.5 if i % 2 else 0)) / n
                p, e = q + 1.0 / n, r.rand(4)
                if e[0] < .04:
                    continue                                   # a tile that has slipped away
                xa, xb, xc, xd = lerp(a0, a1, q), lerp(a0, a1, p) - .3, lerp(b0, b1, p) - .3, lerp(b0, b1, q)
                dy = (e[1] - .5) * 1.3
                z = 2 + i * 1.1
                P = np.array([[[xa, y0, z], [(xa + xb) / 2, y0, z + .5], [xb, y0, z]], [[xd, y1 - .9 + dy, z + 2.6], [(xc + xd) / 2, y1 - .5 + dy, z + 3.2], [xc, y1 - .9 + dy, z + 2.6]], [[xd + .9, y1 + dy, z + 2.2], [(xc + xd) / 2, y1 + .8 + dy, z + 2.4], [xc - .9, y1 + dy, z + 2.2]]])
                self.m.grid(P, SMAT[mat], tone=(e[2] - .5) * 1.7)
        n = int((w - 8) / 5)                                    # the ridge she runs along
        for j in range(n):
            q = x + 4 + (w - 8) * j / n
            self.m.tube([[q, top + 1.1, 3], [q + (w - 8) / n * .96, top + 1.1, 3]], 1.35, 2.6, SMAT["tile"], (0, 1, 0), n=3, seg=8, tone=r.rand() - .3, cap=.1)
        self.beam((x - over + 1, eave + 2, 6), (x + w + over - 1, eave + 2, 6), .9, tone=-.3)

    def tower(self, x, top, w, foot=150):
        s = x * .1
        c = x + w / 2
        rnd = lambda X: 13 * np.sqrt(np.clip(1 - ((X - c) / (w * .535)) ** 2, 0, 1))
        def wall(X, Y):
            b, i = bricks(X + rnd(X) * .15, Y, 8.6 * self.plain, 5.2 * self.plain, s)
            return rnd(X) + b * 1.0 + fbm(X * .4, Y * .4, s) * .5, (i - .5) * 1.5 - .9 * smooth((Y - foot + 40) / 50)
        self.sheet(x, max(top, -60), x + w, foot, 0, "stone", wall, res=.7)
        for y in (-34, 22, 78, 134):
            if y > top:
                q = np.linspace(x - 1.4, x + w + 1.4, 22)
                self.m.tube(np.stack([q, np.full(22, y), rnd(np.clip(q, x + .1, x + w - .1)) + 1.6], 1), 1.9, None, SMAT["tile"], n=22, seg=8, caps=False, tone=.3)
        for y, l in ((-10, 0), (50, 1), (106, 0)):
            self.window(c, y, 5.2, 17, l, 14.2, arch=True)
        self.window(c, foot - 13, 8, 26, 0, 14.4, arch=True)
        self.sheet(c - 5.4, foot - 20, c + 5.4, foot, 14.9, "wood", lambda X, Y: (lambda b: (b[0] * .8, b[1] - .9))(boards(X - c, 2.7, s)), res=.5)
        # ivy that died on it
        r = np.random.RandomState(4)
        for i in range(5):
            p = [V(x + w * (.62 + .08 * i), foot - 2, 12)]
            for j in range(9):
                p.append(p[-1] + V((r.rand() - .5) * 7, -7 - r.rand() * 5, 0))
            p = np.array(p); p[:, 0] = np.clip(p[:, 0], x + 3, x + w - 2); p[:, 2] = rnd(p[:, 0]) + 1.6
            self.m.tube(p, np.linspace(.8, .2, len(p)), None, SMAT["bark"], n=24, seg=5)

    # ------------------------------------------------------------ growing things
    def tree(self, x, foot, size, seed=1, z=0., lean=0., mat="bark"):
        r = np.random.RandomState(seed)
        def grow(p, a, l, w, d):
            pts = [p]
            for i in range(3):
                a += (r.rand() - .5) * .5 + self.curl * np.sign(a + .01) * (5 - d) * .30
                pts.append(pts[-1] + V(np.sin(a), -np.cos(a), (r.rand() - .5) * .8) * l / 3)
            e = w * (.62 if d else .1)
            self.m.tube(pts, np.array([w * (1.25 if d == 5 else 1), w * .85, e]), None, SMAT[mat], n=7, seg=7, fold=(lambda u, g: 1 + .16 * np.cos(g * 3 + u * 4)) if w > 1.2 else None)
            if d == 0 or w < .25:
                return
            for i in range(2 if r.rand() < .55 else 3):
                grow(pts[-1] if i < 2 else pts[2], a + (1 if i % 2 else -1) * (.28 + r.rand() * .55) * self.spread, l * (.66 + r.rand() * .2), w * (.60 + r.rand() * .12), d - 1)
        grow(V(x, foot + 1, z), lean, size * .30, size * .050 * self.stout, 5)
        for s in (-1, 1, .3):                                  # roots
            self.m.tube([[x, foot - size * .07, z + 1], [x + s * size * .05, foot - size * .015, z + 1.5], [x + s * size * .11, foot + 1.5, z + 1.5]], np.array([size * .038, size * .025, size * .006]), None, SMAT[mat], n=6, seg=7)

    def tufts(self, x0, x1, y, n, h, z=6., seed=2, mat="grass"):
        r = np.random.RandomState(seed)
        n, h = int(n / self.plain ** 2), h * self.plain ** .5
        c = x0 + r.rand(max(1, n // 7)) * (x1 - x0)
        x = c[r.randint(len(c), size=n)] + r.randn(n) * 2.6
        x = np.clip(x, x0, x1)
        l = h * (.4 + r.rand(n)); a = r.randn(n) * .55; w = (.38 + r.rand(n) * .35) * self.plain
        t = r.rand(n) * 2 - 1
        for i in range(n):
            tip = V(x[i] + np.sin(a[i]) * l[i], y - np.cos(a[i]) * l[i], z + 1)
            mid = V(x[i] + np.sin(a[i] * .4) * l[i] * .55, y - l[i] * .55, z + 1)
            P = np.array([[[x[i] - w[i], y + .6, z], [x[i] + w[i], y + .6, z]], [mid + V(-w[i] * .7, 0, 0), mid + V(w[i] * .7, 0, 0)], [tip, tip + V(.05, 0, 0)]])
            self.m.grid(P, SMAT[mat], tone=t[i])

    def ground(self, x0, x1, y, foot, cobbled=True, s=0., wall_l=False, wall_r=False):
        """the floor's lip, then the earth under it with stones and roots in it"""
        def earth(X, Y):
            d = Y - y
            a, i = cells(X, Y, 11 * self.plain, 7.5 * self.plain, s, .95)
            b, j = cells(X, Y, 4.2, 3.2, s + 7, .95)
            big = (i > .52)
            n = fbm(X * .12, Y * .2, s)
            h = np.where(big, a * 2.6, b * .7 * (self.plain < 1.5)) + n * 1.4 * (self.plain < 1.5) + np.clip(4 - d, 0, 4) * .3
            return h, np.where(big, i * 1.6 - .1, j * .5 - .55) - d * .035
        self.sheet(x0, y + 1.5, x1, foot, 0, "earth", earth, res=.6)
        if cobbled:
            n = int((x1 - x0) / 6.4)
            r = np.random.RandomState(int(x0) + 3)
            e = np.cumsum(np.r_[0, .7 + r.rand(n) * .7]); e = x0 + (x1 - x0) * e / e[-1]
            for i in range(n):
                c, w = (e[i] + e[i + 1]) / 2, (e[i + 1] - e[i]) / 2 - .25
                self.m.ball((c, y + 2.3, 4), [w, 2.35, 3], SMAT["tile"], tone=r.rand() * 1.8 - .9, seg=10, rows=7, shape=lambda d: 1 / np.maximum(.75, (np.abs(d) ** 4).sum(-1) ** .25) * .94)
        else:
            q = np.arange(x0, x1 + 2, 2.)
            self.m.tube(np.stack([np.minimum(q, x1), y + 1.5 + .0 * q, 3 + fbm(q * .2, q * 0, s) * 2], 1), 1.5, 2.5, SMAT["tile"], (0, 1, 0), n=len(q), seg=8, tone=1.2, caps=False)

    # ------------------------------------------------------------ things lying about
    def barrel(self, x, foot, h=14, z=8):
        r = h * .36
        self.m.tube([[x, foot - h, z], [x, foot - h / 2, z], [x, foot, z]], np.array([.82, 1.05, .86]) * r, None, SMAT["wood"], n=10, seg=20, tone=np.tile(np.random.RandomState(int(x)).rand(20) * 1.4 - .7, (10, 1)), cap=.05)
        for u in (.16, .40, .74):
            self.m.tube([[x, foot - h * u - .5, z], [x, foot - h * u + .5, z]], r * (1.06 - .2 * abs(u - .5) ** 1.5), None, SMAT["iron"], n=3, seg=20, cap=.05, tone=.8)

    def crate(self, x, foot, w=13, h=11, z=7):
        self.sheet(x, foot - h, x + w, foot, z, "wood", lambda X, Y: (lambda b: (b[0] * .6, b[1] - .6))(boards(Y, 3.4, x)), res=.5)
        for a, b in (((x, foot - h), (x + w, foot - h)), ((x, foot), (x + w, foot)), ((x, foot - h), (x, foot)), ((x + w, foot - h), (x + w, foot)), ((x, foot), (x + w, foot - h))):
            self.beam((a[0], a[1], z + 1.2), (b[0], b[1], z + 1.2), .9, "wood", tone=.6)

    def wheel(self, x, y, r, z=8, mat="wood", spokes=8):
        an = np.linspace(0, 2 * np.pi, 28)
        self.m.tube(np.stack([x + np.cos(an) * r, y + np.sin(an) * r, np.full(28, z)], 1), r * .11, None, SMAT[mat], n=28, seg=8, caps=False, tone=.4)
        for a in np.linspace(0, np.pi, spokes // 2, endpoint=False) + .2:
            self.beam((x - np.cos(a) * r, y - np.sin(a) * r, z - .2), (x + np.cos(a) * r, y + np.sin(a) * r, z - .2), r * .055, mat)
        self.m.ball((x, y, z + .6), r * .2, SMAT["iron"], tone=1)

    def lantern(self, x, foot, h=34, glow=True, z=9):
        self.beam((x, foot, z), (x + .6, foot - h, z), 1.15, "wood"); self.beam((x, foot - h + 2, z), (x + 9, foot - h + .5, z), .8, "wood"); self.beam((x + 1, foot - h + 9, z), (x + 6, foot - h + 2, z), .55, "wood")
        lx, ly = x + 8, foot - h + 8
        self.beam((lx, ly - 7, z), (lx, ly - 4, z), .3, "iron")
        self.m.tube([[lx, ly - 5, z], [lx, ly - 3.2, z]], np.array([.6, 3.1]), None, SMAT["iron"], n=3, seg=6, cap=.1, tone=.5)
        self.m.tube([[lx, ly - 3, z], [lx, ly + 2.6, z]], 1.9, None, SMAT["glow" if glow else "hole"], n=3, seg=6, cap=.1)
        for s in (-1, 0, 1):
            self.beam((lx + s * 2.1, ly - 3, z + 2.2), (lx + s * 2.1, ly + 3, z + 2.2), .28, "iron")
        self.m.tube([[lx, ly + 2.8, z], [lx, ly + 3.8, z]], 2.7, None, SMAT["iron"], n=3, seg=6, cap=.1)

    def flag(self, x, foot, h, wide, tall, z=2, seed=1, mat="cloth", lean=0., pole="wood"):
        r = np.random.RandomState(seed)
        top = V(x + lean * h, foot - h, z)
        self.beam((x, foot, z), tuple(top), .9, pole, tip=.6)
        self.m.blade(top, top + V(lean * 5, -5, 0), (1, 0, 0), 1.3, .5, SMAT["iron"], outline=[(0, .5), (.35, 1), (1, 0)])
        C, R = 18, 12
        q, s = np.meshgrid(np.linspace(0, 1, C), np.linspace(0, 1, R))
        w = wide * (1 - r.rand(R)[:, None] * .35 * (s > .1)) * (1 - .4 * np.exp(-((s - .5) / .16) ** 2))
        P = np.stack([top[0] + q * w * (1 - .1 * s) - lean * s * tall, top[1] + 2 + s * tall + np.sin(q * 5 + r.rand() * 6) * tall * .10 * q + q * q * tall * .28, z + np.sin(q * 7 + s * 2 + r.rand() * 3) * wide * .13 * q], 2)
        self.m.grid(P, SMAT[mat], tone=np.cos(q * 7 + s * 2) * .9)

    def keep(self, x, h, w):
        """a broken keep, far off"""
        s = x * .1
        self.sheet(x, 146 - h, x + w, 150, 20, "stone", lambda X, Y: (lambda b: (b[0] * 1.2 + 6 * np.sqrt(np.clip(1 - ((X - x - w / 2) / (w * .55)) ** 2, 0, 1)), b[1] - .5))(bricks(X, Y, 5, 3.6, s)))
        for i in range(4):
            q = x - 1.5 + (w + 3) * i / 4
            if (i + x) % 3:
                self.block(q, 141 - h - (i * 7 % 4), q + (w + 3) / 5.4, 149 - h, 28, 4, "stone", tone=.2)
        self.m.tube([[x - 2, 148 - h, 27], [x + w + 2, 148 - h, 27]], 1.6, None, SMAT["stone"], n=3, seg=8)
        self.window(x + w / 2, 160 - h, 3.4, 11, 0, 27, arch=True)

    def siege(self, x, top, w, f):
        """the siege tower: posts, hides, ladders, wheels. Its top is a ledge"""
        near = self
        for q in (0, 1):
            z = q * 9
            for px in (x + 3, x + w / 2, x + w - 3):
                near.beam((px, f - 6, z), (px, top + 2, z), 2.1, "beam", tone=.3 if q else -.8)
            for i in range(6):
                y = top + 6 + i * 20.5
                near.beam((x - 1, y, z + 1), (x + w + 1, y + (i % 2) * .8, z + 1), 1.7, "beam", tone=.6 if q else -.8)
                if q == 0 or i in (1, 4):
                    near.beam((x + 3, y, z + .6), (x + w / 2, y + 20, z + .6), 1.2, "beam"); near.beam((x + w - 3, y, z + .6), (x + w / 2, y + 20, z + .6), 1.2, "beam")
        hide = lambda X, Y: (np.sin(X * .5 + Y * .08) * .8 + fbm(X * .15, Y * .1, 4) * 2.5, (fbm(X * .1, Y * .1, 7) - .5) * 2.4)
        for a, b, c, d in ((2, 8, 30, 27), (31, 28, 59, 47), (3, 70, 32, 88), (30, 91, 58, 109)):
            def sag(P, a=a, c=c, b=b, d=d):
                u = (P[..., 0] - x - a) / (c - a); v = (P[..., 1] - top - b) / (d - b)
                P[..., 1] += v * (np.sin(u * np.pi) * 3 + hash2(np.floor(u * 9), 1, a) * 4) - 1
                return P
            near.sheet(x + a, top + b, x + c, top + d, 11.5, "cloth" if a == 31 else "plaster", hide, fix=sag)
            for q in np.linspace(a + 1, c - 1, 5):
                near.beam((x + q, top + b - 2, 13), (x + q, top + b + 2, 13), .35, "rope")
        for s in (8, 17):
            near.beam((x + 34 + s, top + 122, 12), (x + 30 + s, top + 52, 12), .8, "wood", tone=.8)
        for i in range(11):
            y = top + 118 - i * 6.2
            near.beam((x + 41.7 - i * .36, y, 12.6), (x + 51.5 - i * .36, y, 12.6), .6, "wood", tone=1)
        near.sheet(x - 5, top, x + w + 6, top + 4.2, 13, "wood", lambda X, Y: (lambda b: (b[0], b[1] - .2))(boards(X, 5.2, 2)), res=.6)
        for q in (x + 11, x + w - 11):
            near.wheel(q, f - 9, 9.5, 14)


# ---------------------------------------------------------------- skies and what stands far off
DISC = {"gray": (226, 62, 43), "red": (41, 62, 13)}     # moon and sun: where, on the screen, and how large


def disc(kind, box, scale):
    x, y = np.meshgrid((np.arange(int(round(box[2] * scale))) + .5) / scale, (np.arange(int(round(box[3] * scale))) + .5) / scale)
    cx, cy, r = DISC[kind]
    return np.hypot(x - cx, y - cy) < r


def moon(x, y, r=43.):
    """Gray Hollow's moon, from its middle: 0 in the depth of a crater to 1 on a lit rim. The same one over every world"""
    d = np.hypot(x, y)
    n = fbm(x * .055 + 9, y * .055, 5)
    m = .90 - .52 * smooth((n - .46) * 5) - .16 * (fbm(x * .3, y * .3, 6) - .5)
    for a, b, q in ((-15, -12, 6), (12, 16, 8), (20, -14, 4), (-24, 9, 4.5), (2, -26, 3.6), (-6, 24, 5), (28, 6, 3), (-3, 3, 3.4)):
        e = np.hypot(x - a, y - b) / q
        s = ((x - a) * .7 + (y - b) * .7) / q
        m = np.where(e < 1, m - .20 - .18 * s * e, np.where(e < 1.28, m + .13, m))
    return np.clip(m * (1 - .26 * smooth((d / r - .62) * 2.6) ** 2), 0, 1)


def sky(kind, box, scale):
    """a picture of the sky as lightness 0..1, and numbers that tell its pieces apart for the glass"""
    x0, y0, w, h = box
    W, H = int(round(w * scale)), int(round(h * scale))
    x, y = np.meshgrid((np.arange(W) + .5) / scale, (np.arange(H) + .5) / scale)
    up = np.clip(y / h, 0, 1)
    cx, cy, r = DISC[kind]
    if kind == "gray":
        d = np.hypot(x - cx, y - cy)
        v = .05 + .33 * smooth(up * 1.15) ** 1.6 + .30 * np.exp(-np.clip(d - r, 0, 999) / 34)
        cl = fbm(x * .011, y * .055, 3, 5); veil = smooth((cl - .50) * 6)
        near = np.exp(-np.clip(d - r, 0, 999) / 60)
        v = v * (1 - .45 * veil) + veil * (.08 + .34 * near)
        edge = smooth((cl - .47) * 14) * (1 - smooth((cl - .55) * 12)); v = v + edge * .30 * near
        st = hash2(np.floor(x / 5), np.floor(y / 5), 9); sx, sy = hash2(np.floor(x / 5), np.floor(y / 5), 10), hash2(np.floor(x / 5), np.floor(y / 5), 11)
        ds = np.hypot(x / 5 % 1 - .2 - .6 * sx, y / 5 % 1 - .2 - .6 * sy) * 5
        v = np.where((st > .955) & (ds < .35 + .5 * (st > .985)) & (d > r + 10) & (veil < .4), .55 + .45 * (st > .975), v)
        # the moon: seas, and craters with a lit rim
        n = fbm((x - cx) * .055 + 9, (y - cy) * .055, 5)
        m = .93 - .34 * smooth((n - .46) * 5) - .10 * (fbm(x * .3, y * .3, 6) - .5)
        for i, (a, b, q) in enumerate([(-15, -12, 6), (12, 16, 8), (20, -14, 4), (-24, 9, 4.5), (2, -26, 3.6), (-6, 24, 5), (28, 6, 3), (-3, 3, 3.4)]):
            e = np.hypot(x - cx - a, y - cy - b) / q
            s = ((x - cx - a) * .7 + (y - cy - b) * .7) / q
            m = np.where(e < 1, m - .13 - .12 * s * e, np.where(e < 1.28, m + .09, m))
        m = m * (1 - .30 * smooth((d / r - .62) * 2.6) ** 2)
        disc = smooth((r - d) * 1.4 + .5)
        thin = np.clip(veil * smooth((y - cy + 6) / 26), 0, 1)
        v = v * (1 - disc) + disc * (m * (1 - thin * .75) + thin * .2)
        ang = np.arctan2(y - cy, x - cx)
        pid = np.where(d < r, 1 + np.floor((ang + np.pi) / (np.pi / 4)) + 10 * (d < r * .5), 100 + np.floor((ang + np.pi + np.floor(d / 38) * .3) / (np.pi / 9)) + 100 * np.floor(d / 38))
    else:
        d = np.hypot(x - cx, y - cy)
        v = .27 + .47 * smooth(up * 1.35) ** 1.0 + .45 * np.exp(-np.clip(d - r, 0, 999) / 34)
        cl = fbm(x * .009 + .3 * fbm(x * .02, y * .1, 2), y * .085, 12, 5)
        band = smooth((cl - .50) * 7)
        under = smooth((fbm(x * .009 + .3 * fbm(x * .02, y * .1, 2), (y + 3.0) * .085, 12, 5) - .50) * 7)
        v = v - band * .15 * (1 - .5 * up) + np.clip(under - band, 0, 1) * .20 + np.clip(band - under, 0, 1) * -.05
        smoke = 0
        for sx_, w_, s_ in ((118, 9, 1), (262, 12, 2), (345, 8, 3)):              # smoke from what still burns
            c = sx_ + (150 - y) * .42 + (fbm(y * .03, y * 0 + s_, s_) - .5) * 40
            wd = np.maximum(2, w_ * (.35 + (150 - y) / 110))
            smoke = np.maximum(smoke, smooth(1.2 - np.abs(x - c) / wd - .9 * fbm(x * .07, y * .07, s_ + 5)) * smooth((158 - y) / 20) * .8)
        v = v * (1 - .55 * smoke) + smoke * .09
        disc = smooth((r - d) * 1.4 + .5)
        v = v * (1 - disc) + disc * (.99 - .12 * smooth((y - cy) / r))
        ang = np.arctan2(y - cy, x - cx)
        pid = np.where(d < r, 1, 100 + np.floor((ang + np.pi + np.floor(d / 44) * .25) / (np.pi / 12)) + 100 * np.floor(d / 44))
    return np.clip(v, 0, 1), pid.astype(int)


def hills(p, x0, x1, base, amp, foot, s, mat="hill", rough=.02, peaks=True):
    if hasattr(p, "hills"):
        return p.hills(x0, x1, base, amp, foot, s, mat, rough, peaks)
    nx = int((x1 - x0) / 1.4)
    x = np.linspace(x0, x1, nx)
    q = fbm(x * rough, x * 0, s, 5)
    ridge = 1 - np.abs(fbm(x * rough * 1.6, x * 0 + 3, s, 5) * 2 - 1) if peaks else q
    y = base - amp * (ridge ** 1.6 * 1.1 if peaks else q)
    v = np.linspace(0, 1, 60)[:, None]
    X = np.broadcast_to(x, (60, nx)).copy(); Y = lerp(y, foot, v)
    n = 1 - np.abs(fbm(X * rough * 3.2 + v * 1.2, Y * rough * 2.2, s + 2, 5) * 2 - 1)
    P = np.stack([X, Y, n * amp * .85 + v * 26], 2)
    t = (n - .55) * 2.2 + (1.4 * smooth((.30 - v) * 5) * smooth((n - .5) * 5) if peaks else 0) - v * .5
    p.m.grid(P, SMAT[mat], tone=t)


def gray(crook=0., plain=1., kind=None):
    """Gray Hollow, between the houses and the bell tower. [(name, place, how much mist, toward what)]"""
    Place = kind or globals()["Place"]
    far = Place(0, 1, plain); hills(far, 880, 1290, 122, 58, 152, 9.3, rough=.013)
    wood = Place(0, 2, plain); hills(wood, 880, 1290, 128, 16, 152, 8.1, "bark", .05, False)
    r = np.random.RandomState(3)
    for i in range(26):
        x = 885 + i * 15.5 + r.rand() * 8
        h = 15 + r.rand() * 15
        for j in range(5):                                       # firs
            y = 131 - h * j / 5; w = h * .24 * (1 - j / 5.6)
            wood.m.tube([[x, y - h * .30, 20], [x, y, 20]], np.array([.1, w]), None, SMAT["bark"], n=4, seg=9, cap=.05, tone=.5, fold=lambda u, a: 1 + .25 * np.cos(a * 4) * u)
    mid = Place(crook * .7, 3, plain)
    mid.sheet(880, 139, 1290, 152, -4, "earth", lambda X, Y: fbm(X * .2, Y * .3, 5) * 2)
    mid.house(1036, 92, 34, 141, 1, .5); mid.house(1180, 98, 30, 141, 0, .4); mid.house(938, 100, 26, 141, 1, .3)
    mid.tree(1086, 143, 58, 11); mid.tree(1022, 143, 46, 5, lean=-.1); mid.tree(1203, 142, 50, 21)
    for i in range(9):                                           # a fence between them
        x = 1036 + i * 7.6
        mid.beam((x, 143, 14), (x + (i * 37 % 5 - 2) * .3, 131 - (i * 53 % 4), 14), 1.0, "wood")
    mid.beam((1034, 136, 13), (1100, 134.5, 13), .7, "wood"); mid.beam((1034, 140, 13), (1100, 139.5, 13), .7, "wood")
    near = Place(crook, 4, plain)
    near.house(876, 56, 62, 150, 0, .2); near.house(966, -22, 64, 150, 1, .30, sign=True); near.house(1100, 0, 74, 150, 0, .28)
    near.tower(1216, -118, 48); near.house(1260, -18, 90, 150, 1, .3)
    near.barrel(1093, 150, 15); near.barrel(1084, 150, 12, 10); near.crate(1058, 150); near.crate(1062, 139, 9, 8, 5)
    near.wheel(1184, 141, 9); near.barrel(952, 150, 14)
    # washing across the lane
    p = curve([[1030, 62, 6], [1064, 71, 6], [1100, 60, 6]], 20)
    near.m.tube(p, .35, None, SMAT["rope"], n=20, seg=5)
    for i, (k, l, w) in enumerate(((4, 15, 9), (8, 19, 11), (13, 13, 8))):
        q, s = np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 1, 9))
        near.m.grid(np.stack([p[k][0] + q * w + s * 1.5, p[k][1] + .3 + s * l * (1 + .08 * np.sin(q * 6)), 7 + np.sin(q * 6 + i) * 1.4 * (.4 + s)], 2), SMAT["cloth"], tone=np.cos(q * 6 + i))
    near.ground(880, 1290, 150, 184, True, 1.)
    near.tufts(880, 1290, 151, 420, 6.5)
    return [("far", far, .60, .40), ("wood", wood, .52, .28), ("mid", mid, .50, .22), ("near", near, .0, 0)]


def red(crook=0., plain=1., kind=None):
    """The Red Kingdom by the siege tower: the ditch, the rampart and the field behind."""
    Place = kind or globals()["Place"]
    far = Place(0, 1, plain); hills(far, 2200, 2610, 132, 34, 155, 6.3, "hill", .016)
    for x, h, w in ((2372, 96, 17), (2480, 104, 22), (2246, 78, 15)):  # broken keeps
        far.keep(x, h, w)
    mid = Place(0, 2, plain); hills(mid, 2200, 2610, 137, 12, 156, 3.3, "earth", .03, False)
    for x, s in ((2236, 1), (2532, -1)):                          # great slings, one arm up
        f = 134
        mid.beam((x - 14, f, 20), (x - 2, f - 28, 20), 1.7, "wood"); mid.beam((x + 12, f, 20), (x, f - 28, 20), 1.7, "wood"); mid.beam((x - 16, f - 1, 21), (x + 16, f - 1, 21), 1.9, "wood")
        mid.beam((x - 9, f - 12, 22), (x + 7, f - 12, 22), 1.2, "wood"); mid.beam((x + s * 13, f - 13, 23), (x - s * 24, f - 56, 23), 1.7, "wood", tip=.8)
        mid.sheet(x + s * 13 - 5, f - 15, x + s * 13 + 5, f - 5, 24, "wood", lambda X, Y: boards(Y, 3, 1)[0]); mid.m.tube(curve([[x - s * 24, f - 56, 23], [x - s * 27, f - 44, 23], [x - s * 25, f - 36, 23]], 8), .4, None, SMAT["rope"], n=8, seg=5); mid.m.ball((x - s * 25, f - 34, 23), 2.6, SMAT["stone"])
    r = np.random.RandomState(5)
    for i in range(13):
        x = 2218 + i * 30 + r.rand() * 14
        mid.flag(x, 138, 24 + r.rand() * 26, 12 + r.rand() * 8, 11 + r.rand() * 6, 25, i, lean=(r.rand() - .5) * .3)
    for i in range(34):                                           # stakes and spears left standing
        x = 2210 + r.rand() * 390; a = (r.rand() - .5) * 1.1; l = 9 + r.rand() * 12
        mid.beam((x, 139, 26), (x + np.sin(a) * l, 139 - np.cos(a) * l, 26), .6, "wood", tip=.2)
    near = Place(0, 3, plain)
    near.tree(2272, 151, 88, 14, -6)
    near.siege(2300, 20, 60, 150)
    # the rampart: earth held by stakes, its lip where the level has it
    near.ground(2200, 2362, 150, 184, False, 2.)
    near.ground(2360, 2620, 124, 184, False, 5.)
    for i in range(4):
        near.beam((2360.8 + i * .2, 124 + i * 6.5, 6 + i), (2360.8, 131 + i * 6.5, 6 + i), 1.6, "beam", tone=.5)
    r = np.random.RandomState(8)
    for i in range(27):
        q = 2364 + i * 9.6
        near.beam((q, 137, 7), (q + r.rand() - .5, 152 + r.rand() * 5, 7), 1.7, "beam", tone=r.rand() * 1.4 - .5)
    near.beam((2362, 140, 9), (2620, 139, 9), 1.2, "wood", tone=.5); near.beam((2362, 148, 9), (2620, 149, 9), 1.2, "wood", tone=.2)
    # the shed cut into nothing: a lean-to with a barred door
    sx = 2470
    near.sheet(sx - 11, 92, sx + 11, 124, 0, "hole", res=4)
    for q in (-12, 12):
        near.beam((sx + q, 124, 5), (sx + q, 88 + (q > 0) * 3, 5), 1.9, "beam", tone=.4)
    for q in np.linspace(-8, 8, 6):
        near.beam((sx + q, 124, 3), (sx + q, 92, 3), .7, "iron", tone=1.2)
    for y in (99, 112):
        near.beam((sx - 11, y, 4), (sx + 11, y, 4), .9, "iron", tone=1)
    near.sheet(sx - 17, 84, sx + 17, 91, 8, "wood", lambda X, Y: (lambda b: (b[0] + (Y - 84) * .6, b[1] - .3))(boards(X, 4.3, 3)), res=.6, fix=lambda P: P + V(0, .09, 0) * (P[..., :1] - sx))
    near.lantern(2440, 124, 36)
    # what the field left: stakes, shields, a helm, bones
    for q in (2536, 2560, 2584):
        for a in (-.75, .75):
            near.beam((q - np.sin(a) * 9, 125, 5 + a), (q + np.sin(a) * 9, 125 - 17, 5 + a), 1.1, "wood", tone=.4, tip=.2)
        near.beam((q - 14, 117, 5), (q + 14, 116, 5), .9, "wood")
    for x_, a in ((2392, .35), (2508, -.3), (2262, .5), (2290, -.2)):
        g = 124 if x_ > 2360 else 150
        near.beam((x_, g + 1, 3), (x_ + np.sin(a) * 30, g - np.cos(a) * 30, 3), .7, "wood", tip=.5)
        near.m.blade((x_ + np.sin(a) * 29, g - np.cos(a) * 29, 3), (x_ + np.sin(a) * 37, g - np.cos(a) * 37, 3), (np.cos(a), np.sin(a), 0), 1.6, .5, SMAT["iron"], outline=[(0, .4), (.3, 1), (1, 0)], tone=1.5)
    for x_, g in ((2418, 124), (2250, 150)):
        near.m.ball((x_, g - 5, 6), [7, 7.4, 2.2], SMAT["wood"], tone=.5); near.m.ball((x_, g - 5, 8), [2, 2, 1.4], SMAT["iron"], tone=1.6)
        an = np.linspace(0, 2 * np.pi, 24); near.m.tube(np.stack([x_ + np.cos(an) * 7, g - 5 + np.sin(an) * 7.4, 6.6 + 0 * an], 1), .8, None, SMAT["iron"], n=24, seg=6, caps=False, tone=1)
    near.flag(2350 + 162, 124, 58, 26, 19, -2, 6, lean=.08)
    near.tufts(2200, 2360, 151, 170, 6, seed=4); near.tufts(2361, 2620, 125, 260, 6, seed=5)
    return [("far", far, .62, .50), ("mid", mid, .46, .40), ("near", near, 0., 0)]


SCENES = {"gray": dict(make=gray, box=(889, -36, 384, 216), light=(.55, -.75, .62)), "red": dict(make=red, box=(2214, -36, 384, 216), light=(-.62, -.62, .62))}
