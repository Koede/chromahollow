"""The looks: how a figure is proportioned, and how what geom.draw gives is turned into a picture.
Each look is {name, px: picture pixels to a game pixel, build(kind): Build, paint(G, kind): RGBA}."""
import numpy as np
from geom import V, unit, smooth
from body import Build, MATS, MAT

SS = 4   # samples to a picture pixel, each way


# ---------------------------------------------------------------- colors: value ramps, as the worlds have them
def _ramp(stops):
    xs = np.array([s[0] for s in stops]); cs = np.array([s[1] for s in stops], float) / 255
    return lambda v: np.stack([np.interp(np.clip(v, 0, 1), xs, cs[:, i]) for i in range(3)], -1)


GRAY = _ramp([(0, (7, 7, 10)), (.12, (24, 24, 31)), (.3, (62, 62, 74)), (.5, (114, 114, 126)), (.7, (170, 170, 178)), (.86, (218, 218, 222)), (1, (250, 250, 250))])
RED = _ramp([(0, (10, 2, 5)), (.1, (32, 5, 10)), (.22, (66, 9, 16)), (.34, (106, 16, 23)), (.46, (150, 25, 32)), (.58, (190, 42, 47)), (.7, (217, 94, 94)), (.82, (236, 154, 152)), (.92, (247, 202, 198)), (1, (253, 232, 228))])

TONES = {
    "iris": dict(skin=.90, hair=.15, hood=.34, cloak=.27, lining=.13, scarf=.80, tunic=.45, sleeve=.40, leather=.24, pants=.36, wrap=.70, boot=.20,
                 steel=.74, blade=.96, wood=.3, dark=.03, gold=.78, eye=1., banner=.8, mark=.5, plate=.5, drum=.4, paper=.9, axe=.17),
    "pike": dict(skin=.7, hair=.1, hood=.3, cloak=.22, lining=.12, scarf=.9, tunic=.27, sleeve=.33, leather=.18, pants=.20, wrap=.5, boot=.15,
                 steel=.72, blade=.97, wood=.30, dark=.015, gold=.8, eye=1., banner=.56, mark=.9, plate=.46, drum=.4, paper=.9, axe=.2),
    "bearer": dict(skin=.7, hair=.1, hood=.17, cloak=.14, lining=.05, scarf=.36, tunic=.20, sleeve=.17, leather=.12, pants=.13, wrap=.30, boot=.10,
                   steel=.62, blade=.98, wood=.26, dark=.0, gold=.80, eye=1., banner=.57, mark=.94, plate=.27, drum=.4, paper=.9, axe=.2),
    "drummer": dict(skin=.80, hair=.9, hood=.3, cloak=.36, lining=.14, scarf=.95, tunic=.25, sleeve=.36, leather=.13, pants=.24, wrap=.86, boot=.13,
                    steel=.72, blade=.95, wood=.58, dark=.04, gold=.80, eye=.05, banner=.56, mark=.9, plate=.4, drum=.46, paper=.93, axe=.2),
}
ink = lambda kind: (GRAY if kind == "iris" else RED)
SHINY = {MAT[m] for m in ("steel", "blade", "plate", "gold", "axe")}


def base(G, kind, tones=None):
    t = np.zeros(len(MATS))
    for k, v in (tones or TONES)[kind].items():
        t[MAT[k]] = v
    b = t[G["m"]]
    # the bearer's cloth carries a device: a pale bar and a broken ring
    if kind == "bearer":
        ban = (G["m"] == MAT["banner"])
        u, w = G["u"], G["w"]
        big = ban & (G["p"] == np.bincount(G["p"][ban]).argmax() if ban.any() else False)
        # a device cut in two: a lozenge with its lower half gone, between two pale bands
        e = np.abs(u - .46) / .24 + np.abs(w - .46) / .27
        ring = (e < 1) & ~(e < .52) & ~((u > .50) & (w < .46)) | (e < .24)
        bar = (np.abs(w - .87) < .035) | (np.abs(w - .10) < .025)
        b = np.where(big & (ring | bar), .90, b)
    if kind in ("pike",):
        ban = (G["m"] == MAT["banner"])
        b = np.where(ban & (np.abs(G["w"] - .5) < .10) & (G["u"] > .1) & (G["u"] < .78), .88, b)
    return b


