"""Puts the looks into the game's own scenes: draws every figure and scenery layer a short scene needs, and
writes the list of who stands where on each tick for tests/tmp_looks.gd to paint in the running game.
    python3 staging.py OUT POSES.json [look ...]"""
import json, os, sys
os.environ.setdefault("OMP_NUM_THREADS", "1"); os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")   # the pool below does the sharing out
import numpy as np
from multiprocessing import Pool
from PIL import Image
import geom, looks, people, scenery, free, third, clay
from geom import V, smooth, curve

BOX = {"iris": (-72, -112, 156, 118), "pike": (-34, -70, 92, 74), "bearer": (-66, -128, 196, 132), "drummer": (-24, -58, 54, 61)}
STEP = 4


def cast(held=False):
    """[{tick, who: [[kind, clip, frame, x, y, facing]]}] for each scene. held: as stop motion has it, the quiet poses stay
    for 8 or 12 ticks; the run, the cut, the shield going up and the pike's strike keep every step on its own tick."""
    red = []
    q = lambda t, n: t - t % n if held else t
    for t in range(0, 132, STEP):
        if t < 28: i = ["iris_run", t, 2374 + 2.3 * t]
        elif t < 58: i = ["iris_light3", (t - 28) if t < 48 else 20 + q(t - 48, 8), 2438]
        elif t < 86: i = ["iris_parry", (t - 58) if t < 70 else 14 + q(t - 72, 8), 2438]
        else: i = ["iris_idle", q(t - 88, 12) + 2, 2438]
        def pike():
            if t < 32: return "rest", (q(t, 12) / 32.) % 1
            if t < 60: return "windup", q(t - 32, 8) / 28.
            if t < 68: return "strike", (t - 60) / 8. * .75 + .25
            if t < 92: return "recover", q(t - 68, 8) / 24.
            return "rest", (q(t - 92, 12) / 40.) % 1
        a, u = pike()
        red.append({"tick": t, "who": [["drummer", "rest", q(t, 12) % 132, 2380, 124, 1], ["bearer", "bearer_rest", int(q(t, 12) * 100 / 132) % 100, 2550, 124, -1], ["pike", a, round(u, 3), 2499, 124, -1], ["iris", i[0], i[1], round(i[2]), 124, 1]]})
    gray = [{"tick": 0, "who": [["drummer", "rest", 0, 1164, 150, -1], ["iris", "iris_idle", 8, 1056, 150, 1]]}]
    return {"red": red, "gray": gray}


def figure(kind, clip, f, B, D):
    if kind == "iris": return people.iris(D[clip]["frames"][f], B, f, tail=True)
    if kind == "bearer": return people.bearer(D[clip]["frames"][f], B, f)
    if kind == "pike": return people.pike(dict(a=clip, u=f, c=f), B, int(f * 40))
    return people.drummer(f / 132. * 2 % 1, B, f)


def trail(D, clip, f, B, box, k, scale):
    """the air a blade has just cut"""
    fr = D[clip]["frames"]
    idx = [i for i in range(max(0, f - 7), f + 1) if fr[i].get("trail")]
    if not fr[f].get("trail") or len(idx) < 2:
        return None
    a = []
    for i in [max(0, idx[0] - 1)] + idx:
        F = people.Fig(fr[i], 63.8, B, i)
        a.append(np.concatenate([F.haF + F.wdir * 13, F.haF + F.wdir * 63.8 * .385]))
    a = curve(np.array(a), 40)
    lo, hi = a[:, :3], a[:, 3:]
    w = np.linspace(0, 1, 8)[:, None, None]
    P = (hi * (1 - w) + lo * w).transpose(0, 1, 2); P[..., 2] = -30
    m = geom.Mesh(); m.grid(P, 1)
    G = geom.draw(m, box, scale, V(0, -1, 1))
    al = np.where(G["hit"], np.clip(G["w"], 0, 1) ** 1.3 * np.clip(1 - G["u"], 0, 1) ** .7, 0)      # new to old, edge to hilt
    fade = 1. if f - idx[0] < 6 else max(.15, 1 - (f - idx[0] - 5) / 8.)
    q = int(round(scale / k["px"]))
    al = looks.down(al, q) * .85 * fade
    if not k.get("smooth"):
        y, x = np.mgrid[0:al.shape[0], 0:al.shape[1]]
        al = (al > looks.BAYER[y % 4, x % 4]) * .9
    return al


