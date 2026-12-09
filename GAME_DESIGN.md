# Chroma Hollow: Game Design Document

Dec 8, 2026

## Premise

Chroma Hollow is a difficult, parry-driven 2D action platformer about Iris, a girl born in a world of black and white who sets out to bring color back, and who must decide at the end what to do with all the color she has gathered.

The working idea began as a person born in a world of black and white, and grew into a Mega Man-style game: each world is themed around one color, and each boss hoards that color.

**Genre:** Difficult, timing- and parry-based action platformer and battler, with exploration, a dungeon-by-dungeon (world-by-world) structure like Mega Man, and a Metroidvania layer where restored color changes the map.

**Inspirations:** Mega Man (themed worlds, boss powers), Shovel Knight, Blasphemous, and Hollow Knight / Silksong (tone, difficulty, fragmentary storytelling, agile movement).

## World Structure

The game opens in a grayscale village, then branches into one themed world per color, Mega Man style. Beating a world's boss grants its color power, and restored color flows back into the map.

**Gray Hollow (tutorial).** Iris's home: a fading village and the ruins around it, almost entirely black, white, and gray. It teaches movement and wall-cling on the rooftops, gray and black attacks on the first few enemies, and the white parry, in a simple, low-stakes training session with Sable. A mini-boss, a husk guardian with big, readable swings, can cap the lesson. The stage ends when Iris finds the first spark of color, which opens the map to the first colored world.

**Chromarch worlds.** Each is a dungeon-world drained of one color, ruled by a Chromarch who hoards it. Proposed first set:

| World | Color | Theme and feel |
| --- | --- | --- |
| Crimson Foundry | Red | Lava, forges, aggressive enemies; fire dash power |
| Azure Drowned Cathedral | Blue | Water physics, slow and heavy combat; freeze water into platforms |
| Verdant Overgrowth | Green | Vines, poison, wall-climbing; grow vines to swing from |
| Golden Sanctum | Yellow | Light puzzles and mirrors; power dead machinery |

The full spectrum is in play beyond these: orange, purple, and the in-betweens such as teal or magenta, which can be secret or late-game worlds. Colors can also be mixed (see Combat), and mixed colors unlock their own abilities and hidden areas.

**Metroidvania layer.** Color literally returns to the map as you restore it. Earlier levels become newly navigable and secrets appear that were invisible in grayscale.

**Survivors and the hub.** Each world has one lingering survivor of that color's people. When you restore their color, they settle in a hub as a quiet shopkeeper or lorekeeper. The hub gains color as you progress and ends as the only colorful, lived-in place in the game, a payoff for the lonely stretches.

**Endgame.** The final stretch strips back to black and white, where the reason color was taken in the first place is revealed (see Final Boss and Endings).

## Combat and Stances

Combat is a difficult, timing- and parry-based battler (Sekiro meets Hollow Knight) layered on agile, comboable platforming. Colors work as stances you swap between mid-fight.

**Grayscale kit.** Iris is born into black and white, so these are her starting tools. Color is the upgrade on top.

| Stance | Role | Details |
| --- | --- | --- |
| Gray | Fast attack | Quick light attacks with the gray sword; fast and weak, no special effects |
| Black | Heavy attack | Slow, weighty swings with Sable's war axe |
| White | Shield slash and regular parry | The baseline parry: deflects any attack, but only deflects |

**Colored stances.** Colors split into two families.

- **Pure colors (red, blue, yellow and so on) are defensive stances.** This is where the colored parry lives. Enemy attacks carry a color. A matching-color parry deflects and counters with that element: red reflects a flame burst, blue briefly freezes the attacker. The wrong color only blocks and costs stamina.
- **Mixed colors (orange, purple and so on) are offensive stances.** They give aggressive combos and extra effects, but you cannot parry in them, so swapping into one is always a risk. Mixed colors do not parry two attack types at once; that idea was dropped in favor of this split.

Mixing is a major hook: combine red and blue and you get a purple ability, like a Mega Man weapon combo. Secondary colors unlock their own powers and hidden areas, so the map opens up as you combine what you have collected.

