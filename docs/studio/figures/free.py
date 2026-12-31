"""The second set of looks, 7 to 12: freer takes on Fine pixels and Painted. Each has its own light, weather, color
script and way of building a body, not only its own brush. Registers itself in looks.LOOKS."""
import ctypes
import numpy as np
import geom, looks, scenery as S
from geom import V, unit, smooth, lerp
from body import MATS, MAT
from looks import LOOKS, _ramp, _b, blur, down, shift, ring, behind, hollow, light, noise, base, common, pick, BAYER, SHINY

SHOW = (384, 216)
MOON = (226, 62, 43)            # one moon for every world: where it hangs in these views, and how large
rgb = lambda *c: np.array(c, float) / 255

# ---------------------------------------------------------------- color scripts: how each world runs from dark to light
NIGHT = _ramp([(0, (8, 9, 17)), (.14, (24, 27, 42)), (.32, (58, 64, 84)), (.52, (108, 114, 132)), (.72, (168, 170, 178)), (.88, (222, 220, 214)), (1, (254, 250, 240))])
DUSK = _ramp([(0, (15, 3, 17)), (.12, (42, 6, 30)), (.27, (86, 10, 36)), (.43, (142, 18, 38)), (.58, (194, 38, 48)), (.72, (226, 84, 84)), (.86, (246, 164, 152)), (1, (255, 236, 224))])   # crimson to rose: orange is another world's
HER = _ramp([(0, (10, 10, 18)), (.14, (28, 29, 42)), (.32, (64, 66, 84)), (.52, (116, 118, 132)), (.72, (172, 172, 180)), (.88, (224, 222, 218)), (1, (255, 252, 244))])
HER_RED = _ramp([(0, (14, 8, 20)), (.14, (36, 26, 44)), (.32, (74, 62, 82)), (.52, (128, 114, 128)), (.72, (186, 172, 174)), (.88, (236, 222, 212)), (1, (255, 248, 234))])
MATTINT = np.ones((len(MATS), 3))
for m_, t_ in dict(leather=(1.10, .98, .80), wood=(1.08, .98, .84), steel=(.93, 1.0, 1.10), blade=(.97, 1.0, 1.05), gold=(1.12, 1.06, .62), skin=(1.05, .99, .92), drum=(1.05, 1., .95), axe=(.94, 1., 1.08), wrap=(1.04, 1., .92)).items():
    MATTINT[MAT[m_]] = t_

TONES = {k: dict(v) for k, v in looks.TONES.items()}
TONES["bearer"].update(hood=.40, cloak=.30, lining=.12, scarf=.62, tunic=.36, sleeve=.36, leather=.24, pants=.28, wrap=.52, boot=.20, plate=.50, steel=.74, wood=.34, banner=.62)
TONES["pike"].update(cloak=.30, tunic=.36, sleeve=.40, pants=.28, leather=.24, boot=.20, plate=.54, wood=.36)
TONES["iris"].update(tunic=.50, cloak=.29, sleeve=.44, pants=.40, boot=.24, axe=.24)


def ramp_for(kind, sc):
    if kind == "iris":
        return HER_RED if sc == "red" else HER
    if kind == "drummer" and sc == "gray":                      # his red has only begun to come back
        def f(v):
            c = DUSK(v); g = c @ np.array([.3, .59, .11])
            return c * .74 + g[..., None] * .26
        return f
    return DUSK


def tint(G, kind, amount):
    a = amount * (.45 if kind == "iris" else 1.)
    return 1 + (MATTINT[G["m"]] - 1) * a


def out(col, al, k):
    o = down(np.concatenate([np.clip(col, 0, 1) * al[..., None], al[..., None]], 2), k)
    o[..., :3] /= np.maximum(o[..., 3:], 1e-6)
    return o


def lum(c):
    return c @ np.array([.3, .59, .11])


# ---------------------------------------------------------------- the scene, layer by layer
def layers(sc, k):
    """yields what a painter needs of each layer: b its own tone, lit how the light falls, X, Y, how far back it is"""
    d = S.SCENES[sc]; box = d["box"]; L = np.array(k.get("light", {}).get(sc, d["light"]), float)
    scale = k["px"] * (3 if k["px"] < 3 else 2)
    was = S.DISC[sc]
    S.DISC[sc] = MOON if sc == "gray" else (MOON[0], MOON[1], 30)
    v, pid = S.sky(sc, box, scale)
    S.DISC[sc] = was
    H, W = v.shape
    X, Y = np.meshgrid((np.arange(W) + .5) / scale, (np.arange(H) + .5) / scale)
    md = np.hypot(X - MOON[0], Y - MOON[1])
    disc = smooth((MOON[2] - md) * 1.4 + .5)
    face = S.moon(X - MOON[0], Y - MOON[1], MOON[2])
    # a thin scarf of cloud may cross its foot, never more
    veil = .38 * smooth((S.fbm(X * .011, Y * .055, 3, 5) - .50) * 6) * smooth((Y - MOON[1] - 12) / 26)
    if sc == "red":
        v = v * .88 + .20 * np.exp(-np.clip(md - MOON[2], 0, 999) / 30) * (1 - disc)
    v = v * (1 - disc) + disc * ((.56 + .42 * face) * (1 - veil) + veil * .5)
    yield dict(name="sky", v=v, scale=scale, px=k["px"], hit=np.ones((H, W), bool), X=X, Y=Y, disc=disc, face=face, md=md, depth=1., kind=sc, L=L)
    tone = np.zeros(max(len(S.SM), len(MATS)))
    for a, b in S.TONE[sc].items():
        tone[S.SMAT[a]] = b
    back = {"far": .85, "wood": .68, "mid": .52, "near": 0.}
    for name, place, mist, to in d["make"](k.get("crook", 0.), k.get("simple", 1.), k.get("place")):
        G = geom.draw(place.m, box, scale, L, k.get("soft"))
        dd, am, sp, nl = light(G, L, .36, .10)
        b = tone[G["m"]]
        hol = hollow(G, scale * 2.0)
        glow = np.isin(G["m"], [S.SMAT["glow"], S.SMAT["ember"]])
        G.update(name=name, px=k["px"], b=b, d=dd, am=am, sp=sp, nl=nl, hol=hol, glow=glow, X=X, Y=Y, depth=back[name], kind=sc, L=L)
        if k.get("snow") and sc == "gray":                      # snow on whatever faces up
            q = noise((H, W), (scale * 3, scale * 2), 3) - .5
            w = smooth((-G["n"][..., 1] - .58 + q * .5) * 5) * np.isin(G["m"], [S.SMAT[x] for x in ("roof", "tile", "wood", "beam", "bark", "stone", "hill", "iron")])
            w = np.maximum(w, (Y > 184.6 + q * 5) * (Y < 191 + q * 9) * (name == "near") * 1.)
            b = b * (1 - w) + .92 * w; G["b"] = b; G["snow"] = w
        G["v"] = np.clip(np.where(glow, .97, b * (.22 + .98 * (dd * .8 + am) * (1 - .55 * hol)) * (1 + .2 * G["tone"])), 0, 1)
        yield G


FLOOR = {"gray": lambda X: np.full_like(X, 186.), "red": lambda X: np.where(X < 146.5, 186., 160.)}


def haze(G, foot, top=70.):
    """fog that stands on the ground: 0 up high, `foot` where the floor is, none below it"""
    f = FLOOR[G["kind"]](G["X"])
    q = smooth((G["Y"] - top) / (f - top))
    return foot * q * (G["Y"] < f + .5)


def shafts(sc, occ, source, power=1., length=.9, n=36):
    """light that comes past what stands before it: occ and source at game size"""
    cx, cy, r = MOON
    H, W = occ.shape
    y, x = np.mgrid[0:H, 0:W].astype(float)
    acc = np.zeros((H, W)); src = source * (1 - occ)
    w = 0
    for i in range(n):
        t = i / n * length
        xx, yy = x + (cx - x) * t, y + (cy - y) * t
        ix, iy = np.clip(xx, 0, W - 1).astype(int), np.clip(yy, 0, H - 1).astype(int)
        q = .5 + .5 * i / n
        acc += src[iy, ix] * q; w += q
    return np.clip(blur(acc / w, 1) * power, 0, 1)


def open_air(sc):
    """1 above the ground, 0 in it: light and fog stop at the floor"""
    y, x = np.mgrid[0:SHOW[1], 0:SHOW[0]] + .5
    f = FLOOR[sc](x)
    return np.clip((f - y) / 10, 0, 1)


