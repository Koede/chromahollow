"""Puts look 21, felt and card, into the game: draws every clip of a figure and writes its sheet and its entry in
godot/art/atlas.json. The rules, the ticks and the number of frames stay as they are.

    node dump-game.js game.json iris,sable,husk,keeper       # every pose, tick by tick (needs the old atlas entries)
    python3 game.py game.json CACHE iris_ iris0_ sable_ ...  # clips by the start of their names; CACHE keeps what is drawn

A sheet is three times the game's pixels and holds only the drawings that differ. `map` says which of them each tick
shows: a drawing stays until something in the figure has moved far enough to be worth cutting a new one, which is what
gives stop motion its beat. The frames in which a blade is out always get their own."""
import json, os, sys, hashlib
os.environ.setdefault("OMP_NUM_THREADS", "1"); os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np
from multiprocessing import Pool
from PIL import Image
import geom, looks, free, third, clay, people
from geom import V, unit, lerp, smooth, curve
from body import Fig, MAT, Build, ik
from looks import blur, base, hollow
from clay import (SET, SEWN, fibers, fuzz, knit, soften, stitches, studio, tones, wool, CLAY)

ROOT = os.path.abspath(os.path.join(geom.HERE, "../../.."))
ART = os.path.join(ROOT, "godot/art")
PX, SS = 3, 3
LIGHT = V(.30, -.80, .55)                 # from overhead, so that a figure can turn round without its light jumping
TALL = {"iris": 63.8, "iris0": 63.8, "sable": 71.46, "husk": 40.48, "keeper": 61.6, "keeperc": 61.6}

CLAY["sable"] = dict(CLAY["iris"], hood=.20, cloak=.23, lining=.13, tunic=.30, sleeve=.26, pants=.24, leather=.17, boot=.17, wrap=.62, hair=.15, axe=.19, skin=.95, wood=.26, paper=.80, steel=.78, scarf=.8)
CLAY["husk"] = dict(CLAY["iris"], hood=.170, cloak=.150, lining=.08, tunic=.135, sleeve=.150, pants=.12, leather=.12, boot=.11, wrap=.17, skin=.10, hair=.1, blade=.94, wood=.3, steel=.8, dark=.045, paper=.5)
CLAY["keeper"] = dict(CLAY["husk"], gold=.54, steel=.92, plate=.60, wood=.36, wrap=.28)

CLAY["iris"] = dict(CLAY["iris"], axe=.24)         # in the game it is Sable's, and black
IRIS = clay.build(clay.PLUSH, {}, {}, {})("iris")
SABLE = Build(**dict(clay.PLUSH, heads=5.0, leg=.45, shoulder=.128, chest=.094, waist=.082, hip=.090, thigh=.054, knee=.046, calf=.050, ankle=.040, upper=.044, fore=.045, wrist=.038, foot=.150, eyes=1.25, arm=.385, drop=1.))
HUSK = Build(**dict(clay.PLUSH, heads=3.5, leg=.36, bulk=1.05, peak=1.25, hooded=1.12, eyes=1.7, waist=.120, hip=.125))
KEEPER = Build(**dict(clay.PLUSH, heads=4.7, leg=.38, bulk=1.25, peak=1.2, hooded=1.12, shoulder=.158, chest=.128, waist=.128, hip=.130, upper=.060, fore=.062, wrist=.052, hand=.058, thigh=.075, knee=.066, calf=.068, ankle=.058, foot=.185, eyes=1.5, arm=.385))


# ---------------------------------------------------------------- who they are
def aim(F, k):
    """Puts the hand and the head of what it swings where the rig has them, so that a blow is seen to reach as far as it
    does: the arm goes as far as it can, and what is held makes up the rest. Returns its length."""
    P, H = F.P, F.H
    h, q = V(*P["hand"], 0), V(*P["tip"], 0)
    side = F.elF - (F.shF + F.haF) / 2; e, a = ik(F.shF, V(h[0], h[1], F.haF[2]), F.uarm, F.farm, side + V(1e-3, 1e-3, 0))
    F.elF, F.haF = e, a; d = (q - a) * V(1, 1, 0); l = np.linalg.norm(d); F.wdir = d / l
    return float(np.clip(l, H * k * .85, H * k * 1.3))


