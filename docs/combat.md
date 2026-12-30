# Combat changes from the existing-features review

Rule from Forest: difficulty comes from reading the foe, never from tighter windows. Nothing here narrows a parry window; the plain cue still means "it lands 23 frames from now".

| Feature | Where | Numbers |
| --- | --- | --- |
| Guard that wears down | `sim.gd` `GUARD_BAR`, `_guard_blocks` | bar 90, an ordinary blow costs 30 (a foe may set `guard_cost`), empty = guard breaks and she staggers 52 frames (`shove` state, `broken`), comes out with half a bar. Mends only with the guard down, after 40 quiet frames, 0.35 a frame. A parry costs nothing. HUD bar under the hit marks. |
| Late dodge | `_late_dodge` | A hop where the blow lands in its first 8 frames: +24 guard and a 26 frame window where J lunges at the attacker (the axe has no answer: `free_sword`). |
| Axe breaks armor | `_turned_aside` | Foe spec `armor: n`: the sword glances, each axe hit cracks it, at 0 the armor breaks and the foe staggers. No foe on main has armor yet; the Red Kingdom's bulwark should. |
| Soft boss weakness | `_weak_extra`, spec `weak` | +25% from one other color's stance (keeper: red, bearer: blue), paid out as whole points through `weak_carry`. Never required. |
| Hollow mode | `hollow`, `set_hollow`, `max_hp()` | 3 hits instead of 5, parries do not mend. Optional, `H` on the pause card. |
| Cue shape and tone | `main.gd` `SHAPE_OF`, `_tone` | Shapes default on (F2 turns them off). Each color has its own shape and its own glint pitch. |
| Parry rhythm | `sim.gd` `RHYTHM_ORDER`, `_windup` | `Sim.world` 1 keeps the single cue. From 2, husks (spec `rhythm`) go in order single, delay, double, feint. Delay: a slow ring cue, +16 frames, then the plain cue. Double: two swings 30 frames apart, each with the plain cue (a parry drops the second). Feint: an X cue, a draw back, then the plain cue. `--world=2` tries it. Only husks vary so far. |
| Slow exit | `MIXED_EXIT`, `_wear` | Into a mixed color is instant; back to gray or a primary the shield waits 12 frames. |
| Color wheel | `color_wheel.gd` | Hold `O` (or the left trigger): the game runs one frame in 4. Stick or `Q`/`E` aims, release wears it, `1`-`4` wear a favorite, `Shift`+`1`-`4` store the aimed color. Timed chords are untouched. |

Tests: `godot --headless --path godot -s tests/test_combat.gd` (plus `test_sim.gd`, `test_colors.gd`).

Low and strong blows are not parried at all: see "Three answers, three signs" in `plan.md`.