def light(G, L, amb=.34, wrap=.15, back=.0):
    n = G["n"]
    l = unit(np.asarray(L, float))
    nl = (n * l).sum(2)
    sh = G["shade"] * np.where((G["m"] == MAT["skin"]) & (G.get("kind") == "iris"), .45, 1.)
    d = np.clip((nl + wrap) / (1 + wrap), 0, 1) * (1 - sh)
    sky = .5 - .5 * n[..., 1]
    h = unit(l + V(0, 0, 1))
    sp = np.clip((n * h).sum(2), 0, 1)
    return d, amb * (.55 + .45 * sky), sp, nl


def shift(a, dx, dy, fill):
    o = np.full_like(a, fill)
    H, W = a.shape[:2]
    o[max(0, dy):H + min(0, dy), max(0, dx):W + min(0, dx)] = a[max(0, -dy):H + min(0, -dy), max(0, -dx):W + min(0, -dx)]
    return o


def ring(r):
    r = max(1, int(round(r)))
    out = []
    for a in np.linspace(0, 2 * np.pi, 8 if r < 3 else 16, endpoint=False):
        q = (int(round(np.cos(a) * r)), int(round(np.sin(a) * r)))
        if q not in out:
            out.append(q)
    return out


def behind(G, r, step):
    """where a surface lies just behind an edge of something nearer (a contour inside the figure)"""
    z = np.where(G["hit"], G["z"], -1e6)
    m = np.zeros_like(z, bool)
    for dx, dy in ring(r):
        q = shift(z, dx, dy, -1e6)
        m |= (q > z + step)
    return m & G["hit"]


def blur(a, r):
    r = max(1, int(r))
    a = np.asarray(a, np.float32)
    for _ in range(2):
        for ax in (0, 1):
            n = a.shape[ax]
            c = np.concatenate([np.zeros_like(np.take(a, [0], ax)), np.cumsum(a, ax, dtype=np.float64)], ax)
            i = np.arange(n)
            a = ((np.take(c, np.minimum(n, i + r + 1), ax) - np.take(c, np.maximum(0, i - r), ax)) / (np.minimum(n, i + r + 1) - np.maximum(0, i - r)).reshape([-1 if q == ax else 1 for q in range(a.ndim)])).astype(np.float32)
    return a


def hollow(G, r):
    """0..1: how much something nearer crowds a point (creases, under straps, behind limbs)"""
    h = G["hit"].astype(np.float32)
    z = np.where(G["hit"], G["z"], 0)
    w = blur(h, r) + 1e-6
    m = blur(z, r) / w
    return np.clip((m - z) / (r / G["scale"] * 1.6), 0, 1) * h


def down(a, k):
    H, W = a.shape[0] // k, a.shape[1] // k
    return a[:H * k, :W * k].reshape((H, k, W, k) + a.shape[2:]).mean((1, 3))


def common(G, k, key="p"):
    """for each picture pixel: its most common part, and the samples that belong to it"""
    a = np.where(G["hit"], G[key], 0)
    H, W = a.shape[0] // k, a.shape[1] // k
    q = a[:H * k, :W * k].reshape(H, k, W, k).transpose(0, 2, 1, 3).reshape(H, W, k * k)
    c = (q[..., None] == q[..., None, :]).sum(-1)
    c = np.where(q == 0, -1, c)
    best = np.take_along_axis(q, c.argmax(-1)[..., None], -1)
    cover = (q > 0).mean(-1)
    return best[..., 0], cover, (q == best)


def pick(v, own, k):
    H, W = v.shape[0] // k, v.shape[1] // k
    q = v[:H * k, :W * k].reshape(H, k, W, k).transpose(0, 2, 1, 3).reshape(H, W, k * k)
    return (q * own).sum(-1) / np.maximum(1, own.sum(-1))


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16. + 1 / 32