def sable(P, B, t, back):
    H = TALL["sable"]; F = Fig(P, H, B, t); hold = P.get("hold"); F.long = aim(F, .5) if hold == "axe" else H * .5
    if hold == "axe":
        F.two_hands(H * -.12)
    if back and hold != "axe":
        d = unit(V(-.36, -1, 0) + V(np.sin(P.get("lean", 0)) * .8, 0, 0) - F.rc * .10)
        people.axe(F, F.bp(.52, -H * .10), d, H * .40, H / 44 * .92, unit(np.cross(d, V(.25, 0, 1))))
    F.trunk("tunic")
    F.arm(False, "sleeve", 1.05)
    F.leg(False, wraps=None); F.leg(True, wraps=None)
    F.skirt("cloak", .36, 1.16, folds=5, rag=.05)
    F.cloak("cloak", length=.70, right=.95, left=1.7, width=.86, folds=5, rag=.04, shoulders=.9)
    F.trunk("cloak", 1.09, 1.08)
    for q in (-1, 1):                                          # the two edges of the coat, where it buttons
        F.m.tube([F.bp(.12, H * B.chest * 1.10, q * H * .016), F.bp(.45, H * B.chest * 1.16, q * H * .013), F.bp(.86, H * B.chest * 1.06, q * H * .012)], H * .008, H * .004, MAT["hood"], F.rc, n=9, seg=8, tone=.7)
    for i in range(4):
        F.m.ball(F.bp(.24 + .17 * i, H * B.chest * 1.20, H * .032), H * .0125, MAT["paper"], seg=10, rows=8)
    F.belt("wrap", d=.92, w=1.16, pouch=False, thick=.018)
    F.neckpiece(); F.skull(jaw=.92); F.face((1, 1), 1.)
    R, ax = F.R, F.hax()
    # dark hair: a cap of it, a lock over the far eye, the rest swept back off the neck
    F.m.ball(F.hp(-.20, .24), [R * .94, R * .90, R * 1.00], MAT["hair"], ax, seg=24, rows=16)
    sw = P.get("swing", 0)
    for i, (r0, f1, u1, r1, w) in enumerate([(.30, .95, .30, -.50, .30), (.05, .74, -.05, -.84, .28), (.55, .88, .66, .34, .24)]):
        F.m.tube([F.hp(.25, 1.06, r0 * .5), F.hp(.80, .92, lerp(r0, r1, .4)), F.hp(f1, u1, r1)], np.array([.8, 1.1, .4]) * w * R, None, MAT["hair"], F.hr, n=12, seg=12, tone=.5 - .4 * i)
    for i, (r0, f1, u1, w) in enumerate([(.62, -.55, -.72, .32), (.20, -1.05, -.62, .36), (-.35, -.95, -.40, .34), (.80, .02, -.66, .22)]):
        F.m.tube([F.hp(-.45 if i < 3 else .1, .72, r0 * .8), F.hp(f1 * 1.05 - .1, .10, r0), F.hp(f1 - sw * .45, u1 + sw * .5, r0 * .9)], np.array([.9, 1.1, .35]) * w * R, None, MAT["hair"], F.hr, n=12, seg=12, tone=.3 - .3 * (i % 2))
    # a fleece collar, bunches of it all round
    an = np.linspace(0, 2 * np.pi, 11, endpoint=False)
    for k in range(2):
        for i, a in enumerate(an + k * .28):
            c = F.neck + F.up * H * (.008 - .034 * k) + F.rc * np.cos(a) * H * (.076 + .024 * k) + F.fcl * np.sin(a) * H * (.070 + .016 * k)
            F.m.ball(c, H * (.038 + .004 * ((i * 7) % 3)), MAT["paper"], tone=((i * 5) % 4) * .3 - .5, seg=14, rows=10)
    if hold == "axe":
        people.axe(F, F.haF, F.wdir, F.long, H / 44 * 1.18, unit(np.cross(F.wdir, V(0, 0, 1))))
    F.arm(True, "sleeve", 1.05)
    return F


