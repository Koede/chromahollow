"""The fourth set of looks, from 19 on: things made by hand and set before a camera. Clay for two of them, felt, yarn and
card for the third. Here the material is the look: everything is thick, no edge is sharp, and every held pose is pressed
again by hand, so the thumbprints move from one to the next. Registers itself in looks.LOOKS."""
import numpy as np
import free, geom, shapes, scenery as S
from scenery import SMAT, fbm
from geom import V, unit, lerp, smooth, curve, Mesh
from body import MATS, MAT
from looks import LOOKS, _ramp, _b, blur, down, shift, hollow, noise, base, behind, SHINY
from free import rgb, MOON, SHOW, out, hush


class Lump(Mesh):
    """a mesh of soft stuff: nothing thinner than a finger can roll it, and every sheet has a thick round rim"""
    least, rim = .62, .55

    def tube(self, path, ra, rb=None, mat=0, side=(0, 0, 1), n=14, seg=18, part=None, tone=None, caps=True, fold=None, flat=False, twist=0., cap=.8):
        big = float(np.max(ra)); k = self.least
        ra = np.maximum(ra, min(k, big * 1.6) if big < k else k * .8)
        rb = None if rb is None else np.maximum(rb, k * .8)
        if flat:                                                # a squared beam becomes a rolled coil
            flat, twist, n = False, 0., max(n, 6)
            seg = 10 if tone is None or not np.ndim(tone) else seg
        return Mesh.tube(self, path, ra, rb, mat, side, n, max(seg, 10) if not np.ndim(tone) else seg, part, tone, caps, fold, flat, twist, max(cap, .7) if caps else cap)

    def grid(self, P, mat, part=None, tone=None, wrap=False, flat=False):
        part = Mesh.grid(self, P, mat, part, tone, wrap, flat)
        if not wrap and not flat and min(P.shape[:2]) > 2 and self.rim:
            e = np.concatenate([P[0], P[1:, -1], P[-1, -2::-1], P[-2:0:-1, 0]])
            l = np.linalg.norm(np.diff(e, axis=0), axis=1).sum()
            if l > 4:
                q = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.concatenate([e, e[:1]]), axis=0), axis=1))]
                u = np.linspace(0, q[-1], max(12, min(400, int(q[-1] / 1.1)))); c = np.concatenate([e, e[:1]])
                c = np.stack([np.interp(u, q, c[:, i]) for i in range(3)], 1)
                Mesh.tube(self, c, self.rim, None, mat, (0, 0, 1), len(c), 8, part, 0. if tone is None else float(np.mean(tone)), False)
        return part

    def blade(self, base, tip, wide, half, thick, mat, part=None, outline=None, tone=0.):
        """rolled out flat, with a round edge"""
        base, tip = np.asarray(base, float), np.asarray(tip, float)
        a, h = np.array(outline or [(0, 1), (.8, .8), (1, 0)], float).T
        u = np.linspace(0, 1, 16); w = np.interp(u, a, np.maximum(h, .22)) * max(half, self.least * 1.5)
        return Mesh.tube(self, lerp(base, tip, u[:, None]), w, np.maximum(w * .42, max(thick, self.least * .8)), mat, wide, 16, 16, part, tone, True, None, False, 0., .6)

    def slab(self, outline, o, x, y, thick, mat, tone=0.):
        """a flat shape cut from a rolled sheet, its edge gone round"""
        q = np.asarray(outline, float); x, y = np.asarray(x, float), np.asarray(y, float); z = unit(np.cross(x, y))
        q = curve(np.concatenate([q, q[:1]]), len(q) * 6)[:-1]; q = (q + np.roll(q, 1, 0) + np.roll(q, -1, 0)) / 3
        c = q.mean(0); t = max(thick, self.least); part = self.part()
        for s in (1, -1):
            rows = [o + (c + (q - c) * r)[:, :1] * x + (c + (q - c) * r)[:, 1:] * y + z * s * t * h for r, h in ((1, 0), (.985, .45), (.93, .8), (.82, 1.), (.4, 1.1), (.001, 1.12))]
            Mesh.grid(self, np.array(rows), mat, part, tone, wrap=True)
        return part


# ---------------------------------------------------------------- what a hand leaves in clay
_press = {}


def press(seed, n=1100, cell=4.):
    """a square of clay as a hand leaves it (heights): thumb dents, the whorls of a thumb, a nail's scratch. It repeats at its edges."""
    if seed in _press:
        return _press[seed]
    r = np.random.RandomState(seed); s = n / 110.                # samples to a game pixel: 110 of them across
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / s
    h = np.zeros((n, n), np.float32); line = np.zeros((n, n), np.float32); own = np.zeros((n, n), np.float32)
    wrapd = lambda d: (d + 55) % 110 - 55
    wob = sum(np.sin(2 * np.pi * (a * x + b * y) / 110 + c) * k for a, b, c, k in ((2, 3, 1, .5), (-4, 3, 2, .4), (7, -5, 3, .25), (9, 8, 4, .2)))
    for i in range(300):
        cx, cy, an = r.rand() * 110, r.rand() * 110, r.rand() * 6.28
        dx, dy = wrapd(x - cx), wrapd(y - cy)
        rx, ry = 2.2 + r.rand() * 1.9, 3.2 + r.rand() * 2.6
        near = (np.abs(dx) < 7) & (np.abs(dy) < 7)
        u, v = dx[near] * np.cos(an) + dy[near] * np.sin(an), -dx[near] * np.sin(an) + dy[near] * np.cos(an)
        e = np.hypot(u / rx, v / ry); w = smooth((1 - e) * 2.2)
        h[near] = h[near] - w * (.12 + .30 * r.rand())
        if i % 5 in (0, 2):
            at = r.rand() * 4 - 1.                               # mostly the arches of a print, seldom its middle
            loop = np.hypot(u * 1.1, np.where(v > at, (v - at) * .35, (v - at) * .9)) + wob[near] * .30
            q = np.sin(loop * 2 * np.pi / .78)
            line[near] = line[near] * (1 - w) + q * w; own[near] = np.maximum(own[near], w)
    for i in range(26):                                          # nail and tool
        cx, cy, an, l = r.rand() * 110, r.rand() * 110, r.rand() * 6.28, 1.5 + r.rand() * 4
        dx, dy = wrapd(x - cx), wrapd(y - cy)
        u, v = dx * np.cos(an) + dy * np.sin(an), -dx * np.sin(an) + dy * np.cos(an)
        h -= .16 * np.exp(-(v / .22) ** 2) * smooth((l - np.abs(u)) * 1.5)
    grain = r.rand(n, n).astype(np.float32); grain = blur(grain, 1) - .5
    pits = (blur((r.rand(n, n) > .9985).astype(np.float32), 1) * 9).clip(0, 1)
    _press[seed] = (h, line * own, grain * .5 - pits * .35)
    return _press[seed]


def sample(tex, x, y):
    n = tex.shape[0]; s = n / 110.
    i, j = (y * s) % n, (x * s) % n
    i0, j0 = i.astype(int) % n, j.astype(int) % n; fi, fj = i - np.floor(i), j - np.floor(j)
    a = lambda p, q: tex[(i0 + p) % n, (j0 + q) % n]
    return (a(0, 0) * (1 - fj) + a(0, 1) * fj) * (1 - fi) + (a(1, 0) * (1 - fj) + a(1, 1) * fj) * fi


def soften(G, r):
    """seams between pieces pressed shut: normals run together where two surfaces nearly touch"""
    h = G["hit"].astype(np.float32); s = G["scale"]
    w = blur(h, r) + 1e-6
    z = blur(np.where(G["hit"], G["z"], 0), r) / w
    n = np.stack([blur(G["n"][..., i] * h, r) for i in range(3)], -1) / w[..., None]
    k = np.exp(-(np.abs(z - G["z"]) / (r / s * 1.1)) ** 2)[..., None] * .8
    return unit(G["n"] * (1 - k) + n * k)


def bump(G, X, Y, seed, dents=1., prints=1., grain=1., N=None):
    """the marks of the hand, as a turned normal; every piece gets its own place in the square of clay"""
    s = G["scale"]; hit = G["hit"]
    p = G["p"].astype(np.int64)
    ox, oy = (p * 37.31 + seed * 17.7) % 110, (p * 71.17 + seed * 5.3) % 110
    d, l, g = press(5 + seed % 3)
    hgt = sample(d, X + ox, Y + oy) * 1.5 * dents + sample(l, X + ox, Y + oy) * .050 * prints + sample(g, X * 1.0 + ox, Y + oy) * .10 * grain
    gy, gx = np.gradient(hgt * s)
    edge = shift(p, 1, 0, 0) != p; edge |= shift(p, 0, 1, 0) != p; edge |= shift(p, -1, 0, 0) != p; edge |= shift(p, 0, -1, 0) != p
    gx, gy = np.where(edge, 0, gx).clip(-.9, .9), np.where(edge, 0, gy).clip(-.9, .9)
    n = (G["n"] if N is None else N) + np.stack([-gx, -gy, 0 * gx], -1)
    return unit(n), hgt