# ---------------------------------------------------------------- pixels
def pixels(G, kind, L, steps, dither=0., line=.55, outline=True, rim=.5, step=1.1, contrast=1., amb=.34, crease=.5, small=3):
    k = int(round(G["scale"] / G["px"]))
    d, a, sp, nl = light(G, L, amb)
    b = base(G, kind)
    lit = d * .82 + a
    lit = lit * (1 - crease * hollow(G, G["scale"] * 1.5)) + .055 * G["tone"]
    shiny = np.isin(G["m"], list(SHINY))
    v = b * (.30 + .92 * lit) + .03 * lit
    v = np.where(shiny, b * (.18 + .75 * lit) + .55 * sp ** 14 * (1 - .7 * G["shade"]), v)
    v = (v - .5) * contrast + .5
    own_p, cover, own = common(G, k)
    val = pick(v, own, k)
    mat = np.rint(pick(G["m"].astype(float), own, k)).astype(int)
    on = cover >= .42
    H, W = val.shape
    ys, xs = np.mgrid[0:H, 0:W]
    if dither:
        val = val + (BAYER[ys % 4, xs % 4] - .5) * dither / steps
    # hard steps, spaced evenly in how light they look
    q = np.clip(np.rint(np.clip(val, 0, 1) ** .72 * steps), 0, steps) / steps
    # specks one pixel big are noise, not light
    for _ in range(1):
        n4 = np.stack([shift(q, 1, 0, -1), shift(q, -1, 0, -1), shift(q, 0, 1, -1), shift(q, 0, -1, -1)], -1)
        p4 = np.stack([shift(own_p, 1, 0, -1), shift(own_p, -1, 0, -1), shift(own_p, 0, 1, -1), shift(own_p, 0, -1, -1)], -1)
        same = p4 == own_p[..., None]
        alone = (same.sum(-1) >= small) & ((n4 != q[..., None]) | ~same).all(-1)
        fix = np.where(same, n4, 0).sum(-1) / np.maximum(1, same.sum(-1))
        q = np.where(alone, np.rint(fix * steps) / steps, q)
    q = q ** (1 / .72)
    # contours inside the figure: the farther side of a step goes dark
    z = pick(np.where(G["hit"], G["z"], 0), own, k)
    z = np.where(on, z, -1e6)
    edge = np.zeros_like(on)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        zz, pp = shift(z, dx, dy, -1e6), shift(own_p, dx, dy, 0)
        edge |= on & (zz > z + step) & (pp != own_p)
    thin = np.isin(mat, [MAT["eye"], MAT["dark"], MAT["blade"], MAT["wood"], MAT["gold"]])
    q = np.where(edge & ~thin, q * (1 - line), q)
    # a line of light along the edge the light finds, one pixel wide
    if rim:
        l = np.asarray(L, float)
        sx, sy = -int(np.sign(l[0])), 1
        off = on & (~shift(on, sx, 0, False) | ~shift(on, 0, sy, False))
        q = np.where(off & ~thin & ~edge, np.clip(q + rim * (.16 + .30 * q), 0, 1), q)
    col = ink(kind)(q)
    out = np.zeros((H, W, 4)); out[..., :3] = col; out[..., 3] = on
    if outline:
        rimo = ~on & (shift(on, 1, 0, False) | shift(on, -1, 0, False) | shift(on, 0, 1, False) | shift(on, 0, -1, False))
        out[rimo, :3] = ink(kind)(np.array(.0)); out[rimo, 3] = 1
    return out


# ---------------------------------------------------------------- brush
def noise(shape, cell, seed=0):
    rng = np.random.RandomState(seed)
    H, W = shape
    gh, gw = int(H / cell[1]) + 3, int(W / cell[0]) + 3
    g = rng.rand(gh, gw)
    y, x = np.arange(H) / cell[1], np.arange(W) / cell[0]
    iy, ix = y.astype(int), x.astype(int)
    fy, fx = smooth(y - iy)[:, None], smooth(x - ix)[None]
    q = lambda a, b: g[np.ix_(iy + a, ix + b)]
    return (q(0, 0) * (1 - fx) + q(0, 1) * fx) * (1 - fy) + (q(1, 0) * (1 - fx) + q(1, 1) * fx) * fy