def rags(F, mat, n, long, seed):
    """a torn hem: strips of felt that have come away"""
    r = np.random.RandomState(seed); H = F.H
    for i in range(n):
        a = r.rand() * 6.28; c = F.bp(1.02) + F.rh * np.cos(a) * H * .12 + F.fh * np.sin(a) * H * .11
        l = H * long * (.7 + .6 * r.rand()); s = F.P.get("swing", 0)
        F.m.tube([c, c + V(-s * l * .3, l * .55, 0), c + V(-s * l * .8, l, 0)], np.array([.030, .026, .010]) * H, H * .008, MAT[mat], F.rh, n=8, seg=8, tone=r.rand() * 1.2 - .4)


def husk(P, B, t, big=False, crack=False):
    H = TALL["keeper" if big else "husk"]; F = Fig(P, H, B, t); hold = "bell" if big else "knife"; F.long = aim(F, .44 if big else .30)
    F.trunk("tunic"); F.leg(False, wraps=None, shaft=.2); F.leg(True, wraps=None, shaft=.2)
    F.arm(False, "sleeve", 1., bracer="wrap" if big else None, glove="skin")
    F.skirt("tunic", .24, 1.22, folds=5, rag=.45)
    F.cloak(length=.66 if big else .60, right=1.35, left=2.1, folds=6, rag=.32, width=1.05)
    rags(F, "cloak", 7, .20, 4)
    F.neckpiece()
    # nobody is in the hood: a dark ball with one pale bead
    R, ax = F.R, F.hax()
    F.m.ball(F.hp(-.02, -.02), [R * .86, R * .94, R * .90], MAT["dark"], ax, seg=24, rows=16)
    F.m.ball(F.hp(.86, .08, .32), [R * .15 * B.eyes, R * .16 * B.eyes, R * .10], MAT["eye"], ax)
    F.hood(rim=1.02, tail=.8, inner="dark")
    F.m.tube([F.neck + F.rc * np.cos(a) * H * .088 + F.fcl * np.sin(a) * H * .080 + F.up * H * .006 for a in np.linspace(0, 6.6, 14)], H * .030, None, MAT["hood"], n=30, seg=10, caps=False, tone=.6)
    for i, (d, f, r) in enumerate(((.42, 1.12, .5), (.78, 1.08, -.35))):       # patched, once, by somebody
        c = F.bp(d, H * B.chest * f, F.sw * r)
        F.plate([(-1, -1), (1, -.9), (.9, 1), (-1.1, .9)], c, F.rc * H * .042, -F.up * H * .040, H * .010, "wrap", tone=.8)
    if big:
        bell(F, crack)
    else:
        F.haft(F.haF - F.wdir * H * .06, F.haF + F.wdir * H * .05, H * .020, "leather")
        F.m.blade(F.haF + F.wdir * H * .05, F.haF + F.wdir * F.long, unit(np.cross(F.wdir, V(0, 0, 1)) + V(0, 0, .3)), H * .040, H * .014, MAT["blade"], outline=[(0, .9), (.6, .95), (1, 0)])
    F.arm(True, "sleeve", 1., bracer="wrap" if big else None, glove="skin")
    return F