# the lamps of the set: a broad one to one side, a cooler sheet of light opposite, one behind
SET = {
    "gray": dict(key=V(1.10, 1.07, 1.0), fill=V(.30, .33, .40), back=V(.80, .88, 1.0), floor=V(.12, .12, .12)),
    "red": dict(key=V(1.12, 1.0, .95), fill=V(.38, .20, .30), back=V(1.0, .60, .58), floor=V(.26, .06, .08)),
}


def studio(G, N, alb, L, lamps, shiny, key=1., fill=1., back=.5, gloss=.16, ao=(1.2, 3.5, 9.)):
    """soft light on clay: a wrapped key, bounce from the ground, dark where pieces meet, a dull broad shine"""
    s = G["scale"]; l = unit(np.asarray(L, float))
    nl = (N * l).sum(2)
    sh = blur(G["shade"], max(1, int(s * .35)))
    d = np.clip((nl + .28) / 1.28, 0, 1) * (1 - sh)
    occ = 1.
    for r, k in zip(ao, (.42, .38, .30)):
        occ = occ * (1 - k * hollow(G, s * r))
    f = unit(V(-l[0], -.25, .75)); fl = np.clip((N * f).sum(2) * .5 + .5, 0, 1)
    up_ = np.clip(N[..., 1] * .5 + .5, 0, 1) ** 2
    b = unit(V(-np.sign(l[0]) * .9, -.45, -.28)); rim = np.clip((N * b).sum(2) + .12, 0, 1) ** 1.6
    h = unit(l + V(0, 0, 1)); sp = np.clip((N * h).sum(2), 0, 1)
    sheen = (sp ** 9 * .55 + sp ** 42 * .8) * (1 - sh) * occ
    e = lambda a: np.asarray(a)[..., None]
    light = e(d * key) * lamps["key"] + e(fl * occ * fill) * lamps["fill"] + e(up_ * occ) * lamps["floor"]
    # light creeps a little way into clay, so its shadows are never quite dead
    warm = e(np.exp(-((nl - .02) / .22) ** 2) * (1 - sh) * .10)
    col = alb * (light + warm) * e(.30 + .70 * occ) + e(rim * back * occ) * lamps["back"] * (.25 + alb * .8)
    return col + e(sheen * np.where(shiny, gloss * 3.2, gloss)) * lamps["key"]


def tones(c, k=1.12):
    """keeps bright clay from burning out"""
    return np.where(c < .6, c, .6 + (1 - np.exp(-(c - .6) / .4 * k)) * .4)


CLAY = {k: dict(v) for k, v in free.TONES.items()}
CLAY["iris"].update(hood=.40, cloak=.33, tunic=.56, sleeve=.50, pants=.42, leather=.27, boot=.24, wrap=.66, hair=.13, axe=.46, scarf=.93, skin=.94, wood=.30, steel=.74, blade=.92, lining=.15)
CLAY["pike"].update(cloak=.30, tunic=.40, sleeve=.46, pants=.30, leather=.24, boot=.20, plate=.56, steel=.72, banner=.62, wood=.40)
CLAY["bearer"].update(hood=.42, cloak=.32, lining=.16, scarf=.66, tunic=.40, sleeve=.40, leather=.26, pants=.30, boot=.22, plate=.50, steel=.74, banner=.62, wood=.38)
CLAY["drummer"].update(cloak=.50, tunic=.34, pants=.30, drum=.56, boot=.22)


def held(G):
    """a number of its own for every held pose"""
    return int(G.get("held", 0))


def clay(tone=1., foes=1., key=1., fill=1., back=.5, gloss=.16, prints=1., dents=1., ramps=None, lamps=SET):
    def paint(G, kind, L):
        sc, s = G["scene"], G["scale"]; k = int(round(s / G["px"]))
        H, W = G["hit"].shape; x0, y0 = G["box"][:2]
        X, Y = np.meshgrid((np.arange(W) + .5) / s + x0, (np.arange(H) + .5) / s + y0)
        N = soften(G, max(2, int(s * .55)))
        N, hgt = bump(G, X, Y, held(G) + {"iris": 0, "pike": 11, "bearer": 23, "drummer": 37}[kind], dents, prints)
        b = base(G, kind, CLAY) * (1 + .07 * np.clip(hgt * 2, -1, 1)) * tone
        if kind != "iris" and sc == "red":                      # red on red: they need the light more than she does
            b = np.where(b > .05, np.minimum(np.maximum(b, .64), b * foes + .03), b)
        r = (ramps or {}).get("iris" if kind == "iris" else sc if kind != "drummer" else "red") or free.ramp_for(kind, "red" if kind != "iris" else sc)
        alb = r(np.clip(b, 0, 1)) * free.tint(G, kind, .8)
        shiny = np.isin(G["m"], list(SHINY))
        col = tones(studio(G, N, alb, L, lamps[sc], shiny, key, fill, back * (1.5 if kind != "iris" and sc == "red" else 1.), gloss))
        eye = G["m"] == MAT["eye"]
        col = np.where(eye[..., None], np.maximum(col, .92) if kind != "drummer" else col * .5, col)
        o = out(col, G["hit"].astype(float), k)
        if kind == "iris":
            o = hush(o, .5 if sc == "red" else 1.)
        return ground_shadow(G, o)
    return paint


def ground_shadow(G, o):
    """where it stands, the light does not reach"""
    px = G["px"]; H, W = o.shape[:2]; x0, y0 = G["box"][:2]
    low = o[int((-6 - y0) * px):int((1 - y0) * px), :, 3].max(0)
    if low.max() < .3:
        return o
    w = blur(low[None].repeat(3, 0), int(px * 2.2))[1]
    y = (np.arange(H) + .5) / px + y0
    a = np.clip(w, 0, 1)[None] * np.exp(-((y - .4) / 1.7) ** 2)[:, None] * .62
    c = np.array([.05, .02, .04]) if G["scene"] == "red" else np.array([.03, .03, .05])
    t = o[..., 3] + a * (1 - o[..., 3])
    o[..., :3] = (o[..., :3] * o[..., 3:] + c * (a * (1 - o[..., 3]))[..., None]) / np.maximum(t, 1e-6)[..., None]; o[..., 3] = t
    return o


PUDGY = dict(heads=3.7, leg=.36, arm=.36, hand=.056, foot=.190, upper=.050, fore=.052, wrist=.044, thigh=.070, knee=.062, calf=.066, ankle=.054, shoulder=.122, chest=.110, waist=.112, hip=.118, neck=.036,
             eyes=1.45, hooded=1.06, peak=1.25, drop=.92, cloak=1.25, muffle=1.55, hemline=1.05, arms_=1.7, fold=.28, crease=0., mesh=Lump, toy=True)


def build(b, pike, bearer, drummer):
    return _b(b, pike=dict(hemline=1., **pike), bearer=dict(hemline=1., **bearer), drummer=dict(stoop=0., crouch=0., hemline=1., **drummer))


