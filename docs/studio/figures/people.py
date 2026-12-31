"""Who the figures are: what each wears and carries, on the bodies of body.py."""
import numpy as np
from geom import V, unit, lerp, smooth, curve
from body import Fig, Build, MAT, ang, ik

CRESCENT = [(-3, .8), (-4.2, 2.8), (-8.8, 6.2), (-6.6, 8.4), (-3.2, 9.9), (.8, 10.1), (4.2, 8.6), (5.8, 6.6), (3, 5.6), (1.9, 3.2), (2.1, .8)]


def axe(F, grip, d, length, k, side, thick=.9):
    top = grip + d * (length + 1.8 * k)
    F.haft(grip - d * length * .2, top, max(.8, 1.0 * k), "leather")
    end = grip + d * length
    for s in (1, -1):
        F.plate([(a * k, s * b * k) for a, b in CRESCENT], end, d, side, thick * k, "axe", inset=.72)
    F.m.ball(end, 1.5 * k, MAT["steel"])
    F.m.ball(grip - d * length * .2, 1.4 * k, MAT["steel"])


def scarf_tail(F, t, length=68, wide=7.2):
    """The scarf's long tail. The game simulates it as she moves; this stands in for it in still pictures."""
    sw = min(1.15, .34 + F.P.get("swing", 0) * .75)
    n = 34
    u = np.linspace(0, 1, n)
    a = .55 + sw * .92 + np.sin(u * 5.6 - t * .13) * .42 * (.25 + u) + np.sin(u * 10 - t * .21) * .12
    a = a - .35 * u * (1 - min(1, sw))
    ds = length / (n - 1)
    x = np.cumsum(-np.sin(a) * ds); y = np.cumsum(np.cos(a) * ds)
    s = F.neck - F.fc * F.H * .04 - V(0, 0, F.H * .02) - F.up * -F.H * .012
    c = np.stack([s[0] + x, np.minimum(s[1] + y, -3.), np.full(n, s[2]) + np.sin(u * 7 - t * .15) * 2.4], 1)
    d = unit(np.gradient(c, axis=0)); nrm = np.stack([d[:, 1], -d[:, 0], 0 * u], 1)
    rows = []
    w = np.linspace(-1, 1, 9)
    tw = np.sin(u * 5.2 - t * .1) * .5
    for i in range(n):
        half = wide * (.42 + .16 * smooth(u[i] * 3)) * (1 - .0 * u[i])
        q = c[i] + nrm[i] * (w * half * np.cos(tw[i]))[:, None] + V(0, 0, 1) * (w * half * np.sin(tw[i]) + np.cos(w * 5) * .7)[:, None]
        if u[i] > .86:                                          # a forked, frayed end
            q = q - d[i] * ((1 - np.abs(w)) * (u[i] - .86) / .14 * 6.5)[:, None]
        rows.append(q)
    F.m.grid(np.array(rows), MAT["scarf"], tone=np.cos(u * 11 - t * .2)[:, None] * .5 + np.cos(w * 5)[None] * .6)


