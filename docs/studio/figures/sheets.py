"""The pictures the looks are chosen from: python3 sheets.py SHOTS OUT [1 to 4, which round] (SHOTS as tests/tmp_looks.gd names them)"""
import sys
from PIL import Image, ImageDraw, ImageFont
S, O = sys.argv[1:3]
ROUND = int(sys.argv[3]) if len(sys.argv) > 3 else 1
NAMES = {0: "Today", 1: "Solid pixels", 2: "Big heads", 3: "Fine pixels", 4: "Painted", 5: "Pen and ink", 6: "Stained glass",
         7: "Painted pixels", 8: "Lamplight", 9: "Thick oil", 10: "Storybook", 11: "Animated film", 12: "Ink and wash",
         13: "Storybook in oil", 14: "Film under an oil sky", 15: "Storybook at night", 16: "Palette knife", 17: "Film by lamplight", 18: "Oil in pixels",
         19: "Soft clay", 20: "Dark clay", 21: "Felt and card"}
SETS = {1: (0, 1, 2, 3, 4, 5, 6), 2: (0, 3, 4, 7, 8, 9, 10, 11, 12), 3: (0, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18), 4: (0, 14, 11, 19, 20, 21)}   # the rounds; each keeps what it grew from
NEW = {1: range(1, 7), 2: range(7, 13), 3: range(13, 19), 4: range(19, 22)}
import glob
F = next(iter(glob.glob("/usr/share/fonts/**/DejaVuSans-Bold.ttf", recursive=True) + glob.glob("/nix/store/*/share/fonts/**/DejaVuSans-Bold.ttf", recursive=True)), None)
font = lambda s: ImageFont.truetype(F, s) if F else ImageFont.load_default(s)
BG, INK, DIM = (18, 18, 22), (245, 245, 245), (170, 170, 178)
shot = lambda n, sc, t=None: Image.open("%s/%s_%d_%03d.png" % (S, sc, n, (36 if sc == "red" else 0) if t is None else t)).convert("RGB")
flt = lambda n: Image.LANCZOS


def label(n):
    return NAMES[n] if n == 0 else "%d  %s" % (n, NAMES[n])


def overview():
    w, h, b = {1: (960, 540, 64), 2: (800, 450, 60), 3: (640, 360, 52), 4: (800, 450, 60)}[ROUND]
    o = Image.new("RGB", (w * 2 + 12, (h + b) * len(SETS[ROUND])), BG); d = ImageDraw.Draw(o)
    for i, n in enumerate(SETS[ROUND]):
        y = i * (h + b)
        d.text((16, y + 10), label(n), INK, font(32 if ROUND == 3 else 40))
        o.paste(shot(n, "gray").resize((w, h), Image.LANCZOS), (0, y + b)); o.paste(shot(n, "red").resize((w, h), Image.LANCZOS), (w + 12, y + b))
    o.save(O + ("/overview.png" if ROUND == 1 else "/overview-%d.png" % ROUND), optimize=True)


def crop(im, box, size):          # box in game pixels on the screen
    return im.crop([int(v * 5) for v in box]).resize(size, Image.LANCZOS)


def closer(n):
    W, g = 1500, 10
    cw, ch = (W - 2 * g) // 3, 440
    fw, fh = (W - g) // 2, 520
    gh = W * 9 // 16
    H = 84 + 2 * (44 + ch) + 60 + fh + 60 + gh + 20
    o = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(o)
    d.text((14, 14), label(n), INK, font(50))
    y = 84
    cells = [("standing", 104, 224), ("running", 12, 188), ("cutting", 40, 232)]
    for k in (0, n):
        d.text((14, y + 6), "Iris today: standing, running, cutting" if k == 0 else "Iris in this look", DIM, font(28)); y += 44
        for i, (_, t, cx) in enumerate(cells):
            hh = 100; ww = hh * cw / ch
            o.paste(crop(shot(k, "red", t), (cx - ww * .52, 68, cx + ww * .48, 68 + hh), (cw, ch)), (i * (cw + g), y))
        y += ch
    d.text((14, y + 16), "The pikeman's thrust and the banner bearer: today, and in this look", DIM, font(28)); y += 60
    for i, k in enumerate((0, n)):
        hh = 146; ww = hh * fw / fh
        o.paste(crop(shot(k, "red", 64), (384 - ww, 24, 384, 24 + hh), (fw, fh)), (i * (fw + g), y))
    y += fh
    d.text((14, y + 16), "Gray Hollow in this look, with the old drummer", DIM, font(28)); y += 60
    o.paste(shot(n, "gray").resize((W, gh), Image.LANCZOS), (0, y))
    o.save("%s/look-%d-%s.png" % (O, n, NAMES[n].lower().replace(" ", "-")))


def motion(n):
    w, h, b = 720, 405, 34
    fr = []
    for t in range(0, 132, 4):
        o = Image.new("RGB", (w, 2 * (h + b)), BG); d = ImageDraw.Draw(o)
        for i, k in enumerate((0, n)):
            d.text((10, i * (h + b) + 5), label(k), INK, font(22)); o.paste(shot(k, "red", t).resize((w, h), Image.LANCZOS), (0, i * (h + b) + b))
        fr.append(o)
    pal = fr[10].quantize(160, method=Image.MEDIANCUT)
    q = [f.quantize(palette=pal, dither=Image.NONE) for f in fr]
    q[0].save("%s/look-%d-%s.gif" % (O, n, NAMES[n].lower().replace(" ", "-")), save_all=True, append_images=q[1:], duration=67, loop=0)


if __name__ == "__main__":
    from multiprocessing import Pool
    overview()
    with Pool(4) as p:
        a = [p.apply_async(f, (n,)) for n in NEW[ROUND] for f in (closer, motion)]
        [x.get() for x in a]
