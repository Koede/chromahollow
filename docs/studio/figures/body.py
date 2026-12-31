"""A figure with a body: a skeleton posed from the guide's own keys, turned three-quarters to the viewer,
and the pieces that go on it (trunk, limbs, hands, boots, cloaks, hoods, helms, arms)."""
import numpy as np
from geom import Mesh, V, unit, lerp, smooth, curve

# what a surface is made of; a look gives each its tones
MATS = ["none", "skin", "hair", "hood", "cloak", "lining", "scarf", "tunic", "sleeve", "leather", "pants", "wrap", "boot",
        "steel", "blade", "wood", "dark", "gold", "eye", "banner", "mark", "plate", "drum", "paper", "axe"]
MAT = {n: i for i, n in enumerate(MATS)}


class Build:
    """How a figure is built. Lengths are for a body of height 1."""
    heads = 6.4        # how many heads tall
    leg = .485         # hip height
    shoulder = .118    # half the width between the shoulder joints
    chest = .072       # depth, half
    waist = .062
    hip = .075
    arm = .405         # shoulder to wrist
    upper = .030       # half thicknesses: upper arm, forearm, wrist
    fore = .028
    wrist = .021
    thigh = .046
    knee = .034
    calf = .038
    ankle = .024
    hand = .031
    foot = .118        # length of a boot
    neck = .026
    cloak = 1.
    fold = 1.          # how deep cloth folds
    turn = .68         # how far the chest turns to the viewer, radians
    stance = .07
    eyes = 1.          # how large eyes are drawn
    crease = 1.        # wrinkles in close clothes
    # how they are dressed and hold themselves; none of it moves a hand far or changes a tick
    hooded = 1.        # size of the hood
    peak = 1.          # how far its back is drawn out
    drop = 1.          # length of the cloak
    muffle = 1.        # thickness of the scarf at the neck
    hemline = 1.       # length of the skirt
    arms_ = 1.         # breadth of blades and axes
    stoop = 0.         # added lean, radians
    crouch = 0.        # added bend at the knee
    bulk = 1.          # girth of the trunk
    toy = False        # a face and hair of a few large pieces
    mesh = Mesh        # what it is modeled in (clay.py has its own)

    def __init__(self, **k):
        for a, b in k.items():
            assert hasattr(type(self), a), a
            setattr(self, a, b)


def ang(a):
    """the rig's angles: 0 hangs down, positive swings ahead"""
    return V(np.sin(a), np.cos(a), 0)


def yaw(t):
    """(forward, right) of something turned t radians from the way it faces toward the viewer"""
    return V(np.cos(t), 0, np.sin(t)), V(-np.sin(t), 0, np.cos(t))


def ik(a, b, l1, l2, pole):
    d = b - a
    l = np.linalg.norm(d)
    if l > (l1 + l2) * .998:
        b = a + d / l * (l1 + l2) * .998
        d = b - a
        l = np.linalg.norm(d)
    x = (l1 * l1 - l2 * l2 + l * l) / (2 * l + 1e-9)
    h = np.sqrt(max(0, l1 * l1 - x * x))
    u = d / (l + 1e-9)
    p = np.asarray(pole, float) - u * (u @ np.asarray(pole, float))
    return a + u * x + unit(p) * h, b