def bell(F, crack):
    """the village's bell, cracked, on a loop of rope: the one pale thing it carries"""
    H, d = F.H, F.wdir; x = unit(np.cross(d, V(0, 0, 1))); z = V(0, 0, 1.); c = F.haF
    k = F.long; r = H * .172
    F.m.tube([c - x * 1.6, c + d * k * .10 - x * 2.6, c + d * k * .20], 1.1, None, MAT["wood"], n=10, seg=8); F.m.tube([c + x * 1.6, c + d * k * .10 + x * 2.6, c + d * k * .20], 1.1, None, MAT["wood"], n=10, seg=8)
    F.m.ball(c + d * k * .20, H * .036, MAT["wood"])
    prof = np.array([(.22, .10), (.26, .40), (.34, .56), (.50, .64), (.70, .74), (.86, .90), (.97, 1.10), (1.0, 1.12)])
    an = np.linspace(0, 2 * np.pi, 48, endpoint=False)
    ring = lambda a, q: c + d * k * a + (x * np.cos(an)[:, None] + z * np.sin(an)[:, None]) * r * q
    rows = [ring(a, q) for a, q in curve(prof, 26)]
    F.m.grid(np.array(rows), MAT["gold"], tone=np.array([np.cos(an * 3) * .15] * 26), wrap=True)
    F.m.grid(np.array([ring(1.0, 1.12), ring(.96, .9), ring(.7, .62), ring(.4, .4)]), MAT["dark"], wrap=True)
    F.m.tube(np.concatenate([ring(.985, 1.12), ring(.985, 1.12)[:2]]), H * .020, None, MAT["steel"], n=50, seg=10, caps=False)
    F.m.tube(np.concatenate([ring(.40, .62), ring(.40, .62)[:2]]), H * .009, None, MAT["steel"], n=50, seg=8, caps=False)
    F.m.ball(c + d * k * 1.02, H * .034, MAT["wood"])         # the clapper
    for face in (1, -1):                                       # the crack runs up from the rim, on both faces
        top = .30 if crack else .66; w = 1.9 if crack else 1.0; n = 9; u = np.linspace(1.0, top, n)
        q = np.array([np.interp(a, prof[:, 0], prof[:, 1]) for a in u]); s = np.array([(-1) ** i for i in range(n)]) * np.linspace(.13, .05, n) + .16
        F.m.tube(np.array([c + d * k * a + x * r * g * b + z * face * r * g * np.sqrt(max(0, 1 - b * b)) * 1.02 for a, g, b in zip(u, q, s)]), np.linspace(w, .3, n), None, MAT["dark"], n=30, seg=8)
        if crack:
            F.m.tube(np.array([c + d * k * a + x * r * g * b + z * face * r * g * np.sqrt(max(0, 1 - b * b)) * 1.02 for a, g, b in zip((.62, .60, .56), (.72, .71, .69), (.16, -.12, -.42))]), np.array([1.2, .8, .3]), None, MAT["dark"], n=12, seg=8)


LONG = {"iris": (IRIS, .38), "iris0": (IRIS, .38), "sable": (SABLE, .5), "husk": (HUSK, .30), "keeper": (KEEPER, .44), "keeperc": (KEEPER, .44)}


def turned(P, H):
    """a turn on the spot (sq), a tumble (rot), and the drop some clips are drawn with"""
    th = np.arccos(np.clip(P.get("sq", 1), -1, 1)); ro = P.get("rot", 0); c = V(0, -H * .5, 0); d = c + V(0, P.get("drop", 0), 0)
    A = np.array([[np.cos(th), 0, np.sin(th)], [0, 1, 0], [-np.sin(th), 0, np.cos(th)]])
    M = np.array([[np.cos(ro), -np.sin(ro), 0], [np.sin(ro), np.cos(ro), 0], [0, 0, 1]]) @ A
    return M, lambda p: (np.asarray(p, float) - c) @ M.T + d


def swung(who, P):
    """from where and to where the thing that cuts reaches: a blade from the hand, a shield from the shoulder"""
    B, k = LONG[who]; F = Fig(P, TALL[who], B, 0)
    if P.get("shield"):
        a = F.shB; b = F.haB + unit(F.haB - a) * F.H * .13
    else:
        l = aim(F, .5 if P["hold"] == "axe" else k); a, b = F.haF, F.haF + F.wdir * l
    p = turned(P, F.H)[1]
    return p(a), p(b)


