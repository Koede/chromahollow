# Chroma Hollow

Parry-driven 2D action platformer. Design doc: `docs/Chroma_Hollow_GDD.pdf`. Decisions made since, and what was built from them: `docs/plan.md`.

## Play

The game is the Godot 4.7 project in `godot/`. Import `godot/project.godot` in Godot and press F5.

| Key | Controller | Action |
| --- | --- | --- |
| A / D or arrows | Left stick or d-pad | Move, and aim (W / S or up / down aim the rising cut, the plunge and the air dash). W no longer jumps |
| Space | A | Jump, and once more in the air. Hold toward a wall to cling; jump kicks off it. Coming up just short of a ledge while holding toward it, she vaults it |
| J or left click | X | Gray sword (3-hit chain), in the air too. W + J: a rising cut that lifts husks. S + J in the air: a plunging cut that bounces off what it hits |
| K | Y | Black axe, once she has it. After a landed cut or a parry it needs no reach-back. In the air, a chop |
| L or right click | Right bumper | White parry: face the blow. Held on past the parry's 14 frames it becomes a guard: ordinary blows (not cloth, not red) are blocked with a small shove and no counter, and she creeps slowly; let go to drop it. After a clean parry, J answers with a lunge through the foe and K with a crushing axe |
| Shift or ; | B | Alone: hop back. With a direction: slide that way (J or K out of it are a sweeping cut or a spinning axe). In the air: dash in any of eight directions. Use ; if five quick Shift presses bring up Windows' Sticky Keys |
| U, I, P | Right stick: twelve slots | Colors (see `docs/colors.md`). U wears red, I blue, P yellow; the same key again goes back to gray. Two keys together (within 6 frames) wear the secondary of the pair (U + P orange, P + I green, U + I purple). Hold one key and add another a little later (7 to 20 frames) for the tertiary leaning toward the first (hold P, add I: lime; hold I, add P: teal). The stick picks a slot: red up, yellow lower right, green down, blue lower left, purple upper left, orange upper right, and a tertiary between each pair. Only colors she owns can be worn; mixed colors have no shield |
| | Click right stick | Back to gray |
| Hold O | Hold left trigger | The color wheel: time slows; aim with the stick or Q / E and let go to wear it (1 to 4 wear a favorite, Shift + 1 to 4 stores one) |
| Hold E | Hold left trigger | In the Golden Sanctum, wearing yellow: the shine (there the trigger is the shine, not the wheel) |
| Esc | Start | Pause. The pause card lists what she can do so far. On a controller, B also goes back to the game |
| Hold R | Hold Back | Begin this stage again (a single press does nothing) |
| F11 | Click left stick, while paused | Full screen |
| F2 | Left bumper, while paused | Also mark red blows with a shape, for anyone who cannot tell the colors apart |
| H, while paused | X, while paused | Hollow mode: three hits, no mending |
| | Right bumper, while paused | Rumble on or off |
| 1 to 4, Shift + 1 to 4 | D-pad, left bumper + d-pad | With the color wheel open: wear a favorite, or store one |

## Saving

The game saves itself when a stage begins, when it ends, and when the window is left or closed, and opens where it was. Inside a stage the place is not kept: she begins that stage again from its start, as holding R does, with every color she had before it. To start over, pause and hold K (Y on a controller) for three seconds; the list of endings seen is kept. Runs with debug flags and the tests neither read nor write the save (`user://save.json`, see `godot/save.gd`).

## What is here

Gray Hollow, the Red Kingdom and the short walk home play one after the other. From there Gray Hollow is the hub: its ways out lead to the blue, yellow, orange, green and purple worlds and the six leaning mixed colors, and then to the last keeper and the endings. A perfect run of each of the first two stages takes about a minute and a quarter; the walk home, about fifteen seconds. Running builds speed over a second; jumps, slides and wall kicks keep it. War beasts take it away, so no one can run past them.

Every blow asks for one of three answers, and each has one sign that every foe shares, told by its body and the ground, never by a drawn mark:

- **A glint (or a toll): parry.**
- **It sinks into a crouch and grit hops along the floor: jump.** No shield stops it.
- **It rears back and holds a beat: a strong blow. Hop, roll or air dash through it.** No shield stops it.

Jumping or dodging it rightly opens the foe as a parry does, lets J or K follow up (the lunge takes her to it, from the air too), gives her air dash back, and does what her worn color would do to a parried foe (a blue one freezes it). Gray Hollow teaches only the shield; past it husks, acolytes and scramblers take turns at the three. A second jump, a wall kick and a jump over a blow are somersaults; Shift with a direction is a roll (hold down to keep it a flat slide).