def up(a, f):
    from PIL import Image
    H, W = a.shape
    return np.asarray(Image.fromarray(a.astype(np.float32)).resize((W * f, H * f), Image.BICUBIC), float)


def small(a, px):
    return down(a, px)


def air(col, al):
    o = np.zeros(al.shape + (4,)); o[..., :3] = col; o[..., 3] = np.clip(al, 0, 1)
    return o


# ---------------------------------------------------------------- 7: painted, then set in pixels
def palette(ramps, n):
    v = np.linspace(0, 1, n)
    return np.concatenate([np.clip(r(v) * t, 0, 1) for r, t in ramps])


PAL = {"gray": palette([(NIGHT, V(1, 1, 1)), (NIGHT, V(.94, .97, 1.07)), (NIGHT, V(1.05, 1.0, .92))], 13), "red": palette([(DUSK, V(1, 1, 1)), (DUSK, V(.90, .92, 1.25)), (DUSK, V(1.04, 1.12, .86))], 14),
       "iris": palette([(HER, V(1, 1, 1)), (HER, V(1.06, 1, .9))], 12), "iris_red": palette([(HER_RED, V(1, 1, 1)), (HER_RED, V(1.1, .95, .9))], 12)}


def to_palette(c, pal, dith):
    H, W = c.shape[:2]
    y, x = np.mgrid[0:H, 0:W]
    q = np.clip(c, 0, 1) + ((BAYER[y % 4, x % 4] - .5) * dith)[..., None]
    w = np.array([.6, 1., .45])
    d = ((q[:, :, None] - pal[None, None]) ** 2 * w).sum(-1)
    return pal[d.argmin(-1)]


def brush_figure(G, kind, sc, strokes=1., rim=.5, soft=2.2):
    """the painted figure as color: broad strokes that follow the form, warm light and cool shade"""
    s = G["scale"]; L = np.asarray(G["L"], float)
    H, W = G["hit"].shape
    n1 = noise((H, W), (s * 1.5, s * 3.6), 1) - .5; n2 = noise((H, W), (s * .55, s * 1.4), 2) - .5
    shiny = np.isin(G["m"], list(SHINY))
    g = dict(G); g["n"] = unit(G["n"] + np.stack([n1 * .8, n2 * .6, 0 * n1], 2) * np.where(shiny, .12, strokes)[..., None])
    d, a, sp, nl = light(g, L, .30, .30)
    b = base(G, kind, TONES)
    lit = smooth(d * 1.12) * 1.0 + a
    lit = lit * (1 - .60 * hollow(G, s * 1.6)) + .06 * G["tone"]
    v = b * (.20 + 1.06 * lit) + .03 * lit
    v = np.where(shiny, b * (.16 + .8 * lit) + .8 * sp ** 16 * (1 - .8 * G["shade"]), v)
    bl = unit(V(-np.sign(L[0]) * .9, -.35, -.5))
    r = np.clip((G["n"] * bl).sum(2) + .40, 0, 1) ** 1.6
    v = v + r * rim * (.30 + b)
    q = v * 8 + (n1 + n2) * strokes
    st = (np.floor(q) + smooth((q - np.floor(q) - .5) * soft + .5)) / 8
    v = np.clip(.6 * st + .4 * v, 0, 1)
    return v, lit, r


def p7(G, kind, L):
    sc = G["scene"]; s = G["scale"]; k = int(round(s / G["px"])); G["L"] = L
    v, lit, r = brush_figure(G, kind, sc)
    v = np.where(behind(G, s * .30, .9), v * .50, v)
    return to_pixels(G, ramp_for(kind, sc)(v) * tint(G, kind, 1.), kind, sc, k)


def to_pixels(G, col, kind, sc, k):
    """a painting set in the game's small pixels, from a palette, with an outline"""
    own_p, cover, own = common(G, k)
    c = np.stack([pick(col[..., i], own, k) for i in range(3)], -1)
    on = cover >= .42
    pal = PAL["iris" + ("_red" if sc == "red" else "")] if kind == "iris" else PAL["red"]
    c = to_palette(c, pal, .045)
    eye = np.rint(pick(G["m"].astype(float), own, k)).astype(int) == MAT["eye"]
    c[eye & on] = (1, 1, 1) if kind != "drummer" else (.06, .02, .05)
    # the outline is a dark of the color it bounds, and opens where the light lands
    n = np.zeros(on.shape + (3,)); cnt = np.zeros(on.shape)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        q = shift(on, dx, dy, False); n += shift(c, dx, dy, 0) * q[..., None]; cnt += q
    o = ~on & (cnt > 0)
    c[o] = n[o] / cnt[o][:, None] * np.array([.30, .24, .38])
    im = np.zeros(on.shape + (4,)); im[..., :3] = c; im[..., 3] = on | o
    return im


def paint_land(G, strokes=1.):
    s = G["scale"]; H, W = G["hit"].shape
    sky_ = G["name"] == "sky"
    a, b = ((s * 16, s * 2.4), (s * 5, s * 1.0)) if sky_ else ((s * 2.4, s * 5), (s * .9, s * 1.8))
    n1, n2 = noise((H, W), a, 1) - .5, noise((H, W), b, 2) - .5
    q = G["v"] * 9 + (n1 * 1.4 + n2) * strokes
    st = (np.floor(q) + smooth((q - np.floor(q) - .5) * 2.0 + .5)) / 9
    v = .62 * st + .38 * G["v"]
    if G["name"] == "near":
        v = np.where(behind(G, s * .3, 1.2), v * .6, v)
        t = G["hit"] & ~shift(G["hit"], 0, int(s * .7), False); v = np.where(t, v + .14, v)
    return np.clip(v, 0, 1), n1


def scene7(sc, k):
    res = []; occ = 0; src = 0
    ramp = NIGHT if sc == "gray" else DUSK
    fog = {"gray": rgb(150, 156, 172), "red": rgb(228, 104, 104)}[sc]
    for G in layers(sc, k):
        px = G["px"]; q = int(round(G["scale"] / px))
        v, n1 = paint_land(G)
        if G["name"] == "sky":
            v = np.clip(np.where(G["disc"] > .5, G["v"] * 1.02, v * 1.02 + .02), 0, 1)
            src = down(G["disc"], int(G["scale"]))
        col = ramp(v)
        m = {"sky": 0, "far": .58, "wood": .42, "mid": .36, "near": 0.}[G["name"]]
        m = np.clip(m + haze(G, .20 if G["name"] != "near" else .24, 70) * (.8 + .9 * n1) * (G["name"] != "sky"), 0, .9)
        if G["name"] == "near":
            m = m * (G["z"] < 6)
        col = col * (1 - m[..., None]) + fog * m[..., None]
        if "glow" in G:
            h = blur(G["glow"].astype(np.float32), int(G["scale"] * 4)); warm = rgb(255, 244, 222) if sc == "gray" else rgb(255, 226, 206)
            col = np.where(G["glow"][..., None], warm, col + warm * np.clip(h * .75, 0, .6)[..., None])
        o = out(col, G["hit"].astype(float), q)
        on = o[..., 3] >= .45
        o[..., :3] = to_palette(o[..., :3], PAL[sc], .075 if G["name"] == "sky" else .05); o[..., 3] = on
        if G["name"] in ("mid", "near"):
            occ = np.maximum(occ, down(G["hit"].astype(float), int(G["scale"])))
        res.append((G["name"], o))
    sh = up(shafts(sc, occ, src, .50) * open_air(sc), k["px"])
    y, x = np.mgrid[0:sh.shape[0], 0:sh.shape[1]]
    a = np.floor(np.clip(sh, 0, .5) * 9 + BAYER[y % 4, x % 4]) / 9 * .62
    res.append(("light", air(ramp(np.array(.95)), a)))
    return res


# ---------------------------------------------------------------- 8: almost dark, and what the lamps find
LAMPS = {"gray": [(1010, 112, 62, 1.0), (1126, 104, 66, .95), (1171, 77, 50, .6), (1240, 50, 60, .7), (1041, 30, 40, .5)], "red": [(2448, 96, 105, 1.35), (2340, 60, 60, .4), (2560, 112, 70, .75)]}
LAMPCOL = {"gray": rgb(255, 250, 236), "red": rgb(255, 204, 176)}
MOONCOL = {"gray": rgb(150, 172, 214), "red": rgb(226, 48, 64)}


def lamps(sc, X, Y, Z, N, at=None):
    """light from the lamps at world places X, Y, Z facing N"""
    a = 0
    for x, y, r, p in at or LAMPS[sc]:
        d = np.stack([x - X, y - Y, 26. - Z], -1); l = np.sqrt((d ** 2).sum(-1)) + 1e-6
        nl = np.clip(((d / l[..., None]) * N).sum(-1) + .25, 0, 1.25) / 1.25
        a = a + p * nl / (1 + (l / r * 2.0) ** 2)
    return a


