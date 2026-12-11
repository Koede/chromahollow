# The Golden Sanctum: looks and sounds (slice 9)

The world is one ramp of yellows, from near-black umber to pale cream, with no orange and no green anywhere
(`bake-lib.js`, `yellowen`). Iris stays gray under a yellow sheen from the same view shader that red uses.
The Keeper is the one saturated yellow in it. Previews: [color](yellow-preview.png), [grayscale](yellow-preview-gray.png)
(the forecourt-to-roof tiers, the Keeper's roof and the Afterlight).

## What is baked, and from what

`node docs/studio/tools/bake-yellow.js` paints `godot/art/yellow_*.png` and the `yellow` entry of `atlas.json`
from `godot/yellow.json`, so the pictures stand where the collisions are. It leaves every other atlas entry alone.

| Picture | What it is |
|---|---|
| `yellow_sky` | One tall gradient, bright at the roof and dark at the foot, with the great lens in it (a ring of glass with spokes). Laid over the camera's climb in `_paint_back_yellow`. |
| `yellow_far`, `yellow_mid` | Spires and an arcade in haze; behind them, the works: pipes, catwalks, wheels, hanging lamp cages. They slide at 0.22 and 0.5 across and 0.12 and 0.3 up. |
| `yellow_<hall>_dead`, `_lit` | Each hall's arcade, twice. The hall is the stretch of floor the level has (the ground, then each long plateau). Open arches show the works behind; glazed ones are lens windows; a cornice, a brass pipe with a dial, a dado of panels. The Lenswalk has a parapet of small lenses and spires with rings in place of a wall, and no spire stands in front of the Keeper's roof. |
| `yellow_mass_dead`, `_lit` | A 64 px tile of ashlar. Every solid, and the ground, is tiled from it (`_tile` in `main.gd`), so the stone is wherever the level's solids are. |

The game shows 384 by 216 on art made for 320 by 180, so the camera rests 36 px above the art's top: the bake and
`_paint_back_yellow` both use that (`REST_Y`).

## Dead and lit

"The level's light and dark are its state." Each hall's dead picture is drawn, and its lit picture laid over it with
the hall's own alpha (`hall_lit`). A hall wants `0.08 + 0.92 * (burning sockets / sockets)` where its main lamp counts
three times, so a hall whose main lamp is lit stays warm after its sparks have gone out. The alpha eases toward it over
`HALL_EASE` = 90 frames, so a lamp coming on is a slow brightening. When the Keeper falls, every hall wants 1.

Until then the checker shadows are off (the Sanctum is lit from several sides); after, they return.

## Placeholders that are still placeholders

- **Foes.** Ink silhouettes with a pale rim and one pale eye, drawn with shapes in `_paint_yellow_foe`, on a layer of
  their own (`tower_foes`): the actors' sheen shader ignores a shape's own color and paints it pale, which is why these were cream
  blocks before. A foe readying or delivering a blow, and the Keeper's halo, are on a second layer in front of her
  (`tower_front`), so nothing she has to read is hidden behind her figure. No baked sheets yet; the husks' rig does not have a
  model for them.
- **The Keeper.** Gold outlines on its dais (`_paint_vigil`), the crown lens bright while it can be cut.
- **Machines, mirrors, lamps.** Plain shapes; gates are tiled stone with a brass rim.

## The light, drawn as patterns

A puzzle beam is a 1 px line with single dots either side of it, alternating, every other pixel (`_dither_line`); a hostile beam
is a 6 px bar with an umber core, so the two differ by shape; a lit socket has a dotted ring turning slowly. Nothing blinks: a piston's warning is a steady bar, and the Keeper's staff glint is steady while it winds up.
The cues keep the rule the Red Kingdom set: a pale core in a double rim of the darkest umber (the censer, the Cog's steam
ring, the lens-eye's ring). The lens-eye's ring closes in steadily over the 23 frames; the moth's wings spread and stay
spread. No effect flickers faster than three times a second, and none lights the whole screen.

## Sounds

`docs/studio/tools/sounds.js` has the new ones at its end (nothing above them changes). All are arithmetic placeholders and
nobody has listened to them.

| Sound | When |
|---|---|
| `chime` | a socket lights (a fifth lower for a main lamp) |
| `chime_dull` | a socket goes dark |
| `tick` (soft) | in a spark's last 90 frames, every 15, so the light is heard running out |
| `hum` (loop) | while a puzzle beam runs, louder while she shines |
| `gears` (loop) | the machines near her that are running; full, all at once, when the Keeper falls |
| `clink`, `hiss`, `rise`, `flutter` | the acolyte's censer, the Cog's steam, the lens-eye's ring, the moth's wings, as each cue begins |
| `chimes` (loop, 14 s) | the music: slow sparse chimes over a low D; quiet in a dead hall, swelling in a lit one, stopping when the Keeper falls |

## Checks

`godot/tests/test_yellow_art.gd`: the halls follow the level's floors and each has a dead and a lit picture; every pixel
of every picture is a yellow of the ramp (hue 44 to 58 degrees; 250,000 pixels looked at), from near-black to pale; the lit
picture of each hall is much lighter than its dead one; a hall brightens when its own sockets burn and the others do not;
a hall changes by a small step per frame; no shadows until the Keeper falls; the sounds exist and the loops start and stop with
the stage.

The grayscale check of the design (the cue must still be the brightest thing near its foe) was done on screenshots of every
tier, as red's were ([grayscale preview](yellow-preview-gray.png)): the lens-eye's ring and the impact marks are the palest
things near their foes, and the ink foes and Iris read against dead and lit halls alike.