Every blow that can be parried is cued the same way: a glint on the weapon (or the bell's toll) 0.38 s before it lands. A shield raised 10 to 23 frames after the cue turns it aside. The bell keeper (worn down) and the planted banner bearer always follow their first blow with a second, parried or not.

### Gray Hollow

1. The village, with Sable. A lake and a jetty lie at its far left (scenery; Sable will have a use for them later). A shore lane first (a low wall and two sheds: he hops the wall and waits on each roof), then five roofs and the bell tower: Sable runs the roofs ahead of her and does each move first (jump, double jump, wall-cling), waiting past each hard spot and looking back until Iris has made it too; at the tower they sit side by side and look at the moon, and the game's name fades in and out over it. No fighting, and nothing is written.
2. The field: the first husks, which Sable fights beside her, turning every blow with the haft and cutting with the axe but leaving the last of each husk to Iris. A cut makes a husk flinch, at most once every 1.2 s; after that it comes on, and its knife glints before the blow.
3. Sable's yard: training, which opens with his arm held out across her way, a step back and the axe drawn. Sable turns her cuts aside with the haft, and swings the axe, whose edge glints before it lands. A blow only knocks her down; nobody loses. Nothing is written here: only if Sable has put her down twice without the shield ever going up does the shield's key show over her head.
4. After the third clean parry the music stops, and red takes Sable. Iris kneels where she stands and sobs, silent, head bowed, then goes to the axe, kneels and lifts it, keeps it in her hands a moment, slings it on her back and straightens before the player has her back.
5. The ruins, alone, with the axe. Two cuts flow straight into it, and a parry opens a husk for that string.
6. The broken court: the bell keeper. Its bell tolls before each blow lands, and a ring spreads from the bell for the same time, for anyone playing without sound. Sword and axe glance off the bell unless a parry has the keeper reeling. Half down, the bell splits and comes down twice.
7. The last tree and the first drop of red, which goes on ahead of her.

### The Red Kingdom

The whole kingdom is monochrome red, as Gray Hollow is monochrome gray: sky, backdrops, ground, beasts, engines and every figure but one in a ramp of reds from near-black blood to pale rose. Iris alone stays gray, under a red sheen from the environment's light (a view shader on the figures, switch `SHEEN_ON` in `main.gd`). The banner bearer is fully red, the brightest and most saturated red there is, as the thief of it. Warnings are a pale core with a dark rim, so none is a red on red. Red accents (war banners, red hints on the beasts) grow along the way.

**The battlefield (in progress, 2026-12-11).** Past the siege line the kingdom is one flat field, 6,000 px wide, held against nine waves (never more than three foes of a wave on their feet at once); the field's far palisade opens when the last wave is down, onto the banner bearer's line, then the gate and the run out to the last beast and the way out. Lanterns stand about 1,500 px apart across it, and falling in a wave brings that wave back from its start. The plan is the Claude Doc "Red Kingdom: the Climb" (its newest section, "the endless battlefield"). `godot/red.json` is written by `docs/studio/tools/gen-red-field.js` (edit that, then run `node docs/studio/tools/gen-red-field.js`). The stage is too wide for one picture, so its long pictures are cut into pieces (`writeStrip` in `bake-lib.js`); `bake-red-stage.js` paints it from `red.json`.

1. The beast keeper, and the first war beast: it rakes the ground with its head on her, then charges. Parry the horns, leap it, or let it run into a wall. Close up its horns glint and it tosses its head.
2. The trenches: a second beast, and a kennel sealed shut. A beast will not charge the wall under someone standing above it.
3. The siege line: two bolt throwers. A parried bolt flies back into the engine.
4. The tower, a pit, and a third beast. From the top of the tower the banner shows far off in its own red, with the bearer at its foot and three others in council (the blue, the yellow and the green thieves, each told only by the shade of red it is painted) who turn and walk off after a while.
5. The front: the banner bearer. The pole's head glints before a thrust: parry it. Before the cloth sweeps, a pale line runs along the ground under the bearer: the cloth cannot be parried, so jump it. Blades glance off the bearer unless it reels from a parry, plants its pole, or draws back after a blow.
6. She kneels at the fallen banner and the red comes to her: the first stripe on her scarf, the red stance, and the old blood shows again across the whole field: the soaked ground, the dead where they fell, blood down every wall. The kingdom stays red.
7. In red, the third cut of the chain is a slash that opens what is sealed: the gate ahead, and the kennel behind. A parry made in red leaves the attacker bleeding. Past the gate the last war beast wakes; the way out stays shut until it is down.

### The Drowned Cathedral

The blue world, after the Red Kingdom (`godot/blue.json`, 10,700 px). The ferryman rows her across the lake from the village jetty and the crossing teaches the ice: a blue cut low over water freezes a slab to stand on. In blue a parry freezes the attacker, who then stands as a step for a while. Every basin is a pit with a stone bed and a water level that moves: bells open sluices, the tide rises and falls on one clock, currents carry slabs, and falls pour in until a blue cut freezes them into walls.

1. Wing 1, eight rooms of water and ice: the crossing, the font, the twins, the well, the culvert, the step, the stair, the weep and the cistern.
2. Wing 2, the Nave. The veil: two mourners wailing across a wade (a wail is blue, and a blue parry freezes them). The bearers: a bell drains a deep nave, and a pallbearer waits past it with a coffin that turns the blade from the front (it costs two). The choir: a second tide, with a mourner on the high wall.
3. Wing 3. The belfry: three columns of tears fall on a clock, each marked on the floor 36 frames ahead, and the last bell-ringer tolls the hours for no one. The undercroft: a bell floods a dry basin, and she crosses it on three slabs to a mourner on the far shore.
4. The Altar: the Weeping Keeper (76 health). Blades glance off it unless a parry has it reeling: a blue parry freezes it for 110 frames, a white one staggers it for 60. Its slam is blue and costs two, glints 23 frames ahead and can be parried. Its wave runs along the floor (it lifts its arms 23 frames ahead; jump it, or freeze it with a blue cut, and the frozen wave is a step). Its tears are marked on the floor 36 frames ahead in a line with a column at her feet: step into the gap beside it. Below 50 health it weeps the tears too; below 25 the arena floods and she wades.
5. She kneels at the altar, the blue crosses to her eye (the scarf's second stripe), and the whole cathedral drains. The ferryman waits at the dock; walking onto it ends the stage.

### The walk home

A short walk back into Gray Hollow, still gray except for small red accents: roofs and doors, the bell tower's rope and a torn flag on it, washing across the lanes, flowers in the grass, berries on the last tree. She comes in where the spark was, at the far right end of Gray Hollow, and walks left the whole way home: past the yard, the ruins and the court, then up the village itself (its roofs, and the bell tower, climbed the same way she once wall-clung it with Sable) to a red cloth now tied on the tower, where they once sat. No fighting, no words: she stops, the cloth moves in the wind, and the last card comes.

Five hits of health, and a sixth once every secret is found (three in Hollow mode, always); every third clean parry gives one back. Dying returns her to the last lantern she passed, with nothing lost. A pit costs one hit and puts her back at that lantern.

### Secrets

Some places in worlds she already knows open only to a color she took elsewhere, with a move she already has. Once she owns the color, a few specks of it gather at the spot, with its shape in that color once she is near (each of the twelve has its own), and the raven goes and sits by it; before that nothing shows. One that is opened on foes shows only while enough of them are up, and a fall brings them back. Each holds one small thing, which goes home to Gray Hollow, and what she has found is saved the moment she finds it. There are 23; with all of them found the bell hangs whole in its tower again, tolls now and then, and gives her a sixth hit.

In Gray Hollow, once it is the hub: the first cottage's red door by the ruins (red, the third cut), the water at the foot of the bell tower (blue, any cut), and the dark window of the last house before the field (yellow, any cut).

In the Red Kingdom, three of them behind doors the red slash opens: the shed on the siege road holds a cold brazier (orange, the axe's line of flame) and a cairn (vermilion, the third cut); the torn playbill on the field has a straw dummy by it (magenta, four landed cuts in a row); and the foot of the watch tower is a seam (purple, the third cut).

In the Golden Sanctum, each floor has a dark lens that only her own light finds: hold the shine straight up in the Reflectory and the Works, and up at a slant in the Lenswalk. The wall behind the Reflectory's two acolytes opens when both are in amber's resin at once, the slab over the last road takes a lime spring and a second jump, and the half-gate at the road's end opens to her light on both its lenses (yellow and blue).

In the Drowned Cathedral: a crack at the foot of the wall past the cistern (green, the third cut), a seam past the second tide well (purple, the third cut), four stars up to a gallery over the bell-ringer (indigo), and an iron ring on the first pool's bank (teal, the third cut).

In the Verdant Overgrowth: a bough past the swing that takes a lime spring and a second jump, and a ring on the far lip of the swing's pit (teal, the third cut). In the Ember Hearth: a rusted hatch before the Hearthwarden's hall (vermilion, the third cut) and the wall of the market room, when two of its tenders are in resin at once (amber). In the Violet Hospice: five stars up to the Rotunda's dome (indigo), and the ward curtain in the entry corridor, which an ovation on the stitcher draws (magenta).

### Going back

A finished world is not offered again as a new one, but its color wakes the way back to it. In Gray Hollow, wearing gray, the ways lead to new worlds as before; wearing a finished world's color:

| Wearing | The way back |
| --- | --- |
| Red | Stand still on the ground at the last tree: the spark rises and goes ahead |
| Blue, purple | Wait at the end of the jetty: the ferryman comes with a lantern of that color |
| Yellow | The shaft of light in the field, and its stair |
| Orange | The embers across the court |
| Green | The vine up the last tree |

The world is quiet: its keeper is gone, what she solved is still solved, and ordinary foes are back. She goes home by the far end, or by standing still for three seconds where she came in (once she has been away from it, and not just after a fall that put her back there).

## How it is put together

- `godot/sim.gd`: the rules, with no drawing. Tuning numbers are at the top.
- `godot/level.json`, `godot/red.json`: the stages: walls, ledges, pits, who stands where.
- `godot/main.gd`: drawing, camera, sound, input.
- `godot/secrets.gd`, `godot/secrets_paint.gd`: the reopening secrets, their rules and their look. A level lists its own under `secrets`.
- `godot/quiet.gd`: a finished world on her return, and the way home from it.
- `godot/bot.gd`: plays all three stages by simple rules. The tests use it to prove each can be finished.
- `godot/art/`, `godot/audio/`: generated. Do not edit by hand.

The art is being redrawn in felt and card (picked 2026-12-29). Iris, Sable and Gray Hollow are done: `docs/studio/figures/README.md` says how they are made. The rest is still baked from the picks made in the art guide (`docs/pixel-guide.html`, recorded in `docs/studio/build.json`), drawn by the guide's own renderer, one frame per game tick. Things the guide has no picks for (war beasts, the bolt thrower, the banner) are shape models in `docs/studio/tools/models.js`, drawn with the same renderer. The far banner seen from the watch tower is drawn by the game, not baked.

    node docs/studio/tools/bake.js      # the pictures still in pixels: runs bake-foes.js, bake-red.js, bake-red-stage.js and bake-home.js
    node docs/studio/tools/sounds.js    # placeholder sounds
    python3 godot/tools/make_sounds_feel.py   # moving and fighting
    godot --headless --path godot --import

The last line matters: the game shows the imported copies, so a bake does not appear until Godot has re-imported (opening the editor does it too). `bake-red.js` takes one name prefix (`beast`, `thrower`, `bearer`, `herd`), and `bake-red-stage.js` and `bake-home.js` none. `bake-gray.js` holds the keys of Iris's, Sable's and Gray Hollow's moves, which the felt figures are posed from; it no longer paints. `bake-home.js` places the cloths the wind moves, from `level.json`. Everything in the Red Kingdom is repainted into its ramp of reds by `bake-lib.js` (`redden`), except Iris and the bearer, who have their own palettes. Iris's scarf is not baked: the game simulates it as she moves (`godot/scarf.gd`, from the neck points baked with each clip). After any change under `docs/studio/js`, rebuild the guide with `node docs/studio/build.js`.

Tests (the rules of all three stages, the bot's full run of each, and random key-mashing from every part of them):

    godot --headless --path godot -s tests/test_sim.gd

Extras when running the game, after `--`: `--stage=red` starts in the Red Kingdom, `--stage=home` on the walk home, `--at=yard` starts partway (Gray Hollow: `field`, `yard`, `ruins`, `court`, `spark`; the Red Kingdom: `trench`, `siege`, `tower`, `front`, `after`; the walk home: `court`, `yard`; the blue world, with `--stage=blue`: `crossing`, `font`, `twins`, `well`, `culvert`, `step`, `stair`, `weep`, `cistern`, `veil`, `bearers`, `choir`, `belfry`, `undercroft`, `altar`; the last keeper's hall, with `--stage=final` and `--colors=`: `stand`, the fight already won, to look at the endings), `--hub` starts in the hub (Gray Hollow with red taken; add `--colors=yellow,blue` to open more of its ways out), and `--bot` lets it play itself.

The earlier browser version (`index.html`, `src/`, `test/`) is kept for reference and is no longer the one to change.

## Not yet

- It has been played by the bot and by tests, not yet by a person. Every number (jump heights, enemy timing, health) is a first guess.
- No physical controller has been tried; the controller column is tested with simulated button presses only. PlayStation and Nintendo pads are recognised by name, and the prompts use their button names.
- Sound and music are generated placeholders. Nobody has listened to them yet.
- The other worlds' foes and bosses are baked sheets made from simple shape models (`docs/studio/tools/bake-foes.js`); their movement has not been judged in play.
- Light comes from the moon or the sun, and from a lit lantern when she is near one. Lighting that follows every lamp in the scene is not in.
- The 23 reopening secrets are checked by tests and by pictures of each one, not by a person playing them; what each holds and how it looks is a first guess.
- See `docs/plan.md` for everything that was guessed and is waiting on a decision.
