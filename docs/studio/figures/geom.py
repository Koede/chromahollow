"""Solid shapes for the figure renderer: tubes with a changing cross-section, balls, sheets of cloth
and blades, gathered in a Mesh and drawn by raster.c into the layers a look is painted from.

Space: x the way the figure faces, y down, z toward the viewer, in game pixels, feet at (0, 0, 0)."""
import ctypes, os, subprocess, tempfile
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
_lib = None


def lib():
    global _lib
    if _lib is None:
        src = os.path.join(HERE, "raster.c")
        so = os.path.join(tempfile.gettempdir(), "chroma_raster_%d.so" % int(os.path.getmtime(src)))
        if not os.path.exists(so):
            subprocess.check_call(["cc", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", "-o", so, src, "-lm"])
        _lib = ctypes.CDLL(so)
    return _lib


def V(*a):
    return np.array(a, float)


def unit(v):
    v = np.asarray(v, float)
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)


def lerp(a, b, t):
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def curve(pts, n):
    """n points along a Catmull-Rom curve through pts (any width of row)."""
    p = np.asarray(pts, float)
    if len(p) == 2:
        return lerp(p[0], p[1], np.linspace(0, 1, n)[:, None])
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, len(p) - 1 - 1e-9, n)
    i = t.astype(int)
    u = (t - i)[:, None]
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)