**Boss powers.** As in Mega Man, defeating a Chromarch grants its color: red gives a fire dash, blue lets you freeze water into platforms, green grows vines you can swing from, yellow powers machinery and solves light puzzles.

**Enemy design.** Each enemy carries a matching attack color, so reading the enemy's color and answering with the right stance is the core skill.

**Skill curve.** Early on you only land white parries. By late game you read an enemy's color and swap stances mid-attack.

**Combo flow.** Iris is very agile and combo-driven, closer to Hornet from Hollow Knight than a heavy Blasphemous knight. Gray light attacks chain into air combos, a dash can cancel out of a swing, and a well-timed parry opens a free combo window. Stance swaps are part of the chain: slash in gray, flick into red mid-combo for a fire finisher, and back out again. The skill ceiling is in the flow.

**Weapon swap.** Sable's axe is carried on Iris's back. Switching to the heavy attack means reaching back and swapping out the gray sword, which gives the heavy swing a beat of commitment before it lands.

## Iris, the Hero

Iris is a slim, agile, hooded girl born in the Gray. Her name nods to color without shouting it: an iris is part of the eye and also the rainbow goddess. The name is the secret.

**Look.** A small, slim figure in a short tattered cloak with wrapped hands and a long, trailing gray scarf. One eye is prominent and glowing under the hood. The other is hidden behind a fringe.

**The eye as built-in UI.** The visible eye changes color to match the power or stance Iris is using, so players read their stance at a glance: red eye for the fire stance, blue for the frozen, defensive one. The hooded eye is a standing mystery. It might open only in the final bloom, or when she is at her limit, and it would show a color nobody has seen yet. Iris never has to be the "correct" color; her true color is never spoiled ahead of time and is seen for the first time in the final frame.

**The scarf as a trophy record.** The scarf starts gray and adds a colored stripe for each Chromarch Iris defeats, in the order she beats them. Two players' scarves look different depending on their route, which suits screenshots and speedrunners. The scarf also flares out during dashes, and it picks up color as the world is restored.

**Movement.** Fast and light: a quick dodge-slide, a double jump, and a wall-cling that unlocks later. She is grounded but agile, built for flow and combos.

**Weapons.**

- A plain gray blade for quick gray attacks.
- A small round white shield for the parry.
- Sable's black war axe, carried on her back, for heavy black attacks. See Story for why it stays plain black.

**Companion.** Iris is a lone wanderer, but something keeps her company without really talking: a small gray creature, or a cracked paintbrush that hums when color is near. It reacts to the world with sounds and little animations, giving companion warmth without constant dialogue. Its final design is open.

## Story

**Setting.** Iris is born in the Gray, a world whose color was taken generations ago. Most people treat color as a myth or fairy tale. The tone is bleak and melancholy, with twisted enemies and sparse storytelling through ruins, item descriptions, and boss arenas, like Hollow Knight and Blasphemous. Iris is mostly alone. The story is fragmentary, pieced together from ruins and from what each survivor lets slip.

**Sable.** Iris's friend and sparring partner in Gray Hollow. The name was chosen because sable means black, so Sable is literally the dark to Iris's light, and it works for any gender. Sable carries a war axe and trains Iris in a low-stakes, play-like way instead of through text prompts.

**The tutorial.** The tutorial is simple and warm. Sable demonstrates the gray light attacks, the heavy black swing, and the white parry on Iris. In training, Sable is the one who uses the heavy axe attack on you: slow, readable overhead strikes that you learn to dodge and parry by facing them. Later, when Iris swings the axe herself, she uses the exact move she learned to survive.

**The gut punch.** Everything is going well, then the training music cuts to silence, a single red flash crosses the screen, and color casually takes Sable. There is no boss, no warning, no fight. Sable is truly gone. Iris instinctively tries to parry, but there is nothing to block. That helplessness is the game's opening statement about color: it is not something you can fight yet.

**The axe.** Sable's black war axe lies on the ground where Sable fell. Iris walks over and picks it up, with no words, just the quiet after the music cut out. It is the only thing she takes from the village, and it is the one explicit story beat about the axe. Iris carries it on her back, and every heavy swing is a memory of Sable. The axe never changes color. It stays plain black for the whole game, a constant in a world that keeps shifting colors around it.