def painted(G, kind, L):
    s = G["scale"]
    k = int(round(s / G["px"]))
    g = dict(G)
    H, W = G["hit"].shape
    n1 = noise((H, W), (s * 1.3, s * 3.4), 1) - .5
    n2 = noise((H, W), (s * .5, s * 1.5), 2) - .5
    g["n"] = unit(G["n"] + np.stack([n1 * .7, n2 * .5, 0 * n1], 2) * np.where(np.isin(G["m"], list(SHINY)), .12, 1.)[..., None])
    d, a, sp, nl = light(g, L, .30, .35)
    b = base(G, kind)
    lit = smooth(d * 1.15) * .95 + a
    lit = lit * (1 - .62 * hollow(G, s * 1.6)) * (1 - .25 * hollow(G, s * .6)) + .05 * G["tone"]
    v = b * (.16 + 1.02 * lit) + .035 * lit
    shiny = np.isin(G["m"], list(SHINY))
    v = np.where(shiny, b * (.12 + .75 * lit) + .75 * sp ** 18 * (1 - .8 * G["shade"]) + .10 * (n1 > .22), v)
    # light from behind, along the far edge
    bl = unit(V(-np.sign(L[0]) * .9, -.35, -.55))
    rim = np.clip((G["n"] * bl).sum(2) + .42, 0, 1) ** 1.5
    v = v + rim * .42 * (.35 + b)
    # laid on in strokes: a few broad steps with soft, broken edges
    q = v * 9 + (n1 + n2) * .9
    st = (np.floor(q) + smooth((q - np.floor(q) - .5) * 2.4 + .5)) / 9
    v = .55 * st + .45 * v
    edge = behind(G, s * .28, 1.0)
    v = np.where(edge, v * .45, v)
    v = np.where(G["m"] == MAT["eye"], 1. if kind != "drummer" else .04, v)
    ramp = ink(kind)
    col = ramp(np.clip(v, 0, 1))
    # shadows cool, lights warm
    warm = np.clip(v, 0, 1)[..., None]
    if kind == "iris":
        col = col * (1 - .10 * (1 - warm)) + (1 - warm) * .055 * np.array([.35, .2, .9]) * G["hit"][..., None] + warm ** 3 * .05 * np.array([1, .75, .4])
    else:
        col = col + (1 - warm) * .05 * np.array([.5, 0, .7])
    al = G["hit"].astype(float)
    out = np.concatenate([np.clip(col, 0, 1) * al[..., None], al[..., None]], 2)
    out = down(out, k)
    out[..., :3] /= np.maximum(out[..., 3:], 1e-6)
    return out


# ---------------------------------------------------------------- pen
def pen(G, kind, L):
    s = G["scale"]
    k = int(round(s / G["px"]))
    d, a, sp, nl = light(G, L, .30, .05)
    b = base(G, kind)
    H, W = G["hit"].shape
    lit = d * .85 + a
    lit = lit * (1 - .7 * hollow(G, s * 1.4)) + .10 * G["tone"]
    t = (b ** .8) * (.15 + 1.05 * lit)
    shiny = np.isin(G["m"], list(SHINY))
    t = np.where(shiny, t + .5 * sp ** 10, t)
    ys, xs = np.mgrid[0:H, 0:W] / s
    # strokes wrap the form: their direction bends with the surface
    bend = G["n"][..., 0] * 1.5 + G["n"][..., 1] * .8
    w1 = np.abs(((xs * .72 + ys * .72 + bend) / 1.25) % 1 - .5) * 2
    w2 = np.abs(((xs * .72 - ys * .72 - bend) / 1.25) % 1 - .5) * 2
    dark = 1 - np.clip(t, 0, 1)
    black = (w1 < (dark - .34) * 1.75) | (w2 < (dark - .66) * 2.4) | (t < .10)
    line = behind(G, s * .34, .8)
    paper = np.where(black, .015, np.where(t > .52, .97, .80))
    if kind != "iris":                                     # one flat color under the pen
        paper = np.where(black, .02, np.where(t > .74, .96, np.where(b > .5, .66, .50)))
    else:
        paper = np.where(black, .015, np.where(t > .5, .98, .66))
    paper = np.where(line, .01, paper)
    # white scratched along the lit edges of the black
    hit = G["hit"]
    lx = int(np.sign(L[0])) * int(s * .38)
    out_l = hit & (~shift(hit, -lx, 0, False) | ~shift(hit, 0, int(s * .38), False))
    paper = np.where(out_l & (b < .6), .93, paper)
    paper = np.where(G["m"] == MAT["eye"], 1. if kind != "drummer" else 0., paper)
    fat = np.zeros_like(hit)
    for r in (s * .3, s * .62):
        for dx, dy in ring(r):
            fat |= shift(hit, dx, dy, False)
    col = ink(kind)(paper)
    col[~hit] = ink(kind)(np.array(.0))
    al = fat.astype(float)
    out = down(np.concatenate([col * al[..., None], al[..., None]], 2), k)
    out[..., :3] /= np.maximum(out[..., 3:], 1e-6)
    return out


