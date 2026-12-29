"""The third set of looks, 13 to 18: grown from 9, 10, 11, 8 and 7, mostly two at a time. Here the bodies and the houses
differ too, not only the brush: see shapes.py and the last lines of body.Build."""
import numpy as np
import free, scenery as S, shapes
from geom import V, smooth, unit
from looks import LOOKS, _ramp, _b, blur, down
from free import rgb, NIGHT, DUSK, HER, HER_RED, PAL, to_palette, hush, wrap, specks

# ---------------------------------------------------------------- color scripts
DAWN = _ramp([(0, (22, 23, 33)), (.12, (52, 55, 68)), (.27, (98, 102, 116)), (.43, (146, 150, 160)), (.6, (190, 192, 197)), (.8, (226, 226, 226)), (1, (252, 250, 244))])
FEAST = _ramp([(0, (40, 5, 30)), (.12, (86, 10, 40)), (.27, (146, 20, 48)), (.43, (200, 46, 62)), (.6, (232, 104, 104)), (.8, (248, 178, 164)), (1, (255, 240, 226))])
INKBLUE = _ramp([(0, (7, 8, 15)), (.3, (19, 21, 33)), (.5, (36, 40, 58)), (.7, (64, 70, 94)), (.86, (116, 122, 144)), (1, (252, 249, 240))])
CLARET = _ramp([(0, (13, 2, 14)), (.3, (38, 4, 25)), (.5, (72, 8, 34)), (.7, (120, 17, 42)), (.86, (184, 48, 64)), (1, (255, 232, 220))])
HERNIGHT = _ramp([(0, (12, 13, 22)), (.2, (34, 36, 52)), (.4, (68, 71, 92)), (.6, (116, 119, 138)), (.8, (184, 186, 196)), (1, (255, 252, 244))])
LIVID = _ramp([(0, (18, 3, 17)), (.12, (54, 6, 30)), (.27, (108, 12, 38)), (.43, (170, 24, 44)), (.58, (216, 50, 58)), (.72, (238, 104, 100)), (.86, (250, 178, 162)), (1, (255, 238, 224))])
STONE = _ramp([(0, (6, 7, 13)), (.14, (30, 32, 44)), (.32, (76, 80, 96)), (.52, (134, 138, 150)), (.72, (190, 191, 196)), (.88, (232, 230, 224)), (1, (255, 251, 240))])


def by_kind(gray, red, other):
    def f(kind, sc):
        r = (red if sc == "red" else gray) if kind == "iris" else other
        if kind == "drummer" and sc == "gray":
            return lambda v: r(v) * .76 + (r(v) @ np.array([.3, .59, .11]))[..., None] * .24
        return r
    return f


# ---------------------------------------------------------------- figures
def oil(ramp=None, knife=False):
    def paint(G, kind, L):
        if ramp:
            G["ramp"] = ramp
        if knife:
            G["knife"] = True
        return free.p9(G, kind, L)
    return paint


def gouache_night(G, kind, L):
    G["ramp"] = by_kind(HERNIGHT, HERNIGHT, LIVID)
    G["edge"] = rgb(206, 216, 238) if G["scene"] == "gray" else rgb(255, 172, 160)
    return free.p10(G, kind, L)


def film_lamps(G, kind, L):
    G["lamps"] = LIGHTS[G["scene"]]
    if G["scene"] == "gray":
        G["dim"] = np.array([.68, .71, .86])
    elif kind == "iris":                                         # she stays gray, even under a red lamp
        G["dim"] = np.array([.64, .63, .67])
    else:
        G["dim"] = np.array([.82, .58, .64])
    im = free.p11(G, kind, L)
    return free.hush(im, .45) if kind == "iris" and G["scene"] == "red" else im


def oil_pixels(G, kind, L):
    """the thick paint of 9, with the lamps of 8 in it, set in the pixels of 7"""
    sc = G["scene"]; big = dict(G)
    big["px"] = G["scale"]                                       # painted at full size first
    im = free.p9(big, kind, L)
    k = int(round(G["scale"] / G["px"]))
    return free.to_pixels(G, im[..., :3], kind, sc, k)


# ---------------------------------------------------------------- scenes
def scene_film_oil(sc, k):
    """clean people and houses under a sky of heavy paint"""
    near = free.scene11(sc, k, ("near",)); px = k["px"]
    y, x = np.mgrid[0:216 * px, 0:384 * px] / float(px)
    for name, im in near:
        if name == "light":                                      # the shafts fall past the moon, not over it
            im[..., 3] *= .6 * smooth((np.hypot(x - free.MOON[0], y - free.MOON[1]) - free.MOON[2]) / 14)
    return free.scene9(sc, {**k, **k["behind"]}, ("sky", "far", "wood", "mid")) + near


def scene_film_lamps(sc, k):
    res = free.scene11(sc, k)
    for name, im in res:
        if name == "light":                                      # the night stays its own color, not milk
            im[..., 3] *= .45
    return res