def p8(G, kind, L):
    sc, s = G["scene"], G["scale"]; k = int(round(s / G["px"]))
    b = base(G, kind, TONES)
    x0, y0 = G["box"][:2]; H, W = G["hit"].shape
    X, Y = np.meshgrid((np.arange(W) + .5) / s + x0, (np.arange(H) + .5) / s + y0)
    f = G["face"]
    N = G["n"] * np.array([f, 1, 1])
    lamp = lamps(sc, G["at"][0] + X * f, G["at"][1] + Y, np.where(G["hit"], G["z"], 0), N)
    shiny = np.isin(G["m"], list(SHINY))
    lamp = lamp * (1 - .55 * hollow(G, s * 1.5)) * np.where(shiny, 1.5, 1.)
    d, a, sp, nl = light(G, L, .3, .0)
    # the moon or the low sun, from behind: only an edge of it
    R = np.clip(1.05 - G["n"][..., 2] * 1.15, 0, 1) ** 1.3 * np.clip(.35 - (G["n"] * unit(V(-L[0], .5, 0))).sum(2), 0, 1)
    alb = (GRAYC if kind == "iris" else ramp_for(kind, sc))(np.clip(b * 1.15 + .06, 0, 1)) * tint(G, kind, 1.)
    dark = rgb(17, 21, 38) if sc == "gray" else rgb(44, 8, 30)
    fill = d * .20 + a * .30
    col = alb * (fill[..., None] * MOONCOL[sc] * 1.25 + dark * .8) + alb * (lamp * 1.15)[..., None] * LAMPCOL[sc]
    col = col + (shiny * sp ** 14 * .5)[..., None] * LAMPCOL[sc]
    own_p, cover, own = common(G, k)
    q = lambda a: pick(a, own, k)
    c = np.stack([q(col[..., i]) for i in range(3)], -1)
    on = cover >= .42
    c = steps(c, 10, .55)
    # one bright line where the far light rounds the edge
    sx = -int(np.sign(L[0]))
    e = on & (~shift(on, sx, 0, False) | ~shift(on, 0, 1, False))
    c[e] = np.clip(c[e] * .5 + (MOONCOL[sc] * (.72 if sc == "gray" else .95) + .12), 0, 1)
    m = np.rint(q(G["m"].astype(float))).astype(int)
    c[(m == MAT["eye"]) & on] = (1, 1, 1) if kind != "drummer" else (.05, .02, .05)
    im = np.zeros(on.shape + (4,)); im[..., :3] = c; im[..., 3] = on
    o = ~on & (shift(on, 1, 0, False) | shift(on, -1, 0, False) | shift(on, 0, 1, False) | shift(on, 0, -1, False))
    im[o, :3] = dark * .35; im[o, 3] = 1
    return im


GRAYC = looks.GRAY


def steps(c, n, dith):
    """hard steps in how light a color is, its hue kept"""
    H, W = c.shape[:2]; y, x = np.mgrid[0:H, 0:W]
    l = np.maximum(c.max(-1), 1e-4)
    q = np.clip(np.rint(np.clip(l, 0, 1.2) ** .6 * n + (BAYER[y % 4, x % 4] - .5) * dith), 0, None) / n
    return np.clip(c * (q ** (1 / .6) / l)[..., None], 0, 1)


def scene8(sc, k):
    res = []
    box = S.SCENES[sc]["box"]
    dark = rgb(17, 21, 38) if sc == "gray" else rgb(44, 8, 30)
    for G in layers(sc, k):
        s = G["scale"]; q = int(round(s / G["px"]))
        if G["name"] == "sky":
            v = G["v"]
            col = (_ramp([(0, (5, 7, 16)), (.35, (18, 24, 44)), (.6, (52, 64, 98)), (.8, (150, 166, 200)), (1, (244, 246, 250))]) if sc == "gray" else
                   _ramp([(0, (13, 2, 14)), (.35, (42, 5, 27)), (.52, (92, 10, 34)), (.66, (158, 26, 44)), (.8, (222, 92, 92)), (.92, (248, 176, 164)), (1, (255, 234, 224))]))(np.clip(v * (1.0 if sc == "gray" else .98), 0, 1))
        else:
            ramp = GRAYC if sc == "gray" else DUSK
            alb = ramp(np.clip(G["b"] * 1.25 * (1 + .35 * G["tone"]) + .05, 0, 1))
            lamp = lamps(sc, G["X"] + box[0], G["Y"] + box[1], np.where(G["hit"], G["z"], 0) + 6, G["n"]) if G["name"] == "near" else 0 * G["b"]
            lamp = lamp * (1 - .6 * G["hol"])
            fill = (G["d"] * .30 + G["am"] * .22) * (1 - .5 * G["hol"])
            col = alb * (fill[..., None] * MOONCOL[sc] * 1.3 + dark * .55) + alb * (lamp * 1.25)[..., None] * LAMPCOL[sc]
            far = {"far": .74, "wood": .60, "mid": .55, "near": .0}[G["name"]]
            m = np.clip(far + haze(G, .25, 90) * (G["name"] != "near"), 0, .92)[..., None]
            col = col * (1 - m) + (rgb(40, 50, 80) if sc == "gray" else rgb(120, 20, 40)) * m * (1.0 if G["name"] == "far" else .72)
            if G["glow"].any():
                h = blur(G["glow"].astype(np.float32), int(s * 5)); h2 = blur(G["glow"].astype(np.float32), int(s * 1.5))
                col = np.where(G["glow"][..., None], LAMPCOL[sc] * 1.05, col + LAMPCOL[sc] * (h * .9 + h2 * .35)[..., None])
        o = out(col, G["hit"].astype(float), q)
        on = o[..., 3] >= .45
        o[..., :3] = steps(o[..., :3], 13 if G["name"] == "sky" else 11, .9); o[..., 3] = on
        res.append((G["name"], o))
    # the glow each lamp hangs in the wet air
    px = k["px"]
    y, x = np.mgrid[0:SHOW[1] * px, 0:SHOW[0] * px] / float(px)
    a = 0
    for lx, ly, r, p in LAMPS[sc][: 4 if sc == "gray" else 1]:
        d = np.hypot(x - lx + box[0], y - ly + box[1]); a = a + p * (.34 * np.exp(-d / (r * .22)) + .12 * np.exp(-d / (r * .6)))
    n = noise(a.shape, (60, 14), 4)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    a = np.floor(np.clip(a * (.75 + .5 * n), 0, .8) * 12 + BAYER[yy % 4, xx % 4]) / 12
    res.append(("light", air(LAMPCOL[sc], a * .8)))
    return res


# ---------------------------------------------------------------- 9: thick oil
def lay(col, part, seeds, dry=.0, C=None, T=None, K=None):
    H, W = part.shape
    C = np.ascontiguousarray(col if C is None else C, np.float32).copy()
    T = np.zeros((H, W), np.float32) if T is None else T; K = np.zeros((H, W), np.float32) if K is None else K
    s = np.ascontiguousarray(seeds, np.float32); p = np.ascontiguousarray(part, np.int32)
    f = lambda q: q.ctypes.data_as(ctypes.c_void_p)
    geom.lib().strokes(W, H, len(s), f(s), f(p), f(C), f(T), f(K), ctypes.c_float(dry))
    return C, T, K


def relief(C, T, s, power=.5):
    """thick paint catches the light along its ridges"""
    t = blur(T, max(1, int(s * .08)))
    gy, gx = np.gradient(t)
    e = np.clip((gx * -.6 + gy * -.8) * s * power, -.16, .22)
    return np.clip(C * (1 + .7 * e[..., None]) + np.clip(e, 0, 1)[..., None] * .30, 0, 1)


CU = np.full(len(MATS), 6.); CW = np.full(len(MATS), 5.)
for m_, (a_, b_) in dict(cloak=(9, 13), lining=(6, 9), banner=(9, 10), hood=(4, 10), tunic=(7, 10), plate=(4, 7), sleeve=(6, 5), pants=(5, 5), scarf=(16, 4), drum=(3, 12), paper=(1, 3), blade=(4, 2), wood=(10, 2), eye=(1, 1), skin=(4, 6), dark=(3, 5), steel=(3, 5), gold=(2, 3), axe=(4, 5)).items():
    CU[MAT[m_]], CW[MAT[m_]] = a_, b_


