# The Golden Sanctum: the tower (build slices 5 to 8)

The tower is `godot/yellow.json`. It is generated: edit `godot/tools/make_yellow.py` and run
`python3 godot/tools/make_yellow.py`, not the JSON. The one-room debug level is `yellow_room.json`.
The design doc's section 9 has the intent; this page has what was built and why.

## Shape

The sim is a heightfield (a foe stands at `stand_y(x)`, a plateau is a block), so, as in the red
climb, the tower is a staircase that rises to the right. Four long floors, each joined to the next by
a lift that the floor below's main lamp powers.

| Floor | y | x | Rooms | Way up |
|---|---|---|---|---|
| Forecourt | 150 | 0 to 700, then two steps to 890 | 1A lamplighter's lamp and gate, 1B one mirror and a gate | lift LA at x=890, always powered |
| Reflectory | -130 | 922 to 2000 | 2A a chain of two mirrors, 2B the Cog hall, 2C the main lamp (mark 1) | lift LB at 2000 |
| Works | -330 | 2032 to 3100 | a conveyor against her, 3A a seized mirror and a slow socket, a cog and two pistons, 3C the main lamp (mark 2) | lift LC at 3100 |
| Lenswalk | -530 | 3132 to 6000 | 4A an eye's beam bent by one mirror, the moth hall, 4C the main lamp (mark 3) | the Oculus seal at 4260, open at three marks, then the Keeper's deck (4280 to 4640, [the fight](yellow-keeper.md)) and the road beyond it ([the Afterlight](yellow-afterlight.md)) |

Thirteen lanterns, left to right (the last is past the Keeper's deck). The six beats (`skip_to`) are lanterns 0, 3, 6, 8,
11 and 12 (the beat `keeper` is the deck's, `afterlight` the road's) and light the marks of the floors below.

## Rules this level settled

- **A hostile beam lights a socket** like any other (the Lenswalk bends a lens-eye's beam into a socket).
- **Small sockets go dark and mirrors go back when she dies; a main lamp never does.** So each room's
  puzzle must lie on the respawn side of the gate it opens: every gate has a lantern just past it, except
  3A's, whose relay needs the slow socket still lit (its lantern is just before the gate).
- **Lifts cycle** (`"cycle": true`): up, a rest of 120 frames, down, a rest, again, so one can always be
  met, even after a death with the main lamp already lit. Each shaft has a ledge 40 px under the pad's foot so
  a fall in is a short one. The bot waits at a lift's foot until the pad is down and resting.
- **The Cog wakes only on the frame its socket is lit while she is within 150 px.** Lit from further, it
  sleeps on. 2B is cut from 196 px away to let it sleep, or from nearer to fight it.
- **Moths feed on the beam as it would run with none of them on it** (`Light.free_beams`), so killing the
  front one lets the beam on to the next, and a death does not light the far socket for a frame.
- **Eyes, lamps and sockets hang within 100 px of their floor**: the camera shows 100 px over her feet. A test checks it.
- The tower is played without yellow (the Vigil Keeper gives it), so every parry here is a gray one.
- The tower ends at the road's end, after the Keeper and the take: `exit` is x=5920, past the lamplighter's place.
  Twelve lanterns up the tower and one more past the deck's door (the beat `afterlight`).

## What the bot does

`plan` in the level is a list of rooms, each with where it begins (`at`), where it is over (`past`), and its
actions in order: a **cut** (stand at x facing a way and swing until the mirror is going to the step asked)
or a **wait** (until a socket burns). `use` is where she then uses what she lit and `walk` the distance:
the test requires the spark's 360 frames to leave 180 for that walk. `test_tower.gd` proves each room
(dark at first, lit by the plan's mirrors, and of the 4 or 16 ways to set its mirrors only the right ones
light it), the cut spots (sword tip within 24 px of the right mirror and no other), the eyes, the moths,
the lifts, the beats, and the bot walking the whole tower, beating the Keeper and walking the road (about 7,000 frames), and finishing it again
after being struck down in the Reflectory, the Works, the Lenswalk and on the deck.

## Left out for now

Second routes, the turntable (the machine exists and is tested, no room uses it), shutters, the "cut it
after it locks" variant, the shaft-door shortcuts back down and the shine-only secret in each tier. The pictures are
plain blocks and outlines (slice 9).