def figure(name, C, t):
    P = C["frames"][t]; who = name.split("_")[0]
    if who in ("iris", "iris0"):
        F = people.iris(P, IRIS, t, heavy=C["axe"], aim=aim, guard=1.3)
    elif who == "sable":
        F = sable(P, SABLE, t, P["hold"] != "axe")
    else:
        F = husk(P, KEEPER if who[0] == "k" else HUSK, t, who[0] == "k", C.get("crack"))
    H = F.H; F.tip_ = F.haF + F.wdir * F.long
    M, F.place = turned(P, H)
    if P.get("sq", 1) != 1 or P.get("rot", 0) or P.get("drop", 0):
        F.m.v = [F.place(v) for v in F.m.v]; F.m.n = [n @ M.T for n in F.m.n]
    return F


def points(F):
    """where the parts of a figure are: how far these move says when a new drawing is due"""
    p = np.array([F.haF, F.haB, F.elF, F.elB, F.kneeF, F.kneeB, F.footF, F.footB, F.hip, F.neck, F.head, F.tip_])
    return np.concatenate([F.place(p)[:, :2].ravel(), [F.P.get("swing", 0) * F.H * .30] * 2])


def anchors(F, C, t):
    """what the game hangs on a picture: her eye, the scarf's knot and the line of her back, and the head of what is swung"""
    P = C["frames"][t]; r = lambda p: [round(float(p[0]), 1), round(float(p[1]), 1)]
    e = F.eye_at() if C["who"] != "husk" else None
    e = F.hp(.97, .10, .38) if C["who"] in ("iris", "iris0", "sable") else F.hp(.90, .08, .32)
    o = {"eye": r(F.place(e))}
    if C["who"] in ("iris", "iris0"):
        n, h = F.place(F.neck), F.place(F.hip); o["neck"] = r(F.place(F.neck - F.fc * F.H * .050 + F.up * F.H * .006))
        o["back"] = round(float(np.arctan2(-(h[0] - n[0]), h[1] - n[1])), 3)
    if "mark" in P:
        a, b = F.place(F.haF), F.place(F.tip_)
        if P.get("markhand"):
            o["mark"] = r(a)
        elif b[1] <= 0 or C["air"]:
            o["mark"] = r(b)
        else:
            u = max(.5, a[1] / (a[1] - b[1]) if a[1] < 0 else 0); o["mark"] = [round(float(a[0] + (b[0] - a[0]) * u), 1), round(min(0., float(a[1] + (b[1] - a[1]) * u)), 1)]
    return o


# ---------------------------------------------------------------- when a new drawing is due
QUIET = ("idle", "rest", "vrest", "sat", "sobbing", "cling", "lift", "sit", "block", "kneel", "dead", "die", "guard")


def plan(name, C):
    """[which tick each tick is drawn as]"""
    fr = C["frames"]; short = name.split("_", 1)[1]; quiet = short in QUIET
    Q = PTS[name]; far, hold = (1.1, 8) if quiet else (1.6, 1)
    m, kept = [], []
    for t, f in enumerate(fr):
        k = kept[-1] if kept else None
        cut = f.get("trail") or (k is not None and fr[k].get("trail"))
        if k is not None and not cut and (t - k < hold and np.abs(Q[t] - Q[k]).max() < 7 or np.abs(Q[t] - Q[k]).max() < far):
            m.append(k); continue
        # a loop comes round to where it was
        old = [j for j in kept if not cut and not fr[j].get("trail") and np.abs(Q[t] - Q[j]).max() < .9 and fr[j]["hold"] == f["hold"] and fr[j].get("shield") == f.get("shield")]
        if old:
            m.append(old[0]); kept.append(old[0]); continue
        m.append(t); kept.append(t)
    for t in range(1, len(fr)):                                # what is held or put away changes on its own tick
        if fr[m[t]]["hold"] != fr[t]["hold"] or bool(fr[m[t]].get("shield")) != bool(fr[t].get("shield")):
            m[t] = t if m[t - 1] == m[t] or fr[m[t - 1]]["hold"] != fr[t]["hold"] or bool(fr[m[t - 1]].get("shield")) != bool(fr[t].get("shield")) else m[t - 1]
    return m