# ---------------------------------------------------------------- a village rolled, pinched and stacked
class Dough(shapes.Round):
    curl, spread, stout, mesh = .42, .9, 1.7, Lump
    top_ = "round"; pellet = (10.5, 9.); belly = .18; stoop_ = 5.; rows_ = 4

    def lumps(self, X, Y, s, k=1.):
        return (fbm(X * .07, Y * .07, s) - .5) * 5.2 * k

    def house(self, x, top, w, foot=150, k=0, lit=.25, sign=False):
        r = np.random.RandomState(int(x) + 5); s = x * .13; c = x + w / 2; lean = (r.rand() - .5) * 2 * self.stoop_
        def fix(P):
            u = np.clip((P[..., 1] - top) / (foot - top), 0, 1)
            P[..., 0] = c + (P[..., 0] - c) * (.90 + self.belly * np.sin(u ** 1.2 * np.pi)) + lean * np.sin(u * np.pi * (1 if self.stoop_ < 6 else 1.6))
            return P
        at = lambda px, py: tuple(fix(np.array([[[px, py, 0.]]]))[0, 0][:2])
        rnd = lambda X: 13 * np.sqrt(np.clip(1 - ((X - c) / (w * .53)) ** 2, 0, 1))
        self.sheet(x, top + 7, x + w, foot, 0, "plaster", lambda X, Y: (rnd(X) + self.lumps(X, Y, s), (fbm(X * .05, Y * .06, s + 4) - .5) * .9), fix=fix)
        n = max(4, int(w / 9.5))
        for i in range(n):                                       # a footing of pebbles
            q = at(x + w * (i + .5) / n, foot - 3)
            self.m.ball((q[0], foot - 3.4 - r.rand() * 1.4, rnd(q[0]) + 2), [w / n * .56, 4.2 + r.rand(), 3.6], SMAT["stone"], tone=r.rand() * 1.4 - .7, seg=16, rows=12)
        B = lambda pts, q, t=0.: self.m.tube(curve([[*at(a, b), rnd(at(a, b)[0]) + 2.0] for a, b in pts], 14), q, None, SMAT["beam"], n=14, seg=12, tone=t, fold=lambda u, a: 1 + .10 * np.sin(u * 19 + a + s))
        H = foot - top; rows = max(1, int(round((H - 34) / 50)))
        for i in range(1, rows):
            y = top + 26 + (H - 36) * i / rows
            B([(x + 2, y + r.rand() * 4), (c, y + 2), (x + w - 2, y - r.rand() * 4)], 2.5, .5)
        for i in range(rows):
            y0 = top + 26 + (H - 36) * i / rows; h = (H - 36) / rows
            for j in (0, 1):
                if (i == rows - 1 and j == k % 2) or r.rand() < .12:
                    continue
                q = at(x + w * (.27 if j == 0 else .74), y0 + h * .46)
                self.opening(*q, 11.5 if self.top_ == "round" else 9.5, 16 if self.top_ == "round" else 24, rnd(q[0]) + 1.6, r.rand() < lit + .25, self.top_, "tile", 2.0)
        q = at(x + w * (.28 if k % 2 == 0 else .72), foot - 13)
        self.opening(q[0], foot - 14, 16, 28, rnd(q[0]) + 2.4, False, self.top_, "tile", 2.4, False)
        for i in range(4):
            self.m.tube([[q[0] - 5.4 + i * 3.6, foot - (21 if i in (0, 3) else 25), rnd(q[0]) + 3.6], [q[0] - 5.4 + i * 3.6, foot - 1, rnd(q[0]) + 3.6]], 1.9, 1.3, SMAT["wood"], n=6, seg=12, tone=(i % 2) * .6 - .2)
        self.m.ball((q[0] + 5, foot - 12, rnd(q[0]) + 6), 1.5, SMAT["bone"])
        px = x + w * (.74 if k % 2 == 0 else .24); l = (r.rand() - .5) * 9
        for i in range(4):                                       # a chimney of squashed balls
            self.m.ball((px + l * i / 4, top + 1 - i * 5.6, -10), [6.4 - i * .5, 3.8, 6], SMAT["stone"], tone=r.rand() - .5, seg=18, rows=12)
        self.roof(x, top, w, top + 24, s)
        if sign:
            self.beam((x + w - 2, top + 48, 8), (x + w + 13, top + 45, 8), 1.4, "iron"); self.m.ball((x + w + 9, top + 55, 8), [6.6, 6.6, 2.2], SMAT["wood"], tone=.4); self.m.ball((x + w + 9, top + 55, 10.4), [2.2, 2.8, 1.], SMAT["bone"])

    def roof(self, x, top, w, eave, s, over=11, mat="roof"):
        """rows of clay pressed flat between two fingers, the upper lapped over the lower"""
        r = np.random.RandomState(int(x) + 9); pw, ph = self.pellet; m = self.rows_
        for i in range(m - 1, -1, -1):
            u = (i + .5) / m; a, b = lerp(x + 2, x - over, u), lerp(x + w - 2, x + w + over, u)
            y = lerp(top + 2, eave, u); n = max(3, int(round((b - a) / pw)))
            for j in range(-(i % 2), n):
                q = a + (b - a) * (j + .5 + .5 * (i % 2)) / n
                if q < a - pw * .3 or q > b + pw * .3:
                    continue
                t = (q - x - w / 2) / (w / 2 + over)
                z = 14 * np.sqrt(max(0, 1 - (t * .92) ** 2)) + (m - i) * .7 + u * 4
                an = .10 * (r.rand() - .5) - t * .16
                self.m.ball((q, y + 1.2 * r.rand() + 1.2 * (1 - t * t), z), [(b - a) / n * .62, ph * (.80 + .12 * r.rand()), 1.15], SMAT[mat], np.array([[np.cos(an), np.sin(an), 0], [-np.sin(an), np.cos(an), -.16], [0, .16, 1]]), tone=r.rand() * 1.7 - .8, seg=18, rows=12)
        q = np.linspace(x - 1, x + w + 1, max(6, int(w / 4)))    # the line she runs along
        self.m.tube(np.stack([q, 0 * q + top + 2.2, 14 + 1.2 * np.sin(q * .3 + s)], 1), 2.2, 3.4, SMAT["tile"], (0, 1, 0), n=len(q), seg=14, tone=.8 + .3 * np.sin(q * .21 + s)[:, None] * np.ones((1, 14)), cap=.6)

    def tower(self, x, top, w, foot=150):
        c, s = x + w / 2, x * .1; r = np.random.RandomState(6)
        rnd = lambda X: 15 * np.sqrt(np.clip(1 - ((X - c) / (w * .56)) ** 2, 0, 1))
        self.sheet(x + 2, max(top, -60), x + w - 2, foot, -2, "stone", lambda X, Y: (rnd(X), 0 * X - 1.4))
        y, i = foot - 5, 0
        while y > -52:
            n = 4 + (i % 2); q = x + (0 if i % 2 else w / 9.); hh = 5.2 + r.rand() * .9
            for j in range(n):
                X = x + w * ((j + .5) / n if n == 5 else (j + 1) / (n + 1) * 1.04 - .02)
                self.m.ball((X + r.rand() - .5, y + r.rand() * .8, rnd(X) - .6), [w / n * .545, hh, 3.8], SMAT["stone"], tone=r.rand() * 1.8 - .9, seg=16, rows=12)
            y -= hh * 1.72; i += 1
        for y in (-8, 52, 104):
            self.opening(c + (3 if y == 52 else -3), y, 13, 21 if self.top_ == "round" else 28, 18.5, y == 52, self.top_, "tile", 2.6)
        self.opening(c, foot - 16, 21, 32, 18.8, False, self.top_, "tile", 3.0, False)
        for i in range(4):
            self.m.tube([[c - 7.2 + i * 4.8, foot - (25 if i in (0, 3) else 29), 20], [c - 7.2 + i * 4.8, foot - 1, 20]], 2.5, 1.6, SMAT["wood"], n=6, seg=12, tone=(i % 2) * .6 - .2)

    def keep(self, x, h, w):
        shapes.Round.keep(self, x, min(h, 68), w)                # none of them may bite into the moon

    def tree(self, x, foot, size, seed=1, z=0., lean=0., mat="bark"):
        r = np.random.RandomState(seed)
        def grow(p, a, l, w, d):
            pts = [p]
            for i in range(3):
                a += (r.rand() - .5) * .45 + self.curl * np.sign(a + .01) * (4 - d) * .34
                pts.append(pts[-1] + V(np.sin(a), -np.cos(a), (r.rand() - .5) * .5) * l / 3)
            self.m.tube(pts, np.array([w * 1.1, w * .85, w * .62]), None, SMAT[mat], n=9, seg=12, tone=r.rand() * .6 - .3, fold=lambda u, g: 1 + .10 * np.sin(u * 13 + g * 2))
            if d:
                for i in range(2 if d < 3 else 3):
                    grow(pts[-1] if i < 2 else pts[2], a + (1 if i % 2 else -1) * (.34 + r.rand() * .5) * self.spread, l * (.66 + r.rand() * .15), w * .66, d - 1)
            else:
                self.m.ball(pts[-1], w * .8, SMAT[mat])
        grow(V(x, foot + 1, z), lean, size * .34, size * .042 * self.stout, 3)
        for s in (-1, 1, .3):
            self.m.tube([[x, foot - size * .06, z + 1], [x + s * size * .07, foot - size * .015, z + 2], [x + s * size * .14, foot + 1, z + 2]], np.array([size * .05, size * .04, size * .02]), None, SMAT[mat], n=7, seg=10)

    def tufts(self, x0, x1, y, n, h, z=6., seed=2, mat="grass"):
        """grass as pinches of clay, three or four to a place"""
        r = np.random.RandomState(seed)
        for i in range(int((x1 - x0) / 15)):
            x = x0 + r.rand() * (x1 - x0); l0 = h * (.6 + .7 * r.rand())
            for j in range(3 + r.randint(2)):
                a = (j - 1.3) * .42 + (r.rand() - .5) * .2; l = l0 * (.7 + .5 * r.rand())
                p = np.array([[x + j * 1.5, y + .8, z], [x + j * 1.5 + np.sin(a) * l * .5, y - np.cos(a * .6) * l * .55, z + .6], [x + j * 1.5 + np.sin(a) * l * 1.05, y - np.cos(a) * l, z + 1]])
                p[:, 0] = np.clip(p[:, 0], x0, x1); self.m.tube(p, np.array([1.35, 1.05, .5]), None, SMAT[mat], n=7, seg=10, tone=r.rand() * 1.6 - .8)

    def ground(self, x0, x1, y, foot, cobbled=True, s=0., wall_l=False, wall_r=False):
        r = np.random.RandomState(int(x0) + 3)
        self.sheet(x0, y + 1.8, x1, foot, 0, "earth", lambda X, Y: ((fbm(X * .05, Y * .10, s) - .5) * 9 + np.clip(5 - (Y - y), 0, 5) * .5, (fbm(X * .03, Y * .12, s + 3) - .5) * 1.6 - (Y - y) * .028), res=.9)
        for i in range(int((x1 - x0) * (foot - y) / 330)):       # stones pushed into it
            q = r.rand(); a = 3 + 5 * r.rand()
            self.m.ball((x0 + r.rand() * (x1 - x0), y + 9 + (foot - y - 9) * r.rand(), 1.2), [a, a * (.55 + .25 * r.rand()), 3.4], SMAT["earth"], tone=r.rand() * 2.2 - .2, seg=18, rows=12)
        n = int((x1 - x0) / 9.)
        e = np.cumsum(np.r_[0, .75 + r.rand(n) * .6]); e = x0 + (x1 - x0) * e / e[-1]
        for i in range(n):
            c, w = (e[i] + e[i + 1]) / 2, (e[i + 1] - e[i]) / 2 + .15
            self.m.ball((c, y + 2.9, 4), [w, 2.95, 4], SMAT["tile"], tone=r.rand() * 1.5 - .75, seg=18, rows=12, shape=lambda d: 1 / np.maximum(.8, (np.abs(d) ** 3).sum(-1) ** (1 / 3.)) * .97)

    def hills(self, x0, x1, base, amp, foot, s, mat, rough, peaks):
        r = np.random.RandomState(int(s * 10)); x = x0; i = 0
        while x < x1:                                            # one lump behind another
            w = (34 + 40 * r.rand()) * (1 if peaks else .8); h = amp * (.45 + .75 * r.rand())
            n = 40; X = np.linspace(-1, 1, n); v = np.linspace(0, 1, 30)[:, None]
            prof = np.cos(X * np.pi / 2) ** (1.25 if peaks else .7) * h
            Y = lerp(base - prof + 8, foot + 6, v)
            self.m.grid(np.stack([np.broadcast_to(x + X * w, Y.shape), Y, (i % 3) * 4 + 16 * np.sqrt(1 - .96 * X ** 2) + v * 18 + (fbm(X * 3 + i, v * 3, s) - .5) * 6], 2), SMAT[mat], tone=(i % 3) * .35 - .35 - v * .2)
            x += w * .72; i += 1


