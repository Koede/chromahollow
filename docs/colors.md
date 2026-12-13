# The color input system

The input side of the three-tier color system (the color-system doc). It is data-driven: the twelve colors are rows in `godot/colors.gd`, and a world does not touch the input to bring its color in.

## For a world: bringing a color in

1. Give the color when its boss falls: `game.grant("orange")` (a `granted` event fires). Until then the stick and keys report it as `locked`.
2. Read what she wears: `game.iris.stance` is a color id (`""` is gray). Give the stance its power where the rules look at `p.stance` (see how `"red"` and `"blue"` do).
3. Foes' blows carry a color id in `foe.color` (`""` is plain). Only gray and primaries parry (`Colors.can_parry`). A mixed blow counts as both its parents: `Colors.blow_matches(stance, blow)` is what the parry check asks, so a red or yellow shield answers an orange blow and a blue one is shoved.
4. Ask whether the way to a color has opened with `game.route_open("vermilion")` (per pair of parents: orange needs red and yellow; a tertiary needs its primary and its secondary). Use it to gate the world.
5. Restyle a color (name, placeholder `rgb`, what it needs) by editing its row in `colors.gd`. `Colors.rgb(id)` is what the ring and her eye use.

Color ids, in slot order from straight up: `red, vermilion, orange, amber, yellow, lime, green, teal, blue, indigo, purple, magenta` (vermilion is red-orange, amber yellow-orange, indigo blue-purple, magenta red-purple).

## The rules' side (`sim.gd`)

| | |
| --- | --- |
| `game.owned` | Dictionary of color id to true. `has_red` and `has_blue` are plain flags over it |
| `game.grant(id) -> bool` / `game.owns(id)` | give a color / ask |
| `game.route_open(id)` | the way to this color has opened |
| `game.step({"color": id})` | wear exactly this color; `""` is gray; no toggle. A color she does not own fires `locked` |
| `game.step({"orange": true})` | the old toggle, by color id (same key again goes to gray). `"red"` and `"blue"` work as before |
| `game.step({"gray": true})` | take the worn color off |
| events | `stance` (`color`), `locked` (`color`), `granted` (`color`), `no_parry` (`color`: the shield key in a mixed color) |

## The controls' side (`color_input.gd`)

`ColorInput.step(down: Array, stick: Vector2, stance: String) -> Variant` runs once per frame and returns `null` or the color id to wear (`""` for gray); pass it to the rules as `{"color": id}`.

- `down` is the ids of the primaries whose keys are down (a key tapped and let go between frames is still listed on its press frame). Keys are U red, I blue, P yellow (`Colors.KEY_OF`). O is free.
- A key press wears its primary at once. A second key while the first is held makes the secondary of the pair if it comes within `Colors.WINDOW` (6) frames, and the tertiary leaning toward the first key if it comes after that and within `Colors.LATE` (20) frames. One gesture makes one mix. If the gesture ends on the color she wore when it began, it asks for gray (so U again takes red off).
- The stick is twelve 30 degree slots, 0 straight up and clockwise. A flick that settles for `Colors.SETTLE` (2) frames in a slot picks that slot's color; a sweep across slots picks nothing, and a stick resting on an edge does not flicker (`Colors.HYSTERESIS`). The stick never takes a color off: the click of the right stick still goes to gray.
- `ColorInput.slot()` is the slot the stick points at, for the on-screen ring.

## The view (`main.gd`)

`_read_colors()` feeds `ColorInput` each physics frame from key events and the right stick and puts its answer in `pressed["color"]`. A placeholder ring (`_paint_ring`) shows the twelve slots for a moment after a color is asked for and while a key or the stick is down: bright if owned, dim if not, framed for the one she wears. Her eye shows the stance's `rgb`.

`--blue` and `--colors=red,blue,yellow,orange` grant colors from the start. The bot (`Bot.wear`, default `"red"`) puts on the color it is told to.

## Changes to what the old input did

- Blue's stick slot moves from left to lower left, as the color doc says; left is now indigo (locked until it is owned).
- The keyboard's O key no longer does anything (it was green). U, I and P are the color keys.
- A mixed color cannot raise the shield: the parry key does nothing in one (it fires `no_parry`).

## Tests

`godot --headless --path godot -s tests/test_colors.gd` covers the registry, the stick slots, the key chords (every pair, both orders, the 6 and 7 frame edges), the stick ring, the rules (ownership, picks, toggles, parry of mixed blows) and the bot. `tests/test_sim.gd` is unchanged apart from running as before.

## What the leaning mixed colors do (`godot/tertiary.gd`)

Vermilion, amber, lime, teal, indigo and magenta are offense stances: no parry, one power each (rust-cut, resin, spring, pull, lull and stars, flourish). A tertiary is wearable once it is owned and `route_open` for it. The table of numbers and the level keys they work on (`rusts`, `curtains`, `stars`, `rings`, `barges`) are in `docs/plan.md` ("The mixed colors: stances") and at the top of `tertiary.gd`. `--stage=tertiary_room` is the debug room for all six.