def job(a):
    out, poses, n, kind, clip, f, face, sc, x, y = a
    name = "%s/%d/%s_%s_%s_%d.png" % (out, n, sc, clip, f, face)
    if kind in ("pike", "drummer"):
        name = "%s/%d/%s_%s_%s_%s_%d.png" % (out, n, sc, kind, clip, f, face)
    D = json.load(open(poses)) if job.D is None else job.D
    job.D = D
    k = looks.LOOKS[n]
    B = k["build"](kind)
    L = np.array(k.get("light", {}).get(sc, scenery.SCENES[sc]["light"])) * V(face, 1, 1)
    F = figure(kind, clip, f, B, D)
    if os.environ.get("KEEP") and os.path.exists(name):
        return name, F.eye_at()
    ss = k.get("ss", looks.SS); G = geom.draw(F.m, BOX[kind], k["px"] * ss, L, k.get("soft")); G["px"] = k["px"]; G["kind"] = kind; G["scene"], G["at"], G["face"] = sc, (x, y), face
    if k.get("held"):                                          # pressed again for every pose
        G["held"] = sum(ord(c) for c in clip) + int(f * 7)
    im = k["paint"](G, kind, L)
    if kind == "iris":
        tr = trail(D, clip, f, B, BOX[kind], k, k["px"] * ss)
        if sc == "red" and "scene" not in k:                  # the field's light on her
            v = im[..., :3].mean(-1, keepdims=True)
            im[..., :3] = im[..., :3] * (1 - .12 * v * np.array([0, 1, .92])) * np.array([1.03, .95, .95])
        if tr is not None:
            c = np.array([1, .93, .92]) if sc == "red" else np.ones(3)
            a0 = im[..., 3]; o = a0 + tr * (1 - a0)              # the cut lies behind her
            im[..., :3] = (im[..., :3] * a0[..., None] + c * (tr * (1 - a0))[..., None]) / np.maximum(o, 1e-6)[..., None]
            im[..., 3] = o
    if kind == "drummer" and sc == "gray" and "scene" not in k:                     # among gray people the red has only begun to come back
        g = im[..., :3] @ np.array([.3, .59, .11])
        im[..., :3] = im[..., :3] * .66 + g[..., None] * .34
    if face < 0:
        im = im[:, ::-1]
    Image.fromarray((np.clip(im, 0, 1) * 255).round().astype("uint8"), "RGBA").save(name)
    return name, F.eye_at()


job.D = None


def land(a):
    out, n, sc = a
    r = []
    for name, im in looks.scene(sc, n):
        p = "%s/%d/%s_%s.png" % (out, n, sc, name)
        Image.fromarray((np.clip(im, 0, 1) * 255).round().astype("uint8"), "RGBA").save(p); r.append(p)
    fx = []
    if "fx" in looks.LOOKS[n]:                                 # what drifts through the air in front of everyone
        for fr in cast()[sc]:
            p = "%s/%d/%s_fx_%03d.png" % (out, n, sc, fr["tick"])
            Image.fromarray((np.clip(looks.LOOKS[n]["fx"](sc, fr["tick"]), 0, 1) * 255).round().astype("uint8"), "RGBA").save(p); fx.append(p)
    return n, sc, r, fx


if __name__ == "__main__":
    out, poses = sys.argv[1:3]
    ns = [int(x) for x in sys.argv[3].split(",")] if len(sys.argv) > 3 else list(looks.LOOKS)
    what = sys.argv[4] if len(sys.argv) > 4 else "both"
    C = cast()
    man = {"box": BOX, "cast": C, "held": cast(True), "stop": {str(n): bool(looks.LOOKS[n].get("held")) for n in looks.LOOKS}, "eyes": {}, "land": {}, "fx": {}, "px": {str(n): looks.LOOKS[n]["px"] for n in looks.LOOKS}, "smooth": {str(n): bool(looks.LOOKS[n].get("smooth")) for n in looks.LOOKS}}
    if os.path.exists(out + "/cast.json"):
        old = json.load(open(out + "/cast.json")); man["eyes"], man["land"], man["fx"] = old["eyes"], old["land"], old.get("fx", {})
    jobs = set()
    for n in ns:
        C = cast(looks.LOOKS[n].get("held"))
        os.makedirs("%s/%d" % (out, n), exist_ok=True)
        for sc in C:
            for fr in C[sc]:
                for kind, clip, f, x, y, face in fr["who"]:
                    jobs.add((out, poses, n, kind, clip, f, face, sc, x, y))
    with Pool(4) as p:
        if what != "land":
            for name, e in p.imap_unordered(job, sorted(jobs, key=str), 4):
                man["eyes"][os.path.relpath(name, out)] = e
        if what != "figures":
            for n, sc, r, fx in p.imap_unordered(land, [(out, n, sc) for n in ns for sc in C]):
                man["land"]["%d_%s" % (n, sc)] = [os.path.relpath(q, out) for q in r]
                man["fx"]["%d_%s" % (n, sc)] = [os.path.relpath(q, out) for q in fx]
    json.dump(man, open(out + "/cast.json", "w"))
    print(len(jobs), "figures")