def pat(h, k=1.):
    """heights to a normal"""
    gy, gx = np.gradient(h)
    return unit(np.stack([-gx * k, -gy * k, np.ones_like(h)], -1))


SKYR = {"gray": _ramp([(0, (22, 23, 32)), (.3, (52, 55, 68)), (.6, (100, 104, 116)), (.8, (176, 178, 184)), (1, (246, 243, 234))]),
        "red": _ramp([(0, (58, 8, 24)), (.2, (96, 15, 31)), (.38, (150, 36, 45)), (.58, (206, 88, 86)), (.76, (236, 148, 136)), (1, (255, 238, 226))])}


def clay_sky(G, sc, ramp, L, lamps, cloudy=1., pellets=70, seed=4, halo=.5, dent=.40, dusk=1.):
    """a backdrop of smeared clay, clouds laid on it in thick patties, stars as pellets, and the moon a pressed disc"""
    s = G["scale"]; X, Y = G["X"], G["Y"]; H, W = X.shape; cx, cy, R = MOON; r = np.random.RandomState(seed); md = G["md"]
    smear = fbm(X * .018 + .4 * fbm(X * .02, Y * .05, 2), Y * .085, seed, 5)
    fine = fbm(X * .05, Y * .55, seed + 1, 4)
    hgt = smear * 5 + fine * 1.5
    v = .17 + .30 * smooth(Y / 185.) + (smear - .5) * .22 + halo * .24 * np.exp(-np.clip(md - R, 0, 999) / 24)
    mask = np.zeros((H, W)); dome = np.zeros((H, W)); lift = np.zeros((H, W))
    def lay_(m, h, val):
        nonlocal v, hgt, lift
        sh = blur(shift(m.astype(np.float32), int(-np.sign(L[0]) * s * 2.2), int(s * 2.6), 0), int(s * 2.0))
        v = v * (1 - .50 * sh * (1 - m)); hgt = hgt * (1 - m) + (h + hgt * .12) * m; v = v * (1 - m) + val * m; lift = np.maximum(lift, m)
    for i, (px, py, w) in enumerate(((52, 38, 40), (330, 52, 46), (128, 92, 34), (300, 112, 40), (30, 118, 42), (380, 132, 40), (170, 140, 46), (90, 62, 22), (352, 18, 26))):
        if i >= 9 * cloudy:
            break
        e = np.full((H, W), -9.)
        for j in range(6 + r.randint(3)):
            q = r.rand() * 2 - 1; a = w * (.26 + .16 * r.rand()) * (1 - .45 * q * q); X0, Y0 = px + q * w * .85, py - a * .55 + r.rand() * 2
            e = np.maximum(e, a - np.hypot(X - X0, (Y - Y0) * 1.25))
        e = np.minimum(e, (py + 1.5 - Y) * 1.0 + 1.5); e = np.minimum(e, md - R - 5)       # flat below, and never over the moon
        m = smooth(e * 1.6 + .5); lay_(m, np.sqrt(np.clip(e, 0, 9) * 2) * 1.8, .36 + .12 * (py / 140.) + .03 * (i % 3))
    if sc == "gray":
        for i in range(pellets):
            a, b, q = r.rand() * 384, r.rand() ** 1.4 * 125, .55 + .6 * r.rand() ** 3
            w = (slice(max(0, int((b - 4) * s)), int((b + 4) * s)), slice(max(0, int((a - 4) * s)), int((a + 4) * s)))
            d = np.hypot(X[w] - a, Y[w] - b); on = smooth((q - d) * 5 + .5) * (md[w] > R + 5) * (lift[w] < .1)
            v[w] = v[w] * (1 - on) + .86 * on; hgt[w] = hgt[w] * (1 - on) + on * np.sqrt(np.clip(q * q - d * d, 0, 9)) * 3 + on * hgt[w]
    v = v * dusk
    face = G["face"]; m = smooth((R - md) * 1.6 + .5)
    edge = np.sqrt(np.clip(1 - np.clip(1 - (R - md) / 5., 0, 1) ** 2, 0, 1)) * 5
    lay_(m, edge + blur(face, int(s * .5)) * 4.2, 0)
    N = pat(blur(hgt * s, max(1, int(s * .25))), .55)
    g = dict(G); g.update(n=N, p=(m > .5).astype(int) + 2 * (lift > .5), shade=np.zeros((H, W)), z=hgt, hit=np.ones((H, W), bool), scale=s)
    N, h2 = bump(g, X, Y, 3, dent, .8, 1.)
    v = np.where(m > .5, np.clip(.36 + .66 * face, 0, 1), v)
    alb = ramp(np.clip(v * (1 + .08 * h2), 0, 1))
    l = unit(np.asarray(L, float) * V(1, 1, .8)); d = np.clip((N * l).sum(2) + .22, 0, 1.25) / unit(np.asarray(L, float) * V(1, 1, .8))[2]
    d = .40 + .60 * d
    d = np.where(m > .5, .62 + .40 * d, d)
    h = unit(l + V(0, 0, 1)); sp = np.clip((N * h).sum(2), 0, 1) ** 24 * .10
    return tones(alb * (d[..., None] * .5 + .5 * d[..., None] * lamps["key"]) + sp[..., None])


