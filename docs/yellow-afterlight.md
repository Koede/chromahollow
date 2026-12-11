# Taking the yellow, and the Afterlight (build slice 8)

What happens after the Vigil Keeper falls, from sections 8 and 9 of the design doc. Code: `_story_yellow`,
`take_spot`, `_take_yellow` and `green_open` in `sim.gd`; the road is in `godot/yellow.json` (made by
`tools/make_yellow.py`); the bot's part is `_plan`, `_stand_at` and `_turn_aim` in `bot.gd`; the proof is
`tests/test_afterlight.gd`.

## The take

Ninety frames after the fall the game walks her to the Keeper's body (`take_spot`, 50 px west of it), as it
walked her to the red banner, and she kneels (state `take`, the same one red uses). At 30 frames the yellow
leaves the cracked crown lens as drops of pale gold and crosses to her eye over 130 frames (`absorb` event,
`ABSORB_FRAMES`); then `grant("yellow")`, one more scarf stripe, her stance goes yellow (`yellow_returns`), and
24 frames later she rises and the roof opens (`daylight`). She is not done: the deck's east door (`g_deck`,
a gate with `"owns": "yellow"`) opens, and the road lies beyond it. A death after this brings her back to the
lantern past the door (lantern 12, the beat `afterlight`), with the Keeper still down.

## The road

East of the deck, one flat floor to x=6000 (the world widened from 4660). Three set-pieces and a door:

| x | What | What it shows |
|---|---|---|
| 4660 | the deck's door, then a lantern | the yellow is hers |
| 4836, 4860 | the old outer gate and its ring of dead glass (`s_a1`) | hold the shine (E) on the ring: no lamp reaches it |
| 5100 | an awake Cog | a clean yellow parry gives it 30 more frames of stagger |
| 5560, 5470, 5700 | an eye at the height of her chest, a wide lens up and ahead (`s_a3`), the court's gate | a yellow parry with the shield aimed up and forward turns its beam onto the lens |
| 5840 | green's half-gate: two lenses, `s_gy` and `s_gb` | her shine lights the yellow one for good; the blue one waits for blue's world |
| 5920 | the lamplighter, and the way out | she flashes once, then the dark, the name and the last card |

The ring and the court's lens are sparks (360 frames), so each gate stays open long enough to walk to it
(the same latch rule the tower keeps). The court's lens has a longer plate (`"half": 14`), so the aimed beam
forgives about 20 px of where she stands: the best spot is x=5390 on the road. Her own shine, aimed the same
way, lights it too: the doc wants the parry to be the clear way, not the only one.

Green's door is not a machine: `Sim.green_open()` is true only when both lenses burn. The blue lens has `"needs":
"blue"` (a socket key: it burns only for a color she owns, whatever beam reaches it), so here it never does, and a
diagonal or jumping shine cannot light it by accident. When blue's world gives her blue, the same shine will.
The door stands beside the way out and is never in it.

## The ending

Walking to x=5920 with the yellow ends the level: the lamplighter's `flash` (with `last: true`), then `exit`.
`main.gd` fades to the dark and shows THE GOLDEN SANCTUM, then YELLOW HAS COME BACK, then "R BEGIN AGAIN"
(`_paint_afterlight`, `_last_card`). The doc's map and "the way in" are not built (the map does not exist
yet), so this card is the last thing in the stage for now.

## The bot

It wears yellow once it owns it. Plan entries now have two more actions: `shine` (stand at x, face, hold E until
the socket burns) and `turn` (stand at x and wait for the eye; its shield is aimed by `_turn_aim`). The Cog is
fought like any other, and the bot lights green's yellow lens on the way out. From the deck's first step to the last
card it takes about 2,760 frames, from the road's lantern about 1,000, with no deaths.

## Left out

The way in (a short scene on the walk home, built with the map), the one shine-only secret per tier (section 9,
decided yes) and the lamplighter's hint above it, and the real art and sound (slice 9). The road is flat; the
doc's "takes her down" was a descent through the shaft, which this staircase tower does not have.