def iris(P, B, t=0, heavy=True, H=63.8, tail=False, aim=None, guard=0.):
    F = Fig(P, H, B, t)
    hold = P.get("hold", "sword"); F.long = H * (.5 if hold == "axe" else .38)
    if aim and hold in ("axe", "sword"):
        F.long = aim(F, F.long / H)
    if hold in ("axe", "banner"):
        F.two_hands(H * -.14)
    F.trunk("tunic")
    F.leg(False); F.leg(True)
    F.skirt("tunic", .225, 1.20, folds=7, rag=.16)
    F.belt()
    # a baldric from the shoulder to the hip
    a = [F.bp(.05, H * .045, -F.sw * .5), F.bp(.3, H * B.chest * 1.06, -F.sw * .12), F.bp(.62, H * B.waist * .96, F.sw * .42), F.bp(.88, H * .02, H * B.waist * 1.12)]
    F.m.tube(a, H * .016, H * .006, MAT["leather"], F.rc, n=12, seg=8, tone=.4)
    if heavy and hold != "axe":
        s = F.bp(.42, -H * .11)
        d = unit(V(-.42, -1, 0) + V(np.sin(P.get("lean", 0)) * .8, 0, 0) - F.rc * .12)
        axe(F, s, d, H * .36, H / 44 * .74 * B.arms_ ** .7, unit(np.cross(d, V(.25, 0, 1))))
    F.arm(False)
    if P.get("shield"):
        F.shield(r=.150 * (guard or 1.), face=bool(guard))
    F.cloak(length=.78, right=1.25, left=2.25, folds=7)
    F.neckpiece()
    F.skull(); F.face(eyes=(1, 1), size=1.15)
    F.hair()
    F.hood(rim=1.12)
    F.scarf()
    if tail:
        scarf_tail(F, t)
    if hold == "sword":
        F.sword(F.long / H)
    elif hold == "axe":
        axe(F, F.haF, F.wdir, F.long, H / 44 * B.arms_ ** .4, unit(np.cross(F.wdir, V(0, 0, 1))))
    F.arm(True)
    # a pauldron of hard leather on the sword arm
    u = unit(F.shF - F.elF)
    for i, r in enumerate((1.5, 1.38)):
        c = F.shF - u * H * (.004 + .026 * i) + V(0, 0, H * .004)
        F.m.ball(c, [H * B.upper * r, H * B.upper * .8, H * B.upper * r], MAT["leather"], np.stack([unit(np.cross(u, V(0, 0, 1))), -u, V(0, 0, 1)]), tone=.5 - .5 * i)
    return F


def helm(F, crest=True):
    """a footsoldier's iron hat: a brim, a nasal, cheek plates and a horsehair crest gone ragged"""
    R, ax = F.R, F.hax()
    F.m.ball(F.hp(.02, -.02), [R * .84, R * .92, R * .90], MAT["dark"], ax)
    F.m.ball(F.hp(-.04, .36), [R * .98, R * .86, R * 1.06], MAT["steel"], ax, shape=lambda d: 1 + .06 * (np.abs(d[..., 0]) < .12))
    an = np.linspace(0, 2 * np.pi, 34)
    c = F.hp(-.02, .30)
    ring = lambda a, b, u: c + F.hr * (np.cos(an) * a * R)[:, None] + F.hf * (np.sin(an) * b * R)[:, None] + F.hu * u * R
    F.m.grid(np.array([ring(.96, 1.04, .10), ring(1.12, 1.20, .02), ring(1.34, 1.46, -.12), ring(1.36, 1.48, -.18), ring(1.0, 1.08, -.08)]), MAT["steel"], tone=.4)
    F.m.tube([F.hp(1.10, .34), F.hp(1.18, -.05), F.hp(1.12, -.32)], np.array([.13, .12, .08]) * R, np.array([.09, .09, .06]) * R, MAT["steel"], F.hr, n=8, seg=8, tone=.6)
    for s in (-1, 1):
        F.plate([(-.42, -.1), (.40, -.1), (.46, .5), (.20, 1.05), (-.36, .8)], F.hp(.22, .16, .90 * s), F.hf * R, -F.hu * R, R * .10, "steel", tone=.1)
    F.m.tube([F.hp(-.1, -.7), F.hp(.05, -.95)], R * .78, R * .74, MAT["cloak"], F.hr, n=5, seg=16, tone=-.4)
    for s, f in ((1, .40), (-1, .34)):
        F.m.ball(F.hp(.90, .0, f * s), [R * .15, R * .10, R * .1], MAT["eye"], ax)
    if crest:
        sw = F.P.get("swing", 0)
        top = [F.hp(1.0, .92), F.hp(.55, 1.42), F.hp(-.25, 1.72), F.hp(-1.05, 1.50), F.hp(-1.62, .80 + sw * .4), F.hp(-1.9 - sw * .5, -.1 + sw * .5)]
        F.m.tube(top, np.array([.10, .20, .26, .28, .22, .04]) * R, np.array([.22, .42, .52, .55, .45, .08]) * R, MAT["banner"], F.hr, n=26, seg=12,
                 fold=lambda u, a: 1 + .14 * np.sin(u * 46) * np.clip(np.cos(a - np.pi / 2) ** 2, .2, 1))