# ---------------------------------------------------------------- glass
def glass(G, kind, L):
    s = G["scale"]
    k = int(round(s / G["px"]))
    hit = G["hit"]
    d, a, sp, nl = light(G, L, .42, .4)
    b = base(G, kind)
    # panes: a part is cut along its length and round it, and wherever its face turns
    big = {MAT[m]: v for m, v in dict(cloak=(3, 7), lining=(2, 5), banner=(4, 4), hood=(2, 7), tunic=(3, 5), plate=(2, 5), sleeve=(2, 3), pants=(2, 3), scarf=(1, 9), drum=(1, 10), paper=(1, 1)).items()}
    cu, cw = np.ones(len(MATS)), np.full(len(MATS), 2.)
    for m, (x, y) in big.items():
        cu[m], cw[m] = x, y
    u = np.clip(G["u"], 0, .9999); w = np.clip(G["w"], 0, .9999)
    cu, cw = cu[G["m"]], cw[G["m"]]
    j = np.floor(u * cu + .28 * np.sin(np.floor(w * cw) * 2.4))
    c = np.floor(w * cw + .30 * np.sin(j * 1.9))
    pid = (G["p"] * 1009 + (j + 3) * 31 + (c + 3)).astype(np.int64) * hit
    ids, inv = np.unique(pid, return_inverse=True)
    inv = inv.reshape(pid.shape)
    cnt = np.bincount(inv.ravel()).astype(float)
    lit = b * (.42 + .82 * (d * .8 + a))
    mean = np.bincount(inv.ravel(), lit.ravel()) / cnt
    rng = np.random.RandomState(3)
    mean = mean * (1 + (rng.rand(len(ids)) - .5) * .42) + (rng.rand(len(ids)) - .5) * .03
    v = mean[inv]
    lead = np.zeros_like(hit)
    r = s * .22
    for dx, dy in ring(r):
        lead |= shift(pid, dx, dy, 0) != pid
    lead &= hit
    tiny = np.isin(G["m"], [MAT["eye"], MAT["dark"], MAT["wood"], MAT["leather"], MAT["gold"], MAT["steel"], MAT["skin"], MAT["hair"]])
    soft = behind(G, s * .3, .8)
    lead = np.where(tiny, soft, lead)
    # each pane is brighter where the light comes through its middle, and streaked like blown glass
    far = blur((~lead & hit).astype(np.float32), int(s * .8))
    H, W = hit.shape
    streak = noise((H, W), (s * 1.0, s * 6), 5) - .5
    v = v * (.72 + .62 * far) * (1.10 + .28 * streak) + .07
    v = np.where(G["m"] == MAT["eye"], 1. if kind != "drummer" else .04, v)
    v = np.where(lead, .0, v)
    fat = hit.copy()
    for dx, dy in ring(s * .55) + ring(s * .28):
        fat |= shift(hit, dx, dy, False)
    x = np.clip(v, 0, 1)
    if kind == "iris":
        col = GRAY(x)
        tint = rng.rand(len(ids), 1) * np.array([[.03, .05, .10]]) + rng.rand(len(ids), 1) * np.array([[.05, .03, .0]])
        col = np.where(lead[..., None], col, col + tint[inv] * x[..., None])
    else:
        # deep saturated reds, only the brightest panes going to rose
        col = RED(x); sat = np.array([1.12, .72, .70])
        col = np.where((x < .72)[..., None], col * sat, col)
    col[~hit] = (.03, .02, .03)
    al = fat.astype(float)
    out = down(np.concatenate([np.clip(col, 0, 1) * al[..., None], al[..., None]], 2), k)
    out[..., :3] /= np.maximum(out[..., 3:], 1e-6)
    return out


# ---------------------------------------------------------------- the six
def _b(common, **by):
    return lambda kind: Build(**{**common, **by.get(kind, {})})