def scene_clay(sc, k):
    res = []; lamps = k.get("set", SET)[sc]; sky_l = k.get("skies", SKYR)[sc]
    ramp = k.get("ramps", {}).get(sc) or (free.NIGHT if sc == "gray" else free.DUSK)
    fog = k["fog"][sc]; st = k.get("studio", {})
    for G in free.layers(sc, k):
        s = G["scale"]; q = int(round(s / G["px"])); nm = G["name"]; L = G["L"]
        if nm == "sky":
            res.append((nm, out(clay_sky(G, sc, sky_l, L, lamps, dusk=k.get("dusk", 1.) if sc == "red" else 1., **k.get("sky", {})), np.ones(G["hit"].shape), q))); continue
        N = soften(G, max(2, int(s * .55)))
        N, hgt = bump(G, G["X"], G["Y"], 7, k.get("dents", 1.), k.get("prints", 1.), 1., N)
        b = G["b"] * k.get("lift", 1.25) * (1 + .20 * np.clip(G["tone"], -1.2, 1.2)) * (1 + .09 * np.clip(hgt * 2, -1, 1))
        alb = ramp(np.clip(b + .04, 0, 1))
        shiny = np.isin(G["m"], [S.SMAT["iron"]])
        col = studio(G, N, alb, L, lamps, shiny, **st)
        warm = rgb(255, 240, 206) if sc == "gray" else rgb(255, 214, 190)
        h = blur(G["glow"].astype(np.float32), int(s * 5)); h2 = blur(G["glow"].astype(np.float32), int(s * 1.6))
        col = tones(col + alb * warm * (h * 2.6 + h2 * .9)[..., None])
        col = np.where(G["glow"][..., None], warm * (.90 + .10 * N[..., 2:]), col)
        m = np.clip(k["mist"][nm] + free.haze(G, k.get("low", .16) if nm != "near" else 0, 90), 0, .9)[..., None]
        col = col * (1 - m) + fog * m
        o = out(col, G["hit"].astype(float), q)
        f = {"far": 1.5, "wood": 1.1, "mid": .8, "near": 0}[nm] * G["px"]      # a small set, so the lens is soft behind it
        if f:
            a = o[..., 3:]; c = np.concatenate([o[..., :3] * a, a], 2)
            c = np.stack([blur(c[..., i], max(1, int(f * .6))) for i in range(4)], -1); o = np.concatenate([c[..., :3] / np.maximum(c[..., 3:], 1e-5), c[..., 3:]], 2)
        res.append((nm, o))
    return res


UP = dict(gray=(.62, -.62, .62), red=(.55, -.64, .62))
LOOKS.update({
    19: dict(name="Soft clay", px=3, smooth=True, soft=(.30, 6), held=True, paint=clay(foes=1.22), scene=scene_clay, light=UP, place=Dough, simple=1.6, ss=3, dents=.62, prints=.9, dusk=.72,
             fog=dict(gray=rgb(120, 124, 136), red=rgb(164, 50, 56)), mist=dict(far=.50, wood=.40, mid=.26, near=0.),
             build=build(PUDGY, dict(heads=3.4, shoulder=.150, waist=.120, hip=.122), dict(heads=4.3, shoulder=.146), dict(heads=3.2, waist=.135, hip=.135, chest=.125))),
})


class Crooked(Dough):
    """the same clay in a worse temper: tall, waisted, leaning houses with drooping lids"""
    curl, spread, stout = .75, 1.0, 1.35
    top_ = "point"; pellet = (7.5, 14.); belly = -.13; stoop_ = 9.; rows_ = 3

    def keep(self, x, h, w):
        h = min(h, 58); c = x + w / 2; w = w * 1.05; l = np.sin(x) * 9; b = 150
        self.m.tube(curve([[c, b, 16], [c - l * .5, b - h * .5, 16], [c + l, b - h, 16]], 16), np.interp(np.linspace(0, 1, 16), [0, .3, .8, .88, 1], np.array([.62, .42, .36, .56, .54]) * w), None, SMAT["stone"], n=16, seg=16, cap=.05)
        self.m.tube(curve([[c + l, b - h + 1, 16], [c + l * 1.4, b - h - 18, 16], [c + l * 2.6 + 4, b - h - 34, 16]], 10), np.interp(np.linspace(0, 1, 10), [0, .15, .5, 1], np.array([.74, .60, .26, .05]) * w), None, SMAT["roof"], n=10, seg=16, cap=.3, tone=.2)
        self.opening(c + l * .7, b - h * .72, 4.6, 12, 16 + w * .4, False, "point", "tile", .8, False)


DARK = {
    "gray": dict(key=V(.98, 1.02, 1.12), fill=V(.10, .12, .17), back=V(1.0, 1.06, 1.18), floor=V(.05, .05, .06)),
    "red": dict(key=V(1.10, .84, .82), fill=V(.15, .05, .11), back=V(1.25, .58, .56), floor=V(.12, .02, .04)),
}
LANK = dict(heads=5.2, leg=.47, arm=.435, hand=.052, foot=.165, upper=.030, fore=.032, wrist=.028, thigh=.042, knee=.036, calf=.040, ankle=.034, shoulder=.118, chest=.080, waist=.062, hip=.074, neck=.026,
            eyes=1.6, hooded=1.08, peak=2.0, drop=1.0, cloak=1.5, muffle=1.35, hemline=.95, arms_=1.4, fold=.55, crease=0., stoop=.12, crouch=.08, mesh=Lump, toy=True)
MOONSIDE = dict(gray=(.66, -.66, .34), red=(.62, -.70, .34))
NIGHTSKY = {"gray": _ramp([(0, (6, 7, 13)), (.3, (19, 21, 33)), (.55, (46, 50, 68)), (.75, (134, 138, 152)), (1, (250, 247, 238))]),
            "red": _ramp([(0, (18, 2, 11)), (.3, (54, 6, 20)), (.55, (116, 18, 32)), (.75, (208, 100, 94)), (1, (255, 236, 224))])}

# ---------------------------------------------------------------- felt, yarn and card
FELT = [MAT[x] for x in ("hood", "cloak", "lining", "tunic", "sleeve", "leather", "pants", "boot", "banner", "skin", "hair", "drum", "plate", "wrap", "axe", "wood", "gold", "steel", "blade", "paper")]
SEWN = [MAT[x] for x in ("hood", "cloak", "tunic", "sleeve", "pants", "boot", "banner", "plate", "drum", "axe", "leather")]


def fibers(shape, s, seed=0, at=(0, 0)):
    """matted wool: short hairs in every direction. at: where in the world the picture begins, in game pixels"""
    H, W = shape; f = 0
    r = np.random.RandomState(seed); n = 700
    if seed not in _press:
        a = np.zeros((n, n), np.float32); y, x = np.mgrid[0:n, 0:n]
        from PIL import Image, ImageDraw
        im = Image.new("L", (n * 2, n * 2), 90); d = ImageDraw.Draw(im)
        for i in range(26000):
            px, py, an, l, c = r.rand() * n * 2, r.rand() * n * 2, r.rand() * 6.28, 10 + 26 * r.rand(), int(40 + 170 * r.rand())
            b = an + (r.rand() - .5) * 1.2; m = (px + np.cos(an) * l * .5, py + np.sin(an) * l * .5)
            d.line([(px, py), m, (m[0] + np.cos(b) * l * .5, m[1] + np.sin(b) * l * .5)], fill=c, width=2)
        a = np.asarray(im.resize((n, n), Image.BILINEAR), np.float32) / 255
        _press[seed] = a - a.mean()
    t = _press[seed]; k = 9. / s                                 # drawn at nine samples to a game pixel
    y, x = (np.arange(H) + at[1] * s) * k + 7000, (np.arange(W) + at[0] * s) * k + 7000
    return t[(y % n).astype(int)][:, (x % n).astype(int)]


def inset(p, big, r):
    """True where a piece still is, r samples in from its edge"""
    ok = big.copy()
    for d in {max(1, int(r)), max(1, int(r * .5))}:
        for dx, dy in ((d, 0), (-d, 0), (0, d), (0, -d), (int(d * .7), int(d * .7)), (-int(d * .7), int(d * .7)), (int(d * .7), -int(d * .7)), (-int(d * .7), -int(d * .7))):
            ok &= shift(p, dx, dy, 0) == p
    return ok


def stitches(G, X, Y, mats, at=.95, wide=.34, least=26., gap=2.3):
    """thread run along the edge of every large enough piece"""
    s = G["scale"]; p = G["p"].astype(np.int64)
    n = np.bincount(p.ravel()) / s ** 2
    big = (n[p] > least) & np.isin(G["m"], mats)
    band = inset(p, big, at * s) & ~inset(p, big, (at + wide) * s)
    dash = ((X * .93 + Y * 1.07) / gap % 1) < .58; dash2 = ((X * .93 - Y * 1.07) / gap % 1) < .58
    return band & (dash & dash2 | (dash ^ dash2) & (((X + Y) / gap * .5 % 1) < .5))


def wool(col, rim_, fib, k=.30):
    return col * (1 + k * fib[..., None]) + rim_[..., None] * (.06 + col * .30)


def fuzz(hit, s, fib, reach=.42):
    """an edge of loose hairs"""
    b = blur(hit.astype(np.float32), max(1, int(s * reach)))
    return np.clip((b - .50 + fib * .85) * 3.2 + .5, 0, 1)