def pike(f, B, t=0, H=46):
    """The Red Kingdom's pikeman. f: {a: which move, u: how far through it, c: round its loop}"""
    a, u, c = f["a"], f["u"], f["c"]
    TAU = np.pi * 2
    ease = 1 - (1 - u) ** 2
    P = dict(c=.22, lean=.10, head=.02, fl=.10, fk=-.05, bl=-.16, bk=-.08, fa=0, fe=0, ba=0, be=0, w=0, swing=.12, hold="banner")
    rest, up, out = V(6, 9, -1.30), V(-7, 7, -.10), V(18, 5, .02)
    hand = rest.copy()
    if a == "rest":
        P["c"] += .05 * np.sin(c * TAU); hand[1] += .5 * np.sin(c * TAU)
    elif a == "walk":
        s = np.sin(c * TAU); P.update(fl=.42 * s, bl=-.42 * s, fk=-.15 - .5 * max(0, np.cos(c * TAU)), bk=-.15 - .5 * max(0, -np.cos(c * TAU)), c=.14, lean=.16, swing=.3)
        hand[0] += s; hand[2] += .05 * s
    elif a == "windup":
        hand = lerp(rest, up, ease); P.update(lean=lerp(.1, -.16, ease), c=lerp(.22, .5, ease), fl=lerp(.1, .42, ease), bl=lerp(-.16, -.30, ease), head=.12 * ease, swing=.1)
    elif a == "strike":
        k = [.7, 1.05, 1, 1][min(3, int(u * 3.99))]
        hand = lerp(up, out, k); P.update(lean=.42 * min(1, k), c=.42, fl=.86, fk=-.35, bl=-.72, bk=-.12, head=-.15, swing=.75)
    elif a == "recover":
        hand = lerp(out, rest, smooth(u)); P.update(lean=lerp(.42, .1, u), c=lerp(.42, .22, u), fl=lerp(.86, .1, u), fk=lerp(-.35, -.05, u), bl=lerp(-.72, -.16, u), swing=lerp(.6, .12, u))
    F = Fig(P, H, B, t)
    F.carry(True, (hand[0], hand[1], -H * .05), float(hand[2]))
    F.two_hands(-H * .21 if a in ("rest", "walk") else H * .20)
    F.trunk("tunic", 1.02)
    F.leg(False, greave="plate"); F.leg(True, greave="plate")
    F.skirt("tunic", .21, 1.28, folds=7, rag=.12)
    F.cuirass("plate", 1.02)
    F.tabard("banner", .24, .55, rag=.35)
    F.belt(d=.93, w=1.12)
    F.arm(False, bracer="steel")
    F.pauldron(False, "plate", .92, 2)
    helm(F)
    # two arrows it never had seen to
    for i in range(2):
        q = F.bp(.18 + .16 * i, -H * B.chest * .9, -F.sw * .2 + i * 2)
        d = unit(V(-.86, -.42 + .22 * i, .12))
        F.haft(q, q + d * H * .25, H * .010, "wood", n=3)
        for s in (0, 1, 2):
            v = unit(np.cross(d, V(np.sin(s * 2.1), np.cos(s * 2.1), .4)))
            F.plate([(0, 0), (.09, 0), (.12, .05), (.03, .05)], q + d * H * .17, d * H, v * H, H * .002, "scarf")
    h, d = F.haF, F.wdir
    F.haft(h - d * 16, h + d * 28, H * .017, "wood", tone=None)
    k = unit(np.cross(d, V(0, 0, 1)) + V(0, 0, .3))
    F.m.blade(h + d * 26, h + d * 36, k, 2.7, .9, MAT["blade"], outline=[(0, .35), (.22, 1), (.5, .8), (1, 0)])
    for s in (1, -1):
        F.m.blade(h + d * 27.5, h + d * 24.5 + k * s * 4.2, d, 1.1, .5, MAT["steel"])
    F.m.tube([h + d * 23, h + d * 26.5], H * .030, None, MAT["steel"], n=3, seg=10, cap=.2)
    F.m.tube([h + d * 21, h + d * 23.4], H * .034, None, MAT["banner"], n=4, seg=10, cap=.3)
    F.arm(True, bracer="steel"); F.hand(False)
    F.pauldron(True, "plate", 1.0, 3)
    F.tip = h + d * 36
    return F