LOOKS = {
    1: dict(name="Solid pixels", px=1, paint=lambda G, k, L: pixels(G, k, L, 7, rim=.55, crease=.55, contrast=1.08),
            build=_b(dict(heads=5.7, hand=.036, foot=.13, upper=.034, fore=.032, wrist=.025, thigh=.050, knee=.038, calf=.042, ankle=.028, shoulder=.128, chest=.080, leg=.475),
                     pike=dict(heads=5.2, shoulder=.145, chest=.092, waist=.080, hip=.090, upper=.042, fore=.040, thigh=.060, calf=.048), bearer=dict(shoulder=.140, heads=6.2),
                     drummer=dict(heads=4.9, shoulder=.128, waist=.085, chest=.090, hip=.090))),
    2: dict(name="Big heads", px=1, paint=lambda G, k, L: pixels(G, k, L, 4, rim=.4, line=.75, crease=.4, contrast=1.12, step=.9),
            build=_b(dict(heads=3.7, hand=.056, foot=.19, upper=.044, fore=.046, wrist=.040, thigh=.062, knee=.052, calf=.058, ankle=.045, shoulder=.128, chest=.098, waist=.086, hip=.092, leg=.37, arm=.36, neck=.034, fold=.5, crease=0., eyes=1.6),
                     pike=dict(heads=3.4, shoulder=.150, waist=.105, hip=.110), bearer=dict(heads=4.1, shoulder=.155), drummer=dict(heads=3.3, waist=.115, hip=.115, chest=.11))),
    3: dict(name="Fine pixels", px=2, paint=lambda G, k, L: pixels(G, k, L, 9, dither=.8, rim=.5, line=.62, crease=.75, contrast=1.12, step=.7),
            build=_b(dict(heads=6.5, hand=.032, foot=.122, fold=1.15, shoulder=.124, chest=.076),
                     pike=dict(heads=5.9, shoulder=.146, chest=.090, waist=.076, hip=.086, upper=.040, fore=.037, thigh=.057, calf=.046), bearer=dict(heads=6.9, shoulder=.136),
                     drummer=dict(heads=5.5, waist=.080, chest=.086, hip=.086))),
    4: dict(name="Painted", px=3, smooth=True, paint=painted,
            build=_b(dict(heads=6.9, fold=1.25, shoulder=.122, hand=.030),
                     pike=dict(heads=6.2, shoulder=.142, chest=.088, waist=.074, hip=.084, upper=.039, fore=.036, thigh=.056, calf=.045), bearer=dict(heads=7.3, shoulder=.134),
                     drummer=dict(heads=5.9, waist=.078, chest=.084, hip=.084))),
    5: dict(name="Pen and ink", px=3, smooth=True, paint=pen,
            build=_b(dict(heads=8.0, leg=.52, arm=.43, waist=.052, hip=.066, thigh=.040, knee=.030, calf=.034, ankle=.021, upper=.026, fore=.026, shoulder=.118, foot=.135, fold=1.6, cloak=1.2),
                     pike=dict(heads=7.0, shoulder=.136, chest=.080), bearer=dict(heads=8.4, shoulder=.134), drummer=dict(heads=6.6, leg=.49, waist=.062))),
    6: dict(name="Stained glass", px=3, smooth=True, paint=glass,
            build=_b(dict(heads=5.6, hand=.036, foot=.135, upper=.036, fore=.035, wrist=.027, thigh=.050, calf=.044, ankle=.030, shoulder=.130, fold=.7, cloak=1.15, eyes=1.3, crease=0.),
                     pike=dict(heads=5.2, shoulder=.148, chest=.092, waist=.080, hip=.090), bearer=dict(heads=6.0, shoulder=.142), drummer=dict(heads=4.9, waist=.088, hip=.09))),
}


# ---------------------------------------------------------------- scenery, in the same hands
def scene(kind, n, only=None):
    """the layers of a scene in a look: [(name, RGBA)], back to front"""
    import geom, scenery as S
    k = LOOKS[n]
    if "scene" in k:                                          # the second set makes its own weather (free.py)
        return k["scene"](kind, k)
    sc = S.SCENES[kind]
    box, L = sc["box"], np.array(sc["light"])
    ss = SS if k["px"] < 3 else 2
    scale = k["px"] * ss
    out = []
    v, pid = S.sky(kind, box, scale)
    H, W = v.shape
    flat = np.zeros((H, W))
    G = dict(W=W, H=H, scale=scale, box=box, px=k["px"], z=flat, m=np.ones((H, W), int), p=np.ones((H, W), int), n=np.zeros((H, W, 3)) + V(0, 0, 1), tone=flat, u=flat, w=flat, shade=flat,
             hit=np.ones((H, W), bool), v=v, pid=pid, layer="sky", disc=S.disc(kind, box, scale))
    out.append(("sky", k["land"](G, kind, L)))
    tone = np.zeros(max(len(S.SM), len(MATS)))
    for a, b in S.TONE[kind].items():
        tone[S.SMAT[a]] = b
    for name, place, mist, to in sc["make"](k.get("crook", 0.), k.get("simple", 1.)):
        G = geom.draw(place.m, box, scale, L); G["px"] = k["px"]
        d, a, sp, nl = light(G, L, .36, .10)
        b = tone[G["m"]]
        lit = (d * .80 + a) * (1 - .55 * hollow(G, scale * 2.0))
        v = b * (.22 + .98 * lit) * (1 + .20 * G["tone"])
        glow = np.isin(G["m"], [S.SMAT["glow"], S.SMAT["ember"]])
        v = np.where(glow, .97, v)
        ys = (np.arange(G["H"]) / scale)[:, None] + box[1]
        m = mist + (.10 * smooth((ys - 60) / 90) if mist else 0)
        v = v * (1 - m) + to * m
        x, y = np.meshgrid(np.arange(G["W"]) / scale, np.arange(G["H"]) / scale)
        G["pid"] = G["p"] * 5003 + (np.floor((x + 4 * np.floor(y / 11)) / 15) * 71 + np.floor(y / 11)).astype(int) * np.isin(G["m"], [S.SMAT[q] for q in ("plaster", "stone", "earth", "hill")])
        G["v"], G["layer"], G["glow"] = np.clip(v, 0, 1), name, glow
        out.append((name, k["land"](G, kind, L)))
    return out