def scene_oil_pixels(sc, k):
    res = []
    for name, im in free.scene9(sc, k):
        on = im[..., 3] >= .45
        o = im.copy(); o[..., :3] = to_palette(im[..., :3], PAL[sc], .045); o[..., 3] = on
        res.append((name, o))
    px = k["px"]; box = S.SCENES[sc]["box"]
    y, x = np.mgrid[0:216 * px, 0:384 * px] / float(px); a = 0
    for lx, ly, r, p in LIGHTS18[sc]:                            # a glow hung round each lamp
        a = a + p * .34 * np.exp(-np.hypot(x - lx + box[0], y - ly + box[1]) / (r * .20))
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    a = np.floor(np.clip(a, 0, .7) * 10 + free.BAYER[yy % 4, xx % 4]) / 10
    res.append(("light", free.air(free.LAMPCOL[sc], a * .75)))
    return res


def find_lamps(sc, k, n=7):
    """where the lit windows and lanterns are, brightest first"""
    box = S.SCENES[sc]["box"]
    for G in free.layers(sc, k):
        if G["name"] != "near":
            continue
        g = down(G["glow"].astype(float), int(G["scale"])); g = blur(g, 5); got = []
        yy, xx = np.mgrid[0:g.shape[0], 0:g.shape[1]]
        for i in range(n):
            j = np.unravel_index(g.argmax(), g.shape)
            if g[j] < .02:
                break
            got.append((round(float(j[1] + box[0])), round(float(j[0] + box[1])), 44 + round(float(min(1, g[j] * 2.2)) * 34), round(float(.6 + min(.6, g[j] * 1.5)), 2)))
            g = np.where(np.hypot(xx - j[1], yy - j[0]) < 20, 0, g)
        return got


DIM = {"gray": np.array([.40, .43, .58]), "red": np.array([.60, .30, .44])}
# where the lit windows and the lantern are in each (find_lamps), and how far they reach
LIGHTS = {"gray": [(982, 27, 80, .95), (1157, 116, 92, 1.15), (1244, 54, 70, .9), (889, 96, 70, .9)], "red": [(2447, 95, 112, 1.35)]}
LIGHTS18 = {"gray": [(1012, 26, 80, .9), (983, 105, 80, .9), (1136, 110, 80, 1.), (1159, 52, 70, .9)], "red": [(2447, 95, 100, 1.2)]}

FX = {
    13: lambda sc, t: specks(sc, t, 90, 21, 1.5, -.16, .36, rgb(255, 255, 255), .95, 3) if sc == "gray" else specks(sc, t, 40, 22, 1.2, .5, .10, rgb(255, 206, 196), .85, 3, False, .8),
    14: free.FX[11],
    15: lambda sc, t: specks(sc, t, 130, 23, 1.0, -.20, .42, rgb(226, 232, 246), .9, 3) if sc == "gray" else specks(sc, t, 70, 24, .9, .42, -.40, rgb(255, 178, 160), .95, 3, True),
    17: lambda sc, t: specks(sc, t, 46, 25, 1.1, .07, -.05, rgb(255, 250, 232), .6, 3, True) if sc == "gray" else specks(sc, t, 80, 26, 1.1, .5, -.5, rgb(255, 196, 176), .95, 3, True, .8),
    18: free.FX[7],
}

DOLL = dict(heads=4.3, leg=.40, arm=.375, hand=.044, foot=.165, upper=.038, fore=.040, wrist=.032, thigh=.055, knee=.047, calf=.052, ankle=.040, shoulder=.118, chest=.095, waist=.088, hip=.096, neck=.028,
            eyes=1.3, hooded=1.10, peak=1.7, drop=.94, cloak=1.5, muffle=1.3, hemline=1.15, arms_=1.35, fold=.75, crease=0.)
REED = dict(heads=8.3, leg=.54, arm=.435, waist=.050, hip=.062, shoulder=.110, thigh=.039, knee=.029, calf=.033, ankle=.021, upper=.026, fore=.025, hand=.029, foot=.130, hooded=1.04, peak=2.0, drop=1.10, cloak=1.0, muffle=.95,
            hemline=.85, stoop=.07, fold=.9, crease=.3, eyes=1.35)
HUNCH = dict(heads=4.0, leg=.40, arm=.40, hand=.050, foot=.172, upper=.040, fore=.043, wrist=.034, thigh=.058, knee=.050, calf=.054, ankle=.042, shoulder=.134, chest=.100, waist=.090, hip=.094, neck=.030,
             stoop=.24, crouch=.16, hooded=1.16, peak=1.35, drop=.98, cloak=1.35, muffle=1.45, eyes=1.35, fold=.55, crease=0., arms_=1.25)
OAK = dict(heads=5.5, leg=.445, arm=.41, shoulder=.156, chest=.104, waist=.084, hip=.088, upper=.047, fore=.047, wrist=.037, hand=.047, thigh=.064, knee=.050, calf=.055, ankle=.038, foot=.150, neck=.034,
           hooded=.98, peak=.35, drop=.84, cloak=1.1, muffle=1.1, hemline=1.15, arms_=1.6, bulk=1.06, fold=.8, crease=.3)