def cell_strokes(G, col, fine, size, seed=0):
    """strokes that sit on the body and move with it: one to a patch of its surface, laid along it"""
    hit = G["hit"]; s = G["scale"]
    u = np.clip(G["u"], 0, .9999); w = np.clip(G["w"], 0, .9999)
    cu, cw = CU[G["m"]] * fine, CW[G["m"]] * fine
    j = np.floor(u * cu); c = np.floor(w * cw + .5 * (j % 2))
    pid = ((G["p"] * 4096. + j) * 256 + c).astype(np.int64) * hit
    ids, inv = np.unique(pid, return_inverse=True); inv = inv.reshape(-1)
    n = np.bincount(inv).astype(float)
    ys, xs = np.mgrid[0:hit.shape[0], 0:hit.shape[1]]
    av = lambda a: np.bincount(inv, a.reshape(-1)) / n
    x, y = av(xs), av(ys)
    gu = np.where(hit, G["u"] * G["m"].astype(bool), 0)
    gy, gx = np.gradient(gu); ok = (np.abs(gx) + np.abs(gy)) < .2
    dx, dy = av(gx * ok), av(gy * ok)
    a = np.arctan2(dy, dx + 1e-12)
    r = np.random.RandomState(7 + seed)
    h = ((ids * 2654435761) % 4294967296) / 4294967296.
    keep = (ids > 0) & (n > (s * .25) ** 2)
    area = np.sqrt(n)
    L_ = np.clip(area * 1.25, s * .5, s * 5) * size; R_ = np.clip(area * .55, s * .22, s * 1.7) * size
    cc = np.stack([av(col[..., i]) for i in range(3)], 1) * (1 + (h[:, None] - .5) * .20)
    part = av(G["p"].astype(float))
    z = av(np.where(hit, G["z"], 0))
    S_ = np.stack([x, y, a + (h - .5) * .5, L_, R_, cc[:, 0], cc[:, 1], cc[:, 2], np.rint(part), (h * 997).round(2)], 1)[keep]
    return S_[np.argsort(z[keep], kind="stable")]


def p9(G, kind, L):
    sc, s = G["scene"], G["scale"]; k = int(round(s / G["px"])); G["L"] = L
    v, lit, r = brush_figure(G, kind, sc, .5, .60)
    v = np.clip((v - .42) * 1.14 + .44, 0, 1)
    col = (G.get("ramp") or ramp_for)(kind, sc)(v)
    # shade leans to blue or wine, light to butter
    w = np.clip(lit, 0, 1.2)[..., None]
    col = np.clip(col * tint(G, kind, 1.3) + (1 - np.clip(w, 0, 1)) * (np.array([-.01, .01, .07]) if kind == "iris" or sc == "gray" else np.array([.0, -.02, .08])) + np.clip(w - .75, 0, 1) * np.array([.07, .04, .01]), 0, 1)
    if G.get("knife"):
        C, T, K = lay(col, G["p"], cell_strokes(G, col, .62, 1.35), -1)
        C, T, K = lay(None, G["p"], cell_strokes(G, col, 1.25, 1.0, 1), -1, C, T, K)
    else:
        C, T, K = lay(col, G["p"], cell_strokes(G, col, 1., 1.15))
        C, T, K = lay(None, G["p"], cell_strokes(G, col, 2.1, 1.0, 1), .3, C, T, K)
    edge = behind(G, s * .24, 1.0)
    C = np.where(edge[..., None], C * np.array([.42, .36, .46]), C)
    C = relief(C, T, s, .55)
    C = np.where((G["m"] == MAT["eye"])[..., None], 1. if kind != "drummer" else .04, C)
    hit = G["hit"]
    n = noise(hit.shape, (s * .7, s * .7), 9)
    # the edge of the paint is not the edge of the body
    fat = blur(hit.astype(np.float32), int(s * .22)) > .36 + .26 * n
    c2 = C.copy(); c2[~hit] = 0
    wgt = blur(hit.astype(np.float32), int(s * .4)); spread = np.stack([blur(c2[..., i], int(s * .4)) for i in range(3)], -1) / np.maximum(wgt, 1e-3)[..., None]
    C = np.where(hit[..., None], C, spread * .8)
    return out(C, fat.astype(float), k)


def grid_strokes(G, col, step, long, wide, seed, only=None):
    """strokes across a whole layer: they run with the clouds, down the walls, along the earth"""
    s = G["scale"]; H, W = G["hit"].shape
    r = np.random.RandomState(seed)
    st = step * s
    y, x = np.mgrid[st / 2:H:st, st / 2:W:st]
    x = np.clip(x + (r.rand(*x.shape) - .5) * st * 1.3, 0, W - 1).ravel(); y = np.clip(y + (r.rand(*y.shape) - .5) * st * 1.3, 0, H - 1).ravel()
    o = r.permutation(len(x)); x, y = x[o], y[o]
    ix, iy = x.astype(int), y.astype(int)
    f = blur(lum(col), int(s * step * .8)); gy, gx = np.gradient(f)
    e = np.hypot(gx, gy)[iy, ix] * s
    a = np.arctan2(gx[iy, ix], -gy[iy, ix])                     # along an edge, not across it
    flat = r.randn(len(x)) * .25 + (0. if G["name"] == "sky" else np.where(G.get("m", np.zeros((H, W)))[iy, ix] == S.SMAT["plaster"], 1.2, .25))
    a = np.where(e > .012, a, flat)
    hit = G["hit"][iy, ix]
    c = col[iy, ix] * (1 + (r.rand(len(x), 1) - .5) * .16) + (r.rand(len(x), 3) - .5) * .03
    q = np.stack([x, y, a, long * s * (.6 + .8 * r.rand(len(x))), wide * s * (.7 + .6 * r.rand(len(x))), c[:, 0], c[:, 1], c[:, 2], 0 * x, r.rand(len(x)) * 990], 1)
    if only is not None:
        hit = hit & only[iy, ix]
    return q[hit]


def scene9(sc, k, only=None):
    res = []
    ramp = k.get("ramps", {}).get(sc) or (NIGHT if sc == "gray" else DUSK)
    fog = k.get("fog", {"gray": rgb(132, 146, 170), "red": rgb(224, 98, 98)})[sc]
    big = k.get("brush", 1.); knife = k.get("knife")
    for G in layers(sc, k):
        if only and G["name"] not in only:
            continue
        s = G["scale"]; q = int(round(s / G["px"])); H, W = G["hit"].shape
        v = np.clip((G["v"] - .3) * 1.12 + .33, 0, 1)
        nm = G["name"]
        if nm == "sky":                                         # a sky that turns round its moon
            cx, cy, r = MOON; d = G["md"]; an = np.arctan2(G["Y"] - cy, G["X"] - cx)
            sw = S.fbm(d * .055 + an * .55, an * 2.0 + d * .02, 5, 3)
            v = np.minimum(v, blur(v, int(s * 1.2)) + .02)      # no stars: a brush this broad has none
            v = np.where(G["disc"] > .5, np.clip(.40 + .58 * G["face"], 0, 1), np.clip(v * 1.0 - .10 * np.exp(-np.clip(d - r, 0, 999) / 16) + (sw - .47) * .46 * np.exp(-d / 210) + .03, 0, 1))
            if "cap" in k:                                      # the moon stays the brightest thing up there, and whole
                near_ = np.exp(-np.clip(d - r, 0, 999) / 26)
                v = np.where(G["disc"] > .5, np.clip(k["face"][sc][0] + k["face"][sc][1] * G["face"], 0, 1), np.minimum(v * (1 - .22 * near_), k["cap"]))
        col = ramp(v)
        w = np.clip(v * 1.25, 0, 1)[..., None]
        col = col + ((1 - w) * np.array([-.01, .012, .06]) + w ** 3 * np.array([.03, .02, -.02]) if sc == "gray" else (1 - w) * np.array([.02, 0, .07]) + w ** 2 * np.array([.04, .02, .0]))
        m = {"sky": 0, "far": .52, "wood": .34, "mid": .30, "near": 0}[nm] + haze(G, .30, 80) * (nm != "sky") * (G.get("z", 0 * v) < 6)
        m = np.clip(m, 0, .9)[..., None]; col = np.clip(col * (1 - m) + fog * m, 0, 1)
        if "glow" in G:
            h = blur(G["glow"].astype(np.float32), int(s * 3)); warm = rgb(255, 246, 214) if sc == "gray" else rgb(255, 224, 200)
            col = np.where(G["glow"][..., None], warm, np.clip(col + warm * (h * .7)[..., None], 0, 1))
        none = np.zeros((H, W), np.int32)
        if knife:
            C, T, K = lay(col * .8, none, grid_strokes(G, col, 5.2, 9.5, 4.2, 1), -1)
            C, T, K = lay(None, none, grid_strokes(G, col, 2.7, 4.4, 1.7, 2), -1, C, T, K)
        else:
            C, T, K = lay(col * .8, none, grid_strokes(G, col, 3.4 * big, 7.5 * big, 2.0 * big, 1))
            C, T, K = lay(None, none, grid_strokes(G, col, 1.7 * big, 3.6 * big, .95 * big, 2), .25, C, T, K)
        if nm == "sky" and "cap" in k:                          # the moon is worth a smaller brush
            C, T, K = lay(None, none, grid_strokes(G, col, 1.0, 1.9, .70, 5, G["md"] < MOON[2] + 3), -1 if knife else .1, C, T, K)
        if nm != "sky":                                         # small strokes only where there is something to say
            busy = blur((np.abs(lum(col) - blur(lum(col), int(s * 1.6))) > .035).astype(np.float32), int(s * .6)) > .22
            C, T, K = lay(None, none, grid_strokes(G, col, *((1.25, 2.1, .85) if knife else (.80, 1.5, .42)), 3, busy), -1 if knife else .1, C, T, K)
            C, T, K = lay(None, none, grid_strokes(G, col, .55, .95, .28, 4, G["glow"] | (behind(G, s * .5, 1.5) & (nm == "near"))), 0, C, T, K)
        C = relief(C, T, s, .55)
        if knife and nm == "near":
            C = np.where(G["glow"][..., None], .35 * C + .65 * warm, C)
        n = noise((H, W), (s * .8, s * .8), 9)
        al = (blur(G["hit"].astype(np.float32), int(s * .3)) > .34 + .3 * n) | (G["hit"] & (nm in ("sky", "near")) & (G["Y"] > 150))
        if nm == "sky":
            al[:] = True
        C = np.where(K[..., None] > .02, C, col)
        res.append((nm, out(C, al.astype(float), q)))
    return res