def ramp_of(kind):
    return GRAY if kind in ("iris", "gray") else RED


def land_pixels(steps, dither, line, contrast=1., bands=False):
    def paint(G, kind, L):
        k = int(round(G["scale"] / G["px"]))
        back = G["layer"] != "near"
        own_p, cover, own = common(G, k)
        val = pick(G["v"], own, k)
        val = (val - .3) * contrast + .3
        on = cover >= .45
        H, W = val.shape
        ys, xs = np.mgrid[0:H, 0:W]
        n = steps + (5 if G["layer"] == "sky" else 0)
        dd = dither if G["layer"] != "sky" or bands else max(dither, .75)
        val = val + (BAYER[ys % 4, xs % 4] - .5) * dd / n * .8
        q = np.clip(np.rint(np.clip(val, 0, 1) ** .72 * n), 0, n) / n
        q = q ** (1 / .72)
        z = np.where(on, pick(np.where(G["hit"], G["z"], 0), own, k), -1e6)
        edge = np.zeros_like(on)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            edge |= on & (shift(z, dx, dy, -1e6) > z + 1.0) & (shift(own_p, dx, dy, 0) != own_p)
        glow = pick(G["glow"].astype(float), own, k) > .5 if "glow" in G else np.zeros_like(on)
        q = np.where(edge & ~glow, q * (1 - line * (.35 if back else 1)), q)
        top = on & ~shift(on, 0, 1, False)
        if G["layer"] not in ("sky",):
            q = np.where(top & ~glow, q + (.10 if back else .20), q)
        out = np.zeros((H, W, 4)); out[..., :3] = ramp_of(kind)(q); out[..., 3] = on
        return out
    return paint


def land_painted(G, kind, L):
    s = G["scale"]; k = int(round(s / G["px"]))
    H, W = G["hit"].shape
    sky_ = G["layer"] == "sky"
    a, b = ((s * 14, s * 2.2), (s * 4, s * .9)) if sky_ else ((s * 2.2, s * 5), (s * .8, s * 1.8))
    n1, n2 = noise((H, W), a, 1) - .5, noise((H, W), b, 2) - .5
    v = G["v"]
    q = v * 10 + (n1 * 1.3 + n2 * .9)
    st = (np.floor(q) + smooth((q - np.floor(q) - .5) * 2.2 + .5)) / 10
    v = .62 * st + .38 * v
    if G["layer"] == "near":
        v = np.where(behind(G, s * .35, 1.2), v * .6, v)
        up = G["hit"] & ~shift(G["hit"], 0, int(s * .7), False); v = np.where(up, v + .16, v)
    if "glow" in G:
        halo = blur(G["glow"].astype(np.float32), int(s * 3))
        v = np.where(G["glow"], .98, v + halo * .5)
    v = np.clip(v, 0, 1); w = v[..., None]
    col = ramp_of(kind)(v)
    col = col + ((1 - w) * .06 * np.array([.35, .3, .95]) + w ** 3 * .05 * np.array([1, .75, .4]) if kind == "gray" else (1 - w) * .06 * np.array([.5, 0, .75]))
    al = G["hit"].astype(float)[..., None]
    o = down(np.concatenate([np.clip(col, 0, 1) * al, al], 2), k); o[..., :3] /= np.maximum(o[..., 3:], 1e-6)
    return o