# ---------------------------------------------------------------- the paint
def felt(G, kind, boil):
    s = G["scale"]; k = int(round(s / G["px"])); H, W = G["hit"].shape; x0, y0 = G["box"][:2]
    X, Y = np.meshgrid((np.arange(W) + .5) / s + x0, (np.arange(H) + .5) / s + y0)
    tex = fibers((700, 700), 9., 90); iy = ((np.arange(H) + (y0 + 300) * s) * 9 / s).astype(int) % 700; ix = ((np.arange(W) + (x0 + 300) * s) * 9 / s).astype(int) + boil * 53
    fib = tex[iy][:, ix % 700]
    N = unit(soften(G, max(2, int(s * .4))) + np.stack([fib, np.roll(fib, 31, 0), 0 * fib], -1) * .45)
    b = base(G, kind, CLAY); dark = kind in ("husk", "keeper")
    b = b * (.62 + .42 * knit(G, X, Y, G["m"] == MAT["scarf"]))
    alb = free.HER(np.clip(b * 1.06, 0, 1)) * free.tint(G, "iris", .8)
    shiny = np.isin(G["m"], [MAT["steel"], MAT["blade"], MAT["gold"]])
    col = studio(G, N, alb, LIGHT, SET["gray"], shiny, 1., 1.15, .30 if dark else .20, .0)
    vel = np.clip(1 - G["n"][..., 2], 0, 1) ** 2.2 * (1 - .7 * hollow(G, s * 1.2))
    col = wool(col, vel * (1.5 if dark else 1.25 if kind == "sable" else 1.), fib)
    st = stitches(G, X, Y, SEWN) & G["hit"]
    lm = np.clip(col.mean(-1) * 1.5 + (.10 if dark else .22), .16 if dark else .3, 1)[..., None]
    col = np.where(blur(st.astype(np.float32), 1)[..., None] > .12, col * .72, col); col = np.where(st[..., None], np.array([.90, .89, .86]) * lm, col)
    col = np.where((G["m"] == MAT["eye"])[..., None], .97, col)
    col = tones(col); col[~G["hit"]] = 0
    w = blur(G["hit"].astype(np.float32), int(s * .5)); sp = np.stack([blur(col[..., i], int(s * .5)) for i in range(3)], -1) / np.maximum(w, 1e-3)[..., None]
    return free.hush(free.out(np.where(G["hit"][..., None], col, sp), fuzz(G["hit"], s, fib), k), .40)


def sweep(name, C, t, box, scale):
    """the air a blade has just cut, as a wisp of combed wool: (how solid, how bright)"""
    fr = C["frames"]
    if not fr[t].get("trail"):
        return None
    i0 = t
    while i0 > 0 and fr[i0 - 1].get("trail") and i0 > t - 7:
        i0 -= 1
    idx = [i for i in range(max(0, i0 - 1), t + 1)]
    if len(idx) < 2:
        return None
    who, a = name.split("_")[0], []
    for i, j in zip(idx, idx[1:]):                             # between the ticks too, so that the edge is a curve
        for u in np.linspace(0, 1, 6)[:-1 if j < t else 6]:
            Q = {k: (lerp(v, fr[j][k], u) if isinstance(v, (int, float, list)) and k in fr[j] and k not in ("shield", "air") else v) for k, v in fr[i].items()}
            p, q = np.subtract(fr[i]["tip"], fr[i]["hand"]), np.subtract(fr[j]["tip"], fr[j]["hand"]); g = np.arctan2(p[1], p[0]); g += ((np.arctan2(q[1], q[0]) - g + np.pi) % (2 * np.pi) - np.pi) * u
            Q["tip"] = np.asarray(Q["hand"]) + V(np.cos(g), np.sin(g)) * lerp(np.hypot(*p), np.hypot(*q), u)      # it turns about the hand
            Q["shield"], Q["hold"] = fr[t].get("shield"), fr[t]["hold"]; p, q = swung(who, Q); a.append(np.concatenate([lerp(p, q, .60 if Q["shield"] else .42), lerp(p, q, 1.02)]))
    a = curve(np.array(a), 150); lo, hi = a[:, :3], a[:, 3:]
    w = np.linspace(0, 1, 10)[:, None, None]; P = hi * (1 - w) + lo * w; P[..., 2] = -30
    m = geom.Mesh(); m.grid(P, 1); G = geom.draw(m, box, scale, V(0, -1, 1))
    al = np.where(G["hit"], np.clip(G["w"], 0, 1) ** .9 * np.clip(1 - G["u"], 0, 1) ** .45, 0)
    strand = (.72 + .28 * np.cos(G["u"] * 2 * np.pi * 6.5 + np.sin(G["w"] * 7) * .8))
    fade = 1. if t - i0 < 6 else max(.15, 1 - (t - i0 - 5) / 8.)
    return looks.down(al * strand, SS) * .92 * fade


