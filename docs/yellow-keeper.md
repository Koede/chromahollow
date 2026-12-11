# The Vigil Keeper (build slice 7)

The boss of the Golden Sanctum, from section 8 of the design doc. Code: `_think_vigil` and its
neighbours in `sim.gd` (search "Vigil"), the numbers in `FOES["vigil"]`, the figure in `main.gd`
(`_paint_vigil`), the bot in `bot.gd` (`_fight_vigil`, `_mirror_duty`), the proof in `tests/test_vigil.gd`.

## The deck

A flat deck 360 px wide (`arena` 4280 to 4640 in `yellow.json`), the Keeper on its dais in the middle. A
lantern stands at the left end. Stepping 34 px onto the deck starts the fight: the deck locks her in
(`locked`), the camera rises 34 px, the Keeper wakes. A death puts her at the lantern with the Keeper whole,
the halo gone and the mirrors as they began; the fight starts again when she steps out. When the Keeper falls the
deck unlocks and [the take and the Afterlight](yellow-afterlight.md) follow.

Two mirror pairs stand 138 px either side of the dais, a chest mirror 28 px up and a head mirror 56 px up.
All four start edge-on, so a beam passes straight through them.

## Its blows (all yellow: a gray or yellow parry turns them, a red or blue one is the wrong color)

| Blow | Cue | What it costs her | If she answers it |
|---|---|---|---|
| Slam | glint, then 23 frames | 2 hits | a parry staggers it 70 frames with the plates open (a slam she hopped back from leaves them open the first 30 frames of its recovery) |
| Halo | glint, 23 frames, rolls out 45 frames and back (90) | 1 hit | a parry sends it home at 1.25x: 6 damage and 100 frames reeling; she can jump or slide it |
| Beam | ring round the chest lens, 23 frames | 1 hit | see the mirrors |

The Keeper is a boss, so it is never dazzled. Its plates turn every cut but one made while it is staggered,
reeling (a halo or a beam) or in the open part of a slam's recovery.

## Phases (health 84)

| Phase | Health | It does | Rest between |
|---|---|---|---|
| Vigil | above 60% | slam, halo | 60 |
| Noon | 25% to 60% | slam and halo on one breath, then a beam from the side she stands on | 44 |
| Dusk | below 25% | double beam (two shots 40 frames apart), then slam and halo, then a beam | none |

## The mirrors: the second way to win

The beam fires toward her at chest height. A mirror pair set on her side sends it up to the crown lens (56 px
above its feet), which reels the Keeper 150 frames for 14 damage and costs her nothing. The left pair is set by
one sword cut on the chest mirror (to 1) and one rising cut (up and light) on the head mirror (to 3). The right pair
needs chest to 3 and head to 1: the axe and then the sword, or three sword cuts. A beam that passes through her
(she is in its first leg) is hers to take and does not count at the crown. A set pair on the wrong side does nothing.

## What the bot does

`vigil_mode` is "timing" (the default: parries slams and halos and cuts in the openings) or "mirrors" (sets the
left pair and stands behind it, parrying the halos). Timing wins in 1,400 to 1,800 frames taking up to 3 hits;
mirrors alone in about 3,750 frames, 0 deaths, 2 or 3 hits.

## First-guess numbers (tuning is slice 10)

Health 84, the slam open window of 30 frames, the halo's 100-frame reel and the beam's 150 are the doc's. Rest
lengths, the Keeper's steps toward her (36 px) and the halo's 3.6 px a frame are mine. The fight may feel quick
to a person; it has only been played by the bot.