# ---------------------------------------------------------------- 10: a storybook in gouache, pale and full of weather
PALE = _ramp([(0, (30, 32, 44)), (.16, (58, 62, 78)), (.34, (104, 110, 126)), (.52, (152, 157, 169)), (.72, (198, 201, 207)), (.88, (230, 231, 232)), (1, (252, 251, 247))])
ROSE = _ramp([(0, (50, 9, 30)), (.16, (92, 14, 38)), (.34, (152, 24, 46)), (.52, (202, 54, 66)), (.70, (230, 116, 116)), (.86, (246, 184, 174)), (1, (255, 238, 228))])
HERPALE = _ramp([(0, (26, 26, 38)), (.2, (48, 50, 66)), (.4, (84, 87, 104)), (.6, (134, 137, 150)), (.8, (200, 200, 204)), (1, (255, 253, 248))])


def p10(G, kind, L):
    sc, s = G["scene"], G["scale"]; k = int(round(s / G["px"]))
    H, W = G["hit"].shape
    d, a, sp, nl = light(G, L, .30, .25)
    b = base(G, kind, TONES)
    # three flat tones whose borders wander like a loaded brush
    n = noise((H, W), (s * 1.8, s * 1.8), 3) - .5
    q = d * (1 - .45 * hollow(G, s * 2.2)) + n * .22 + .05 * G["tone"]
    t = .62 + .26 * smooth((q - .26) * 9) + .22 * smooth((q - .66) * 9)
    v = np.clip(b * t * (1.08 if kind == "iris" else 1.22) + .02, 0, 1)
    v = np.where(G["m"] == MAT["scarf"], np.clip(v * 1.08, 0, 1), v)
    v = np.where(np.isin(G["m"], list(SHINY)), b * t + .30 * (sp > .93), v)
    r = G["ramp"](kind, sc) if "ramp" in G else HERPALE if kind == "iris" else (lambda x: lerp(ROSE(x), PALE(x), .22 if sc == "gray" and kind == "drummer" else 0.))
    col = r(np.clip(v, 0, 1)) * tint(G, kind, 1.5)
    grain = noise((H, W), (s * .30, s * .30), 11) - .5; dry = noise((H, W), (s * 2.6, s * .35), 12)
    col = col * (1 + .09 * grain[..., None]) + ((dry > .80) * (q > .3) * .05)[..., None]
    if "edge" in G:                                             # by night the moon draws one bright edge
        bl = unit(V(-np.sign(L[0]), -.35, -.40)); col = col + (np.array(G["edge"]) - col) * (.80 * smooth(((G["n"] * bl).sum(2) - .34) * 12))[..., None]
    e = behind(G, s * .26, 1.0)                                # no lines: a thin gap of the darker tone
    col = np.where(e[..., None], col * .66, col)
    # pale things get a darker rim of their own color, or the snow would take them
    h = G["hit"]; inn = h.copy()
    for dx, dy in ring(s * .34):
        inn &= shift(h, dx, dy, False)
    pale = smooth((lum(col) - .50) * 5) * (h & ~inn)
    col = col * (1 - .52 * pale[..., None])
    # cloth darkens toward the hem
    yy = (np.arange(H) / s + G["box"][1])[:, None]
    col = col * (1 - .20 * smooth((yy + 22) / 22))[..., None]
    col = np.where((G["m"] == MAT["eye"])[..., None], 1. if kind != "drummer" else .08, col)
    al = (blur(G["hit"].astype(np.float32), max(1, int(s * .16))) > .42 + .16 * (grain + .5))
    fill = np.stack([blur(np.where(G["hit"], col[..., i], 0), int(s * .3)) for i in range(3)], -1) / np.maximum(blur(G["hit"].astype(np.float32), int(s * .3)), 1e-3)[..., None]
    return out(np.where(G["hit"][..., None], col, fill), al.astype(float), k)


def scene10(sc, k):
    res = []
    r = k.get("ramps", {}).get(sc) or (PALE if sc == "gray" else ROSE)
    fog = k.get("fog", {"gray": rgb(226, 229, 233), "red": rgb(248, 196, 184)})[sc]; skyr = k.get("skies", {}).get(sc, r)
    cx, cy, R = MOON
    for G in layers(sc, k):
        s = G["scale"]; q = int(round(s / G["px"])); H, W = G["hit"].shape; nm = G["name"]
        n = noise((H, W), (s * 3.4, s * 2.4), 3) - .5; grain = noise((H, W), (s * .30, s * .30), 11) - .5; dry = noise((H, W), (s * 9, s * .5), 12)
        if nm == "sky":
            d = G["md"]
            up_ = smooth(G["Y"] / 190.)
            v = (.44 if sc == "gray" else .40) + .34 * up_ + .14 * np.exp(-np.clip(d - R, 0, 999) / 30)
            cl = S.fbm(G["X"] * .010 + 3, G["Y"] * .032, 21, 4)     # a few big soft clouds, each one flat shape
            v = v + .07 * smooth((cl + n * .05 - .52) * 26) + .06 * smooth((cl + n * .05 - .60) * 26)
            f = G["face"] + n * .10                              # its seas and craters in three flat tones
            v = np.where(d < R + n * 1.2, 1.0 - .11 * (f < .74) - .10 * (f < .52), v)
            col = skyr(np.clip(v, 0, 1))
        else:
            qv = G["d"] * (1 - .4 * G["hol"]) + n * .24
            t = .74 + .20 * smooth((qv - .28) * 8) + .16 * smooth((qv - .62) * 8)
            v = np.clip((G["b"] * .95 + .10) * t * (1 + .16 * np.round(G["tone"] * 1.5) / 1.5), 0, 1)
            v = np.where(np.isin(G["m"], [S.SMAT["plaster"]]), v * 1.18 + .04, v)
            snow = 0
            if sc == "gray":                                   # snow lies on whatever faces up
                snow = smooth((-G["n"][..., 1] - .60 + n * .5) * 6) * np.isin(G["m"], [S.SMAT[x] for x in ("roof", "tile", "wood", "beam", "bark", "stone", "hill", "earth", "iron")])
                snow = np.maximum(snow, (G["Y"] > 184.6 + n * 5) * (G["Y"] < 191 + n * 9) * (nm == "near") * 1.)
            v = v * (1 - snow) + .97 * snow
            col = r(np.clip(v, 0, 1))
            m = {"far": .80, "wood": .62, "mid": .56, "near": .14}[nm] + haze(G, .30 if nm != "near" else .46, 40) + n * .05
            if nm == "near":
                m = np.where(G["Y"] > FLOOR[sc](G["X"]) - .5, 0, m) * np.where(G["z"] > 7, .45, 1)
            m = np.clip(m, 0, .94)[..., None]
            col = col * (1 - m) + fog * m
            warm = rgb(255, 236, 190) if sc == "gray" else rgb(255, 232, 214)
            h = blur(G["glow"].astype(np.float32), int(s * k.get("halo", 2.5)))
            col = np.where(G["glow"][..., None], warm, col + (warm - col) * np.clip(h * (.8 if "halo" not in k else 1.9), 0, .7)[..., None])
            col = np.where((behind(G, s * .22, 1.4) & (nm == "near"))[..., None], col * .80, col)
        col = col * (1 + .055 * grain[..., None]) + ((dry > .82) * .028)[..., None]
        al = G["hit"] if nm in ("sky", "near") else blur(G["hit"].astype(np.float32), int(s * .3)) > .40 + .2 * (grain + .5)
        res.append((nm, out(col, al.astype(float), q)))
    return res