class Fig:
    def __init__(self, P, H, B, t=0, seed=1):
        P = dict(P)
        if not P.get("air") and (B.stoop or B.crouch):
            P["lean"] = P.get("lean", 0) + B.stoop * max(0, 1 - abs(P.get("lean", 0)) * 1.2)
            P["c"] = P.get("c", 0) + B.crouch * max(0, 1 - P.get("c", 0) * 1.4)
            P["head"] = P.get("head", 0) - B.stoop * .8
        self.P, self.H, self.B, self.t = P, H, B, t
        self.m = B.mesh()
        self.rng = np.random.RandomState(seed)
        self.pose()

    # ------------------------------------------------------------ the skeleton
    def pose(self):
        P, H, B = self.P, self.H, self.B
        g = P.get
        self.R = H / B.heads * .5                      # half a head's height
        self.legL = H * B.leg
        self.torso = H - self.legL - self.R * 2 * .97  # hip to the pit of the neck
        self.sw, self.uarm, self.farm = H * B.shoulder, H * B.arm * .5, H * B.arm * .5
        c, air = g("c", 0), g("air", 0)
        th = self.legL * .5
        heel = H * .028
        still = max(0., 1 - abs(g("fl", 0) - g("bl", 0)) * 1.4) * (0 if air else 1)
        fl, bl = g("fl", 0) + B.stance * still, g("bl", 0) - B.stance * still * 1.3
        reach = lerp(1.55, .95, smooth((g("fa", 0) * 1. + .4) / 1.9)) if g("hold", "sword") == "sword" else 1.
        self.tc = B.turn * float(reach)                # the sword arm going forward turns the chest away
        self.th = B.turn * .55
        self.fc, self.rc = yaw(self.tc)
        self.fh, self.rh = yaw(self.th)

        def leg(a, k):
            q = a + c
            kn = ang(q) * th
            return kn, kn + ang(q + k - 2 * c) * th
        f, b = leg(fl, g("fk", 0)), leg(bl, g("bk", 0))
        drop = self.legL * .92 if air else max(f[1][1], b[1][1], self.legL * .12) + heel
        self.hip = V(0, -drop, 0)
        lean = g("lean", 0)
        self.up = V(np.sin(lean), -np.cos(lean), 0)
        self.neck = self.hip + self.up * self.torso
        hw = H * B.hip * .62
        self.hipF, self.hipB = self.hip + self.rh * hw, self.hip - self.rh * hw
        sp = H * .012
        self.kneeF, self.footF = self.hipF + f[0] + V(0, 0, sp), self.hipF + f[1] + V(0, 0, sp)
        self.kneeB, self.footB = self.hipB + b[0] - V(0, 0, sp), self.hipB + b[1] - V(0, 0, sp)
        # shoulders sit a little below the neck, square to the chest
        self.fcl = unit(np.cross(self.rc, self.up))    # forward of the chest, leaning with it
        if self.fcl @ self.fc < 0:
            self.fcl = -self.fcl
        s0 = self.neck - self.up * self.torso * .13
        self.shF, self.shB = s0 + self.rc * self.sw, s0 - self.rc * self.sw
        fa, ba = g("fa", 0), g("ba", 0)
        out = H * .02
        self.elF = self.shF + ang(fa) * self.uarm + V(0, 0, out)
        self.haF = self.elF + ang(fa + g("fe", 0)) * self.farm + V(0, 0, -out * .6)
        self.elB = self.shB + ang(ba) * self.uarm - V(0, 0, out)
        self.haB = self.elB + ang(ba + g("be", 0)) * self.farm + V(0, 0, out * .4)
        self.wdir = ang(g("w", 0))
        # the head
        a = lean * .42 + g("head", 0) * .9
        fy, ry = yaw(B.turn * .95 * (1 if abs(g("head", 0)) < .5 else .7))
        self.hu = V(np.sin(a), -np.cos(a), 0)
        self.hr = unit(ry - self.hu * (ry @ self.hu))
        self.hf = np.cross(self.hu, self.hr)
        self.hf = self.hf if self.hf @ fy > 0 else -self.hf
        q = lean + g("head", 0) * .6
        self.head = self.neck + V(np.sin(q), -np.cos(q), 0) * self.R * 1.02 + self.fc * self.R * .16

    def two_hands(self, along):
        """the far hand takes hold of what the near one carries, `along` it"""
        self.elB, self.haB = ik(self.shB, self.haF + self.wdir * along, self.uarm, self.farm, V(-.3, .8, -.5))

    def hp(self, f=0., u=0., r=0.):
        """a point by the head: ahead, up, to her right, in half heads"""
        return self.head + (self.hf * f + self.hu * u + self.hr * r) * self.R

    def hax(self):
        return np.stack([self.hr, -self.hu, self.hf])

    def bp(self, d, f=0., r=0.):
        """a point by the trunk: d of the way down from the neck, ahead and to the right in pixels"""
        return self.neck - self.up * self.torso * d + self.fcl * f + self.rc * r

    # ------------------------------------------------------------ flesh and close clothes
    def trunk(self, mat="tunic", bulk=1., chest=1., n=14, fold=None, tone=None):
        H, B = self.H, self.B
        chest = chest * (1 + (B.bulk - 1) * .6)
        w = [H * B.hip * 1.0, H * B.hip * 1.06, H * B.waist, H * B.shoulder * .86 * chest, H * B.shoulder * .92 * chest, H * B.shoulder * .52]
        d = [H * B.hip * .82, H * B.hip * .84, H * B.waist * .84, H * B.chest * chest, H * B.chest * .94 * chest, H * B.chest * .56]
        if fold is None:      # cloth pulled from the shoulder to the hip
            fold = lambda u, q: 1 + .035 * B.crease * (np.sin(u * 17 + q * 2.0) * np.clip(np.sin(u * np.pi), 0, 1) + .6 * np.sin(u * 31 - q * 3))
        n = max(n, 24)
        p = [self.bp(1.1), self.bp(.97), self.bp(.68, H * .004), self.bp(.34, H * .01), self.bp(.14, H * .002), self.bp(.0)]
        return self.m.tube(p, np.array(w) * bulk, np.array(d) * bulk, MAT[mat], self.rc, n=n, seg=26, fold=fold, tone=tone)

    def neckpiece(self, mat="skin"):
        r = self.H * self.B.neck
        return self.m.tube([self.neck - self.up * r, self.head - self.hu * self.R * .5], r, None, MAT[mat], n=4)

    def limb(self, pts, r, mat, n=16, seg=14, tone=None, fold=None, side=(0, 0, 1), part=None, flatten=.92):
        r = np.asarray(r, float)
        return self.m.tube(pts, r, r * flatten, MAT[mat], side, n=n, seg=seg, tone=tone, fold=fold, part=part)

    def arm(self, near, mat="sleeve", bulk=1., bracer="leather", cuff=True, glove="leather", bend=None):
        H, B = self.H, self.B
        s, e, h = (self.shF, self.elF, self.haF) if near else (self.shB, self.elB, self.haB)
        crease = lambda u, a: 1 + .07 * B.fold * np.sin(u * 34 + 2 * np.cos(a)) * np.exp(-((u - .5) / .16) ** 2)
        self.limb([s - unit(e - s) * H * .012, lerp(s, e, .35), e, lerp(e, h, .4), h],
                  np.array([B.upper * 1.18, B.upper * 1.12, B.upper * .84, B.fore * 1.02, B.wrist]) * H * bulk, mat, n=22, fold=crease)
        if bracer:
            a, b = lerp(e, h, .36), lerp(e, h, .9)
            tone = np.zeros((14, 14)); tone[3] = -1; tone[8] = -1; tone[12] = -1
            self.limb([a, lerp(a, b, .5), b], np.array([B.fore * 1.22, B.fore * 1.12, B.wrist * 1.3]) * H * bulk, bracer, n=14, tone=tone)
            if cuff:
                q = unit(b - a)
                self.m.tube([a - q * H * .014, a + q * H * .012], np.array([1.46, 1.3]) * B.fore * H * bulk, None, MAT[bracer], n=4, tone=.6, cap=.1)
        self.hand(near, glove)

    def hand(self, near, mat="leather", grip=None):
        H, r = self.H, self.H * self.B.hand
        e, h = (self.elF, self.haF) if near else (self.elB, self.haB)
        d = unit(h - e)
        w = grip if grip is not None else self.wdir
        c = h + d * r * .55
        k = unit(np.cross(w, V(0, 0, 1)))
        z = V(0, 0, 1.) if near else V(0, 0, 1.)
        part = self.m.ball(c, [r * .95, r * 1.12, r * .82], MAT[mat], np.stack([unit(k), unit(w), z]))
        # knuckles wrapped over what is held, and the thumb across them
        for i in range(4):
            q = c + unit(w) * r * (-.75 + .5 * i) + d * r * .5
            self.m.tube([q - z * r * .5, q + d * r * .28 + z * r * .15, q + z * r * .8 - d * r * .1], r * .3, None, MAT[mat], n=5, seg=8, tone=-.5 if i % 2 else .3)
        self.m.tube([c - d * r * .4 + z * r * .7, c + z * r * .95 + unit(w) * r * .4], r * .3, None, MAT[mat], n=4, seg=8, tone=.5)
        return part

    def leg(self, near, mat="pants", wraps="wrap", boot="boot", bulk=1., shaft=.42, greave=None):
        H, B = self.H, self.B
        h, k, f = (self.hipF, self.kneeF, self.footF) if near else (self.hipB, self.kneeB, self.footB)
        bend = lambda u, a: 1 + .06 * B.fold * np.sin(u * 40 + np.cos(a) * 2) * np.exp(-((u - .52) / .12) ** 2)
        fw = unit(np.cross(k - h, V(0, 0, 1)))
        fw = fw if fw[0] > 0 else -fw
        calf = lerp(k, f, .36) - fw * H * .010
        self.limb([h, lerp(h, k, .4) + fw * H * .008, k + fw * H * .004, calf, f],
                  np.array([B.thigh * 1.12, B.thigh, B.knee, B.calf, B.ankle]) * H * bulk, mat, n=24, fold=bend)
        if wraps:
            tone = np.zeros((20, 14)); tone[2::4] = -1.2; tone[3::4] = .5
            self.limb([lerp(k, f, .16) - fw * H * .003, calf, lerp(k, f, .72), f], np.array([B.knee * 1.02, B.calf * 1.1, B.ankle * 1.35, B.ankle * 1.2]) * H * bulk, wraps, n=20, tone=tone)
        if greave:
            a, b = lerp(k, f, .1), lerp(k, f, .85)
            self.limb([a + fw * H * .006, lerp(a, b, .4) + fw * H * .004, b + fw * H * .004], np.array([B.knee * 1.1, B.calf * 1.16, B.ankle * 1.5]) * H * bulk, greave, n=10)
            self.m.ball(k + fw * H * .012, [B.knee * H * 1.05 * bulk] * 3, MAT[greave], tone=.4)
        self.boot(near, k, f, boot, shaft, bulk)

    def boot(self, near, k, f, mat, shaft, bulk):
        H, B = self.H, self.B
        L = B.foot * H
        air = self.P.get("air", 0)
        sh = unit(f - k)
        a = np.arctan2(sh[0], sh[1])                              # the shin's angle
        flat = 0. if (not air and f[1] > -H * .07) else np.clip(-a * .9 + (.35 if air else .15), -1.1, 1.1)
        if not air and f[1] <= -H * .07:
            flat = np.clip(-a * .8, -.9, 1.2)
        t = self.B.turn * (.55 if near else .25)
        d = V(np.cos(t) * np.cos(flat), np.sin(flat), np.sin(t))   # toe
        d = unit(d)
        r = B.ankle * H * bulk
        heel = f - d * L * .24 + V(0, H * .010, 0)
        ball = f + d * L * .42 + V(0, H * .014, 0)
        toe = f + d * L * .72 + V(0, H * .017, 0)
        u = V(0, 1, 0) if abs(flat) < .3 else unit(np.cross(d, V(0, 0, 1)))
        side = np.cross(d, V(0, 1, 0))
        self.m.tube([heel, f + V(0, H * .002, 0), ball, toe], np.array([1.15, 1.4, 1.5, .95]) * r, np.array([1.05, 1.5, 1.08, .72]) * r, MAT[mat], side, n=14, seg=14)
        # the sole
        self.m.tube([heel + V(0, r * .7, 0), ball + V(0, r * .55, 0), toe + V(0, r * .3, 0)], np.array([1.1, 1.42, .8]) * r, r * .3, MAT["dark"], side, n=8, seg=12)
        if shaft:
            a, b = lerp(f, k, shaft), lerp(f, k, .02)
            tone = np.zeros((12, 14)); tone[4] = -.9; tone[9] = -.9
            self.limb([a, lerp(a, b, .55), b], np.array([B.calf * 1.24, B.ankle * 1.42, B.ankle * 1.35]) * H * bulk, mat, n=12, tone=tone,
                      fold=lambda u, q: 1 + .05 * np.sin(u * 20 + q))
            q = unit(b - a)
            self.m.tube([a - q * H * .016, a + q * H * .018], np.array([1.45, 1.26]) * B.calf * H * bulk, None, MAT[mat], n=4, tone=.7, cap=.1)

    # ------------------------------------------------------------ cloth
    def skirt(self, mat="tunic", length=.2, flare=1.25, top=.93, folds=7, split=None, rag=0., tone0=0., bulk=1.):
        """what hangs below the belt, carried by the thighs"""
        H, B = self.H, self.B
        L = H * length * B.hemline; bulk = bulk * B.bulk
        an = np.linspace(0, 2 * np.pi, 56, endpoint=False)
        tF, tB = unit(self.kneeF - self.hipF), unit(self.kneeB - self.hipB)
        c0 = self.bp(top)
        rows, tones = [], []
        n = 14
        jag = self.rng.rand(56) * rag
        sw = self.P.get("swing", 0) * .5
        ax = []
        for d in (tF, tB):                                     # across each thigh, ahead of it
            q = V(d[1], -d[0], 0)
            ax.append(unit(q * V(self.fh[0], self.fh[0], 1) + V(0, 0, self.fh[2])))
        for i in range(n):
            v = i / (n - 1)
            back = V(-sw * L * .35 * v * v, 0, 0)
            w = smooth(v * 2)
            r0 = H * B.thigh * (1.02 + .42 * v) * flare
            k = np.cos(an * folds + 1.3) * .6 + np.cos(an * (folds * 1.7) + .4) * .4
            q = ((1 + .13 * B.fold * smooth(v * 1.3) * k) * bulk)[:, None]
            C_, S_ = np.cos(an)[:, None], np.sin(an)[:, None]
            leg = []
            for h, d, a in ((self.hipF, tF, ax[0]), (self.hipB, tB, ax[1])):
                c = h + d * L * v + back
                leg.append(c + (a * C_ + self.rh * S_) * r0 * q)
            way = self.fh * C_ + self.rh * S_ - V(0, .35, 0)
            g = ((leg[0] - leg[1]) * way).sum(1) / (H * .05)
            g = (1 / (1 + np.exp(-np.clip(g, -30, 30))))[:, None]
            p = leg[1] * (1 - g) + leg[0] * g
            waist = c0 + V(0, L * v, 0) + (self.fh * C_ * max(H * B.waist * .98, H * B.hip * .92) + self.rh * S_ * max(H * B.waist * 1.16, H * B.hip * 1.14)) * bulk
            p = lerp(waist, p, w)
            p = p - V(0, 1, 0) * (L * jag * v)[:, None]
            rows.append(p); tones.append(k * smooth(v * 2) * .7 + tone0)
        return self.m.grid(np.array(rows), MAT[mat], tone=np.array(tones), wrap=True)

    def belt(self, mat="leather", d=.9, w=1.08, buckle="gold", pouch=True, thick=.016):
        H, B = self.H, self.B
        c = self.bp(d)
        an = np.linspace(0, 2 * np.pi, 30)
        a, b = H * B.waist * 1.1 * w, H * B.waist * .95 * w
        ring = c + self.rc * (np.cos(an) * a)[:, None] + self.fcl * (np.sin(an) * b)[:, None]
        self.m.tube(ring, H * thick, H * thick * .7, MAT[mat], self.up, n=30, seg=8, caps=False)
        q = c + self.fcl * b * 1.04 + self.rc * a * .12
        if buckle:
            self.m.ball(q + self.fcl * H * .008, [H * .017, H * .018, H * .008], MAT[buckle], np.stack([self.rc, self.up, self.fcl]))
        if pouch:
            q = c + self.rc * a * .86 + self.fcl * b * .5 - self.up * H * .028
            self.m.ball(q, [H * .030, H * .032, H * .020], MAT[mat], np.stack([self.fcl, self.up, self.rc]), tone=.3)
            self.m.ball(q + self.up * H * .012 + self.rc * H * .004, [H * .032, H * .016, H * .021], MAT[mat], np.stack([self.fcl, self.up, self.rc]), tone=.9)
        # the belt's loose end
        q = c + self.fcl * b * 1.05 - self.rc * a * .1
        self.m.tube([q, q - self.up * H * .05 + self.fcl * H * .01, q - self.up * H * .1], H * .008, H * .003, MAT[mat], self.rc, n=6, seg=6, tone=.4)

    def cloak(self, mat="cloak", length=.80, right=.95, left=2.35, width=1., folds=8, rag=.05, swing=None, lift=0., top=.02, tone0=0., lining="lining", seed=3, shoulders=1.):
        """Hangs from the shoulders. right/left: how far round it reaches from the middle of the back, in
        radians. It is a fixed length of cloth: it swings, billows and folds but never stretches."""
        H, B = self.H, self.B
        sw = self.P.get("swing", 0) if swing is None else swing
        lean = self.P.get("lean", 0)
        L = H * length * B.drop
        C, R = 72, 30
        be = np.linspace(-left, right, C)
        rng = np.random.RandomState(seed)
        jag = np.interp(np.linspace(0, 1, C), np.linspace(0, 1, 19), rng.rand(19)) * rag + (rng.rand(C) - .5) * rag * .3
        ph = rng.rand(3) * 6
        s0 = self.bp(.0)
        a0, d0 = self.sw * 1.10 * shoulders + H * B.upper * 1.05, H * B.chest * 1.32
        rows, tones = [], []
        c = s0.copy()
        dv = 1 / (R - 1)
        t = self.t
        for i in range(R):
            v = i * dv
            ph_ = -lean * .55 * smooth(v * 3) + sw * 1.02 * smooth(v * 1.8) - sw * .22 * smooth((v - .55) / .45)
            ph_ += sw * .30 * np.sin(v * 5.2 - t * .22) * v
            e1 = V(np.cos(ph_), np.sin(ph_), 0)                        # across the cloth, forward
            dn = V(-np.sin(ph_), np.cos(ph_), 0)
            if i:
                c = c + lerp(-self.up, dn, smooth(v * 3.2)) * L * dv
            if v < .16:                                                 # over the shoulders
                q = np.sqrt(np.clip(1 - (1 - v / .16) ** 2, 0, 1))
                a, d = lerp(H * B.neck * 1.7, a0, q), lerp(H * B.neck * 1.7, d0, q)
            else:
                q = (v - .16) / .84
                billow = np.sin(np.pi * min(1, q * .85)) * min(1.2, sw) * .35
                a = lerp(a0, a0 * 1.12 * width * B.cloak, smooth(q)) * (1 + billow * .5)
                d = lerp(d0, d0 * 1.95 * width * B.cloak, smooth(q)) * (1 + billow * .6) * (1 - .25 * min(1, sw) * q)
            f = lerp(self.fcl, unit(e1 * self.fc[0] + V(0, 0, self.fc[2])), smooth(v * 3))
            r = self.rc
            k = np.cos(be * folds + ph[0] + v * .8) * .62 + np.cos(be * folds * 1.63 + ph[1] - v) * .38
            k = np.sign(k) * np.abs(k) ** .8
            amp = .17 * B.fold * smooth(v * 1.5 - .1)
            q = 1 + amp * k + .05 * sw * np.sin(be * 2.2 + v * 6 - t * .2) * v
            vv = (jag * smooth((v - .5) * 2)) * L
            p = c + r * (np.sin(be) * a * q)[:, None] - f * (np.cos(be) * d * q)[:, None] - dn * vv[:, None]
            low = -H * .012
            over = np.maximum(0, p[:, 1] - low)
            p[:, 1] -= over
            p[:, 0] -= over * .5
            rows.append(p)
            tones.append(k * smooth(v * 2.2) * .9 + tone0 - .4 * smooth((v - .8) / .2))
        P, T = np.array(rows), np.array(tones)
        part = self.m.grid(P, MAT[mat], tone=T)
        # the inside of it, a hair nearer the body
        n = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); n = unit(n)
        mid = P.mean(1, keepdims=True)
        s = np.sign(((mid - P) * n).sum(2, keepdims=True).mean())
        self.m.grid(P + n * s * H * .009, MAT[lining], tone=T * -.6 - .4)
        # a turned hem along the two front edges
        for j in (0, C - 1):
            self.m.tube(P[:, j], H * .0085, None, MAT[mat], n=R, seg=8, tone=.9, part=part, caps=False)
        return P

    def scarf(self, mat="scarf", r=1., loops=3, big=1.):
        H, B = self.H, self.B
        big = big * B.muffle
        an = np.linspace(0, 2 * np.pi, 34)
        for i in range(loops):
            k = 1.12 - i * .13
            c = self.neck + self.up * H * (.004 + .024 * i) * big + self.fc * H * .008
            a, b = H * (B.neck * 1.05 + .034) * k * big, H * (B.neck + .032) * k * big
            tilt = (.26 - .2 * i) * H * .05
            ring = c + self.rc * (np.cos(an) * a)[:, None] + self.fcl * (np.sin(an) * b)[:, None] - self.up * (np.sin(an + i) * tilt)[:, None]
            self.m.tube(ring, H * .021 * big * r, H * .025 * big * r, MAT[mat], self.up, n=34, seg=10, caps=False,
                        fold=lambda u, q, i=i: 1 + .16 * np.sin(u * 30 + q * 2 + i * 2), tone=-.35 * (i == 0))

    # ------------------------------------------------------------ heads
    def skull(self, mat="skin", jaw=1., nose=1., brow=True):
        R, ax = self.R, self.hax()
        if self.B.toy:                                                   # one ball, a jaw pushed into it, a nose set on
            p = self.m.ball(self.hp(.0, -.02), [R * .88, R * .94, R * .90], MAT[mat], ax, seg=28, rows=20)
            self.m.ball(self.hp(.30, -.48), [R * .56 * jaw, R * .44, R * .58], MAT[mat], ax, part=p, seg=24, rows=16)
            if nose:
                self.m.ball(self.hp(.98, -.20), [R * .17 * nose, R * .15 * nose, R * .20 * nose], MAT[mat], ax, tone=.3)
            return p
        p = self.m.ball(self.hp(-.04, .10), [R * .78, R * .86, R * .86], MAT[mat], ax)
        self.m.ball(self.hp(.26, -.42), [R * .52 * jaw, R * .54, R * .56], MAT[mat], ax, part=p)
        self.m.ball(self.hp(.46, -.72), [R * .24 * jaw, R * .22, R * .26], MAT[mat], ax, part=p)
        for s in (-1, 1):                                                # cheekbones
            self.m.ball(self.hp(.50, -.14, .40 * s), [R * .24, R * .2, R * .24], MAT[mat], ax, part=p)
        if nose:
            self.m.tube([self.hp(.80, .12), self.hp(.94, -.12), self.hp(1.02 + .06 * nose, -.24), self.hp(.86, -.32)], np.array([.08, .11, .15, .1]) * R * nose, None, MAT[mat], n=8, seg=8, part=p)
        return p

    def face(self, eyes=(1, 1), size=None, mouth=0., lid=.5):
        """eyes: her right (near) and left (far); 0 leaves one out"""
        R, ax = self.R, self.hax()
        size = (size or 1.) * self.B.eyes
        if self.B.toy:                                                   # two thumbed hollows, a bead in each
            for s, on in ((1, eyes[0]), (-1, eyes[1])):
                if on:
                    self.m.ball(self.hp(.74, .10, .38 * s), [R * .19 * size, R * .20 * size, R * .17], MAT["dark"], ax, seg=22, rows=14)
                    self.m.ball(self.hp(.88, .10, .38 * s), [R * .11 * size, R * .12 * size, R * .09], MAT["eye"], ax)
            return
        for s, on in ((1, eyes[0]), (-1, eyes[1])):
            if not on:
                continue
            c = self.hp(.72, .02, .36 * s)
            self.m.ball(c, [R * .20 * size, R * .16 * size, R * .16], MAT["dark"], ax)
            self.m.ball(self.hp(.80, .02, .36 * s), [R * .10 * size, R * .12 * size, R * .12], MAT["eye"], ax)
            self.m.tube([self.hp(.80, .20 * size + .03, .16 * s), self.hp(.86, .27 * size, .36 * s), self.hp(.70, .17 * size, .60 * s)], R * .06, None, MAT["dark"], n=7, seg=6)
        self.m.tube([self.hp(.80, -.52, -.17), self.hp(.88, -.52 + mouth * .06, 0), self.hp(.80, -.52, .17)], R * .042, None, MAT["dark"], n=6, seg=6)

    def eye_at(self):
        p = self.hp(.97, .10, .38) if self.B.toy else self.hp(.92, .02, .36)
        return [round(float(p[0]), 1), round(float(p[1]), 1)]

    def hood(self, mat="hood", size=1., rim=1.02, tail=1., point=1., drape=1., inner="dark", open_=1.):
        """An open shell round the head, its back drawn out into a long tail."""
        size, tail = size * self.B.hooded, tail * self.B.peak
        point = point * (.6 + .4 * self.B.peak)
        R = self.R * size
        A, Bn = 26, 40
        al = np.linspace(rim, np.pi, A)[:, None]                       # from the way she looks to the back of her head
        ph = np.linspace(0, 2 * np.pi, Bn, endpoint=False)[None]       # round it, 0 at the crown
        k = np.ones((A, Bn)) * 1.24
        back = smooth((al - 1.5) / 1.4)
        crown = np.clip(np.cos(ph), 0, 1)
        k = k + .10 * crown * (1 - back) + .32 * point * back * np.clip(np.cos(ph) * .7 + .3, 0, 1)
        k = k * (1 + .035 * self.B.fold * np.cos(ph * 5 + al * 3) * smooth((al - 1.2) / .8))
        x = np.cos(al) * 1.02 * np.ones_like(ph)
        y, z = np.sin(al) * np.cos(ph) * 1.02, np.sin(al) * np.sin(ph) * .88
        # below the chin it opens onto the shoulders
        dn = np.clip(-np.cos(ph), 0, 1) * drape
        P = self.hp(-.08, .06) + (self.hf * (x * k)[..., None] + self.hu * ((y - .22 * dn * np.sin(al)) * k)[..., None] + self.hr * (z * k)[..., None]) * R
        P = P + self.hf * ((.30 * crown * (1 - smooth((al - rim) / .7))) * R)[..., None] * open_
        tone = np.cos(ph * 5 + al * 3) * .5 * smooth((al - 1.2) / .8)
        part = self.m.grid(P, MAT[mat], tone=np.broadcast_to(tone, (A, Bn)), wrap=True)
        c = P.mean((0, 1))
        self.m.grid(c + (P[:16] - c) * .93, MAT[inner], tone=-1., wrap=True)
        e = np.concatenate([P[0], P[0][:2]])
        self.m.tube(e, R * .10, None, MAT[mat], n=Bn + 2, seg=8, tone=1.1, part=part, caps=False)
        if tail:
            sw = self.P.get("swing", 0)
            a = self.hp(-1.02 * size, .62 * size)
            d1 = -self.hf * V(1, 1, .4)
            q = [a - (-self.hf) * R * .5, a + unit(d1 + V(0, .1, 0)) * R * .55 * tail,
                 a + unit(d1 + V(0, .9 - sw * .7, 0)) * R * 1.25 * tail, a + unit(d1 * .9 + V(0, 1.5 - sw * 1.3 + .12 * np.sin(self.t * .1), 0)) * R * 2.0 * tail]
            self.m.tube(q, np.array([.85, .55, .32, .06]) * R, np.array([.8, .5, .28, .05]) * R, MAT[mat], n=14, seg=14, part=part,
                        fold=lambda u, g: 1 + .08 * np.cos(g * 4 + u * 5))
        return part

    def hair(self, mat="hair", side=-1, long=1., cap=True):
        """a sweep of hair over the far eye, and locks by the cheek"""
        R = self.R
        if self.B.toy:                                                   # three fat locks swept across the brow
            if cap:
                self.m.ball(self.hp(-.12, .26), [R * .90, R * .92, R * .96], MAT[mat], self.hax())
            for i, (r0, r1, f1, u1, w) in enumerate([(.55, -.05, 1.02, .42, .26), (.35, -.58, .86, .10, .28), (.62, .72, .74, .30, .20)]):
                r1 *= -side
                self.m.tube([self.hp(.35, .98, r0 * .5), self.hp(.86, .80, lerp(r0, r1, .4)), self.hp(f1, u1, r1)], np.array([.8, 1.1, .45]) * w * R, None, MAT[mat], self.hr, n=12, seg=12, tone=.4 - .4 * i)
            return
        if cap:
            self.m.ball(self.hp(-.10, .22), [R * .84, R * .88, R * .90], MAT[mat], self.hax())
        for i, (r0, r1, f1, u1, w) in enumerate([(.30, -.62, .70, -.62, .20), (.12, -.40, .90, -.40, .20), (.34, -.16, 1.0, -.02, .17), (.45, .22, .96, .30, .15), (.5, .62, .66, -.30, .13), (.2, -.80, .35, -.95, .2)]):
            r1 *= -side
            q = [self.hp(.30, .96, r0 * .6), self.hp(.80, .72, lerp(r0, r1, .4)), self.hp(max(f1, .86), lerp(.6, u1, .55), lerp(r0, r1, .8)), self.hp(f1, u1 * long, r1)]
            self.m.tube(q, np.array([.8, 1.15, .8, .08]) * w * R, np.array([.5, .5, .4, .06]) * w * R, MAT[mat], self.hr, n=12, seg=8, tone=[.0, .7, -.5, .5, .2, -.4][i])

    # ------------------------------------------------------------ arms and armour
    def haft(self, a, b, r, mat="wood", n=8, tone=None):
        return self.m.tube([a, lerp(a, b, .5), b], r, None, MAT[mat], n=n, seg=10, tone=tone)

    def plate(self, outline, o, x, y, thick, mat, inset=.6, tone=0.):
        """a flat plate cut to an outline, with bevelled edges"""
        if hasattr(self.m, "slab"):
            return self.m.slab(outline, o, x, y, thick, MAT[mat], tone)
        q = np.asarray(outline, float)
        x, y = np.asarray(x, float), np.asarray(y, float)
        z = unit(np.cross(x, y))
        c = q.mean(0)
        w = o + q[:, :1] * x + q[:, 1:] * y
        i = o + (c + (q - c) * inset)[:, :1] * x + (c + (q - c) * inset)[:, 1:] * y
        m = np.broadcast_to(o + c[0] * x + c[1] * y, w.shape)
        part = self.m.part()
        for s in (1, -1):
            self.m.grid(np.array([w, i + z * s * thick]), MAT[mat], part, tone, wrap=True, flat=True)
            self.m.grid(np.array([i + z * s * thick, m + z * s * thick * 1.02]), MAT[mat], part, tone, wrap=True, flat=True)
        return part

    def sword(self, length=.38, wide=.026):
        H = self.H
        r = H * self.B.hand
        d = self.wdir
        h = self.haF + unit(self.haF - self.elF) * r * .5 + V(0, 0, .2)
        k = unit(np.cross(d, V(0, 0, 1)) + V(0, 0, .25))
        self.haft(h - d * H * .052, h + d * H * .03, H * .010, "leather")
        self.m.ball(h - d * H * .060, H * .016, MAT["steel"])
        g = h + d * H * .034
        self.m.tube([g - k * H * .050 + d * H * .010, g, g + k * H * .050 + d * H * .010], H * .010, None, MAT["steel"], n=7, seg=8)
        tip = self.haF + d * H * length
        self.m.blade(g, tip, k, H * wide * self.B.arms_, H * .010, MAT["blade"], outline=[(0, .92), (.55, .82), (.84, .62), (1, 0)])
        return tip

    def shield(self, near=False, r=.150, face=False):
        H = self.H
        e, h = (self.elF, self.haF) if near else (self.elB, self.haB)
        n = unit(unit(h - e) * V(1, 1, 0) + V(.35, 0, .80))
        c = h + n * H * .034                           # held out before the fist, which it hides
        if face:                                       # strapped to the forearm, its front to whoever looks
            n = unit(unit(h - e) * V(.9, .9, 0) + V(.25, 0, 1.25)); c = lerp(e, h, .80) + n * H * .05
        x = unit(np.cross(n, V(0, 1, 0))); y = np.cross(n, x)
        R = H * r
        an = np.linspace(0, 2 * np.pi, 28, endpoint=False)
        ring = lambda q, z: c + n * z + x * (np.cos(an) * q)[:, None] + y * (np.sin(an) * q)[:, None]
        self.m.grid(np.array([ring(R, 0), ring(R * .8, H * .016), ring(R * .4, H * .03), ring(.01, H * .034)]), MAT["wood"], wrap=True)
        self.m.tube(np.concatenate([ring(R, 0), ring(R, 0)[:2]]), H * .013, None, MAT["steel"], n=30, seg=8, caps=False)
        self.m.ball(c + n * H * .034, H * .030, MAT["steel"])

    # ------------------------------------------------------------ for the foes and the townsfolk
    def carry(self, near, at, a=None):
        """puts a hand at a place given from its shoulder, the elbow where it has to be; a turns what it holds"""
        s = self.shF if near else self.shB
        e, h = ik(s, s + V(*at) if len(at) == 3 else s + V(at[0], at[1], 0), self.uarm, self.farm, V(-.5, .7, .5 if near else -.4))
        if near:
            self.elF, self.haF = e, h
            if a is not None:
                self.wdir = V(np.cos(a), np.sin(a), 0)
        else:
            self.elB, self.haB = e, h

    def pauldron(self, near, mat="plate", size=1., layers=3, spike=0.):
        H, B = self.H, self.B
        s, e = (self.shF, self.elF) if near else (self.shB, self.elB)
        u = unit(s - e) * .55 + self.up * .45
        out = self.rc * (1 if near else -1)
        u = unit(u + out * .35)
        x = unit(np.cross(u, V(0, 0, 1))); z = np.cross(x, u)
        r = H * B.upper * 1.75 * size
        for i in range(layers):
            c = s + u * r * (.42 - .42 * i) + out * r * .10 * i
            self.m.ball(c, [r * (1.08 + .05 * i), r * .62, r * (1.08 + .05 * i)], MAT[mat], np.stack([x, -u, z]), tone=.7 - .5 * i)
        if spike:
            c = s + u * r * .8
            self.m.tube([c, c + u * r * .8 * spike, c + u * r * 1.5 * spike + out * r * .2], np.array([.34, .18, .02]) * r, None, MAT["steel"], n=6, seg=8)

    def cuirass(self, mat="plate", chest=1.):
        H, B = self.H, self.B
        w = np.array([.98, 1.02, 1.0, .72]) * H * B.shoulder * chest
        d = np.array([1.05, 1.22, 1.15, .72]) * H * B.chest * chest
        ridge = lambda u, a: 1 + .10 * np.clip(np.sin(a), 0, 1) ** 6 * (1 if np.cross(self.up, self.rc) @ self.fcl > 0 else 0)
        self.m.tube([self.bp(.70), self.bp(.45, H * .008), self.bp(.22, H * .008), self.bp(.04)], w * np.array([.78, .96, 1, .8]), d, MAT[mat], self.rc, n=12, seg=28, fold=ridge, cap=.2)
        for i in range(3):
            c = self.bp(.72 + .08 * i)
            self.m.tube([c + self.up * H * .012, c - self.up * H * .02], np.array([.80, .84]) * H * B.shoulder * .98 * chest, np.array([1.0, 1.06]) * H * B.chest * chest, MAT[mat], self.rc, n=4, seg=24, cap=.1, tone=.4 - .5 * i)

    def tabard(self, mat="banner", length=.42, width=.62, rag=.12, seed=2, tone0=0.):
        """a strip of cloth down the front, over the belt and between the knees"""
        H, B = self.H, self.B
        R, C = 22, 16
        rng = np.random.RandomState(seed)
        jag = rng.rand(C) * rag
        w = self.sw * width
        x = np.linspace(-1, 1, C)
        sw = self.P.get("swing", 0)
        f = np.maximum((unit(self.kneeF - self.hipF)) * V(1, 1, 0) + 0, 0)
        ahead = max(0, unit(self.kneeF - self.hipF)[0], unit(self.kneeB - self.hipB)[0])
        rows, tone = [], []
        L = H * length
        body = self.torso * .92
        tot = body + L
        for i in range(R):
            v = i / (R - 1) * tot
            if v < body:
                q = v / self.torso + .06
                front = H * B.chest * lerp(1.25, 1.02, smooth(q)) + H * .012
                c = self.bp(q, front)
            else:
                q = (v - body) / L
                c = self.bp(.98, H * B.chest * 1.02 + H * .012) + V(ahead * L * q * .75 - sw * L * .15 * q * q, L * q * (1 - ahead * .35), 0) + self.fcl * H * .02 * np.sin(q * 3)
            late = max(0, (v - body) / L)
            k = np.cos(x * 6 + 1) * late
            p = c + self.rc * (x * w * (1 + .16 * late))[:, None] + self.fcl * ((k * H * .012) - (x * x) * H * B.chest * .22 * (1 - late))[:, None] - V(0, 1, 0) * (jag * L * late)[:, None]
            rows.append(p); tone.append(k * .8 + tone0)
        return self.m.grid(np.array(rows), MAT[mat], tone=np.array(tone))