**Motivation.** Color arrives for the first time as something violent that kills the person Iris loves. She chases the very thing that killed Sable, hoping to undo it. This gives her a heavy conflict about color, and it deepens the final choice, since releasing color means trusting it again.

**Why the Gray exists.** The Chromarchs were rulers who each hoarded a color and drained the land. The truth, revealed through the last Chromarch, is that the Gray is not a curse but a consequence of a war over color.

## Final Boss and Endings

**The last Chromarch is a grieving keeper, not a tyrant.** An alternate version was a tyrant called the Prism King, who fused every color into a blinding white-gold throne room. The tragic keeper is the chosen direction. They hoarded color to protect it from being fought over again, and the Gray was their desperate answer to a war that nearly destroyed everything.

**The fight.** The fight cycles through phases, each wielding a different color's attacks, so you must swap stances and parry correctly on the fly. The keeper uses every color out of fear, not greed. In the last phase they stop attacking and simply stand there, waiting to see whether you will really release the color or take it for yourself. The choice is the real final boss. All game, the player has been absorbing colors, so the game quietly tempts them to take it all.

**Release route (the true ending, where the world fully blooms).**

- Iris releases the color instead of absorbing it. The keeper dies, but willingly: they close their eyes and smile in gratitude, because they know the world is about to become a much more colorful place. Freeing the color is also forgiving them.
- Every zone Iris visited floods back one after another, a full-screen bloom while the music swells.
- The keeper fades into the first color to bloom, so the tragedy turns into peace.
- Releasing is meant to do something mechanically, not only play as a cutscene. One idea: each collected color leaves your kit one by one, so the last phase is played with only gray, black, and white, the starting tools, while color blooms across the map behind you. This is not locked in.
- The black returns too, and Sable becomes the black: the shadows, outlines, and depth in the world. Black was never an absence, it was always the thing holding color in place. The game never states this. Players feel it, and the only explicit beat is the earlier moment where Iris picks up the axe from where Sable fell.
- The last frame is the first time anyone sees Iris's own color, a tiny change such as her eyes or cloak. Her color is never named ahead of time.

**Keep-the-color route (undecided).** You can choose not to release the color. Options discussed:

- Iris becomes the new keeper. The world stays gray, but she carries every color inside her, and the final shot is her walking out into the Gray, the only color on screen her own, alone but glowing. It mirrors the first ending: one blooms the world, the other turns you into the thing you fought.
- A gentler version where Iris is not corrupted at all. She simply cannot bring herself to do it, and the game quietly lets her stay in the gray with the survivors, a cozy, incomplete ending.

Neither has been chosen.

## Open Questions and Next Steps

- [ ] Keep-the-color ending: new keeper, cozy stay in the gray, or another version.
- [ ] Release mechanic: what releasing the color does in play beyond the bloom (colors leaving the kit one by one is one idea).
- [ ] Iris's hidden eye: what color it shows and when it opens.
- [ ] Companion design: small gray creature or humming cracked paintbrush.
- [ ] The gray tutorial mini-boss: the husk guardian's design.
- [ ] Sketch the first colored world, which is the next planned step after the tutorial and hero.

**Decisions locked so far:** the grayscale kit (gray, black, white), pure colors as defensive stances and mixed colors as offensive stances, Iris as the hero, Sable and the axe, the grieving keeper, and the releasing ending with Sable as the black, left for players to feel.

## Design Journal: How the Idea Developed

This is the conversation in order, so every step and every idea that was tried is on record.