def land_pen(G, kind, L):
    s = G["scale"]; k = int(round(s / G["px"]))
    H, W = G["hit"].shape
    ys, xs = np.mgrid[0:H, 0:W] / s
    lay = G["layer"]
    t = np.clip(G["v"] / (.62 if lay == "near" else .85), 0, 1) ** .8
    bend = G["n"][..., 0] * 1.5 + G["n"][..., 1] * .8
    if lay == "sky":                                              # long level strokes, broken by the clouds
        t = np.where(G["disc"], np.where(G["v"] > .62, 1., .55), t * .86)
        w1 = np.abs((ys / 2.1 + .35 * np.sin(xs * .03)) % 1 - .5) * 2; w2 = np.ones_like(w1)
        ink_ = w1 < (1 - t) * 1.05
        pale = .99 if kind == "gray" else .80
        v = np.where(ink_, .03 if kind == "gray" else .13, np.where(t > .72, .97, np.clip(.30 + t * .55, 0, .9) if kind == "gray" else .34 + .30 * t))
    else:
        w1 = np.abs(((xs * .72 + ys * .72 + bend) / 1.5) % 1 - .5) * 2; w2 = np.abs(((xs * .72 - ys * .72 - bend) / 1.5) % 1 - .5) * 2
        dk = 1 - t
        far = lay != "near"
        black = (w1 < (dk - .36) * 1.55) | (w2 < (dk - .70) * 2.2) | (t < .09)
        line = behind(G, s * (.22 if far else .38), .9)
        lo, hi, mid = (.12, .40, .28) if far else (.015, .72, .36)
        if kind == "red":
            lo, hi, mid = (.24, .52, .40) if far else (.02, .56, .30)
        v = np.where(black | line, lo, np.where(t > .62, hi, mid))
        top = G["hit"] & ~shift(G["hit"], 0, int(s * .7), False)
        v = np.where(top & ~far, .95, v)
        if "glow" in G:
            v = np.where(G["glow"], 1., v)
    al = G["hit"].astype(float)[..., None]
    o = down(np.concatenate([ramp_of(kind)(v) * al, al], 2), k); o[..., :3] /= np.maximum(o[..., 3:], 1e-6)
    return o


def land_glass(G, kind, L):
    s = G["scale"]; k = int(round(s / G["px"]))
    hit = G["hit"]; H, W = hit.shape
    lay = G["layer"]
    pid = G["pid"] * hit
    ids, inv = np.unique(pid, return_inverse=True); inv = inv.reshape(pid.shape)
    cnt = np.bincount(inv.ravel()).astype(float)
    mean = np.bincount(inv.ravel(), G["v"].ravel()) / cnt
    j = np.random.RandomState(6).rand(len(ids)) - .5
    v = (mean * (1 + j * (.35 if lay == "sky" else .5)))[inv]
    v = .72 * v + .28 * G["v"]
    lead = np.zeros_like(hit)
    for dx, dy in ring(s * (.20 if lay in ("far", "wood", "mid") else .32)):
        lead |= shift(pid, dx, dy, -1) != pid
    lead &= hit
    lead[:2] = lead[-2:] = False; lead[:, :2] = lead[:, -2:] = False
    small = cnt[inv] < (s * 1.6) ** 2
    lead &= ~small | behind(G, s * .3, 1.)
    far = blur((~lead & hit).astype(np.float32), int(s * 1.1))
    v = v * (.74 + .58 * far) * (1.05 + .3 * (noise((H, W), (s * 1.4, s * 9), 5) - .5)) + .02
    if "glow" in G:
        v = np.where(G["glow"], 1., v)
    v = np.clip(v, 0, 1)
    col = ramp_of(kind)(v)
    r = np.random.RandomState(2)
    if kind == "gray":
        tint = r.rand(len(ids), 1) * np.array([[.0, .025, .07]]) + r.rand(len(ids), 1) * np.array([[.045, .02, .0]])
        col = col + tint[inv] * (v[..., None] + .2)
    else:
        col = np.where((v < .8)[..., None], col * np.array([1.12, .8, .8]), col)
    dark = (.10, .10, .12) if lay != "near" and kind == "gray" else ((.17, .02, .04) if lay != "near" else (.02, .015, .02))
    col = np.where(lead[..., None], np.array(dark), col)
    al = hit.astype(float)[..., None]
    o = down(np.concatenate([np.clip(col, 0, 1) * al, al], 2), k); o[..., :3] /= np.maximum(o[..., 3:], 1e-6)
    return o


LOOKS[1]["land"] = land_pixels(8, .35, .55, 1.05)
LOOKS[2].update(land=land_pixels(4, .0, .85, 1.18, bands=True), crook=5., simple=1.9)
LOOKS[3]["land"] = land_pixels(11, .8, .6, 1.08)
LOOKS[4]["land"] = land_painted
LOOKS[5].update(land=land_pen, crook=1.4)
LOOKS[6]["land"] = land_glass
