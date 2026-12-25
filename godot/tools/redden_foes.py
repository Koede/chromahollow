"""Turns the war beasts' and the bolt thrower's near-black ink to the Red Kingdom's red. Run it from godot/ after
docs/studio/tools/bake-red.js (python3 tools/redden_foes.py). It only touches dark pixels, so running it again changes nothing."""
import glob

from PIL import Image

changed = 0
for f in sorted(glob.glob("art/beastr_*.png") + glob.glob("art/thrower_*.png")):
    im = Image.open(f).convert("RGBA")
    colors = im.getcolors(1 << 20)
    swap = {c: (84 + 3 * c[0], c[0] // 2, c[0] // 2 + 4, c[3]) for _, c in colors if c[3] and c[0] <= 45 and c[1] < c[0]}
    if swap:
        im.putdata([swap.get(p, p) for p in im.getdata()])
        im.save(f)
        changed += 1
print("reddened", changed)