1. **Seed.** A video game about a person born in a world of black and white.
2. **First pitch.** Working title Hue. The hero was Wren, born in a city where everything, including people, is grayscale. Color was a forgotten myth that a ruling council said never existed.
3. **First mechanic.** Wren could see one faint color (red) that nobody else could perceive. Finding color fragments let her paint the world back to life, and color worked as a puzzle tool: blue freezes water into bridges, yellow powers dead machinery, red wakes sleeping creatures.
4. **First twist.** The world was drained on purpose, and each restored color also brought back the emotion tied to it, so the council's calm, controlled society started to crack.
5. **Genre pivot.** You wanted it to be like Mega Man, but with the feel of Shovel Knight, Blasphemous, or Silksong: a platformer of real difficulty, a battler, with different dungeons and worlds. The analogy: each themed Mega Man world becomes a different color.
6. **New working title.** Chroma Hollow. Each stage is a dungeon drained of one color, with a boss hoarding it. Beating a boss absorbs the color and grants a Mega Man-style power. Tone: bleak, melancholy, twisted enemies, sparse lore, color returning to earlier levels.
7. **More than three colors.** You noted there is more than blue, green, and red. The spectrum grew to orange, yellow, and purple, plus in-betweens such as teal or magenta as secret or late-game worlds.
8. **Color mixing.** Combining colors gives new abilities (red and blue make purple), and secondary colors unlock their own powers and hidden areas. You said this would be really cool.
9. **Final stretch idea.** A black-and-white endgame where you learn why the color was stolen.
10. **Combat direction.** A pretty difficult, timing- and parry-based battler, not just an exploring platformer.
11. **First parry idea (revised).** Each color gives enemies a matching attack color and you parry cleanly only with the right color equipped; mixed colors were first proposed as handling two attack types at once.
12. **Your revision.** You did not like mixed colors parrying two types at once. Instead, mixed colors are offensive attack stances, and primary (unmixed) colors are defensive stances. In a mixed stance you do not get a parry; you get something extra, such as a double attack.
13. **Grayscale kit.** I suggested gray as a neutral default with a double attack. You corrected it: gray is your fast attack, black is your heavy attack, and white is your shield slash and regular parry.
14. **Parry progression.** White parry is the baseline that colored parries improve on. White deflects everything but only deflects; a matching-color parry deflects and counters with that element.
15. **Story direction.** Born in the Gray, color was stolen generations ago, and color is treated as a myth. First pitched as a faint flicker of color in the hero's eyes that the village reads as a bad omen. The Chromarchs are old rulers who each hoarded a color. The Gray is a consequence, not a curse: the world was drained because people fought over color.
16. **Narrator and companion.** You asked me to elaborate on a lone wanderer, a companion, and mixes of these (see Rejected and Alternative Ideas). You chose a mix: a lone wanderer with a wordless companion, plus one lingering survivor per world who joins a growing hub.
17. **Ending.** The world fully blooms.
18. **Final boss.** First pitched as the Prism King, a tyrant. You asked what would be more tragic, and the grieving-keeper version was chosen.
19. **Choice and costs.** You asked whether the player would take the color. The keeper closes their eyes and smiles. Two routes: release the color (the keeper dies willingly, grateful) or keep it. You asked what the most poetic version of keeping it would be, and said you were unsure about it.
20. **Release should do something.** You wanted releasing the color to be a mechanic, not a cutscene. One idea: colors leave your kit one by one. Nothing locked.
21. **Hero.** Name direction: something that resembles color. Iris was chosen.
22. **Eyes.** You specified one very prominent eye and one hooded eye, and the visible eye changes color based on the power in use.
23. **Scarf.** You added that the scarf tracks which colors you scored first, a stripe per Chromarch in the order beaten.
24. **Movement.** Very agile and comboable, closer to Hornet.
25. **Tutorial and friend.** A simple tutorial in a village, training with a friend she must later get back to.
26. **The loss.** Color kills her friend, suddenly and truly: everything is going well, the music stops, and red casually takes them.
27. **The name.** Sable, chosen from Ash, Slate, Dove, Flint, and Sable.
28. **The axe.** Iris picks up Sable's war axe, carries it on her back, and swaps to it from the gray sword for heavy attacks. It never changes color.
29. **The black returns.** In the final bloom, black comes back and Sable becomes the black. It is left for players to feel, with the single explicit beat of picking up the axe.
30. **Training.** Sable uses the heavy attack on you in the tutorial.
31. **Design doc.** First delivered in chat, then expanded into this document.

## Rejected and Alternative Ideas

**Narrative approach (all three were discussed before the mix was chosen).**

