# New figures and scenery (looks to choose from)

Twenty-one ways to redraw the game, shown on Iris, the pikeman, the banner bearer and the drummer, and on one scene each of
Gray Hollow and the Red Kingdom. Nothing here is used by the game yet: the art in `godot/art` is unchanged.

Figures and scenery are built as solid shapes (`body.py`, `people.py`, `scenery.py`), posed from the art guide's own
keys, so every move keeps its ticks. A small C rasterizer (`raster.c`, built with `cc` on first use) turns them into
depth and light, and `looks.py` paints that in looks 1 to 6 and `free.py` in 7 to 12, which also have their own
light, weather and colors. `third.py` holds 13 to 18, grown from 7 to 11, and `shapes.py` their own kinds of village.
`clay.py` holds 19 to 21, made of clay or of felt and card: its own mesh with no thin edge, hand marks, and a soft lamp. Needs Python 3 with numpy and Pillow, Node and a C compiler.

    node dump-poses.js poses.json                       # Iris's and the bearer's moves, per tick
    KEEP=1 python3 staging.py OUT poses.json 1,2,3 both # draw the figures and scenes in those looks
    python3 sheets.py SHOTS PICTURES 2                  # overview, closer pictures and clips of round 1 to 4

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
| 7 Painted pixels | half the size | 6.2 |
| 8 Lamplight | half the size | 6.5 |
| 9 Thick oil | smooth | 6.6 |
| 10 Storybook | smooth | 4.7 |
| 11 Animated film | smooth | 6.9 |
| 12 Ink and wash | smooth | 7.3 |
| 13 Storybook in oil (9 and 10) | smooth | 4.3 |
| 14 Film under an oil sky (11 and 9) | smooth | 8.3 |
| 15 Storybook at night (10 and 8) | smooth | 4.0 |
| 16 Palette knife (9) | smooth | 5.5 |
| 17 Film by lamplight (11 and 8) | smooth | 5.7 |
| 18 Oil in pixels (9 and 7) | half the size | 6.0 |
| 19 Soft clay | smooth | 3.7 |
| 20 Dark clay | smooth | 5.2 |
| 21 Felt and card | smooth | 4.2 |

19 to 21 move like stop motion (`staging.cast(True)`): quiet poses and wind-ups stay for 8 or 12 ticks, while runs, cuts, parries and
strikes keep every step on its own tick, so nothing a player reads or hits has moved. Every held pose is pressed anew, so
the thumbprints shift from one to the next.

Iris, foes and bosses keep today's height. The drummer is 50 px tall instead of 34 (nothing hits him).
The scarf here is a stand-in; the game's own is simulated and has to be redrawn there.

One moon hangs in every open sky (`scenery.moon`, asked for by Forest on 2026-12-28): Gray Hollow's, full, 43 px in
radius, with the same seas and craters, tinted to the world. Looks 1 to 6 were drawn before that.
Gray Hollow keeps almost no color in any look (`free.hush`), and the Red Kingdom runs from wine to rose, never orange.