class Mesh:
    def __init__(self):
        self.v, self.n, self.a, self.t, self.m, self.p = [], [], [], [], [], []
        self.count = 0
        self.parts = 0

    def part(self):
        self.parts += 1
        return self.parts

    def add(self, v, n, a, t, mat, part):
        self.v.append(v); self.n.append(n); self.a.append(a)
        self.t.append(t + self.count)
        self.m.append(np.full(len(t), mat, np.int32)); self.p.append(np.full(len(t), part, np.int32))
        self.count += len(v)

    def grid(self, P, mat, part=None, tone=None, wrap=False, flat=False):
        """A sheet of points P[rows, cols, 3]. wrap joins the last column to the first."""
        part = part or self.part()
        R, C = P.shape[:2]
        if flat:   # every face its own plane
            Q = np.concatenate([P, P[:, :1]], 1) if wrap else P
            a, b, c, d = Q[:-1, :-1], Q[:-1, 1:], Q[1:, 1:], Q[1:, :-1]
            f = np.stack([a, b, c, d], 2).reshape(-1, 4, 3)
            n = unit(np.cross(f[:, 2] - f[:, 0], f[:, 3] - f[:, 1]))
            k = len(f)
            at = np.zeros((k * 4, 3), np.float32)
            idx = np.arange(k)[:, None] * 4
            t = np.concatenate([idx + [0, 1, 2], idx + [0, 2, 3]])
            self.add(f.reshape(-1, 3), np.repeat(n, 4, 0), at, t, mat, part)
            return part
        if wrap:
            dc = np.roll(P, -1, 1) - np.roll(P, 1, 1)
        else:
            dc = np.gradient(P, axis=1)
        dr = np.gradient(P, axis=0)
        n = np.cross(dc, dr)
        # a pinched end (a cap) has no direction of its own: it takes its neighbors'
        l = np.linalg.norm(n, axis=2)
        for r, s in ((0, 1), (R - 1, R - 2)):
            if R > 1 and l[r].max() < 1e-4 * (l.max() + 1e-9) or np.linalg.norm(P[r] - P[r].mean(0), axis=1).max() < 1e-6:
                n[r] = unit(n[s]).mean(0) + 1e-9
        n = unit(n)
        at = np.zeros((R, C, 3), np.float32)
        if tone is not None:
            at[..., 0] = tone
        at[..., 1] = np.linspace(0, 1, R)[:, None]
        at[..., 2] = np.linspace(0, 1, C)[None]
        i = np.arange(R * C).reshape(R, C)
        if wrap:
            i = np.concatenate([i, i[:, :1]], 1)
        a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
        t = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
        self.add(P.reshape(-1, 3), n.reshape(-1, 3), at.reshape(-1, 3), t, mat, part)
        return part

    def tube(self, path, ra, rb=None, mat=0, side=(0, 0, 1), n=14, seg=18, part=None, tone=None, caps=True, fold=None, flat=False, twist=0., cap=.8):
        """A tube along `path`. Its cross-section is an ellipse: ra toward `side` (as near as the path
        allows), rb across it; both may change along the way. fold(u, ang) scales the radius."""
        path = curve(path, n) if len(path) != n or n > 3 else np.asarray(path, float)
        ra = curve(np.atleast_1d(ra).reshape(-1, 1), n)[:, 0] if np.size(ra) > 1 else np.full(n, float(np.ravel(ra)[0]))
        rb = ra if rb is None else (curve(np.atleast_1d(rb).reshape(-1, 1), n)[:, 0] if np.size(rb) > 1 else np.full(n, float(np.ravel(rb)[0])))
        ra, rb = np.maximum(ra, .01), np.maximum(rb, .01)
        T = unit(np.gradient(path, axis=0))
        S = np.asarray(side, float) - (T @ np.asarray(side, float))[:, None] * T
        S = unit(S)
        B = np.cross(T, S)
        an = np.linspace(0, 2 * np.pi, seg, endpoint=False) + twist
        u = np.linspace(0, 1, n)
        k = np.ones((n, seg)) if fold is None else fold(u[:, None], an[None])
        P = path[:, None] + (S[:, None] * (np.cos(an)[None, :, None] * (ra[:, None] * k)[..., None])
                             + B[:, None] * (np.sin(an)[None, :, None] * (rb[:, None] * k)[..., None]))
        capk = cap
        if caps:
            # rounded ends
            def cap(i, d):
                rr = min(ra[i], rb[i])
                rows = []
                for q in (.92, .7, .38, 0.):
                    rows.append(path[i] + d * T[i] * rr * np.sqrt(1 - q * q) * capk + (P[i] - path[i]) * q)
                return rows
            top = cap(0, -1)[::-1]
            end = cap(n - 1, 1)
            P = np.concatenate([np.stack(top), P, np.stack(end)])
            if tone is not None and np.ndim(tone):
                tone = np.asarray(tone, float)
                tone = np.concatenate([np.repeat(tone[:1], 4, 0), tone, np.repeat(tone[-1:], 4, 0)])
        return self.grid(P, mat, part, tone, wrap=True, flat=flat)

    def ball(self, c, r, mat, axes=None, part=None, seg=16, rows=11, tone=None, shape=None):
        """An ellipsoid; r one size or three, axes the 3 directions they lie along."""
        r = np.broadcast_to(np.asarray(r, float), 3)
        A = np.eye(3) if axes is None else np.asarray(axes, float)
        th = np.linspace(0, np.pi, rows)
        ph = np.linspace(0, 2 * np.pi, seg, endpoint=False)
        d = np.stack([np.sin(th)[:, None] * np.cos(ph), np.broadcast_to(-np.cos(th)[:, None], (rows, seg)), np.sin(th)[:, None] * np.sin(ph)], 2)
        if shape is not None:
            d = d * shape(d)[..., None]
        P = np.asarray(c, float) + (d * r) @ A
        return self.grid(P, mat, part, tone, wrap=True)

    def blade(self, base, tip, wide, half, thick, mat, part=None, outline=None, tone=0.):
        """A flat blade with a ridge: outline is [(along 0..1, half width 0..1)]."""
        base, tip = np.asarray(base, float), np.asarray(tip, float)
        w = unit(np.asarray(wide, float) - unit(tip - base) * (unit(tip - base) @ np.asarray(wide, float)))
        z = unit(np.cross(unit(tip - base), w)) * thick
        rows = []
        for a, h in (outline or [(0, 1), (.8, .8), (1, 0)]):
            c = lerp(base, tip, a)
            k = min(1., h * 2)
            rows.append([c - w * half * h, c + z * k, c + w * half * h, c - z * k])
        return self.grid(np.array(rows), mat, part, tone, wrap=True, flat=True)

    def arrays(self):
        return (np.concatenate(self.v), np.concatenate(self.n), np.concatenate(self.a).astype(np.float32),
                np.concatenate(self.t).astype(np.int32), np.concatenate(self.m), np.concatenate(self.p))