- **Lone wanderer (Hollow Knight route).** Almost no dialogue; the story lives in ruins, item descriptions, and boss arenas. Lonely and atmospheric, and restoring color to a zone hits harder because nobody is there to explain it.
- **Companion (Shovel Knight or Hades route).** An old gray-haired cartographer who remembers color, or a talking brush or lantern, who reacts to each world you restore. It gives emotional beats and a lore channel but can dilute the melancholy.
- **Middle path.** Mostly alone, with one lingering character in each world, the last survivor of that color's people.
- **Chosen mix.** A lone wanderer carrying a wordless companion (small gray creature or humming cracked paintbrush), plus a survivor per world who joins the hub as a quiet shopkeeper or lorekeeper.

**Hero names considered.** Wren (a small bird in a big gray world), Ash, Pip, Hue, Iris, and pigment names Sienna, Indigo, and Ochre. Iris was chosen: both an eye part and the rainbow goddess, so it fits the eye and the idea that the name itself is the secret.

**Friend names considered.** Ash, Slate, Dove, Flint, Sable. Sable was chosen because it means black and works for any gender.

**Friend concepts considered.** A slightly older kid, or a gruff village guard who never believed in color but trains her anyway. Sable's final role is a close friend and sparring partner.

**Friend's fate.** Truly gone (chosen) versus maybe not. Truly gone was chosen, as a sudden gut punch with no boss and no warning.

**What was left behind after Sable's death.** A scrap of gray cloth or a wooden practice sword were floated. The axe was chosen instead.

**Final boss versions.**

- Tyrant: the Prism King, last Chromarch, who fused every color into a blinding white-gold throne room, with phases through every color and a final gray, desperate phase using Iris's own starting kit against her (fast gray flurries, heavy black slams, and white parries to break).
- Tragic keeper: chosen.
- Blend: starts as a tyrant and the truth comes out mid-fight.

**Mixed-color stance idea dropped.** Mixed colors parrying two attack types at once, replaced with mixed colors as offensive stances.

**Gray double attack dropped.** Gray as a neutral stance with a double attack, replaced with gray as the fast attack.

**Original hero premise changed.** A faint flicker of color in the hero's eyes (seen as a bad omen) became the eye that shows the current stance color. Wren as the hero and the council twist (drained on purpose, emotions returning with colors) were early ideas.

**Hero companion considered for the story.** Someone going with her versus someone she is trying to get back to. Trying to get back to was chosen, and then the loss made it impossible.

**Iris's eye color.** The idea that the eye might flicker with no color at all, or shift, or be a color you never quite name. Her own color is never revealed in advance.

## Quick Reference

**Stance families**

| Family | Examples | Parry? | Role |
| --- | --- | --- | --- |
| Grayscale | Gray, black, white | White only | Starting kit: fast attack, heavy attack, shield slash and regular parry |
| Pure colors | Red, blue, yellow | Yes, matching color | Defensive stance; deflect and counter with the element |
| Mixed colors | Orange, purple | No | Offensive stance; aggressive combos and extra effects |

**Color powers and themes**

| Color | World | Power ideas |
| --- | --- | --- |
| Red | Crimson Foundry | Fire dash; flame-burst counter; wakes sleeping creatures |
| Blue | Azure Drowned Cathedral | Freeze water into platforms; freeze the attacker on a parry |
| Green | Verdant Overgrowth | Grow vines to swing from; wall-climbing and poison theme |
| Yellow | Golden Sanctum | Light and mirror puzzles; powers dead machinery |
| Orange, purple, teal, magenta | Later or secret worlds | Mixed-color offensive stances and hidden areas |

**Characters**

| Name | Role | Key traits |
| --- | --- | --- |
| Iris | Hero | Agile, hooded, one glowing stance-colored eye, one hidden eye, scarf of beaten Chromarch colors |
| Sable | Iris's friend and trainer | Wields the black war axe; killed by a sudden red flash; becomes the black in the final bloom |
| The keeper | Last Chromarch | Grieving protector who hoarded color to prevent another war; dies willingly, smiling, if you release the color |
| Survivors | One per colored world | Last of their color's people; settle in the hub as shopkeepers or lorekeepers |
| Companion | Wordless | Small gray creature or humming cracked paintbrush |
| Husk guardian | Tutorial mini-boss | Big, readable swings that teach the white parry |