# ---------------------------------------------------------------- 11: drawn like an animated film
def cel(G, kind, L, sc):
    s = G["scale"]
    d, a, sp, nl = light(G, L, .3, .0)
    b = base(G, kind, TONES)
    sh = blur(G["shade"], int(s * .25))
    q = nl * .9 + .1 - sh * 1.1 - .35 * hollow(G, s * 2.0) + .10 * G["tone"]
    lit = smooth((q - .12) * 16)
    hi = smooth((q - .74) * 14) * np.isin(G["m"], [MAT[x] for x in ("hood", "cloak", "tunic", "scarf", "sleeve", "leather", "hair", "banner", "drum", "plate", "pants", "boot")])
    ramp = (G.get("ramp") or ramp_for)(kind, sc)
    lightc = ramp(np.clip(b * 1.16 + .05, 0, 1)); dark = ramp(np.clip(b * .60 + .01, 0, 1)) * (np.array([.86, .88, 1.12]) if kind == "iris" or sc == "gray" else np.array([.88, .74, 1.14]))
    col = dark + (lightc - dark) * lit[..., None] + hi[..., None] * .05 * np.array([1.2, 1, .8])
    shiny = np.isin(G["m"], list(SHINY))
    band = smooth((sp - .80) * 22) + .5 * smooth((np.abs(sp - .62) < .03) * 1.)
    col = np.where(shiny[..., None], col + band[..., None] * np.array([.30, .28, .25]), col)
    return col * tint(G, kind, 1.6), lit


def p11(G, kind, L):
    sc, s = G["scene"], G["scale"]; k = int(round(s / G["px"]))
    col, lit = cel(G, kind, L, sc)
    if "lamps" in G:                                            # what the lamps find of them, in flat pools
        x0, y0 = G["box"][:2]; H, W = G["hit"].shape; f = G["face"]
        X, Y = np.meshgrid((np.arange(W) + .5) / s + x0, (np.arange(H) + .5) / s + y0)
        q = lamps(sc, G["at"][0] + X * f, G["at"][1] + Y, np.where(G["hit"], G["z"], 0), G["n"] * np.array([f, 1, 1]), G["lamps"]) * (1 - .4 * hollow(G, s * 2))
        p = .55 * smooth((q - .15) * 14) + .45 * smooth((q - .40) * 14)
        bright = (G.get("ramp") or ramp_for)(kind, sc)(np.clip(base(G, kind, TONES) * 1.2 + .08, 0, 1)) * tint(G, kind, 1.4)
        col = col * G["dim"] + bright * p[..., None] * LAMPCOL[sc]
    # a clean band of light from behind
    bl = unit(V(-np.sign(L[0]) * 1., -.25, -.35))
    r = smooth(((G["n"] * bl).sum(2) - .30) * 14) * (1 - .0 * lit)
    rc = rgb(196, 214, 255) if sc == "gray" else rgb(255, 176, 164)
    col = col + (rc - col) * (r * (.62 if sc == "gray" else .75))[..., None]
    hit = G["hit"]
    line = behind(G, s * .17, .8) | (behind(G, s * .30, 3.0))
    inkc = np.array([.10, .10, .17]) if kind == "iris" else np.array([.20, .02, .09])
    col = np.where(line[..., None], inkc + col * .10, col)
    col = np.where((G["m"] == MAT["eye"])[..., None], 1. if kind != "drummer" else .05, col)
    fat = hit.copy()
    for q in (s * .20, s * .34):
        for dx, dy in ring(q):
            fat |= shift(hit, dx, dy, False)
    for dx, dy in ring(s * .42):                                # heavier under and behind than toward the light
        if dy > 0 or dx * L[0] < 0:
            fat |= shift(hit, dx, dy, False)
    col[~hit] = inkc
    return out(col, fat.astype(float), k)


def scene11(sc, k, only=None):
    res = []; occ = 0; src = 0
    ramp = k.get("ramps", {}).get(sc) or (NIGHT if sc == "gray" else DUSK); lit_by = k.get("lamps", {}).get(sc)
    fog = k.get("fog", {"gray": rgb(120, 136, 172), "red": rgb(236, 108, 112)})[sc]
    skyr = _ramp([(0, (22, 28, 52)), (.3, (52, 64, 98)), (.55, (112, 126, 160)), (.8, (190, 198, 214)), (1, (255, 252, 240))]) if sc == "gray" else _ramp([(0, (58, 8, 44)), (.3, (120, 16, 50)), (.52, (188, 36, 56)), (.72, (232, 96, 100)), (.88, (250, 176, 164)), (1, (255, 240, 230))])
    skyr = k.get("skies", {}).get(sc, skyr)
    for G in layers(sc, k):
        if only and G["name"] not in only:
            if G["name"] == "sky":
                src = down(G["disc"], int(G["scale"]))
            elif G["name"] == "mid":
                occ = np.maximum(occ, down(G["hit"].astype(float), int(G["scale"])))
            continue
        s = G["scale"]; q = int(round(s / G["px"])); H, W = G["hit"].shape; nm = G["name"]
        n = noise((H, W), (s * 5, s * 3), 3) - .5
        if nm == "sky":
            R = MOON[2]; d = G["md"]
            v = .16 + .52 * smooth(G["Y"] / 200.) ** 1.2 + .40 * np.exp(-np.clip(d - R, 0, 999) / 46)
            # clouds heaped up like wool, lit from the moon's side
            X, Y = G["X"], G["Y"]; r = np.random.RandomState(12)
            for y0, amp, n_, t in ((150, 44, 46, .06), (170, 40, 42, .13), (190, 36, 38, .20)):
                hill_ = lambda x: amp * (.35 + .65 * np.sin(x * .021 + y0) ** 2)
                top = np.zeros_like(X) - 9.; nx = np.zeros_like(X); ny = np.zeros_like(X)
                for j in range(n_ * 2):
                    x = r.rand() * 400 - 8; q_ = r.rand() ** .7; rr = 6 + 11 * r.rand() * (1.25 - q_); y = y0 - hill_(x) * q_
                    w = (slice(max(0, int((y - rr) * s)), int((y + rr) * s) + 1), slice(max(0, int((x - rr) * s)), int((x + rr) * s) + 1))
                    e = rr - np.hypot(X[w] - x, (Y[w] - y) * 1.15); u = e > top[w]
                    top[w] = np.where(u, e, top[w]); nx[w] = np.where(u, (X[w] - x) / rr, nx[w]); ny[w] = np.where(u, (Y[w] - y) / rr, ny[w])
                c = smooth(top * 1.6); c = np.maximum(c, smooth((Y - y0) * .5))
                lx, ly = MOON[0] - X, MOON[1] - Y; l_ = np.hypot(lx, ly) + 1
                lit = smooth(((nx * lx + ny * ly) / l_ - .30 + n * .3) * 7) * (top > 0)
                near_ = np.exp(-d / 120)
                v = v * (1 - c) + c * (.33 + t + .10 * near_ + lit * (.09 + .22 * near_))
            v = np.where(d < R, 1.0 - .13 * smooth((.76 - G["face"]) * 14) - .10 * smooth((.54 - G["face"]) * 14), v)
            st = (S.hash2(np.floor(X / 6), np.floor(Y / 6), 9) > .965) & (np.hypot(X / 6 % 1 - .5, Y / 6 % 1 - .5) * 6 < .55) & (v < .4)
            col = skyr(np.clip(np.where(st, .95, v), 0, 1))
            src = down(G["disc"], int(s))
        else:
            sh = blur(G["shade"], int(s * .3))
            qv = G["nl"] * .9 - sh * .9 - .30 * G["hol"] + n * .3 + .12
            lit = smooth((qv - .12) * 7)
            b = G["b"] * (1 + .30 * np.clip(G["tone"], -1, 1))
            c1 = ramp(np.clip(b * 1.18 + .05, 0, 1)); c0 = ramp(np.clip(b * .62 + .02, 0, 1)) * (np.array([.86, .92, 1.18]) if sc == "gray" else np.array([.94, .78, 1.2]))
            col = c0 + (c1 - c0) * lit[..., None]
            if lit_by and nm == "near":                          # pools of lamplight with a drawn edge
                bx = S.SCENES[sc]["box"]; q_ = lamps(sc, G["X"] + bx[0], G["Y"] + bx[1], np.where(G["hit"], G["z"], 0) + 8, G["n"], lit_by) * (1 - .5 * G["hol"]) + n * .06
                p_ = .55 * smooth((q_ - .16) * 12) + .45 * smooth((q_ - .42) * 12)
                col = col * k["dim"][sc] + c1 * (p_ * .95)[..., None] * LAMPCOL[sc]
            elif lit_by:
                col = col * np.minimum(1, k["dim"][sc] * 1.5)
            m = {"far": .66, "wood": .52, "mid": .42, "near": .0}[nm] + haze(G, .34 if nm == "near" else .25, 70) * (1 + n) * (G["z"] < 6.5)
            m = np.clip(m, 0, .9)[..., None]; col = col * (1 - m) + fog * m
            warm = rgb(255, 240, 200) if sc == "gray" else rgb(255, 226, 206)
            h = blur(G["glow"].astype(np.float32), int(s * 4)); h2 = blur(G["glow"].astype(np.float32), int(s * 1.2))
            col = np.where(G["glow"][..., None], warm, col + warm * (h * .8 + h2 * .25)[..., None])
            t = G["hit"] & ~shift(G["hit"], 0, int(s * .5), False)
            if nm == "near":
                col = np.where(t[..., None], col + (rgb(190, 206, 240) if sc == "gray" else rgb(255, 160, 150)) * .45, col)
                col = np.where(behind(G, s * .20, 1.6)[..., None], col * .55, col)
            if nm in ("mid", "near"):
                occ = np.maximum(occ, down(G["hit"].astype(float), int(s)))
        res.append((nm, out(col, G["hit"].astype(float), q)))
    sh = up(shafts(sc, occ, src, .55, .95, 48) * open_air(sc), k["px"])
    res.append(("light", air(rgb(214, 226, 255) if sc == "gray" else rgb(255, 206, 196), np.clip(sh, 0, .55))))
    return res