def draw(mesh, box, scale, light, soft=None):
    """Draws a mesh into the layers a look is painted from. box = (x0, y0, w, h) in game pixels,
    scale = samples to a game pixel. light = the direction the light comes from; soft = (how broad, how many)."""
    v, n, a, t, m, p = mesh.arrays()
    x0, y0, w, h = box
    W, H = int(round(w * scale)), int(round(h * scale))
    L = lib()
    f = lambda q: q.ctypes.data_as(ctypes.c_void_p)
    s = np.empty_like(v, np.float32)
    s[:, 0] = (v[:, 0] - x0) * scale; s[:, 1] = (v[:, 1] - y0) * scale; s[:, 2] = v[:, 2] * scale
    s = np.ascontiguousarray(s); n = np.ascontiguousarray(n, np.float32)
    a = np.ascontiguousarray(a); t = np.ascontiguousarray(t)
    Z = np.full(W * H, -1e9, np.float32); M = np.zeros(W * H, np.int32); P = np.zeros(W * H, np.int32)
    N = np.zeros(W * H * 3, np.float32); A = np.zeros(W * H * 3, np.float32)
    L.raster(W, H, len(t), f(t), f(s), f(n), f(a), f(m), f(p), f(Z), f(M), f(P), f(N), f(A))
    N = N.reshape(H, W, 3)
    hit = M.reshape(H, W) > 0
    Z = Z.reshape(H, W)
    ys, xs = np.mgrid[0:H, 0:W]
    pos = np.stack([(xs + .5) / scale + x0, (ys + .5) / scale + y0, Z / scale], 2)

    def cast(light, scale_=scale):
        """0..1: how much of this light something else stands before"""
        l = unit(light)
        r = unit(np.cross([0, 1, 0], l)); u = np.cross(l, r)
        B = np.stack([r, u, l])
        q = v @ B.T * scale_
        lo, hi = q[:, :2].min(0) - 2, q[:, :2].max(0) + 2
        SW, SH = (hi - lo).astype(int) + 1
        qs = np.ascontiguousarray(np.stack([q[:, 0] - lo[0], q[:, 1] - lo[1], q[:, 2]], 1), np.float32)
        SZ = np.full(SW * SH, -1e9, np.float32)
        L.raster(int(SW), int(SH), len(t), f(t), f(qs), f(n), f(a), f(m), f(p), f(SZ), None, None, None, None)
        SZ = SZ.reshape(SH, SW)
        lq = (pos + N * .35) @ B.T * scale_
        shade = np.zeros((H, W), np.float32)
        ix, iy = lq[..., 0] - lo[0], lq[..., 1] - lo[1]
        R = max(1, scale_ * .3)
        for dx, dy in ((-R, -R), (R, -R), (R, R), (-R, R), (0, 0)):
            gx = np.clip(np.nan_to_num(ix + dx).astype(int), 0, SW - 1); gy = np.clip(np.nan_to_num(iy + dy).astype(int), 0, SH - 1)
            shade += (SZ[gy, gx] > lq[..., 2] + .55 * scale_) & hit
        return shade / 5
    if soft:                                                     # a lamp as broad as a window: many small ones, side by side
        l = unit(light); r = unit(np.cross([0, 1, 0], l)); u = np.cross(l, r); shade = 0
        for i in range(soft[1]):
            q = np.sqrt((i + .5) / soft[1]) * soft[0]; w = i * 2.39996
            shade = shade + cast(l + (r * np.cos(w) + u * np.sin(w)) * q, max(3., scale * .5)) / soft[1]
    else:
        shade = cast(light)
    return {"W": W, "H": H, "scale": scale, "box": box, "z": Z / scale, "m": M.reshape(H, W), "p": P.reshape(H, W),
            "n": N, "tone": A.reshape(H, W, 3)[..., 0], "u": A.reshape(H, W, 3)[..., 1], "w": A.reshape(H, W, 3)[..., 2],
            "shade": shade, "hit": hit}