**Glossary**

- **The Gray:** the world drained of color.
- **Chromarch:** an old ruler who hoarded a color and drained the land.
- **Hub:** the place survivors settle, which gains color as you progress.
- **Release:** the choice to free the collected color instead of keeping it.
- **Gray Hollow:** Iris's home village and the tutorial stage.
- **Scarf:** Iris's trophy record of the Chromarchs she beat, in order.
- **The black:** the returned shadow and depth in the final bloom; it is Sable.

## Decision Log

Status key: **Locked** means you confirmed it. **Proposed** means I suggested it and you accepted the gist or have not objected. **Open** means undecided.

| Area | Decision | Status |
| --- | --- | --- |
| Genre | Difficult, timing- and parry-based platformer battler with exploration | Locked |
| Structure | Mega Man-style themed worlds, one per color, each with a boss hoarding that color | Locked |
| Inspirations | Mega Man, Shovel Knight, Blasphemous, Hollow Knight, Silksong | Locked |
| Title | Chroma Hollow (working title) | Proposed |
| Boss reward | Absorb the color and gain its power, like Mega Man | Locked |
| Spectrum | More than red, blue, green: orange, yellow, purple, plus teal and magenta in-betweens | Locked |
| Mixing | Combine colors for secondary abilities and hidden areas | Locked |
| Pure colors | Defensive stances where the colored parry lives | Locked |
| Mixed colors | Offensive stances with no parry | Locked |
| Gray | Fast attack | Locked |
| Black | Heavy attack | Locked |
| White | Shield slash and regular parry | Locked |
| White parry | Baseline that colored parries improve on | Locked |
| Colored parry | Matching color deflects and counters with its element; wrong color blocks and costs stamina | Proposed |
| Combat feel | Agile, comboable, closer to Hornet than a heavy knight | Locked |
| Stance swaps in combos | Swap mid-chain, such as gray into red for a fire finisher | Proposed |
| Dash | Can cancel out of a swing | Proposed |
| Parry reward | Opens a free combo window | Proposed |
| Narrative style | Lone wanderer with a wordless companion plus one survivor per world | Locked |
| Hub | Fills with survivors and gains color over time | Locked |
| Story delivery | Fragmentary: ruins, item descriptions, what survivors let slip | Locked |
| Ending | The world fully blooms | Locked |
| Final boss | Grieving keeper who hoarded color to prevent another war | Locked |
| Release route | Keeper dies willingly, smiling, eyes closed, grateful | Locked |
| Sable as the black | Black returns in the bloom and Sable is the black | Locked |
| Sable reveal | Left for players to feel, never stated | Locked |
| Explicit axe beat | Iris picks up the axe where Sable fell | Locked |
| Hero name | Iris | Locked |
| Friend name | Sable | Locked |
| Eyes | One prominent glowing eye that changes color with the stance, one hooded eye | Locked |
| Scarf | Gains a colored stripe per Chromarch in the order beaten | Locked |
| Look | Slim, hooded, trailing scarf, wrapped hands, short cloak | Proposed |
| Movement | Dodge-slide, double jump, later wall-cling | Proposed |
| Axe | Plain black, never changes color, carried on the back, swapped in for heavy attacks | Locked |
| Sable's death | Sudden and permanent: music cuts out, red flash, gone | Locked |
| Tutorial setting | Simple village tutorial, training with a friend | Locked |
| Sable in training | Uses the heavy axe attack on Iris | Locked |
| First colored worlds | Crimson Foundry, Azure Drowned Cathedral, Verdant Overgrowth, Golden Sanctum | Proposed |
| Keep-the-color route | New keeper, or cozy stay in the gray | Open |
| Release mechanic | What releasing does in play; colors leaving the kit is one idea | Open |
| Hidden eye | Color and when it opens | Open |
| Companion | Small gray creature or humming cracked paintbrush | Open |