# ---------------------------------------------------------------- 12: ink and wash on paper
PAPER = {"gray": rgb(236, 233, 225), "red": rgb(246, 232, 214)}
INK = np.array([2.35, 2.25, 1.95])                              # how strongly each pigment drinks red, green and blue
VERM = np.array([.22, 1.75, 1.95])


def wash(D, s, seed=0, edge=.5, grain=.12):
    """pigment as it dries: pooled at its edges, settled in the paper's tooth"""
    H, W = D.shape
    soft = blur(D, max(1, int(s * .35)))
    pool = np.clip(D - blur(D, int(s * 1.1)), 0, 1)
    tooth = noise((H, W), (s * .28, s * .28), 21 + seed) - .5; bloom = noise((H, W), (s * 9, s * 7), 22 + seed) - .5
    return np.clip(soft * (1 + .5 * bloom) + edge * pool, 0, 2) * (1 + grain * 2 * tooth)


def p12(G, kind, L):
    sc, s = G["scene"], G["scale"]; k = int(round(s / G["px"])); hit = G["hit"]; H, W = hit.shape
    d, a, sp, nl = light(G, L, .30, .20)
    b = base(G, kind, TONES)
    lit = (d * .85 + a) * (1 - .55 * hollow(G, s * 1.8)) + .06 * G["tone"]
    n = noise((H, W), (s * 1.6, s * 1.6), 3) - .5
    t = np.clip(b * (.28 + 1.0 * (lit + n * .16)), 0, 1)
    t = np.where(np.isin(G["m"], list(SHINY)), t + .5 * sp ** 8, t)
    D = np.clip(1.12 - t * 1.42, 0, 1.1)
    D = np.where(D < .22, D * .4, np.floor(D * 4 + n * .7 + .5) / 4 * .55 + D * .45)
    D = np.where(hit, D, 0)
    w = wash(D, s * .8, 0, .7, .10)
    if kind == "iris":
        c = PAPER[sc] * np.exp(-w[..., None] * INK * 1.05)
    else:
        ink_ = np.clip(w - .58, 0, 2) * 1.5; ver = np.clip(w, 0, 1) * 1.15
        if sc == "gray":
            ver = ver * .8
        c = PAPER[sc] * np.exp(-ver[..., None] * VERM - ink_[..., None] * INK)
    # a line drawn with a brush that swells and runs dry
    fat = noise((H, W), (s * 3.2, s * 3.2), 8)
    line = behind(G, s * .16, .8) & (fat > .25) | behind(G, s * .34, 1.6) & (fat > .55)
    c = np.where(line[..., None], np.array([.09, .07, .09]), c)
    c = np.where((G["m"] == MAT["eye"])[..., None], 1. if kind != "drummer" else .06, c)
    o = hit.copy()
    for q, th in ((s * .16, -1), (s * .30, .38), (s * .48, .62)):
        for dx, dy in ring(q):
            o |= shift(hit, dx, dy, False) & (fat > th)
    c[~hit] = (.09, .07, .09)
    return out(c, o.astype(float), k)


def scene12(sc, k):
    res = []
    pig = INK if sc == "gray" else VERM
    cx, cy, R = MOON
    for G in layers(sc, k):
        s = G["scale"]; q = int(round(s / G["px"])); H, W = G["hit"].shape; nm = G["name"]
        X, Y = G["X"], G["Y"]
        rag = S.fbm(X * .035, Y * .035, 40, 4)
        tooth = noise((H, W), (s * .28, s * .28), 21) - .5
        if nm == "sky":
            d = G["md"]; R_ = R
            cl = S.fbm(X * .010 + 1.3 * rag, Y * .026 + rag, 31, 5)
            D = (.62 if sc == "gray" else .60) * smooth((cl - .36) * 4.2) * (1 - .72 * smooth(Y / 170.)) + .10
            D = D + .16 * smooth((cl - .53) * 22) * (1 - smooth(Y / 170.))      # where one wash dried over another
            D = np.maximum(D * smooth((d - R_) / 30 + .35), .16 * smooth(1 - (d - R_) / 9)) * (d > R_ + (rag - .5) * 1.5)
            w = wash(D, s, 1, .6, .10)
            c = PAPER[sc] * np.exp(-w[..., None] * pig * (.78 if sc == "gray" else .9))
            sea = (.24 * smooth((.80 - G["face"]) * 5) + .20 * smooth((.52 - G["face"]) * 7)) * (d < R_ - 1)
            c = c * np.exp(-wash(sea, s, 3, .5, .08)[..., None] * pig)
            c = c * (1 + .05 * tooth[..., None])
            res.append((nm, out(c, np.ones((H, W)), q)))
            continue
        lit = (G["d"] * .8 + G["am"]) * (1 - .5 * G["hol"])
        n = noise((H, W), (s * 4, s * 4), 3) - .5
        t = np.clip(G["b"] * (.35 + 1.15 * lit) * (1 + .3 * G["tone"]) + n * .10, 0, 1)
        far = {"far": .34, "wood": .46, "mid": .62, "near": 1.}[nm]
        D = np.clip(1.10 - t * (1.95 if nm == "near" else 1.6), .04, 1.05) * far
        if nm == "near":                                        # behind her the wash thins to bare paper; underfoot it is black
            f = FLOOR[sc](X)
            D = np.where(Y < f - .5, D * np.where(G["z"] > 7, .95, 1 - .62 * smooth((Y - 62) / (f - 80))), np.clip(D * 1.02 + .12, 0, 1.1))
        else:
            D = D * (1 - .70 * smooth((Y - 105) / 55))
        w = wash(np.where(G["hit"], D, 0), s, 2, .55, .12)
        if sc == "gray":
            c = PAPER[sc] * np.exp(-w[..., None] * INK * .95)
        else:
            c = PAPER[sc] * np.exp(-np.clip(w, 0, 1)[..., None] * VERM * 1.0 - (np.clip(w - .55, 0, 2) * (1.35 if nm == "near" else .6))[..., None] * INK)
        c = np.where(G["glow"][..., None], PAPER[sc] * (np.array([1.02, 1.0, .90]) if sc == "gray" else np.array([1.03, .96, .70])), c)
        fat = noise((H, W), (s * 5, s * 5), 8)
        if nm == "near":
            line = behind(G, s * .20, 1.2) & (fat > .34) | behind(G, s * .42, 2.5) & (fat > .60)
            c = np.where((line & ~G["glow"])[..., None], c * .30 + np.array([.05, .035, .05]) * (Y < 400)[..., None], c)
            top = G["hit"] & ~shift(G["hit"], 0, int(s * .45), False); c = np.where((top & (fat > .3))[..., None], np.array([.10, .07, .09]), c)
        al = G["hit"].astype(float)
        if nm != "near":                                        # far things are a wash with no edge at its foot
            al = al * (1 - smooth((Y - 158) / 24))
            al = blur(al, int(s * .25))
        res.append((nm, out(c, al, q)))
    return res