def banner_cloth(F, base, d, length, wide, swing, t, rag=.16):
    """the stolen red, as a sheet that hangs from its pole and moves in the air"""
    R, C = 30, 34                                              # down the pole, and out from it
    rng = np.random.RandomState(8)
    jag = np.interp(np.linspace(0, 1, R), np.linspace(0, 1, 12), rng.rand(12)) * rag + (rng.rand(R) - .5) * .03
    s = np.linspace(0, 1, R)[:, None]
    q = np.linspace(0, 1, C)[None]
    along = base + d * (-(s * length))[..., None]
    w = wide * (1 - jag[:, None]) * (1 - .10 * np.sin(s * np.pi))
    # a forked end
    w = w * (1 - .30 * np.exp(-((s - .52) / .10) ** 2))
    level = abs(d[1]) < .6
    th0 = (.62 - .5 * min(1, swing)) if not level else 1.25 - .6 * min(1, swing)          # how steeply it falls from the pole
    wave = np.sin(q * 6.6 - t * .13 + s * 1.8) * .42 * (.25 + q) + np.sin(q * 11 - t * .2 + s * 4) * .10
    th = th0 * (.55 + .75 * q) + wave
    dq = 1. / (C - 1)
    X = -np.cumsum(np.cos(th) * dq, 1); Y = np.cumsum(np.sin(th) * dq, 1)
    Zz = np.sin(q * 5.2 - t * .13 + s * 2.6) * .13 * q + .10 * q
    P = along[:, 0][:, None] + X[..., None] * V(1, 0, 0) * w[..., None] + Y[..., None] * V(0, 1, 0) * w[..., None] + Zz[..., None] * V(0, 0, 1) * wide
    P[..., 1] = np.minimum(P[..., 1], -.8)
    P[..., 2] -= F.H * .02
    F.m.grid(P, MAT["banner"], tone=np.cos(q * 6.6 - t * .13 + s * 1.8) * .8 * np.ones_like(P[..., 0]))


def bearer(P, B, t=0, H=66.):
    """The banner bearer: the thief of the red, wrapped in what it tore down."""
    P = dict(P)
    F = Fig(P, H, B, t, seed=5)
    F.two_hands(-H * .17 if abs(F.wdir[1]) > .6 else H * .15)
    d = F.wdir
    F.trunk("tunic", 1.0, 1.05)
    F.leg(False, wraps="wrap", greave="plate"); F.leg(True, wraps="wrap", greave="plate")
    F.skirt("tunic", .27, 1.35, folds=9, rag=.45)
    F.cuirass("plate", .98)
    F.tabard("scarf", .34, .50, rag=.5, tone0=-.6)
    F.belt(d=.92, w=1.12, pouch=False)
    F.arm(False, bracer="plate")
    F.pauldron(False, "plate", 1.0, 2, 0)
    # torn strips of other banners, sewn into a mantle over the cloak
    F.cloak(length=.86, right=1.15, left=2.2, folds=9, rag=.24, width=1.12, swing=.16 + .6 * P.get("swing", 0), seed=5)
    F.cloak("banner", length=.36, right=1.75, left=2.6, folds=11, rag=.75, width=.80, swing=.1 + .4 * P.get("swing", 0), seed=9, lining="lining", shoulders=1.10, tone0=-.9)
    # the head: a cowl with nothing in it but an eye
    R = F.R
    F.m.ball(F.hp(.0, -.02), [R * .84, R * .95, R * .84], MAT["dark"], F.hax())
    F.m.ball(F.hp(.84, .06, .30), [R * .19, R * .13, R * .1], MAT["eye"], F.hax())
    F.hood("hood", 1.12, rim=.92, tail=.75, point=1.25, open_=1.7)
    F.scarf("scarf", 1.0, 2, 1.12)
    # a circlet of broken spear points round the cowl
    for i, a in enumerate(np.linspace(-1.9, 1.9, 6)):
        q = F.hp(np.cos(a) * 1.05 - .12, 1.02 + .04 * np.cos(i * 5), np.sin(a) * .95)
        o = unit(F.hu + (F.hf * np.cos(a) + F.hr * np.sin(a)) * .42)
        F.m.blade(q - o * R * .3, q + o * R * (.75 + .3 * (i % 2)), F.hr * np.cos(a) - F.hf * np.sin(a), R * .20, R * .09, MAT["steel"], outline=[(0, 1), (.4, .9), (1, 0)])
    # the pole and the banner
    L = H * 1.18
    h = F.haF
    F.haft(h - d * H * .55, h + d * (L - 4), H * .0155, "wood", n=8)
    k = unit(np.cross(d, V(0, 0, 1)) + V(0, 0, .3))
    F.m.blade(h + d * (L - 5), h + d * (L + 6.5), k, 3.1, 1.1, MAT["blade"], outline=[(0, .3), (.3, 1), (.55, .72), (1, 0)])
    F.m.ball(h + d * (L - 5), 2.0, MAT["gold"])
    F.haft(h + d * (L - 8) - k * 3, h + d * (L - 8) + k * 3, .8, "gold", n=3)
    banner_cloth(F, h + d * (L - 8), d, H * .60, H * .74, P.get("swing", 0), t)
    F.arm(True, bracer="plate"); F.hand(False)
    F.pauldron(True, "plate", 1.18, 3, 1.)
    F.tip = h + d * (L + 6.5)
    return F