def knit(G, X, Y, on):
    """rows of little Vs, as wool lies when it is knitted"""
    u, w = G["u"], G["w"]; p = G["p"].astype(np.int64); n = np.bincount(p.ravel()) / G["scale"] ** 2
    long_ = n[p] > 130
    a, b = np.where(long_, w * 6, w * 7), np.where(long_, u * 40, u * 26)
    v = np.abs(a % 1 - .5) * 2                                   # 0 at the middle of a column
    q = (b + v * .75) % 1
    h = np.sqrt(np.clip(1 - ((q - .5) / .5) ** 2, 0, 1)) * np.sqrt(np.clip(1 - ((v - .55) / .60) ** 2, 0, 1))
    return np.where(on, h, 1.)


def felt(G, kind, L):
    sc, s = G["scene"], G["scale"]; k = int(round(s / G["px"]))
    H, W = G["hit"].shape; x0, y0 = G["box"][:2]
    X, Y = np.meshgrid((np.arange(W) + .5) / s + x0, (np.arange(H) + .5) / s + y0)
    fib = np.roll(fibers((H, W), s, 90), (held(G) * 53) % 400, 1)
    N = unit(soften(G, max(2, int(s * .4))) + np.stack([fib, np.roll(fib, 31, 0), 0 * fib], -1) * .45)
    b = base(G, kind, CLAY); r = free.ramp_for(kind, "red" if kind != "iris" else sc)
    scarf = G["m"] == MAT["scarf"]; kn = knit(G, X, Y, scarf & (kind != "drummer"))
    b = b * (.62 + .42 * kn)
    alb = r(np.clip(b * 1.06, 0, 1)) * free.tint(G, kind, .8)
    shiny = np.isin(G["m"], [MAT["steel"], MAT["blade"], MAT["gold"]])
    col = studio(G, N, alb, L, SET[sc], shiny, 1., 1.15, .15, .0)
    vel = np.clip(1 - G["n"][..., 2], 0, 1) ** 2.2 * (1 - .7 * hollow(G, s * 1.2))
    col = wool(col, vel, fib)
    st = stitches(G, X, Y, SEWN) & G["hit"]
    thread = (np.array([.90, .89, .86]) if kind == "iris" else np.array([1., .80, .74]))
    lm = np.clip(col.mean(-1) * 1.5 + .22, .3, 1)[..., None]
    col = np.where(blur((st & True).astype(np.float32), 1)[..., None] > .12, col * .72, col); col = np.where(st[..., None], thread * lm, col)
    eye = G["m"] == MAT["eye"]; col = np.where(eye[..., None], .97 if kind != "drummer" else .05, col)
    col = tones(col); col[~G["hit"]] = 0
    w = blur(G["hit"].astype(np.float32), int(s * .5)); sp = np.stack([blur(col[..., i], int(s * .5)) for i in range(3)], -1) / np.maximum(w, 1e-3)[..., None]
    o = out(np.where(G["hit"][..., None], col, sp), fuzz(G["hit"], s, fib), k)
    if kind == "iris":
        o = hush(o, .5 if sc == "red" else 1.)
    return ground_shadow(G, o)