# ---------------------------------------------------------------- what drifts in the air
def specks(sc, tick, n, seed, size, vx, vy, col, al, px, soft=False, streak=0.):
    W, H = SHOW[0] * px, SHOW[1] * px
    r = np.random.RandomState(seed)
    x0, y0, z, ph = r.rand(n) * SHOW[0], r.rand(n) * SHOW[1], r.rand(n), r.rand(n) * 6.28
    sp = .4 + z
    x = (x0 + vx * sp * tick + 3 * np.sin(tick * .05 + ph)) % SHOW[0]; y = (y0 + vy * sp * tick) % SHOW[1]
    a = np.zeros((H, W)); yy, xx = np.mgrid[0:H, 0:W]
    for i in range(n):
        rr = max(.5, size * (.35 + z[i] ** 2) * px)
        cx, cy = x[i] * px, y[i] * px
        e = int(rr * 2 + 3 + streak * px)
        q = (slice(max(0, int(cy) - e), int(cy) + e), slice(max(0, int(cx) - e), int(cx) + e))
        dx, dy = xx[q] - cx, yy[q] - cy
        if streak:
            v = np.hypot(vx, vy) + 1e-6; along = (dx * vx + dy * vy) / v; ac = (dx * vy - dy * vx) / v
            d = np.hypot(np.maximum(0, np.abs(along) - streak * px * z[i]), ac)
        else:
            d = np.hypot(dx, dy)
        k = np.clip(1 - d / rr, 0, 1) ** .8 if soft else (d < rr) * 1.
        a[q] = np.maximum(a[q], k * al * (.45 + .55 * z[i]))
    return air(col, a)


def over(*im):
    o = im[0].copy()
    for b in im[1:]:
        a = b[..., 3:] + o[..., 3:] * (1 - b[..., 3:])
        o[..., :3] = (b[..., :3] * b[..., 3:] + o[..., :3] * o[..., 3:] * (1 - b[..., 3:])) / np.maximum(a, 1e-6); o[..., 3:] = a
    return o


FX = {
    7: lambda sc, t: specks(sc, t, 46, 3, .55, .10, -.05, rgb(230, 236, 250), .5, 2) if sc == "gray" else specks(sc, t, 60, 4, .75, .55, -.28, rgb(255, 206, 190), .9, 2),
    8: lambda sc, t: specks(sc, t, 120, 5, .75, -.25, .55, rgb(200, 212, 236), .75, 2) if sc == "gray" else specks(sc, t, 90, 6, .8, .45, -.55, rgb(255, 178, 160), 1., 2),
    10: lambda sc, t: specks(sc, t, 120, 7, 1.15, -.18, .40, rgb(255, 255, 255), .92, 3) if sc == "gray" else specks(sc, t, 60, 8, .8, .5, .12, rgb(120, 16, 40), .8, 3, False, .7),
    11: lambda sc, t: specks(sc, t, 40, 9, 1.0, .08, -.06, rgb(255, 250, 232), .55, 3, True) if sc == "gray" else specks(sc, t, 60, 10, 1.1, .7, -.35, rgb(255, 226, 206), .95, 3, True, 1.2),
}

_pike = lambda **k: k
LOOKS.update({
    7: dict(name="Painted pixels", px=2, paint=p7, scene=scene7, light=dict(gray=(.6, -.7, .5), red=(.5, -.75, .5)),
            build=_b(dict(heads=6.2, hand=.034, foot=.126, fold=1.35, cloak=1.12, shoulder=.126, chest=.078), pike=dict(heads=5.6, shoulder=.150, chest=.094, waist=.080, hip=.090, upper=.042, fore=.039, thigh=.059, calf=.048), bearer=dict(heads=6.8, shoulder=.142), drummer=dict(heads=5.3, waist=.084, chest=.09, hip=.09))),
    8: dict(name="Lamplight", px=2, paint=p8, scene=scene8, light=dict(gray=(.7, -.6, .25), red=(.6, -.7, .25)),
            build=_b(dict(heads=6.5, hand=.032, foot=.122, fold=1.2, shoulder=.124, chest=.076), pike=dict(heads=5.9, shoulder=.146, chest=.090, waist=.076, hip=.086, upper=.040, fore=.037, thigh=.057, calf=.046), bearer=dict(heads=7.0, shoulder=.138), drummer=dict(heads=5.5, waist=.080, chest=.086, hip=.086))),
    9: dict(name="Thick oil", px=3, smooth=True, paint=p9, scene=scene9, light=dict(gray=(.6, -.7, .55), red=(.5, -.72, .52)),
            build=_b(dict(heads=6.6, fold=1.1, shoulder=.128, hand=.034, chest=.080, cloak=1.15), pike=dict(heads=5.8, shoulder=.150, chest=.094, waist=.080, hip=.090, upper=.042, fore=.039, thigh=.060, calf=.048), bearer=dict(heads=7.0, shoulder=.142), drummer=dict(heads=5.5, waist=.086, chest=.092, hip=.09))),
    10: dict(name="Storybook", px=3, smooth=True, paint=p10, scene=scene10, crook=3.4, simple=1.75, light=dict(gray=(.5, -.75, .6), red=(.5, -.7, .6)),
             build=_b(dict(heads=4.7, hand=.042, foot=.155, upper=.036, fore=.037, wrist=.030, thigh=.052, knee=.044, calf=.049, ankle=.036, shoulder=.120, chest=.092, waist=.080, hip=.088, leg=.41, arm=.375, neck=.028, fold=.55, crease=0., eyes=1.3, cloak=1.15),
                      pike=dict(heads=4.2, shoulder=.146, waist=.098, hip=.104), bearer=dict(heads=5.2, shoulder=.146), drummer=dict(heads=4.0, waist=.110, hip=.112, chest=.108))),
    11: dict(name="Animated film", px=3, smooth=True, paint=p11, scene=scene11, simple=1.25, light=dict(gray=(.62, -.62, .55), red=(.52, -.70, .52)),
             build=_b(dict(heads=6.9, leg=.505, fold=.85, crease=.35, shoulder=.120, waist=.056, hand=.031, foot=.124, thigh=.045, calf=.037, eyes=1.25, cloak=1.12), pike=dict(heads=6.0, shoulder=.144, chest=.088, waist=.072, hip=.084), bearer=dict(heads=7.6, shoulder=.140), drummer=dict(heads=5.6, waist=.076, chest=.086))),
    12: dict(name="Ink and wash", px=3, smooth=True, paint=p12, scene=scene12, light=dict(gray=(.55, -.75, .6), red=(.5, -.75, .6)),
             build=_b(dict(heads=7.3, leg=.505, fold=1.45, shoulder=.120, hand=.030, foot=.126, waist=.056, cloak=1.2), pike=dict(heads=6.4, shoulder=.142, chest=.086, waist=.074, hip=.084), bearer=dict(heads=7.8, shoulder=.138), drummer=dict(heads=6.0, waist=.076, chest=.084, hip=.084))),
})
for n_, f_ in FX.items():
    LOOKS[n_]["fx"] = f_


def hush(im, keep):
    """Gray Hollow has lost its color: only a breath of warm and cold is left in it"""
    g = im[..., :3] @ np.array([.3, .59, .11])
    im[..., :3] = im[..., :3] * keep + g[..., None] * (1 - keep)
    return im


def wrap(k):
    if 1:
        paint, scene_ = k["paint"], k["scene"]
        k["paint"] = lambda G, kind, L: hush(paint(G, kind, L), .40) if kind == "iris" and G["scene"] == "gray" else paint(G, kind, L)
        k["scene"] = lambda sc, q: [(a, hush(b, .30)) for a, b in scene_(sc, q)] if sc == "gray" else scene_(sc, q)


for n_ in range(7, 13):
    wrap(LOOKS[n_])