def drummer(c, B, t=0, H=50.):
    """The survivor of the red: an old drummer who beat the advance and was never taught a beat for stopping."""
    s = np.sin(c * np.pi * 2)
    P = dict(c=.20 + .03 * s, lean=.10 + .008 * s, head=.16 + .03 * s, fl=.10, fk=-.06, bl=-.14, bk=-.04, fa=.2, fe=1.2, ba=.1, be=.5, w=1.2, swing=.08, hold="none")
    F = Fig(P, H, B, t, seed=7)
    # the drum hangs at the far hip, tipped up toward her
    dc = F.bp(1.12, H * .19, -H * .03)
    du = unit(V(.38, -1, .42))
    r, hh = H * .148, H * .125
    F.carry(True, tuple(dc + du * hh * 1.12 + V(-H * .03, 0, H * .05) - F.shF))
    F.wdir = unit(V(.86, .28, .15))
    F.carry(False, tuple(dc + du * hh * 1.25 + V(H * .06, -H * (.05 + .03 * max(0, s)), -H * .05) - F.shB))
    F.trunk("tunic", 1.08, 1.02)
    F.leg(False, wraps=None); F.leg(True, wraps=None)
    F.skirt("cloak", .33, 1.35, folds=6, rag=.05, bulk=1.05)
    F.trunk("cloak", 1.16, 1.12)
    for i in range(4):                                         # the frogging of an old uniform
        for q in (-1, 1):
            a = F.bp(.2 + .15 * i, H * B.chest * 1.27, q * H * .008); b = F.bp(.17 + .15 * i, H * B.chest * 1.14, q * F.sw * .52)
            F.m.tube([a, b], H * .0075, None, MAT["gold"], n=3, seg=6)
        F.m.ball(F.bp(.2 + .15 * i, H * B.chest * 1.32), H * .012, MAT["gold"])
    F.belt(d=.94, w=1.24, pouch=False)
    F.arm(False, "cloak", 1.1, bracer=None, glove="skin")
    # strap
    F.m.tube([F.bp(.75, -H * B.chest * 1.0, F.sw * .5), F.bp(.02, -H * .01, F.sw * .55), F.bp(.25, H * B.chest * 1.34, F.sw * .2), F.bp(.7, H * B.chest * 1.36, -F.sw * .2), dc + du * hh * .8 + V(-r * .6, 0, 0)],
             H * .017, H * .006, MAT["wrap"], F.rc, n=20, seg=8)
    x = unit(np.cross(du, V(0, 0, 1))); z = np.cross(x, du)
    F.m.tube([dc - du * hh, dc + du * hh], r, None, MAT["drum"], x, n=6, seg=28, cap=.02)
    F.m.tube([dc + du * hh * 1.02, dc + du * hh * 1.05], r * .97, None, MAT["paper"], x, n=3, seg=28, cap=.05)
    an = np.linspace(0, 2 * np.pi, 30)
    for q in (-1, 1):
        F.m.tube(dc + du * hh * q + x * (np.cos(an) * r * 1.03)[:, None] + z * (np.sin(an) * r * 1.03)[:, None], H * .013, None, MAT["wood"], n=30, seg=8, caps=False)
    zz = np.linspace(0, 2 * np.pi, 21)
    F.m.tube(np.array([dc + du * hh * (.82 if i % 2 else -.82) + x * np.cos(a) * r * 1.04 + z * np.sin(a) * r * 1.04 for i, a in enumerate(zz)]).repeat(2, 0), H * .006, None, MAT["wrap"], n=80, seg=6, caps=False)
    # his collar, his head, his cap
    F.m.tube([F.neck - F.up * H * .02, F.neck + F.up * H * .035], np.array([1.7, 1.75]) * H * B.neck, None, MAT["cloak"], F.rc, n=4, seg=18, cap=.1, tone=.8)
    F.neckpiece(); F.skull(nose=1.35, jaw=1.05); F.face((1, 1), .85 / F.B.eyes ** .4)
    R, ax = F.R, F.hax()
    F.m.ball(F.hp(-.28, .02), [R * .86, R * .80, R * .76], MAT["scarf"], ax, tone=-.3)
    F.m.tube([F.hp(.55, -.30, -.62), F.hp(.82, -.42, -.3), F.hp(.98, -.38, 0), F.hp(.82, -.42, .3), F.hp(.55, -.30, .62)], np.array([.06, .17, .16, .17, .06]) * R, None, MAT["scarf"], n=12, seg=8, tone=.8)
    F.m.tube([F.hp(.42, -.52), F.hp(.62, -.92), F.hp(.62, -1.42), F.hp(.50, -1.95)], np.array([.62, .56, .38, .05]) * R, np.array([.42, .42, .30, .05]) * R, MAT["scarf"], F.hr, n=12, seg=14, fold=lambda u, a: 1 + .12 * np.cos(a * 6 + u * 3))
    for q in (-1, 1):
        F.m.tube([F.hp(.82, .26, .12 * q), F.hp(.88, .32, .34 * q), F.hp(.66, .20, .62 * q)], np.array([.06, .10, .04]) * R, None, MAT["scarf"], n=6, seg=6, tone=.6)
    F.m.tube([F.hp(-.05, .42), F.hp(-.16, .95), F.hp(-.40, 1.42)], np.array([.96, .92, 1.02]) * R, np.array([.98, .90, 1.0]) * R, MAT["cloak"], F.hr, n=8, seg=22, cap=.25)
    F.m.tube([F.hp(-.05, .40), F.hp(-.08, .62)], np.array([1.02, 1.0]) * R, np.array([1.04, 1.0]) * R, MAT["gold"], F.hr, n=4, seg=22, cap=.05)
    F.m.tube([F.hp(.55, .46), F.hp(1.05, .36), F.hp(1.42, .20)], np.array([.80, .70, .40]) * R, np.array([.10, .08, .05]) * R, MAT["leather"], F.hr, n=8, seg=14)
    for q in (True, False):                                    # tarnished shoulder boards
        e = F.shF if q else F.shB
        F.m.ball(e + F.up * H * .022, [H * .045, H * .012, H * .034], MAT["gold"], np.stack([F.rc, -F.up, F.fcl]))
    # the sticks, held together and idle
    for i in range(2):
        q = unit(F.wdir + V(0, -.16 * i, .10 * i))
        F.haft(F.haF - q * H * .05, F.haF + q * H * .22, H * .008, "wood", n=3); F.m.ball(F.haF + q * H * .22, H * .012, MAT["wood"])
    F.arm(True, "cloak", 1.1, bracer=None, glove="skin")
    # a deep cuff
    e = unit(F.haF - F.elF)
    F.m.tube([lerp(F.elF, F.haF, .62), lerp(F.elF, F.haF, .92)], np.array([1.15, 1.35]) * H * B.fore * 1.12, None, MAT["scarf"], n=5, seg=14, cap=.1, tone=-.5)
    F.tip = F.haF
    return F