class Card(shapes.Shaped):
    """cut with scissors, folded and glued: card walls, felt roofs, yarn for trees"""
    curl, spread, stout, mesh = .3, .95, 1.5, Mesh

    def cut(self, pts, z, mat, tone=0., bow=0.):
        """one flat piece, from its outline"""
        p = np.array(pts, float); c = p.mean(0); q = np.concatenate([p, p[:1]])
        rows = [np.concatenate([c + (q - c) * r, np.full((len(q), 1), z + bow * (1 - r))], 1) for r in (1., .9, .001)]
        return self.m.grid(np.array(rows), SMAT[mat], tone=tone)

    def strip(self, a, b, w, z, mat, tone=0.):
        a, b = np.array(a, float), np.array(b, float); d = unit(b - a); n = np.array([-d[1], d[0]]) * w / 2
        return self.cut([a + n, b + n, b - n, a - n], z, mat, tone)

    def beam(self, a, b, r, mat="beam", tone=0., n=4, square=True, tip=None):
        if np.hypot(a[0] - b[0], a[1] - b[1]) < 1e-3:
            return
        return self.strip(a[:2], b[:2], max(1.5, r * 2.2), (a[2] + b[2]) / 2 + 1, mat, tone)

    def frame(self, x, y, w, h, z, lit, top="round", t=2.2):
        n = 16; an = np.linspace(np.pi, 2 * np.pi, n)
        def shape(g):
            W, H2 = w / 2 + g, h / 2 + g
            head = [(x + np.cos(q) * W, y - H2 + W + np.sin(q) * W) for q in an] if top == "round" else [(x - W, y - H2), (x + W, y - H2)]
            return [(x - W, y + H2)] + head + [(x + W, y + H2)]
        self.cut(shape(0), z + .4, "glow" if lit else "hole")
        o, i = np.array(shape(t)), np.array(shape(0)); o, i = np.concatenate([o, o[:1]]), np.concatenate([i, i[:1]])
        self.m.grid(np.array([np.c_[o, np.full(len(o), z + 2.4)], np.c_[i, np.full(len(i), z + 2.4)]]), SMAT["tile"], tone=.5)

    def house(self, x, top, w, foot=150, k=0, lit=.25, sign=False):
        r = np.random.RandomState(int(x) + 5); a = (r.rand(4) - .5) * 5
        self.cut([(x + 2 + a[0], top + 6), (x + w - 2 + a[1], top + 6), (x + w + a[2] * .5, foot), (x + a[3] * .5, foot)], 2, "plaster", .1)
        H = foot - top; rows = max(1, int(round((H - 30) / 46)))
        for i in range(rows):
            y0 = top + 28 + (H - 36) * i / rows; h = (H - 36) / rows
            self.strip((x + 1, y0 + 1 + r.rand() * 2), (x + w - 1, y0 + 1 - r.rand() * 2), 4.4, 6, "beam", .3)
            for j in (0, 1):
                if i == rows - 1 and j == k % 2:
                    continue
                q = x + w * (.27 if j == 0 else .73)
                on = r.rand() < lit + .25
                self.frame(q, y0 + h * .55, 10, 14, 4, on, "round" if (i + k) % 2 else "flat")
                self.strip((q, y0 + h * .55 - 7), (q, y0 + h * .55 + 7), 1.1, 7, "tile"); self.strip((q - 5, y0 + h * .55), (q + 5, y0 + h * .55), 1.1, 7, "tile")
                if r.rand() < .6:                                # a box of felt leaves
                    self.strip((q - 8, y0 + h * .55 + 10.5), (q + 8, y0 + h * .55 + 10.5), 4.4, 9, "wood", .4)
                    for e in range(5):
                        self.m.ball((q - 6.4 + e * 3.2, y0 + h * .55 + 7.8, 9), [2.2, 2.2, 1.4], SMAT["grass"], tone=r.rand())
        q = x + w * (.28 if k % 2 == 0 else .72)
        self.frame(q, foot - 13, 13, 26, 5, False, "round", 2.6)
        self.cut([(q - 6, foot), (q - 6, foot - 19), (q - 3.6, foot - 24), (q + 3.6, foot - 24), (q + 6, foot - 19), (q + 6, foot)], 6.4, "wood", .5); self.m.ball((q + 3.6, foot - 11, 8), 1.5, SMAT["bone"])
        px = x + w * (.74 if k % 2 == 0 else .22)
        self.cut([(px - 5, top + 6), (px - 5, top - 17), (px + 5, top - 17), (px + 5, top + 6)], -8, "stone", .2); self.strip((px - 7, top - 18), (px + 7, top - 18), 4, -6, "tile")
        self.roof(x, top, w, top + 24, 0)
        if sign:
            self.strip((x + w - 2, top + 46), (x + w + 14, top + 46), 2, 8, "iron"); self.cut([(x + w + 9 + np.cos(t) * 6.5, top + 55 + np.sin(t) * 6.5) for t in np.linspace(0, 6.1, 18)], 9, "wood", .6); self.m.ball((x + w + 9, top + 55, 10), [2.4, 3, 1], SMAT["bone"])

    def roof(self, x, top, w, eave, s, over=10, mat="roof"):
        """felt in scalloped rows"""
        m = 4
        for i in range(m):
            u1 = (i + 1) / m; a, b = lerp(x + 1, x - over, u1), lerp(x + w - 1, x + w + over, u1); n = max(4, int(round((b - a) / 9.5)))
            X = np.linspace(a, b, n * 10 + 1); low = lerp(top + 2, eave - 2, u1) + 3.6 * np.sqrt(np.clip(1 - (((X - a) / (b - a) * n + .5 * (i % 2)) % 1 * 2 - 1) ** 2, 0, 1))
            y0 = lerp(top + 1.5, eave, i / m) - 1
            v = np.linspace(0, 1, 5)[:, None]
            self.m.grid(np.stack([np.broadcast_to(X, (5, len(X))), y0 * (1 - v) + low * v, 8 + i * 1.6 + v * 1.0 + 0 * X], 2), SMAT[mat], tone=(i % 2) * .9 - .4)
        self.strip((x - 1, top + 2.), (x + w + 1, top + 2.), 4., 17, "tile", .9)

    def tower(self, x, top, w, foot=150):
        r = np.random.RandomState(6); c = x + w / 2
        self.cut([(x + 1, -60), (x + w - 1, -60), (x + w + 1, foot), (x - 1, foot)], 0, "stone", -.6)
        y, i = foot - 5, 0
        while y > -56:                                           # squares of paper glued on
            for j in range(4 + i % 2):
                q = x + w * ((j + .5) / 5 if i % 2 else (j + .5) / 4); a, b = (w / (4 + i % 2)) * (.40 + .06 * r.rand()), 4.2 + r.rand() * .6; t = (r.rand() - .5) * .12
                R = np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]])
                self.cut(np.array([(-a, -b), (a, -b), (a, b), (-a, b)]) @ R + (q, y), 2 + r.rand() * 1.2, "stone", r.rand() * 1.8 - .6)
            y -= 10; i += 1
        for y in (-8, 52, 104):
            self.frame(c + (3 if y == 52 else -3), y, 11, 19, 5, y == 52, "round", 2.8)
        self.frame(c, foot - 15, 18, 30, 6, False, "round", 3.2); self.cut([(c - 8, foot), (c - 8, foot - 20), (c, foot - 28), (c + 8, foot - 20), (c + 8, foot)], 7.6, "wood", .4)

    tree = Dough.tree

    def tufts(self, x0, x1, y, n, h, z=6., seed=2, mat="grass"):
        r = np.random.RandomState(seed)
        for i in range(int((x1 - x0) / 13)):
            x = min(x1 - 6, x0 + r.rand() * (x1 - x0)); l = h * (.8 + .6 * r.rand()); p = [(x - 4, y + 1)]
            for j in range(4):
                p += [(x - 4 + j * 2.3 + .4 + (j - 1.5) * .7, y - l * (.7 + .5 * r.rand())), (x - 4 + j * 2.3 + 2.0, y - l * .22)]
            self.cut(p + [(x + 5, y + 1)], z + 1 + r.rand(), mat, r.rand() * 1.4 - .6)

    def ground(self, x0, x1, y, foot, cobbled=True, s=0., wall_l=False, wall_r=False):
        """strata of card and felt, each behind the one above it"""
        X = np.linspace(x0, x1, int((x1 - x0) / 1.2)); m = 6; v = np.linspace(0, 1, 4)[:, None]
        for i in range(m):
            a = y + 3 + (foot - y) * i / m
            e = lambda j: y + 3 + (foot - y) * j / m + (np.sin(X * .10 + j * 2.1 + s) + np.sin(X * .043 + j * 1.3)) * 1.7
            lo = e(i + 1) + 3 if i < m - 1 else 0 * X + foot + 2
            hi = e(i) - 6 if i else 0 * X + y + 1.5
            self.m.grid(np.stack([np.broadcast_to(X, (4, len(X))), hi * (1 - v) + lo * v, 0 * X + 6 - i * 1.5 + v * 0], 2), SMAT["earth" if i % 2 else "hill"], tone=(.6 if i % 2 else -1.1) - i * .22)
        n = int((x1 - x0) / 11); lo = y + 4.4 + 3.2 * np.sqrt(np.clip(1 - ((X - x0) / (x1 - x0) * n % 1 * 2 - 1) ** 2, 0, 1))
        self.m.grid(np.stack([np.broadcast_to(X, (4, len(X))), (0 * X + y + .2) * (1 - v) + lo * v, 0 * X + 8.5 + v * .8], 2), SMAT["tile"], tone=.5)

    def hills(self, x0, x1, base, amp, foot, s, mat, rough, peaks):
        X = np.linspace(x0, x1, 300); v = np.linspace(0, 1, 6)[:, None]
        for i in range(3):
            y = base + i * amp * .24 - amp * (.95 - .2 * i) * (.5 + .5 * np.sin(X * (.030 + .011 * i) * (1 if peaks else 1.5) + s + i * 2.4)) ** 1.3
            self.m.grid(np.stack([np.broadcast_to(X, (6, 300)), y * (1 - v) + (foot + 4) * v, 0 * X + i * 6 + v * 0], 2), SMAT[mat], tone=i * .55 - .6)

    def keep(self, x, h, w):
        c = x + w / 2; b = 150; w *= 1.2
        self.cut([(c - w * .42, b), (c - w * .36, b - h), (c + w * .36, b - h), (c + w * .42, b)], 14, "stone")
        for i in range(3):
            self.cut([(c - w * .5 + i * w * .37, b - h + 5), (c - w * .5 + i * w * .37, b - h - 7), (c - w * .5 + i * w * .37 + w * .24, b - h - 7), (c - w * .5 + i * w * .37 + w * .24, b - h + 5)], 16, "stone", .4)
        self.frame(c, b - h * .72, 4, 9, 17, False, "round", 1.2)

    def siege(self, x, top, w, f):
        r = np.random.RandomState(4)
        self.cut([(x + 2, top + 2), (x + w - 2, top + 2), (x + w, f - 5), (x, f - 5)], 0, "wood", -.7)
        for i in range(5):                                       # patches of felt sewn over the boards
            y = top + 7 + i * 23; a = x + (1 if i % 2 else w * .26) + r.rand() * 3; e = a + w * (.62 + .08 * r.rand())
            self.cut([(a, y), (e, y + 1.5), (e + 1, y + 25), (a - 1, y + 26)], 4 + i * .8, "cloth" if i in (1, 3) else "hill", .9 if i in (0, 4) else .1)
        for q in (top + 40, top + 88):
            self.frame(x + w / 2 + 8, q, 8, 11, 9, False, "round", 2)
        self.strip((x - 4, top + 2.2), (x + w + 4, top + 2.2), 4.4, 14, "tile", 1.)
        for q in (x + 7, x + w / 2 + 2, x + w - 4):
            self.wheel(q, f - 10, 10.5, 13, spokes=6)

    def wheel(self, x, y, r, z=8, mat="wood", spokes=8):
        an = np.linspace(0, 2 * np.pi, 33); ring = lambda q, zz: np.c_[x + np.cos(an) * q, y + np.sin(an) * q, 0 * an + zz]
        self.m.grid(np.array([ring(r * 1.04, z + 2), ring(r * .76, z + 2)]), SMAT[mat], tone=.6)
        for a in np.linspace(0, np.pi, spokes // 2, endpoint=False) + .2:
            self.strip((x - np.cos(a) * r * .9, y - np.sin(a) * r * .9), (x + np.cos(a) * r * .9, y + np.sin(a) * r * .9), r * .17, z, mat)
        self.m.ball((x, y, z + 3), [r * .24, r * .24, 1.2], SMAT["bone"])

    def barrel(self, x, foot, h=14, z=8):
        r = h * .36; self.m.tube([[x, foot - h, z], [x, foot - h / 2, z], [x, foot, z]], np.array([.82, 1.05, .86]) * r, None, SMAT["wood"], n=10, seg=20, cap=.1)
        for u in (.2, .76):
            self.strip((x - r, foot - h * u), (x + r, foot - h * u), 1.6, z + r + 1, "tile")


WOOLLY = [SMAT[x] for x in ("grass", "roof", "cloth", "hill", "tile", "snow", "ridge", "cap", "water", "red", "blue", "ink")]; YARN = [SMAT[x] for x in ("bark", "rope")]


def felt_sky(G, sc, ramp, L, lamps, seed=4):
    """a felt sheet, clouds of combed wool, and the moon cut from paler felt with its seas and craters sewn on"""
    s = G["scale"]; X, Y = G["X"], G["Y"]; H, W = X.shape; cx, cy, R = MOON; r = np.random.RandomState(seed); md = G["md"]
    fib, fib2 = fibers((H, W), s, 90), fibers((H, W), s * 2.4, 91)
    band = np.floor(np.clip((Y + 5 * np.sin(X * .021) + 3 * np.sin(X * .05 + 2)) / 40., 0, 4.9))      # strips of felt, each lapped over the last
    fr = (Y + 5 * np.sin(X * .021) + 3 * np.sin(X * .05 + 2)) / 40. - band
    v = .16 + .075 * band + .05 * fib2; v = v * (1 - .34 * np.exp(-fr * 40 / 2.2) * (band > 0)); sew = (np.abs(fr * 40 - 38) < .30) & ((X / 3.2 % 1) < .55) & (band < 4)
    v = np.where(sew, v + .28, v) + .13 * np.exp(-np.clip(md - R, 0, 999) / 30)
    dx = -np.sign(L[0])
    for i, (px, py, w) in enumerate(((52, 38, 40), (330, 52, 46), (128, 92, 34), (300, 112, 40), (30, 118, 42), (380, 132, 40), (170, 140, 46))):
        e = np.full((H, W), -9.)
        for j in range(8):
            q = r.rand() * 2 - 1; a = w * (.24 + .14 * r.rand()) * (1 - .4 * q * q); e = np.maximum(e, a - np.hypot(X - px - q * w * .85, (Y - py + a * .4) * 1.35))
        e = np.minimum(e, md - R - 6)
        m = np.clip((e + fib * 6 + fib2 * 9) * .30 + .35, 0, 1); sh = blur(shift(m.astype(np.float32), int(dx * s * 2), int(s * 2.4), 0), int(s * 2))
        v = v * (1 - .4 * sh * (1 - m)); v = v * (1 - m) + m * (.44 + .10 * np.clip(e / 9, 0, 1) + .22 * fib + .10 * fib2 + .02 * (i % 3))
    if sc == "gray":
        for i in range(34):                                      # stars are single stitches, crossed
            a, b, q = r.rand() * 384, r.rand() ** 1.3 * 120, .8 + r.rand() * .9
            if np.hypot(a - cx, b - cy) > R + 7:
                w = (slice(max(0, int((b - 3) * s)), int((b + 3) * s)), slice(max(0, int((a - 3) * s)), int((a + 3) * s))); x_, y_ = X[w] - a, Y[w] - b
                v[w] = np.where((np.abs(x_) < .24) & (np.abs(y_) < q) | (np.abs(y_) < .24) & (np.abs(x_) < q * .8), .88, v[w])
    face = G["face"]; m = np.clip((R - md + fib * 1.2) * 1.6 + .5, 0, 1)
    sh = blur(shift((md < R).astype(np.float32), int(dx * s * 2.2), int(s * 2.8), 0), int(s * 1.8)); v = v * (1 - .55 * sh * (1 - m))
    f = blur(face, int(s * .5)); lo, lo2 = f < .72, f < .50      # its seas in two thinner felts laid on
    e1 = blur(lo.astype(np.float32), int(s * .55)); e2 = blur(lo2.astype(np.float32), int(s * .5))
    mv = .97 - .19 * lo - .17 * lo2 + .12 * fib; mv = mv - .14 * ((e1 > .25) & (e1 < .52)) - .10 * ((e2 > .25) & (e2 < .52))
    an = np.arctan2(Y - cy, X - cx); seam = (np.abs(R - 2.2 - md) < .34) & ((an * R / 3.0 % 1) < .58)
    mv = np.where(seam, .52, mv) * (.86 + .14 * smooth((R - md) / 4))
    v = v * (1 - m) + mv * m
    return ramp(np.clip(v, 0, 1)) * (1 + .22 * fib[..., None])


def felt_land(G, sc, nm, k):
    """one layer of land, cut from card and felt. X and Y are the world's, so that pieces drawn apart fit together"""
    lamps = SET[sc]; ramp = free.NIGHT if sc == "gray" else free.DUSK; fog = k["fog"][sc]
    s = G["scale"]; q = int(round(s / G["px"])); L = G["L"]; H, W = G["hit"].shape; X, Y = G["X"], G["Y"]
    fib = fibers((H, W), s, 90, G.get("from", (0, 0))); m = G["m"]; soft_ = np.isin(m, WOOLLY); yarn = np.isin(m, YARN); card = ~(soft_ | yarn | G["glow"])
    p = G["p"].astype(np.int64); tilt = ((p * 7919) % 97 / 97. - .5) * .16; N = G["n"] + np.stack([tilt, 0 * tilt - .05, 0 * tilt], -1)
    N = unit(N + np.stack([fib, np.roll(fib, 31, 0), 0 * fib], -1) * np.where(soft_, .45, .10)[..., None])
    t = G["b"] * k.get("lift", 1.25) * (1 + .22 * np.clip(G["tone"], -1.4, 1.4))
    rip = fbm(X * .06, Y * .06, 31) + fib * .10; torn = card & np.isin(m, [SMAT["plaster"], SMAT["wood"], SMAT["earth"]]) & (rip > .665)       # the top sheet torn off: the flutes show
    flute = np.sin(X * 2 * np.pi / 2.1)
    t = np.where(torn, t * (.86 + .20 * flute), np.where(card, t * (1 + .025 * flute), t)); t = np.where(torn & ((rip < .675)), t * 1.35 + .06, t)
    t = np.where(yarn, t * (1.2 + .45 * np.sin(G["u"] * 90 + G["w"] * 12.56)), t)
    col = studio(G, N, ramp(np.clip(t + .04, 0, 1)), L, lamps, 0 * t > 1, 1.05, 1.1, .1, .0, (.8, 2.5, 6.))
    cutl = G["hit"] & card & (shift(p, 0, max(1, int(s * .4)), 0) != p) & (shift(np.where(G["hit"], G["z"], -99), 0, max(1, int(s * .4)), -99) < G["z"] - .4)
    col = np.where(cutl[..., None], col * .5 + ramp(np.array(.80)) * .42, col)          # the pale edge where the scissors went
    col = np.where(soft_[..., None], col * (1 + .30 * fib[..., None]), col * (1 + .10 * fib[..., None]))
    st = stitches(G, X, Y, WOOLLY, 1.0, .40, 60., 2.6)
    col = np.where(st[..., None], np.clip(col * 1.1 + .26, 0, 1) * (np.array([1, 1, .97]) if sc == "gray" else np.array([1, .78, .74])), col)
    warm = rgb(255, 240, 206) if sc == "gray" else rgb(255, 214, 190); h = blur(G["glow"].astype(np.float32), int(s * 4))
    col = np.where(G["glow"][..., None], warm * (.92 + .3 * fib[..., None]), tones(col + col * warm * (h * 1.6)[..., None]))
    a = np.clip(k["mist"][nm] + (free.haze(G, .12, 90) if nm != "near" else 0), 0, .9)[..., None]; col = col * (1 - a) + fog * a
    al = np.where(blur(soft_.astype(np.float32), int(s * .6)) > .2, fuzz(G["hit"], s, fib, .3), G["hit"].astype(float)) if nm != "near" else G["hit"].astype(float)
    o = out(col, al, q)
    f = {"far": 1.2, "wood": .9, "mid": .6, "near": 0}[nm] * G["px"]
    if f:
        c = np.concatenate([o[..., :3] * o[..., 3:], o[..., 3:]], 2); c = np.stack([blur(c[..., i], max(1, int(f * .6))) for i in range(4)], -1); o = np.concatenate([c[..., :3] / np.maximum(c[..., 3:], 1e-5), c[..., 3:]], 2)
    return o


def scene_felt(sc, k):
    res = []
    for G in free.layers(sc, k):
        nm = G["name"]
        if nm == "sky":
            res.append((nm, out(felt_sky(G, sc, SKYR[sc], G["L"], SET[sc]), np.ones(G["hit"].shape), int(round(G["scale"] / G["px"]))))); continue
        res.append((nm, felt_land(G, sc, nm, k)))
    return res


PLUSH = dict(PUDGY, heads=4.2, leg=.40, waist=.100, hip=.108, chest=.100, thigh=.062, knee=.054, calf=.058, ankle=.046, foot=.175, hand=.050, peak=1.7, muffle=1.7, drop=.98, fold=.5)
LOOKS.update({
    20: dict(name="Dark clay", px=3, smooth=True, soft=(.12, 4), held=True, ss=3, light=MOONSIDE, place=Crooked, simple=1.6, dents=.75, prints=.9, dusk=.80,
             paint=clay(1.05, 1.42, 1.0, 1.0, 1.5, .26, lamps=DARK), scene=scene_clay, set=DARK, studio=dict(gloss=.20, back=.9), skies=NIGHTSKY, sky=dict(halo=1.1, cloudy=.8, pellets=46, seed=9), lift=1.2, low=.30,
             fog=dict(gray=rgb(48, 53, 72), red=rgb(122, 20, 36)), mist=dict(far=.62, wood=.50, mid=.36, near=0.),
             build=build(LANK, dict(heads=4.6, shoulder=.140, chest=.090, waist=.080), dict(heads=5.8, shoulder=.136), dict(heads=4.4, waist=.090, chest=.095))),
    21: dict(name="Felt and card", px=3, smooth=True, soft=(.26, 5), held=True, ss=3, light=UP, place=Card, simple=1.6, paint=felt, scene=scene_felt,
             fog=dict(gray=rgb(120, 124, 136), red=rgb(204, 92, 90)), mist=dict(far=.44, wood=.34, mid=.22, near=0.),
             build=build(PLUSH, dict(heads=3.8, shoulder=.146, waist=.112, hip=.114), dict(heads=4.8, shoulder=.142), dict(heads=3.6, waist=.125, hip=.122, chest=.118))),
})
for n_ in range(19, 22):
    if n_ in LOOKS:
        free.wrap(LOOKS[n_])
