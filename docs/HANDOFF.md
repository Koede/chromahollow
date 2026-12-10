# Chroma Hollow — handoff (2026-12-09)

A snapshot for picking this project back up: what's decided, what's built, what's running, what's left. The living documents stay `README.md` (how to run it) and `docs/plan.md` (every decision, what was built from it, every guess, the open questions). This file is a map on top of them, not a replacement.

## Where things are

- Repo: `D:\Artificial Intelligence\claude-code\chroma-hollow`, git, branch `main`. Remote `origin` = `https://github.com/Koede/chromahollow.git`.
- **`origin/main` is far behind local `main`.** It was last pushed right after the new-moves round (commit `1dc272b`-ish). Everything since — the six-branch merge, the two polish rounds, the parkour-debug merge — is local only. Nothing has been pushed since. Push when asked, not automatically.
- The Godot project is `godot/`. Engine: `E:\Games\magicchill\_worktrees\godot-4.7.2\Godot_v4.7.2-stable_win64.exe` (or `_console.exe` for headless/CLI work; not on PATH).
- Design doc: `docs/Chroma_Hollow_GDD.pdf` (original pitch; largely superseded by `docs/plan.md`'s Decided table where they conflict — the table wins). Art picks: `docs/my-build.md`, `docs/studio/build.json`. Art configurator: `docs/pixel-guide.html` (rebuild with `node docs/studio/build.js` after touching `docs/studio/js/*.js`).
- **Never open or use the picture of Iris the user sent on 2026-12-08.** All art comes from the studio's own renderer.

## How work got organized (useful if you spin up more of this)

Early on, a "staging" convention (`sim_next.gd` / `main_next.gd` / `bot_next.gd` / `tests/test_next.gd`, promoted into the plain-named files by hand once checked) was used inside the single checkout. **That convention is retired.** Since the new-moves round, every piece of parallel work has instead been a **separate session, in its own `git worktree`, on its own branch**, working directly on the plain-named files, reporting back, then merged into `main` by the lead. That's the pattern to keep using. A worktree session's brief should always tell it: make your own worktree first (`git worktree add -b <branch> <path> HEAD`), work and commit only there, don't push, don't touch the main checkout.

Checking things has consistently been **headless and scripted, not played**: short `.gd` probes under `godot/tests/tmp_<role>_*.gd` that `preload` `res://sim.gd` (or `res://main.tscn`/`next.tscn` for the view), drive scripted input, and either assert on state or force a draw (`RenderingServer.force_draw()`, `get_viewport().get_texture().get_image()`) to produce frames read with the Read tool or built into contact sheets (`sheet.js`/`crop.js` in the scratchpad). This is explicit, repeated user feedback ("you can create new debug scripts that don't require playing through the game... this allows parallelizing tasks easier") — keep doing it. Probes and their `.uid` files get deleted when a task finishes; `.capture` (an old 9000+-frame recording) must never be touched; recorded frames get deleted after they're looked at (D: is nearly full).

## Current state of the build

- `main` HEAD: `16ce4d3` ("Merge parkour-debug..."). Working tree clean.
- Suite: `godot --headless --path godot -s tests/test_sim.gd` → **0 failed**, 220+ checks (count has moved around across merges; re-run to get the exact current number before trusting a written-down figure — `docs/plan.md` says 220, written before the parkour merge added more).
- Headless `--bot` runs from every start point of all three stages (gray, red, home) + the new debug `parkour` stage run clean, no script errors.
- Three real stages, played one after another, plus a non-stage debug course:
  1. **Gray Hollow** — now opens with a much longer village and an opening with Sable (rooftop race, a quiet wordless moment on the bell tower with the game's title fading over the moon, fighting the field husks together), then the yard/training/red-flash/pickup beat (now includes a silent sobbing scene before the axe pickup — **do not retime or soften the flash/dissolve itself**, see below), the ruins, the bell keeper, the final spark.
  2. **The Red Kingdom** — now fully monochrome red (ground/sky/backdrop/beasts/engines/every figure *except Iris*, who stays gray under a red sheen shader), the banner bearer painted fully/brightest red as "the thief of it all," new moves layered in (slide, 8-way air dash, vault, momentum, rising cut, pogo/plunge, air chain + axe chop, riposte, slide/dash attacks), re-tuned boss health (keeper 36, bearer 76) so the extra damage output doesn't shorten the parry lessons.
  3. **The walk home** — new third stage mode, gray Gray Hollow with red accents (roofs, doors, cloth, flowers, a red cloth now tied on the bell tower where she sat with Sable), ends there with no fighting.
  4. **`--stage=parkour`** — brand new, debug-only movement gauntlet (not a real stage, not in `docs/plan.md`'s Decided/Built tables, not reachable from normal play) for headlessly tuning/verifying slide/dash/vault/pogo/wall-kick chains without playing the real stages.
- Controls: J/left-click = sword, K = axe, L/right-click = parry (held past the window = a new "guard" that blocks but doesn't counter), Shift or `;` = hop/slide/air-dash depending on context, W/S or up/down = aim for the rising cut/plunge/air-dash, mouse added, full control table is in `README.md`.

## Everything decided, in order (full detail lives in `docs/plan.md`'s Decided table — this is just an index)

1. Gray Hollow's structure and training beats (locked from day one): training mid-stage, can't lose to Sable, bell-keeper mini-boss, wall-cling taught in the village, red flash ends training.
2. Lore: no color in the village before the flash; red = blood/devastation/anger, never fire (overrides the GDD's fire themes).
3. Five hits, mend every third clean parry, "if you fall" → last lantern, lose nothing.
4. **2026-12-09, in the order given this session:**
   - Longer village opening with Sable (race, quiet moment, fighting husks together) — **Sable is "he."**
   - Red Kingdom fully monochrome red except Iris (gray + red sheen); banner bearer brightest/fully red.
   - Taking the red keeps the Kingdom red (doesn't drain it); old blood stays.
   - Walk home with red accents, ending at the bell tower (moved there mid-session so the walk actually passes the real village, not just cottages near the yard).
   - Drained bearer/cloth: kept at a readable gray lightness, explicit exception to "no gray but Iris."
   - New moves (slide, air dash, vault, momentum, launcher/rising-cut, pogo/plunge, air chain+chop, riposte, slide/dash attacks) — **cancels stay "tight"** (only what's listed, nothing more; don't loosen this without being asked again).
   - W/S aim, only Space jumps; mouse controls added; sword held more sharply/pointed up; held guard; exit waits for the last war beast; keeper/bearer follow-up blows now survive a parry.
   - **Sable's death scene**: Iris kneels and sobs, silently, before picking up the axe (6–8s, no words/music) — this is a *new beat added after* the original flash/dissolve, not a retiming of it.
   - Cloak should flow more; scarf should respond to jumping, still naturally; later: cloak reads too triangular/flat while running, and looks like it's gaining mass as it billows (open, see below).
   - Parkour debug course + more dynamic/acrobatic movement feel — **explicitly clarified as debugging-only**, not game content.
   - Blue world planned (not built): Azure Drowned Cathedral, grief/flood story, tide-level play, mourner/pallbearer/bell-ringer/sea-thing foes, the weeping keeper boss, freeze-parry + ice-platform power, bell-ringer + ferryman survivors, monochrome blue look, ferryman route from the village's lake (already built, far-left scenery).

## A standing constraint from memory, worth restating because it could look contradictory

**Memory note `chroma-hollow-sable-death.md`: the user likes how *sudden* Sable's death is — don't add a long fall, fade, or extra animation to the death clip itself, and don't retime it when touching cloth/coat.** The newly-built sobbing scene is *additional*, *after* that flash/dissolve — it's Iris's own new state (`sob`), not a change to Sable's `die` clip or timing. Keep it that way: if anyone "smooths" or extends the flash/dissolve itself while polishing, that's a regression against explicit feedback.

## Session tree — what ran, what it did, what merged

All of these were separate Claude Code sessions, each in its own git worktree, each reporting back to the lead session. **All branches are now merged into `main`** (verified: 0 commits on any of them not already in `main`).

| Session / branch | Worktree | What it built | Status |
|---|---|---|---|
| `village-sable` | `E:/Games/magicchill/_worktrees/chroma-village` | Longer village, rooftop race, quiet moment, field fight beside Sable, Sable's death/sob/pickup scene, the lake+jetty | Merged |
| `red-home` | `.../chroma-hollow-red` | Red Kingdom ramp bake, walk-home stage, exit-waits-for-last-beast, follow-up-survives-parry rules | Merged |
| `red-boss` | `.../chroma-hollow-boss` | Fully red banner bearer, red sheen shader on figures, tower-top council scene | Merged |
| `cloth-flow` | `.../chroma-hollow-cloth` | Motion-driven scarf (`godot/scarf.gd`), softer lagging cloak | Merged |
| `tower-title` | `.../chroma-hollow-tower` | Game title fading over the moon during the tower sit | Merged |
| `axe-hold` | `.../chroma-hollow-axe` | The held-axe/sling/composure beat after pickup | Merged (by itself, mid-run — see note below) |
| `parkour-debug` | `.../chroma-hollow-parkour` | Debug-only movement gauntlet stage, crossfade fix for the air-dash sword snap | Merged just now (one real conflict in `sim.gd`'s airdash-end code, resolved by keeping both: the earlier `end_vy_side` fix *and* the new `dash_end` event) |

**Note on `axe-hold`:** this session was told to stop (its scene overlapped with `village-sable`'s sobbing/pickup beat) but had already committed work; it ended up merging itself into the main checkout mid-run while a separate automated merge-and-polish workflow was also running there. It resolved cleanly (verified: no conflict markers left, suite green) and was kept rather than reverted. If anything about the axe-pickup beat looks doubled-up or odd, this is why — check `git log -p` on `8e7fb59`.

Two merge/polish workflows then ran against the merged result:
1. **First pass** (`merge` → four "look" reviewers → `polish:code` + `polish:art` → `verify:last`): merged everything, rebaked all art, found and fixed about half its own list of visual rough edges (pits, bell, tower seat, bearer color, lake, held guard, several snap/pop fixes). Committed as `2fb05c6` and `8819a94`.
2. **Second pass** (narrower, targeting what the first pass left open): two more commits, `867ec71` (bell shading, calmer old blood) and `27468d8` (walk home now actually climbs through the real village, shorter hit-flash, red sheen extended to afterimages). **Its own final independent re-check (`verify:round2`) was started but stopped before producing any result** — it had not yet run when paused, so there's no fresh "what's still wrong" list from after these two commits. Worth re-running if you want a current picture rather than trusting the stale lists below.

## Known open issues (collected from the two polish passes' reviewers — may be partly addressed by the second pass's two commits, not independently re-verified)

**Likely still true:**
- The cape/cloak, while running, reads as a flat triangular fan rather than a rounded, air-pocketed billow, and looks like it's *gaining mass* as it billows rather than a fixed amount of fabric changing shape (likely cause, per the cloth-flow session's own diagnosis: hem-chain segments stretch past rest length with no length conservation in `cloakBack()`, `docs/studio/js/23-cloth.js`). **Diagnosed but not fixed** — the cloth-flow session was only asked to confirm the cause and told to stay idle otherwise; nobody has been told to implement the fix yet. This is the single clearest next action if you want visual work continued.
- Far council on the tower top uses off-ramp colors and reads small.
- Old blood has a visible seam/banding in places.
- Idle-to-run / run-to-idle and several air-move exits (cling→wall-kick, double-jump tuck, slide-jump) still pop/snap a whole pose in one frame rather than easing.
- Take-off/landing lack anticipation and ground-feedback dust in some cases.
- `docs/plan.md`'s own "Still open" list says "the sword snaps at the end of the air dash" — **this is now stale**, since the just-merged `parkour-debug` branch added a crossfade fix for exactly that. Needs re-verifying and the line removed/updated if confirmed fixed.

**Design questions, not bugs** (listed in `docs/plan.md` → Still open): can war beasts be spared; should white's shield-slash strike; should the hop cancel the axe; the tall-palisade-to-pit jump arc in the Red Kingdom (deliberately left for after the moves settled); no launcher target yet in the Red Kingdom; no slide-under gap in either stage; 8 rules of the new moves aren't pinned by a test; pad/controller input has never been tried (no controller available in this environment); sound has never been listened to; nobody has played any stage as a human.

## Immediate to-dos, roughly in priority order

1. **Re-run `verify:round2`-equivalent** (or just look at fresh frames) to get an honest, current "what's still wrong" list — the two lists above are from before the second pass's two commits and may double-count fixed things.
2. **Cloak shape/mass fix** — tell the cloth-flow session (or a fresh one) to actually implement its own diagnosed fix (conserve hem-chain segment length; add the "belly" bow it already described) rather than just having confirmed the cause.
3. Decide whether to push the large backlog of local commits to `origin/main` (and the still-unmerged — wait, now merged — branches) — ask before doing it, since nothing has been pushed in a long time and the remote is far behind.
4. Optionally prune the now-fully-merged worktrees (`git worktree remove <path>` for axe, boss, cloth, parkour, red, tower, plus the village one on `E:`) — harmless since every branch is fully merged, but hasn't been asked for, so left alone.
5. Update `docs/plan.md`'s "Still open" list for the air-dash-snap fix once re-verified, and refresh the stated test count (it drifts every time a session adds checks — just re-run the suite and copy the real number rather than trust what's written).
6. Everything else in `docs/plan.md` → "Next, in the order I would take them": a human actually plays all three stages (nobody has yet, controller untested), listen to and replace the placeholder sounds, pick looks for husks/keeper/Red-Kingdom creatures from the guide, settle the remaining "Still open" design questions, then start on the second color (blue world — fully planned above and in `docs/plan.md`, nothing built).

## Quick command reference

```
G="E:/Games/magicchill/_worktrees/godot-4.7.2/Godot_v4.7.2-stable_win64_console.exe"
"$G" --headless --path godot -s tests/test_sim.gd          # the whole suite
"$G" --headless --path godot --import                      # re-import after any art bake
node docs/studio/tools/bake.js                              # every bake script in order
node docs/studio/build.js                                   # rebuild docs/pixel-guide.html after touching docs/studio/js
```
Extras after `--` when running `main.tscn`/the exported game: `--stage=red`, `--stage=home`, `--stage=parkour` (debug only), `--at=<point>` (see README for the list per stage), `--bot`.
