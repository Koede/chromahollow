# New figures and scenery (looks to choose from)

Six ways to redraw the game, shown on Iris, the pikeman, the banner bearer and the drummer, and on one scene each of
Gray Hollow and the Red Kingdom. Nothing here is used by the game yet: the art in `godot/art` is unchanged.

Figures and scenery are built as solid shapes (`body.py`, `people.py`, `scenery.py`), posed from the art guide's own
keys, so every move keeps its ticks. A small C rasterizer (`raster.c`, built with `cc` on first use) turns them into
depth and light, and `looks.py` paints that in one of the looks. Needs Python 3 with numpy and Pillow, Node and a C compiler.

    node dump-poses.js poses.json                       # Iris's and the bearer's moves, per tick
    KEEP=1 python3 staging.py OUT poses.json 1,2,3 both # draw the figures and scenes in those looks
    python3 sheets.py SHOTS PICTURES                    # overview, closer pictures and clips

`looks_shots.gd.txt` is the script that set the pictures into the game's own scenes: copy it to
`godot/tests/tmp_looks.gd` (git ignores that name) and run it with Godot.

| Look | Pixels | Heads tall |
| --- | --- | --- |
| 1 Solid pixels | as today | 5.7 |
| 2 Big heads | as today | 3.7 |
| 3 Fine pixels | half the size | 6.5 |
| 4 Painted | smooth | 6.9 |
| 5 Pen and ink | smooth | 8 |
| 6 Stained glass | smooth | 5.6 |

Iris, foes and bosses keep today's height. The drummer is 50 px tall instead of 34 (nothing hits him).
The scarf here is a stand-in; the game's own is simulated and has to be redrawn there.
