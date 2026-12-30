extends RefCounted
## Game rules only: no nodes, no drawing.
## Timings are frames at 60 a second. Distances are art pixels: the screen shows 320 x 180.
## Each stage (walls, ledges, pits, who stands where) is read from its own json file, the same
## file its art is painted from.

const Light := preload("res://light.gd")   # the Golden Sanctum's beams, mirrors and sockets
const Colors := preload("res://colors.gd")
const Flame := preload("res://flame.gd")                      # the Ember Hearth: wicks and fires
const HearthMachines := preload("res://hearth_machines.gd")  # ... and what the flame works: gates, heat grates, tinder
const Veins := preload("res://veins.gd")       # the Violet Hospice: red and blue flows, sluices, valves, throats and gates
const Tertiary := preload("res://tertiary.gd") # the six leaning mixed colors: what each does, and the level objects they work on
const Swinger := preload("res://swing.gd")      # ropes grown from vines to swing over a gap (green)
const Raven := preload("res://raven.gd")   # the companion: a raven that mostly guides, and never speaks
const Survivors := preload("res://survivors.gd")   # the lingering survivor of each color, met in the world and settled in the hub
const Secrets := preload("res://secrets.gd")     # places that open to a color taken elsewhere, and what she has found in them
const Quiet := preload("res://quiet.gd")         # a world she comes back to: its keeper gone, what she solved still solved
const Finale := preload("res://finale.gd")       # the last keeper and the endings
const Hub := preload("res://hub.gd")           # Gray Hollow as the hub: the way out of the village to each world
const Machines := preload("res://machines.gd")   # what a lit socket wakes: gates, lifts, conveyors, turntables, pistons

const HOME_STOP := 30.0          # how near the red cloth she stops, on the walk home (on either side of it)
const STAGES := {"gray": "res://level.json", "red": "res://red.json", "home": "res://level.json",
	"blue": "res://blue.json", "parkour": "res://parkour.json",  # debug only: a movement gauntlet, never reached from play
	"orange": "res://orange.json",    # the Ember Hearth
	"yellow": "res://yellow.json",    # the Golden Sanctum
	"yellow_room": "res://yellow_room.json",    # its debug room: one lamp, one mirror, one socket, one gate
	"purple": "res://purple.json",
	"purple_room": "res://purple_room.json",  # its debug room: two small puzzles, one red and one blue   # the Violet Hospice, opened only once red and blue are both taken
	"tertiary_room": "res://tertiary_room.json",
	"vermilion": "res://vermilion.json", "amber": "res://amber.json", "lime": "res://lime.json",
	"teal": "res://teal.json", "indigo": "res://indigo.json", "magenta": "res://magenta.json",
	"final": "res://final.json",    # the last keeper's hall, reached from the hub (finale.gd)
	"green": "res://green.json"}    # the Verdant Overgrowth, opened only once yellow and blue are both taken

# --- how Iris moves ---
const RUN_SPEED := 2.3
const RUN_TOP := 2.9            # ... once she has run for MOMENTUM_BUILD frames
const MOMENTUM_BUILD := 60      # frames of running that take her from RUN_SPEED to RUN_TOP
const MOMENTUM_GRACE := 6       # frames she may stand holding nothing and still keep her speed
const CARRY_BLEED := 0.02       # how fast speed kept from a slide fades in the air, each frame
const GRAVITY := 0.31
const JUMP_VEL := -6.0          # about 55 px high
const DOUBLE_JUMP_VEL := -5.3   # about 43 px more
const COYOTE := 5               # frames after walking off an edge in which the ground jump still counts
const MAX_FALL := 6.6
const HALF := 5.0               # half her width against walls
const TALL := 40.0              # her height against walls
const CLING_SLIDE := 0.7        # how fast she slips down a wall she is holding
const WALL_JUMP_VEL := -5.6
const WALL_KICK := 3.0          # sideways speed off the wall
const KICK_FRAMES := 9          # frames before she can steer again

# The slide: Shift with a direction held, on the ground. She is low (SLIDE.tall) on frames low_from
# to low_to and safe from blows on safe_from to safe_to. Her speed is run speed plus a boost that is
# +boost up to frame boost_until, falls evenly to -boost at fall_to, then is rise_boost to the end.
# Over the whole slide the boosts sum to -1 px, so a slide never covers more ground than running:
# only the jump out of it gains.
const SLIDE := {"frames": 24, "boost": 0.8, "boost_until": 7, "fall_to": 17, "rise_boost": -1.1,
	"low_from": 2, "low_to": 20, "safe_from": 2, "safe_to": 14, "tall": 16.0, "min_speed": 1.6,
	"jump_from": 2, "cooldown": 8, "near_wall": 8.0}
# The air dash: once a jump, in any of eight directions, with gravity off for its frames. diag is
# the sideways part of every diagonal and the down part of a down diagonal; diag_up the up part of
# an up diagonal.
const AIRDASH := {"frames": 10, "speed": 5.0, "up": 4.0, "down": 5.0, "diag": 3.5, "diag_up": 2.8,
	"safe_from": 1, "safe_to": 5, "end_vy_up": -1.0, "end_vy_side": -0.6, "end_vy_down": 3.0}
# The ledge vault: coming up no more than `reach` short of a top, she pulls up over it. She rises on
# the first `rise` frames and steps `ahead` over the edge on the rest. Never with a lifted foe within
# `clear` px, which she would rather cut.
const VAULT := {"reach": 16.0, "frames": 10, "rise": 6, "ahead": 12.0, "min_vy": -1.5, "clear": 60.0}

# --- how she fights ---
const LIGHT := [
	{"startup": 4, "active": 4, "recovery": 11, "reach": 34.0, "damage": 1},
	{"startup": 4, "active": 4, "recovery": 11, "reach": 34.0, "damage": 1},
	{"startup": 7, "active": 5, "recovery": 18, "reach": 42.0, "damage": 2},
]
var ORANGE_LIGHT: Array = LIGHT.map(func(l: Dictionary) -> Dictionary:
	return l.merged({"recovery": int(l.recovery) - ORANGE_QUICK}, true))
const HEAVY := {"swap": 12, "startup": 36, "active": 6, "recovery": 24, "reach": 50.0, "damage": 6}
# The shield is up for `active` frames from the press, then she is held for `recovery` more.
# Its length is what lets a press as early as 10 frames after a cue still turn the blow (see CUE).
const PARRY := {"active": 14, "recovery": 14}
# Held past the window the shield becomes a guard: ordinary (uncolored, not cloth) blows are blocked with
# a small shove and no counter, she walks slowly, and it ends when the key is let go.
const GUARD := {"speed": 0.7, "shove": 1.8, "safe": 10, "min": 4}
# The guard wears down. Each blocked blow drains the bar by its weight (a foe's spec may set
# "guard_cost"; the default is `cost`, so three ordinary blows empty it). Empty, the guard breaks and
# she staggers for `stagger` frames with nothing in front of her; she comes out of it with half a bar.
# The bar only mends while the guard is down, after `delay` quiet frames. A parry never drains it:
# the parry stays the one free answer.
const GUARD_BAR := {"max": 90.0, "cost": 30.0, "delay": 40, "regen": 0.35, "stagger": 52, "after": 0.5,
	"late_dodge": 24.0}
# A hop that is only just in time (the blow lands in its first LATE_DODGE frames) is a late dodge:
# it gives back a slice of the guard bar and opens a short window in which J lunges at the attacker.
# Parry rhythm. In world one every blow keeps the one cue and the one gap (CUE). From world two a foe
# that has "rhythm" in its spec varies its swings in turn, and each variation announces itself:
#   delay   a slow cue at the usual moment, then the blow hangs DELAY_EXTRA frames longer; the plain
#           cue comes again CUE frames before it lands (a press at the slow cue is too early)
#   double  two swings, the second DOUBLE_GAP frames after the first, each with its plain cue
#   feint   a feint cue at the usual moment, the wind-up is pulled back with nothing landing, and a
#           whole real wind-up follows with the plain cue
# So the plain cue always means: it lands CUE frames from now. What changes is what comes before it,
# and that is read, not timed finer. The order is fixed (single, delay, double, feint, ...) so a
# pattern can be learned.
# Dropping out of a mixed color back to gray or a primary takes MIXED_EXIT frames before the shield
# will rise; going into a mixed color is instant. (Mixed to mixed is instant too.)
const MIXED_EXIT := 12
const DELAY_EXTRA := 16
const DOUBLE_GAP := 30
const RHYTHM_ORDER := ["single", "delay", "double", "feint"]
const WEAK_BONUS := 0.25   # a boss's soft weakness: this much more from the one color it is weak to
const LATE_DODGE := 8
const LATE_DODGE_WINDOW := 26
# The hop: a short safe step back, or (beside a wall, or out of a cut) a longer one the way she holds.
const DODGE := {"frames": 18, "speed": 4.4, "back_speed": 2.6, "safe_from": 2, "safe_to": 14, "cooldown": 12}
# In red, the third cut of the chain is the slash: the line that took Sable, hers now.
const SLASH := {"startup": 7, "active": 5, "recovery": 18, "reach": 64.0, "damage": 3}
# In purple the chain has four cuts. The third is the rend: the slash's own timing and reach, no more damage than an
# ordinary third cut, and it opens seams and nothing else. The fourth is a short extra cut after it.
const REND := {"startup": 7, "active": 5, "recovery": 18, "reach": 64.0, "damage": 2}
const PURPLE_LIGHT := [
	{"startup": 4, "active": 4, "recovery": 11, "reach": 34.0, "damage": 1},
	{"startup": 4, "active": 4, "recovery": 11, "reach": 34.0, "damage": 1},
	{"startup": 7, "active": 5, "recovery": 18, "reach": 64.0, "damage": 2},
	{"startup": 4, "active": 4, "recovery": 16, "reach": 40.0, "damage": 2},
]
const ENDING_DRAIN := 60          # the Matron is beaten: the troughs run dry this many frames on
const ENDING_SKY := 120           # ... and the skylight opens a hand's width
const LEDGER_WAIT := 240          # the orderly writes this long, then goes with her to the dock
const LINEN_DROP := 30           # the Matron's columns: frames from the pale mark on the floor to the cloth
const LINEN_HALF := 18.0         # ... and how far either side of its centre it covers
# --- the green stance (yellow and blue together: an offensive stance with no parry; vines, poison, wall-climbing) ---
# The chain keeps its three cuts, a little longer in the third. Every green hit that lands poisons: POISON_TICKS
# of 1 damage, one every POISON_EVERY frames, renewed (never stacked) by the next hit. A boss that glances the
# blade still takes poison it was given while it reeled. The third cut on the ground, near a seed, grows its vine.
const GREEN_LIGHT := [
	{"startup": 4, "active": 4, "recovery": 11, "reach": 34.0, "damage": 1},
	{"startup": 4, "active": 4, "recovery": 11, "reach": 34.0, "damage": 1},
	{"startup": 7, "active": 5, "recovery": 18, "reach": 56.0, "damage": 2},
]
const POISON_TICKS := 4
const POISON_EVERY := 36
const SEED_HOLD := 300           # a wet seed waits this long for the light (and a lit one for the water)
const BLOOM_REACH := 64.0        # a seed this near ahead of her (or 12 px behind) takes the third cut
const VINE_LIFE := 900           # a grown vine holds this long, then it withers and lets go
const VINE_WITHER := 90          # the last frames it is drawn dying (it still holds)
const VINE_UP := 1.4             # px a frame she climbs up it (the ledge vault wants less than 1.5)
const VINE_DOWN := 1.8           # ... and lets herself down
const GARDENER_FREEZE := 100     # a blue parry holds the Gardener this long, and a yellow one adds YELLOW_GLARE to the reel
const YELLOW_GLARE := 20
const BRUISE_TICKS := 240       # a purple hit marks a foe this long: the next hit on it from any stance deals double
const SHATTER_TIMES := 3        # a red slash on a frozen foe (in the Hospice) deals triple, and ends the freeze
# up + J on the ground: a rising cut. It reaches from 10 px below her feet to `up` above them, and
# lifts a husk that could flinch.
const RISING := {"startup": 5, "active": 5, "recovery": 16, "reach": 30.0, "up": 56.0, "damage": 1}
const LAUNCH_VEL := -5.5        # a lifted husk goes up about 46 px
const JUGGLE_VEL := -1.4        # ... and a sword cut in the air keeps it up beside her
const FOE_GRAVITY := 0.31
const DOWNED := 36              # frames a husk lies where it came down
const LAUNCH_DRIFT := 0.5       # px a frame a lifted husk drifts the way she faced, until cut again
# The chain in the air: quicker and shorter than on the ground. In red the third is the slash.
const AIR_LIGHT := [
	{"startup": 3, "active": 4, "recovery": 8, "reach": 30.0, "damage": 1},
	{"startup": 3, "active": 4, "recovery": 8, "reach": 30.0, "damage": 1},
	{"startup": 5, "active": 5, "recovery": 12, "reach": 36.0, "damage": 2},
]
const AIR_SLASH := {"startup": 5, "active": 5, "recovery": 12, "reach": 64.0, "damage": 3}
const AIR_HANG := 10            # frames a landed air cut holds her where she is
const AIR_CUTS := 3             # air cuts in one time off the ground
# down + J in the air: the blade points down, from `above` her feet to `below` them and `reach`
# either side. Over floor the fall is driven (at least `fall`); `drift` frames of its 0.9 drag are
# the farthest she can still slide sideways, which decides that (see _start_plunge).
const PLUNGE := {"startup": 3, "active": 20, "recovery": 10, "land": 8, "fall": 4.0, "reach": 12.0,
	"above": 4.0, "below": 22.0, "damage": 1, "drift": 10.0}
const POGO_VEL := -5.6          # thrown up off what the plunge struck: about 48 px
# K in the air: the axe raised (with a reach-back unless linked), then driven down at `fall` until
# the floor. Falling it reaches fall_behind to `reach` across and `below` up and down; landing it
# strikes `behind` to land_reach for `land` frames, then `recovery`.
const CHOP := {"swap": 8, "startup": 6, "fall": 7.5, "land": 3, "recovery": 18, "reach": 34.0,
	"below": 30.0, "land_reach": 44.0, "behind": 16.0, "fall_behind": 12.0, "damage": 5}
# After a clean parry, J: a lunge through the foe that always lands on it if it stands within
# `range`, ending `pass` beyond its far side (or `plain` px forward with nothing to go through).
const RIPOSTE := {"startup": 3, "active": 6, "recovery": 14, "range": 120.0, "pass": 16.0, "plain": 36.0,
	"reach": 30.0, "damage": 3}
# ... and K: the axe from the shield, stepping in up to `step` px a frame to stand `close` short of it.
const CRUSH := {"startup": 10, "active": 5, "recovery": 22, "reach": 50.0, "close": 24.0, "range": 120.0,
	"step": 10.0, "damage": 8}
const SLIDE_CUT := {"startup": 2, "active": 6, "recovery": 12, "reach": 36.0, "damage": 2, "drag": 0.90}
const SLIDE_SPIN := {"startup": 4, "active": 10, "recovery": 18, "reach": 40.0, "behind": 30.0, "damage": 5, "drag": 0.93}
const DASH_CUT := {"startup": 2, "active": 6, "recovery": 10, "reach": 36.0, "damage": 2, "drag": 0.85}
const DASH_SPIN := {"startup": 4, "active": 10, "recovery": 14, "reach": 40.0, "behind": 30.0, "damage": 5,
	"drag": 0.90, "gravity": 0.15}

# The yellow stance (see the Golden Sanctum's design doc, sections 4 and 6). The shine is held: a
# puzzle beam leaves her shield for at most `max` frames, then the shield cools for `cool`; she walks
# at `speed` of her pace meanwhile and can neither cut, parry, slide nor dash.
const SHINE := {"max": 180, "cool": 60, "speed": 0.5}
const DAZZLE_FRAMES := 150      # a clean yellow parry leaves the attacker blind this long, after its stagger
const DAZZLE_SPEED := 0.5       # ... walking straight ahead at this share of its speed
const COG_EXTRA_STAGGER := 30   # an eyeless foe cannot be blinded: its stagger is this much longer
const TURNED_DAMAGE := 3        # a beam turned back hurts a foe it meets this much, as a bolt turned back does
const BEAM_FRAMES := 20         # how long a hostile beam lasts, when its maker does not say
const COG_WAKE_RANGE := 150.0   # a cog wakes when its socket lights while she is this near: lit from afar, it sleeps on

const JUMP_BUFFER := 6          # a press made a little early still counts
const PARRY_BUFFER := 8
const DODGE_BUFFER := 6
const ATTACK_BUFFER := 6        # ... the sword and the axe too: out of a hop, a missed parry, a knock-down
const HURT_FRAMES := 24
const SHOVE_FRAMES := 16        # thrown back by a blow she blocked in the wrong color
const SAFE_AFTER_HURT := 40
const FREE_WINDOW := 30         # after a parry, J or K answers it (the riposte) for this long
const LINK_WINDOW := 14         # ... and for this long after a cut that landed has finished the axe needs no reach-back
const CHAIN_WINDOW := 12        # a cut pressed this long after a first or second cut has ended is still the next of the chain

# What she can be doing. A sword cut can be cut short by the hop (the dash in the air), keeps the
# shield press to its end, and keeps the sword and axe presses as the chain does. An axe move is
# committed until its recovery.
const SWORD_CUTS := ["light", "rising", "riposte", "slide_cut", "dash_cut"]
const AXE_MOVES := ["heavy", "crush", "chop", "chop_fall", "chop_land", "slide_spin", "dash_spin"]
# On the ground these stop at a pit's lip rather than carry her in, as the hop always has.
const PLANTED := ["slide", "slide_cut", "slide_spin", "light", "heavy", "rising", "parry", "guard", "chop_land",
	"plunge_land", "dash_cut", "dash_spin"]

# --- health ---
const MAX_HP := 5
## Hollow mode, the optional harder way to play: fewer hits to a lantern and no mending from parries.
const HOLLOW_HP := 3
const PIT_COST := 1             # hits a pit costs before it puts her back at her lantern (0: none)
const PARRIES_TO_HEAL := 3
const DEAD_FRAMES := 70

# --- Gray Hollow's beats ---
const TRAINING_PARRIES := 3     # clean parries before the color comes
const QUIET_AFTER := 50         # frames from the third parry until the music stops
const FLASH_AFTER := 110        # ... and until the red flash
const PICKUP_LIFT := 40         # the frame it leaves the ground (she kneels to it until then)
# What follows is the baked clip iris_lift, one frame per tick: bake-gray.js reads these five lengths
# from here and stretches the clip to fit, so the sim and the picture cannot drift apart.
const PICKUP_RISE := 44         # she rises with it, till it is upright in both hands against her chest
const PICKUP_HOLD := 156        # and keeps it so: looks at the blade, bows to the haft, two slow breaths (2.6 s)
const PICKUP_SLING := 34        # it goes back over her shoulder
const PICKUP_COMPOSE := 66      # the hand comes down, she breathes in and stands as she plays (1.1 s)
const PICKUP_STOWED := PICKUP_LIFT + PICKUP_RISE + PICKUP_HOLD + PICKUP_SLING  # from here it is on her back
const PICKUP_FRAMES := PICKUP_STOWED + PICKUP_COMPOSE  # then the player has her back
# When the color has taken Sable and her shield has met nothing, she goes down on her knees where
# she stands and weeps, held and silent: down, the shuddering, a held stillness, and slowly up.
# Then she goes to the axe as before. Nothing she presses counts until she is up.
const SOB := {"down": 24, "weep": 240, "still": 48, "rise": 36}
const SOB_FRAMES := 348         # all of it: SOB's four parts together
# Once the quiet has passed, this close to the axe the game walks her to it. Farther than Sable ever
# stands from her when it winds up (46, or 60 from a guard), so wherever she took the third parry
# and stayed, she is near enough.
const AXE_NEAR := 64.0
const AXE_STAND := 30.0         # ... to kneel this far from it, on the side its head points away from

# --- Sable in the village, before the yard (where he goes is in level.json "race") ---
# He runs the roofs ahead of Iris with Iris's own jumps, waits past each hard spot looking back,
# sits with her on the bell tower, then fights the field husks beside her and walks on to the yard.
const MATE_RUN := 2.6           # a little faster than Iris, so he stays in front
const MATE_NEAR := 60.0         # Iris this close behind one of his stops, up on that roof or higher, has caught up
const MATE_AHEAD := 40.0        # in the field he keeps this far ahead of Iris
const SEAT_NEAR := 40.0         # Iris this close to her seat, up on the tower with Sable sitting, is walked to it
const SIT_DOWN := 30            # frames it takes to sit down
const SIT_RISE := 24            # ... and to get up
const SIT_FRAMES := 420         # the whole quiet on the tower, sitting down and getting up included
const MATE_REACH := 34.0        # how far his axe reaches a husk
const MATE_AXE := 3             # what a blow of his axe takes from a husk ...
const MATE_FLOOR := 3           # ... though never below this: the last of every husk is Iris's to finish
const MATE_GUARD := 18          # frames his haft is up, turning a husk's blow aside (his guard clip)
const MATE_SWING := {"windup": 24, "active": 4, "recovery": 24}
const MATE_DRAW := 30           # frames to draw the axe off his back (and, backward, to sling it there again)
# The training's start: in the yard Sable steps in front of her and holds his arm out across her
# way, steps back, and draws the axe. Then the music, and the first swing.
const INTRO := {"stand": 38.0, "block": 70, "back": 24, "draw": 30}

# --- being walked to a kneeling spot (the axe, the banner) ---
const LEAD_FRAMES := 120        # if she has not got there by then, she kneels where she is

# --- the Red Kingdom's beats ---
const TAKE_KNEEL := 30          # she kneels to the fallen banner as she knelt to the axe
const ABSORB_FRAMES := 130      # how long the red takes to leave the cloth and reach her
const TAKE_RISE := 24
const TAKE_STAND := 50.0        # she kneels this far west of the fallen Keeper
const POLE_AHEAD := 29.0        # the banner's pole stands this far in front of the fallen bearer
const POLE_NEAR := 40.0         # this close to the pole the game walks her to her place beside it
const POLE_STAND := 16.0        # ... which is this far beyond the pole, clear of the body
# --- the orange stance (red and yellow together: offensive, no parry; design doc section 4) ---
const SHINE_HOLD := 20          # a beam that crosses a wick end this long lights it
const SHINE_WICK_SLACK := 3.0   # ... within this many px of it
const ECHO_DELAY := 10          # every sword hit is followed this many frames later by an echo hit ...
const ECHO_SHARE := 0.6         # ... for this share of its damage (fractions carry over to the next echo)
const EMBER_TICKS := 3          # a hit leaves the target burning: this many ticks of 1 damage ...
const EMBER_EVERY := 30         # ... one this often
const EMBER_SPREAD := 28.0      # a burning foe this close to another sets it burning too
const TRAIL_FRAMES := 60        # a heavy swing leaves a line of flame on the ground this long
const ORANGE_QUICK := 3         # each light cut's recovery is this much shorter in orange (11 becomes 8)
const BLEED_EVERY := 45         # a red parry: the attacker loses one health this often
const FREEZE_TICKS := 150       # a blue parry: the attacker is held in ice this long

# --- the blue world: water and ice ---
# Deep water is a pit with a surface just under its lips: she sinks in it, cannot jump or dash out,
# and when she reaches the bottom she has drowned (as a fall: one hit, back to the lantern).
# Shallow water stands over the ground: she wades through it slower.
const WATER_DIP := 6.0          # how far under the lip the surface of deep water lies
const SINK_GRAVITY := 0.06      # under the surface she sinks this much slower than she falls
const SINK_TOP := 0.9
const WADE := 0.6               # her sideways speed in shallow water, as a part of her speed on land
# A blue parry or a sword cut begun in blue near water freezes a slab of its surface. One slab at a
# time: a new one melts the last. It is a ledge she can stand on, a little slippery, and it melts.
const ICE := {"w": 32.0, "life": 240, "crack": 30, "reach_x": 26.0, "reach_y": 56.0, "cooldown": 8}
const DEEP := 24.0              # water deeper than this over its bed sinks her; shallower, she wades
const BELL_REST := 30           # frames a rung bell rests, so one chain of cuts rings it once
const TIDE_RATE := 2.0          # the most a tidal basin moves toward its tide in a frame
const ICE_GRIP := 0.3           # on ice her speed comes round to what she steers this much a frame
const BLEED_TICKS := 8          # ... this many times
const SEAL_REACH := 64.0        # how close the slash must land to open a sealed way
# The Weeping Keeper's water: the wave runs along the floor, the tears fall in lines she reads, the arena floods in the third
# phase, and when it is down the blue is taken and the whole cathedral drains.
const WAVE_SPEED := 2.4         # px a frame; the wave is WAVE_TALL high and WAVE_HALF each side of its middle
const WAVE_TALL := 26.0
const WAVE_HALF := 14.0
const WAVE_LIFE := 150          # a frozen wave stands this long, a step, and then melts
const TEARS_MARK := 36          # frames from the pale mark on the floor to the first drop
const TEARS_STEP := 84.0        # the columns of a line stand this far apart (she stands in the gap beside the one at her feet)
const TEARS_HALF := 16.0        # a drop covers this far either side of its middle
const TEARS_ORDER := 6          # frames between one drop of a line and the next, from the Keeper's side
const FLOOD_DEPTH := 14.0       # the arena's water in the third phase: she wades it
const WEEPER_DRAIN := 60        # the Keeper has fallen: the arena's water drains this many frames on
const WEEPER_LEAD := 90         # ... and she is walked to the altar and kneels
const RINGER_EVERY := 600       # the last bell-ringer tolls this often, for no one
const LESSON_WAKE := 300.0      # the ringer begins his lesson when she comes within this far of him
const LESSON_WALK := 70         # ... he walks to his bell,
const LESSON_RING := 100        # ... rings it (the puddle's water begins to fall),
const LESSON_FALL := 120        # ... the water falls for this many frames,
const LESSON_FREEZE := 70       # ... then he touches it and it freezes over this many frames,
const LESSON_END := 340         # ... and he steps back: the lesson is over
const ROW_FRAMES := 150         # the ferryman rows her out from the dock for this many frames,
const ROW_SPEED := 0.7          # ... this fast
const DRAIN_RATE := 1.2         # the whole cathedral drains this fast once the blue is hers

# One gap for every cue. A blow that is announced (a glint on a blade, a claw or a horn, the
# bell's toll, the levelled pole) lands exactly this many frames after the frame that shows the
# cue, so with the shield up for PARRY.active frames a press 10 to 23 frames after any cue turns
# the blow aside. Sable's yard teaches it and everything after keeps to it. The cloth's warning
# ("lash") comes the same time before the cloth can first touch her.
const CUE := 23

# Everything that swings at her.
#  cue / toll: the glint, or the bell, comes this many frames before the end of the wind-up.
#  lands: the blow counts from this frame of the swing, when the weapon has arrived.
#  cue (or toll) + lands = CUE. A beast's toss and the bearer's pole land on the first frame after
#  their wind-up, so there the wind-up itself is measured against CUE (see where they are thought out).
#  girth: half its length, for reach.   corpse: it stays where it falls.
## Every blow asks for one of three answers, and each answer has one sign that every foe shares, told by
## the foe's body and the ground, never by a drawn mark:
##   "parry"  the glint (or toll) as ever: raise the shield.
##   "jump"   it crouches low and the ground stirs: the blow runs along the floor and no shield stops it.
##   "dodge"  it rears back and holds a beat: a strong blow no shield stops. Hop, slide or dash through it.
## A right answer opens the foe and frees her to follow it (see _evaded), as a parry does.
const STRONG_HOLD := 24    # a strong blow's extra beat: its sign shows this much before the usual CUE
const EVADE_WINDOW := 45   # ... and J or K follows it up for this long (long enough to come down from the jump)
## Foes whose plain swing takes turns with the others, past Gray Hollow (which teaches the shield alone)
const MIXES := {"husk": ["parry", "jump", "parry", "dodge"], "acolyte": ["parry", "parry", "dodge"],
	"scrambler": ["parry", "jump"]}
const NO_MIX := ["gray", "home", "hub", "parkour"]

const FOES := {
	"sable": {"speed": 1.0, "windup": 48, "active": 6, "recovery": 40, "stagger": 55, "reach": 54.0,
		"range": 46.0, "rest": 30, "hp": 0, "damage": 0, "sight": 0.0, "hit_stun": 0, "tall": 50.0, "die": 0,
		"guard": 18, "cue": 20, "lands": 3},
	# a husk: a cut makes it flinch, though never while it reels or recovers and at most once every
	# `poise` frames, and then it comes on regardless. Its claw glints before a blow as Sable's
	# axe does. Two chains of the sword end it, or two cuts and the axe.
	"husk": {"speed": 0.7, "windup": 34, "active": 6, "recovery": 34, "stagger": 50, "reach": 32.0,
		"range": 26.0, "rest": 20, "hp": 8, "damage": 1, "sight": 120.0, "hit_stun": 14, "tall": 38.0, "die": 40,
		"cue": 21, "lands": 2, "poise": 70, "again": 24, "rhythm": true},
	# The Golden Sanctum's foes (design doc section 7). The acolyte is the tower's husk: a censer on a
	# chain, its flame the cue. Its blow is yellow (a yellow parry dazzles it, a white one deflects it).
	"acolyte": {"speed": 0.7, "windup": 34, "active": 6, "recovery": 34, "stagger": 50, "reach": 40.0,
		"range": 32.0, "rest": 20, "hp": 8, "damage": 1, "sight": 130.0, "hit_stun": 14, "tall": 40.0, "die": 40,
		"cue": 21, "lands": 2, "poise": 70, "color": "yellow"},
	# The Ember Hearth's foes (design doc section 7); every parryable blow is orange, so white, red or
	# yellow answers it. `fire` says where its fire lands when the blow ends unparried (it lights a
	# soot patch there): "end" at the tip of the swing, "here" where it stands, "jet" along the whole jet.
	# The tender: a keeper with a brazier on a chain; the swing ends in a small fire on the floor.
	"tender": {"speed": 0.6, "windup": 40, "active": 6, "recovery": 40, "stagger": 50, "reach": 48.0,
		"range": 40.0, "rest": 20, "hp": 8, "damage": 1, "sight": 120.0, "hit_stun": 14, "tall": 40.0, "die": 40,
		"cue": 21, "lands": 2, "poise": 70, "color": "orange", "fire": "end"},
	# the hearth hound (not the Gray Hollow one): a hearth dog gone to ember. It drops low, then lunges 90 px at 4.5 px a frame and flares where it lands.
	"hearth_hound": {"speed": 1.0, "windup": 40, "active": 20, "recovery": 50, "stagger": 60, "reach": 16.0,
		"range": 80.0, "rest": 20, "hp": 6, "damage": 1, "sight": 150.0, "hit_stun": 10, "tall": 22.0, "girth": 6.0, "die": 30,
		"cue": 21, "lands": 2, "poise": 50, "color": "orange", "fire": "here", "lunge": 4.5},
	# the bellows-man: the bellows swell, then a roar and a jet 120 px along the floor. The jet cannot be
	# parried: jump it or stand outside it. Fed by a wick: cut the feed and it gutters (stagger) 240 frames.
	"bellows": {"speed": 0.4, "windup": 46, "active": 24, "recovery": 60, "stagger": 240, "reach": 120.0,
		"range": 100.0, "rest": 30, "hp": 18, "damage": 1, "sight": 160.0, "hit_stun": 8, "tall": 52.0, "die": 50,
		"cue": 22, "lands": 0, "poise": 90, "jet": true, "fire": "jet"},
	# the cog: a clockwork wright that stays kneeling until the light wakes it (its socket). Its jet of steam
	# is the cue, 20 + 3 frames before the hammer lands; the blow costs two hits and has no color; its
	# front plates glance blows like the bell does.
	"cog": {"strong": true, "speed": 0.45, "windup": 60, "active": 7, "recovery": 56, "stagger": 56, "reach": 56.0,
		"range": 44.0, "rest": 36, "hp": 16, "damage": 2, "sight": 0.0, "tall": 58.0, "die": 70,
		"cue": 20, "lands": 3, "eyeless": true},
	# a lens-eye: rests, flares (the aim locks as it begins), fires a beam along the locked line, rests.
	# It never moves; it is set where it is (a wall, a pillar, a ceiling).
	"lenseye": {"hp": 6, "damage": 1, "sight": 250.0, "rest": 90, "beam": 20, "tall": 16.0, "girth": 8.0,
		"die": 20, "fixed": true, "color": "yellow"},
	# a sun-moth: drawn to every puzzle beam, feeds on it (the beam stops there); close to her it flares
	# and dives. Flies, so it is set at a height. `near`: how close she must come; `speed`: its flight.
	"moth": {"speed": 1.6, "hp": 1, "damage": 1, "sight": 160.0, "near": 60.0, "tall": 8.0, "girth": 5.0,
		"windup": 22, "cue": 21, "lands": 2, "active": 14, "recovery": 40, "stagger": 40, "reach": 26.0,
		"die": 20, "flies": true, "color": "yellow"},
	# the bell keeper: neither sword nor axe bites unless it reels from a parry, and its bell costs
	# two (worn down it swings twice, and the second of the pair costs one). Its health is set so
	# that the longest string that fits in one reel still needs three parries.
	"keeper": {"speed": 0.5, "windup": 64, "active": 7, "recovery": 50, "stagger": 80, "owed": 40, "reach": 62.0,
		"range": 50.0, "rest": 40, "hp": 36, "damage": 2, "sight": 0.0, "tall": 58.0, "die": 90,
		"toll": 20, "again": 44, "lands": 3, "weak": "red"},
	# The Violet Hospice's foes (design doc section 7). Every blow is red, blue or purple, announced CUE frames
	# before it lands (cue + lands = 23), and none begins in the 6 frames after she changes stance (`calm`).
	# `blows` are the foe's blows in turn; each is merged over the rest of its spec when it is chosen (see
	# _set_blow), and sets the foe's color.
	# The stitcher: a needle thrust (red) and a thread flick (blue) by turns.
	"stitcher": {"speed": 0.8, "windup": 40, "active": 6, "recovery": 44, "stagger": 70, "reach": 56.0,
		"range": 46.0, "rest": 36, "hp": 10, "damage": 1, "sight": 130.0, "hit_stun": 14, "tall": 52.0, "die": 40,
		"cue": 21, "lands": 2, "poise": 70, "calm": true,
		"blows": [{"name": "thrust", "color": "red", "windup": 40, "active": 6, "recovery": 44, "stagger": 70, "reach": 56.0},
			{"name": "flick", "color": "blue", "windup": 36, "active": 8, "recovery": 40, "stagger": 70, "reach": 48.0}]},
	# the bandager: a wrap along the ground (blue, 120 px, jumped by being in the air) and 30 frames after it,
	# a club (red). A parried wrap leaves it a stagger of only `owed`, and then the club comes.
	"bandager": {"speed": 0.5, "windup": 56, "active": 10, "recovery": 46, "stagger": 80, "owed": 40, "reach": 120.0,
		"range": 100.0, "rest": 36, "hp": 14, "damage": 1, "sight": 150.0, "hit_stun": 12, "tall": 44.0, "die": 50,
		"cue": 21, "lands": 2, "poise": 80, "calm": true, "string": true, "again": 30, "no_bruise_winding": true,
		"blows": [{"name": "wrap", "color": "blue", "windup": 56, "active": 10, "recovery": 46, "stagger": 80, "reach": 120.0, "low": true},
			{"name": "club", "color": "red", "active": 6, "recovery": 50, "stagger": 70, "reach": 40.0, "low": false}]},
	# the gurney: a charge down its lane, blue first, then red, then blue again. It runs to a wall (and is stunned
	# 90 frames) or 160 px, and ice it crosses shatters. It is low: a jump clears it.
	"gurney": {"speed": 0.6, "hp": 16, "damage": 1, "sight": 190.0, "rest": 46, "tall": 24.0, "girth": 28.0,
		"tell": 46, "charge_speed": 3.0, "charge_dist": 160.0, "front": 32.0, "skid": 60, "over": 26.0,
		"toss_range": 0.0, "toss_tell": 22, "toss": 7, "toss_recover": 26, "toss_reach": 40.0,
		"stagger": 90, "hit_stun": 14, "die": 60, "corpse": true, "calm": true, "shudder": true},
	# a drop of the pair: a red one and a blue one (the level says which), each a quick lunge in its own color. A
	# pair that is still whole `merge` frames after one of them wakes falls together into a clot.
	"drop": {"speed": 1.4, "windup": 30, "active": 8, "recovery": 40, "stagger": 60, "reach": 30.0,
		"range": 24.0, "rest": 20, "hp": 4, "damage": 1, "sight": 150.0, "hit_stun": 10, "tall": 20.0, "girth": 8.0,
		"die": 30, "cue": 21, "lands": 2, "poise": 50, "calm": true, "lunge": 3.0, "gap": 30, "tight": 30, "merge": 300},
	# the clot: one slow purple slam, answered by red (it bleeds) or blue (it freezes 150 frames).
	"clot": {"speed": 0.4, "windup": 64, "active": 8, "recovery": 60, "stagger": 80, "reach": 48.0,
		"range": 40.0, "rest": 30, "hp": 20, "damage": 1, "sight": 140.0, "hit_stun": 8, "tall": 44.0, "girth": 14.0,
		"die": 60, "cue": 21, "lands": 2, "poise": 90, "color": "purple", "calm": true},
	# The Matron (design doc section 8): she glances every blow off except while she reels from a parry. A red
	# parry gives a 70-frame stagger, a white one 50, a blue one freezes her for `freeze` frames (90 in the dark
	# third), and a red slash on the frozen Matron shatters her. Her blows: the needle thrust (red), the bandage
	# sweep (blue, along the floor: a jump clears it) and, in the third phase, the lamp (purple). A stitch pair is
	# the thrust and then the sweep, `again` 40 frames apart.
	"matron": {"speed": 0.45, "windup": 44, "active": 6, "recovery": 54, "stagger": 50, "owed": 30, "reach": 64.0,
		"range": 52.0, "rest": 110, "hp": 60, "damage": 1, "sight": 0.0, "tall": 84.0, "die": 90, "again": 40,
		"cue": 21, "lands": 2, "poise": 9999, "calm": true, "boss": true, "no_bruise": true, "no_bleed": true,
		"stagger_red": 70, "freeze": 100, "freeze3": 90, "gap_cut": 20,
		"blows": [{"name": "thrust", "color": "red", "windup": 44, "active": 6, "recovery": 54, "reach": 64.0},
			{"name": "sweep", "color": "blue", "windup": 52, "active": 12, "recovery": 60, "reach": 130.0, "low": true},
			{"name": "lamp", "color": "purple", "windup": 60, "active": 8, "recovery": 64, "reach": 96.0, "low": false}]},
	# The Verdant Overgrowth's foes. Their blows are green (answered by yellow or blue, her shield's two halves),
	# yellow or blue, announced CUE frames before they land, and none begins in the 6 frames after she changes stance.
	# the thorn: a briar-bound husk. It pricks (green) and snaps (yellow) by turns.
	"thorn": {"speed": 0.8, "windup": 40, "active": 6, "recovery": 44, "stagger": 70, "reach": 52.0,
		"range": 44.0, "rest": 36, "hp": 10, "damage": 1, "sight": 130.0, "hit_stun": 14, "tall": 48.0, "die": 40,
		"cue": 21, "lands": 2, "poise": 70, "calm": true,
		"blows": [{"name": "prick", "color": "green", "windup": 40, "active": 6, "recovery": 44, "stagger": 70, "reach": 52.0},
			{"name": "snap", "color": "yellow", "windup": 36, "active": 8, "recovery": 40, "stagger": 70, "reach": 46.0}]},
	# the creeper: a root along the ground (green, 120 px, jumped by being in the air), and 30 frames after it a
	# lash (blue). A parried snare leaves it a stagger of only `owed`, and then the lash comes.
	"creeper": {"speed": 0.5, "windup": 56, "active": 10, "recovery": 46, "stagger": 80, "owed": 40, "reach": 120.0,
		"range": 100.0, "rest": 36, "hp": 14, "damage": 1, "sight": 150.0, "hit_stun": 12, "tall": 40.0, "die": 50,
		"cue": 21, "lands": 2, "poise": 80, "calm": true, "string": true, "again": 30,
		"blows": [{"name": "snare", "color": "green", "windup": 56, "active": 10, "recovery": 46, "stagger": 80, "reach": 120.0, "low": true},
			{"name": "lash", "color": "blue", "active": 6, "recovery": 50, "stagger": 70, "reach": 44.0, "low": false}]},
	# the sporecap: rooted, a pod that swells and vents a cloud 110 px along the ground. The cloud cannot be
	# parried: jump it or stand outside it. It is poison itself, so a green cut leaves nothing on it.
	"sporecap": {"speed": 0.0, "windup": 46, "active": 24, "recovery": 60, "stagger": 60, "reach": 110.0,
		"range": 96.0, "rest": 40, "hp": 12, "damage": 1, "sight": 130.0, "tall": 30.0, "girth": 12.0, "die": 40,
		"cue": 22, "lands": 0, "poise": 90, "jet": true, "no_poison": true},
	# The Gardener (the boss): she glances every blow off except while she reels from a parry. A white parry
	# staggers her 50 frames, a yellow one 70 (the glare), a blue one freezes her GARDENER_FREEZE. Her blows: the
	# shears (yellow), the hedge sweep (green, along the floor: a jump clears it) and, from the second third, the
	# lop (blue). A pair is the shears and then the sweep, `again` 40 frames apart. Brambles rise under her feet.
	"gardener": {"speed": 0.45, "windup": 44, "active": 6, "recovery": 54, "stagger": 50, "owed": 30, "reach": 64.0,
		"range": 52.0, "rest": 100, "hp": 54, "damage": 1, "sight": 0.0, "tall": 80.0, "die": 90, "again": 40,
		"cue": 21, "lands": 2, "poise": 9999, "calm": true, "boss": true, "no_bleed": true, "no_bruise": true,
		"blows": [{"name": "shears", "color": "yellow", "windup": 44, "active": 6, "recovery": 54, "reach": 64.0},
			{"name": "sweep", "color": "green", "windup": 52, "active": 12, "recovery": 60, "reach": 130.0, "low": true},
			{"name": "lop", "color": "blue", "windup": 60, "active": 8, "recovery": 60, "reach": 80.0, "low": false}]},
	# The keepers of the six leaning mixed colors' worlds (see tertiary.gd). The keeper's rules: blades glance off
	# unless it reels from a parry; its first blow is a parent's color, its second the mixed color's (a red or yellow
	# shield answers a vermilion blow, and so on); worn down to half it swings twice. A parry staggers it, and
	# the mixed color is its weakness. It wakes when she is 24 px inside its arena (`arena_boss`).
	"foreman": {"speed": 0.7, "windup": 52, "active": 6, "recovery": 50, "stagger": 80, "owed": 40, "reach": 58.0,
		"range": 50.0, "rest": 44, "hp": 24, "damage": 2, "sight": 0.0, "tall": 60.0, "die": 90, "cue": 21, "lands": 2,
		"again": 30, "hit_stun": 0, "calm": true, "boss": true, "glances": true, "twice_at_half": true, "arena_boss": true,
		"corpse": true, "poise": 9999, "weak": "vermilion", "no_resin": false,
		"blows": [{"name": "slam", "color": "red", "windup": 52, "active": 6, "recovery": 50, "reach": 58.0},
			{"name": "swing", "color": "vermilion", "strong": true, "windup": 58, "active": 8, "recovery": 56, "reach": 88.0, "low": false}]},
	"curator": {"speed": 0.7, "windup": 40, "active": 6, "recovery": 50, "stagger": 80, "owed": 40, "reach": 52.0,
		"range": 50.0, "rest": 44, "hp": 24, "damage": 2, "sight": 0.0, "tall": 60.0, "die": 90, "cue": 21, "lands": 2,
		"again": 30, "hit_stun": 0, "calm": true, "boss": true, "glances": true, "twice_at_half": true, "arena_boss": true,
		"corpse": true, "poise": 9999, "weak": "amber", "no_resin": false,
		"blows": [{"name": "tap", "color": "yellow", "windup": 40, "active": 6, "recovery": 50, "reach": 52.0},
			{"name": "seep", "color": "amber", "windup": 62, "active": 10, "recovery": 60, "reach": 110.0, "low": true}]},
	"groundskeeper": {"speed": 0.7, "windup": 44, "active": 6, "recovery": 50, "stagger": 80, "owed": 40, "reach": 56.0,
		"range": 50.0, "rest": 44, "hp": 24, "damage": 2, "sight": 0.0, "tall": 60.0, "die": 90, "cue": 21, "lands": 2,
		"again": 30, "hit_stun": 0, "calm": true, "boss": true, "glances": true, "twice_at_half": true, "arena_boss": true,
		"corpse": true, "poise": 9999, "weak": "lime", "no_resin": false,
		"blows": [{"name": "snip", "color": "yellow", "windup": 44, "active": 6, "recovery": 50, "reach": 56.0},
			{"name": "vine", "color": "lime", "windup": 60, "active": 8, "recovery": 56, "reach": 120.0, "low": true}]},
	"harbormaster": {"speed": 0.7, "windup": 52, "active": 6, "recovery": 50, "stagger": 80, "owed": 40, "reach": 64.0,
		"range": 50.0, "rest": 44, "hp": 24, "damage": 2, "sight": 0.0, "tall": 60.0, "die": 90, "cue": 21, "lands": 2,
		"again": 30, "hit_stun": 0, "calm": true, "boss": true, "glances": true, "twice_at_half": true, "arena_boss": true,
		"corpse": true, "poise": 9999, "weak": "teal", "no_resin": false,
		"blows": [{"name": "hook", "color": "blue", "windup": 52, "active": 6, "recovery": 50, "reach": 64.0},
			{"name": "wave", "color": "teal", "windup": 62, "active": 12, "recovery": 60, "reach": 132.0, "low": true}]},
	"astronomer": {"speed": 0.7, "windup": 46, "active": 6, "recovery": 50, "stagger": 80, "owed": 40, "reach": 60.0,
		"range": 50.0, "rest": 44, "hp": 24, "damage": 2, "sight": 0.0, "tall": 60.0, "die": 90, "cue": 21, "lands": 2,
		"again": 30, "hit_stun": 0, "calm": true, "boss": true, "glances": true, "twice_at_half": true, "arena_boss": true,
		"corpse": true, "poise": 9999, "weak": "indigo", "no_resin": false,
		"blows": [{"name": "bolt", "color": "blue", "windup": 46, "active": 6, "recovery": 50, "reach": 60.0},
			{"name": "comet", "strong": true, "color": "indigo", "windup": 66, "active": 8, "recovery": 62, "reach": 100.0, "low": false}]},
	"impresario": {"speed": 0.7, "windup": 40, "active": 6, "recovery": 50, "stagger": 80, "owed": 40, "reach": 56.0,
		"range": 50.0, "rest": 44, "hp": 24, "damage": 2, "sight": 0.0, "tall": 60.0, "die": 90, "cue": 21, "lands": 2,
		"again": 30, "hit_stun": 0, "calm": true, "boss": true, "glances": true, "twice_at_half": true, "arena_boss": true,
		"corpse": true, "poise": 9999, "weak": "magenta", "no_resin": false,
		"blows": [{"name": "jab", "color": "red", "windup": 40, "active": 6, "recovery": 50, "reach": 56.0},
			{"name": "flourish", "strong": true, "color": "magenta", "windup": 60, "active": 8, "recovery": 58, "reach": 92.0, "low": false}]},
	# a mannequin: stands where it is put and takes a cut, for the stage-hands' rooms; it never strikes.
	"mannequin": {"speed": 0.0, "windup": 9999, "active": 6, "recovery": 40, "stagger": 20, "reach": 0.0,
		"range": 0.0, "rest": 30, "hp": 40, "damage": 0, "sight": 0.0, "hit_stun": 6, "tall": 44.0, "die": 20,
		"cue": 21, "lands": 2, "girth": 8.0, "no_resin": true},
	# The Drowned Cathedral's mourners and bearers (plan: "the blue world"). Every blow of theirs is blue (sorrow): a blue
	# parry freezes the attacker, a white one deflects it, and a red shield is thrown back. The mourner wails: a sound
	# wave 104 px along the floor, announced as every blow is, CUE frames before it lands. The pallbearer carries a coffin
	# on its shoulders: the blade glances off its front (as a shield's does) except while it reels, and its slam costs two.
	"mourner": {"speed": 0.5, "windup": 38, "active": 8, "recovery": 40, "stagger": 60, "reach": 104.0,
		"range": 84.0, "rest": 40, "hp": 8, "damage": 1, "sight": 120.0, "hit_stun": 14, "tall": 40.0, "die": 40,
		"cue": 21, "lands": 2, "poise": 70, "color": "blue"},
	"pallbearer": {"strong": true, "speed": 0.35, "windup": 60, "active": 8, "recovery": 72, "stagger": 84, "reach": 60.0,
		"range": 48.0, "rest": 50, "hp": 18, "damage": 2, "sight": 150.0, "hit_stun": 0, "tall": 52.0, "girth": 16.0,
		"die": 60, "cue": 21, "lands": 2, "poise": 9999, "color": "blue", "shield": true},
	# The sea things (plan: "the blue world"): they live in the shallows she can wade, never in the deep water, so every one can be
	# reached and every one teaches something. All their blows are blue, so a blue parry freezes them and a white one deflects.
	# `sea`: it never leaves the water it was set in. The crab is the gentlest (a low pincer: a jump clears it), the eel is fast and
	# short of warning, the jellyfish drifts slowly and its sting reaches a little above the floor, the angler's lure glints for
	# a long while before a heavy bite.
	"crab": {"speed": 0.45, "windup": 40, "active": 6, "recovery": 46, "stagger": 56, "reach": 38.0,
		"range": 30.0, "rest": 30, "hp": 6, "damage": 1, "sight": 110.0, "hit_stun": 14, "tall": 18.0, "girth": 12.0, "die": 36,
		"cue": 21, "lands": 2, "poise": 70, "color": "blue", "sea": true, "low": true},
	"eel": {"speed": 1.0, "windup": 30, "active": 8, "recovery": 44, "stagger": 50, "reach": 72.0,
		"range": 58.0, "rest": 24, "hp": 6, "damage": 1, "sight": 150.0, "hit_stun": 10, "tall": 14.0, "girth": 16.0, "die": 30,
		"cue": 21, "lands": 2, "poise": 70, "color": "blue", "sea": true},
	"jellyfish": {"speed": 0.22, "windup": 52, "active": 12, "recovery": 60, "stagger": 80, "reach": 44.0,
		"range": 36.0, "rest": 50, "hp": 5, "damage": 1, "sight": 140.0, "hit_stun": 20, "tall": 34.0, "die": 40,
		"cue": 21, "lands": 2, "poise": 70, "color": "blue", "sea": true},
	"angler": {"strong": true, "speed": 0.3, "windup": 64, "active": 8, "recovery": 74, "stagger": 90, "reach": 84.0,
		"range": 70.0, "rest": 60, "hp": 12, "damage": 2, "sight": 160.0, "hit_stun": 0, "tall": 40.0, "girth": 18.0, "die": 60,
		"cue": 21, "lands": 2, "poise": 9999, "color": "blue", "sea": true, "shield": true},
	# The Weeping Keeper (plan: "the blue world"), the Altar's boss. Like the Matron it glances every blow off except while
	# it reels from a parry: a white parry staggers it 60 frames, a blue one freezes it `freeze` frames. Its slam is
	# the one blow that can be parried (blue, two hits, the usual CUE). Its wave and its tears are not parried: a pale
	# warning CUE frames ahead of the wave, and a pale mark on the floor `TEARS_MARK` frames ahead of each drop.
	"weeper": {"speed": 0.4, "windup": 56, "active": 8, "recovery": 66, "stagger": 60, "owed": 30, "reach": 76.0,
		"range": 60.0, "rest": 100, "hp": 76, "damage": 2, "sight": 0.0, "tall": 92.0, "girth": 16.0, "die": 120, "again": 40,
		"cue": 21, "lands": 2, "poise": 9999, "boss": true, "no_bleed": true, "corpse": true, "freeze": 110, "gap_cut": 20,
		"blows": [{"name": "slam", "color": "blue", "windup": 56, "active": 8, "recovery": 66, "reach": 76.0},
			{"name": "wave", "color": "blue", "windup": 46, "active": 6, "recovery": 54, "reach": 0.0, "damage": 0, "lands": 0, "release": "wave"},
			{"name": "tears", "color": "blue", "windup": 46, "active": 6, "recovery": 60, "reach": 0.0, "damage": 0, "lands": 0, "release": "tears"}]},
	# The Hearthwarden, the Ember Hearth's boss (the plan's orange section; the design doc is not in the repo, so every number
	# is a first guess). Like the Matron it glances every blow off except while it reels, and it reels from any parry that an
	# orange blow allows: white 50 frames, yellow 60, red 70. Its blows are orange (a parry in white, red or yellow answers
	# them, never blue), each glinting 23 frames before it lands: the poker (high), the ladle (a pour of fire along the floor,
	# low: a jump clears it) and, from the second phase, the breath, a bellows-man's jet that no shield turns. A pair is the
	# poker and then the ladle, `again` 40 frames apart. Its fire is fed by the draught cord that runs from its hearth: a red
	# slash that cuts the cord 130 px or more from it starves it for `gutter` frames, open to every blade, up to `gutters`
	# times a fight. In orange, a blow on it is followed by its echo and leaves it burning.
	"hearthwarden": {"speed": 0.45, "windup": 46, "active": 6, "recovery": 54, "stagger": 50, "owed": 30, "reach": 70.0,
		"range": 58.0, "rest": 100, "hp": 84, "damage": 1, "sight": 0.0, "tall": 92.0, "girth": 18.0, "die": 100, "again": 40,
		"cue": 21, "lands": 2, "poise": 9999, "boss": true, "no_bruise": true, "no_bleed": true, "color": "orange",
		"stagger_yellow": 60, "stagger_red": 70, "gutter": 200, "gutters": 2, "gap_cut": 16,
		"blows": [{"name": "poker", "color": "orange", "windup": 46, "active": 6, "recovery": 54, "reach": 70.0},
			{"name": "ladle", "color": "orange", "windup": 54, "active": 12, "recovery": 60, "reach": 130.0, "low": true},
			{"name": "breath", "color": "orange", "windup": 56, "active": 26, "recovery": 66, "reach": 150.0, "jet": true,
				"lands": 0, "fire": "jet", "cue": 22}]},
	# The last keeper (finale.gd): its spec and its blows are there.
	"chromarch": Finale.SPEC,
	# a war beast: it rakes the ground, then runs her down. Parry the horns, leap it, or let it find a wall.
	# Close up it tosses its head: the horns glint as the head goes down, toss_tell + 1 = CUE frames before.
	"beast": {"speed": 0.6, "hp": 12, "damage": 1, "sight": 190.0, "rest": 46, "tall": 46.0, "girth": 30.0,
		"tell": 52, "charge_speed": 4.6, "charge_dist": 250.0, "front": 42.0, "skid": 40,
		"toss_range": 58.0, "toss_tell": 22, "toss": 7, "toss_recover": 26, "toss_reach": 62.0,
		"stagger": 72, "hit_stun": 18, "die": 70, "corpse": true},
	# a bolt thrower: three pulls on the winch, then the bolt. Turn it back with a parry.
	"thrower": {"hp": 6, "damage": 1, "sight": 250.0, "rest": 64, "tall": 30.0, "girth": 22.0,
		"wind": 54, "loose": 5, "settle": 26, "bolt_speed": 5.2, "reflect_damage": 3,
		"stagger": 40, "die": 40, "corpse": true},
	# The Vigil Keeper (design doc section 8), the Golden Sanctum's boss. Its blows are yellow, and no parry
	# dazzles it. Sword and axe glance off its plates except while it reels (a parried slam, a returned halo,
	# a beam sent home to its crown) and for `open` frames after a slam. Every blow is announced CUE frames
	# before it lands: the staff glints (slam), the halo glints (halo), a ring flares round the chest lens
	# (beam). A slam costs two hits, a halo or a beam one. Numbers are first guesses (the doc says so).
	"vigil": {"speed": 0.5, "hp": 84, "damage": 2, "sight": 0.0, "rest": 60, "tall": 72.0, "girth": 14.0, "die": 120,
		"color": "yellow", "boss": true, "corpse": true,
		"slam_windup": 40, "slam": 6, "slam_recover": 40, "slam_reach": 58.0, "open": 30, "stagger": 70,
		"halo_windup": 40, "halo_recover": 36, "halo_speed": 3.6, "halo_out": 45, "halo_damage": 6, "halo_reel": 100,
		"beam": 20, "beam_recover": 40, "beam_damage": 14, "beam_reel": 150, "gap": 40},
	# the banner bearer: the pole can be turned aside, the cloth cannot. Sword and axe glance off
	# it except while it reels, plants the pole, or draws back after a thrust or a sweep. Its thrust
	# is high: a slide passes under it. Its health is set as the keeper's is, for five parries.
	"bearer": {"speed": 0.55, "hp": 76, "damage": 1, "sight": 0.0, "rest": 44, "range": 70.0, "tall": 66.0, "girth": 6.0,
		"thrust_windup": 40, "thrust": 6, "thrust_recover": 36, "thrust_reach": 108.0,
		"sweep_windup": 46, "sweep": 16, "sweep_recover": 40, "sweep_reach": 118.0, "again": 26,
		"stagger": 70, "owed": 34, "plant": 60, "die": 120, "corpse": true, "high_thrust": true, "weak": "blue"},
	# --- the Red Kingdom's host (its road and the battlefield's waves). A foe takes one of these with "spec". ---
	# a hound: the war beast as the host's packs run it. Shorter rake, faster and longer charge,
	# less rest, a little less health. The toss and its cue are the beast's own.
	"hound": {"speed": 0.6, "hp": 10, "damage": 1, "sight": 240.0, "rest": 26, "tall": 46.0, "girth": 30.0,
		"tell": 34, "charge_speed": 5.4, "charge_dist": 280.0, "front": 42.0, "skid": 30, "under": 34.0,
		"toss_range": 58.0, "toss_tell": 22, "toss": 7, "toss_recover": 26, "toss_reach": 62.0,
		"stagger": 72, "hit_stun": 18, "die": 70, "corpse": true},
	# a repeater: the bolt thrower, wound faster, and it looses two bolts `volley_gap` frames apart
	"repeater": {"hp": 6, "damage": 1, "sight": 250.0, "rest": 64, "tall": 30.0, "girth": 22.0,
		"wind": 38, "loose": 5, "settle": 26, "bolt_speed": 6.0, "reflect_damage": 3,
		"stagger": 40, "die": 40, "corpse": true, "volley": 2, "volley_gap": 20},
	# a pike: two thrusts, 28 frames apart if the first is not parried (cue 21 + lands 2 = CUE). It
	# creeps in while it winds up. The thrust is high: a slide passes under it. Parried, it reels
	# only `owed` frames before the second thrust's wind-up, so the second lands 31 after the first.
	"pike": {"speed": 1.1, "windup": 30, "active": 5, "recovery": 24, "stagger": 60, "owed": 6, "reach": 54.0,
		"range": 46.0, "rest": 24, "hp": 7, "damage": 1, "sight": 200.0, "hit_stun": 0, "tall": 46.0, "die": 40,
		"cue": 21, "lands": 2, "again": 23, "string": true, "creep": 0.6, "high_thrust": true, "corpse": true},
	# a bulwark: a shield-bearer. Blades glance off its front unless it reels from a parry; from
	# behind, or from above (a plunge, an air cut, the chop), they bite. Its bash throws her back.
	"bulwark": {"strong": true, "speed": 0.9, "windup": 36, "active": 6, "recovery": 30, "stagger": 60, "reach": 40.0,
		"range": 30.0, "rest": 24, "hp": 14, "damage": 1, "sight": 200.0, "hit_stun": 0, "tall": 44.0, "die": 40,
		"cue": 21, "lands": 2, "push": 6.0, "shield": true, "corpse": true},
	# a hookman: it keeps to a ledge and throws its hook at her down the slope. Landed, the line drags
	# her `drag` px a frame toward it and costs one; parried, the line is cut and it reels, open to
	# the lunge. It reaches `reach_x` along and `reach_up` above her, over the steps between them.
	"hookman": {"hp": 6, "damage": 1, "sight": 230.0, "tall": 44.0, "windup": 40, "cue": 21, "lands": 2,
		"active": 4, "recovery": 30, "rest": 90, "stagger": 72, "reach_x": 190.0, "reach_up": 150.0, "drag": 3.5, "tow": 18, "reach": 40.0, "range": 30.0,
		"hit_stun": 0, "die": 40, "corpse": true},
	# a dropper: it hangs `hang` px up on a rope and lets go when she passes within `trigger` px under
	# it. The rope glints CUE frames before it lands (`tell` frames hanging, `fall` falling); its
	# crush reaches `crush` px either side. Down, it reels, then fights as a small blade.
	"dropper": {"hp": 5, "damage": 1, "sight": 160.0, "tall": 40.0, "hang": 104.0, "trigger": 24.0, "tell": 15,
		"fall": 8, "crush": 22.0, "crush_active": 5, "speed": 0.9, "windup": 28, "active": 5, "recovery": 24,
		"stagger": 40, "reach": 34.0, "range": 28.0, "rest": 30, "cue": 21, "lands": 2, "hit_stun": 0, "die": 40,
		"corpse": true},
	# a scrambler: small and quick, it runs the steps up and down after her (it is never held to its
	# own tier), and its claw is short.
	"scrambler": {"hp": 4, "speed": 1.4, "windup": 24, "cue": 21, "lands": 2, "active": 4, "recovery": 20,
		"reach": 30.0, "range": 24.0, "rest": 20, "stagger": 40, "damage": 1, "sight": 220.0, "tall": 30.0,
		"hit_stun": 0, "die": 30, "corpse": true, "scrambles": true},
	# the Gate Warden: the keeper's rules, in the fifth wave. Blades glance
	# unless it reels. Worn down to half it swings twice, the landings 30 apart, the second costing one.
	"warden": {"speed": 0.9, "windup": 52, "active": 6, "recovery": 44, "stagger": 80, "owed": 40, "reach": 60.0,
		"range": 48.0, "rest": 40, "hp": 40, "damage": 2, "sight": 260.0, "tall": 58.0, "die": 90,
		"cue": 21, "lands": 2, "again": 24, "hit_stun": 0, "corpse": true},
	# a Standard Guard lieutenant: the bearer's thrust without the cloth. The two of a pair take turns,
	# their landings `gap` frames apart; once either is hurt, `tight`. Blades glance unless it reels.
	"lieutenant": {"speed": 0.55, "windup": 40, "active": 6, "recovery": 36, "stagger": 70, "reach": 90.0,
		"range": 80.0, "rest": 44, "hp": 30, "damage": 1, "sight": 220.0, "tall": 60.0, "die": 60,
		"cue": 21, "lands": 2, "gap": 28, "tight": 18, "high_thrust": true, "hit_stun": 0, "corpse": true},
}

static var _levels: Dictionary = {}


## Let go of this stage. The parts that work on it hold it, and it holds them, so without this a stage left behind
## stays in memory for good. Only for a Sim that will not be stepped again.
func release() -> void:
	for part: Variant in [finale, survivors, raven, swinger, veins, machines]:
		if part != null:
			part.sim = null
	if tert != null:
		tert.g = null
	for f: Foe in foes:
		f.partner = null


static func level(stage_name := "gray") -> Dictionary:
	if not _levels.has(stage_name):
		_levels[stage_name] = JSON.parse_string(FileAccess.get_file_as_string(STAGES[stage_name]))
	return _levels[stage_name]


class Actor:
	var x := 0.0
	var y := 0.0
	var facing := 1
	var state := "free"
	var t := 0

	func enter(next: String) -> void:
		state = next
		t = 0


class Iris extends Actor:
	var vx := 0.0
	var vy := 0.0
	var on_ground := true
	var jumps := 2
	var combo := 0
	var queued := false       # J was pressed during a cut: the next cut of the chain follows it
	var queued_axe := false   # K was pressed during a cut: the axe follows as soon as it can
	var queued_end := false   # J (or up or down + J) was pressed during a cut: it is pressed again when the cut ends
	var link := 0             # frames left in which a landed cut still flows into the axe
	var chain := 0            # frames left in which J makes the next cut of the chain, not the first
	var weapon := "sword"
	var swap := 0             # frames this heavy swing (or air chop) spends reaching for the axe
	var dodge_cooldown := 0
	var dodge_dir := 1
	var safe := 0
	var hp := MAX_HP
	var want := 0             # the direction held this frame
	var held_up := false      # up and down held this frame
	var held_down := false
	var held_parry := false   # the shield key is still down (a parry held on becomes a guard)
	var guard_push := 0.0     # the shove of a blocked blow, running out
	var guard_bar := float(GUARD_BAR.max)   # what is left of the guard
	var guard_idle := 0       # frames since the guard last took a blow or was up
	var broken := false       # this shove is a broken guard: she stays down for GUARD_BAR.stagger
	var aim := Vector2i.ZERO  # the pad's eight-way aim this frame, for the dash (zero: read the keys)
	var wall := 0             # a wall she is pressed against: -1 on her left, 1 on her right
	var cling := 0            # the wall she is holding on to
	var vine := false         # ... and it is a vine she holds, so she climbs it and does not slip
	var kick := 0             # frames left of a wall kick
	var echo_acc := 0.0       # the share of an echo hit not yet dealt (orange)
	var struck: Array = []    # who this swing has already hit
	var landed_hit := false   # this swing has hit something
	var free := 0             # frames left of the riposte window after a parry
	var stance := ""          # the color she wears: "" is the gray she was born with
	var shining := false      # yellow: her shield is a lamp (the button is held)
	var shine_t := 0          # frames this shine has lasted
	var shine_cool := 0       # frames before the shield can shine again
	var shine_aim := 0        # the direction the beam leaves along, 0 to 7 clockwise from east
	var buf_jump := 0         # frames a jump press is still remembered
	var buf_parry := 0
	var buf_dodge := 0
	var buf_light := 0
	var buf_heavy := 0
	var coyote := 0           # frames since she walked off an edge in which she may still jump as from the ground
	var stood := 0.0          # the height of the floor she last stood on
	var momentum := 0.0       # 0 to 1: how much of a second's running she has built up
	var carry := 0.0          # speed above run speed kept from a slide jump or a slide off an edge
	var still := 0            # frames she has stood on the ground holding nothing
	var dash_ready := true
	var dash_dir := Vector2i.ZERO   # the direction of the current or last air dash
	var dash_v := Vector2.ZERO      # ... and its velocity
	var air_cuts := 0         # air cuts started this time off the ground
	var aloft := false        # the current sword cut began in the air
	var hang := 0             # frames left of being held in place by a landed air cut
	var hung := false         # this air cut has held her already
	var riposte_foe: Foe = null   # the foe the last clean parry turned (null for a bolt)
	var exit_lock := 0        # frames before the shield will rise after dropping out of a mixed color
	var late_frame := -1000   # the frame of the last late dodge: one blow gives it once
	var free_sword := false   # the riposte window is a late dodge's: J lunges, the axe has no answer
	var target: Foe = null    # what this lunge or crush is going for
	var lunge_from := 0.0
	var lunge_step := 0.0
	var vault_top := 0.0      # the height she is vaulting to
	var vault_from := Vector2.ZERO
	var vault_ahead := 0.0
	var drive := false        # this chop drives her down
	var forced := false       # this plunge's fall is driven
	var pogoed: Array = []    # foes bounced on this time off the ground, once for each bounce

	# Running speed is kept through the air, slides, the dash and the vault, and lost to anything
	# that plants her: the shield, the hop, the answers to a parry, an attack on the ground, a blow.
	func enter(next: String) -> void:
		super.enter(next)
		broken = false
		match next:
			"parry", "guard", "dodge", "riposte", "crush", "chop_land", "hurt", "shove", "dead", "pickup", "take":
				momentum = 0.0
			"light", "heavy", "rising", "slide_cut", "slide_spin":
				if on_ground:
					momentum = 0.0


class Foe extends Actor:
	var kind := "husk"
	var spec: Dictionary = {}
	var base: Dictionary = {}   # the kind's own spec: `spec` is it with the blow it has chosen merged in
	var merge_t := 0            # frames a drop has been awake with its mate whole
	var hp := 0
	var home := 0.0
	var lo := 0.0             # how far it will go, left and right
	var hi := 0.0
	var lo_hard := false      # whether that limit is a wall (a charge that reaches it ends badly)
	var hi_hard := false
	var flash := 0
	var hit_done := false
	var tolled := false
	var second := false       # this swing will be followed by another
	var echo := false         # this blow is the second of a pair: it costs one less
	var moving := false
	var awake := false
	var color := ""           # the color its blows carry
	var wakes := ""           # "red": it does nothing until the red has come back
	var run := 0.0            # how far this charge has gone
	var count := 0            # blows so far, for the bearer's pattern
	var planted := false      # the bearer has reached its second half
	var resin := 0            # frames it is still slowed by amber resin (it acts on every other frame)
	var lull := 0             # frames it will still not walk or begin a blow, after an indigo cut
	var bleed := 0            # health it will still lose to a red parry
	var bleed_t := 0
	var reform := 0           # the blue world's puzzle husks: frames after its death that it rises again, or 0
	var frozen := 0           # frames it is still held in ice by a blue parry
	var bruise := 0           # frames it still carries a purple mark: the next hit on it deals double and clears it
	var feed := ""            # the Ember Hearth: the wick that feeds it (cut, it gutters)
	var fed_cut := false
	var fed_seen: Array = []  # the cuts in its feed it has guttered for
	var poison := 0           # ticks of poison it still has to take (green)
	var poison_t := 0
	var ember := 0            # ticks of burning it still has to take (orange)
	var ember_t := 0
	var dazzle := 0           # frames it is still blind from a yellow parry (counted once its stagger is over)
	var stagger_extra := 0    # frames added to its next stagger (an eyeless foe's yellow parry)
	var poise := 0            # frames in which a cut will not make it flinch again
	var vy := 0.0             # a husk thrown up, or one falling dead
	var drift := 0            # the way a lifted husk drifts until it is cut again (0: it hangs)
	var ducked := false       # this thrust has already passed over her once
	var variant := "single"   # the rhythm of the swing it is making (see RHYTHM_ORDER)
	var swings := 0           # swings begun, to take the rhythms in order
	var weak_carry := 0.0     # the fraction of a point of weakness damage not yet paid out
	var armor := 0            # axe blows it can take before its armor breaks (spec "armor")
	var uid := ""             # a name for whatever it fires, so a beam can be told from another
	var socket := ""          # a cog: the socket whose light wakes it
	var home_y := INF         # a flier's own height (INF: it stands on the ground)
	var perch := INF          # a foe set on a ledge (a level's `y`): the floor it stands on, and falls to when it dies
	var locked_dir := 0       # a lens-eye: the direction its flare locked
	var aim := Vector2.ZERO   # a moth: where its dive is going
	var socket_was_lit := false   # a cog: its socket was lit a frame ago
	var stitch := false       # the Matron: this attack is a pair (a thrust, then a sweep); the Hearthwarden's (a poker, then a ladle)
	var phase_seen := 0       # the Hearthwarden: the phase its round of blows was last begun in
	var gutters := 0          # the Hearthwarden: times its draught cord has been cut and it has guttered
	var wake_when := ""       # a Hospice foe that sleeps until this condition of the veins holds (e.g. "sluice:sP")
	var keep_awake := false   # a cog (or any foe) the level has awake from the start: a death does not put it to sleep
	var rest_state := "idle"       # what it goes back to after a death (a moth on its beam: feeding)
	var queue: Array = []          # the Vigil Keeper: the blows of this attack still to come ("slam+halo": the halo)
	var shots: Array = []          # ... the beams of this attack: {at, dir}; dir -1 is locked toward her when its ring begins
	var reel_len := 0              # ... how long the reel it is in lasts
	var partner: Foe = null   # a Standard Guard lieutenant's other half
	var wave := false         # it came in with a wave on the field
	var wave_d: Dictionary = {}  # ... as the wave gave it, to come in again
	var away := 0             # frames it has been left far behind (a wave's foe then comes in again)


## Sable's body while he runs the village with Iris: the same jumps, walls and floors as Iris's.
## His place, facing and what he is doing stay on the Foe `sable` (state "v_...").
class Mate:
	var vx := 0.0
	var vy := 0.0
	var on_ground := true
	var jumps := 2
	var wall := 0
	var cling := 0
	var kick := 0
	var want := 0
	var goal := INF           # where he means to stop, so he stops on it
	var stop := -1           # the next place on the roofs where he waits for Iris; -1: the start
	var armed := false        # his axe is in his hand, not slung on his back


class Bolt:
	var x := 0.0
	var y := 0.0
	var vx := 0.0
	var from_x := 0.0
	var turned := false       # she parried it: now it flies for her
	var bleeds := false       # ... and she wore red when she did: what it strikes is left bleeding
	var live := true
	var under := false        # it has passed over her as she slid


var stage := "gray"
var iris := Iris.new()
var foes: Array = []
var bolts: Array = []
var frame := 0
var events: Array = []
var parries := 0
var taken := 0
var landed := 0

var ground := 150.0
var width := 2560.0
var left_edge := HALF + 2.0        # the farthest left she can go: the stage's edge, or the end of the jetty
var blocks: Array = []             # every wall and roof: {rect, kind, open, hanging}
var solids: Array[Rect2] = []      # the ones that are standing
var smooth: Array[bool] = []       # ... and whether each gives no hold (a gate)
var hanging: Array[bool] = []      # ... and whether each stops short of the ground (she can pass under)
var platforms: Array[Rect2] = []
var pits: Array = []
var lanterns: Array = []
var lantern_y: Array = []
var lit := 0                       # the last lantern she lit; she comes back to it
var locked := Vector2(-1, -1)      # the stretch she cannot leave while a fight holds her
# The Red Kingdom's field: held against waves of the garrison, never more than `cap` on their feet at
# once. A wave ends when all of it is down; after a breather the next comes. When the last is down the
# field's far palisade opens on the bearer's line.
var field := Vector2(-1, -1)
var field_gate := -1          # the block that shuts the field's far end
var field_on := false         # she is in the field and the waves are coming
var waves: Array = []         # each a list of foes as the level file gives them
var wave_i := 0               # the wave she is fighting (or the next)
var wave_queue: Array = []    # what of this wave has still to come
var wave_live: Array = []     # what of this wave is on its feet
var wave_rest := 0            # breather frames before the next wave
var wave_cool := 0            # frames before the next of a wave may come in
var wave_side := 1            # the side the next comes from
var wave_cap := 3
var wave_breather := 120
var waves_done := false
var tow := 0                # frames a landed hook still hauls her toward the hookman
var tow_dir := 0
var heal_count := 0
var mixes := true                  # husks and their like take turns at the three answers (off: the plain swing only)
var world := 1                     # which world's rules: rhythm varies from world 2 on
var hollow := false                # Hollow mode: HOLLOW_HP hits, and parries no longer mend
var has_axe := false
var owned := {}                    # color id -> true for every color she owns (see colors.gd); grant() adds one
# red and blue stay as plain flags for the code and tests that already use them; they are views of `owned`
var has_red: bool:
	get: return owned.get("red", false)
	set(v): owned["red"] = v
var has_blue: bool:               # blue is worn only once granted (`--blue` or `--colors=` grants it)
	get: return owned.get("blue", false)
	set(v): owned["blue"] = v
var has_yellow: bool:             # yellow is worn only once granted (the Vigil Keeper gives it; `--yellow` grants it early)
	get: return owned.get("yellow", false)
	set(v): owned["yellow"] = v
var waters: Array = []             # the blue world: every water there is, {x0, x1, top, bed, deep, dry, ...}
var basins: Array = []             # the waters whose level moves: {id, x0, x1, bed, top, cap, tide, flow, deep, dry}
var gates := {}                    # the blue world's sluice gates, by name: open or shut
var bells: Array = []              # {x, y, gate, rest}: a blow rings one, and it toggles its gate
var sluices: Array = []            # {a, b, to, rate, gate}: water running to a level, or between two basins
var falls: Array = []              # {id, x, w, top, bottom, into, rate, gate, block}: water falling into a basin
var tide := {}                     # the dungeon's tide clock: {low, rise, high, fall, toll}
var tide_offset := 0
var ice := {}                      # the one slab of ice there is, or {}: {x, y, t}
var ice_cool := 0
var base_platforms: Array[Rect2] = []
var stance_frame := -100         # the frame she last changed color (a Hospice foe waits 6 frames after it)
var arena: Array = []            # the Matron's hall [x0, x1], or empty
var hazards: Array = []          # the Matron's linen columns: {x, t}
var dark := false                # the Long Ward's lamps are out (the Matron below 20 health)
var matron_done := false         # she has been beaten
var weeper_done := false         # the Weeping Keeper has been beaten
var drained := false             # the blue is hers: the cathedral's water goes down and stays down
var tide_waves: Array = []       # the Keeper's waves along the floor: {x, dir, t, frozen}
var tears: Array = []            # the Keeper's falling tears: {x, t, fall, done}
var drips: Array = []            # the belfry's columns of tears on a clock: {x, period, offset, mark}
var altar_x := 0.0               # the altar, where she kneels once the Keeper has fallen
var ringer_x := -1.0             # the last bell-ringer, still ringing the hours (scenery and a toll)
var ferryman_x := -1.0           # the ferryman, waiting at the dock
var rowing := false              # the ferryman is rowing her out from the dock
var row_t := 0
var lesson := {}                 # the bell-ringer's wordless lesson: {x, bell, puddle [x0, x1], t (-1 not begun), rx, water 0..1, ice 0..1}
var flooded := false             # the arena is flooded (the third phase)
var hearthwarden: Foe = null     # the Ember Hearth's boss (orange only)
var warden_on := false           # ... the fight has begun
var warden_done := false         # ... and it has fallen
var warden_t := -1               # frames since it fell
var warden_taken := false        # ... and she has taken the orange from it
var ending_t := -1               # frames since she was beaten (the troughs drain at ENDING_DRAIN, the skylight opens at ENDING_SKY)
var bed_x := 0.0                 # the Long Ward's bed, where the Matron sits down when she is done (green: the last bed)
var seeds: Array = []            # the Verdant Overgrowth: {id, x, base, top}, the foot of a sheer cliff (x its face) where a vine can be grown
var bloom_swing := -1            # the swing whose third cut has already reached the seeds
var vines: Array = []            # the vines grown now: {id, x, base, top, t}, a cliff face she can climb while it holds
var gardener_done := false       # the Gardener has been beaten
var dock_x := 0.0                # the Hospice's ferry: the way out, once purple is hers
var ledger_x := -1.0             # the Quiet Ward's last room: walking in ends it
var ledger_t := -1               # frames since she walked into the Ledger
var ledger_done := false         # the orderly has written and gone with her to the dock
var warps: Array = []            # {at, dir, to, y, face, needs}: crossing `at` moving `dir` puts her at `to` (a door between parts of the Hospice)
var gurney_due := false          # her reel has ended in the second phase: a gurney is pushed in
var glass: Array = []            # the Cold Ward's walls of ice: {id, x, w, open, block}; a red slash shatters one
var seams: Array = []            # the Hospice's dusk-glass walls: {id, x, w, reward, open, block}
var boat := {}                     # the ferryman's boat: {x, w, from, to, speed, on, moved}
var stripes := 0                   # scarf stripes: one for each Chromarch she has beaten
var done := false
var led := false                   # the game itself is walking her to where she kneels: nothing she presses counts
var lead_x := 0.0                  # ... the spot it is walking her to
var lead_t := 0                    # ... and how many frames it has taken so far

# Gray Hollow
var sable: Foe
var keeper: Foe
var training := "before"           # before, on, quiet (the third parry has landed), over
var training_parries := 0
var training_t := 0
var axe_x := -1.0                  # where the axe lies, or -1
var axe_dir := 1                   # which way its head points as it lies: 1 right, -1 left
var axe_wait := 0                  # frames before she can take it: the quiet comes first
var wept := false                  # she has knelt and wept where Sable was taken
var court_on := false
var spark_x := 0.0
var spark_live := false
var village := "over"              # Sable with Iris: race (the roofs), sit (the tower), field, yard (walking there), over
var mate := Mate.new()
var husk_aim := {}                 # field husks going for Sable rather than Iris: foe -> true
var lead_to := ""                  # "seat" while the game walks her to her place beside Sable

# the Red Kingdom
var bearer: Foe
var front_on := false              # the fight with the bearer has begun
var absorb_t := -1                 # frames since the red began to leave the banner, or -1
var seals: Array = []              # sealed ways: {id, x, block, open}
var herd: Array = []               # the beast keeper, at the start and at the end: {x, y, state, t, shown, facing}
var exit_x := 0.0

# the Violet Hospice
var veins: Veins = null            # ... its flows (see veins.gd), when the level has any
var swing_n := 0                   # which swing she is in, counted up at the start of each (a valve flips once a swing)
var rooms: Array = []              # the level's `rooms`: {id, x0, x1, solved_when, solved}; a solved room stays solved
# the Golden Sanctum's boss
var vigil: Foe                     # the Vigil Keeper (null in every other stage and in the debug room)
var vigil_on := false              # the fight has begun
var halo: Dictionary = {}          # the Keeper's halo in flight: {x, vx, t, turned}; empty when there is none

# the Golden Sanctum
var light: Light = null            # its lamps, mirrors, sockets and beams; only in the yellow stage
var wick_hold := {}                 # the shine's hold on each wick end, in frames
var echoes: Array = []              # orange: echo hits waiting to land {t, foe, dmg}
var trails: Array = []              # orange: lines of flame on the ground {x0, x1, y, t, burnt}
var flame: Flame = null            # the Ember Hearth's wicks and fires (orange only)
var hearth: HearthMachines = null   # the gates, grates and tinder the flame works (orange only)
var bakers: Array = []              # {node, at}: the baker lights this wick end when she comes by (orange only)
var drops: Array = []               # {node, edge, s, dir, n, gap}: a hanging bowl that, once lit, lets wickrunners down onto a wick
var drops_due: Array = []           # [frame, edge, s, dir]: runners on their way down
var drop_fired := {}                # the position-triggered drops (those with an `at`) that have gone off since their room was last put right
var hearth_rooms: Array = []        # {at, past, edges, nodes}: a room she leaves behind unsolved is as it began (orange only)
var machines: Machines = null      # ... and the machinery its sockets wake
var beams_hostile: Array = []      # beams foes fire this frame: {origin, dir, owner, left}; the foes that make them fill it
var turned_beams: Array = []       # beams she has turned back: {origin, dir, left, hit}
var answered := {}                 # owner of a hostile beam she has parried -> frames the beam still has to run

# the walk home
var home_x := 0.0                  # where the red cloth is tied
var home_t := 0                    # frames since she stopped there, or 0
var raven: Raven = null               # the companion (raven.gd): cosmetic, changes no rule
var survivors: Survivors = null     # who she has met, and who has settled in the hub (survivors.gd)
var swinger: Swinger = null       # the ropes she swings from over the Overgrowth's gaps (swing.gd)
var tert: Tertiary = null          # what the leaning mixed colors do and the level objects they work on (tertiary.gd)
var lent := {}                     # colors she wears here but has not taken: they do not leave the stage with her
var tert_boss: Foe = null          # the keeper of a leaning mixed color's world
var secrets: Secrets = null         # the reopening secrets of this level, and every one she has found (secrets.gd)
var quiet: Quiet = null             # not null on a return to a world whose color is hers (quiet.gd)
var finale: Finale = null          # the last keeper and the endings (finale.gd); only in the final stage does it do anything
var hub: Hub = null                # the hub's ways out (hub.gd); null except in the hub
var depart := ""                   # the world she is leaving the hub for, once she has chosen
var visiting := false              # ... and whether she has been there before and finished it
var depart_from := ""              # ... and the hub's departure that took her


func _init(stage_name := "gray", carry: Dictionary = {}) -> void:
	stage = stage_name
	var lv := level(stage)
	ground = lv.ground
	width = lv.width
	if lv.has("jetty"):
		left_edge = float(lv.jetty[0]) + HALF  # out over the lake, only as far as the jetty goes
	for s: Array in lv.solids:
		# an optional fifth number is the block's bottom, for one that does not reach the ground
		var bottom: float = float(s[4]) if s.size() > 4 else ground
		blocks.append({"rect": Rect2(s[0], s[1], s[2], bottom - float(s[1])), "kind": String(s[3]), "open": false,
			"hanging": bottom < ground - 0.5})
	_stand_blocks()
	for f: Array in lv.platforms:
		platforms.append(Rect2(f[0], f[1], f[2], 4))
	pits = lv.pits
	lanterns = lv.lanterns
	for lx: float in lanterns:
		lantern_y.append(stand_y(lx))
	iris.x = float(lanterns[0]) + 14.0
	iris.y = lantern_y[0]
	if stage == "gray":
		_setup_gray(lv)
	elif stage == "home":
		_setup_home(lv)
	elif stage == "parkour":
		_setup_parkour(lv)
	elif stage == "purple" or stage == "purple_room":
		_setup_purple(lv)
	elif stage == "tertiary_room":
		_setup_tertiary_room(lv)
	elif Tertiary.OWNERS.has(stage):
		_setup_tertiary_world(lv)
	elif stage == "green":
		_setup_green(lv)
	elif stage == "orange":
		_setup_orange(lv)
	elif stage == "final":
		_setup_final(lv)
	elif stage == "yellow" or stage == "yellow_room":
		_setup_yellow(lv)
	elif stage == "blue":
		_setup_blue(lv)
	else:
		_setup_red(lv)
	if carry.has("has_axe"):
		has_axe = carry.has_axe
	# the colors she has taken travel with her, in the same dictionary as the axe
	for k: String in ["has_red", "has_blue", "has_purple", "has_green", "has_orange"]:
		if carry.has(k) and carry[k]:
			grant(k.substr(4))
	if carry.has("has_yellow"):
		has_yellow = carry.has_yellow
	tert = Tertiary.new(self)
	tert.load_level(lv)
	swinger = Swinger.new(self)
	swinger.load_level(lv)
	survivors = Survivors.new(self)
	survivors.load_level(lv, carry)
	finale = Finale.new(self)
	finale.load_level(lv, carry)
	finale.keeper = _find_kind("chromarch")
	raven = Raven.new(self)
	raven.load_level(lv)
	if tert.active and base_platforms.is_empty():
		base_platforms = platforms.duplicate()
	# the hub: the village after the walk home, with what she has taken (see hub.gd)
	for c: String in carry.get("owned", []):
		grant(c)
	if stage == "home" and carry.get("hub", false):
		_setup_hub(lv, carry)
	secrets = Secrets.new(self)
	if hub != null:
		secrets.load_level(lv.hub.get("secrets", []), carry)
		secrets.call_home(hub)
	else:
		secrets.load_level([] if stage == "home" else lv.get("secrets", []), carry)
	iris.hp = max_hp()
	if carry.get("visit", false) and Quiet.WORLDS.has(stage):
		quiet = Quiet.new(self, String(carry.get("from", "")))
		quiet.begin(lv)


func _setup_gray(lv: Dictionary) -> void:
	spark_x = lv.spark
	for hx: float in lv.husks:
		_add_foe("husk", hx, 130.0)
	sable = _add_foe("sable", lv.sable, 400.0)
	sable.lo = lv.yard[0] + 12.0
	sable.hi = lv.yard[1] - 12.0
	_mate_place(0)
	keeper = _add_foe("keeper", lv.keeper, 400.0)
	keeper.lo = lv.arena[0] + 16.0
	keeper.hi = lv.arena[1] - 16.0


## The walk home: Gray Hollow's own level, with nobody in it. She comes in from the spark, on the
## far side of the yard and the court, and walks left the whole way back through the village
## itself (its roofs, the bell tower's frayed rope and torn flag) to the red cloth, now tied on
## the tower she once sat on with Sable, so the village she passes is the one that gets its red
## back, not just the yard. One lantern (the court's, nearest the way she came in). Where things
## are comes from the level file only, so a longer village needs nothing changed here but a
## matching move of the cloth's own tie-point in bake-home.js.
func _setup_home(lv: Dictionary) -> void:
	has_axe = true
	has_red = true
	stripes = 1
	iris.stance = "red"
	lanterns = [float(lanterns[-1])]
	lantern_y = [stand_y(float(lanterns[0]))]
	lit = 0
	spark_x = lv.spark
	home_x = mate_seat()
	iris.x = spark_x
	iris.y = stand_y(iris.x)
	iris.facing = -1
	# nobody is left to fight; these two are only kept so nothing that looks for them finds nothing
	sable = _add_foe("sable", lv.sable, 0.0)
	sable.enter("gone")
	keeper = _add_foe("keeper", lv.keeper, 0.0)
	keeper.enter("gone")


## The hub: Gray Hollow after the walk home, free to walk, with nobody in it and a way out of the
## village for each world she can reach (see hub.gd and the level's `hub` list). `carry.owned` is
## what she has taken, `carry.from` the departure she comes back by ("" the first time: the tower
## seat, where the walk home ended).
func _setup_hub(lv: Dictionary, carry: Dictionary) -> void:
	hub = Hub.new(lv.hub)
	has_axe = true
	grant("red")
	stripes = clampi(owned.size(), 1, 4)
	iris.stance = ""
	lanterns = lv.lanterns.duplicate()
	lantern_y = []
	for lx: float in lanterns:
		lantern_y.append(stand_y(lx))
	var back := hub.spawn_x(String(carry.get("from", "")))
	iris.x = back if back >= 0.0 else home_x
	iris.facing = 1 if back >= 0.0 else -1
	iris.y = stand_y(iris.x)
	lit = 0
	for i in lanterns.size():
		if float(lanterns[i]) <= iris.x:
			lit = i
	events = []


## DEBUG ONLY. A movement gauntlet: husks for the pogo run and the rising cut, nothing else to
## fight, no lanterns to light, no prompts. Never reached from the real game's stage flow.
func _setup_parkour(lv: Dictionary) -> void:
	has_axe = true
	for hx: float in lv.husks:
		_add_foe("husk", hx, 130.0)
	sable = _add_foe("sable", 40.0, 0.0)
	sable.enter("gone")
	keeper = _add_foe("keeper", 40.0, 0.0)
	keeper.enter("gone")


## The Verdant Overgrowth. It opens only once yellow and blue are both taken (the half-gate in the Golden Sanctum
## burns for both lenses), so she comes in owning them, and red, and the axe: three stripes. Green is hers once the
## Gardener has fallen and she has knelt at the last bed. `seeds` are where a green cut grows a vine up a sheer
## (slick) cliff; `arena` is the Gardener's garden, `bed` the bed she sits down at, `exit` the way out.
func _setup_green(lv: Dictionary) -> void:
	has_axe = true
	has_red = true
	has_yellow = true
	has_blue = true
	stripes = 3
	exit_x = float(lv.exit)
	arena = [float(lv.arena[0]), float(lv.arena[1])]
	bed_x = float(lv.bed)
	for d: Dictionary in lv.seeds:
		seeds.append({"id": String(d.id), "x": float(d.x), "base": float(d.get("base", ground)), "top": float(d.top), "wet": 0, "lit": 0})
	for d: Dictionary in lv.foes:
		var f := _place_foe(d, float(d.x))
		f.facing = int(d.get("facing", -1))
		f.awake = bool(d.get("awake", false))
		f.keep_awake = f.awake
		if f.kind == "gardener":
			f.lo = float(arena[0]) + 20.0
			f.hi = float(arena[1]) - 20.0


## The Violet Hospice. It opens only once red and blue are both taken, so she comes in wearing
## neither as a gift: the two flags are set here because the way in demands them. Purple itself
## (`owns("purple")`) is not hers until the Matron has fallen. Slice 0 is plumbing only: an empty
## level, its rooms read from the level file, and no foes yet.
func _setup_purple(lv: Dictionary) -> void:
	has_axe = true
	has_red = true
	has_blue = true
	stripes = 2
	exit_x = float(lv.exit)
	for r: Dictionary in lv.rooms:
		rooms.append({"id": String(r.id), "x0": float(r.x0), "x1": float(r.x1),
			"solved_when": String(r.solved_when), "solved": false})
	if lv.has("arena"):
		arena = [float(lv.arena[0]), float(lv.arena[1])]
	bed_x = float(lv.get("bed", 0.0))
	dock_x = float(lv.get("dock", 0.0))
	ledger_x = float(lv.get("ledger", -1.0))
	for d: Dictionary in lv.get("warps", []):
		warps.append({"id": String(d.id), "at": float(d.at), "dir": int(d.dir), "to": float(d.to), "y": float(d.get("y", ground)),
			"face": int(d.get("face", int(d.dir))), "needs": String(d.get("needs", "")), "to_y": float(d.get("to_y", ground))})
	for d: Dictionary in lv.get("foes", []):
		var f := _place_foe(d, float(d.x))
		f.facing = int(d.get("facing", -1))
		f.awake = bool(d.get("awake", false))
		f.keep_awake = f.awake
		if f.kind == "matron" and not arena.is_empty():
			f.lo = float(arena[0]) + 20.0
			f.hi = float(arena[1]) - 20.0
	if stage == "purple_room":
		grant("purple")   # the debug rooms try every color; the real Hospice's is the Matron's to give
	for d: Dictionary in lv.get("glass", []):
		var top := float(d.get("top", ground - 110.0))
		blocks.append({"rect": Rect2(float(d.x), top, float(d.w), ground - top), "kind": "glass", "open": false, "hanging": false})
		glass.append({"id": String(d.id), "x": float(d.x), "w": float(d.w), "open": false, "block": blocks.size() - 1})
	for d: Dictionary in lv.get("seams", []):
		# a seam stands on the floor (the ground, or a ledge: `floor`) and is `top` to that floor high
		var fl := float(d.get("floor", ground))
		blocks.append({"rect": Rect2(float(d.x) - 12.0, float(d.get("top", fl - 40.0)), 24.0,
			fl - float(d.get("top", fl - 40.0))), "kind": "seam", "open": false, "hanging": false})
		seams.append({"id": String(d.id), "x": float(d.x), "reward": String(d.get("reward", "")), "open": false,
			"block": blocks.size() - 1, "floor": float(d.get("floor", -1.0))})
	_stand_blocks()
	base_platforms = platforms.duplicate()   # the Hospice's own ledges: the dusk-glass of its basins is added to these
	veins = Veins.new(self)
	veins.load_level(lv)


## One of the six leaning mixed colors' worlds (vermilion.json, amber.json, ...). She comes in owning the colors the
## way to it needs (its primary, its secondary and the secondary's parents); the color itself is the keeper's to
## give. The keeper sleeps in `arena` until she is well inside it.
func _setup_tertiary_world(lv: Dictionary) -> void:
	has_axe = true
	for c: String in Colors.needs(stage):
		grant(c)
		for pr: String in Colors.primaries_of(c):
			grant(pr)
	stripes = 3
	# The color is lent to her for the length of its world, so that the world's own gates can be met with it: she
	# keeps it, and takes it out of the world, only when the keeper falls (see _take_tertiary).
	grant(stage)
	lent[stage] = true
	exit_x = float(lv.exit)
	arena = [float(lv.arena[0]), float(lv.arena[1])]
	for d: Dictionary in lv.get("foes", []):
		var f := _place_foe(d, float(d.x))
		f.facing = int(d.get("facing", -1))
		f.awake = bool(d.get("awake", false))
		f.keep_awake = f.awake
		if f.spec.get("arena_boss", false):
			f.lo = float(arena[0]) + 20.0
			f.hi = float(arena[1]) - 20.0
			tert_boss = f
	sable = _add_foe("sable", 0.0, 0.0)
	sable.enter("gone")
	keeper = _add_foe("keeper", 0.0, 0.0)
	keeper.enter("gone")
	events = []


## DEBUG ONLY: the six leaning mixed colors in small rooms (tertiary_room.json), every color hers.
func _setup_tertiary_room(lv: Dictionary) -> void:
	has_axe = true
	stripes = 4
	for c: String in ["red", "yellow", "blue", "orange", "green", "purple"] + Tertiary.OWNERS:
		grant(c)
	exit_x = float(lv.get("exit", 0.0))
	for d: Dictionary in lv.get("foes", []):
		var f := _place_foe(d, float(d.x))
		f.facing = int(d.get("facing", -1))
		f.awake = bool(d.get("awake", false))
		f.keep_awake = f.awake
	sable = _add_foe("sable", 0.0, 0.0)
	sable.enter("gone")
	keeper = _add_foe("keeper", 0.0, 0.0)
	keeper.enter("gone")
	events = []


## The room she stands in, as its dictionary in `rooms`, or an empty one outside every room.
func room_at(x: float) -> Dictionary:
	for r: Dictionary in rooms:
		if x >= float(r.x0) and x < float(r.x1):
			return r
	return {}


## The Golden Sanctum. The light objects live in `light` (see light.gd); everything else is the
## usual stage. Nobody from the other stages is here, but the two story foes are kept, gone, so
## that nothing that looks for them finds nothing (as in the parkour course).
func _setup_yellow(lv: Dictionary) -> void:
	has_axe = true
	exit_x = float(lv.get("exit", 0.0))
	light = Light.new()
	light.solids = solids
	light.owns = owns
	light.load_level(lv)
	machines = Machines.new(self)
	machines.load_level(lv)
	sable = _add_foe("sable", 40.0, 0.0)
	sable.enter("gone")
	keeper = _add_foe("keeper", 40.0, 0.0)
	keeper.enter("gone")
	for d: Dictionary in lv.get("foes", []):
		add_yellow_foe(d)
	if vigil != null and lv.has("arena"):
		# the Keeper keeps to its roof deck, a few steps either side of its dais
		vigil.lo = float(lv.arena[0]) + 16.0
		vigil.hi = float(lv.arena[1]) - 16.0
	# the light as it is before the first frame: a moth that begins on its beam already stops it
	_collect_blockers()
	light.step()
	light.events = []


## A foe of the tower from a level's entry {kind, x, y?, facing?, socket?, roam?}. A lens-eye or a moth
## hangs at y (its lowest edge); the rest stand on the floor under x.
func add_yellow_foe(d: Dictionary) -> Foe:
	var kind := String(d.kind)
	var roam := 130.0 if kind == "acolyte" else (90.0 if kind == "cog" else (60.0 if kind == "moth" else 0.0))
	var f := _add_foe(kind, float(d.x), float(d.get("roam", roam)))
	f.facing = int(d.get("facing", -1))
	f.socket = String(d.get("socket", ""))
	f.awake = bool(d.get("awake", false))
	f.keep_awake = f.awake
	if d.has("state"):
		f.rest_state = String(d.state)    # a moth that begins on its beam, feeding
		f.enter(f.rest_state)
	if d.has("y"):
		f.y = float(d.y)
		f.home_y = f.y
	if kind == "vigil":
		vigil = f
	return f


## The blue world. She comes on the ferryman's boat from the village lake: blue is hers at the
## jetty, where the boat pushes off, and the crossing teaches the ice. Wing 1 follows on foot.
func _setup_blue(lv: Dictionary) -> void:
	has_axe = true
	has_red = true
	stripes = 1
	exit_x = lv.exit
	# the level file is shared by every game made from it: the pits are copied before the basins join them
	pits = lv.pits.duplicate(true)
	for pit: Array in pits:
		waters.append({"x0": float(pit[0]), "x1": float(pit[1]), "top": ground + WATER_DIP, "bed": INF,
			"deep": true, "dry": false})
	for w: Array in lv.get("shallows", []):
		waters.append({"x0": float(w[0]), "x1": float(w[1]), "top": ground - float(w[2]), "bed": ground,
			"deep": false, "dry": false})
	gates = lv.get("gates", {}).duplicate()
	for d: Dictionary in lv.get("basins", []):
		var w := {"id": String(d.id), "x0": float(d.x0), "x1": float(d.x1), "bed": float(d.bed), "top": float(d.level),
			"cap": float(d.get("cap", -INF)), "tide": d.get("tide", {}), "flow": d.get("flow", {}), "deep": false, "dry": false}
		_basin_flags(w)
		waters.append(w)
		basins.append(w)
		pits.append([w.x0, w.x1])
	for d: Dictionary in lv.get("bells", []):
		bells.append({"x": float(d.x), "y": float(d.y), "gate": String(d.gate), "rest": 0})
	for d: Dictionary in lv.get("sluices", []):
		sluices.append({"a": basin(String(d.a)), "b": basin(String(d.get("b", ""))), "to": float(d.get("to", 0.0)),
			"rate": float(d.rate), "gate": String(d.get("gate", ""))})
	for d: Dictionary in lv.get("falls", []):
		var x := float(d.x)
		var top := float(d.top)
		blocks.append({"rect": Rect2(x, top, float(d.w), 1.0), "kind": "ice", "open": true, "hanging": true})
		falls.append({"id": String(d.id), "x": x, "w": float(d.w), "top": top, "bottom": float(d.get("bottom", ground)),
			"into": basin(String(d.get("into", ""))), "rate": float(d.get("rate", 0.0)), "gate": String(d.get("gate", "")),
			"block": blocks.size() - 1})
	_stand_blocks()
	tide = lv.get("tide", {})
	tide_offset = int(tide.get("offset", 0))
	base_platforms = platforms.duplicate()
	var b: Dictionary = lv.boat
	boat = {"x": float(b.from), "w": float(b.w), "from": float(b.from), "to": float(b.to),
		"speed": float(b.speed), "on": false, "moved": 0.0}
	if lv.has("arena"):
		arena = [float(lv.arena[0]), float(lv.arena[1])]
		# the Altar's floor floods in the Keeper's third phase: dry until then
		waters.append({"x0": float(arena[0]), "x1": float(arena[1]), "top": ground, "bed": ground, "deep": false, "dry": true,
			"arena": true})
	altar_x = float(lv.get("altar", 0.0))
	ringer_x = float(lv.get("ringer", -1.0))
	ferryman_x = float(lv.get("ferryman", -1.0))
	if lv.has("lesson"):
		var ls: Dictionary = lv.lesson
		lesson = {"x": float(ls.x), "bell": float(ls.bell), "puddle": [float(ls.puddle[0]), float(ls.puddle[1])], "t": -1,
			"rx": float(ls.x), "water": 1.0, "ice": 0.0}
	for d: Dictionary in lv.get("drips", []):
		drips.append({"x": float(d.x), "period": int(d.period), "offset": int(d.offset), "mark": int(d.get("mark", TEARS_MARK))})
	for d: Dictionary in lv.foes:
		var f := _add_foe(d.kind, d.x, float(d.get("roam", 90.0)))
		f.facing = int(d.get("facing", -1))
		f.reform = int(d.get("reform", 0))
		if d.has("y"):
			f.y = float(d.y)
			f.home_y = f.y
			f.perch = f.y
		if f.spec.get("sea", false):
			_keep_in_water(f)
		if f.kind == "weeper" and not arena.is_empty():
			f.lo = float(arena[0]) + 40.0
			f.hi = float(arena[1]) - 40.0
	sable = _add_foe("sable", 0.0, 0.0)
	sable.enter("gone")
	keeper = _add_foe("keeper", 0.0, 0.0)
	keeper.enter("gone")
	_set_platforms()


## A basin by its name, or {}.
func basin(id: String) -> Dictionary:
	for w: Dictionary in basins:
		if w.id == id:
			return w
	return {}


## Dry when the water is down to the bed; deep when there is more than DEEP of it.
func _basin_flags(w: Dictionary) -> void:
	w.dry = float(w.top) >= float(w.bed) - 0.01
	w.deep = float(w.bed) - float(w.top) > DEEP


## The ledges this frame: the stage's own, the boat's deck, the slab of ice, and the head of any
## foe held in ice by a blue parry.
func _set_platforms() -> void:
	platforms = base_platforms.duplicate()
	if not boat.is_empty():
		platforms.append(Rect2(boat.x, ground, boat.w, 4))
	if ice.get("kind", "") == "slab":
		platforms.append(Rect2(ice.x - ICE.w * 0.5, ice.y, ICE.w, 4))
	if veins != null:
		for s: Dictionary in veins.slabs:
			platforms.append(Rect2(s.x - ICE.w * 0.5, s.y, ICE.w, 4))
	for wv: Dictionary in tide_waves:
		if wv.frozen > 0:
			platforms.append(Rect2(wv.x - WAVE_HALF, ground - WAVE_TALL, WAVE_HALF * 2.0, 4.0))
	for f: Foe in foes:
		if f.frozen > 0 and f.state != "dead" and f.state != "gone":
			platforms.append(Rect2(f.x - 12.0, f.y - float(f.spec.tall), 24.0, 4.0))


## The water at a point, or {}. A dry basin has none.
func water_at(x: float) -> Dictionary:
	for w: Dictionary in waters:
		if x > w.x0 and x < w.x1 and not w.dry:
			return w
	return {}


## The bed under a point: a basin's floor, or INF over open water with no bottom.
func _bed_at(x: float) -> float:
	for w: Dictionary in basins:
		if x > w.x0 and x < w.x1:
			return float(w.bed)
	return INF


func pit_at(x: float) -> bool:
	for pit: Array in pits:
		if x > pit[0] and x < pit[1]:
			return true
	return false


## A gate with no name is always open.
func _open(g: String) -> bool:
	return g == "" or bool(gates.get(g, false))


## She stands on the slab of ice.
func on_ice() -> bool:
	var p := iris
	if veins != null:
		for s: Dictionary in veins.slabs:
			if p.on_ground and absf(p.y - s.y) < 0.5 and absf(p.x - s.x) <= ICE.w * 0.5 + 0.5:
				return true
		return false
	return ice.get("kind", "") == "slab" and p.on_ground and absf(p.y - ice.y) < 0.5 \
			and absf(p.x - ice.x) <= ICE.w * 0.5 + 0.5


## She stands on the boat's deck.
func on_boat() -> bool:
	var p := iris
	return not boat.is_empty() and p.on_ground and absf(p.y - ground) < 0.5 \
			and p.x >= boat.x and p.x <= boat.x + boat.w and water_at(p.x).get("deep", false)


# ---------------------------------------------------------------- the tide
func _tide_period() -> int:
	return int(tide.low) + int(tide.rise) + int(tide.high) + int(tide.fall)


func tide_t(lag := 0) -> int:
	return posmod(frame + tide_offset + lag, _tide_period())


## "low", "rise", "high" or "fall".
func tide_stage(lag := 0) -> String:
	if tide.is_empty():
		return "low"
	var t := tide_t(lag)
	if t < int(tide.low):
		return "low"
	if t < int(tide.low) + int(tide.rise):
		return "rise"
	if t < int(tide.low) + int(tide.rise) + int(tide.high):
		return "high"
	return "fall"


## 0 at low water, 1 at high, in between on the turns.
func tide_s(lag := 0) -> float:
	if tide.is_empty():
		return 0.0
	var t := tide_t(lag)
	var lo := int(tide.low)
	var ri := int(tide.rise)
	var hi := int(tide.high)
	if t < lo:
		return 0.0
	if t < lo + ri:
		return float(t - lo) / float(ri)
	if t < lo + ri + hi:
		return 1.0
	return 1.0 - float(t - lo - ri - hi) / float(tide.fall)


## Each turn of the tide is tolled a while before it comes, with no words: the same idea as a cue.
func _tide_events() -> void:
	if tide.is_empty():
		return
	var t := tide_t()
	var period := _tide_period()
	var starts := [[0, "low"], [int(tide.low), "rise"], [int(tide.low) + int(tide.rise), "high"],
		[int(tide.low) + int(tide.rise) + int(tide.high), "fall"]]
	for st: Array in starts:
		if t == posmod(int(st[0]) - int(tide.get("toll", 60)), period):
			events.append({"type": "tide_toll", "next": st[1]})
		if t == int(st[0]):
			events.append({"type": "tide_turn", "stage": st[1]})


# ---------------------------------------------------------------- how water moves
func _flow() -> void:
	if quiet != null:
		return
	if drained:
		# the blue is hers: every basin goes down to its bed and stays there
		for w: Dictionary in basins:
			w.top = move_toward(float(w.top), float(w.bed), DRAIN_RATE)
			_basin_flags(w)
		return
	for w: Dictionary in basins:
		var td: Dictionary = w.tide
		if not td.is_empty() and _open(String(td.get("gate", ""))):
			w.top = move_toward(float(w.top), lerpf(float(td.low), float(td.high), tide_s(int(td.get("lag", 0)))), TIDE_RATE)
	for sl: Dictionary in sluices:
		if not _open(sl.gate):
			continue
		var a: Dictionary = sl.a
		if sl.b.is_empty():
			a.top = move_toward(float(a.top), clampf(sl.to, float(a.cap), float(a.bed)), sl.rate)
		else:
			_pour(a, sl.b, sl.rate)
	for i in falls.size():
		var fa: Dictionary = falls[i]
		if _flowing(i) and not fa.into.is_empty():
			var w: Dictionary = fa.into
			w.top = maxf(float(w.top) - fa.rate, float(w.cap))
	for w: Dictionary in basins:
		w.top = clampf(float(w.top), float(w.cap), float(w.bed))
		_basin_flags(w)


## Water runs from the higher of two joined basins to the lower, keeping its volume, until they
## stand level.
func _pour(a: Dictionary, b: Dictionary, rate: float) -> void:
	if absf(float(a.top) - float(b.top)) < 0.001:
		return
	var hi: Dictionary = a if float(a.top) < float(b.top) else b
	var lo: Dictionary = b if hi == a else a
	var wh: float = hi.x1 - hi.x0
	var wl: float = lo.x1 - lo.x0
	var even: float = (wh * float(hi.top) + wl * float(lo.top)) / (wh + wl)
	var dh := minf(rate, minf(even - float(hi.top), float(hi.bed) - float(hi.top)))
	var dl := minf(dh * wh / wl, float(lo.top) - float(lo.cap))
	dh = dl * wl / wh
	hi.top = float(hi.top) + dh
	lo.top = float(lo.top) - dl


## The current along a basin this frame: always, with the tide's ebb or flood, or while a gate is open.
func _current(w: Dictionary) -> float:
	var fl: Dictionary = w.get("flow", {})
	if fl.is_empty():
		return 0.0
	var v := float(fl.dir) * float(fl.speed)
	var st := tide_stage()
	match String(fl.when):
		"always":
			return v
		"ebb":
			return v if st == "fall" else (-v if st == "rise" else 0.0)
		"flood":
			return v if st == "rise" else (-v if st == "fall" else 0.0)
		_:
			return v if _open(String(fl.when)) else 0.0


# ---------------------------------------------------------------- falls
func _fall_bottom(fa: Dictionary) -> float:
	if fa.into.is_empty():
		return fa.bottom
	return float(fa.into.bed) if fa.into.dry else float(fa.into.top)


func _flowing(i: int) -> bool:
	return _open(falls[i].gate) and not (ice.get("kind", "") == "fall" and int(ice.i) == i)


# ---------------------------------------------------------------- ice
## There is only ever one ice: a slab, or a frozen fall. This takes it away.
func _melt_ice() -> void:
	if veins != null:
		veins.melt_all()
		return
	if ice.is_empty():
		return
	events.append({"type": "ice_melt", "pos": Vector2(ice.x, ice.y), "kind": ice.kind})
	if ice.kind == "fall":
		blocks[falls[ice.i].block].open = true
		_stand_blocks()
	ice = {}
	_set_platforms()


## A blue blow near water freezes it: a falling ribbon of water whole, or a slab of a deep surface.
## Returns whether it made ice.
func _freeze_water(x: float, y: float) -> bool:
	if ice_cool > 0:
		return false
	if veins != null:
		return veins.freeze(x, y)
	if stage != "blue":
		return false
	var p := iris
	for wv: Dictionary in tide_waves:
		# a blue cut at the wave holds it: it stands as a step of ice for a while
		if wv.frozen == 0 and absf(float(wv.x) - x) < 40.0 and y > ground - 70.0 and y < ground + 4.0:
			wv.frozen = WAVE_LIFE
			ice_cool = int(ICE.cooldown)
			events.append({"type": "wave_freeze", "pos": Vector2(wv.x, ground - WAVE_TALL * 0.5)})
			_set_platforms()
			return true
	for i in falls.size():
		var fa: Dictionary = falls[i]
		var bot := _fall_bottom(fa)
		if _flowing(i) and x >= fa.x - 8.0 and x <= fa.x + fa.w + 8.0 and y >= fa.top and y <= bot + 60.0:
			if p.x + HALF > fa.x and p.x - HALF < fa.x + fa.w and p.y > fa.top and p.y - TALL < bot:
				return false  # she stands in it: it would freeze around her
			_melt_ice()
			var b: Dictionary = blocks[fa.block]
			b.rect = Rect2(fa.x, fa.top, fa.w, bot - fa.top)
			b.hanging = bot < ground - 0.5
			b.open = false
			_stand_blocks()
			ice = {"kind": "fall", "i": i, "x": fa.x + fa.w * 0.5, "y": fa.top, "t": 0}
			ice_cool = int(ICE.cooldown)
			events.append({"type": "ice", "fall": fa.id, "pos": Vector2(fa.x + fa.w * 0.5, y)})
			return true
	var w := water_at(x)
	if w.is_empty() or not w.deep or y > float(w.top) + 4.0 or float(w.top) - y > float(ICE.reach_y):
		return false
	_melt_ice()
	var cx := clampf(x, float(w.x0) + ICE.w * 0.5, float(w.x1) - ICE.w * 0.5)
	ice = {"kind": "slab", "x": cx, "y": float(w.top), "t": 0, "w": w if w.has("id") else {}}
	ice_cool = int(ICE.cooldown)
	events.append({"type": "ice", "pos": Vector2(cx, float(w.top))})
	_set_platforms()
	return true


## Before her own movement each frame: the tide and the water move, the ice ages, rides its water
## and melts, and the boat rows on with her on it.
func _blue_world() -> void:
	var p := iris
	_tide_events()
	_flow()
	_drips_step()
	_lesson_step()
	if not arena.is_empty():
		_weeper_step()
	for b: Dictionary in bells:
		if b.rest > 0:
			b.rest -= 1
	if ice_cool > 0:
		ice_cool -= 1
	if not ice.is_empty():
		ice.t += 1
		if ice.t == int(ICE.life) - int(ICE.crack):
			events.append({"type": "ice_crack", "pos": Vector2(ice.x, ice.y)})
		if ice.t >= int(ICE.life):
			_melt_ice()
	if ice.get("kind", "") == "slab" and not ice.w.is_empty():
		var w: Dictionary = ice.w
		if not w.deep or w.dry:
			_melt_ice()
		else:
			var aboard := on_ice()
			var nx := clampf(float(ice.x) + _current(w), float(w.x0) + 16.0, float(w.x1) - 16.0)
			var ny: float = w.top
			if aboard:
				if _fits(p.x + nx - float(ice.x), ny, TALL):
					p.x += nx - float(ice.x)
					p.y = ny
				else:
					nx = ice.x  # pinned under stone: the water goes over her
					ny = ice.y
			ice.x = nx
			ice.y = ny
	if not boat.is_empty():
		var aboard := on_boat()
		if aboard and not boat.on and boat.x < boat.to:
			boat.on = true
			if not owns("blue"):
				grant("blue")
				events.append({"type": "blue_granted", "pos": Vector2(p.x, p.y - 40.0)})
		if boat.on and boat.x < boat.to:
			var step: float = minf(float(boat.speed), boat.to - boat.x)
			boat.x += step
			boat.moved += step
			if aboard:
				p.x += step
			if boat.x >= boat.to:
				events.append({"type": "boat_stall", "pos": Vector2(boat.x + boat.w, ground)})
	_set_platforms()


## A sea thing stays in the water it was set in: its ground is that water's width, less a little at each end.
func _keep_in_water(f: Foe) -> void:
	for w: Dictionary in waters:
		if not w.deep and not w.get("arena", false) and not w.has("id") and f.x >= float(w.x0) and f.x <= float(w.x1):
			f.lo = maxf(f.lo, float(w.x0) + 12.0)
			f.hi = minf(f.hi, float(w.x1) - 12.0)
			return


## The bell-ringer's wordless lesson, in the first room after the crossing: when she comes near he walks to his bell and rings
## it, the water of a puddle falls, he touches what is left and it freezes over. He says nothing and the game says nothing.
## It is scenery (the puddle and its ice are not rules), so it can never harm a run; it plays once.
func _lesson_step() -> void:
	if lesson.is_empty():
		return
	var ls := lesson
	if int(ls.t) < 0:
		if iris.state != "dead" and absf(iris.x - float(ls.x)) <= LESSON_WAKE and owns("blue"):
			ls.t = 0
			events.append({"type": "lesson_begin", "pos": Vector2(float(ls.x), ground - 30.0)})
		return
	if int(ls.t) >= LESSON_END:
		return
	ls.t = int(ls.t) + 1
	var t := int(ls.t)
	var at := float(ls.bell) - 16.0
	if t <= LESSON_WALK:
		ls.rx = lerpf(float(ls.x), at, float(t) / float(LESSON_WALK))
	if t == LESSON_RING:
		events.append({"type": "lesson_ring", "pos": Vector2(float(ls.bell), ground - 40.0)})
	if t > LESSON_RING and t <= LESSON_RING + LESSON_FALL:
		ls.water = 1.0 - 0.8 * float(t - LESSON_RING) / float(LESSON_FALL)
	if t == LESSON_RING + LESSON_FALL + 20:
		events.append({"type": "lesson_freeze", "pos": Vector2((float(ls.puddle[0]) + float(ls.puddle[1])) * 0.5, ground)})
	if t > LESSON_RING + LESSON_FALL + 20 and t <= LESSON_RING + LESSON_FALL + 20 + LESSON_FREEZE:
		ls.ice = float(t - LESSON_RING - LESSON_FALL - 20) / float(LESSON_FREEZE)
	if t == LESSON_END:
		events.append({"type": "lesson_end", "pos": Vector2(float(ls.rx), ground - 30.0)})


## The belfry's tears: each column is marked on the floor `mark` frames before its drop, and drops every `period`.
## Each drop covers TEARS_HALF either side of its middle and costs one hit.
func drip_phase(d: Dictionary) -> int:
	return posmod(frame + int(d.offset), int(d.period))


## Whether a column's mark is showing (the drop is coming).
func drip_marked(d: Dictionary) -> bool:
	return drip_phase(d) >= int(d.period) - int(d.mark)


func _drips_step() -> void:
	var p := iris
	if ringer_x >= 0.0 and frame % RINGER_EVERY == RINGER_EVERY / 2:
		events.append({"type": "ringer_toll", "pos": Vector2(ringer_x, ground - 100.0)})   # the last bell-ringer, still ringing the hours
	for d: Dictionary in drips:
		var ph := drip_phase(d)
		if ph == int(d.period) - int(d.mark):
			events.append({"type": "drip_mark", "pos": Vector2(d.x, ground)})
		if ph == 0:
			events.append({"type": "tear", "pos": Vector2(d.x, ground)})
			if p.state != "dead" and absf(p.x - float(d.x)) < TEARS_HALF + HALF and not _dodging() and p.safe == 0:
				_hurt(1, 0.0, Vector2(p.x, p.y - 22.0), "tears")


## A blow rings a bell it reaches: the bell's gate opens, or shuts again.
func _ring_bells() -> void:
	var p := iris
	for b: Dictionary in bells:
		var ahead: float = (b.x - p.x) * p.facing
		if b.rest == 0 and ahead > -12.0 and ahead < SEAL_REACH and absf(b.y - (p.y - 24.0)) < 34.0:
			gates[b.gate] = not bool(gates.get(b.gate, false))
			b.rest = BELL_REST
			events.append({"type": "bell", "pos": Vector2(b.x, b.y), "gate": b.gate, "open": gates[b.gate]})



## The last keeper's hall (finale.gd, final.json): the keeper at its cairn, the hall's `arena`, and nothing else. She comes in
## with what she has taken (the carry's `owned`, granted at the end of `_init`) and the axe; the stage is gray.
func _setup_final(lv: Dictionary) -> void:
	has_axe = true
	arena = [float(lv.arena[0]), float(lv.arena[1])]
	var k := _add_foe("chromarch", float(lv.keeper), 0.0)
	k.facing = -1
	k.lo = float(arena[0]) + 40.0
	k.hi = float(arena[1]) - 40.0
	sable = _add_foe("sable", 40.0, 0.0)
	sable.enter("gone")
	keeper = _add_foe("keeper", 40.0, 0.0)
	keeper.enter("gone")


## The first foe of this kind, or null.
func _find_kind(kind: String) -> Foe:
	for f: Foe in foes:
		if f.kind == kind:
			return f
	return null


## The Ember Hearth: an empty road for now (no foes, no art of its own: it borrows Gray Hollow's
## picture as a backdrop, as the parkour course does). Everything it will hold is built in slices
## on top of this one (docs: the orange world design document, section 12). The way in needs red
## and yellow (`route_open("orange")`); orange itself is the Hearthwarden's gift (`grant("orange")`),
## worn through the shared color input (docs/colors.md): a mix, so offensive, and no parry.
func _setup_orange(lv: Dictionary) -> void:
	flame = Flame.new(lv.get("wicks", {}))
	# the light is the yellow's: her shine lights a wick end. The road has no lamps or mirrors of its own yet.
	light = Light.new()
	light.solids = solids
	light.owns = owns
	light.load_level(lv)
	machines = Machines.new(self)
	machines.load_level({})   # (yellow's machines read the level's "machines"; the hearth's are its own, under `hearth`)
	if lv.has("arena"):
		arena = [float(lv.arena[0]), float(lv.arena[1])]    # the Hearthwarden's hall
	exit_x = float(lv.get("exit", 0.0))
	for d: Dictionary in lv.get("foes", []):
		add_hearth_foe(d)
	hearth = HearthMachines.new(lv.get("machines", []))
	bakers = lv.get("bakers", [])
	drops = lv.get("drops", [])
	drops_due.clear()
	drop_fired.clear()
	hearth_rooms = lv.get("rooms", [])
	_sync_hearth(hearth.all_solids())
	has_axe = true
	has_red = true
	grant("yellow")
	stripes = 2     # red and yellow: the Hearthwarden's is the third
	sable = _add_foe("sable", 40.0, 0.0)
	sable.enter("gone")
	keeper = _add_foe("keeper", 40.0, 0.0)
	keeper.enter("gone")


## A foe of the Ember Hearth from a level entry {kind, x, facing?, feed?, roam?}.
func add_hearth_foe(d: Dictionary) -> Foe:
	var kind := String(d.kind)
	var roam := 200.0 if kind == "hearth_hound" else (60.0 if kind == "bellows" else 80.0)
	var f := _add_foe(kind, float(d.x), float(d.get("roam", roam)))
	f.facing = int(d.get("facing", -1))
	f.feed = String(d.get("feed", ""))
	if kind == "hearthwarden":
		hearthwarden = f
		if not arena.is_empty():
			f.lo = float(arena[0]) + 20.0       # it keeps to its hall
			f.hi = float(arena[1]) - 20.0
	return f


## The Ember Hearth's own rules, a frame at a time. (So far: the flame. Slices add the machines,
## the foes and the boss here.)
func _story_orange() -> void:
	_story_hearthwarden()
	flame.step()
	# the baker lights her wick when she comes by, if it has not been lit (a room that was reset is lit again)
	for b: Dictionary in bakers:
		if iris.state != "dead" and iris.x >= float(b.at) and iris.x <= float(b.at) + 300.0 and flame.nodes.has(String(b.node)) and not flame.node_touched(String(b.node)):
			flame.light_node(String(b.node))
	for e: Dictionary in flame.events:
		events.append(e.merged({"type": "flame_" + String(e.type)}, true))
		if e.type == "lit":
			for d: Dictionary in drops:
				if d.has("node") and String(d.node) == String(e.node):
					for k in int(d.get("n", 3)):
						drops_due.append([frame + k * int(d.get("gap", 24)), String(d.edge), float(d.get("s", 10.0)), int(d.get("dir", 1))])
	# a drop with an `at` goes off when she steps past that x (the runners leave a far end when she steps on the first table)
	for d: Dictionary in drops:
		if d.has("at") and not drop_fired.has(_drop_key(d)) and iris.state != "dead" and iris.on_ground \
				and iris.x >= float(d.at) and iris.x < float(d.get("until", float(d.at) + 400.0)):
			drop_fired[_drop_key(d)] = true
			for k in int(d.get("n", 3)):
				drops_due.append([frame + int(d.get("d0", 0)) + k * int(d.get("gap", 24)), String(d.edge), float(d.get("s", 10.0)), int(d.get("dir", 1))])
	for i in range(drops_due.size() - 1, -1, -1):
		if frame >= int(drops_due[i][0]):
			if flame.spawn_runner(String(drops_due[i][1]), float(drops_due[i][2]), int(drops_due[i][3])):
				events.append({"type": "runner_drop", "edge": String(drops_due[i][1])})
			drops_due.remove_at(i)
	# a room she has gone back out of, with its puzzle unsolved, is as it began: she can come at it again
	for r: Dictionary in hearth_rooms:
		if iris.x < float(r.at) - 6.0 and quiet == null:
			_mend_room(r)
	_feed_foes()
	_shine_wicks()
	if iris.state != "dead" and phase() == "active" and not attack_spec().is_empty():
		# her blade puts a wickrunner out
		var reach := float(attack_spec().reach)
		flame.kill_runners(Vector2(iris.x + iris.facing * reach * 0.5, iris.y - 6.0), reach * 0.6 + 4.0, 24.0)
	var changed := hearth.step(func(id: String) -> bool: return flame.nodes.has(id) and flame.is_lit(id), _hearth_someone_in)
	for e: Dictionary in hearth.events:
		events.append(e)
	_sync_hearth(changed)
	var p := iris
	if p.state != "dead" and p.safe <= 0 and not _dodging() and p.on_ground:
		# the head of a front hurts what stands on the wick as it passes; a flaring grate hurts too
		if flame.hot(Vector2(p.x, p.y - 2.0), 5.0):
			_hurt(1, -p.facing * 1.5, Vector2(p.x, p.y - 8.0), "flame")
		elif hearth.scorches(p.x, p.y):
			_hurt(1, -p.facing * 1.5, Vector2(p.x, p.y - 8.0), "heat")


## The Hearthwarden's hall: the fight begins as she steps in past the door and holds her there (the hall's heat shuts the
## way back until it falls). When it is down she is walked to its feet and kneels, the orange crosses to her, and the
## way on opens: past the hearth, the level is over.
func _story_hearthwarden() -> void:
	var p := iris
	if done or arena.is_empty():
		return
	if hearthwarden != null:
		if not warden_on and not warden_done and hearthwarden.state == "idle" and p.x > float(arena[0]) + 34.0 \
				and p.on_ground and p.state != "dead":
			warden_on = true
			locked = Vector2(float(arena[0]) + 8.0, float(arena[1]) - 8.0)
			events.append({"type": "hearthwarden"})
		if warden_done:
			warden_t += 1
			# it is down: she is walked to its feet and kneels, and the orange comes to her
			if warden_t > 90 and not warden_taken and not led and p.state == "free" and p.on_ground:
				_begin_lead(warden_take_spot())
	# the way out: past the hearth, with the orange, the level is over
	if warden_taken and exit_x > 0.0 and p.x >= exit_x and p.on_ground and p.state == "free":
		done = true
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "flash", "pos": Vector2(exit_x + 70.0, p.y - 36.0), "last": true})
		events.append({"type": "exit"})


## Where she kneels to the fallen Hearthwarden: a little west of its body, inside the hall.
func warden_take_spot() -> float:
	return clampf(hearthwarden.x - TAKE_STAND, float(arena[0]) + 8.0, float(arena[1]) - 8.0)


## The orange leaves the dying hearth in its chest as sparks and crosses to her eye; then the hall's door opens.
func _take_orange() -> void:
	var p := iris
	var at := Vector2(hearthwarden.x, hearthwarden.y - 56.0)
	if p.t == TAKE_KNEEL:
		events.append({"type": "absorb", "pos": at})
	if p.t == TAKE_KNEEL + ABSORB_FRAMES:
		grant("orange")
		warden_taken = true
		stripes = mini(maxi(stripes, 0) + 1, 4)
		p.stance = "orange"
		events.append({"type": "orange_returns", "pos": at})
	if p.t >= TAKE_KNEEL + ABSORB_FRAMES + TAKE_RISE:
		p.enter("free")
		events.append({"type": "hearth_opens", "pos": Vector2(float(arena[1]) - 20.0, ground - 40.0)})


## --- the orange stance's effects ---

## A blow of hers landed in orange. A sword hit is followed by an echo from where it landed; any
## blow leaves the foe burning. (No parry in the stance: that is in `Colors.can_parry`.)
func _orange_landed(f: Foe, damage: int, heavy: bool, at: Vector2) -> void:
	if f.state != "dead" and int(f.spec.hp) > 0 and not f.spec.get("fireproof", false):
		_set_ember(f)
	if heavy:
		return
	var p := iris
	p.echo_acc += ECHO_SHARE * float(damage)
	var dealt := int(p.echo_acc)
	p.echo_acc -= float(dealt)
	echoes.append({"t": ECHO_DELAY + 1, "foe": f, "dmg": dealt, "pos": at})


func _set_ember(f: Foe) -> bool:
	if f.ember > 0:
		f.ember = EMBER_TICKS
		return false
	f.ember = EMBER_TICKS
	f.ember_t = 0
	events.append({"type": "ignite", "pos": Vector2(f.x, f.y - f.spec.tall * 0.5), "foe": f.kind})
	return true


func _burning() -> bool:
	for f: Foe in foes:
		if f.ember > 0:
			return true
	return false


## A heavy swing in orange sets a line of flame down on the ground in front of her.
func _spawn_trail() -> void:
	var p := iris
	var a := p.x + p.facing * 8.0
	var b := p.x + p.facing * float(HEAVY.reach)
	trails.append({"x0": minf(a, b), "x1": maxf(a, b), "y": p.y, "t": TRAIL_FRAMES, "burnt": []})
	events.append({"type": "trail", "x0": minf(a, b), "x1": maxf(a, b), "y": p.y})


## One frame of echoes, flame on the ground and burning spreading.
func _orange_tick() -> void:
	var p := iris
	var left := []
	for e: Dictionary in echoes:
		e.t -= 1
		if e.t > 0:
			left.append(e)
			continue
		var f: Foe = e.foe
		if f.state == "dead" or f.state == "gone":
			continue
		events.append({"type": "echo", "pos": e.pos, "foe": f.kind, "dmg": e.dmg})
		if int(e.dmg) > 0:
			_damage(f, int(e.dmg), false, "echo")
	echoes = left
	var live := []
	for t: Dictionary in trails:
		t.t -= 1
		for f: Foe in foes:
			if f.state == "dead" or f.state == "gone" or int(f.spec.hp) <= 0 or t.burnt.has(f) or f.spec.get("fireproof", false):
				continue
			if f.x >= t.x0 and f.x <= t.x1 and absf(f.y - t.y) < 10.0:
				t.burnt.append(f)
				_set_ember(f)
				_damage(f, 1, false, "flame")
		# hostile to her as well: stepping into it costs a hit
		if p.state != "dead" and p.safe <= 0 and not _dodging() and p.on_ground and p.x >= t.x0 and p.x <= t.x1 \
				and absf(p.y - t.y) < 10.0:
			_hurt(1, -p.facing * 1.5, Vector2(p.x, p.y - 8.0), "flame")
		if t.t > 0:
			live.append(t)
	trails = live
	# a burning foe that touches another sets it burning
	for f: Foe in foes:
		if f.ember <= 0 or f.state == "dead":
			continue
		for g: Foe in foes:
			if g != f and g.ember <= 0 and g.state != "dead" and g.state != "gone" and int(g.spec.hp) > 0 \
					and not g.spec.get("fireproof", false) and absf(g.x - f.x) <= EMBER_SPREAD and absf(g.y - f.y) < 30.0:
				_set_ember(g)


## Her shine on a wick end for SHINE_HOLD frames lights it; one it leaves resets.
func _shine_wicks() -> void:
	var touching := {}
	for b: Light.Beam in light.beams:
		if b.owner_id != "iris" or b.hostile:
			continue
		for pt: Dictionary in flame.light_points():
			for i in b.points.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(pt.pos, b.points[i], b.points[i + 1])
				if q.distance_to(pt.pos) <= SHINE_WICK_SLACK:
					touching[pt.key] = pt.pos
					break
	var held := {}
	for k: String in touching:
		held[k] = int(wick_hold.get(k, 0)) + 1
		if int(held[k]) >= SHINE_HOLD:
			flame.light_near(touching[k], 1.0)
			held.erase(k)
	wick_hold = held


## A room that is not solved put back as it began: its wicks whole and unlit, its bowls out, its runners to come again.
func _mend_room(r: Dictionary) -> void:
	if flame.room_solved(r.nodes):
		return
	if flame.room_dirty(r.edges, r.nodes):
		flame.reset_room(r.edges, r.nodes)
	for d: Dictionary in drops:
		if d.has("at") and float(d.at) >= float(r.at) and float(d.at) < float(r.past):
			drop_fired.erase(_drop_key(d))
			for i in range(drops_due.size() - 1, -1, -1):
				if String(drops_due[i][1]) == String(d.edge):
					drops_due.remove_at(i)


func _drop_key(d: Dictionary) -> String:
	return "%s@%s" % [String(d.edge), str(d.at)]


## Whether wickrunners are still to come onto a wick (a drop on its way) or are running on it.
func runners_coming(edge_id: String) -> bool:
	for due: Array in drops_due:
		if String(due[1]) == edge_id:
			return true
	if flame != null and flame.edges.has(edge_id):
		for f: Flame.Front in (flame.edges[edge_id] as Flame.Edge).fronts:
			if f.runner:
				return true
	return false


## A bellows-man fed by a wick gutters when the wick is cut 130 px or more from it. It gutters for 240 frames and
## then rekindles: a second cut (another place on the wick) puts it out again.
func _feed_foes() -> void:
	for f: Foe in foes:
		if f.feed == "" or f.state == "dead" or not flame.edges.has(f.feed):
			continue
		var e: Flame.Edge = flame.edges[f.feed]
		if e.gaps.is_empty():
			f.fed_seen = []   # the feed was mended (the room put right): the next cut is the first again
		if f.fed_cut and f.state != "stagger":
			f.fed_cut = false   # rekindled
		if f.fed_cut:
			continue
		if f.kind == "hearthwarden" and (not warden_on or f.gutters >= int(f.spec.gutters)):
			continue   # the Hearthwarden is starved only in its fight, and only so many times
		for g: Array in e.gaps:
			# (a cut that runs into one it has already guttered for, a second slash near the first, is the same cut)
			if f.fed_seen.any(func(h: Array) -> bool: return int(g[0]) <= int(h[1]) and int(h[0]) <= int(g[1])):
				continue
			if e.pos_at(int(g[0])).distance_to(Vector2(f.home, f.y)) >= 130.0:   # (from where it stands guard, not from where it has crept to)
				f.fed_cut = true
				f.fed_seen = e.gaps.duplicate(true)
				f.enter("stagger")
				f.hit_done = true
				if f.kind == "hearthwarden":
					f.gutters += 1
					f.second = false
					f.stitch = false
					f.stagger_extra = int(f.spec.gutter) - int(f.spec.stagger)
				events.append({"type": "gutter", "pos": Vector2(f.x, f.y - f.spec.tall * 0.5), "foe": f.kind})
				break


## Stands or lowers the walls of the gates and tinder whose state changed.
func _sync_hearth(changed: Array) -> void:
	if changed.is_empty():
		return
	for i: int in changed:
		var g: HearthMachines.Gate = hearth.gate_for(i)
		blocks[i].open = (not g.wall_stands()) if g != null else hearth.tinder_gone(i)
	_stand_blocks()


## Whether Iris or a foe is in the way of a gate (solid `i`): it will not shut on them.
func _hearth_someone_in(i: int) -> bool:
	var r: Rect2 = (blocks[i].rect as Rect2).grow(6.0)
	if r.has_point(Vector2(iris.x, iris.y - 10.0)):
		return true
	for f: Foe in foes:
		if f.state != "dead" and f.state != "gone" and r.has_point(Vector2(f.x, f.y - 10.0)):
			return true
	return false


func _setup_red(lv: Dictionary) -> void:
	has_axe = true
	exit_x = lv.exit
	for d: Dictionary in lv.foes:
		var f := _place_foe(d, float(d.x))
		f.facing = int(d.get("facing", -1))
		f.wakes = String(d.get("wakes", ""))
		if d.kind == "bearer":
			bearer = f
			f.color = "red"  # the banner is the only red there is
			f.lo = lv.arena[0] + 16.0
			f.hi = lv.arena[1] - 16.0
	for s: Dictionary in lv.seals:
		seals.append({"id": String(s.id), "x": float(s.x), "block": int(s.solid), "open": false})
	if lv.has("field"):
		field = Vector2(float(lv.field[0]), float(lv.field[1]))
		field_gate = int(lv.field_gate)
		waves = lv.waves
		wave_cap = int(lv.get("cap", 3))
		wave_breather = int(lv.get("breather", 120))
	for hx: float in lv.herder:
		herd.append({"x": hx, "y": stand_y(hx), "state": "rest", "t": 0, "shown": not herd.is_empty(), "facing": -1})


## The walls that are standing, rebuilt when a sealed way opens.
func _stand_blocks() -> void:
	solids.clear()
	smooth.clear()
	hanging.clear()
	for b: Dictionary in blocks:
		if not b.open:
			solids.append(b.rect)
			smooth.append(b.kind == "gate" or b.kind == "slick" or b.kind == "rust" or b.kind == "comb" or b.kind == "curtain")   # no hold on these: a wall the mixed colors open is not climbed
			hanging.append(bool(b.get("hanging", false)))


## A block that hangs above the ground (a beam, a fallen chimney): she can stand on it, is stopped by
## it at her height, and can slide under it. For trying the slide; no stage has one yet.
func add_block(x: float, top: float, w: float, bottom: float, kind := "beam") -> void:
	blocks.append({"rect": Rect2(x, top, w, bottom - top), "kind": kind, "open": false, "hanging": bottom < ground - 0.5})
	_stand_blocks()


## Where something placed at x stands: the ground, or the raised ground under it.
func stand_y(x: float) -> float:
	var y := ground
	for b: Dictionary in blocks:
		var r: Rect2 = b.rect
		if b.kind == "plateau" and not b.get("hanging", false) and x >= r.position.x and x <= r.end.x and r.position.y < y:
			y = r.position.y
	return y


## A foe as the level file gives it ({kind, spec?}), put at x: its roam, its spec's numbers, a
## dropper up on its rope, a lieutenant paired with the one before it that has no partner yet.
func _place_foe(d: Dictionary, x: float) -> Foe:
	var kind := String(d.kind)
	var roam := 300.0 if kind in ["beast", "gurney"] else (160.0 if kind in ["pike", "bulwark", "dropper", "lieutenant", "warden",
		"stitcher", "bandager", "drop", "clot", "thorn", "creeper", "foreman", "curator", "groundskeeper", "harbormaster", "astronomer", "impresario"] else 0.0)
	if kind == "scrambler":
		roam = 420.0
	var f := _add_foe(kind, x, roam)
	if d.has("spec"):
		# the same kind, run harder: its rules are the kind's, its numbers are the spec's
		f.spec = FOES[String(d.spec)]
		f.base = f.spec
		f.hp = int(f.spec.hp)
	if d.has("color"):
		f.color = String(d.color)
	f.wake_when = String(d.get("wake_when", ""))
	if kind == "dropper":
		f.y = _rest_y(f)
		f.enter("hang")
	if kind == "lieutenant" or kind == "drop":
		for o: Foe in foes:
			if o != f and o.kind == kind and o.partner == null and o.state != "dead" and o.state != "gone":
				o.partner = f
				f.partner = o
				break
	return f


## One of a wave comes in, just off the screen on one side of her (the other side if the field
## ends there), facing her and already roused.
func _spawn_wave_foe(d: Dictionary) -> Foe:
	var p := iris
	var lo := field.x + 40.0
	var hi := field.y - 40.0
	wave_side = -wave_side
	var off := 170.0 if String(d.kind) == "hookman" else 200.0  # a hookman comes in within its throw
	var x := p.x + wave_side * off
	if x < lo or x > hi:
		x = p.x - wave_side * off
	x = clampf(x, lo, hi)
	var f := _place_foe(d, x)
	f.lo = maxf(f.lo, field.x + 20.0)
	f.hi = minf(f.hi, field.y - 20.0)
	f.wave = true
	f.wave_d = d
	f.awake = true
	f.facing = 1 if p.x >= f.x else -1
	events.append({"type": "wave_foe", "foe": f.kind, "pos": Vector2(f.x, f.y)})
	return f


func _start_wave() -> void:
	wave_queue = (waves[wave_i] as Array).duplicate()
	wave_live.clear()
	wave_cool = 0
	events.append({"type": "wave", "index": wave_i, "of": waves.size()})


## The field, every frame while she is in it.
func _run_waves() -> void:
	var still := []
	for f: Foe in wave_live:
		if f.state == "dead" or f.state == "gone":
			continue
		# one she has left far behind (an engine, a hookman: they do not follow) falls back, and
		# comes in again beside her, so a wave is always fought and never walked away from
		f.away = f.away + 1 if absf(f.x - iris.x) > 360.0 else 0
		if f.away > 180 and f.state in ["idle", "approach", "hang", "settle"]:
			f.enter("gone")
			wave_queue.append(f.wave_d)
			continue
		still.append(f)
	wave_live = still
	if wave_rest > 0:
		wave_rest -= 1
		if wave_rest == 0:
			_start_wave()
		return
	if wave_queue.is_empty() and wave_live.is_empty():
		wave_i += 1
		if wave_i >= waves.size():
			_field_won()
		else:
			wave_rest = wave_breather
		return
	if wave_cool > 0:
		wave_cool -= 1
	elif wave_live.size() < wave_cap and not wave_queue.is_empty() and iris.state != "dead":
		wave_live.append(_spawn_wave_foe(wave_queue.pop_front()))
		wave_cool = 30


## The last wave is down: the field lets her go, and its far palisade opens on the bearer's line.
func _field_won() -> void:
	waves_done = true
	field_on = false
	locked = Vector2(-1, -1)
	if field_gate >= 0:
		blocks[field_gate].open = true
		_stand_blocks()
	events.append({"type": "field_won", "pos": Vector2(field.y, iris.y - 40.0)})


## Where a foe waits when nothing is happening: on its floor, or a dropper up on its rope.
func _rest_y(f: Foe) -> float:
	if f.home_y != INF:
		return f.home_y   # a flier's own height
	return stand_y(f.home) - (float(f.spec.hang) if f.kind == "dropper" else 0.0)


func _add_foe(kind: String, at: float, roam: float) -> Foe:
	var f := Foe.new()
	f.kind = kind
	f.spec = FOES[kind]
	f.base = f.spec
	f.hp = f.spec.hp
	f.armor = int(f.spec.get("armor", 0))
	f.x = at
	f.y = stand_y(at)
	f.vy = 0.0
	f.home = at
	f.facing = -1
	f.state = "idle"
	f.color = String(f.spec.get("color", ""))
	f.uid = "%s%d" % [kind, foes.size()]
	if f.spec.get("flies", false) or f.spec.get("fixed", false):
		f.y -= 40.0          # a flier or a mounted eye hangs in the air: a level says exactly where
		f.home_y = f.y
	# it never walks into a pit or through a wall, and it stays on the ground it stands on
	var room: float = f.spec.get("front", 10.0)
	f.lo = maxf(at - roam, room)
	f.hi = minf(at + roam, width - room)
	# It stops short of a pit's lip, but never by more than its own reach less 10 (and never by more
	# than 44): anywhere she can stand between it and the lip, it can still strike her. What keeps a
	# blow from throwing her in is the lip itself (see _physics), not this distance.
	var reach: float = f.spec.get("reach", f.spec.get("toss_reach", 54.0))
	var short := clampf(reach - 10.0, room, 44.0)
	for p: Array in pits:
		if p[1] <= at:
			f.lo = maxf(f.lo, p[1] + short)
		elif p[0] >= at:
			f.hi = minf(f.hi, p[0] - short)
	for i in solids.size():
		var s := solids[i]
		if hanging[i]:
			continue  # nothing is placed under a hanging block
		var under := absf(s.position.y - f.y) < 1.0 and at >= s.position.x and at <= s.end.x
		if under:
			f.lo = maxf(f.lo, s.position.x + room)
			f.hi = minf(f.hi, s.end.x - room)
		elif s.position.y < f.y - 2.0:
			if s.end.x <= at and s.end.x + room > f.lo:
				f.lo = s.end.x + room
				f.lo_hard = true
			elif s.position.x >= at and s.position.x - room < f.hi:
				f.hi = s.position.x - room
				f.hi_hard = true
	foes.append(f)
	return f


## For trying one part of a stage on its own.
##  Gray Hollow: "field", "yard", "ruins", "court", "spark".
##  The Red Kingdom: "trench", "siege", "tower", "front", "after".
## The places a test can start in the Golden Sanctum, in the order she meets them.
const YELLOW_BEATS := ["forecourt", "reflectory", "works", "lenswalk", "keeper", "afterlight"]


##  The blue world: "font", "twins", "well", "culvert", "step", "stair", "weep", "cistern", "veil", "bearers", "choir", "belfry",
##  "undercroft", "altar" (each at its lantern).
func skip_to(beat: String) -> void:
	# whatever was thrown up comes down where it stands
	for f: Foe in foes:
		f.y = _rest_y(f) if f.state != "dead" else f.y
		f.vy = 0.0
	if stage == "final":
		if beat == "stand":
			finale.skip_to_stand()   # the last keeper with its arms down, waiting: to look at the endings
		return
	if stage == "orange":
		# the head of each station, at its lantern: steps, kilns, market, table, hearth (the boss hall)
		var n := ["steps", "kilns", "market", "table", "hearth"].find(beat)
		if n > 0:
			var at: Array = [0, 1, 3, 5, 7]
			lit = int(at[n])
			iris.x = float(lanterns[lit]) + 14.0
			iris.y = stand_y(iris.x)
		return
	if stage == "yellow" or stage == "yellow_room":
		# Each beat of the tower is a lantern (the level's `beats` says which); a level without beats puts
		# her at the lantern of that number, or at its last. Every tier below the beat is lit: its mark burns
		# and its lift runs. "afterlight" is after the Keeper: she has yellow.
		var n := YELLOW_BEATS.find(beat)
		if n < 0:
			return
		var beats: Dictionary = level(stage).get("beats", {})
		lit = mini(int(beats.get(beat, n)), lanterns.size() - 1)
		iris.x = float(lanterns[lit]) + 14.0
		iris.y = lantern_y[lit]
		var tiers_lit := maxi(0, n - 1)
		for s: Dictionary in light.sockets.values():
			if int(s.tier) > 0 and int(s.tier) <= tiers_lit:
				s.done = true
				s.lit = true
		if beat == "afterlight":
			# the Keeper is down and the yellow is hers: she stands at the lantern beyond the deck's east door
			if vigil != null:
				vigil.enter("dead")
				vigil.t = 999
				vigil_on = false
				locked = Vector2(-1, -1)
			has_yellow = true
			stripes = maxi(stripes, 1)        # what the real take gives a run that has beaten only this one
			iris.stance = "yellow"
		return
	if stage == "blue":
		# "landing": over the water, at the Antechamber's lantern; "wing": past the second pool
		var beats := ["crossing", "font", "twins", "well", "culvert", "step", "stair", "weep", "cistern",
			"veil", "bearers", "choir", "belfry", "undercroft", "altar"]
		var n := beats.find({"landing": "font", "door": "cistern"}.get(beat, beat))
		if n <= 0:
			return
		lit = mini(n, lanterns.size() - 1)
		grant("blue")
		boat.x = boat.to
		_to_lantern()
		return
	if stage == "home":
		# "court": near the way she came in; "yard": well along, in the yard, with the climb to
		# the tower and the village still ahead of her
		var lv := level(stage)
		if beat == "yard":
			iris.x = float(lv.yard[0]) + 80.0
		elif beat == "court":
			iris.x = float(lv.arena[0]) + 20.0
		iris.y = stand_y(iris.x)
		return
	if stage == "gray":
		var lv := level(stage)
		var n := ["rooftops", "field", "yard", "ruins", "court", "spark"].find(beat)
		if n <= 0:
			return
		lit = mini(n, lanterns.size() - 1)
		if n >= 2:
			for f: Foe in foes:
				if f.kind == "husk" and f.x < lv.yard[0]:
					f.enter("dead")
					f.t = 999
		if n >= 3:
			training = "over"
			sable.enter("gone")
			has_axe = true
		iris.x = float(lanterns[lit]) + 14.0
		if n == 1:
			_mate_place(1)
		else:
			village = "over"
			if n == 2:
				sable.x = sable.home
				sable.y = ground
				sable.facing = -1
				sable.enter("intro_wait")
		if n >= 5:
			for f: Foe in foes:
				if f.kind != "sable":
					f.enter("dead")
					f.t = 999
			spark_live = true
			iris.x = lv.arena[1] - 30.0
	else:
		var m: Dictionary = level(stage).get("beats", {"trench": 2, "siege": 3, "tower": 5, "front": 6, "after": 7})
		if not m.has(beat):
			return
		lit = int(m[beat])
		iris.x = float(lanterns[lit]) + 14.0
		iris.y = lantern_y[lit]
		if field.x >= 0.0 and iris.x > field.y:
			# past the field: its waves were all beaten
			wave_i = waves.size()
			_field_won()
			events.clear()
		for f: Foe in foes:
			if f.x < iris.x and f.wakes == "":
				f.enter("dead")
				f.t = 999
		for h: Dictionary in herd:
			h.shown = true
		if beat == "after":
			bearer.enter("dead")
			bearer.t = 999
			has_red = true
			stripes = 1
			iris.stance = "red"


# ---------------------------------------------------------------- what she is doing

## Her height against walls, ceilings and bolts: TALL, or SLIDE.tall while she is low. It takes the
## body so that anyone moved by these rules can be asked.
static func height(body: Actor) -> float:
	if body.state == "slide" and body.t >= int(SLIDE.low_from) and body.t <= int(SLIDE.low_to):
		return float(SLIDE.tall)
	if body.state == "slide_cut" and body.t < int(SLIDE_CUT.startup) + int(SLIDE_CUT.active):
		return float(SLIDE.tall)
	return TALL


## How fast she runs: RUN_SPEED from a stand, RUN_TOP once she has built her momentum.
static func run_speed(body: Iris) -> float:
	var v := RUN_SPEED + (RUN_TOP - RUN_SPEED) * body.momentum
	return v * float(SHINE.speed) if body.shining else v


## The slide's speed over running speed on frame t (see SLIDE).
static func slide_boost(t: int) -> float:
	var b: float = SLIDE.boost
	if t <= int(SLIDE.boost_until):
		return b
	if t <= int(SLIDE.fall_to):
		return b - 2.0 * b * float(t - int(SLIDE.boost_until)) / float(int(SLIDE.fall_to) - int(SLIDE.boost_until))
	return float(SLIDE.rise_boost)


## A stick turned into the dash's eight ways, in equal 45 degree sectors (y down). Zero when it is
## barely pushed. The view reads the pad this way for input "aim".
static func aim_of(stick: Vector2, dead := 0.5) -> Vector2i:
	if stick.length() <= dead:
		return Vector2i.ZERO
	var sector := int(roundf(stick.angle() / (PI / 4.0)))
	var d := Vector2.RIGHT.rotated(sector * PI / 4.0)
	return Vector2i(int(roundf(d.x)), int(roundf(d.y)))


func is_slash() -> bool:
	return iris.state == "light" and iris.combo == 2 and iris.stance == "red"


## The third cut of a purple chain, on the ground: it opens a seam, as the slash opens a sealed way.
func is_rend() -> bool:
	return iris.state == "light" and iris.combo == 2 and iris.stance == "purple" and not iris.aloft


## The third cut of a green chain, on the ground: it grows the vine of a seed beside her.
func is_bloom() -> bool:
	return iris.state == "light" and iris.combo == 2 and iris.stance == "green" and not iris.aloft


## Index of the last cut of the chain she is wearing: purple has one more than the rest.
func _last_cut() -> int:
	return 3 if iris.stance == "purple" else 2


func attack_spec() -> Dictionary:
	var p := iris
	match p.state:
		"light":
			if is_slash():
				return AIR_SLASH if p.aloft else SLASH
			if p.stance == "orange" and not p.aloft:
				return ORANGE_LIGHT[p.combo]
			if p.stance == "purple" and not p.aloft:
				return PURPLE_LIGHT[p.combo]
			if p.combo == 2 and not p.aloft and not tert.third_cut(p.stance).is_empty():
				return tert.third_cut(p.stance)
			if p.stance == "green" and not p.aloft:
				return GREEN_LIGHT[mini(p.combo, 2)]
			return AIR_LIGHT[mini(p.combo, 2)] if p.aloft else LIGHT[mini(p.combo, 2)]
		"heavy":
			return HEAVY
		"rising":
			return RISING
		"riposte":
			return RIPOSTE
		"crush":
			return CRUSH
		"slide_cut":
			return SLIDE_CUT
		"slide_spin":
			return SLIDE_SPIN
		"dash_cut":
			return DASH_CUT
		"dash_spin":
			return DASH_SPIN
		"plunge":
			return PLUNGE
		"chop":
			return CHOP
		"chop_land":
			return {"startup": 0, "active": CHOP.land, "recovery": CHOP.recovery, "reach": CHOP.land_reach,
				"damage": CHOP.damage}
	return {}


func _lead(spec: Dictionary) -> int:
	return int(spec.startup) + (iris.swap if iris.state == "heavy" or iris.state == "chop" else 0)


## "windup", "active", "recovery" or "" when not attacking.
func phase() -> String:
	if iris.state == "chop":
		return "windup"   # the raise: it strikes only once it drives down
	if iris.state == "chop_fall":
		return "active"
	var spec := attack_spec()
	if spec.is_empty():
		return ""
	if iris.t < _lead(spec):
		return "windup"
	return "active" if iris.t < _lead(spec) + int(spec.active) else "recovery"


## The name a swing goes by in its event.
func _move() -> String:
	match iris.state:
		"light":
			return "air" if iris.aloft else "cut"
		"heavy":
			return "axe"
		"riposte":
			return "lunge"
		"chop", "chop_fall", "chop_land":
			return "chop"
	return iris.state


func _heavy_move() -> bool:
	return AXE_MOVES.has(iris.state)


## Every swing starts the same way: nothing struck yet, nothing asked for after it.
func _begin_attack(state: String, weapon: String) -> void:
	var p := iris
	p.weapon = weapon
	swing_n += 1
	p.enter(state)
	if p.stance == "blue" and weapon == "sword":
		_freeze_water(p.x + p.facing * float(ICE.reach_x), p.y - 14.0)
	p.struck = []
	p.landed_hit = false
	p.queued = false
	p.queued_axe = false
	p.queued_end = false
	p.hung = false
	p.target = null
	if light != null:
		_cut_turns_mirror(state, weapon)


## A swing turns the nearest mirror its tip reaches: one step for the sword, two for the axe (see
## Light.cut_turns_mirror). The tip is a reach ahead of her chest, above her head for a rising cut
## and below her feet for the plunge and the chop.
func _cut_turns_mirror(state: String, weapon: String) -> void:
	var p := iris
	var reach := 50.0 if weapon == "axe" else 36.0
	var chest := Vector2(p.x, p.y - TALL * 0.5)
	var tip := chest + Vector2(p.facing * reach, 0.0)
	if state == "rising":
		tip = chest + Vector2(0.0, -reach)
	elif state == "plunge" or state == "chop" or state == "chop_fall":
		tip = chest + Vector2(0.0, reach)
	light.cut_turns_mirror(tip, 2 if weapon == "axe" else 1)


func _start_light(index: int) -> void:
	_begin_attack("light", "sword")
	iris.combo = index if index <= _last_cut() else 0
	iris.aloft = not iris.on_ground
	if iris.aloft:
		iris.air_cuts += 1


## linked: she comes straight from a landed cut or a parry, so the axe is already moving.
func _start_heavy(linked: bool) -> void:
	iris.swap = 0 if linked else int(HEAVY.swap)
	iris.link = 0
	_begin_attack("heavy", "axe")


func _start_rising() -> void:
	_begin_attack("rising", "sword")
	iris.combo = 0
	iris.aloft = false


## The plunge. Its fall is driven only if there is floor under every place her drift could take
## her: over a pit, or near a pit's lip, she keeps the arc she had, as every press in the air does.
func _start_plunge() -> void:
	var p := iris
	_begin_attack("plunge", "sword")
	p.aloft = false
	p.forced = true
	var span: float = float(PLUNGE.drift) * p.vx
	var n := int(ceilf(absf(span))) + 1
	for i in n + 1:
		var x := p.x + span * float(i) / float(n)
		if floor_at(x, p.y) == INF:
			p.forced = false


## The foe she answers with a lunge or a crush: the one she parried, if it still stands within reach.
func _riposte_target(reach: float) -> Foe:
	var p := iris
	var f: Foe = p.riposte_foe
	p.riposte_foe = null
	p.free = 0
	if f == null or f.state == "dead" or f.state == "gone" or absf(f.x - p.x) > reach:
		return null
	if absf(f.x - p.x) > 0.5:
		p.facing = 1 if f.x > p.x else -1
	return f


## J in the riposte window: the lunge. It counts as the first cut of the chain.
func _start_riposte() -> void:
	var p := iris
	var f := _riposte_target(float(RIPOSTE.range))
	_begin_attack("riposte", "sword")
	p.target = f
	p.combo = 0
	p.aloft = not p.on_ground
	if p.aloft:
		p.air_cuts += 1
	events.append({"type": "riposte", "heavy": false, "pos": Vector2(p.x, p.y), "foe": f.kind if f != null else ""})


## K in the riposte window on the ground: the crush.
func _start_crush() -> void:
	var p := iris
	var f := _riposte_target(float(CRUSH.range))
	p.swap = 0
	p.link = 0
	_begin_attack("crush", "axe")
	p.target = f
	events.append({"type": "riposte", "heavy": true, "pos": Vector2(p.x, p.y), "foe": f.kind if f != null else ""})


## K in the air. Over a pit nothing holds her or drives her down: she keeps her arc.
func _start_chop(linked: bool) -> void:
	var p := iris
	if p.free > 0:
		p.free = 0
		p.riposte_foe = null
	p.swap = 0 if linked else int(CHOP.swap)
	p.link = 0
	p.cling = 0
	_begin_attack("chop", "axe")
	p.drive = floor_at(p.x, p.y) != INF


func _start_slide_cut() -> void:
	iris.dodge_cooldown = SLIDE.cooldown
	_end_slide_event("cut")
	_begin_attack("slide_cut", "sword")
	iris.combo = 0
	iris.aloft = false


func _start_slide_spin() -> void:
	iris.dodge_cooldown = SLIDE.cooldown
	_end_slide_event("spin")
	_begin_attack("slide_spin", "axe")


func _start_dash_cut() -> void:
	_begin_attack("dash_cut", "sword")
	iris.combo = 0
	iris.aloft = false


func _start_dash_spin() -> void:
	_begin_attack("dash_spin", "axe")


## The hop: with no direction held she hops back, away from what she faces.
func _start_hop(dir: int) -> void:
	var p := iris
	p.dodge_dir = dir if dir != 0 else -p.facing
	p.cling = 0
	p.kick = 0
	p.buf_jump = 0
	p.buf_parry = 0
	p.buf_dodge = 0
	p.weapon = "sword"
	p.aloft = false
	p.enter("dodge")
	events.append({"type": "dodge"})


## The slide, the way she holds. Turning round for it costs her speed.
func _start_slide(dir: int) -> void:
	var p := iris
	if dir != p.facing:
		p.facing = dir
		p.momentum = 0.0
	p.buf_dodge = 0
	p.cling = 0
	p.kick = 0
	p.aloft = false
	p.enter("slide")
	events.append({"type": "slide", "pos": Vector2(p.x, p.y), "facing": p.facing})


func _end_slide_event(why: String) -> void:
	events.append({"type": "slide_end", "pos": Vector2(iris.x, iris.y), "why": why})


## The slide ends into standing or running. why: done, wall, lip or edge.
func _end_slide(why: String) -> void:
	var p := iris
	p.dodge_cooldown = SLIDE.cooldown
	_end_slide_event(why)
	p.enter("free")
	if why == "done":
		p.vx = p.facing * run_speed(p) if p.want == p.facing else 0.0
	elif why != "edge":
		p.vx = 0.0


## The air dash: the eight ways she holds (the pad's aim if it has one), straight back with nothing
## held. It never turns her round, so a dash away from what she faces keeps the hop's lip rule.
func _start_dash() -> void:
	var p := iris
	var d := p.aim
	if d == Vector2i.ZERO:
		d = Vector2i(p.want, int(p.held_down) - int(p.held_up))
	if p.cling != 0:
		# off a wall she first turns away from it, as the kick does
		p.facing = -p.cling
		if d == Vector2i(p.cling, 0):
			d = Vector2i(-p.cling, 0)
		p.cling = 0
	if d == Vector2i.ZERO:
		d = Vector2i(-p.facing, 0)
	var v := Vector2.ZERO
	if d.y == 0:
		v = Vector2(d.x * float(AIRDASH.speed), 0.0)
	elif d.x == 0:
		v = Vector2(0.0, -float(AIRDASH.up) if d.y < 0 else float(AIRDASH.down))
	elif d.y > 0:
		v = Vector2(d.x * float(AIRDASH.diag), float(AIRDASH.diag))
	else:
		v = Vector2(d.x * float(AIRDASH.diag), -float(AIRDASH.diag_up))
	p.dash_dir = d
	p.dash_v = v
	p.dash_ready = false
	p.kick = 0
	p.buf_dodge = 0
	p.hang = 0
	p.aloft = false
	p.vx = v.x
	p.vy = v.y
	p.enter("airdash")
	events.append({"type": "airdash", "pos": Vector2(p.x, p.y), "dir": d})


## Color is a layer over the sword, axe and shield. It can change at any moment, mid-swing too:
## what counts is the color she wears at the instant of contact.
func _swap_stance(color: String) -> void:
	if color != "" and not wearable(color):
		events.append({"type": "locked", "color": color})
		return
	_wear("" if iris.stance == color else color)


## Put on a color. Dropping out of a mixed one to gray or a primary takes MIXED_EXIT frames before
## the shield rises; every other change is instant.
func _wear(color: String) -> void:
	var p := iris
	if Colors.is_mixed(p.stance) and Colors.can_parry(color):
		p.exit_lock = MIXED_EXIT
		events.append({"type": "mixed_exit", "from": p.stance, "frames": MIXED_EXIT})
	elif not Colors.can_parry(color):
		p.exit_lock = 0
	p.stance = color
	stance_frame = frame
	events.append({"type": "stance", "color": p.stance})


## Wear exactly this color ("" is gray): no toggle, so the stick's flick and the key chords can ask
## for a color without knowing what she wears. Wearing it already changes nothing.
func select_color(color: String) -> void:
	if color == iris.stance:
		return
	if color != "" and not wearable(color):
		events.append({"type": "locked", "color": color})
		return
	_wear(color)


## Can she put this color on: she owns it, and purple wants both its parents as well (the mix of red and blue).
func wearable(color: String) -> bool:
	if not owns(color):
		return false
	if Colors.tier(color) == "tertiary":
		return route_open(color)   # a tertiary also wants the way to it open: its primary and its secondary
	return (color != "purple" and color != "green") or route_open(color)


## Does she own this color (a boss gave it to her)?
func owns(color: String) -> bool:
	return bool(owned.get(color, false))


## Give her a color. Its world calls this when its boss falls. Returns false for an unknown id.
func grant(color: String) -> bool:
	if not Colors.has_color(color):
		return false
	owned[color] = true
	events.append({"type": "granted", "color": color})
	return true


## Has the way to this color's world opened: does she own every color it needs (per pair of
## parents: orange needs red and yellow)?
func route_open(color: String) -> bool:
	return Colors.route_open(color, owns)


## Where she kneels to lift the axe: a reach short of it, on the side its head points away from,
## so that the head lies where her hands come down. Always inside the yard.
func axe_spot() -> float:
	var yard: Array = level(stage).yard
	return clampf(axe_x - axe_dir * AXE_STAND, yard[0] + 8.0, yard[1] - 8.0)


## Where the banner stands once its bearer has fallen: the pole, in front of the body.
func pole_x() -> float:
	return bearer.x + bearer.facing * POLE_AHEAD


## Where she kneels to the banner: just beyond the pole, clear of the body. Always inside the arena.
func banner_spot() -> float:
	var arena: Array = level(stage).arena
	return clampf(pole_x() + bearer.facing * POLE_STAND, arena[0] + 8.0, arena[1] - 8.0)


## The game takes her the last steps to a kneeling spot itself, so that she never has to find the
## exact place or press anything, and kneels the right way round whichever way she came.
func _begin_lead(x: float) -> void:
	led = true
	lead_x = x
	lead_t = 0
	lead_to = ""
	# whatever she was about to do is forgotten
	iris.buf_jump = 0
	iris.buf_parry = 0
	iris.buf_dodge = 0
	iris.buf_light = 0
	iris.buf_heavy = 0


## One frame of being led: walk to the spot, then turn and kneel. Her state stays "free" while she
## walks. A blow, a fall or a death ends it (and it begins again if she is still near enough).
func _follow_lead() -> void:
	var p := iris
	p.want = 0
	if p.state != "free" or not p.on_ground:
		led = false
		return
	lead_t += 1
	var gap := lead_x - p.x
	if absf(gap) > 0.05 and lead_t <= LEAD_FRAMES:
		p.facing = 1 if gap > 0.0 else -1
		p.vx = clampf(gap, -RUN_SPEED, RUN_SPEED)
		return
	# there, or as near as she could get in the time: she turns to it and goes down on one knee
	led = false
	p.vx = 0.0
	if lead_to == "seat":
		# beside Sable on the tower, facing the moon as he does
		lead_to = ""
		p.facing = 1
		p.enter("sit")
		village = "sit"
		events.append({"type": "sit"})
		return
	if stage == "gray":
		p.facing = axe_dir if absf(axe_x - p.x) < 1.0 else (1 if axe_x > p.x else -1)
		p.enter("pickup")
	elif stage == "yellow":
		p.facing = 1 if vigil.x > p.x else -1       # to the fallen Keeper, her head bowed to its crown
		p.enter("take")
	elif stage == "purple" or stage == "green":
		p.facing = 1 if bed_x > p.x else -1         # at the bed's far side, to the Matron's linen or the Gardener's hedge
		p.enter("take")
	elif Tertiary.OWNERS.has(stage):
		p.facing = 1 if tert_boss.x > p.x else -1   # to the fallen keeper
		p.enter("take")
	elif stage == "blue":
		p.facing = 1 if altar_x > p.x else -1       # to the Keeper's veil, on the altar's steps
		p.enter("take")
	elif stage == "orange":
		p.facing = 1 if hearthwarden.x > p.x else -1  # to the fallen Hearthwarden, her head bowed to its hearth
		p.enter("take")
	else:
		var pole := pole_x()
		p.facing = -bearer.facing if absf(pole - p.x) < 1.0 else (1 if pole > p.x else -1)
		p.enter("take")


# ---------------------------------------------------------------- her hands

## Held keys: left, right, up, down, and aim (a Vector2i, for the air dash only, when a pad gives it).
## Pressed this frame: jump, light, heavy, parry, dodge, red, gray.
func _control(input: Dictionary) -> void:
	var p := iris
	if led:
		_follow_lead()
		return
	var dir := int(input.get("right", false)) - int(input.get("left", false))
	p.want = dir
	p.held_up = bool(input.get("up", false))
	p.held_down = bool(input.get("down", false))
	p.held_parry = bool(input.get("parry_held", false))
	var aimed: Variant = input.get("aim", Vector2i.ZERO)
	p.aim = aimed if aimed is Vector2i else Vector2i.ZERO
	if p.state == "dead" or p.state == "pickup" or p.state == "end" or p.state == "take" or p.state == "sit" or p.state == "sob":
		return
	var toggled := ""
	for c: String in Colors.ids():
		if input.get(c, false):  # a toggle, by color id: the old keys' way
			toggled = c
			break
	if input.has("color"):  # an absolute pick, by color id ("" is gray): what colors.gd's input gives
		select_color(String(input.color))
	elif toggled != "":
		_swap_stance(toggled)
	elif input.get("gray", false) and p.stance != "":
		_swap_stance(p.stance)
	_shine_step(input)   # after the color: a shield no longer yellow is no longer lit
	if input.get("jump", false):
		p.buf_jump = JUMP_BUFFER
	if p.shining:
		pass  # a lit shield cannot parry, cut, slide or dash
	else:
		if input.get("parry", false):
			p.buf_parry = PARRY_BUFFER
		if input.get("dodge", false):
			p.buf_dodge = DODGE_BUFFER
		if input.get("light", false):
			p.buf_light = ATTACK_BUFFER
		if input.get("heavy", false) and has_axe:
			p.buf_heavy = ATTACK_BUFFER
	match p.state:
		"free":
			_act_free(dir)
		"slide":
			_act_slide(dir)
		"airdash":
			_act_dash()
		"guard":
			_act_guard(dir)
		_:
			if SWORD_CUTS.has(p.state):
				_act_cut(dir)
			elif AXE_MOVES.has(p.state):
				_act_axe(dir)
			# everything else (the shield, the hop, the vault, the plunge, a knock-down) is
			# committed: what she presses is remembered by its buffer and comes out after it


## The guard: she keeps facing the way she stands and creeps where she is steering.
func _act_guard(dir: int) -> void:
	var p := iris
	p.vx = dir * float(GUARD.speed) + p.guard_push
	p.guard_push *= 0.8


## Free to do anything: on the ground or in the air, clinging to a wall or not.
func _act_free(dir: int) -> void:
	var p := iris
	var air := not p.on_ground
	var jump: bool = p.buf_jump > 0
	if p.buf_dodge > 0:
		if air:
			# in the air Shift is the dash; with it spent the press is only remembered
			if p.dash_ready:
				_start_dash()
				return
		elif p.dodge_cooldown == 0:
			if dir == 0 or _blocked_near(dir):
				# nothing held: the hop back. Right against a wall or a locked edge she hops that way
				# instead, and the wall stops it: its safe frames are what she gets.
				_start_hop(dir)
			else:
				_start_slide(dir)
			return
	if jump and p.cling != 0 and air:
		# kick off the wall she is holding; it gives her air jump back
		p.buf_jump = 0
		p.vy = WALL_JUMP_VEL
		p.vx = -p.cling * WALL_KICK
		p.facing = -p.cling
		p.kick = KICK_FRAMES
		p.jumps = 1
		p.cling = 0
		p.air_cuts = 0
		p.pogoed.clear()
		events.append({"type": "jump", "wall": true, "air": true})
	else:
		if p.kick == 0:
			_steer(dir)
		if jump and p.jumps > 0:
			p.buf_jump = 0
			var from_ground: bool = p.on_ground or p.coyote > 0
			events.append({"type": "jump", "wall": false, "air": not from_ground})
			p.vy = JUMP_VEL if from_ground else DOUBLE_JUMP_VEL
			p.coyote = 0
			p.jumps -= 1
			p.on_ground = false
			p.kick = 0
	if p.buf_parry > 0 and not Colors.can_parry(p.stance):
		# only gray and the primaries raise a shield: a mixed color has none
		p.buf_parry = 0
		events.append({"type": "no_parry", "color": p.stance})
	elif p.buf_parry > 0 and p.exit_lock == 0:
		p.buf_parry = 0
		p.cling = 0
		p.enter("parry")
	elif p.buf_light > 0 and _press_light():
		pass
	elif p.buf_heavy > 0:
		_press_heavy()


## Running or steering in the air: turning round loses her speed, letting go of the keys in the air
## loses what a slide gave her.
func _steer(dir: int) -> void:
	var p := iris
	if dir != 0 and dir == -p.facing:
		p.momentum = 0.0
		p.carry = 0.0
	if dir == 0:
		p.carry = 0.0
	if dir != 0:
		p.facing = dir
	var want_vx := dir * (run_speed(p) + p.carry)
	p.vx = lerpf(p.vx, want_vx, ICE_GRIP) if on_ice() else want_vx


## J, free. In the riposte window it is the lunge, whatever else is held. Returns false when J
## can do nothing yet (the air cuts are spent), so that it is only remembered.
func _press_light() -> bool:
	var p := iris
	var air := not p.on_ground
	var axe_after: bool = p.buf_heavy > 0
	if p.free > 0 and not (air and p.held_down):
		p.buf_light = 0
		_start_riposte()
	elif not air and p.held_up:
		p.buf_light = 0
		_start_rising()
	elif air and p.held_down:
		p.buf_light = 0
		p.cling = 0
		_start_plunge()
		return true  # an axe pressed with it waits for the plunge to end
	elif air:
		if p.air_cuts >= AIR_CUTS:
			return false  # remembered by its buffer: pressed just before she lands, it is a ground cut
		p.buf_light = 0
		p.cling = 0
		_start_light(p.combo + 1 if p.chain > 0 else 0)
	else:
		# the next cut of the chain if the last one has only just ended, or else the first.
		# If the axe is waiting too, the cut still comes first and the axe follows it.
		p.buf_light = 0
		_start_light(p.combo + 1 if p.chain > 0 else 0)
	if axe_after:
		p.buf_heavy = 0
		p.queued_axe = true
	return true


## K, free: the crush in the riposte window on the ground, the chop in the air, else the axe.
func _press_heavy() -> void:
	var p := iris
	p.buf_heavy = 0
	var answer: bool = p.free > 0 and not p.free_sword
	if answer and p.on_ground:
		_start_crush()
	elif not p.on_ground:
		_start_chop(answer or p.link > 0)
	else:
		_start_heavy(p.link > 0)


## During any sword cut: what she presses is kept to its end or its recovery, and the hop (the dash
## in the air) cuts it short at any frame.
func _act_cut(dir: int) -> void:
	var p := iris
	var air := not p.on_ground
	if p.buf_dodge > 0 and p.state != "dash_cut":
		if air:
			if p.dash_ready:
				_start_dash()
				return
		elif p.dodge_cooldown == 0:
			_start_hop(dir)
			return
	if p.buf_light > 0:
		# up + J on the ground, or down + J in the air, waits for the cut to end and is then the
		# rising cut or the plunge. So does any J during a cut that is not a link of the chain.
		var special := (not air and p.held_up) or (air and p.held_down)
		if special or p.state == "rising" or p.state == "slide_cut" or p.state == "dash_cut":
			p.queued_end = true
			p.buf_light = 0
		elif p.combo < _last_cut() and not (air and p.air_cuts >= AIR_CUTS):
			p.queued = true
			p.buf_light = 0
	if p.buf_heavy > 0:
		p.queued_axe = true
		p.buf_heavy = 0
	if phase() != "recovery":
		return
	var jump: bool = p.buf_jump > 0
	if p.buf_parry > 0 and not Colors.can_parry(p.stance):
		p.buf_parry = 0
		events.append({"type": "no_parry", "color": p.stance})
	if p.buf_parry > 0 and p.exit_lock == 0:
		# the shield can cut a sword's recovery short, as the hop can
		if p.landed_hit:
			p.link = LINK_WINDOW
		p.queued = false
		p.queued_axe = false
		p.queued_end = false
		p.aloft = false
		p.weapon = "sword"
		p.enter("free")
	elif p.queued:
		# with both asked for, the cut comes first and the axe follows it: J J K pressed
		# faster than the cuts come out is still two cuts and the axe
		var axe_after := p.queued_axe
		if dir != 0:
			p.facing = dir
		_start_light(p.combo + 1)
		p.queued_axe = axe_after
		return
	elif p.queued_axe:
		# a landed cut, or the lunge, flows into the axe with no reach-back
		var linked: bool = p.landed_hit or p.state == "riposte" or p.free > 0
		if air:
			_start_chop(linked)
		else:
			_start_heavy(linked)
		return
	elif p.landed_hit and jump and p.jumps > 0:
		# a cut that landed can be carried into the air
		if p.queued_end:
			p.buf_light = ATTACK_BUFFER
		p.queued_end = false
		p.aloft = false
		p.weapon = "sword"
		p.enter("free")
	if p.state != "free":
		return
	_act_free(dir)


## During an axe move only its recovery can be cut short, and only by the hop.
func _act_axe(dir: int) -> void:
	var p := iris
	if p.buf_dodge == 0 or p.dodge_cooldown > 0 or phase() != "recovery":
		return
	if p.state == "chop" or p.state == "chop_fall" or (p.state == "dash_spin" and not p.on_ground):
		return
	_start_hop(dir)


## The slide: from its third frame a jump, J or K comes straight out of it, once she has room to stand.
func _act_slide(dir: int) -> void:
	var p := iris
	if p.t < int(SLIDE.jump_from) or not _fits(p.x, p.y, TALL):
		return
	if p.buf_jump > 0:
		# the slide's speed over running is kept in the air
		p.carry = maxf(0.0, slide_boost(p.t))
		p.buf_jump = 0
		p.dodge_cooldown = SLIDE.cooldown
		_end_slide_event("jump")
		p.enter("free")
		events.append({"type": "jump", "wall": false, "air": false})
		p.vy = JUMP_VEL
		p.jumps = 1
		p.coyote = 0
		p.on_ground = false
		p.kick = 0
		_steer(dir)
	elif p.buf_light > 0:
		p.buf_light = 0
		_start_slide_cut()
	elif p.buf_heavy > 0:
		p.buf_heavy = 0
		_start_slide_spin()


## The air dash: from its second frame J is the dash cut (down + J the plunge), K the spin.
func _act_dash() -> void:
	var p := iris
	if p.t < 1:
		return
	if p.buf_light > 0:
		p.buf_light = 0
		if p.held_down:
			_start_plunge()  # it keeps the dash's velocity to begin with
		else:
			_start_dash_cut()
	elif p.buf_heavy > 0:
		p.buf_heavy = 0
		_start_dash_spin()


## Whether a wall or the edge of a locked fight stands within `gap` px of her the way she holds.
func _blocked_near(dir: int) -> bool:
	var p := iris
	var h := height(p)
	var to := p.x + dir * float(SLIDE.near_wall)
	for s in solids:
		if not (p.y > s.position.y + 0.01 and p.y - h < s.end.y):
			continue
		if dir > 0 and s.position.x - HALF >= p.x - 0.01 and s.position.x - HALF < to:
			return true
		if dir < 0 and s.end.x + HALF <= p.x + 0.01 and s.end.x + HALF > to:
			return true
	var lo := HALF + 2.0
	var hi := width - HALF - 2.0
	if locked.x >= 0.0:
		lo = locked.x
		hi = locked.y
	return to < lo or to > hi


## Whether a body of height h standing at (x, y) is clear of every block.
func _fits(x: float, y: float, h: float) -> bool:
	for s in solids:
		if x + HALF > s.position.x and x - HALF < s.end.x and y > s.position.y + 0.01 and y - h < s.end.y - 0.01:
			return false
	return true


func _end_cut() -> void:
	var p := iris
	if p.landed_hit and SWORD_CUTS.has(p.state):
		p.link = LINK_WINDOW
	if (p.state == "light" and p.combo < _last_cut()) or p.state == "riposte":
		# an unhurried J is still the next cut: the chain need not be pressed out fast
		p.chain = CHAIN_WINDOW
	if p.queued_end:
		p.buf_light = ATTACK_BUFFER  # the J she pressed during it is pressed now
	p.queued = false
	p.queued_axe = false
	p.queued_end = false
	p.aloft = false
	p.weapon = "sword"  # the axe goes back over her shoulder
	p.enter("free")


func _advance() -> void:
	var p := iris
	# the chain stays open only while she does nothing else
	if p.chain > 0:
		p.chain = p.chain - 1 if p.state == "free" else 0
	if p.state == "free" or p.state == "end":
		return
	p.t += 1
	match p.state:
		"light", "heavy", "rising", "riposte", "crush", "slide_cut", "slide_spin", "dash_cut", "dash_spin":
			var spec := attack_spec()
			var lead := _lead(spec)
			if p.state == "riposte" and p.t == lead + int(spec.active):
				_lunge_ends()
			if p.state == "slide_cut" and p.t == lead + int(spec.active) and not _fits(p.x, p.y, TALL):
				p.t -= 1  # still under something: she stays low and glides on until she can stand
			elif p.t >= lead + int(spec.active) + int(spec.recovery):
				_end_cut()
		"parry":
			if p.t >= PARRY.active and p.held_parry and p.on_ground:
				p.guard_push = 0.0
				p.enter("guard")
			elif p.t >= PARRY.active + PARRY.recovery:
				p.enter("free")
		"guard":
			if not p.held_parry and p.t >= int(GUARD.min):
				p.enter("free")
		"dodge":
			if p.t >= DODGE.frames:
				p.enter("free")
				p.dodge_cooldown = DODGE.cooldown
		"slide":
			if p.t == int(SLIDE.low_to) + 1 and not _fits(p.x, p.y, TALL):
				p.t = SLIDE.low_to  # under something: she stays low until she can stand
			elif p.t >= SLIDE.frames:
				_end_slide("done")
		"airdash":
			if p.t >= AIRDASH.frames:
				p.vy = float(AIRDASH.end_vy_up) if p.dash_dir.y < 0 else (float(AIRDASH.end_vy_down) if p.dash_dir.y > 0 else float(AIRDASH.end_vy_side))
				events.append({"type": "dash_end", "pos": Vector2(p.x, p.y)})
				p.enter("free")
		"vault":
			if p.t >= VAULT.frames:
				p.enter("free")
		"plunge":
			if p.t >= int(PLUNGE.startup) + int(PLUNGE.active):
				p.enter("plunge_end")
		"plunge_end":
			if p.t >= PLUNGE.recovery:
				p.enter("free")
		"plunge_land":
			if p.t >= PLUNGE.land:
				p.enter("free")
		"chop":
			if p.t >= p.swap + int(CHOP.startup):
				p.enter("chop_fall")
		"chop_land":
			if p.t >= int(CHOP.land) + int(CHOP.recovery):
				p.weapon = "sword"
				p.enter("free")
		"hurt":
			if p.t >= HURT_FRAMES:
				p.enter("free")
		"shove":
			if p.t >= (int(GUARD_BAR.stagger) if p.broken else SHOVE_FRAMES):
				p.enter("free")
		"pickup":
			# kneeling, the quiet moment with it, the sling and her composure are all this one state:
			# nothing the player presses counts until it ends, and then she is theirs again
			if p.t == PICKUP_LIFT:
				axe_x = -1.0
				events.append({"type": "lift"})
			if p.t >= PICKUP_FRAMES:
				has_axe = true
				locked = Vector2(-1, -1)
				p.enter("free")
				events.append({"type": "axe"})
		"sit":
			# beside Sable on the bell tower, the two of them looking at the moon: nothing to do
			if p.t == SIT_FRAMES - SIT_RISE:
				sable.enter("v_rise")
			if p.t >= SIT_FRAMES:
				p.enter("free")
				village = "field"
		"sob":
			if p.t >= SOB_FRAMES:
				p.enter("free")
		"take":
			if stage == "yellow":
				_take_yellow()
			elif stage == "purple":
				_take_purple()
			elif Tertiary.OWNERS.has(stage):
				_take_tertiary()
			elif stage == "green":
				_take_green()
			elif stage == "blue":
				_take_blue()
			elif stage == "orange":
				_take_orange()
			else:
				# kneeling at the fallen banner: the red leaves the cloth and comes to her
				if p.t == TAKE_KNEEL:
					absorb_t = 0
					events.append({"type": "absorb", "pos": Vector2(bearer.x, bearer.y - 110.0)})
				if p.t == TAKE_KNEEL + ABSORB_FRAMES:
					has_red = true
					stripes = 1
					p.stance = "red"
					events.append({"type": "red_returns", "pos": Vector2(bearer.x, bearer.y)})
				if p.t >= TAKE_KNEEL + ABSORB_FRAMES + TAKE_RISE:
					p.enter("free")
		"dead":
			if p.t >= DEAD_FRAMES:
				_respawn()


## The lunge has gone through: she turns to face what she passed.
func _lunge_ends() -> void:
	var p := iris
	events.append({"type": "through", "from": Vector2(p.lunge_from, p.y), "to": Vector2(p.x, p.y)})
	p.vx = 0.0
	if p.target != null and (p.target.x - p.x) * p.facing < 0.0:
		p.facing = -p.facing


## The floor under a point: the ground, a roof or a ledge. `before` is where her feet were last
## frame, because roofs and ledges only catch her from above. INF over a pit.
func floor_at(x: float, before: float) -> float:
	var floor_y := ground
	for p: Array in pits:
		if x > p[0] and x < p[1]:
			floor_y = _bed_at(x) if stage == "blue" else INF
	for s in solids:
		if x > s.position.x - HALF + 0.5 and x < s.end.x + HALF - 0.5 \
				and before <= s.position.y + 0.01 and s.position.y < floor_y:
			floor_y = s.position.y
	for f in platforms:
		# +0.01: a Rect2 keeps 32-bit floats, so a deck that rises must not slip out from under her
		if x >= f.position.x and x <= f.end.x and before <= f.position.y + 0.01 and f.position.y < floor_y:
			floor_y = f.position.y
	return floor_y


## Whether she keeps to this side of every pit's lip this frame. A blow lifts her off her feet, so
## that holds in the air too, as long as she is near the ground. A hop backward is the safe step away
## from a blow, so it holds at any height: a foe may be winding up as she comes down from the jump
## over the pit, and a step back from it must not drop her in; a dash away from what she faces is
## the same step in the air. Nothing she does standing on the ground carries her over a lip, and the
## answers to a parry never do, at any height: a counter is never a fall. A hop or dash forward in
## the air is hers to make.
func _keeps_to_lips() -> bool:
	var p := iris
	match p.state:
		"hurt", "shove", "dead":
			return p.y > ground - 24.0
		"dodge":
			return (p.on_ground and absf(p.y - ground) < 0.5) or p.dodge_dir != p.facing
		"riposte", "crush":
			return true
		"airdash":
			return p.dash_dir.x == -p.facing
	if (p.state == "dash_cut" or p.state == "dash_spin") and p.vx * p.facing < 0.0:
		return true
	return PLANTED.has(p.state) and p.on_ground and absf(p.y - ground) < 0.5


func _physics() -> void:
	var p := iris
	var from_x := p.x
	var was_free := p.state == "free"  # only running builds or loses speed this way
	if p.kick > 0:
		p.kick -= 1
	if p.state == "vault":
		_vault_step()
		return
	if p.state == "swing":
		swinger.step()
		return
	if p.state != "light":
		p.hang = 0
	var grav := GRAVITY
	var cap := MAX_FALL
	var over_pit := pit_at(p.x) if stage == "blue" else floor_at(p.x, p.y) == INF
	var wet := water_at(p.x) if stage == "blue" else {}
	var sunk: bool = not wet.is_empty() and wet.deep and p.y > float(wet.top)
	match p.state:
		"free":
			pass
		"dodge":
			p.vx = p.dodge_dir * float(DODGE.speed if p.dodge_dir == p.facing else DODGE.back_speed)
		"hurt", "dead", "shove":
			p.vx *= 0.88
			if tow > 0 and p.state == "hurt":
				# a hook's line: it hauls her in at a steady pace, whatever the knock would do
				tow -= 1
				p.vx = tow_dir * float(FOES.hookman.drag)
		"pickup", "end", "take", "sit", "sob":
			p.vx = 0.0
		"slide":
			var speed := run_speed(p) + slide_boost(p.t)
			if p.t == int(SLIDE.low_to) and not _fits(p.x, p.y, TALL):
				speed = maxf(speed, SLIDE.min_speed)  # gliding on under something
			p.vx = p.facing * speed
		"slide_cut", "slide_spin":
			p.vx *= float(SLIDE_CUT.drag if p.state == "slide_cut" else SLIDE_SPIN.drag)
			if p.state == "slide_cut" and p.t == int(SLIDE_CUT.startup) + int(SLIDE_CUT.active) - 1 \
					and not _fits(p.x, p.y, TALL):
				p.vx = p.facing * maxf(absf(p.vx), SLIDE.min_speed)
		"airdash":
			p.vx = p.dash_v.x
			p.vy = p.dash_v.y
			grav = 0.0
		"dash_cut", "dash_spin":
			var spec := attack_spec()
			# over a pit nothing slows her: a press there never drops her in
			if p.on_ground:
				p.vx *= 0.7
			elif not over_pit:
				p.vx *= float(spec.drag)
			if p.state == "dash_spin" and p.t < int(DASH_SPIN.startup) + int(DASH_SPIN.active):
				grav = DASH_SPIN.gravity
		"riposte":
			var s := RIPOSTE
			var going: bool = p.t < int(s.startup) + int(s.active)
			if p.t == int(s.startup):
				_aim_lunge()
			if p.t < int(s.startup):
				p.vx = 0.0
			elif going:
				p.vx = p.lunge_step
			elif p.on_ground:
				p.vx *= 0.7
			if going and not p.on_ground:
				p.vy = 0.0
				grav = 0.0
		"crush":
			if p.t < int(CRUSH.startup):
				p.vx = _crush_step()
			elif p.on_ground:
				p.vx *= 0.7
		"plunge":
			if p.forced and p.t >= int(PLUNGE.startup):
				p.vx *= 0.9
		"plunge_land":
			p.vx = 0.0
		"chop":
			if p.drive:
				p.vx = 0.0
				p.vy = 0.0
				grav = 0.0
		"chop_fall":
			if p.drive:
				p.vx = 0.0
				p.vy = CHOP.fall
				grav = 0.0
				cap = INF
		_:
			# a cut, a swing or the shield plants her feet. In the air it costs her nothing:
			# she keeps the speed she left the ground with, so a press over a pit does not drop her.
			if p.on_ground:
				p.vx *= 0.7
	if p.hang > 0:
		# a landed air cut holds her where she is
		p.hang -= 1
		p.vx = 0.0
		p.vy = 0.0
		grav = 0.0
	if sunk:
		# under the surface: she sinks, and nothing she does takes her back up. Whatever she was
		# doing (a chop, a plunge, a cut) ends in the water.
		if p.state != "free" and p.state != "hurt" and p.state != "dead" and p.state != "shove":
			p.enter("free")
			p.drive = false
		grav = SINK_GRAVITY
		cap = SINK_TOP
		p.vy = clampf(p.vy, 0.0, SINK_TOP)
		p.jumps = 0
		p.coyote = 0
		p.dash_ready = false
		p.cling = 0
	p.vy = minf(p.vy + grav, cap)
	if p.state == "plunge" and p.forced:
		if p.t < int(PLUNGE.startup):
			p.vy = minf(p.vy, 1.0)
		else:
			p.vy = minf(maxf(p.vy, PLUNGE.fall), MAX_FALL)

	# her head against the underside of a block that hangs above the ground
	var h := height(p)
	if p.vy < 0.0:
		for i in solids.size():
			var s := solids[i]
			if hanging[i] and p.x + HALF > s.position.x and p.x - HALF < s.end.x \
					and p.y - h >= s.end.y - 0.01 and p.y + p.vy - h < s.end.y:
				p.y = s.end.y + h
				p.vy = 0.0
	var before := p.y

	# sideways, stopping at walls: every block on the way is tested, so nothing fast goes through one
	var wading: bool = not wet.is_empty() and not wet.deep and p.y > float(wet.top)
	var nx := p.x + p.vx * (WADE if wading or sunk else 1.0)
	p.wall = 0
	var wall_i := -1
	var no_hold := false
	var vine_wall := false      # the wall she is pressed against is a cliff with a vine on it, and she is within it
	var a := minf(p.x, nx) - HALF
	var b := maxf(p.x, nx) + HALF
	for i in solids.size():
		var s := solids[i]
		if p.y > s.position.y + 0.01 and p.y - h < s.end.y and b > s.position.x and a < s.end.x:
			if p.x < s.position.x + s.size.x * 0.5:
				if nx > s.position.x - HALF:
					nx = s.position.x - HALF
					p.wall = 1
					wall_i = i
					no_hold = smooth[i]
					vine_wall = false
					if no_hold and _vine_holds(s.position.x, p.y):
						no_hold = false
						vine_wall = true
			elif nx < s.end.x + HALF:
				nx = s.end.x + HALF
				p.wall = -1
				wall_i = i
				no_hold = smooth[i]
				vine_wall = false
				if no_hold and _vine_holds(s.end.x, p.y):
					no_hold = false
					vine_wall = true
	var lo := left_edge
	var hi := width - HALF - 2.0
	if locked.x >= 0.0:
		lo = locked.x
		hi = locked.y
	var lip_lo := -INF
	var lip_hi := INF
	if p.y > ground + 0.5:
		# below the ground line she is in a pit, and a pit has sides
		for pit: Array in pits:
			if p.x > pit[0] and p.x < pit[1]:
				lo = float(pit[0]) + HALF
				hi = float(pit[1]) - HALF
	elif _keeps_to_lips():
		for pit: Array in pits:
			if p.x <= float(pit[0]):
				lip_hi = minf(lip_hi, float(pit[0]) - 1.0)
			elif p.x >= float(pit[1]):
				lip_lo = maxf(lip_lo, float(pit[1]) + 1.0)
	var walled := clampf(nx, lo, hi)
	var went := clampf(nx, maxf(lo, lip_lo), minf(hi, lip_hi))
	var stopped := absf(went - (p.x + p.vx)) > 0.01
	var at_lip := absf(went - walled) > 0.01
	if stopped:
		p.vx = 0.0  # stopped by something: she is not running any more
		p.carry = 0.0
	p.x = went
	if p.state == "slide" and stopped:
		if at_lip:
			_end_slide("lip")  # she stops at the lip with her speed kept: a jump takes her on
		elif _fits(p.x, p.y, TALL):
			p.momentum = 0.0
			_end_slide("wall")
		else:
			p.facing = -p.facing  # she cannot stand here: she glides back out the way she came

	# a wall or a ledge just above her: she pulls up over it rather than fall back
	var was_vine := p.vine
	p.vine = false
	p.cling = 0
	if not p.on_ground and (p.state == "free" or p.state == "airdash"):
		if p.wall != 0 and not no_hold:
			var toward: bool = (p.state == "free" and p.want == p.wall) or (p.state == "airdash" and p.dash_dir.x == p.wall)
			if toward and _vault_wall(wall_i):
				return
		if _vault_ledge():
			return
	# holding toward a wall while falling: she catches it and slides
	if p.state == "free" and p.wall != 0 and p.want == p.wall and p.kick == 0 and not no_hold \
			and ((not p.on_ground and (p.vy > 0.0 or (vine_wall and was_vine))) \
				or (p.on_ground and vine_wall and p.held_up and not p.held_down)):
		p.cling = p.wall
		p.vy = minf(p.vy, CLING_SLIDE)
		if vine_wall:
			# a vine is held, not slid down: up climbs it, down lets her down, and nothing leaves her where she is
			p.vine = true
			p.vy = -VINE_UP if p.held_up else (VINE_DOWN if p.held_down else 0.0)
		p.facing = p.wall
		p.jumps = maxi(p.jumps, 1)
		p.air_cuts = 0
		p.pogoed.clear()
		if not p.dash_ready:
			p.dash_ready = true
			events.append({"type": "dash_refresh", "pos": Vector2(p.x, p.y), "by": "wall"})

	var was_ground := p.on_ground
	p.y += p.vy
	if p.state == "dead" and p.y > ground + 74.0:
		# she fell into a pit as she went down: no need to fall forever
		p.y = ground + 74.0
		p.vy = 0.0
	var floor_y := floor_at(p.x, before)
	if p.y >= floor_y:
		p.y = floor_y
		p.vy = 0.0
		p.on_ground = true
		p.jumps = 2
		p.cling = 0
		p.stood = p.y
		if not was_ground:
			events.append({"type": "land"})
			_landed()
	else:
		if was_ground:
			p.coyote = COYOTE  # walked off an edge: for a moment the ground jump is still hers
		elif p.coyote > 0:
			p.coyote -= 1
			if p.coyote == 0:
				p.jumps = mini(p.jumps, 1)
		p.on_ground = false
		p.carry = maxf(0.0, p.carry - CARRY_BLEED)
		if was_ground and p.state == "slide":
			# off a roof's edge: she keeps the slide's speed over running in the air
			p.carry = maxf(0.0, absf(p.vx) - run_speed(p))
			_end_slide("edge")

	# running builds her speed; standing, turning or meeting a wall loses it
	if was_free and p.state == "free" and p.on_ground:
		if p.want == 0:
			p.still += 1
			if p.still > MOMENTUM_GRACE:
				p.momentum = 0.0
		else:
			p.still = 0
			if stopped or _beast_on_her():
				p.momentum = 0.0
			elif p.want == p.facing and absf(p.x - from_x) > 0.01 and p.momentum < 1.0 and not _beast_on_her():
				p.momentum = minf(1.0, p.momentum + 1.0 / MOMENTUM_BUILD)
				if p.momentum > 0.9999:
					p.momentum = 1.0
					events.append({"type": "full_speed", "pos": Vector2(p.x, p.y), "facing": p.facing})


## A war beast is awake and has her in sight. Her speed is lost then and does not build: at full
## speed she could run under its head and past it before its toss, and walking past a beast is no answer.
func _beast_on_her() -> bool:
	for f: Foe in foes:
		if f.kind == "beast" and f.hp > 0 and f.state != "idle" and f.state != "dead" \
				and absf(iris.x - f.x) < float(f.spec.sight):
			return true
	return false


## Down on a floor from the air.
func _landed() -> void:
	var p := iris
	p.dash_ready = true
	p.air_cuts = 0
	p.carry = 0.0
	p.pogoed.clear()
	match p.state:
		"light":
			# an air cut goes on if it is still swinging, and ends at once in its recovery
			if p.aloft and phase() == "recovery":
				_end_cut()
		"dash_cut":
			if p.t >= int(DASH_CUT.startup) + int(DASH_CUT.active):
				_end_cut()
		"airdash", "plunge_end":
			p.enter("free")
		"plunge":
			p.vx = 0.0
			p.enter("plunge_land")
			events.append({"type": "plunge_land", "pos": Vector2(p.x, p.y)})
		"chop", "chop_fall":
			p.vx = 0.0
			p.enter("chop_land")


## The lunge's way: through the foe to its far side, or a short way forward with nothing to go
## through. Walls, locks and lips stop it frame by frame (see _physics).
func _aim_lunge() -> void:
	var p := iris
	p.lunge_from = p.x
	var to := p.x + p.facing * float(RIPOSTE.plain)
	var f := p.target
	if f != null and f.state != "dead" and f.state != "gone":
		to = f.x + p.facing * (float(f.spec.get("girth", 0.0)) + float(RIPOSTE.pass))
		if (to - p.x) * p.facing < 8.0:
			to = p.x + p.facing * 8.0
	p.lunge_step = (to - p.x) / float(RIPOSTE.active)


## The crush steps in so that it falls `close` short of its target, no faster than `step` a frame.
func _crush_step() -> float:
	var p := iris
	var f := p.target
	if f == null or f.state == "dead" or f.state == "gone":
		return 0.0
	var to := f.x - p.facing * (float(CRUSH.close) + float(f.spec.get("girth", 0.0)))
	return clampf(to - p.x, -float(CRUSH.step), float(CRUSH.step))


## A wall she is pressed against, whose top is just above her feet: she vaults it if there is room up there.
func _vault_wall(i: int) -> bool:
	var p := iris
	var s := solids[i]
	var rise := p.y - s.position.y
	if rise <= 0.0 or rise > float(VAULT.reach) or p.vy <= float(VAULT.min_vy):
		return false
	var to := p.x + p.wall * float(VAULT.ahead)
	if absf(floor_at(to, s.position.y) - s.position.y) > 0.01 or not _fits(to, s.position.y, TALL):
		return false
	if locked.x >= 0.0 and (to < locked.x or to > locked.y):
		return false
	p.facing = p.wall
	var corner := Vector2(s.position.x if p.wall > 0 else s.end.x, s.position.y)
	_begin_vault(s.position.y, p.wall * float(VAULT.ahead), corner)
	return true


## A ledge just above her at the top of her jump, with a direction or up held: she pulls up onto it.
## With nothing held she does not: a jump under a ledge is often for something else. Nor with a
## lifted foe near, which she means to cut. Nor onto the ledge she has just walked off.
func _vault_ledge() -> bool:
	var p := iris
	if (p.want == 0 and not p.held_up) or absf(p.vy) > -float(VAULT.min_vy):
		return false
	for f in platforms:
		if p.x < f.position.x or p.x > f.end.x:
			continue
		var rise := p.y - f.position.y
		if rise <= 0.0 or rise > float(VAULT.reach) or not _fits(p.x, f.position.y, TALL) \
				or absf(p.stood - f.position.y) < 0.5:
			continue
		for foe: Foe in foes:
			if foe.state == "launched" and absf(foe.x - p.x) < float(VAULT.clear):
				return false
		_begin_vault(f.position.y, 0.0, Vector2(p.x, f.position.y))
		return true
	return false


func _begin_vault(top: float, ahead: float, corner: Vector2) -> void:
	var p := iris
	var rise := p.y - top
	p.vault_from = Vector2(p.x, p.y)
	p.vault_top = top
	p.vault_ahead = ahead
	p.cling = 0
	p.kick = 0
	p.hang = 0
	p.enter("vault")
	events.append({"type": "vault", "pos": corner, "facing": p.facing, "rise": rise})
	_vault_step()


## One frame of the vault: up the face, then over the edge, standing from its seventh frame.
func _vault_step() -> void:
	var p := iris
	var rise_frames := int(VAULT.rise)
	p.vx = 0.0
	p.vy = 0.0
	if p.t < rise_frames:
		p.x = p.vault_from.x
		p.y = lerpf(p.vault_from.y, p.vault_top, float(p.t + 1) / float(rise_frames))
		return
	p.y = p.vault_top
	p.x = p.vault_from.x + p.vault_ahead * float(p.t - rise_frames + 1) / float(int(VAULT.frames) - rise_frames)
	if p.t == rise_frames:
		# on her feet: a vault is a landing of its own, with no land event
		p.on_ground = true
		p.jumps = 2
		p.dash_ready = true
		p.air_cuts = 0
		p.carry = 0.0
		p.pogoed.clear()


# ---------------------------------------------------------------- her blows

## Whether a wall stands between two places whose top is more than 12 px above the higher of them.
## A block that hangs above the ground does not stop a blade.
func _wall_between(a: float, b: float, top: float) -> bool:
	var lo := minf(a, b)
	var hi := maxf(a, b)
	for i in solids.size():
		var s := solids[i]
		if not hanging[i] and s.position.x >= lo and s.end.x <= hi and s.position.y < top - 12.0:
			return true
	return false


## Whether `to` is within a blow from `from`. A long body is easier to reach than its middle.
func _in_reach(from: Actor, to: Actor, reach: float, girth := 0.0) -> bool:
	var dx := (to.x - from.x) * from.facing
	if dx <= -8.0 - girth or dx >= reach + girth or absf(to.y - from.y) >= 34.0:
		return false
	# a wall between them stops a blade both ways
	return not _wall_between(from.x, to.x, minf(from.y, to.y))


## How tall a foe stands for a blade: a husk thrown up is curled, one lying down is low.
func _foe_tall(f: Foe) -> float:
	if f.state == "launched":
		return 30.0
	if f.state == "downed":
		return 12.0
	return float(f.spec.tall)


## A blade from her that reaches `ahead` in front and `behind` behind, and from `above` her feet
## (positive is up) down to `below` them, against a foe's body. feet: test only where its feet are,
## as the ground cuts always have.
func _blade(f: Foe, ahead: float, behind: float, above: float, below: float, feet := true) -> bool:
	var p := iris
	var girth: float = f.spec.get("girth", 0.0)
	var dx := (f.x - p.x) * p.facing
	if dx <= -behind - girth or dx >= ahead + girth:
		return false
	if feet:
		if f.y <= p.y - above or f.y >= p.y + below:
			return false
	elif f.y <= p.y - above or f.y - _foe_tall(f) >= p.y + below:
		return false
	return not _wall_between(p.x, f.x, minf(p.y, f.y))


func _swing_event() -> void:
	var p := iris
	events.append({"type": "swing", "heavy": _heavy_move(), "color": p.stance, "slash": is_slash(),
		"pos": Vector2(p.x + p.facing * 30.0, p.y - 26.0), "facing": p.facing, "move": _move()})


func _iris_hits() -> void:
	var p := iris
	match p.state:
		"plunge":
			_plunge_hits()
			return
		"chop_fall":
			if p.t == 0:
				events.append({"type": "chop_drive", "pos": Vector2(p.x, p.y)})
				_swing_event()
			for f: Foe in foes:
				if _can_strike(f) and _blade(f, CHOP.reach, CHOP.fall_behind, CHOP.below, CHOP.below, false):
					_strike(f, int(CHOP.damage), true, "chop")
			return
		"chop_land":
			if p.t < int(CHOP.land):
				for f: Foe in foes:
					if _can_strike(f) and _blade(f, CHOP.land_reach, CHOP.behind, 34.0, 34.0):
						_strike(f, int(CHOP.damage), true, "chop")
				if p.t == 0:
					events.append({"type": "chop_land", "pos": Vector2(p.x, p.y), "struck": p.struck.size()})
			return
	if phase() != "active":
		return
	var spec := attack_spec()
	var heavy := _heavy_move()
	var move := _move()
	if p.t == _lead(spec):
		# Every cut made on the ground steps in a little, unless something already stands right
		# in front of her. In the air there is no step: she keeps the speed she has.
		if p.on_ground and ((p.state == "light" and not p.aloft) or p.state == "heavy"):
			var crowded := false
			for f: Foe in foes:
				var gap: float = (f.x - p.x) * p.facing - float(f.spec.get("girth", 0.0))
				if f.state != "dead" and f.state != "gone" and not _untouchable(f) and gap > -10.0 and gap < 14.0 and absf(f.y - p.y) < 34.0:
					crowded = true
			p.vx = 0.0 if crowded else p.facing * (2.0 if heavy or p.combo == 2 else 1.3)
		_swing_event()
		tert.cut_begins()
		if heavy and p.stance == "orange":
			_spawn_trail()
		if flame != null and is_slash():
			# the slash cuts a wick it reaches, as it opens a sealed way
			if flame.cut_near(Vector2(p.x + p.facing * float(SLASH.reach) * 0.5, p.y - 20.0), float(SLASH.reach) * 0.55):
				events.append({"type": "flame_cut", "by": "slash"})
		# the answer to a parry lands on what she parried, wherever it stands within its range
		var f := p.target
		if (p.state == "riposte" or p.state == "crush") and f != null and _can_strike(f) \
				and not _wall_between(p.x, f.x, minf(p.y, f.y)):
			_strike(f, int(spec.damage), heavy, move)
	for f: Foe in foes:
		if not _can_strike(f):
			continue
		var reach: float = spec.reach
		var hits := false
		match p.state:
			"rising":
				hits = _blade(f, reach, 8.0, RISING.up, 10.0)
			"slide_spin", "dash_spin":
				hits = _blade(f, reach, spec.behind, 34.0, 34.0)
			_:
				hits = _in_reach(p, f, reach, f.spec.get("girth", 0.0))
		if hits:
			_strike(f, int(spec.damage), heavy, move)
	if stage == "blue" and (SWORD_CUTS.has(p.state) or AXE_MOVES.has(p.state)):
		_ring_bells()
	# the red she took from the banner: the slash opens what is sealed
	if is_slash() and veins != null:
		veins.slash(swing_n)
		_slash_shatters_ice()
	if is_rend():
		_rend_opens_seams()
	tert.cut_active()
	secrets.cut_active()
	if is_bloom():
		_touch_seeds("bloom")
	elif p.state == "light" and not p.aloft and p.stance == "blue":
		_touch_seeds("wet")
	elif p.state == "light" and not p.aloft and p.stance == "yellow":
		_touch_seeds("lit")
	if is_slash():
		for s: Dictionary in seals:
			var ahead: float = (s.x - p.x) * p.facing
			# She has to stand on the floor the door stands on, which is the lower of the two
			# sides of it: the kennel's door is down in the trench, not up on the bank over it.
			var door_floor := maxf(stand_y(s.x - 1.0), stand_y(s.x + 1.0))
			if not s.open and ahead > -12.0 and ahead < SEAL_REACH and absf(door_floor - p.y) < 20.0:
				s.open = true
				if s.block >= 0:
					blocks[s.block].open = true
					_stand_blocks()
				events.append({"type": "seal_open", "id": s.id, "pos": Vector2(s.x, p.y - 24.0)})


## No bruise carries across a room.
func clear_bruises() -> void:
	for f: Foe in foes:
		f.bruise = 0


## The pair: a drop's clock runs while it is awake and its mate is whole; at `merge` frames they fall together
## and are a clot (20 health, a slow purple slam), where they stand between them.
func _merge_pairs() -> void:
	for f: Foe in foes:
		if f.kind != "drop" or f.state == "dead" or f.state == "gone":
			continue
		var o := f.partner
		if o == null or o.state == "dead" or o.state == "gone":
			continue
		if f.awake or o.awake:
			f.merge_t += 1
		if f.merge_t >= int(f.spec.merge) and o.merge_t >= int(o.spec.merge) - 1:
			var at := (f.x + o.x) * 0.5
			f.enter("gone")
			o.enter("gone")
			var c := _add_foe("clot", at, 90.0)
			c.awake = true
			c.keep_awake = true
			c.facing = 1 if iris.x >= at else -1
			events.append({"type": "merge", "pos": Vector2(at, c.y - 20.0)})
			return


## A gurney's weight breaks the ice it runs over: a slab under it shatters, and a dam with it.
func _crush_ice(f: Foe) -> void:
	if veins == null:
		return
	for sl: Dictionary in veins.slabs.duplicate():
		if absf(float(sl.x) - f.x) < float(ICE.w) * 0.5 + float(f.spec.get("girth", 20.0)) and absf(float(sl.y) - f.y) < 10.0:
			events.append({"type": "shatter", "what": "ice", "by": "gurney", "pos": Vector2(sl.x, sl.y)})
			veins.melt(sl)


## Frozen things are brittle: the red slash breaks every slab within its reach (in the Hospice, as the design has it).
func _slash_shatters_ice() -> void:
	if veins == null:
		return
	var p := iris
	for gl: Dictionary in glass:
		var near: float = (float(gl.x) - p.x) * p.facing if p.facing > 0 else (p.x - (float(gl.x) + float(gl.w)))
		if not gl.open and near > -12.0 and near < float(SLASH.reach) and absf(stand_y(float(gl.x)) - p.y) < 20.0:
			gl.open = true
			blocks[int(gl.block)].open = true
			_stand_blocks()
			events.append({"type": "shatter", "what": "glass", "pos": Vector2(float(gl.x) + float(gl.w) * 0.5, ground - 50.0)})
	for sl: Dictionary in veins.slabs.duplicate():
		var ahead: float = (float(sl.x) - p.x) * p.facing
		if ahead > -float(ICE.w) * 0.5 - 12.0 and ahead < float(SLASH.reach) + float(ICE.w) * 0.5 and absf(float(sl.y) - p.y) < 40.0:
			events.append({"type": "shatter", "what": "ice", "pos": Vector2(sl.x, sl.y)})
			veins.melt(sl)


## The rend opens a seam it reaches, on the floor the seam stands on, and it stays open for the run.
func _rend_opens_seams() -> void:
	var p := iris
	for s: Dictionary in seams:
		var ahead: float = (float(s.x) - p.x) * p.facing
		var fy: float = float(s.floor) if float(s.floor) >= 0.0 else stand_y(float(s.x))
		if not s.open and ahead > -12.0 and ahead < SEAL_REACH and absf(fy - p.y) < 20.0:
			s.open = true
			blocks[int(s.block)].open = true
			_stand_blocks()
			events.append({"type": "seam", "id": s.id, "reward": s.reward, "pos": Vector2(s.x, p.y - 24.0)})


func _can_strike(f: Foe) -> bool:
	return f.state != "dead" and f.state != "gone" and not iris.struck.has(f) and not _untouchable(f)


## One blow meets one foe: it lands, or is turned aside. Returns whether it landed.
func _strike(f: Foe, damage: int, heavy: bool, move: String) -> bool:
	var p := iris
	p.struck.append(f)
	var at := Vector2(clampf(p.x + p.facing * 26.0, f.x - 30.0, f.x + 30.0), f.y - _foe_tall(f) * 0.55)
	if _turned_aside(f, heavy):
		# it met the blade and sent it back: nothing lands
		if p.state == "light" or p.state == "heavy" or p.on_ground:
			p.vx = -p.facing * 2.2
		events.append({"type": "glance", "foe": f.kind, "pos": at})
		return false
	p.landed_hit = true
	landed += 1
	f.flash = 8
	events.append({"type": "hit", "heavy": heavy, "foe": f.kind, "pos": at})
	var was_up := f.state == "launched"
	var shatter := veins != null and is_slash() and f.frozen > 0
	var marked := f.bruise > 0
	# a bruise doubles, a shattered foe takes triple; the larger applies, never both
	if shatter:
		damage *= SHATTER_TIMES
	elif marked:
		damage *= 2
	_damage(f, damage, heavy, move)
	if shatter:
		f.frozen = 0
		events.append({"type": "shatter", "what": "foe", "foe": f.kind, "pos": at})
	if marked:
		f.bruise = 0
		events.append({"type": "bruise", "on": false, "foe": f.kind, "pos": at})
	elif p.stance == "purple" and int(f.spec.hp) > 0 and f.state != "dead" and f.state != "gone" \
			and not (bool(f.base.get("no_bruise_winding", false)) and f.state == "windup") and not bool(f.base.get("no_bruise", false)):
		f.bruise = BRUISE_TICKS
		events.append({"type": "bruise", "on": true, "foe": f.kind, "pos": at})
	if p.stance == "orange":
		_orange_landed(f, damage, heavy, at)
	tert.landed(f, damage, heavy, move, at)
	if p.stance == "green" and int(f.spec.hp) > 0 and f.state != "dead" and f.state != "gone" and not bool(f.base.get("no_poison", false)):
		if f.poison == 0:
			f.poison_t = 0
		f.poison = POISON_TICKS
		events.append({"type": "poison", "on": true, "foe": f.kind, "pos": at})
	if was_up and f.state == "launched":
		# a husk in the air: a cut keeps it up beside her, the plunge pushes it down, the chop slams it
		f.drift = 0
		if move == "plunge":
			f.vy = 3.0
		elif move == "chop":
			f.vy = 7.0
		elif not heavy:
			f.vy = JUGGLE_VEL
	if move == "air" and not p.hung and floor_at(p.x, p.y) != INF:
		# the first cut of each that lands holds her there a moment; never over a pit
		p.hung = true
		p.hang = AIR_HANG
		events.append({"type": "hang", "pos": Vector2(p.x, p.y)})
	return true


## The plunge's blade meets whatever it comes down on, and she is thrown up off it. A foe takes its
## damage once each time she is off the ground, so bouncing on one is never a way to kill it, and
## it throws her up at most twice, so bouncing on one is never a way to wait out a fight either.
func _plunge_hits() -> void:
	var p := iris
	if p.t < int(PLUNGE.startup):
		return
	if p.t == int(PLUNGE.startup):
		_swing_event()
	for f: Foe in foes:
		if not _can_strike(f) or not _blade(f, PLUNGE.reach, PLUNGE.reach, PLUNGE.above, PLUNGE.below, false):
			continue
		var times := p.pogoed.count(f)
		if times >= 2:
			continue  # bounced on twice already: the blade goes on down past it
		var harmless := times > 0
		var glanced := false
		p.pogoed.append(f)
		if harmless:
			p.struck.append(f)
		else:
			glanced = not _strike(f, int(PLUNGE.damage), false, "plunge")
		p.enter("free")
		p.vy = POGO_VEL
		p.jumps = maxi(p.jumps, 1)
		p.air_cuts = 0
		p.buf_jump = 0  # a jump pressed during the plunge is forgotten: the bounce is never spent by accident
		events.append({"type": "bounce", "pos": Vector2(p.x, p.y + 18.0), "foe": f.kind, "glance": glanced, "harmless": harmless})
		return


## Some things do not let a cut land.
##  Sable, between swings, turns her sword aside with the haft: that is how she is shown the parry.
##  The bell keeper takes sword and axe alike on its bell unless it is reeling from a parry.
##  The banner bearer turns both aside with the pole unless it is reeling from a parry, driving the
##  pole into the ground, or drawing back after a thrust or a sweep. So each needs what it teaches:
##  the keeper a parry, the bearer a parry of the pole or a way past the blow.
func _turned_aside(f: Foe, heavy: bool) -> bool:
	if f.armor > 0:
		# armor and shields: the sword glances off, and only the axe breaks them
		if not heavy:
			return true
		f.armor -= 1
		f.flash = 10
		if f.armor == 0:
			events.append({"type": "armor_break", "foe": f.kind, "pos": Vector2(f.x, f.y - _foe_tall(f) * 0.6)})
			if f.state != "dead" and f.state != "stagger":
				f.enter("stagger")
		else:
			events.append({"type": "armor_crack", "foe": f.kind, "left": f.armor, "pos": Vector2(f.x, f.y - _foe_tall(f) * 0.6)})
		return true
	if f.kind == "sable" and not heavy and (f.state == "approach" or f.state == "idle" or f.state == "recover" or f.state == "guard"):
		f.facing = 1 if iris.x >= f.x else -1
		# guarding does not buy her time: Sable's next swing comes when it was going to
		f.count = f.t if f.state == "approach" else (f.count + f.t if f.state == "guard" else 0)
		f.enter("guard")
		return true
	if f.kind == "chromarch":
		return f.state != "stagger" and f.state != "stand"   # it stands, arms down, once its colors are spent: a cut lands then
	if f.kind == "keeper" or f.kind == "warden" or f.kind == "lieutenant" or f.kind == "matron" or f.kind == "gardener" or f.kind == "weeper" or f.kind == "hearthwarden" or f.spec.get("glances", false):
		return f.state != "stagger"
	if f.kind == "cog":
		# asleep it is only plates; awake its front glances, unless it reels or has its back to her
		return not f.awake or (f.state != "stagger" and (iris.x - f.x) * f.facing > 0.0)
	if f.spec.get("shield", false):
		# the shield is on its front: from behind, or from above, or while it reels, the blade bites
		var behind := (iris.x - f.x) * f.facing < 0.0
		var above := iris.y < f.y - 30.0 or iris.state == "plunge" or iris.state == "chop_fall"
		return f.state != "stagger" and not behind and not above
	if f.kind == "bearer":
		return f.state != "stagger" and f.state != "plant" and f.state != "thrust_recover" and f.state != "sweep_recover"
	if f.kind == "vigil":
		# its plates are polished to mirrors: open only while it reels, and for a moment after a slam
		return not (f.state == "stagger" or f.state == "reel" or (f.state == "slam_recover" and f.t <= int(f.spec.open)))
	return false


## A boss's soft weakness: while she wears the color its spec names ("weak"), her blows do a quarter
## more. The extra is carried in `f.weak_carry`, so small blows add up to it rather than rounding it
## away. It is never needed: no other color is ever asked for.
func _weak_extra(f: Foe, amount: int) -> int:
	if not f.spec.has("weak") or amount <= 0 or iris.stance != String(f.spec.weak):
		return 0
	f.weak_carry += float(amount) * WEAK_BONUS
	var extra := int(f.weak_carry)
	f.weak_carry -= float(extra)
	if extra > 0:
		events.append({"type": "weak_hit", "foe": f.kind, "extra": extra, "pos": Vector2(f.x, f.y - _foe_tall(f) * 0.6)})
	return extra


## move: the swing's name (see _move), for what only some swings do to a husk.
func _damage(f: Foe, amount: int, heavy: bool, move := "") -> void:
	amount += _weak_extra(f, amount)
	match f.kind:
		"sable":
			# training: nothing she does can hurt Sable, but the axe would still stagger them
			if heavy and f.state != "stagger":
				f.enter("stagger")
		"husk", "acolyte":
			f.hp -= amount
			f.awake = true
			if f.hp <= 0:
				_kill(f)
			elif f.state == "launched" or f.state == "downed":
				pass  # in the air or on the ground it only takes the damage
			elif move == "rising" and f.poise == 0 and f.state != "windup" and f.state != "strike":
				# the rising cut lifts it, as long as it could have been made to flinch. Once its arm
				# is back, nothing but killing it stops the blow.
				f.enter("launched")
				f.vy = LAUNCH_VEL
				f.drift = iris.facing
				events.append({"type": "launch", "foe": f.kind, "pos": Vector2(f.x, f.y)})
			elif f.poise == 0 and f.state != "windup" and f.state != "strike" and f.state != "stagger" and f.state != "recover":
				# A cut makes it flinch, and then it comes on: it will not flinch again for `poise`
				# frames. Once its arm is back nothing but killing it stops the blow. And a cut
				# never pulls it out of its reeling after a parry or its recovery after a swing:
				# those are her openings, and a flinch there would end them and start its answer.
				if move == "slide_cut":
					# a cut at its feet from a slide takes them from under it
					f.enter("downed")
					f.vy = 0.0
					events.append({"type": "downed", "foe": f.kind, "pos": Vector2(f.x, f.y)})
				else:
					f.enter("hit")
					f.poise = int(f.spec.poise)
					f.x = clampf(f.x + iris.facing * 5.0, f.lo, f.hi)
		"vigil":
			# only reached while its plates are open (see _turned_aside), or by a halo or a beam it was given back
			var phase_was := vigil_phase(f)
			f.hp -= amount
			if f.hp <= 0:
				_kill(f)
				return
			if vigil_phase(f) != phase_was:
				events.append({"type": "vigil_phase", "phase": vigil_phase(f), "pos": Vector2(f.x, f.y - f.spec.tall)})
		"matron":
			var was := matron_phase(f)
			f.hp -= amount
			if f.hp <= 0:
				_kill(f)
				return
			if matron_phase(f) != was:
				f.count = 0
				events.append({"type": "matron_phase", "phase": matron_phase(f), "pos": Vector2(f.x, f.y - f.spec.tall)})
		"gardener":
			var was_g := gardener_phase(f)
			f.hp -= amount
			if f.hp <= 0:
				_kill(f)
				return
			if gardener_phase(f) != was_g:
				f.count = 0
				events.append({"type": "gardener_phase", "phase": gardener_phase(f), "pos": Vector2(f.x, f.y - f.spec.tall)})
		"weeper":
			var was_w := weeper_phase(f)
			f.hp -= amount
			if f.hp <= 0:
				_kill(f)
				return
			if weeper_phase(f) != was_w:
				f.count = 0
				events.append({"type": "weeper_phase", "phase": weeper_phase(f), "pos": Vector2(f.x, f.y - f.spec.tall)})
		"hearthwarden":
			# only reached while it reels (a parry, or its cord cut), or by an echo of a blow that landed then
			var was_phase := warden_phase(f)
			f.hp -= amount
			if f.hp <= 0:
				_kill(f)
				return
			if warden_phase(f) != was_phase:
				events.append({"type": "warden_phase", "phase": warden_phase(f), "pos": Vector2(f.x, f.y - f.spec.tall)})
		"chromarch":
			finale.damaged(f, amount)
		"keeper", "cog":
			# only reached while it reels from a parry (or, for a cog, while it turns its back): the
			# bell, or the front plates, turn everything else aside
			var before := f.hp
			f.hp -= amount
			if f.hp <= 0:
				_kill(f)
				return
			if f.kind == "keeper" and before * 2 > int(f.spec.hp) and f.hp * 2 <= int(f.spec.hp):
				# half gone: from here its bell comes down twice
				events.append({"type": "keeper_half", "pos": Vector2(f.x, f.y - f.spec.tall)})
		"beast", "gurney":
			f.hp -= amount
			f.awake = true
			if f.hp <= 0:
				_kill(f)
			elif heavy and (f.state == "approach" or f.state == "idle" or f.state == "skid" or f.state == "toss_recover"):
				f.enter("hit")
		_:
			f.hp -= amount
			if f.hp <= 0:
				_kill(f)


func _kill(f: Foe) -> void:
	if f.kind == "chromarch" and finale.guard_kill(f):
		return   # the last keeper is never killed by a blow: it stands (finale.gd)
	f.hp = 0
	f.bleed = 0
	f.ember = 0
	f.poison = 0
	f.frozen = 0
	f.dazzle = 0
	f.enter("dead")
	events.append({"type": "kill", "foe": f.kind, "pos": Vector2(f.x, f.y - f.spec.tall * 0.5)})
	if f.kind == "keeper":
		court_on = false
		locked = Vector2(-1, -1)
		spark_live = true
		events.append({"type": "keeper_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "warden":
		events.append({"type": "warden_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "matron":
		matron_done = true
		ending_t = 0
		dark = false
		hazards.clear()
		if bed_x > 0.0:
			f.x = bed_x - 26.0          # she does not fall: she walks to the bed and sits at its edge
			f.facing = 1
		for o: Foe in foes:
			if o.kind == "gurney" and o.state != "dead" and o.state != "gone" and o.x >= float(arena[0]) - 40.0:
				o.enter("gone")
		events.append({"type": "matron_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "gardener":
		gardener_done = true
		ending_t = 0
		hazards.clear()
		f.x = bed_x - 26.0          # she does not fall: she walks to the last bed and sits at its edge
		f.facing = 1
		events.append({"type": "gardener_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "weeper":
		weeper_done = true
		ending_t = 0
		tide_waves.clear()
		tears.clear()
		events.append({"type": "weeper_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "hearthwarden":
		warden_on = false
		warden_done = true
		warden_t = 0
		locked = Vector2(-1, -1)
		echoes.clear()
		trails.clear()
		events.append({"type": "hearthwarden_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "bearer":
		front_on = false
		locked = Vector2(-1, -1)
		events.append({"type": "bearer_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "vigil":
		vigil_on = false
		locked = Vector2(-1, -1)
		halo = {}
		events.append({"type": "vigil_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "beast" and f.wakes == "red" and f.spec == FOES.beast:
		# the last of them, and the one who raised it is watching
		events.append({"type": "herd_last", "pos": Vector2(float(herd[-1].x), float(herd[-1].y) - 60.0)})


func _awake(f: Foe) -> bool:
	if f.wakes == "red" and not has_red:
		return false
	if f.wake_when != "" and veins != null and not veins.all_cond(f.wake_when):
		return false
	match f.kind:
		"cog":
			# it wakes when its socket is lit, and not by anything else
			if f.socket != "" and light != null:
				var lit_now := light.is_lit(f.socket)
				if lit_now and not f.socket_was_lit and not f.awake and absf(iris.x - f.x) <= COG_WAKE_RANGE:
					f.awake = true
					events.append({"type": "cog_wake", "pos": Vector2(f.x, f.y - float(f.spec.tall) * 0.5)})
				f.socket_was_lit = lit_now
			return f.awake
		"sable":
			return training == "on" or training == "quiet"
		"keeper":
			return court_on
		"matron", "gardener":
			f.awake = not arena.is_empty() and iris.state != "dead" and iris.x > float(arena[0]) + 24.0
			return f.awake
		"foreman", "curator", "groundskeeper", "harbormaster", "astronomer", "impresario":
			f.awake = not arena.is_empty() and iris.state != "dead" and iris.x > float(arena[0]) + 24.0
			return f.awake
		"weeper":
			f.awake = not arena.is_empty() and iris.state != "dead" and iris.x > float(arena[0]) + 24.0 and not weeper_done
			return f.awake
		"bearer":
			return front_on
		"vigil":
			return vigil_on
		"hearthwarden":
			return warden_on
		"chromarch":
			return finale.awake(f)
		"thrower":
			# it only ever looked one way
			var ahead := (iris.x - f.x) * f.facing
			return ahead > 12.0 and ahead < f.spec.sight and absf(iris.y - f.y) < 44.0
	var dx := absf(iris.x - f.x)
	if f.kind == "husk" and village == "field":
		dx = minf(dx, absf(sable.x - f.x))  # Sable, fighting beside her, wakes them too
	if f.awake:
		f.awake = dx < f.spec.sight + 100.0
	else:
		# a scrambler sees down and up the steps it runs
		f.awake = dx < f.spec.sight and absf(iris.y - f.y) < (200.0 if f.spec.get("scrambles", false) else 60.0)
	return f.awake


func _foe_think(f: Foe) -> void:
	if f.flash > 0:
		f.flash -= 1
	if f.state == "gone":
		return
	f.t += 1
	f.moving = false
	if f.poise > 0:
		f.poise -= 1
	if f.bruise > 0:
		f.bruise -= 1
	if f.state == "dead":
		if f.spec.get("fixed", false):
			return    # an eye stays in its mount
		# one killed in the air comes down where it was
		var fl := f.perch if f.perch != INF else stand_y(f.x)
		if f.y < fl - 0.01 or f.vy < 0.0:
			f.vy += FOE_GRAVITY
			f.y += f.vy
			if f.y >= fl:
				f.y = fl
				f.vy = 0.0
		if f.reform > 0 and f.t >= int(f.spec.die) + f.reform:
			# a puzzle husk rises again where it stood, so a room never needs one that is gone
			f.hp = int(f.spec.hp)
			f.x = f.home
			f.y = stand_y(f.home)
			f.frozen = 0
			f.enter("idle")
			events.append({"type": "reform", "pos": Vector2(f.x, f.y)})
		return
	if f.frozen > 0:
		# held in ice: its clock and its bleeding stand still until it thaws
		f.frozen -= 1
		f.t -= 1
		f.moving = false
		if f.frozen == 0:
			events.append({"type": "thaw", "pos": Vector2(f.x, f.y - f.spec.tall * 0.5)})
		return
	if f.resin > 0:
		# held in amber resin: its clock runs at half speed
		f.resin -= 1
		if frame % 2 == 1 and f.state != "dead":
			f.t -= 1
			f.moving = false
			return
	if f.lull > 0:
		f.lull -= 1
		if f.state == "idle" or f.state == "approach":
			f.moving = false
			return   # it neither walks nor begins a blow until the lull is over
	if f.bleed > 0:
		# what a red parry leaves behind
		f.bleed_t += 1
		if f.bleed_t >= BLEED_EVERY:
			f.bleed_t = 0
			f.bleed -= 1
			f.hp -= 1
			events.append({"type": "bleed", "pos": Vector2(f.x, f.y - f.spec.tall * 0.5)})
			if f.hp <= 0:
				_kill(f)
				return
	if f.ember > 0:
		f.ember_t += 1
		if f.ember_t >= EMBER_EVERY:
			f.ember_t = 0
			f.ember -= 1
			f.hp -= 1
			events.append({"type": "ember", "pos": Vector2(f.x, f.y - f.spec.tall * 0.5), "foe": f.kind})
			if f.hp <= 0:
				_kill(f)
				return
	if f.poison > 0:
		# what a green hit leaves behind: it works on a boss too, through the plates that turn a blade aside
		f.poison_t += 1
		if f.poison_t >= POISON_EVERY:
			f.poison_t = 0
			f.poison -= 1
			var was_ph := gardener_phase(f) if f.kind == "gardener" else 0
			f.hp -= 1
			events.append({"type": "poison", "on": f.poison > 0, "tick": true, "foe": f.kind, "pos": Vector2(f.x, f.y - f.spec.tall * 0.5)})
			if f.hp <= 0:
				_kill(f)
				return
			if f.kind == "gardener" and gardener_phase(f) != was_ph:
				f.count = 0
				events.append({"type": "gardener_phase", "phase": gardener_phase(f), "pos": Vector2(f.x, f.y - f.spec.tall)})
	if f.kind == "lenseye":
		_think_eye(f)
		return
	if f.kind == "moth":
		_think_moth(f)
		return
	if f.dazzle > 0 and not ["stagger", "hit", "launched", "downed"].has(f.state):
		# blind: it begins no blow, never turns toward her, and walks on the way it faces
		f.dazzle -= 1
		if f.state != "approach":
			f.enter("approach")
		_walk_blind(f)
		if f.dazzle == 0:
			events.append({"type": "dazzle_end", "pos": Vector2(f.x, f.y - f.spec.tall * 0.5), "foe": f.kind})
		return
	if f.kind == "vigil":
		_think_vigil(f)
		return
	# after the red comes back, what is left out here strikes in red: the beasts, and the run out's
	# garrison past the gate, which wakes with it. The field's waves come before the red is hers,
	# so their blows stay plain and the gray shield answers them.
	if f.kind == "beast" or f.wakes == "red":
		f.color = "red" if has_red else ""
	if _beside_her(f):
		_think_mate(f)
		return
	match f.kind:
		"beast", "gurney":
			_think_beast(f)
		"thrower":
			_think_thrower(f)
		"bearer":
			_think_bearer(f)
		"hookman":
			_think_hookman(f)
		"dropper":
			if f.state in ["hang", "drop_tell", "fall", "crush"]:
				_think_dropper(f)
			else:
				_think_melee(f)
		_:
			_think_melee(f)


## A blinded foe: straight ahead at half its speed, turning back at the end of its ground, at a wall
## or at a lip. A foe with nowhere to go (its ground has no length) stands.
func _walk_blind(f: Foe) -> void:
	f.moving = false
	if f.hi - f.lo < 1.0:
		return
	var step: float = float(f.spec.speed) * DAZZLE_SPEED * f.facing
	var nx := f.x + step
	var girth: float = maxf(float(f.spec.get("girth", 8.0)), 4.0)
	var body := Rect2(nx - girth, f.y - float(f.spec.tall), girth * 2.0, float(f.spec.tall)).grow(-0.5)
	var turn := nx <= f.lo or nx >= f.hi
	if not turn:
		for r: Rect2 in solids:
			if body.intersects(r):
				turn = true
		var ahead := floor_at(nx + f.facing * girth, f.y - 1.0)
		if ahead == INF or ahead > f.y + 12.0:
			turn = true
	if turn:
		f.facing = -f.facing
	else:
		f.x = nx
		f.moving = true


## Sable, the husks, the bell keeper: walk up, wind up, strike, recover.
func _think_melee(f: Foe) -> void:
	if f.kind == "husk" and _goes_for_sable(f) and (f.state == "idle" or f.state == "approach" or f.state == "strike"):
		_husk_at_sable(f)
		return
	var s := f.spec
	var dx := iris.x - f.x
	match f.state:
		"launched":
			# thrown up by the rising cut: it cannot wind up, strike or turn until it is down again
			f.vy += FOE_GRAVITY
			f.y += f.vy
			if f.drift != 0:
				f.x = clampf(f.x + f.drift * LAUNCH_DRIFT, f.lo, f.hi)
			var fl := stand_y(f.x)
			if f.y >= fl and f.vy > 0.0:
				f.y = fl
				f.vy = 0.0
				f.drift = 0
				f.enter("downed")
				events.append({"type": "downed", "foe": f.kind, "pos": Vector2(f.x, f.y)})
		"downed":
			# Up again, it waits its rest and winds up before anything can lift, trip or make it
			# flinch again: the rest and the wind-up together are less than its poise.
			if f.t >= DOWNED:
				f.enter("approach")
				f.poise = int(s.poise)
		"idle":
			if _awake(f) and iris.state != "dead":
				f.enter("approach")
		"approach":
			if not _awake(f) or iris.state == "dead":
				f.enter("idle")
				return
			f.facing = 1 if dx >= 0 else -1
			if absf(dx) > s.range:
				var nx := clampf(f.x + f.facing * s.speed, f.lo, f.hi)
				f.moving = absf(nx - f.x) > 0.01
				f.x = nx
				if s.get("scrambles", false):
					f.y = stand_y(f.x)  # up a step or down one, as it runs
			elif f.t > int(s.rest) - _gap_cut(f) \
					and absf(iris.y - f.y) < 34.0 and _pair_ready(f) and _calm_ok(f) and not _matron_holds(f):
				if s.has("blows"):
					_next_blow(f)
				f.enter("windup")
				f.hit_done = false
				f.tolled = false
				f.echo = false
				# worn down, the keeper swings twice; a pike always thrusts twice
				f.second = ((f.kind == "keeper" or f.kind == "warden" or bool(s.get("twice_at_half", false))) and f.hp * 2 <= int(s.hp)) or bool(s.get("string", false))
				if f.kind == "matron" or f.kind == "gardener" or f.kind == "hearthwarden":
					f.second = f.stitch
				_pick_rhythm(f)
		"windup":
			_windup(f)
		"again":
			var again := windup_of(f, int(s.again))
			_toll(f, again)
			if f.t >= again:
				f.enter("strike")
				f.hit_done = false
				f.echo = true
		"strike":
			if s.has("lunge"):
				f.x = clampf(f.x + f.facing * float(s.lunge), f.lo, f.hi)  # the hound's lunge: 90 px in all
				f.moving = true
			if s.has("release"):
				# the Weeping Keeper's wave and tears: nothing to parry, something to read (see _weeper_release)
				if not f.hit_done and f.t >= int(s.get("lands", 0)):
					f.hit_done = true
					_weeper_release(f, String(s.release))
			elif s.get("jet", false):
				if not f.hit_done and f.t >= int(s.get("lands", 0)):
					_jet_hits(f)
			elif not f.hit_done and f.t >= int(s.get("lands", 0)):
				_melee_lands(f)
				if f.state != "strike":
					return  # she jumped or dodged it, or turned it: it reels
			if f.state == "strike" and f.t >= s.active:
				_foe_fire(f)
				if f.second:
					f.second = false
					f.tolled = false
					f.facing = 1 if dx >= 0 else -1
					if s.has("blows"):
						_set_blow(f, 1)
					f.enter("again")
				else:
					f.enter("recover")
		"recover":
			if f.t >= s.recovery:
				f.enter("approach")
		"stagger":
			if f.t >= (int(s.owed) if f.second else int(s.stagger)) + f.stagger_extra:
				f.stagger_extra = 0
				_owed_blow(f, dx)
		"hit":
			if f.t >= s.hit_stun:
				f.enter("approach")
				f.t = int(s.rest) + 1  # struck, it does not wait to answer
		"guard":
			var waited := f.count + f.t
			if waited > int(s.rest) and absf(dx) <= float(s.range) + 14.0 and absf(iris.y - f.y) < 34.0:
				f.enter("windup")
				f.hit_done = false
				f.tolled = false
				f.echo = false
			elif f.t >= int(s.guard):
				f.enter("approach")
				f.t = waited


## A melee blow at its moment: it meets her, or she has jumped it (a low one) or slipped it (a strong one).
func _melee_lands(f: Foe) -> void:
	var p := iris
	var s := f.spec
	var ans := answer_of(f)
	var ahead := (p.x - f.x) * f.facing
	var near := ahead > -8.0 and ahead < float(s.reach) and p.state != "dead" and p.safe == 0
	if ans == "jump" and p.y < f.y - 16.0:
		if near and f.y - p.y < 90.0:
			_evaded(f, "jump")
		return
	if ans == "dodge" and _dodging():
		# a hop back has often left its reach already: that was the dodge
		if ahead > -48.0 and ahead < float(s.reach) + 48.0 and absf(p.y - f.y) < 34.0:
			_evaded(f, "dodge")
		return
	if _in_reach(f, p, s.reach):
		_resolve_strike(f, false, float(s.get("push", 3.4)))


## The bellows-man's jet: along the floor, 120 px, and never parried. It misses her in the air and
## outside its reach; a dodge or a hit just taken lets it through.
func _jet_hits(f: Foe) -> void:
	var p := iris
	var ahead := (p.x - f.x) * f.facing
	if ahead < -8.0 or ahead > float(f.spec.reach):
		return
	if p.y < f.y - 16.0:
		if p.state != "dead" and p.safe == 0:
			_evaded(f, "jump", false)  # the jet runs on: only she is freed
		return
	if p.state == "dead" or _dodging() or p.safe > 0:
		return
	f.hit_done = true
	_hurt(int(f.spec.damage), f.facing * 3.0, Vector2(p.x, p.y - 22.0), f.kind)


## A foe of the Ember Hearth whose blow has ended without being turned aside leaves a fire on the
## floor (40 frames) where it fell; on a soot patch it lights the wick. A parried blow never gets here.
func _foe_fire(f: Foe) -> void:
	var how := String(f.spec.get("fire", ""))
	if how == "" or flame == null:
		return
	var xs := []
	match how:
		"end":
			xs = [f.x + f.facing * float(f.spec.reach)]
		"here":
			xs = [f.x]
		"jet":
			for k in range(0, int(f.spec.reach) + 1, 8):
				xs.append(f.x + f.facing * float(k))
	events.append({"type": "foe_fire", "x": float(xs[0]), "y": f.y, "foe": f.kind, "frames": 40})
	for x: float in xs:
		flame.light_soot(Vector2(x, f.y), 14.0)


## A foe that was parried between the two blows of a pair still owes the second: its stagger is
## cut short (spec "owed", about half) and the follow-up comes out of it with its full wind-up, so
## the cue still comes CUE frames before the blow. A foe that is not owed one goes back to work.
## A Hospice foe does not begin a blow in the 6 frames after she changes color: a swap for the right color is never
## punished.
func _calm_ok(f: Foe) -> bool:
	return not bool(f.base.get("calm", false)) or frame - stance_frame >= 6


## The foe chooses its next blow from its `blows`: a stitcher by turns, a string (the bandager's) from the first.
func _next_blow(f: Foe) -> void:
	if f.kind == "matron":
		_matron_pick(f)
		return
	if f.kind == "hearthwarden":
		_warden_pick(f)
		return
	if f.kind == "gardener":
		_gardener_pick(f)
		return
	if f.kind == "chromarch":
		finale.pick(f)
		return
	if f.kind == "weeper":
		_weeper_pick(f)
		return
	var blows: Array = f.base.blows
	var i := 0 if bool(f.base.get("string", false)) else f.count % blows.size()
	f.count += 1
	_set_blow(f, i)


## 1 above 40 health, 2 above 20, else 3.
func matron_phase(f: Foe) -> int:
	return 1 if f.hp > 40 else (2 if f.hp > 20 else 3)


## Her blows by phase: 0 thrust, 1 sweep, 2 lamp, 10 a stitch pair. Each phase starts its round over, and the lamp is
## the second blow of the third, so the quick route meets it.
const MATRON_PATTERN := [[0, 1], [0, 1, 10, 1, 0, 10], [0, 2, 1, 0, 2, 10, 1]]


func _matron_pick(f: Foe) -> void:
	var pat: Array = MATRON_PATTERN[matron_phase(f) - 1]
	var code: int = pat[f.count % pat.size()]
	f.count += 1
	f.stitch = code == 10
	_set_blow(f, 0 if code == 10 else code)
	if f.stitch:
		events.append({"type": "stitch", "pos": Vector2(f.x, f.y - 60.0)})


## She waits, and starts no new blow, while a gurney she had pushed in is still alive.
func _matron_holds(f: Foe) -> bool:
	if f.kind != "matron":
		return false
	for o: Foe in foes:
		if o.kind == "gurney" and o.state != "dead" and o.state != "gone" and o.x >= float(arena[0]) - 40.0:
			return true
	return false


## A reel of hers from a parry: a red one lasts 70 frames, a white one 50, a blue one freezes her for 100 (90 in
## the third phase) and ends with the freeze. She does not bleed.
func _matron_reel(f: Foe, stance: String) -> void:
	f.bleed = 0
	f.stagger_extra = 0
	if stance == "red":
		f.stagger_extra = int(f.spec.stagger_red) - int(f.spec.stagger)
	elif stance == "blue":
		f.frozen = int(f.spec.freeze3) if matron_phase(f) >= 3 else int(f.spec.freeze)
		f.stagger_extra = 2 - int(f.spec.stagger)


## The Hearthwarden's phase: 1 above 56 health, 2 above 28, else 3.
func warden_phase(f: Foe) -> int:
	return 1 if f.hp > 56 else (2 if f.hp > 28 else 3)


## Its blows by phase: 0 poker, 1 ladle, 2 breath, 10 a pair (poker, then ladle). Each phase starts its round over, and the
## breath, which no shield turns, comes in the second phase after the first pair.
const WARDEN_PATTERN := [[0, 1], [0, 1, 10, 2, 0, 10], [0, 2, 10, 1, 2, 10, 0]]


func _warden_pick(f: Foe) -> void:
	var phase := warden_phase(f)
	if phase != f.phase_seen:
		f.phase_seen = phase
		f.count = 0
	var pat: Array = WARDEN_PATTERN[phase - 1]
	var code: int = pat[f.count % pat.size()]
	f.count += 1
	f.stitch = code == 10
	_set_blow(f, 0 if code == 10 else code)
	if f.stitch:
		events.append({"type": "pair", "pos": Vector2(f.x, f.y - 70.0)})


## A reel of its from a parry: white 50 frames, yellow 60, red 70. It does not bleed, and nothing blinds it.
func _warden_reel(f: Foe, stance: String) -> void:
	f.bleed = 0
	f.dazzle = 0
	f.stagger_extra = 0
	if stance == "red":
		f.stagger_extra = int(f.spec.stagger_red) - int(f.spec.stagger)
	elif stance == "yellow":
		f.stagger_extra = int(f.spec.stagger_yellow) - int(f.spec.stagger)


## What the fight does apart from her blows: linen columns drop in the second and third phase, a gurney is
## pushed in when a second-phase reel ends, and the lamps go out in the third.
func _matron_step() -> void:
	var m: Foe = null
	for f: Foe in foes:
		if f.kind == "matron":
			m = f
	if m == null:
		return
	if m.state == "dead":
		hazards.clear()
		return
	if m.awake and m.state == "approach" and matron_phase(m) >= 2 and m.t == 40 and m.count % 2 == 0 and hazards.is_empty():
		hazards.append({"x": iris.x, "t": 0})
		events.append({"type": "linen", "x": iris.x, "pos": Vector2(iris.x, ground - 20.0)})
	for h: Dictionary in hazards.duplicate():
		h.t += 1
		if h.t == LINEN_DROP and absf(iris.x - float(h.x)) < LINEN_HALF and iris.state != "dead":
			_hurt(1, 0.0, Vector2(iris.x, iris.y - 22.0), "linen")
		if h.t >= LINEN_DROP + 8:
			hazards.erase(h)
	if gurney_due:
		gurney_due = false
		var from_left: bool = iris.x > (float(arena[0]) + float(arena[1])) * 0.5
		var x: float = float(arena[0]) + 8.0 if from_left else float(arena[1]) - 8.0
		var gur := _place_foe({"kind": "gurney"}, x)
		gur.lo = float(arena[0])
		gur.hi = float(arena[1])
		gur.facing = 1 if from_left else -1
		gur.awake = true
		gur.keep_awake = false
		gur.count = 0
	if not dark and matron_phase(m) >= 3:
		dark = true
		events.append({"type": "dark", "pos": Vector2(m.x, m.y - 80.0)})


## 1 above 50 health, 2 above 25, else 3.
func weeper_phase(f: Foe) -> int:
	return 1 if f.hp > 50 else (2 if f.hp > 25 else 3)


## The Weeping Keeper's blows by phase: 0 the slam, 1 the wave, 2 the tears. Each phase starts its round over, so the first
## blow of a phase is always a slam, and the slam stays the one blow that opens it.
const WEEPER_PATTERN := [[0, 1], [0, 2, 1, 0, 2, 1], [0, 2, 1, 0, 1, 2, 0]]


func _weeper_pick(f: Foe) -> void:
	var pat: Array = WEEPER_PATTERN[weeper_phase(f) - 1]
	var code: int = pat[f.count % pat.size()]
	f.count += 1
	_set_blow(f, code)


## How many frames sooner it starts its next blow: from the second phase it gives her 20 less.
func _gap_cut(f: Foe) -> int:
	if f.kind == "matron" and matron_phase(f) >= 2:
		return int(f.spec.gap_cut)
	if f.kind == "weeper" and weeper_phase(f) >= 2:
		return int(f.spec.gap_cut)
	if f.kind == "hearthwarden" and warden_phase(f) >= 2:
		return int(f.spec.gap_cut)
	if f.kind == "chromarch" and finale.shown >= 2:
		return int(f.spec.gap_cut)
	return 0


## Its reel from a parry: a white one staggers it 60 frames, a blue one freezes it `freeze` frames and ends with the
## freeze. It does not bleed.
func _weeper_reel(f: Foe, stance: String) -> void:
	f.bleed = 0
	f.stagger_extra = 0
	if stance == "blue":
		f.frozen = int(f.spec.freeze)
		f.stagger_extra = 2 - int(f.spec.stagger)


## The wave leaves it, running along the floor toward her, or a line of tears is marked for her.
func _weeper_release(f: Foe, what: String) -> void:
	if what == "wave":
		tide_waves.append({"x": f.x + f.facing * 28.0, "dir": f.facing, "t": 0, "frozen": 0})
		events.append({"type": "wave", "dir": f.facing, "pos": Vector2(f.x + f.facing * 28.0, ground)})
		return
	# tears: a column at her feet and two either side, each its own gap from the last, the nearest to the Keeper first
	var xs: Array = []
	for k in [-2, -1, 0, 1, 2]:
		var x := iris.x + float(k) * TEARS_STEP
		if x > float(arena[0]) + 20.0 and x < float(arena[1]) - 20.0:
			xs.append(x)
	xs.sort_custom(func(a: float, b: float) -> bool: return absf(a - f.x) < absf(b - f.x))
	for i in xs.size():
		tears.append({"x": float(xs[i]), "t": 0, "fall": TEARS_MARK + i * TEARS_ORDER, "done": false})
		events.append({"type": "tears_mark", "pos": Vector2(float(xs[i]), ground)})


## The arena floods for the third phase, or drains.
func _flood(on: bool) -> void:
	flooded = on
	for w: Dictionary in waters:
		if w.get("arena", false):
			w.dry = not on
			w.top = ground - FLOOD_DEPTH if on else ground


## What the Weeping Keeper's water does each frame: the waves run and hit (or freeze), the tears fall, the arena floods in
## the third phase and drains when it is down.
func _weeper_step() -> void:
	var p := iris
	var w: Foe = null
	for f: Foe in foes:
		if f.kind == "weeper":
			w = f
	for wv: Dictionary in tide_waves.duplicate():
		wv.t += 1
		if wv.frozen > 0:
			wv.frozen -= 1
			if wv.frozen == 0:
				events.append({"type": "wave_melt", "pos": Vector2(wv.x, ground)})
				tide_waves.erase(wv)
			continue
		wv.x += float(wv.dir) * WAVE_SPEED
		if wv.x < float(arena[0]) - 20.0 or wv.x > float(arena[1]) + 20.0:
			tide_waves.erase(wv)
			continue
		if p.state != "dead" and absf(p.x - wv.x) < WAVE_HALF + HALF and p.y > ground - WAVE_TALL and not _dodging() and p.safe == 0:
			tide_waves.erase(wv)
			events.append({"type": "wave_break", "pos": Vector2(p.x, p.y - 10.0)})
			_hurt(1, float(wv.dir) * 3.4, Vector2(p.x, p.y - 12.0), "wave")
	for t: Dictionary in tears.duplicate():
		t.t += 1
		if t.t == int(t.fall):
			events.append({"type": "tear", "pos": Vector2(t.x, ground)})
			if p.state != "dead" and absf(p.x - float(t.x)) < TEARS_HALF + HALF and not _dodging() and p.safe == 0:
				_hurt(1, 0.0, Vector2(p.x, p.y - 22.0), "tears")
		if t.t >= int(t.fall) + 8:
			tears.erase(t)
	if w != null and w.state != "dead" and w.state != "gone":
		if weeper_phase(w) >= 3 and not flooded:
			_flood(true)
			events.append({"type": "flood", "pos": Vector2((float(arena[0]) + float(arena[1])) * 0.5, ground)})
	elif flooded:
		_flood(false)


## Its spec becomes the kind's with blow `i` merged in, and its color the blow's.
func _set_blow(f: Foe, i: int) -> void:
	var b: Dictionary = f.base.blows[i]
	f.spec = f.base.merged(b, true)
	f.color = String(b.color)


func _owed_blow(f: Foe, dx: float) -> void:
	if not f.second:
		f.enter("approach")
		if f.kind == "matron" and matron_phase(f) == 2 and not _matron_holds(f):
			gurney_due = true
		return
	f.second = false
	f.tolled = false
	f.facing = 1 if dx >= 0 else -1
	if f.spec.has("blows"):
		_set_blow(f, 1)
	f.enter("again")
	if f.kind == "bearer":
		events.append({"type": "unfurl", "pos": Vector2(f.x, f.y - 100.0)})


## The cue to parry: the keeper's bell rings, or a blade or a claw catches the light, CUE frames
## before the blow lands. The same gap for all of them, so what the yard teaches holds in the
## ruins and the court.
func _toll(f: Foe, length: int) -> void:
	if f.tolled:
		return
	if f.spec.has("release"):
		# nothing to parry: the Keeper lifts its arms CUE frames ahead of the wave or the tears
		if f.t >= length - CUE + 1:
			f.tolled = true
			events.append({"type": "warn", "kind": String(f.spec.release), "who": f, "pos": Vector2(f.x, f.y - float(f.spec.tall) - 10.0)})
		return
	if f.spec.has("toll") and f.t >= length - int(f.spec.toll):
		f.tolled = true
		events.append({"type": "toll", "second": f.state == "again",
			"pos": Vector2(f.x + f.facing * 6.0, f.y - f.spec.tall - 26.0)})
	elif answer_of(f) != "parry" and f.spec.has("cue"):
		# no glint: its body and the ground say what to do
		var hold := STRONG_HOLD if answer_of(f) == "dodge" else 0
		if f.t >= length - int(f.spec.cue) - hold:
			f.tolled = true
			events.append({"type": "tell", "answer": answer_of(f), "who": f, "color": f.color, "pos": Vector2(f.x, f.y)})
	elif f.spec.has("cue") and f.t >= length - int(f.spec.cue):
		f.tolled = true
		# who glints, and roughly where its weapon is, for a picture that carries no mark of its
		# own: Sable's axe is up behind her head, a husk's claw is low in front of it
		var at := Vector2(f.x - f.facing * 10.0, f.y - f.spec.tall - 38.0)
		if f.kind != "sable":
			at = Vector2(f.x + f.facing * 6.0, f.y - 10.0)
		events.append({"type": "glint", "who": f, "pos": at, "color": f.color})


## A Standard Guard lieutenant begins its thrust only when its other half's began `gap` frames ago
## (or `tight`, once either is hurt), so their blows land in turn and each can be parried.
func _pair_ready(f: Foe) -> bool:
	var o := f.partner
	if o == null or o.state == "dead" or o.state == "gone" or o.state != "windup":
		return true
	var hurt := f.hp < int(f.spec.hp) or o.hp < int(o.spec.hp)
	return o.t >= int(f.spec.tight if hurt else f.spec.gap)


## Whether a hookman on its ledge has a line to her: along the slope and below it (or level).
func _hook_line(f: Foe) -> bool:
	var dx := iris.x - f.x
	var below := iris.y - f.y
	return absf(dx) < float(f.spec.reach_x) and below > -10.0 and below < float(f.spec.reach_up) \
		and not _wall_between(f.x, iris.x, minf(f.y, iris.y))


func _think_hookman(f: Foe) -> void:
	var s := f.spec
	var dx := iris.x - f.x
	match f.state:
		"idle", "approach":
			if iris.state == "dead" or not _hook_line(f):
				if f.state == "approach" and iris.state == "dead":
					f.enter("idle")
				return
			f.facing = 1 if dx >= 0 else -1
			if f.state == "idle":
				f.enter("approach")
				f.t = int(s.rest) - 30  # it has been watching the slope: its first throw comes soon
			elif f.t > s.rest:
				f.enter("windup")
				f.hit_done = false
				f.tolled = false
				f.echo = false
		"windup":
			if f.t < int(s.windup) - 6:
				f.facing = 1 if dx >= 0 else -1
			_toll(f, int(s.windup))
			if f.t >= s.windup:
				f.enter("strike")
				f.hit_done = false
				events.append({"type": "hook", "pos": Vector2(f.x + f.facing * 10.0, f.y - 30.0), "to": Vector2(iris.x, iris.y - 24.0)})
		"strike":
			if not f.hit_done and f.t >= int(s.lands) and _hook_line(f) and dx * f.facing > -8.0:
				# landed, the line hauls her toward it for `tow` frames; parried, it is cut
				var before := taken
				_resolve_strike(f, false, -float(s.drag))
				if taken > before:
					tow = int(s.tow)
					tow_dir = -f.facing
			if f.state == "strike" and f.t >= s.active:
				f.enter("recover")
		"recover":
			if f.t >= s.recovery:
				f.enter("approach")
		"stagger":
			if f.t >= s.stagger:
				f.enter("approach")


func _think_dropper(f: Foe) -> void:
	var s := f.spec
	var dx := iris.x - f.x
	match f.state:
		"hang":
			if f.wave and iris.state != "dead":
				# on the field it runs along its rope's rail over her
				f.x = clampf(f.x + clampf(dx, -1.2, 1.2), f.lo, f.hi)
				f.moving = absf(dx) > 0.5
			if iris.state != "dead" and absf(dx) < float(s.trigger) and iris.y > f.y + 20.0 and iris.y < f.y + float(s.hang) + 40.0:
				f.enter("drop_tell")
				# the rope glints: it lands CUE frames from now
				events.append({"type": "glint", "who": f, "pos": Vector2(f.x, f.y - f.spec.tall - 10.0)})
		"drop_tell":
			if f.t >= int(s.tell):
				f.enter("fall")
		"fall":
			var floor_y := stand_y(f.x)
			f.y = minf(floor_y, f.y + float(s.hang) / float(s.fall))
			if f.t >= int(s.fall):
				f.y = floor_y
				f.facing = 1 if dx >= 0 else -1
				f.enter("crush")
				f.hit_done = false
				events.append({"type": "crush", "pos": Vector2(f.x, f.y)})
				_dropper_crush(f)
		"crush":
			_dropper_crush(f)
			if f.state == "crush" and f.t >= int(s.crush_active):
				f.enter("stagger")  # it lies reeling where it fell


func _dropper_crush(f: Foe) -> void:
	if not f.hit_done and absf(iris.x - f.x) <= float(f.spec.crush) and absf(iris.y - f.y) < 34.0:
		_resolve_strike(f)


## A war beast. Far off it rakes the ground and charges; close, it hooks upward with its horns.
func _think_beast(f: Foe) -> void:
	var s := f.spec
	var p := iris
	var dx := p.x - f.x
	match f.state:
		"idle":
			if _awake(f) and p.state != "dead":
				f.enter("approach")
		"approach":
			if not _awake(f) or p.state == "dead":
				f.enter("idle")
				return
			f.facing = 1 if dx >= 0 else -1
			# She is over ground more than 8 px above its own (a bank, the cart): there is nothing
			# up there for its horns but the wall under her, and a beast that charged that wall
			# could be cut down from above at no risk. So it does not rake or toss; if she is
			# near it turns and trots off, and it comes back when she comes down.
			var above: bool = floor_at(p.x, p.y) < f.y - 8.0
			# Over ground more than 8 px below its own (a step down from it): its horns
			# would only find the step's edge, so it keeps its charge until she comes up to it.
			var under: bool = floor_at(p.x, p.y) > f.y + 8.0 and floor_at(p.x, p.y) != INF
			if above and absf(dx) < 110.0:
				f.facing = -f.facing
				var off := clampf(f.x + f.facing * s.speed * 3.0, f.lo, f.hi)
				f.moving = absf(off - f.x) > 0.01
				f.x = off
			elif absf(dx) > s.sight - 20.0:
				var nx := clampf(f.x + f.facing * s.speed, f.lo, f.hi)
				f.moving = absf(nx - f.x) > 0.01
				f.x = nx
			elif not above and not under and f.t > s.rest and absf(p.y - f.y) < 34.0:
				f.hit_done = false
				if absf(dx) < s.toss_range:
					f.enter("toss_tell")
					# its horns catch the light as its head goes down: the same cue as a blade's,
					# and the toss lands on the first frame after the tell, CUE frames from now
					events.append({"type": "glint", "who": f, "pos": Vector2(f.x + f.facing * 58.0, f.y - 42.0)})
				else:
					f.enter("tell")
					if f.kind == "gurney":
						f.color = "blue" if f.count % 2 == 0 else "red"   # blue, then red, then blue again
						f.count += 1
					events.append({"type": "rake", "pos": Vector2(f.x + f.facing * 20.0, f.y)})
		"tell":
			if s.get("shudder", false) and f.t == int(s.tell) - CUE:
				# the bed shudders and its wheels squeal: CUE frames before it goes
				events.append({"type": "glint", "who": f, "pos": Vector2(f.x + f.facing * 20.0, f.y - 14.0), "color": f.color})
			# it follows her with its head until just before it goes: walking past it is no answer
			if f.t < int(s.tell) - 6:
				f.facing = 1 if dx >= 0 else -1
			if f.t >= s.tell and dx * f.facing < -8.0:
				# she slipped past it in those last frames: it wheels round and rakes again, briefly
				f.facing = -f.facing
				f.t = int(s.tell) - 20
				events.append({"type": "rake", "pos": Vector2(f.x + f.facing * 20.0, f.y)})
			elif f.t >= s.tell and dx * f.facing < float(s.get("under", 10.0)) and absf(p.y - f.y) < 34.0:
				# she is under its head, too close for the charge to catch her: it tosses instead (a
				# hound's short rake lets her walk further in while it rakes: it looks further in)
				f.enter("toss_tell")
				f.hit_done = false
				events.append({"type": "glint", "who": f, "pos": Vector2(f.x + f.facing * 58.0, f.y - 42.0)})
			elif f.t >= s.tell:
				f.enter("charge")
				f.run = 0.0
				f.hit_done = false
				events.append({"type": "charge"})
		"charge":
			var nx: float = f.x + f.facing * float(s.charge_speed)
			var stop := false
			var crash := false
			if nx <= f.lo:
				nx = f.lo
				stop = true
				crash = f.lo_hard
			elif nx >= f.hi:
				nx = f.hi
				stop = true
				crash = f.hi_hard
			f.run += absf(nx - f.x)
			f.x = nx
			f.moving = true
			if not f.hit_done:
				# the horns catch whatever stands in front of it, unless it is over its back
				var ahead := (p.x - f.x) * f.facing
				if ahead > 4.0 and ahead < s.front + 8.0 and p.y > f.y - float(s.get("over", 40.0)) and p.y < f.y + 20.0:
					_resolve_strike(f, false, 5.2)
			if f.kind == "gurney":
				_crush_ice(f)
			if f.state != "charge":
				return  # turned aside
			if crash:
				# it found a wall instead of her
				f.enter("stagger")
				events.append({"type": "crash", "pos": Vector2(f.x + f.facing * s.front, f.y - 20.0)})
			elif stop or f.run >= s.charge_dist:
				f.enter("skid")
		"skid":
			if f.t < 12:
				f.x = clampf(f.x + f.facing * (1.6 - f.t * 0.13), f.lo, f.hi)
			if f.t >= s.skid:
				f.enter("approach")
		"toss_tell":
			# its head goes down toward her wherever she steps, until just before the toss
			if f.t < int(s.toss_tell) - 6:
				f.facing = 1 if dx >= 0 else -1
			if f.t >= s.toss_tell:
				f.enter("toss")
				f.hit_done = false
		"toss":
			if not f.hit_done and _in_reach(f, p, s.toss_reach):
				_resolve_strike(f)
			if f.state == "toss" and f.t >= s.toss:
				f.enter("toss_recover")
		"toss_recover":
			if f.t >= s.toss_recover:
				f.enter("approach")
		"stagger":
			if f.t >= s.stagger:
				f.enter("approach")
		"hit":
			if f.t >= s.hit_stun:
				f.enter("approach")


## The rhythm of the swing a foe is about to make: always the plain one in world one.
func _pick_rhythm(f: Foe) -> void:
	f.variant = "single"
	if world >= 2 and f.spec.get("rhythm", false) and f.kind != "sable":
		f.variant = RHYTHM_ORDER[f.swings % RHYTHM_ORDER.size()]
	f.swings += 1
	if f.variant == "double":
		f.second = true
	_pick_answer(f)


## A husk or its like, past Gray Hollow: which answer its next swing asks for. A low or a strong swing
## comes alone and plain (no delay, double or feint), so its sign means only one thing.
func _pick_answer(f: Foe) -> void:
	if not mixes or not MIXES.has(f.kind) or NO_MIX.has(stage) or f.variant != "single":
		return
	var turn: Array = MIXES[f.kind]
	var ans := String(turn[(f.swings - 1) % turn.size()])
	f.spec = f.base.merged({"low": ans == "jump", "strong": ans == "dodge"}, true)
	if ans != "parry":
		f.variant = "single"
		f.second = false


## Which answer this foe's blow asks for.
func answer_of(f: Foe) -> String:
	if f.spec.get("jet", false) or f.spec.get("low", false):
		return "jump"
	return "dodge" if f.spec.get("strong", false) else "parry"


## How long this foe winds up: a strong blow holds a beat longer.
func windup_of(f: Foe, length: int) -> int:
	return length + (STRONG_HOLD if answer_of(f) == "dodge" else 0)


## She answered a blow with her feet: the foe reels as from a parry, the color she wears does what a
## parry in it would (a second blow still owed is still owed), and she is free to follow, her dash back.
func _evaded(f: Foe, how: String, reel := true) -> void:
	var p := iris
	f.hit_done = true
	p.free = EVADE_WINDOW
	p.free_sword = false
	p.riposte_foe = f
	p.dash_ready = true
	p.dodge_cooldown = 0
	p.air_cuts = 0
	events.append({"type": "evade", "how": how, "foe": f.kind, "pos": Vector2(p.x, p.y - 20.0)})
	if reel and int(f.spec.hp) > 0:
		f.enter("stagger")
		if f.kind == "husk":
			f.second = false
		_color_answers(f, (p.x + f.x) * 0.5)


## One frame of a wind-up, in whichever rhythm it has.
func _windup(f: Foe) -> void:
	var s := f.spec
	if s.has("creep") and absf(iris.x - f.x) > float(s.range) * 0.5:
		# it walks in on her as it winds up
		var cx := clampf(f.x + f.facing * float(s.creep), f.lo, f.hi)
		f.moving = absf(cx - f.x) > 0.01
		f.x = cx
	var length := windup_of(f, int(s.windup))
	var cue_at := length - int(s.get("cue", 0))
	match f.variant:
		"delay":
			if f.t == cue_at:
				events.append({"type": "glint", "who": f, "tag": "slow", "color": f.color,
					"pos": Vector2(f.x + f.facing * 6.0, f.y - 10.0)})
			length += DELAY_EXTRA
		"feint":
			if not f.tolled and f.t >= cue_at:
				f.tolled = true
				events.append({"type": "glint", "who": f, "tag": "feint", "color": f.color,
					"pos": Vector2(f.x + f.facing * 6.0, f.y - 10.0)})
			if f.t >= length:
				# nothing lands: it draws back and winds up for real
				f.variant = "single"
				f.t = 0
				f.tolled = false
				events.append({"type": "feint", "who": f, "pos": Vector2(f.x, f.y - 20.0)})
				return
	_toll(f, length)
	if f.t >= length:
		f.enter("strike")
		f.hit_done = false


## A bolt thrower, and the husk that still winds it: three pulls, then the bolt.
func _think_thrower(f: Foe) -> void:
	var s := f.spec
	match f.state:
		"idle":
			if f.t > s.rest and _awake(f) and iris.state != "dead":
				f.enter("wind")
				events.append({"type": "wind", "pos": Vector2(f.x, f.y - 20.0)})
		"wind":
			if f.t >= s.wind:
				f.enter("loose")
				f.count = 1
				_loose_bolt(f)
		"loose":
			# a repeater looses again `volley_gap` frames after the first
			var volley := int(s.get("volley", 1))
			var gap := int(s.get("volley_gap", 0))
			if f.count < volley and f.t >= gap * f.count:
				f.count += 1
				_loose_bolt(f)
			if f.t >= s.loose and f.count >= volley:
				f.enter("settle")
		"settle":
			if f.t >= s.settle:
				f.enter("idle")
		"stagger":
			if f.t >= s.stagger:
				f.enter("idle")


const MOTH_CLOSE := 20.0        # a flaring moth drifts in to this far from her chest
const MOTH_HOLD := 8.0          # a feeding moth stays while the beam is within this of it


## A lens-eye: rest, then a flare that locks its aim on her, then a beam along the locked line, then
## rest. The flare is the cue and is CUE frames long, so the beam's first frame is the blow. It sees her
## from `sight` away and does nothing until it does.
func _think_eye(f: Foe) -> void:
	var s := f.spec
	var at := eye_pos(f)
	var chest := Vector2(iris.x, iris.y - 20.0)
	if f.state == "idle" and f.t > int(s.rest) and iris.state != "dead" and at.distance_to(chest) <= float(s.sight) \
			and not _eye_blocked(at, chest):
		f.locked_dir = _dir_of((chest - at).normalized())
		f.enter("flare")
		events.append({"type": "beam_flare", "pos": at, "dir": f.locked_dir, "foe": f.kind})
	elif f.state == "flare" and f.t >= CUE:
		f.enter("beam")
	if f.state == "beam":
		if f.t >= int(s.beam):
			f.enter("idle")
		else:
			beams_hostile.append({"origin": at, "dir": f.locked_dir, "owner": f.uid, "left": int(s.beam) - f.t})


## Where a lens-eye's lens is (its middle; f.y is its lowest edge).
func eye_pos(f: Foe) -> Vector2:
	return Vector2(f.x, f.y - float(f.spec.tall) * 0.5)


## Whether a wall stands between the lens and where she is.
func _eye_blocked(a: Vector2, b: Vector2) -> bool:
	for r: Rect2 in solids:
		if Light.segment_enters(a, b, r) >= 0.0 and not r.has_point(a):
			return true
	return false


## The nearest point of any puzzle beam within `within` of c (null if none).
func _nearest_beam_point(c: Vector2, within: float) -> Variant:
	var best := within
	var found: Variant = null
	for b: Light.Beam in light.free_beams:
		if b.hostile:
			continue
		for i in b.points.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(c, b.points[i], b.points[i + 1])
			var d := c.distance_to(q)
			if d < best:
				best = d
				found = q
	return found


## Put a flying foe's middle at c (never into the ground, never off the stage).
func _moth_put(f: Foe, c: Vector2) -> void:
	var tall: float = f.spec.tall
	f.x = clampf(c.x, 2.0, width - 2.0)
	f.y = minf(c.y + tall * 0.5, stand_y(f.x))


## A sun-moth. Idle at its place; a puzzle beam within sight draws it, and on the beam it feeds (the
## beam stops there: the light collects the moth into `blockers`); within `near` of her it leaves the
## beam, flares CUE frames before its dive and dives at where she was. A blind one flutters along,
## feeding on nothing.
func _think_moth(f: Foe) -> void:
	var s := f.spec
	var p := iris
	var c := Vector2(f.x, f.y - float(s.tall) * 0.5)
	var chest := Vector2(p.x, p.y - 20.0)
	match f.state:
		"stagger":
			if f.t >= int(s.stagger):
				f.enter("idle")
			return
		"flare":
			f.facing = 1 if chest.x >= c.x else -1
			_toll(f, int(s.windup))
			var to := chest - c
			if to.length() > MOTH_CLOSE:
				_moth_put(f, c + to.normalized() * minf(float(s.speed), to.length() - MOTH_CLOSE))
			if f.t >= int(s.windup):
				f.enter("strike")
				f.hit_done = false
				f.aim = chest
			return
		"strike":
			var to := f.aim - c
			if to.length() > 0.5:
				_moth_put(f, c + to.normalized() * minf(float(s.speed) * 2.5, to.length()))
			c = Vector2(f.x, f.y - float(s.tall) * 0.5)
			if not f.hit_done and f.t >= int(s.lands) and c.distance_to(chest) <= float(s.reach) \
					and not _wall_between(f.x, p.x, minf(f.y, p.y)):
				_resolve_strike(f)
			if f.t >= int(s.active):
				f.enter("recover")
			return
		"recover":
			if f.t >= int(s.recovery):
				f.enter("idle")
			return
	if f.dazzle > 0:
		# blind: it flutters along the way it faces at half speed, and turns at the end of its ground
		f.dazzle -= 1
		var nx: float = f.x + f.facing * float(s.speed) * DAZZLE_SPEED
		if nx <= f.lo or nx >= f.hi:
			f.facing = -f.facing
		else:
			f.x = nx
		if f.dazzle == 0:
			events.append({"type": "dazzle_end", "pos": c, "foe": f.kind})
		if f.state == "feed":
			f.enter("idle")
		return
	if p.state != "dead" and c.distance_to(chest) <= float(s.near) and not _wall_between(f.x, p.x, minf(f.y, p.y)):
		f.enter("flare")
		f.hit_done = false
		f.tolled = false
		return
	var q: Variant = _nearest_beam_point(c, MOTH_HOLD if f.state == "feed" else float(s.sight))
	if q == null:
		if f.state == "feed" or f.state == "seek":
			f.enter("idle")
		# nothing to feed on: back to its place
		var home := Vector2(f.home, f.home_y - float(s.tall) * 0.5)
		var back := home - c
		if back.length() > 0.5:
			_moth_put(f, c + back.normalized() * minf(float(s.speed) * 0.5, back.length()))
		return
	var qv: Vector2 = q
	if f.state == "feed":
		return        # sitting on the beam
	if c.distance_to(qv) <= 2.0:
		f.enter("feed")
		events.append({"type": "moth_feed", "pos": qv})
		return
	if f.state != "seek":
		f.enter("seek")
	var go := qv - c
	_moth_put(f, c + go.normalized() * minf(float(s.speed), go.length()))


# ---------------------------------------------------------------- the Vigil Keeper

# The attacks of each phase, in the order it makes them (a "+" chains two on the same breath). Vigil
# (above 60% health): the slam and the halo, so the first parry teaches the rhythm and no beam appears.
# Noon (to 25%): the beam begins, and the slam is followed by the halo. Dusk (below 25%): the double
# beam, and no waiting between attacks.
const VIGIL_SEQ := [
	["slam", "halo"],
	["slam+halo", "beam"],
	["double", "slam+halo", "beam"],
]
const VIGIL_REST := [60, 44, 0]  # frames it waits between attacks, by phase
const VIGIL_FAST := 0.8          # Dusk: the slam's wind-up and recovery run in this share of their time
const VIGIL_CHEST := 28.0        # the chest lens, above its feet: a beam from it is at her chest, a slide passes under
const VIGIL_CROWN := 56.0        # the crown lens, above its feet: above her head, where a standing beam would miss her
const VIGIL_STEP := 36.0         # how far from its dais it steps toward her between attacks
const HALO_R := 8.0              # the halo is a disc this big, rolling on the floor
const HALO_WALL := 36.0          # the deck's wall stands this far past the Keeper's range, so a whole roll (162 px) fits


## 0 Vigil, 1 Noon, 2 Dusk: by what is left of its health.
func vigil_phase(f: Foe) -> int:
	if f.hp * 4 < int(f.spec.hp):
		return 2
	if f.hp * 5 <= int(f.spec.hp) * 3:
		return 1
	return 0


func vigil_chest(f: Foe) -> Vector2:
	return Vector2(f.x, f.y - VIGIL_CHEST)


func vigil_crown(f: Foe) -> Vector2:
	return Vector2(f.x, f.y - VIGIL_CROWN)


## A length of its slam, which comes 20% faster in Dusk (the glint still comes CUE frames before the blow).
func _vigil_len(f: Foe, key: String) -> int:
	var n := float(f.spec[key])
	return roundi(n * VIGIL_FAST) if vigil_phase(f) == 2 else int(n)


## The shot a beam attack is making: {dir, eta, i}, where eta is how many frames remain until its beam's first
## frame (zero or less once it fires). Empty when it is not in one.
func vigil_shot(f: Foe) -> Dictionary:
	if f.state != "fire":
		return {}
	for i in f.shots.size():
		var sh: Dictionary = f.shots[i]
		var from := int(sh.at) + CUE
		if f.t < from + int(f.spec.beam) and int(sh.dir) >= 0:
			return {"dir": int(sh.dir), "eta": from - f.t, "i": i}
	return {}


func _vigil_step(f: Foe, to: float, speed: float) -> void:
	var d := to - f.x
	if absf(d) > 0.5:
		f.x = clampf(f.x + clampf(d, -speed, speed), f.lo, f.hi)
		f.moving = true


func _think_vigil(f: Foe) -> void:
	var s := f.spec
	var p := iris
	var dx := p.x - f.x
	match f.state:
		"idle":
			if vigil_on and p.state != "dead":
				f.enter("rest")
		"rest":
			# between attacks it steps a few paces toward her
			f.facing = 1 if dx >= 0.0 else -1
			_vigil_step(f, clampf(p.x, f.home - VIGIL_STEP, f.home + VIGIL_STEP), float(s.speed))
			if f.t >= int(VIGIL_REST[vigil_phase(f)]) and p.state != "dead":
				_vigil_begin(f)
		"slam_windup":
			var w := _vigil_len(f, "slam_windup")
			_bearer_turns(f, dx, w)
			if f.t == w + 1 - CUE:
				# the staff's head glints: the slam lands on the first frame after the wind-up, CUE frames from now
				events.append({"type": "glint", "who": f, "pos": Vector2(f.x + f.facing * 30.0, f.y - f.spec.tall - 6.0)})
			if f.t >= w:
				f.enter("slam")
				f.hit_done = false
				events.append({"type": "slam", "pos": Vector2(f.x + f.facing * float(s.slam_reach), f.y)})
		"slam":
			if not f.hit_done and _in_reach(f, p, float(s.slam_reach)):
				_resolve_strike(f)
			if f.state == "slam" and f.t >= int(s.slam):
				f.enter("slam_recover")
		"slam_recover":
			# back toward its dais; its plates stand open for the first `open` frames (see _turned_aside)
			_vigil_step(f, f.home, 0.6)
			if f.t >= _vigil_len(f, "slam_recover"):
				_vigil_next(f)
		"halo_windup":
			var w := int(s.halo_windup)
			_bearer_turns(f, dx, w)
			if f.t == w - CUE:
				# the halo glints in its hand: it is thrown, and (at arm's length) lands, CUE frames from now
				events.append({"type": "glint", "who": f, "pos": Vector2(f.x + f.facing * 20.0, f.y - 44.0)})
			if f.t >= w:
				_throw_halo(f)
				f.enter("halo_recover")
		"halo_recover":
			if f.t >= int(s.halo_recover):
				_vigil_next(f)
		"fire":
			_vigil_fire(f)
		"beam_recover":
			if f.t >= int(s.beam_recover):
				_vigil_next(f)
		"stagger":
			# a clean parry of the slam: its counter lands in this window, and the blow that was to follow is gone
			if f.t >= int(s.stagger):
				f.queue.clear()
				f.enter("rest")
		"reel":
			if f.t >= f.reel_len:
				f.queue.clear()
				f.enter("rest")


## The next attack of its phase begins (a chain's first blow).
func _vigil_begin(f: Foe) -> void:
	var seq: Array = VIGIL_SEQ[vigil_phase(f)]
	var token := String(seq[f.count % seq.size()])
	f.count += 1
	f.queue.clear()
	for part: String in token.split("+"):
		f.queue.append(part)
	_vigil_next(f)


## The next blow of the attack it is in, or rest when there is none.
func _vigil_next(f: Foe) -> void:
	if f.queue.is_empty():
		f.enter("rest")
		return
	var token := String(f.queue.pop_front())
	f.facing = 1 if iris.x >= f.x else -1
	match token:
		"slam":
			f.enter("slam_windup")
		"halo":
			f.enter("halo_windup")
		"beam":
			f.shots = [{"at": 0, "dir": -1}]
			f.enter("fire")
			_vigil_ring(f, 0)
		"double":
			# from the left, and then from the right: each line is locked as its ring begins
			f.shots = [{"at": 0, "dir": 4}, {"at": int(f.spec.gap), "dir": 0}]
			f.enter("fire")
			_vigil_ring(f, 0)


## A shot's ring flares round the chest lens and its line locks (toward her, when it was not fixed).
func _vigil_ring(f: Foe, i: int) -> void:
	var sh: Dictionary = f.shots[i]
	if int(sh.dir) < 0:
		sh.dir = 0 if iris.x >= f.x else 4
	f.locked_dir = int(sh.dir)
	f.facing = 1 if int(sh.dir) == 0 else -1
	events.append({"type": "beam_flare", "pos": vigil_chest(f), "dir": int(sh.dir), "foe": f.kind})


## The ring is CUE frames long, so the beam's first frame is the blow. A shot after the first begins at
## its `at`; the first began as the state was entered.
func _vigil_fire(f: Foe) -> void:
	var s := f.spec
	var last := 0
	for i in f.shots.size():
		var sh: Dictionary = f.shots[i]
		var at := int(sh.at)
		if at > 0 and f.t == at:
			_vigil_ring(f, i)
		var from := at + CUE
		var to := from + int(s.beam)
		if f.t >= from and f.t < to:
			beams_hostile.append({"origin": vigil_chest(f), "dir": int(sh.dir), "owner": "%s_%d" % [f.uid, i], "left": to - f.t})
		last = maxi(last, to)
	if f.state == "fire" and f.t >= last:
		f.enter("beam_recover")


## It reels, and loses `damage`: a halo given back, a beam that has found its crown.
func _reel(f: Foe, frames: int, damage: int, by: String) -> void:
	if f.state == "dead" or f.state == "gone":
		return
	f.enter("reel")
	f.reel_len = frames
	f.queue.clear()
	f.flash = 8
	landed += 1
	events.append({"type": "hit", "heavy": true, "foe": f.kind, "pos": vigil_crown(f)})
	events.append({"type": "vigil_reel", "by": by, "frames": frames, "pos": vigil_crown(f)})
	_damage(f, damage, true, by)


func _throw_halo(f: Foe) -> void:
	halo = {"x": f.x + f.facing * 24.0, "vx": f.facing * float(f.spec.halo_speed), "t": 0, "turned": false}
	events.append({"type": "halo_throw", "pos": Vector2(float(halo.x), f.y - HALO_R)})


## The halo rolls out along the floor, turns round after `halo_out` frames and comes home (twice as long again).
## A parry sends it back at the Keeper, who takes its damage and reels; unturned, it costs her a hit unless
## she jumps it, slides through it or has a parry up.
func _halo_fly() -> void:
	if halo.is_empty() or vigil == null:
		return
	var v := vigil
	var p := iris
	halo.t = int(halo.t) + 1
	if int(halo.t) == int(v.spec.halo_out) and not bool(halo.turned):
		halo.vx = -float(halo.vx)
	halo.x = float(halo.x) + float(halo.vx)
	var broke := float(halo.x) < v.lo - HALO_WALL or float(halo.x) > v.hi + HALO_WALL      # the walls of the deck
	for r: Rect2 in solids:
		if r.has_point(Vector2(float(halo.x), v.y - HALO_R)):
			broke = true
	if broke:
		events.append({"type": "bolt_break", "pos": Vector2(float(halo.x), v.y - HALO_R)})
		halo = {}
		return
	if bool(halo.turned):
		if v.state != "dead" and absf(float(halo.x) - v.x) <= float(v.spec.girth) + HALO_R:
			halo = {}
			_reel(v, int(v.spec.halo_reel), int(v.spec.halo_damage), "halo")
		return
	if int(halo.t) >= 2 * int(v.spec.halo_out):
		halo = {}
		return
	if absf(float(halo.x) - p.x) >= HALO_R + HALF or p.y <= v.y - 2.0 * HALO_R:
		return          # it is not at her, or she is over it
	if p.state == "dead" or p.state == "pickup" or p.state == "end" or p.state == "sob":
		return
	if _dodging() or p.safe > 0:
		return
	var coming := float(halo.vx) * p.facing < 0.0
	if p.state == "parry" and p.t < PARRY.active and coming:
		if not Colors.blow_matches(p.stance, v.color):
			events.append({"type": "block", "pos": Vector2(float(halo.x), p.y - 12.0)})
			_lose_hold()
			p.enter("shove")
			p.vx = signf(float(halo.vx)) * 4.2
			p.vy = -1.4
			p.safe = 20
			return
		halo.turned = true
		halo.vx = signf(v.x - float(halo.x)) * absf(float(halo.vx)) * 1.25
		parries += 1
		events.append({"type": "parry", "foe": "halo", "color": p.stance, "pos": Vector2(float(halo.x), p.y - 12.0)})
		_parried(null)
		p.safe = 8
		_count_parry(null)
		return
	_hurt(1, signf(float(halo.vx)) * 2.6, Vector2(float(halo.x), p.y - 12.0), "halo")


func _loose_bolt(f: Foe) -> void:
	var b := Bolt.new()
	b.x = f.x + f.facing * 28.0
	b.y = f.y - 26.0
	b.vx = f.facing * float(f.spec.bolt_speed)
	b.from_x = b.x
	bolts.append(b)
	events.append({"type": "loose", "pos": Vector2(b.x, b.y)})


func _bolts_fly() -> void:
	var p := iris
	for b: Bolt in bolts:
		b.x += b.vx
		if absf(b.x - b.from_x) > 380.0 or b.x < 0.0 or b.x > width:
			b.live = false
			continue
		for s in solids:
			if s.has_point(Vector2(b.x, b.y)):
				b.live = false
				events.append({"type": "bolt_break", "pos": Vector2(b.x, b.y)})
				break
		if not b.live:
			continue
		if b.turned:
			# a bolt she sent back does to the engine what it was meant to do to her
			for f: Foe in foes:
				if f.kind == "thrower" and f.state != "dead" and absf(b.x - f.x) < 22.0 and absf(b.y - (f.y - 22.0)) < 26.0:
					b.live = false
					f.flash = 8
					landed += 1
					events.append({"type": "hit", "heavy": true, "foe": f.kind, "pos": Vector2(b.x, b.y)})
					f.hp -= int(f.spec.reflect_damage)
					if f.hp <= 0:
						_kill(f)
					else:
						f.enter("stagger")
						if b.bleeds:
							# turned back in red: the engine's winder is left bleeding too
							f.bleed = BLEED_TICKS
							f.bleed_t = 0
					break
		elif absf(b.x - p.x) < 7.0 and b.y < p.y - 2.0:
			if b.y > p.y - height(p):
				_bolt_meets_iris(b)
			elif b.y > p.y - TALL and not b.under and p.state != "dead":
				# she is low: it flies over her
				b.under = true
				events.append({"type": "under", "pos": Vector2(b.x, b.y), "by": "bolt"})
	bolts = bolts.filter(func(b: Bolt) -> bool: return b.live)


func _bolt_meets_iris(b: Bolt) -> void:
	var p := iris
	if p.state == "dead" or p.state == "pickup" or p.state == "end" or p.state == "sob":
		return
	if _dodging() or p.safe > 0:
		return
	if p.state == "parry" and p.t < PARRY.active and b.vx * p.facing < 0.0:
		b.vx = -b.vx * 1.25
		b.turned = true
		b.bleeds = p.stance == "red"
		b.from_x = b.x
		parries += 1
		events.append({"type": "parry", "foe": "bolt", "color": p.stance, "pos": Vector2(b.x, b.y)})
		_parried(null)
		p.safe = 8
		_count_parry(null)
		return
	if p.state == "guard" and b.vx * p.facing < 0.0:
		b.live = false
		_guard_blocks(int(signf(b.vx)), Vector2(b.x, b.y))
		return
	b.live = false
	_hurt(1, signf(b.vx) * 2.6, Vector2(b.x, b.y), "bolt")


## Whether she is in the safe frames of the hop, the slide or the air dash.
func _dodging() -> bool:
	var p := iris
	match p.state:
		"dodge":
			return p.t >= DODGE.safe_from and p.t <= DODGE.safe_to
		"slide":
			return p.t >= int(SLIDE.safe_from) and p.t <= int(SLIDE.safe_to)
		"airdash":
			return p.t >= int(AIRDASH.safe_from) and p.t <= int(AIRDASH.safe_to)
	return false


## A clean parry: she is free, and J or K answers it for FREE_WINDOW frames. In the air it gives her
## dash back.
func _parried(f: Foe) -> void:
	var p := iris
	p.enter("free")
	p.free = FREE_WINDOW
	p.free_sword = false
	p.riposte_foe = f
	p.buf_parry = 0  # a second press made before the blow must not raise a second shield now
	if not p.on_ground and not p.dash_ready:
		p.dash_ready = true
		events.append({"type": "dash_refresh", "pos": Vector2(p.x, p.y), "by": "parry"})


## Through a wind-up of `length` frames the bearer keeps its front to her until the last 6: going
## round behind it while it winds up is no answer. And nobody steps through it at the last moment
## either: while she is right on top of it (within 20 px, which is farther than she can walk in
## the frames that are left) it goes on turning to the end.
func _bearer_turns(f: Foe, dx: float, length: int) -> void:
	if f.t < length - 6 or absf(dx) < 20.0:
		f.facing = 1 if dx >= 0 else -1


## The banner bearer. The pole, levelled like a lance, can be turned aside. The cloth cannot:
## it has to be leapt, or hopped through, or stood clear of.
func _think_bearer(f: Foe) -> void:
	var s := f.spec
	var p := iris
	var dx := p.x - f.x
	match f.state:
		"idle":
			if _awake(f) and p.state != "dead":
				f.enter("approach")
		"approach":
			if not _awake(f) or p.state == "dead":
				f.enter("idle")
				return
			f.facing = 1 if dx >= 0 else -1
			if not f.planted and f.hp * 2 <= int(s.hp):
				# half its strength gone: it drives the pole into the ground and begins again, worse
				f.planted = true
				f.count = 0
				f.enter("plant")
				events.append({"type": "plant", "pos": Vector2(f.x, f.y)})
				return
			if absf(dx) > s.range + 16.0:
				var nx := clampf(f.x + f.facing * s.speed, f.lo, f.hi)
				f.moving = absf(nx - f.x) > 0.01
				f.x = nx
			elif f.t > s.rest and absf(p.y - f.y) < 34.0:
				f.hit_done = false
				# thrust, thrust, sweep; later every thrust is followed by the cloth
				var sweep: bool = f.count % 3 == (1 if f.planted else 2) or absf(dx) > s.thrust_reach
				f.count += 1
				if sweep:
					f.enter("sweep_windup")
					events.append({"type": "unfurl", "pos": Vector2(f.x, f.y - 100.0)})
				else:
					f.second = f.planted
					f.enter("thrust_windup")
		"thrust_windup":
			_bearer_turns(f, dx, int(s.thrust_windup))
			if f.t == int(s.thrust_windup) + 1 - CUE:
				# The pole comes level: the cue. The thrust lands on the first frame after the
				# wind-up, CUE frames from now, as a blade does after its glint.
				events.append({"type": "couch", "pos": Vector2(f.x + f.facing * 60.0, f.y - 44.0)})
			if f.t >= s.thrust_windup:
				f.enter("thrust")
				f.hit_done = false
				f.ducked = false
				events.append({"type": "thrust"})
		"thrust":
			if not f.hit_done and _in_reach(f, p, s.thrust_reach):
				_resolve_strike(f)
			if f.state == "thrust" and f.t >= s.thrust:
				if f.second:
					f.second = false
					f.enter("again")
					events.append({"type": "unfurl", "pos": Vector2(f.x, f.y - 100.0)})
				else:
					f.enter("thrust_recover")
		"thrust_recover":
			if f.t >= s.thrust_recover:
				f.enter("approach")
		"sweep_windup", "again":
			var length := int(s[f.state])
			_bearer_turns(f, dx, length)
			if f.t == length + 2 - CUE:
				# The warning for the blow that cannot be parried: the cloth can first touch her
				# on the second frame of the sweep, CUE frames from now. (It may still turn to
				# keep her in front of it for a few frames after this.)
				events.append({"type": "lash", "pos": Vector2(f.x, f.y), "facing": f.facing, "reach": float(s.sweep_reach)})
			if f.t >= length:
				f.enter("sweep")
				f.hit_done = false
				events.append({"type": "sweep"})
		"sweep":
			if not f.hit_done:
				# the cloth runs out along the ground: a band that passes any one place in a few frames
				var front: float = 10.0 + (s.sweep_reach - 10.0) * clampf((f.t - 2) / 9.0, 0.0, 1.0)
				var ahead := (p.x - f.x) * f.facing
				if f.t >= 2 and ahead >= maxf(10.0, front - 44.0) and ahead <= front and p.y > f.y - 20.0 and p.y < f.y + 20.0:
					_resolve_strike(f, true)
			if f.t >= s.sweep:
				f.enter("sweep_recover")
		"sweep_recover":
			if f.t >= s.sweep_recover:
				f.enter("approach")
		"stagger":
			if f.t >= (int(s.owed) if f.second else int(s.stagger)):
				_owed_blow(f, dx)
		"plant":
			if f.t >= s.plant:
				f.enter("approach")


## A blow reaches her. cloth: it cannot be parried at all.
func _resolve_strike(f: Foe, cloth := false, push := 3.4) -> void:
	var p := iris
	if p.state == "dead" or p.state == "pickup" or p.state == "end" or p.state == "sob":
		return
	if not cloth and f.spec.get("high_thrust", false) and (f.state == "thrust" or f.state == "strike") and height(p) < 20.0:
		# the pole goes over her as she slides; if she stands up while it is still out, it catches her
		if not f.ducked:
			f.ducked = true
			events.append({"type": "under", "pos": Vector2(p.x, p.y - 30.0), "by": "thrust"})
		return
	if _dodging() and p.state == "dodge" and p.t <= LATE_DODGE and frame - p.late_frame > LATE_DODGE_WINDOW:
		_late_dodge(f)
	if _dodging() or p.safe > 0:
		return
	var facing_it := (f.x - p.x) * p.facing >= -8.0  # and whatever she is standing in
	f.hit_done = true
	var shielded := not cloth and answer_of(f) == "parry"
	if shielded and p.state == "guard" and facing_it and f.color == "":
		_guard_blocks(f.facing, Vector2((p.x + f.x) / 2.0, p.y - 24.0), float(f.spec.get("guard_cost", -1.0)))
		return
	if shielded and p.state == "parry" and p.t < PARRY.active and facing_it:
		if not Colors.blow_matches(p.stance, f.color):
			# the wrong color: the shield holds, but she is thrown back and nothing mends
			events.append({"type": "block", "pos": Vector2((p.x + f.x) / 2.0, p.y - 24.0)})
			_lose_hold()
			p.enter("shove")
			p.vx = f.facing * 4.2
			p.vy = -1.4
			p.safe = 20
			return
		# a clean parry: the event says which color she wore for it ("" for the gray she was born with)
		parries += 1
		events.append({"type": "parry", "foe": f.kind, "color": p.stance,
			"pos": Vector2(p.x + p.facing * 12.0, p.y - 24.0)})
		# a parry does not cancel the follow-up of a worn-down keeper or a bearer's thrust: it is
		# still owed, and comes out of the stagger (see _owed_blow)
		f.enter("stagger")
		if f.kind == "husk":
			f.second = false  # a husk's second swing is lost with the parry
		_parried(f)
		p.safe = 12
		_color_answers(f, (p.x + f.x) * 0.5)
		_count_parry(f)
		return
	# Sable's blows only knock her down: nobody loses at training. The second of a pair costs one less.
	_hurt(maxi(0, int(f.spec.damage) - (1 if f.echo else 0)), f.facing * push, Vector2(p.x, p.y - 22.0), f.kind)


## What the color she wears does to a foe whose blow she has just answered, by shield or by foot.
func _color_answers(f: Foe, between: float) -> void:
	var p := iris
	if p.stance == "red" and int(f.spec.hp) > 0:
		# a red parry leaves the attacker bleeding, whatever color its blow was
		# (Sable has no health to lose: nothing done in the yard can hurt them)
		f.bleed = BLEED_TICKS
		f.bleed_t = 0
	if p.stance == "blue" and int(f.spec.hp) > 0:
		# a blue parry holds the attacker in ice, whatever color its blow was
		f.frozen = FREEZE_TICKS
		f.bruise = 0   # a freeze clears a bruise
		events.append({"type": "freeze", "pos": Vector2(f.x, f.y - f.spec.tall * 0.5), "foe": f.kind})
		_freeze_water(between, p.y - 14.0)
	if p.stance == "yellow" and int(f.spec.hp) > 0 and not ["beast", "thrower", "bearer", "gurney"].has(f.kind):
		# a yellow parry blinds the attacker for a while, after its stagger (an eyeless one
		# staggers longer instead, and a boss is not blinded by any parry)
		if f.spec.get("eyeless", false):
			f.stagger_extra = COG_EXTRA_STAGGER
		elif not f.spec.get("boss", false):
			f.dazzle = DAZZLE_FRAMES
			events.append({"type": "dazzle", "pos": Vector2(f.x, f.y - f.spec.tall * 0.5), "foe": f.kind})
	if f.kind == "matron":
		_matron_reel(f, p.stance)
	elif f.kind == "gardener":
		_gardener_reel(f, p.stance)
	elif f.kind == "weeper":
		_weeper_reel(f, p.stance)
	elif f.kind == "hearthwarden":
		_warden_reel(f, p.stance)
	elif f.kind == "chromarch":
		finale.reel(f, p.stance)


## A hop made at the last moment: the blow lands in the first frames of it. It mends part of the
## guard and, for a short while, J lunges at what swung.
func _late_dodge(f: Foe) -> void:
	var p := iris
	p.late_frame = frame
	p.guard_bar = minf(float(GUARD_BAR.max), p.guard_bar + float(GUARD_BAR.late_dodge))
	p.free = LATE_DODGE_WINDOW
	p.free_sword = true
	p.riposte_foe = f
	events.append({"type": "late_dodge", "foe": f.kind, "pos": Vector2(p.x, p.y - 24.0), "bar": p.guard_bar / float(GUARD_BAR.max)})


## The guard takes an ordinary blow: a small shove away from it, a moment of safety, no counter.
func _guard_blocks(from_dir: int, at: Vector2, cost := -1.0) -> void:
	var p := iris
	p.guard_push = from_dir * float(GUARD.shove)
	p.safe = int(GUARD.safe)
	p.guard_idle = 0
	p.guard_bar -= float(GUARD_BAR.cost) if cost < 0.0 else cost
	if p.guard_bar <= 0.0:
		# worn through: the blow is turned, but she is thrown open and has nothing up for a while
		p.guard_bar = float(GUARD_BAR.max) * float(GUARD_BAR.after)
		events.append({"type": "guard_break", "pos": at})
		_lose_hold()
		p.enter("shove")
		p.broken = true
		p.vx = from_dir * 3.0
		p.vy = -1.0
		p.safe = 0
		return
	events.append({"type": "guard_block", "pos": at, "bar": p.guard_bar / float(GUARD_BAR.max)})


## A blow, or a block in the wrong color, ends whatever held her up and the answer to a parry.
func _lose_hold() -> void:
	var p := iris
	p.hang = 0
	p.drive = false
	p.aloft = false
	p.carry = 0.0
	p.free = 0
	p.riposte_foe = null
	p.target = null


## by: what struck her, a foe's kind or "bolt".
func _hurt(damage: int, push: float, at: Vector2, by: String) -> void:
	var p := iris
	taken += 1
	tert.hurt()
	events.append({"type": "hurt", "pos": at, "by": by})
	led = false  # a blow ends a lead; if she is still near enough when she is up, it begins again
	_end_shine(false)
	_lose_hold()
	p.weapon = "sword"
	p.enter("hurt")
	p.vx = push
	p.vy = -2.6
	p.cling = 0
	p.kick = 0
	p.safe = SAFE_AFTER_HURT
	if damage > 0:
		p.hp -= damage
		if p.hp <= 0:
			p.hp = 0
			p.safe = 0
			p.enter("dead")
			events.append({"type": "death"})


## Five hits, and a sixth once every secret is found and the bell is back in its tower (secrets.gd). Hollow mode has its own.
func max_hp() -> int:
	if hollow:
		return HOLLOW_HP
	return MAX_HP + (1 if secrets != null and secrets.whole() else 0)


## Hollow mode on or off. Her health is kept as it is, but never above what the mode allows.
func set_hollow(on: bool) -> void:
	hollow = on
	iris.hp = mini(iris.hp, max_hp())
	heal_count = 0


func _count_parry(f: Foe) -> void:
	heal_count += 1
	if heal_count >= PARRIES_TO_HEAL:
		heal_count = 0
		if not hollow and iris.hp < max_hp():
			iris.hp += 1
			events.append({"type": "heal"})
	if f != null and f.kind == "sable" and training == "on":
		training_parries += 1
		if training_parries >= TRAINING_PARRIES:
			# she is at her best. This is when it comes.
			training = "quiet"
			training_t = 0


func _to_lantern() -> void:
	var p := iris
	if flame != null:
		for r: Dictionary in hearth_rooms:
			if p.x >= float(r.at) - 6.0 and p.x < float(r.past):
				_mend_room(r)   # the room she fell in is as it began
	_end_shine(false)
	turned_beams.clear()
	answered.clear()
	p.x = float(lanterns[lit]) + 14.0
	p.y = lantern_y[lit]
	p.vx = 0.0
	p.vy = 0.0
	p.on_ground = true
	p.jumps = 2
	p.cling = 0
	p.kick = 0
	p.weapon = "sword"
	p.safe = 60
	p.momentum = 0.0
	p.carry = 0.0
	p.hang = 0
	p.air_cuts = 0
	p.aloft = false
	p.riposte_foe = null
	p.target = null
	p.drive = false
	p.vault_top = 0.0
	p.pogoed.clear()
	p.dash_ready = true
	p.free = 0
	# nothing she was in the middle of comes back with her: no hook still hauling, no cut waiting, no guard still spent
	tow = 0
	p.guard_bar = float(GUARD_BAR.max)
	p.guard_push = 0.0
	p.queued = false
	p.queued_axe = false
	p.queued_end = false
	p.link = 0
	p.chain = 0
	p.buf_jump = 0
	p.buf_parry = 0
	p.buf_dodge = 0
	p.buf_light = 0
	p.buf_heavy = 0
	led = false
	p.enter("free")
	if stage == "blue":
		# out of the water at the jetty, or the lantern: the ice is gone, and from the jetty the
		# boat comes back for her
		_melt_ice()
		if lit == 0 and not boat.is_empty():
			boat.x = boat.from
			boat.on = false
			boat.moved = 0.0
		_set_platforms()


## Back to the last lantern she lit, whole again, with nothing lost: the parries she has counted
## toward her next mend are kept too.
func _respawn() -> void:
	echoes.clear()
	trails.clear()
	if flame != null:
		flame.reset()  # a room that is not solved is as it was; what is latched stays lit
		drops_due.clear()
		drop_fired.clear()
		_sync_hearth(hearth.reset())
	# the wave she fell in comes again from its start; those of it still standing are gone
	for f: Foe in wave_live:
		f.enter("gone")
	wave_live.clear()
	secrets.wake_foes()
	if field_on and not waves_done:
		wave_queue = (waves[wave_i] as Array).duplicate()
	field_on = false
	wave_rest = 0
	_to_lantern()
	iris.hp = max_hp()
	bolts.clear()
	tow = 0
	for f: Foe in foes:
		if f.state == "dead" or f.state == "gone":
			continue
		f.x = f.home
		f.y = _rest_y(f)  # one thrown up stands on its floor again; a dropper is back on its rope
		f.vy = 0.0
		f.drift = 0
		f.awake = f.keep_awake
		f.fed_cut = false
		f.fed_seen = []
		f.second = false
		f.echo = false
		f.bleed = 0
		f.frozen = 0
		f.dazzle = 0
		f.stagger_extra = 0
		f.enter("hang" if f.kind == "dropper" else f.rest_state)
		if f.kind == "gurney" and not arena.is_empty() and f.home >= float(arena[0]) - 40.0:
			f.enter("gone")   # the one she pushed in goes with the fight
		f.poison = 0
		if f.kind == "gardener":
			f.hp = int(f.base.hp)
			f.count = 0
			f.stitch = false
			f.spec = f.base.merged(f.base.blows[0], true)
			hazards.clear()
		if f.kind == "matron":
			f.hp = int(f.base.hp)
			f.count = 0
			f.stitch = false
			f.spec = f.base.merged(f.base.blows[0], true)
			hazards.clear()
			dark = false
			gurney_due = false
		if f.kind == "weeper":
			f.hp = int(f.base.hp)
			f.count = 0
			f.spec = f.base.merged(f.base.blows[0], true)
			tide_waves.clear()
			tears.clear()
			_flood(false)
		if f.kind == "chromarch":
			finale.reset(f)
		if f.kind == "hearthwarden" and not warden_done:
			f.hp = int(f.base.hp)
			f.count = 0
			f.phase_seen = 0
			f.gutters = 0
			f.stitch = false
			f.spec = f.base.merged(f.base.blows[0], true)
			f.color = String(f.spec.color)
		if f.kind == "keeper" or f.kind == "bearer" or f.kind == "cog" or f.kind == "vigil" or f.spec.get("arena_boss", false):
			f.hp = int(f.spec.hp)
			f.planted = false
			f.count = 0
			f.queue.clear()
			f.shots.clear()
	court_on = false
	front_on = false
	vigil_on = false
	warden_on = false
	halo = {}
	locked = Vector2(-1, -1)
	vines.clear()   # a vine she grew is gone with the fall: the cliff is as she found it
	if light != null:
		light.reset_small()   # the small sockets go dark and the mirrors go back; a main lamp stays lit
		machines.reset()
	if veins != null:
		veins.respawn()
	if stage == "gray" and village != "over":
		_mate_place(mini(lit, 1))  # Sable comes back to her lantern with her
	if quiet != null:
		quiet.settle()
	events.append({"type": "respawn"})


## from_x: where she was when this frame began.
func _story_common(from_x: float) -> void:
	var p := iris
	# A lantern lights on the frame she passes it going right, at whatever height: left of it a
	# frame ago, at or past it now. So the one she comes back to is always the last one she passed.
	for i in lanterns.size():
		var lx := float(lanterns[i])
		if i > lit and from_x < lx and p.x >= lx:
			lit = i
			events.append({"type": "lantern", "index": i})
	# a pit: one hit, and back to the lantern
	if p.y > ground + 70.0 and p.state != "dead":
		_fell()
	elif stage == "blue" and p.state != "dead" and p.on_ground:
		# under deep water and standing on something: the bed, or a slab the water rose over
		var w := water_at(p.x)
		if not w.is_empty() and w.deep and p.y > float(w.top) + 0.5:
			events.append({"type": "drowned", "pos": Vector2(p.x, float(w.top))})
			_fell()


func _fell() -> void:
	var p := iris
	p.hp -= PIT_COST
	events.append({"type": "fell"})
	if p.hp <= 0:
		_respawn()
	else:
		_to_lantern()


## What she can be doing when the red flash comes and still throw up her shield at it: anything but
## an axe swing, a vault, the shield itself or being down.
const FLASH_FROM := ["free", "light", "rising", "riposte", "slide_cut", "dash_cut", "slide", "airdash",
	"plunge", "plunge_end", "plunge_land"]


# ---------------------------------------------------------------- Sable in the village
# Nothing in the village is written: Sable shows each thing by doing it first. He runs the roofs
# ahead of Iris (jump, double jump, the wall), stops past each hard spot and looks back until Iris
# has made it too, and sits on the bell tower until Iris sits beside him. Down in the field he
# fights the husks beside her: he turns every blow aside with the haft and cuts with the axe, but
# leaves the last of each husk for Iris to finish. Then they walk on to the yard, where the
# training begins and the rules above take him over. Nothing he does can hurt Iris, and nothing
# can hurt him.

## Where Sable sits on the bell tower, and where Iris sits beside him.
func mate_seat() -> float:
	return float(level(stage).race.seat[0])


func seat_x() -> float:
	return float(level(stage).race.seat[1])


func _tower_top() -> float:
	return floor_at(mate_seat(), -INF)


## Sable with her where the village begins (n = 0), or beside her at the field's lantern (n = 1).
func _mate_place(n: int) -> void:
	mate = Mate.new()
	husk_aim.clear()
	sable.y = ground
	sable.awake = false
	sable.enter("v_stand")
	if n == 0:
		village = "race"
		sable.x = float(level(stage).race.start)
		sable.facing = -1  # looking at her, until she sets off
	else:
		village = "field"
		mate.stop = 99
		sable.x = iris.x + MATE_AHEAD
		sable.facing = 1


## Whether this is Sable while he is still Iris's companion: no blade of Iris's touches him then.
func _beside_her(f: Foe) -> bool:
	return f.kind == "sable" and village != "over" and training == "before"


## Whether Iris's blades go through him: while he is her companion, and while he stops her at
## the yard before the training.
func _untouchable(f: Foe) -> bool:
	return _beside_her(f) or (f.kind == "sable" and (training == "intro" or f.state == "intro_wait"))


## The village's turns: the seat beside her on the tower, the field cleared, the yard reached.
func _village() -> void:
	if village == "over":
		return
	var p := iris
	if training != "before":
		# she has stepped into the yard: from here on Sable is her teacher
		village = "over"
		husk_aim.clear()
		if sable.state.begins_with("v_"):
			sable.y = ground
			sable.x = clampf(sable.x, sable.lo, sable.hi)
			if training == "intro":
				sable.enter("intro_come")
			else:
				sable.enter("idle")
		return
	match village:
		"race":
			if sable.state == "v_sit" and not led and p.state == "free" and p.on_ground \
					and absf(p.y - sable.y) < 1.0 and absf(p.x - seat_x()) < SEAT_NEAR:
				_begin_lead(seat_x())
				lead_to = "seat"
			elif p.x > mate_seat() + 140.0:
				village = "field"  # she has gone on without sitting: Sable gets up and comes after her
		"field":
			var left := false
			for f: Foe in foes:
				if f.kind == "husk" and f.state != "dead" and f.x < float(level(stage).yard[0]):
					left = true
			if not left:
				village = "yard"


func _think_mate(f: Foe) -> void:
	var m := mate
	m.want = 0
	m.goal = INF
	# what he is in the middle of runs its course
	match f.state:
		"v_sit":
			if village != "race" and village != "sit":
				f.enter("v_rise")
			_mate_body(f)
			return
		"v_rise":
			if f.t < SIT_RISE:
				_mate_body(f)
				return
			f.enter("v_stand")
		"v_guard":
			if f.t < MATE_GUARD:
				_mate_body(f)
				return
			f.enter("v_stand")
		"v_draw", "v_sling":
			if f.t < MATE_DRAW:
				_mate_body(f)
				return
			mate.armed = f.state == "v_draw"
			f.enter("v_stand")
		"v_windup":
			if f.t >= int(MATE_SWING.windup):
				f.enter("v_strike")
			_mate_body(f)
			return
		"v_strike":
			if f.t == 1:
				_mate_strikes(f)
			if f.t >= int(MATE_SWING.active):
				f.enter("v_recover")
			_mate_body(f)
			return
		"v_recover":
			if f.t < int(MATE_SWING.recovery):
				_mate_body(f)
				return
			f.enter("v_stand")
	if village == "race" or village == "sit":
		_mate_race(f)
	else:
		_mate_field(f)
	_mate_body(f)


## On the roofs: to the next stop past a hard spot, then a look back until Iris is there too; at
## the end, the seat on the tower.
func _mate_race(f: Foe) -> void:
	var m := mate
	var stops: Array = level(stage).race.stops
	if m.stop < 0:
		f.facing = 1 if iris.x >= f.x else -1
		if absf(iris.x - (float(lanterns[0]) + 14.0)) > 4.0 or iris.y < ground - 1.0:
			m.stop = 0  # she has set off: Sable goes first
		return
	var to_x := mate_seat()
	var to_y := _tower_top()
	if m.stop < stops.size():
		to_x = float(stops[m.stop][0])
		to_y = float(stops[m.stop][1])
	if not (m.on_ground and absf(f.x - to_x) <= 0.5 and absf(f.y - to_y) < 1.0):
		_mate_go(f, 1 if to_x > f.x else -1, to_x)
		return
	if m.stop >= stops.size():
		f.facing = 1  # toward the moon
		if village == "race":
			f.enter("v_sit")
		return
	# past the hard spot: he turns and watches until Iris has made it too
	f.facing = 1 if iris.x >= f.x else -1
	if iris.x >= to_x - MATE_NEAR and iris.y <= to_y + 2.0:
		m.stop += 1


## In the field, and on the way to the yard: a little ahead of Iris, into any husk that is awake.
func _mate_field(f: Foe) -> void:
	var m := mate
	var yard: Array = level(stage).yard
	var h := _mate_husk(f)
	var goal := maxf(iris.x + MATE_AHEAD, float(lanterns[1]) - 30.0)
	if village == "yard":
		goal = sable.home if iris.x > float(yard[0]) - 80.0 else minf(goal, sable.home)
	if village == "yard" and m.armed and m.on_ground:
		f.enter("v_sling")  # the field is clear: the axe goes back on his back
		return
	if h != null and m.on_ground and not m.armed and absf(h.x - f.x) < 110.0:
		f.facing = 1 if h.x >= f.x else -1
		f.enter("v_draw")  # a husk awake ahead: off his back comes the axe
		return
	if h != null and m.armed:
		var side := 1.0 if h.x >= f.x else -1.0
		if m.on_ground and husk_aim.has(h) and h.state == "windup" and int(h.spec.windup) - h.t <= 6:
			# a blow coming at him: up goes the haft, on the beat of the glint, as Iris will learn it
			f.facing = int(side)
			f.enter("v_guard")
			return
		# Iris at it already: Sable fights it from the far side, so the two of them have it between them
		var iris_side := 1.0 if iris.x >= h.x else -1.0
		var iris_at_it := absf(iris.x - h.x) < 60.0
		var from := -iris_side if iris_at_it else -side
		if m.on_ground and h.hp > MATE_FLOOR and absf(h.x - f.x) <= MATE_REACH and absf(h.y - f.y) < 20.0 \
				and (not iris_at_it or -side == from) and (h.state == "stagger" or h.state == "hit" or h.state == "recover"):
			# it reels, flinches or draws back from its blow: in goes the axe
			f.facing = int(side)
			f.enter("v_windup")
			return
		if h.hp <= MATE_FLOOR:
			# the rest of this one is Iris's: Sable stands off, at her back or well clear beyond it
			if from == iris_side:
				goal = iris.x + iris_side * 22.0
			else:
				goal = h.x + from * maxf(60.0, absf(iris.x - h.x) + 24.0)
		else:
			goal = h.x + from * (MATE_REACH - 8.0)
	elif h == null:
		for g: Foe in foes:
			if g.kind == "husk" and g.state != "dead" and g.x > f.x - 10.0 and g.x < float(yard[0]):
				goal = minf(goal, g.x - 70.0)  # never on ahead into one that has not woken
	# never back up onto the houses: the field is his ground now (Iris may still be up there)
	goal = maxf(goal, float(lanterns[1]) - 40.0)
	if absf(goal - f.x) > 6.0 or not m.on_ground:
		_mate_go(f, 1 if goal > f.x else -1, goal)
	elif h != null:
		f.facing = 1 if h.x >= f.x else -1
	else:
		f.facing = -1 if iris.x < f.x - 60.0 else 1  # waiting for her, or looking the way they go


## The field husk Sable fights: the nearest one awake, the one going for him first.
func _mate_husk(f: Foe) -> Foe:
	var best: Foe = null
	var near := 150.0
	for g: Foe in foes:
		if g.kind != "husk" or g.state == "dead" or not g.awake or g.x >= float(level(stage).yard[0]):
			continue
		var d := absf(g.x - f.x) - (100.0 if husk_aim.has(g) else 0.0)
		if d < near:
			near = d
			best = g
	return best


## His axe comes down: whatever husk is in front of it loses MATE_AXE, but never its last MATE_FLOOR.
func _mate_strikes(f: Foe) -> void:
	events.append({"type": "mate_swing", "pos": Vector2(f.x + f.facing * 20.0, f.y - 26.0)})
	for g: Foe in foes:
		if g.kind != "husk" or g.state == "dead" or absf(g.y - f.y) >= 20.0:
			continue
		var ahead := (g.x - f.x) * f.facing
		if ahead <= -8.0 or ahead >= MATE_REACH + 6.0:
			continue
		g.hp = maxi(mini(g.hp, MATE_FLOOR), g.hp - MATE_AXE)
		g.flash = 8
		g.awake = true
		if g.poise == 0 and (g.state == "approach" or g.state == "idle"):
			g.enter("hit")
			g.poise = int(g.spec.poise)
			g.x = clampf(g.x + f.facing * 5.0, g.lo, g.hi)
		events.append({"type": "mate_hit", "pos": Vector2(clampf(f.x + f.facing * 26.0, g.x - 30.0, g.x + 30.0), g.y - g.spec.tall * 0.55)})
		return


## Whether a field husk is going for Sable rather than Iris: whichever of them is nearer when it
## comes on. Once its arm is back it keeps to the one it chose.
func _goes_for_sable(f: Foe) -> bool:
	if village != "field":
		husk_aim.erase(f)
		return false
	if f.state == "idle" or f.state == "approach":
		var to_her := absf(sable.x - f.x)
		var to_iris := absf(iris.x - f.x)
		if (to_her < to_iris - 4.0 or iris.state == "dead") and absf(sable.y - f.y) < 34.0 and to_her < float(f.spec.sight):
			husk_aim[f] = true
		elif to_iris < to_her - 4.0:
			husk_aim.erase(f)
	return husk_aim.has(f)


## A husk going for Sable: the same walk, wind-up and glint as at Iris, but its blow never gets
## past his haft. It reels from it as from Iris's parry.
func _husk_at_sable(f: Foe) -> void:
	var s := f.spec
	var dx := sable.x - f.x
	match f.state:
		"idle":
			if _awake(f):
				f.enter("approach")
		"approach":
			f.facing = 1 if dx >= 0 else -1
			if absf(dx) > s.range:
				var nx := clampf(f.x + f.facing * s.speed, f.lo, f.hi)
				f.moving = absf(nx - f.x) > 0.01
				f.x = nx
			elif f.t > s.rest and absf(sable.y - f.y) < 34.0:
				f.enter("windup")
				f.hit_done = false
				f.tolled = false
				f.echo = false
				f.second = false
		"strike":
			if not f.hit_done and f.t >= int(s.lands) and absf(dx) < float(s.reach) and dx * f.facing > -8.0 and absf(sable.y - f.y) < 34.0:
				f.hit_done = true
				f.enter("stagger")
				if sable.state != "v_guard":
					sable.enter("v_guard")
					sable.t = 4  # (he was busy: the haft comes up now)
				sable.facing = -f.facing
				events.append({"type": "mate_parry", "pos": Vector2((f.x + sable.x) * 0.5, f.y - 24.0)})
				return
			if f.t >= s.active:
				f.enter("recover")


## Go one way, over whatever is in it, as Iris would: jump at a wall, leap from a roof's edge,
## take the second jump when a wall stops him in the air, kick up a wall he has caught.
func _mate_go(f: Foe, dir: int, goal: float) -> void:
	var m := mate
	m.want = dir
	m.goal = goal
	var jump := false
	if m.cling != 0:
		jump = f.state == "v_cling" and f.t >= 6  # a moment on the wall, so it is seen
	elif m.on_ground:
		if m.wall == dir:
			jump = true
		elif f.y < ground - 1.0 and absf(goal - f.x) > 8.0 and floor_at(f.x + dir * 6.0, f.y) > f.y + 4.0:
			jump = true
	elif m.wall == dir and m.jumps > 0 and m.kick == 0:
		jump = true
	if jump:
		_mate_jump(f)


func _mate_jump(f: Foe) -> void:
	var m := mate
	if m.cling != 0:
		m.vy = WALL_JUMP_VEL
		m.vx = -m.cling * WALL_KICK
		f.facing = -m.cling
		m.kick = KICK_FRAMES
		m.jumps = 1
		m.cling = 0
		events.append({"type": "mate_jump", "wall": true, "air": true, "pos": Vector2(f.x, f.y)})
	elif m.jumps > 0:
		events.append({"type": "mate_jump", "wall": false, "air": not m.on_ground, "pos": Vector2(f.x, f.y)})
		m.vy = JUMP_VEL if m.on_ground else DOUBLE_JUMP_VEL
		m.jumps -= 1
		m.on_ground = false
		m.kick = 0


## One frame of his body: Iris's own run, fall, walls, floors and cling.
func _mate_body(f: Foe) -> void:
	var m := mate
	if m.kick > 0:
		m.kick -= 1
	var acting := f.state in ["v_sit", "v_rise", "v_guard", "v_windup", "v_strike", "v_recover", "v_draw", "v_sling"]
	if acting:
		m.want = 0
		if m.on_ground:
			m.vx = 0.0
	elif m.kick == 0:
		m.vx = m.want * MATE_RUN
		if m.on_ground and m.goal < INF and absf(m.goal - f.x) < MATE_RUN and signf(m.goal - f.x) == float(m.want):
			m.vx = m.goal - f.x  # arrive on the spot, not past it
		if m.want != 0:
			f.facing = m.want
	var before := f.y
	m.vy = minf(m.vy + GRAVITY, MAX_FALL)
	var nx := f.x + m.vx
	m.wall = 0
	for s in solids:
		if f.y > s.position.y + 0.01 and f.y - TALL < s.end.y and nx + HALF > s.position.x and nx - HALF < s.end.x:
			if f.x < s.position.x + s.size.x * 0.5:
				nx = s.position.x - HALF
				m.wall = 1
			else:
				nx = s.end.x + HALF
				m.wall = -1
	nx = clampf(nx, HALF + 2.0, width - HALF - 2.0)
	if absf(nx - (f.x + m.vx)) > 0.01:
		m.vx = 0.0
	f.x = nx
	m.cling = 0
	if not acting and not m.on_ground and m.wall != 0 and m.want == m.wall and m.vy > 0.0 and m.kick == 0:
		m.cling = m.wall
		m.vy = minf(m.vy, CLING_SLIDE)
		f.facing = m.wall
		m.jumps = maxi(m.jumps, 1)
	f.y += m.vy
	var floor_y := floor_at(f.x, before)
	if f.y >= floor_y:
		f.y = floor_y
		m.vy = 0.0
		if not m.on_ground:
			events.append({"type": "mate_land", "pos": Vector2(f.x, f.y)})
		m.on_ground = true
		m.jumps = 2
		m.cling = 0
	else:
		m.on_ground = false
	f.moving = m.on_ground and absf(m.vx) > 0.3
	if not acting:
		var now := "v_cling" if m.cling != 0 else ("v_air" if not m.on_ground else ("v_run" if f.moving else "v_stand"))
		if f.state != now:
			f.enter(now)


## The start of the training. He comes to stand in front of her and holds his arm out across her
## way: she cannot pass it. Then he steps back, and draws the axe off his back. Then the music.
func _intro() -> void:
	var f := sable
	var p := iris
	var lv := level(stage)
	var toward := 1 if p.x >= f.x else -1  # from him to her
	match f.state:
		"intro_come":
			if mate.armed:
				f.enter("intro_sling")  # he was fighting when she ran on: the axe goes on his back first
				return
			# to a step in front of her, on the yard's side of her (or, with no room there, the other), facing her
			var to := p.x + float(INTRO.stand)
			if to > f.hi:
				to = p.x - float(INTRO.stand)
			to = clampf(to, f.lo, f.hi)
			var dx := to - f.x
			f.moving = absf(dx) > 0.3
			f.x += clampf(dx, -MATE_RUN, MATE_RUN)
			f.facing = 1 if p.x >= f.x else -1
			if absf(dx) <= MATE_RUN and p.on_ground and p.state == "free":
				f.moving = false
				f.enter("intro_block")
		"intro_sling":
			if f.t >= MATE_DRAW:
				mate.armed = false
				f.enter("intro_come")
		"intro_block":
			f.facing = toward
			if f.t >= int(INTRO.block):
				f.enter("intro_back")
		"intro_back":
			# a step back from her, still facing her
			f.facing = toward
			f.x = clampf(f.x - toward * 1.0, f.lo, f.hi)
			f.moving = true
			if f.t >= int(INTRO.back):
				f.moving = false
				f.enter("intro_draw")
		"intro_draw":
			f.facing = toward
			if f.t >= int(INTRO.draw):
				training = "on"
				f.enter("idle")
				locked = Vector2(lv.yard[0] + 8.0, lv.yard[1] - 8.0)
				events.append({"type": "music"})
				return
		_:
			f.enter("intro_come")
	# Once he has stopped her, and until the training begins, she cannot get past him: not past his
	# arm, nor past him as he steps back and draws.
	var lo := float(lv.yard[0]) + 8.0
	var hi := float(lv.yard[1]) - 8.0
	if f.state != "intro_come":
		var keep := f.x + toward * (float(INTRO.stand) - 8.0)
		if toward < 0:
			hi = clampf(maxf(keep, p.x), lo, hi)
		else:
			lo = clampf(minf(keep, p.x), lo, hi)
	locked = Vector2(lo, hi)


func _story_gray() -> void:
	var p := iris
	var lv := level(stage)
	# Sable's yard
	if training == "before" and p.x > lv.yard[0] + 26.0 and p.x < lv.yard[1] and p.on_ground:
		# Sable stops her with his arm before anything begins (see _intro)
		training = "intro"
		locked = Vector2(lv.yard[0] + 8.0, lv.yard[1] - 8.0)
		sable.enter("intro_come")
	if training == "intro":
		_intro()
	if training == "quiet":
		training_t += 1
		if training_t == QUIET_AFTER:
			events.append({"type": "silence"})
		if training_t >= FLASH_AFTER:
			# no boss, no warning, nothing to block
			training = "over"
			axe_x = sable.x
			axe_dir = 1 if axe_x >= p.x else -1  # it falls with its head pointing away from her
			var haft := axe_x - axe_dir * AXE_STAND
			if haft < lv.yard[0] + 8.0 or haft > lv.yard[1] - 8.0:
				# ... unless that leaves no room at its haft end before the yard's wall, where she kneels
				axe_dir = -axe_dir
			axe_wait = 100
			sable.enter("gone")
			events.append({"type": "redflash", "pos": Vector2(sable.x, sable.y - 28.0), "facing": sable.facing})
			# she tries to parry it anyway. There is nothing there to turn aside.
			if FLASH_FROM.has(p.state):
				if absf(sable.x - p.x) > 1.0:
					p.facing = 1 if sable.x > p.x else -1
				p.hang = 0
				p.aloft = false
				p.weapon = "sword"
				p.enter("parry")
	# Her shield has met nothing. As soon as she can, she goes down on her knees where she stands,
	# facing where Sable was, and weeps (see SOB).
	if training == "over" and axe_x >= 0.0 and not wept and p.state == "free" and p.on_ground:
		wept = true
		led = false
		p.vx = 0.0
		if absf(sable.x - p.x) > 1.0:
			p.facing = 1 if sable.x > p.x else -1
		p.enter("sob")
		events.append({"type": "sob"})
	# The axe is the only thing she takes from the village. Once the quiet has passed she has only
	# to be near it, moving or not: she is walked to the right side of it, turned and knelt.
	if axe_wait > 0:
		axe_wait -= 1
	if axe_x >= 0.0 and axe_wait == 0 and not led and p.state == "free" and p.on_ground and absf(p.x - axe_x) < AXE_NEAR:
		_begin_lead(axe_spot())
	# the broken court
	if not court_on and keeper.state == "idle" and p.x > lv.arena[0] + 34.0 and p.on_ground and p.state != "dead":
		court_on = true
		locked = Vector2(lv.arena[0] + 8.0, lv.arena[1] - 8.0)
		events.append({"type": "court"})
	# the first drop of red
	if spark_live and not done and p.on_ground and absf(p.x - spark_x) < 7.0 and p.state == "free":
		done = true
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "spark"})
	_village()  # Sable with her, until the yard


func _story_red() -> void:
	var p := iris
	var lv := level(stage)
	# the beast keeper: one look, then a lesson with no words in it
	for h: Dictionary in herd:
		h.t += 1
		h.facing = 1 if p.x >= h.x else -1
		match h.state:
			"rest":
				if not h.shown and absf(p.x - h.x) < 110.0:
					h.state = "look"
					h.t = 0
			"look":
				if h.t >= 30 and absf(p.x - h.x) < 78.0:
					h.state = "show"
					h.shown = true
					h.t = 0
					events.append({"type": "herd_show", "pos": Vector2(h.x, h.y - 60.0)})
				elif h.t >= 60 and absf(p.x - h.x) >= 110.0:
					h.state = "rest"
			"show":
				if h.t >= 150:
					h.state = "rest"
					h.t = 0
	# the field: in it, she is held there until the last wave is down
	if field.x >= 0.0 and not waves_done:
		if not field_on and p.x > field.x + 40.0 and p.x < field.y and p.on_ground and p.state != "dead":
			field_on = true
			locked = Vector2(field.x + 8.0, field.y - 8.0)
			if wave_queue.is_empty() and wave_live.is_empty() and wave_rest == 0:
				_start_wave()
			events.append({"type": "field", "pos": Vector2(p.x, p.y - 60.0)})
		if field_on:
			_run_waves()
	# the front
	if not front_on and bearer.state == "idle" and p.x > lv.arena[0] + 34.0 and p.on_ground and p.state != "dead":
		front_on = true
		locked = Vector2(lv.arena[0] + 8.0, lv.arena[1] - 8.0)
		events.append({"type": "front"})
	# The bearer is down and the banner still stands. Nothing more happens until she goes to it.
	# Near the pole she is walked to its far side, clear of the body, turned to face it and knelt,
	# as she was for the axe.
	if absorb_t >= 0 and not has_red:
		absorb_t += 1
	if bearer.state == "dead" and bearer.t > 60 and not has_red and not led and p.state == "free" and p.on_ground \
			and absf(p.y - bearer.y) < 2.0 and absf(p.x - pole_x()) < POLE_NEAR:
		_begin_lead(banner_spot())
	# the way on: red, and the last beast, the one that woke when the red came back, down
	if has_red and (last_beast_down() or quiet != null) and not done and p.x >= exit_x and p.on_ground and p.state == "free":
		done = true
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "exit"})


## Every beast that woke with the red is dead (there is one). Until then the way out stays shut.
func last_beast_down() -> bool:
	# the last of them is the one at the foot, by the way out (the Drop's hound wakes with the red too)
	var last: Foe = null
	for f: Foe in foes:
		if f.kind == "beast" and f.wakes == "red" and (last == null or f.home > last.home):
			last = f
	return last == null or last.state == "dead"


## The blue world's story, a frame at a time: the end of the Weeping Keeper (it does not fall: the veil slips, the arena's
## water drains, and she is walked to the altar and kneels), the blue crossing to her eye, the whole cathedral draining,
## and the ferryman at the dock, who rows her out. The stage ends at the dock, and only with the blue taken.
func _story_blue() -> void:
	var p := iris
	if done:
		return
	if weeper_done:
		ending_t += 1
		if ending_t == WEEPER_DRAIN:
			_flood(false)
			events.append({"type": "arena_drain", "pos": Vector2((float(arena[0]) + float(arena[1])) * 0.5, ground)})
		if ending_t > WEEPER_LEAD and not drained and not led and p.state == "free" and p.on_ground and p.x > float(arena[0]):
			_begin_lead(blue_take_spot())
	if (drained or quiet != null) and not rowing and p.x >= exit_x and p.on_ground and p.state == "free":
		# the ferryman is waiting at the dock: she steps aboard and he rows her out
		rowing = true
		row_t = 0
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "row_begin", "pos": Vector2(ferryman_x, ground)})
	if rowing:
		row_t += 1
		ferryman_x += ROW_SPEED
		p.x = ferryman_x + 8.0
		if row_t >= ROW_FRAMES:
			done = true
			events.append({"type": "exit"})


## Where she kneels to the fallen Keeper's veil: a little before the altar, clear of its body.
func blue_take_spot() -> float:
	return altar_x - 60.0


## The blue leaves the Keeper's veil as drops of water and crosses to her eye; then she rises and the cathedral drains.
func _take_blue() -> void:
	var p := iris
	var at := Vector2(altar_x, ground - 50.0)
	if p.t == TAKE_KNEEL:
		events.append({"type": "absorb", "pos": at})
	if p.t == TAKE_KNEEL + ABSORB_FRAMES:
		stripes = mini(maxi(stripes, 0) + 1, 4)
		p.stance = "blue"
		drained = true
		exit_x = float(level(stage).exit)
		events.append({"type": "blue_returns", "pos": at})
	if p.t >= TAKE_KNEEL + ABSORB_FRAMES + TAKE_RISE:
		p.enter("free")
		events.append({"type": "ebb", "pos": Vector2(p.x, p.y - 200.0)})


## The walk home has one beat: she walks left to the cloth and stops beside it. Nothing else.
func _story_home() -> void:
	var p := iris
	if hub != null:
		hub.step(self)
		return
	if done:
		home_t += 1
		return
	if p.on_ground and p.state == "free" and absf(p.x - home_x) <= HOME_STOP:
		done = true
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "home"})


## The light, once a frame, after Iris and the foes have moved. What it did goes out as events:
## mirror_turn, socket_lit, socket_fade.
func _light_step() -> void:
	# beams that are not a lamp's: her shine, the ones she has turned back, the ones foes fire
	var extra: Array = []
	var from: Array = []
	if iris.shining:
		extra.append({"origin": shield_pos(), "dir": iris.shine_aim, "hostile": false, "owner": "iris"})
		from.append({})
	for t: Dictionary in turned_beams:
		extra.append({"origin": t.origin, "dir": int(t.dir), "hostile": false, "owner": "turned", "hurts_foes": TURNED_DAMAGE})
		from.append(t)
	for h: Dictionary in beams_hostile:
		extra.append({"origin": h.origin, "dir": int(h.dir), "hostile": true, "owner": String(h.owner)})
		from.append(h)
	for l: Dictionary in light.lamps:
		# the lamplighter's flash: a lamp that comes on as she comes by
		if l.has("wake") and not bool(l.on) and iris.x >= float(l.wake):
			l.on = true
			events.append({"type": "flash", "pos": Vector2(float(l.x), float(l.y))})
	_collect_blockers()
	light.step(extra)
	for e: Dictionary in light.events:
		if e.type == "socket_lit" and int(light.sockets[e.id].tier) > 0:
			events.append({"type": "mark", "id": e.id, "tier": int(light.sockets[e.id].tier)})
	events.append_array(light.events)
	light.events = []
	var first := light.beams.size() - extra.size()
	for i in extra.size():
		var b: Light.Beam = light.beams[first + i]
		if b.hostile:
			_hostile_beam_hits(b, from[i])
			if b.end_kind == "crown" and vigil != null and vigil.state == "fire" and String(from[i].owner).begins_with(vigil.uid) \
					and not from[i].has("crossed"):
				_reel(vigil, int(vigil.spec.beam_reel), int(vigil.spec.beam_damage), "beam")
		elif b.hurts_foes > 0:
			_turned_beam_hits(b, from[i])
	beams_hostile.clear()
	for t: Dictionary in turned_beams:
		t.left -= 1
	turned_beams = turned_beams.filter(func(t: Dictionary) -> bool: return int(t.left) > 0)
	for owner: String in answered.keys():
		answered[owner] -= 1
		if int(answered[owner]) <= 0:
			answered.erase(owner)


## The tower's story: the Oculus seal opens when the three marks burn, and beyond it the Vigil Keeper keeps
## the roof. The fight begins as she steps onto the deck and holds her there; when the Keeper falls the
## yellow is hers (slice 8 gives that its scene: for now it ends the level).
func _story_yellow() -> void:
	var p := iris
	var lv := level(stage)
	if done or not lv.has("arena"):
		return
	var arena: Array = lv.arena
	if vigil != null:
		if not vigil_on and vigil.state == "idle" and p.x > float(arena[0]) + 34.0 and p.on_ground and p.state != "dead":
			vigil_on = true
			locked = Vector2(float(arena[0]) + 8.0, float(arena[1]) - 8.0)
			events.append({"type": "vigil"})
		# the Keeper is down: she is walked to its feet and kneels, and the yellow comes to her
		if vigil.state == "dead" and vigil.t > 90 and not owns("yellow") and not led and p.state == "free" and p.on_ground:
			_begin_lead(take_spot())
	# the way out: past the lamplighter's place, with the yellow, the level is over
	if owns("yellow") and p.x >= exit_x and p.on_ground and p.state == "free" and (vigil == null or vigil.state == "dead" or quiet != null):
		done = true
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "flash", "pos": Vector2(exit_x + 70.0, p.y - 36.0), "last": true})
		events.append({"type": "exit"})


## Where she kneels to the fallen Keeper: a little west of its body, inside the deck.
func take_spot() -> float:
	var arena: Array = level(stage).arena
	return clampf(vigil.x - TAKE_STAND, float(arena[0]) + 8.0, float(arena[1]) - 8.0)


## The yellow leaves the cracked crown lens as drops of gold and crosses to her eye; then the roof opens.
func _take_yellow() -> void:
	var p := iris
	if p.t == TAKE_KNEEL:
		events.append({"type": "absorb", "pos": vigil_crown(vigil)})
	if p.t == TAKE_KNEEL + ABSORB_FRAMES:
		grant("yellow")
		stripes = mini(maxi(stripes, 0) + 1, 4)
		p.stance = "yellow"
		events.append({"type": "yellow_returns", "pos": vigil_crown(vigil)})
	if p.t >= TAKE_KNEEL + ABSORB_FRAMES + TAKE_RISE:
		p.enter("free")
		events.append({"type": "daylight", "pos": Vector2(p.x, p.y - 200.0)})     # the roof opens; the tower's machines all start


## The Hospice's story, a frame at a time: the doors between its parts, the end of the Matron (she sits on a bed, the
## troughs drain, the skylight opens, and the purple leaves her linen for Iris), the Ledger in the Quiet Ward, and the
## ferry at the dock that takes her home.
func _story_purple(from_x: float) -> void:
	var p := iris
	if done:
		return
	_warp_doors(from_x)
	if matron_done:
		ending_t += 1
		if ending_t == ENDING_DRAIN:
			events.append({"type": "troughs_dry", "pos": Vector2((float(arena[0]) + float(arena[1])) * 0.5, ground - 10.0)})
		if ending_t == ENDING_SKY:
			events.append({"type": "skylight", "pos": Vector2(bed_x, ground - 120.0)})
		# the fight is over, the Matron sits: she is walked round to the bed's far side and kneels
		if ending_t > 90 and not owns("purple") and not led and p.state == "free" and p.on_ground and not arena.is_empty() \
				and p.x > float(arena[0]):
			_begin_lead(bed_x + 52.0)
	if owns("purple") and matron_done:
		exit_x = dock_x
		# the Ledger: the orderly sits and writes, and then goes with her to the dock
		if ledger_x > 0.0 and ledger_t < 0 and p.x >= ledger_x and p.state != "dead":
			ledger_t = 0
			iris.hp = max_hp()
			events.append({"type": "ledger", "pos": Vector2(ledger_x, ground - 30.0)})
		if ledger_t >= 0 and not ledger_done:
			ledger_t += 1
			if ledger_t >= LEDGER_WAIT and p.state == "free":
				ledger_done = true
				_warp_to(dock_x + 90.0, -1, ground)
		# the ferry: the Hospice is done with her
		if p.x <= dock_x + 10.0 and p.on_ground and p.state == "free" and (quiet == null or quiet.strayed):   # (she comes back in beside it)
			done = true
			p.vx = 0.0
			p.enter("end")
			events.append({"type": "exit"})


## A leaning mixed color's world: when its keeper falls she is walked to it and kneels, the color crosses to her,
## she rises, and the way out is the stage's `exit`.
func _story_tertiary() -> void:
	var p := iris
	if done:
		return
	var b := tert_boss
	if b != null and b.state == "dead" and lent.has(stage) and not led and p.state == "free" and p.on_ground and b.t > 40:
		_begin_lead(tertiary_take_spot())
	if owns(stage) and not lent.has(stage) and p.x >= exit_x and p.on_ground and p.state == "free":
		done = true
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "exit"})


## Where she kneels to its fallen keeper: a reach short of it, on the side she is on.
func tertiary_take_spot() -> float:
	var b := tert_boss
	return b.x - signf(b.x - iris.x) * 52.0 if absf(b.x - iris.x) > 4.0 else b.x - 52.0


## The color leaves the keeper's body and crosses to her.
func _take_tertiary() -> void:
	var p := iris
	var b := tert_boss
	var at := Vector2(b.x, b.y - 50.0)
	if p.t == TAKE_KNEEL:
		events.append({"type": "absorb", "pos": at})
	if p.t == TAKE_KNEEL + ABSORB_FRAMES:
		lent.erase(stage)
		grant(stage)
		stripes = mini(maxi(stripes, 0) + 1, 4)
		p.stance = stage
		events.append({"type": "color_returns", "color": stage, "pos": at})
	if p.t >= TAKE_KNEEL + ABSORB_FRAMES + TAKE_RISE:
		p.enter("free")


## Where she kneels to the sitting Matron: the bed's far side.
func purple_take_spot() -> float:
	return bed_x + 52.0


## Purple leaves the linen as drops and crosses to her eye; then she rises, and the orderly sets the lamp down.
func _take_purple() -> void:
	var p := iris
	var m: Foe = null
	for f: Foe in foes:
		if f.kind == "matron":
			m = f
	var at := Vector2(bed_x - 20.0, ground - 40.0) if m == null else Vector2(m.x, m.y - 50.0)
	if p.t == TAKE_KNEEL:
		events.append({"type": "absorb", "pos": at})
	if p.t == TAKE_KNEEL + ABSORB_FRAMES:
		grant("purple")
		stripes = mini(maxi(stripes, 0) + 1, 4)
		p.stance = "purple"
		exit_x = dock_x
		events.append({"type": "purple_returns", "pos": at})
	if p.t >= TAKE_KNEEL + ABSORB_FRAMES + TAKE_RISE:
		p.enter("free")
		events.append({"type": "lamp_down", "pos": Vector2(float(arena[0]) + 20.0, ground - 30.0)})


# ---------------------------------------------------------------- the Verdant Overgrowth

## 1 above two thirds of her health, 2 above one third, else 3.
func gardener_phase(f: Foe) -> int:
	var hp := int(f.base.hp)
	return 1 if f.hp * 3 > hp * 2 else (2 if f.hp * 3 > hp else 3)


## Her blows by phase: 0 shears, 1 sweep, 2 lop, 10 a pair (the shears, then the sweep). Each phase starts its
## round over, so the quick route meets the new blow.
const GARDENER_PATTERN := [[0, 1], [0, 1, 10, 2, 0, 10], [0, 2, 1, 10, 0, 2, 10]]


func _gardener_pick(f: Foe) -> void:
	var pat: Array = GARDENER_PATTERN[gardener_phase(f) - 1]
	var code: int = pat[f.count % pat.size()]
	f.count += 1
	f.stitch = code == 10
	_set_blow(f, 0 if code == 10 else code)
	if f.stitch:
		events.append({"type": "pair", "pos": Vector2(f.x, f.y - 60.0)})


## A reel of hers from a parry: a white one lasts 50 frames, a yellow one adds a glare (YELLOW_GLARE), a blue one
## freezes her GARDENER_FREEZE and ends with the freeze. She does not bleed (and poison she was given keeps working).
func _gardener_reel(f: Foe, stance: String) -> void:
	f.bleed = 0
	f.stagger_extra = 0
	if stance == "yellow":
		f.stagger_extra = YELLOW_GLARE
	elif stance == "blue":
		f.frozen = GARDENER_FREEZE
		f.stagger_extra = 2 - int(f.spec.stagger)


## What the fight does apart from her blows: from the second third a bramble rises under her feet (a pale mark, then
## 30 frames, then the thorns), and in the third two do.
func _gardener_step() -> void:
	var m: Foe = null
	for f: Foe in foes:
		if f.kind == "gardener":
			m = f
	if m == null:
		return
	if m.state == "dead":
		hazards.clear()
		return
	if m.awake and m.state == "approach" and gardener_phase(m) >= 2 and m.t == 40 and m.count % 2 == 0 and hazards.is_empty():
		hazards.append({"x": iris.x, "t": 0})
		events.append({"type": "bramble", "x": iris.x, "pos": Vector2(iris.x, ground - 20.0)})
		if gardener_phase(m) >= 3:
			var other := iris.x + (46.0 if iris.x < float(arena[1]) - 70.0 else -46.0)
			hazards.append({"x": other, "t": 0})
			events.append({"type": "bramble", "x": other, "pos": Vector2(other, ground - 20.0)})
	for h: Dictionary in hazards.duplicate():
		h.t += 1
		if h.t == LINEN_DROP and absf(iris.x - float(h.x)) < LINEN_HALF and iris.state != "dead" and iris.on_ground:
			_hurt(1, 0.0, Vector2(iris.x, iris.y - 22.0), "bramble")
		if h.t >= LINEN_DROP + 8:
			hazards.erase(h)


## A cut of hers on the ground reaches the seeds beside her. A seed sprouts when it is both wet (a blue cut) and lit
## (a yellow one) within SEED_HOLD frames of each other: the mix of her two colors is green. The third cut in green
## itself is the whole of it at once, and renews a vine that is already grown.
func _touch_seeds(how: String) -> void:
	var p := iris
	if how == "bloom":
		if swing_n == bloom_swing:
			return   # once a swing
		bloom_swing = swing_n
	for sd: Dictionary in seeds:
		var ahead: float = (float(sd.x) - p.x) * p.facing
		if ahead < -12.0 or ahead > BLOOM_REACH or absf(float(sd.base) - p.y) > 20.0:
			continue
		match how:
			"wet":
				if int(sd.wet) == 0:
					events.append({"type": "seed", "id": sd.id, "what": "wet", "pos": Vector2(float(sd.x), float(sd.base))})
				sd.wet = SEED_HOLD
			"lit":
				if int(sd.lit) == 0:
					events.append({"type": "seed", "id": sd.id, "what": "lit", "pos": Vector2(float(sd.x), float(sd.base))})
				sd.lit = SEED_HOLD
			"bloom":
				sd.wet = SEED_HOLD
				sd.lit = SEED_HOLD


func _grow(sd: Dictionary) -> void:
	sd.wet = 0
	sd.lit = 0
	var grown := false
	for v: Dictionary in vines:
		if v.id == sd.id:
			v.t = 0   # an old vine is renewed
			grown = true
	if not grown:
		vines.append({"id": sd.id, "x": float(sd.x), "base": float(sd.base), "top": float(sd.top), "t": 0})
	events.append({"type": "vine", "id": sd.id, "renew": grown, "pos": Vector2(float(sd.x), float(sd.base))})


func _vines_tick() -> void:
	for sd: Dictionary in seeds:
		if int(sd.wet) > 0 and int(sd.lit) > 0:
			_grow(sd)
		else:
			sd.wet = maxi(0, int(sd.wet) - 1)
			sd.lit = maxi(0, int(sd.lit) - 1)
	for v: Dictionary in vines.duplicate():
		v.t += 1 if quiet == null else 0   # come back to, a vine has held
		if v.t >= VINE_LIFE:
			vines.erase(v)
			events.append({"type": "wither", "id": v.id, "pos": Vector2(float(v.x), float(v.base))})


## Whether a grown vine hangs on the cliff face at x and covers height y (her feet).
func _vine_holds(face_x: float, y: float) -> bool:
	for v: Dictionary in vines:
		if absf(float(v.x) - face_x) < 1.5 and y >= float(v.top) - 1.0 and y <= float(v.base) + 1.0:
			return true
	return false


## The vine (if any) with this seed's id.
func vine_of(id: String) -> Dictionary:
	for v: Dictionary in vines:
		if v.id == id:
			return v
	return {}


## The Garden's story: the Gardener sits when she is done, the green is hers when she kneels at the last bed, and
## then the way out lies open.
func _story_green() -> void:
	var p := iris
	if done:
		return
	if gardener_done:
		ending_t += 1
		if ending_t > 90 and not owns("green") and not led and p.state == "free" and p.on_ground and p.x > float(arena[0]):
			_begin_lead(bed_x + 52.0)
	if owns("green") and (gardener_done or quiet != null) and p.x >= exit_x and p.on_ground and p.state == "free":
		done = true
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "exit"})


## Where she kneels to the sitting Gardener: the last bed's far side.
func green_take_spot() -> float:
	return bed_x + 52.0


## The green leaves the hedge as drops and crosses to her eye; then she rises, and the way out is open.
func _take_green() -> void:
	var p := iris
	var m: Foe = null
	for f: Foe in foes:
		if f.kind == "gardener":
			m = f
	var at := Vector2(bed_x - 20.0, ground - 40.0) if m == null else Vector2(m.x, m.y - 50.0)
	if p.t == TAKE_KNEEL:
		events.append({"type": "absorb", "pos": at})
	if p.t == TAKE_KNEEL + ABSORB_FRAMES:
		grant("green")
		stripes = mini(maxi(stripes, 0) + 1, 4)
		p.stance = "green"
		events.append({"type": "green_returns", "pos": at})
	if p.t >= TAKE_KNEEL + ABSORB_FRAMES + TAKE_RISE:
		p.enter("free")
		events.append({"type": "garden_open", "pos": Vector2(float(arena[0]) + 20.0, ground - 30.0)})


## The Hospice's doors: crossing a warp's `at`, going its way, on its floor, with what it needs, puts her at `to`.
func _warp_doors(from_x: float) -> void:
	var p := iris
	if p.state != "free" or not p.on_ground or led:
		return
	for w: Dictionary in warps:
		if absf(float(w.y) - p.y) > 20.0:
			continue
		var d: int = int(w.dir)
		if (from_x - float(w.at)) * d < 0.0 and (p.x - float(w.at)) * d >= 0.0 and _warp_ok(String(w.needs)):
			_warp_to(float(w.to), int(w.face), float(w.to_y))
			return


func _warp_ok(needs: String) -> bool:
	for word: String in needs.split(",", false):
		if word == "matron":
			if not matron_done:
				return false
		elif word == "purple":
			if not owns("purple"):
				return false
		elif not veins.cond(word):
			return false
	return true


## She is somewhere else in the Hospice, standing: its lantern, for a fall, is the last one at or before her.
func _warp_to(x: float, face: int, y: float) -> void:
	var p := iris
	var from := p.x
	p.x = x
	p.y = y
	p.vx = 0.0
	p.vy = 0.0
	p.facing = face
	lit = 0
	for i in lanterns.size():
		if float(lanterns[i]) <= x:
			lit = i
	events.append({"type": "warp", "from": from, "to": x})


## The floor under the way out's end (where the lamplighter stands and the door is drawn).
func ground_of_exit() -> float:
	return stand_y(exit_x)


## Green's half-gate: a sealed door of two lenses beside the way out. It opens only when both burn, and the blue one
## belongs to blue's world (`needs` blue): no beam of hers lights it until she owns blue, so here it stays shut.
func green_open() -> bool:
	if light == null or not light.sockets.has("s_gy") or not light.sockets.has("s_gb"):
		return false
	return light.is_lit("s_gy") and light.is_lit("s_gb")


## How many of the shaft's marks burn: the tiers' main lamps that are lit (a tier is a socket with tier > 0).
func marks_lit() -> int:
	var n := 0
	if light != null:
		for s: Dictionary in light.sockets.values():
			if int(s.tier) > 0 and bool(s.lit):
				n += 1
	return n


## The moths that sit on a beam stop it: the light is told where they are.
func _collect_blockers() -> void:
	light.blockers.clear()
	for f: Foe in foes:
		if f.kind == "moth" and f.state == "feed":
			light.blockers.append({"id": f.uid, "rect": Rect2(f.x - 4.0, f.y - 8.0, 8.0, 8.0)})
		elif f.kind == "vigil" and f.state != "dead" and f.state != "gone":
			# the crown lens: a beam that reaches it is the Keeper's undoing
			var at := vigil_crown(f)
			light.blockers.append({"id": "crown", "kind": "crown", "rect": Rect2(at.x - 8.0, at.y - 8.0, 16.0, 16.0)})


## Where her shield is, and so where her beam leaves from.
func shield_pos() -> Vector2:
	return Vector2(iris.x + iris.facing * 10.0, iris.y - 24.0)


## The beam's direction from what she holds: up and down at 45 degrees when she also holds a
## direction, straight up or down when she holds none. The pad's stick says it outright. -1 if she
## aims nothing at all (the shine goes straight ahead; a turned beam goes back the way it came).
func _aim_dir(p: Iris) -> int:
	if p.aim != Vector2i.ZERO:
		var table := {Vector2i(1, 0): 0, Vector2i(1, 1): 1, Vector2i(0, 1): 2, Vector2i(-1, 1): 3,
			Vector2i(-1, 0): 4, Vector2i(-1, -1): 5, Vector2i(0, -1): 6, Vector2i(1, -1): 7}
		return int(table.get(Vector2i(signi(p.aim.x), signi(p.aim.y)), -1))
	var up := p.held_up and not p.held_down
	var down := p.held_down and not p.held_up
	if not up and not down:
		return -1
	if p.want == 0:
		return 6 if up else 2
	if p.want > 0:
		return 7 if up else 1
	return 5 if up else 3


## The shine: held, at most SHINE.max frames, then the shield cools. While she shines she can jump
## and aim; a blow that hurts her ends it (see _hurt).
func _shine_step(input: Dictionary) -> void:
	var p := iris
	if p.shine_cool > 0:
		p.shine_cool -= 1
	var want: bool = bool(input.get("shine", false)) and p.stance == "yellow" and owns("yellow") \
			and light != null and p.shine_cool == 0 and p.state == "free"
	if want and p.shine_t < int(SHINE.max):
		if not p.shining:
			events.append({"type": "shine_on"})
			p.buf_parry = 0   # whatever was pressed a moment ago must not come out when she lets go
			p.buf_dodge = 0
			p.buf_light = 0
			p.buf_heavy = 0
		p.shining = true
		p.shine_t += 1
		var aim := _aim_dir(p)
		var face: int = p.want if p.want != 0 else p.facing
		p.shine_aim = aim if aim >= 0 else (0 if face > 0 else 4)
	else:
		_end_shine(p.shining and p.shine_t >= int(SHINE.max))


func _end_shine(cool: bool) -> void:
	var p := iris
	if p.shining:
		events.append({"type": "shine_off"})
	if cool:
		p.shine_cool = int(SHINE.cool)
	p.shining = false
	p.shine_t = 0


## A hostile beam that meets her. A shield raised in time turns it: white ends the beam at the shield,
## yellow throws it back out along her aim (or back along itself if she aims nothing). Otherwise it
## costs a hit, once: she is safe for a while after, and the beam does not last longer than that.
func _hostile_beam_hits(b: Light.Beam, src: Dictionary) -> void:
	var p := iris
	var body := Rect2(p.x - HALF, p.y - height(p), HALF * 2.0, height(p))
	for i in b.points.size() - 1:
		var a: Vector2 = b.points[i]
		var z: Vector2 = b.points[i + 1]
		var t := Light.segment_enters(a, z, body)
		if t < 0.0:
			continue
		var at := a.lerp(z, t)
		var heading := (z - a).normalized()
		var owner := String(src.owner)
		if answered.has(owner):
			b.points.resize(i + 1)
			b.points.append(at)       # already turned aside: it ends where her shield is
			b.end_kind = "iris"
			return
		if p.state == "dead" or p.state == "pickup" or p.state == "end" or p.state == "sob" or _dodging() or p.safe > 0:
			src["crossed"] = true     # it goes through her, and a beam that has to go through her is not the Keeper's undoing
			return
		var coming := heading.x * p.facing < -0.5     # it comes at the front of her
		if p.state == "parry" and p.t < PARRY.active and coming:
			b.points.resize(i + 1)
			b.points.append(at)
			b.end_kind = "iris"
			answered[owner] = int(src.left)
			parries += 1
			if p.stance == "yellow":
				var aim := _aim_dir(p)
				var dir := aim if aim >= 0 else posmod(_dir_of(heading) + 4, 8)
				# thrown back along its own line it leaves from the very point it met her, so it goes
				# home to whatever fired it; aimed, it leaves from her shield
				turned_beams.append({"origin": at if aim < 0 else shield_pos(), "dir": dir, "left": int(src.left), "hit": {}})
			else:
				events.append({"type": "block", "pos": at})   # white deflects: the beam ends here
			events.append({"type": "parry", "foe": "beam", "color": p.stance, "pos": at})
			_parried(null)
			p.safe = 8
			_count_parry(null)
			return
		b.end_kind = "iris"
		_hurt(1, signf(heading.x) * 2.6, at, "beam")
		return


## The direction (0 to 7) a unit vector points along.
func _dir_of(v: Vector2) -> int:
	var best := 0
	var best_dot := -2.0
	for i in 8:
		var d: float = v.dot(Light.DIRS[i])
		if d > best_dot:
			best_dot = d
			best = i
	return best


## A beam she turned back hurts each foe it meets once, whatever it was meant to do to her.
func _turned_beam_hits(b: Light.Beam, src: Dictionary) -> void:
	for f: Foe in foes:
		if f.state == "dead" or f.state == "gone" or src.hit.has(f):
			continue
		var girth: float = maxf(float(f.spec.get("girth", 10.0)), 6.0)
		var tall: float = float(f.spec.get("tall", 36.0))
		var body := Rect2(f.x - girth, f.y - tall, girth * 2.0, tall)
		for i in b.points.size() - 1:
			if Light.segment_enters(b.points[i], b.points[i + 1], body) >= 0.0:
				src.hit[f] = true
				f.flash = 8
				landed += 1
				events.append({"type": "hit", "heavy": true, "foe": f.kind, "pos": Vector2(f.x, f.y - 20.0)})
				_damage(f, TURNED_DAMAGE, true, "beam")
				break


func step(input: Dictionary = {}) -> void:
	frame += 1
	events = []
	var p := iris
	var from_x := p.x
	if p.dodge_cooldown > 0:
		p.dodge_cooldown -= 1
	if p.exit_lock > 0:
		p.exit_lock -= 1
	if p.safe > 0:
		p.safe -= 1
	# the guard mends only while it is down, after a quiet moment
	if p.state == "guard" or p.state == "parry":
		p.guard_idle = 0
	else:
		p.guard_idle += 1
		if p.guard_idle > int(GUARD_BAR.delay) and p.guard_bar < float(GUARD_BAR.max) and p.state != "shove":
			p.guard_bar = minf(float(GUARD_BAR.max), p.guard_bar + float(GUARD_BAR.regen))
	if p.free > 0:
		p.free -= 1
		if p.free == 0:
			p.riposte_foe = null
	if p.link > 0:
		p.link -= 1
	# A jump, J or K pressed in a slide while something is over her is kept until she can stand.
	var waiting: bool = p.state == "slide" and p.t >= int(SLIDE.jump_from) and not _fits(p.x, p.y, TALL)
	# A jump pressed in the air dash, or in a sword cut before its recovery, is kept as well: the dash
	# ends in the double jump and a landed cut in the jump at its first recovery frame. In a cut's
	# recovery it counts down again, so a cut that missed never lets it out.
	var held_jump: bool = waiting or p.state == "airdash" \
			or (SWORD_CUTS.has(p.state) and phase() != "recovery")
	if p.buf_jump > 0 and not held_jump:
		p.buf_jump -= 1
	if p.buf_parry > 0 and not SWORD_CUTS.has(p.state):
		# a shield pressed during a cut is kept to the cut's end, as the next cut and the axe are
		p.buf_parry -= 1
	if p.buf_dodge > 0:
		p.buf_dodge -= 1
	if p.buf_light > 0 and not waiting:
		p.buf_light -= 1
	if p.buf_heavy > 0 and not waiting:
		p.buf_heavy -= 1
	if stage == "blue":
		_blue_world()
	if veins != null:
		veins.step()
	tert.step()
	_control(input)
	_physics()
	swinger.grab()
	survivors.step()
	secrets.step()
	raven.step()
	_iris_hits()
	for f: Foe in foes:
		_foe_think(f)
	if veins != null:
		_merge_pairs()
		_matron_step()
	if stage == "green":
		_gardener_step()
		_vines_tick()
	_bolts_fly()
	_halo_fly()
	if light != null:
		_light_step()
		machines.step()
	_advance()
	if not echoes.is_empty() or not trails.is_empty() or _burning():
		_orange_tick()
	_story_common(from_x)
	if stage == "gray":
		_story_gray()
	elif stage == "home":
		_story_home()
	elif stage == "parkour":
		pass  # debug only: nothing to tell, nothing to fight but the husks themselves
	elif stage == "purple":
		_story_purple(from_x)
	elif stage == "green":
		_story_green()
	elif stage == "purple_room" or stage == "tertiary_room":
		pass  # the debug rooms have no story
	elif Tertiary.OWNERS.has(stage):
		_story_tertiary()
	elif stage == "orange":
		_story_orange()
	elif stage == "final":
		finale.story()
	elif stage == "yellow" or stage == "yellow_room":
		_story_yellow()
	elif stage == "blue":
		_story_blue()
	else:
		_story_red()
	if quiet != null and depart == "":
		if not done and quiet.watch():
			done = true
			iris.vx = 0.0
			iris.enter("end")
		if done:
			# by either end it is back to the place in Gray Hollow she left from
			depart = "home"
			depart_from = quiet.from
			events.append({"type": "depart", "world": "home", "from": depart_from})