HARE = dict(heads=5.7, leg=.515, arm=.42, shoulder=.134, chest=.084, waist=.055, hip=.071, hand=.039, foot=.142, upper=.034, fore=.034, thigh=.052, calf=.043, crouch=.16, stoop=.10, hooded=1.08, peak=1.35, drop=1.0, cloak=1.45,
            hemline=.72, arms_=1.2, eyes=1.35, fold=.85, crease=.2)
CROW = dict(heads=6.0, leg=.49, shoulder=.128, chest=.080, hand=.036, foot=.132, crouch=.05, hooded=1.12, peak=1.9, drop=1.14, cloak=1.6, muffle=1.2, hemline=1.45, arms_=1.25, fold=1.35)


def build(base, pike, bearer, drummer):
    return _b(base, pike=dict(hemline=1., **pike), bearer=dict(hemline=1., **bearer), drummer=dict(stoop=0., crouch=0., hemline=1., **drummer))


UP = dict(gray=(.6, -.7, .52), red=(.5, -.73, .52))
LOOKS.update({
    13: dict(name="Storybook in oil", px=3, smooth=True, paint=oil(by_kind(HER, HER_RED, LIVID)), scene=free.scene9, light=UP, place=shapes.Round, snow=True, brush=1.25, cap=.40, face=dict(gray=(.26, .72), red=(.30, .68)),
             ramps=dict(gray=DAWN, red=FEAST), fog=dict(gray=rgb(206, 209, 214), red=rgb(248, 184, 168)),
             build=build(DOLL, dict(heads=3.9, shoulder=.146, waist=.104, hip=.108), dict(heads=4.9, shoulder=.146), dict(heads=3.7, waist=.118, hip=.118, chest=.112))),
    14: dict(name="Film under an oil sky", px=3, smooth=True, paint=free.p11, scene=scene_film_oil, light=UP, place=shapes.Gothic, simple=1.2, behind=dict(brush=1.35, cap=.52, face=dict(gray=(.40, .58), red=(.60, .38))),
             build=build(REED, dict(heads=7.2, shoulder=.130, chest=.080, waist=.062), dict(heads=9.0, shoulder=.128), dict(heads=6.8, waist=.066, chest=.078, hip=.070))),
    15: dict(name="Storybook at night", px=3, smooth=True, paint=gouache_night, scene=free.scene10, light=UP, place=shapes.Bent, crook=5.5, simple=1.6, halo=6.,
             ramps=dict(gray=INKBLUE, red=CLARET), fog=dict(gray=rgb(66, 73, 98), red=rgb(132, 24, 48)),
             build=build(HUNCH, dict(heads=3.7, shoulder=.150, waist=.108, hip=.110), dict(heads=4.6, shoulder=.152), dict(heads=3.5, waist=.122, hip=.120, chest=.116))),
    16: dict(name="Palette knife", px=3, smooth=True, paint=oil(by_kind(STONE, HER_RED, LIVID), True), scene=free.scene9, light=UP, place=shapes.Slab, simple=1.3, knife=True, cap=.52, face=dict(gray=(.40, .58), red=(.60, .38)), ramps=dict(gray=STONE, red=LIVID),
             build=build(OAK, dict(heads=5.0, shoulder=.168, chest=.108), dict(heads=6.0, shoulder=.166), dict(heads=4.9, waist=.100, chest=.104, hip=.098))),
    17: dict(name="Film by lamplight", px=3, smooth=True, paint=film_lamps, scene=scene_film_lamps, light=dict(gray=(.7, -.6, .30), red=(.6, -.68, .30)), place=shapes.Round, dim=DIM, lamps=LIGHTS,
             fog=dict(gray=rgb(44, 52, 80), red=rgb(138, 16, 44)),
             skies=dict(gray=_ramp([(0, (8, 11, 24)), (.3, (22, 28, 50)), (.55, (54, 63, 94)), (.8, (136, 146, 172)), (1, (255, 252, 242))]), red=_ramp([(0, (22, 3, 20)), (.3, (66, 5, 32)), (.52, (128, 12, 42)), (.72, (196, 40, 60)), (.88, (244, 138, 130)), (1, (255, 238, 228))])),
             build=build(HARE, dict(heads=5.0, shoulder=.150, chest=.092), dict(heads=6.2, shoulder=.148), dict(heads=4.7, waist=.086, chest=.092))),
    18: dict(name="Oil in pixels", px=2, paint=oil_pixels, scene=scene_oil_pixels, light=UP, place=shapes.Gothic, brush=1.1, cap=.52, face=dict(gray=(.40, .58), red=(.60, .38)),
             build=build(CROW, dict(heads=5.5, shoulder=.152, chest=.095), dict(heads=6.5, shoulder=.146), dict(heads=5.1, waist=.086, chest=.092, hip=.092))),
})
for n_ in range(13, 19):
    if n_ in FX:
        LOOKS[n_]["fx"] = FX[n_]
    wrap(LOOKS[n_])