# moves made off the ground that the old bake cut along a floor line all the same: no floor cuts these
ALOFT = ("air", "tuck", "cling", "dash", "dash_back", "dash_up", "dash_down", "rising")


def draw(a):
    name, t, path = a
    C = GAME[name]; F = figure(name, C, t); v = np.concatenate(F.m.v); air = C["air"] or name.split("_", 1)[1] in ALOFT
    lo, hi = v[:, :2].min(0) - 2.5, v[:, :2].max(0) + 2.5
    if C["frames"][t].get("trail"):
        for i in range(max(0, t - 8), t + 1):
            q = swung(C["who"], dict(C["frames"][i], shield=C["frames"][t].get("shield")))[1]; lo, hi = np.minimum(lo, q[:2] - 3), np.maximum(hi, q[:2] + 3)
    lo, hi = np.floor(lo).astype(int), np.ceil(hi).astype(int)
    if not air:
        hi[1] = min(hi[1], 2)
    box = (int(lo[0]), int(lo[1]), int(hi[0] - lo[0]), int(hi[1] - lo[1]))
    if not os.path.exists(path):
        kind = C["who"].rstrip("0").replace("keeperc", "keeper")
        G = geom.draw(F.m, box, PX * SS, LIGHT, (.30, 5)); G.update(px=PX, kind=kind, scene="gray", at=(0, 0), face=1)
        im = felt(G, kind, (t // 8) if name.split("_", 1)[1] in QUIET else 0)
        tr = sweep(name, C, t, box, PX * SS)
        if tr is not None:                                      # the cut lies behind whoever makes it
            a0 = im[..., 3]; o = a0 + tr * (1 - a0); c = np.array([1., .99, .97])
            im[..., :3] = (im[..., :3] * a0[..., None] + c * (tr * (1 - a0))[..., None]) / np.maximum(o, 1e-6)[..., None]; im[..., 3] = o
        if not air:
            im[int((1 - box[1]) * PX):, :, 3] = 0
        im[..., 3] = np.where(im[..., 3] < .03, 0, im[..., 3])
        Image.fromarray((np.clip(im, 0, 1) * 255).round().astype("uint8"), "RGBA").save(path, compress_level=1)
    return name, t, box, anchors(F, C, t)


# ---------------------------------------------------------------- the sheets
def pack(name, C, m, cache, box, anch, atlas):
    use = sorted(set(m)); ims = []
    for t in use:
        im = Image.open("%s/%s_%03d.png" % (cache, name, t)).convert("RGBA"); b = im.getchannel("A").getbbox() or (0, 0, 1, 1)
        ims.append((t, im.crop(b), box[t][0] * PX + b[0], box[t][1] * PX + b[1]))
    area = sum((i.width + 4) * (i.height + 4) for _, i, _, _ in ims)
    W = min(2048, max(max(i.width for _, i, _, _ in ims) + 4, int(np.sqrt(area) * 1.12)))
    x = y = h = 0; at = {}
    for t, i, dx, dy in sorted(ims, key=lambda q: -q[1].height):
        if x + i.width + 4 > W:
            x, y, h = 0, y + h, 0
        at[t] = (x + 2, y + 2, i.width, i.height, dx, dy, i); x += i.width + 4; h = max(h, i.height + 4)
    sheet = Image.new("RGBA", (W, y + h))
    for q in at.values():
        sheet.paste(q[6], q[:2])
    # colour under the empty parts, so that a soft edge never picks up black
    file = "felt_%s.webp" % name
    sheet.save(os.path.join(ART, file), quality=86, alpha_quality=92, method=6)
    old = atlas["clips"].get(name, {}); n = len(m); k = {t: i for i, t in enumerate(use)}
    d = {"file": file, "px": PX, "n": n, "loop": C["loop"], "map": [k[t] for t in m], "rects": [list(at[t][:6]) for t in use]}
    xs = [at[t][4] / PX for t in use]; ys = [at[t][5] / PX for t in use]
    d["ox"], d["oy"] = int(-np.floor(min(xs))), int(-np.floor(min(ys)))
    for q in ("eye", "neck", "back", "mark"):
        if q in anch[use[0]]:
            d[q] = [anch[t][q] if q in anch[t] else anch[use[0]][q] for t in m]
    if "lift" in old:
        d["lift"] = old["lift"]
    al = [f.get("alpha", 1) for f in C["frames"]]
    if min(al) < 1:
        d["fade"] = al
    atlas["clips"][name] = d
    return os.path.getsize(os.path.join(ART, file)), W * (y + h)


GAME, PTS = {}, {}


def pts(name):
    return name, [points(figure(name, GAME[name], t)) for t in range(len(GAME[name]["frames"]))]


def load(path):
    GAME.update(json.load(open(path)))
    for n, c in GAME.items():
        c["who"] = n.split("_")[0]
    return GAME


if __name__ == "__main__":
    src, cache = sys.argv[1:3]; want = sys.argv[3:]; load(src); os.makedirs(cache, exist_ok=True); geom.lib(); fibers((10, 10), 9., 90)
    names = [n for n in GAME if any(n.startswith(w) for w in want)]
    with Pool(4) as p:
        for n, q in p.imap_unordered(pts, names):
            PTS[n] = q
    maps = {n: plan(n, GAME[n]) for n in names}; jobs = [(n, t, "%s/%s_%03d.png" % (cache, n, t)) for n in names for t in sorted(set(maps[n]))]
    print(len(names), "clips", sum(len(m) for m in maps.values()), "ticks", len(jobs), "drawings", flush=True)
    if os.environ.get("COUNT"):
        print(" ".join("%s:%d/%d" % (n, len(set(m)), len(m)) for n, m in maps.items())); sys.exit()
    box, anch = {n: {} for n in names}, {n: {} for n in names}
    with Pool(4) as p:
        for i, (n, t, b, a) in enumerate(p.imap_unordered(draw, jobs, 4)):
            box[n][t], anch[n][t] = b, a
            if i % 100 == 0:
                print(i, flush=True)
    f = os.path.join(ART, "atlas.json"); atlas = json.load(open(f)); size = area = 0
    for n in names:
        s, a = pack(n, GAME[n], maps[n], cache, box[n], anch[n], atlas); size += s; area += a
    if any(n.startswith("iris_") for n in names):                                    # striped or not, her body is the same: the stripes are the scarf's
        for n in [q for q in atlas["clips"] if q.startswith("iris1_")]:
            atlas["clips"][n] = atlas["clips"]["iris_" + n[6:]]
    json.dump(atlas, open(f, "w"), separators=(",", ":"), ensure_ascii=False)
    print("%.1f MB of sheets, %.0f MB in memory" % (size / 1e6, area * 4 / 1e6))
