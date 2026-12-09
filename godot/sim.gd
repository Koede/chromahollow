extends RefCounted
## Game rules only: no nodes, no drawing.
## Timings are frames at 60 a second. Distances are art pixels: the screen shows 320 x 180.
## Each stage (walls, ledges, pits, who stands where) is read from its own json file, the same
## file its art is painted from.

const STAGES := {"gray": "res://level.json", "red": "res://red.json"}

# --- how Iris moves ---
const RUN_SPEED := 2.3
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

# --- how she fights ---
const LIGHT := [
	{"startup": 4, "active": 4, "recovery": 11, "reach": 34.0, "damage": 1},
	{"startup": 4, "active": 4, "recovery": 11, "reach": 34.0, "damage": 1},
	{"startup": 7, "active": 5, "recovery": 18, "reach": 42.0, "damage": 2},
]
const HEAVY := {"swap": 12, "startup": 36, "active": 6, "recovery": 24, "reach": 50.0, "damage": 6}
# The shield is up for `active` frames from the press, then she is held for `recovery` more.
# Its length is what lets a press as early as 10 frames after a cue still turn the blow (see CUE).
const PARRY := {"active": 14, "recovery": 14}
# The hop: a short safe step back, or a longer one through whatever she holds toward.
const DODGE := {"frames": 18, "speed": 4.4, "back_speed": 2.6, "safe_from": 2, "safe_to": 14, "cooldown": 12}
# In red, the third cut of the chain is the slash: the line that took Sable, hers now.
const SLASH := {"startup": 7, "active": 5, "recovery": 18, "reach": 64.0, "damage": 3}
const JUMP_BUFFER := 6          # a press made a little early still counts
const PARRY_BUFFER := 8
const DODGE_BUFFER := 6
const ATTACK_BUFFER := 6        # ... the sword and the axe too: out of a hop, a missed parry, a knock-down
const HURT_FRAMES := 24
const SHOVE_FRAMES := 16        # thrown back by a blow she blocked in the wrong color
const SAFE_AFTER_HURT := 40
const FREE_WINDOW := 30         # after a parry, the axe needs no reach-back for this long
const LINK_WINDOW := 14         # ... and for this long after a cut that landed has finished
const CHAIN_WINDOW := 12        # a cut pressed this long after a first or second cut has ended is still the next of the chain

# --- health ---
const MAX_HP := 5
const PIT_COST := 1             # hits a pit costs before it puts her back at her lantern (0: none)
const PARRIES_TO_HEAL := 3
const DEAD_FRAMES := 70

# --- Gray Hollow's beats ---
const TRAINING_PARRIES := 3     # clean parries before the color comes
const QUIET_AFTER := 50         # frames from the third parry until the music stops
const FLASH_AFTER := 110        # ... and until the red flash
const PICKUP_FRAMES := 116      # kneeling to the axe and slinging it on her back
const PICKUP_LIFT := 40         # the frame it leaves the ground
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
const POLE_AHEAD := 29.0        # the banner's pole stands this far in front of the fallen bearer
const POLE_NEAR := 40.0         # this close to the pole the game walks her to her place beside it
const POLE_STAND := 16.0        # ... which is this far beyond the pole, clear of the body
const BLEED_EVERY := 45         # a red parry: the attacker loses one health this often
const BLEED_TICKS := 8          # ... this many times
const SEAL_REACH := 64.0        # how close the slash must land to open a sealed way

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
const FOES := {
	"sable": {"speed": 1.0, "windup": 48, "active": 6, "recovery": 40, "stagger": 55, "reach": 54.0,
		"range": 46.0, "rest": 30, "hp": 0, "damage": 0, "sight": 0.0, "hit_stun": 0, "tall": 50.0, "die": 0,
		"guard": 18, "cue": 20, "lands": 3},
	# a husk: a cut makes it flinch, though never while it reels or recovers and at most once every
	# `poise` frames, and then it comes on regardless. Its claw glints before a blow as Sable's
	# axe does. Two chains of the sword end it, or two cuts and the axe.
	"husk": {"speed": 0.7, "windup": 34, "active": 6, "recovery": 34, "stagger": 50, "reach": 32.0,
		"range": 26.0, "rest": 20, "hp": 8, "damage": 1, "sight": 120.0, "hit_stun": 14, "tall": 38.0, "die": 40,
		"cue": 21, "lands": 2, "poise": 70},
	# the bell keeper: neither sword nor axe bites unless it reels from a parry, and its bell costs
	# two (worn down it swings twice, and the second of the pair costs one)
	"keeper": {"speed": 0.5, "windup": 64, "active": 7, "recovery": 50, "stagger": 80, "reach": 62.0,
		"range": 50.0, "rest": 40, "hp": 24, "damage": 2, "sight": 0.0, "tall": 58.0, "die": 90,
		"toll": 20, "again": 44, "lands": 3},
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
	# the banner bearer: the pole can be turned aside, the cloth cannot. Sword and axe glance off
	# it except while it reels, plants the pole, or draws back after a thrust or a sweep.
	"bearer": {"speed": 0.55, "hp": 44, "damage": 1, "sight": 0.0, "rest": 44, "range": 70.0, "tall": 66.0, "girth": 6.0,
		"thrust_windup": 40, "thrust": 6, "thrust_recover": 36, "thrust_reach": 108.0,
		"sweep_windup": 46, "sweep": 16, "sweep_recover": 40, "sweep_reach": 118.0, "again": 26,
		"stagger": 70, "plant": 60, "die": 120, "corpse": true},
}

static var _levels: Dictionary = {}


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
	var link := 0             # frames left in which a landed cut still flows into the axe
	var chain := 0            # frames left in which J makes the next cut of the chain, not the first
	var weapon := "sword"
	var swap := 0             # frames this heavy swing spends reaching for the axe
	var dodge_cooldown := 0
	var dodge_dir := 1
	var safe := 0
	var hp := MAX_HP
	var want := 0             # the direction held this frame
	var wall := 0             # a wall she is pressed against: -1 on her left, 1 on her right
	var cling := 0            # the wall she is holding on to
	var kick := 0             # frames left of a wall kick
	var struck: Array = []    # who this swing has already hit
	var landed_hit := false   # this swing has hit something
	var free := 0             # frames left of the window after a parry
	var stance := ""          # the color she wears: "" is the gray she was born with
	var buf_jump := 0         # frames a jump press is still remembered
	var buf_parry := 0
	var buf_dodge := 0
	var buf_light := 0
	var buf_heavy := 0
	var coyote := 0           # frames since she walked off an edge in which she may still jump as from the ground


class Foe extends Actor:
	var kind := "husk"
	var spec: Dictionary = {}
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
	var bleed := 0            # health it will still lose to a red parry
	var bleed_t := 0
	var poise := 0            # frames in which a cut will not make it flinch again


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
var blocks: Array = []             # every wall and roof: {rect, kind, open}
var solids: Array[Rect2] = []      # the ones that are standing
var smooth: Array[bool] = []       # ... and whether each gives no hold (a gate)
var platforms: Array[Rect2] = []
var pits: Array = []
var lanterns: Array = []
var lantern_y: Array = []
var lit := 0                       # the last lantern she lit; she comes back to it
var locked := Vector2(-1, -1)      # the stretch she cannot leave while a fight holds her
var heal_count := 0
var has_axe := false
var has_red := false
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


func _init(stage_name := "gray", carry: Dictionary = {}) -> void:
	stage = stage_name
	var lv := level(stage)
	ground = lv.ground
	width = lv.width
	if lv.has("jetty"):
		left_edge = float(lv.jetty[0]) + HALF  # out over the lake, only as far as the jetty goes
	for s: Array in lv.solids:
		blocks.append({"rect": Rect2(s[0], s[1], s[2], ground - s[1]), "kind": String(s[3]), "open": false})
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
	else:
		_setup_red(lv)
	if carry.has("has_axe"):
		has_axe = carry.has_axe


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


func _setup_red(lv: Dictionary) -> void:
	has_axe = true
	exit_x = lv.exit
	for d: Dictionary in lv.foes:
		var f := _add_foe(d.kind, d.x, 300.0 if d.kind == "beast" else 0.0)
		f.facing = int(d.get("facing", -1))
		f.wakes = String(d.get("wakes", ""))
		if d.kind == "bearer":
			bearer = f
			f.color = "red"  # the banner is the only red there is
			f.lo = lv.arena[0] + 16.0
			f.hi = lv.arena[1] - 16.0
	for s: Dictionary in lv.seals:
		seals.append({"id": String(s.id), "x": float(s.x), "block": int(s.solid), "open": false})
	for hx: float in lv.herder:
		herd.append({"x": hx, "y": stand_y(hx), "state": "rest", "t": 0, "shown": not herd.is_empty(), "facing": -1})


## The walls that are standing, rebuilt when a sealed way opens.
func _stand_blocks() -> void:
	solids.clear()
	smooth.clear()
	for b: Dictionary in blocks:
		if not b.open:
			solids.append(b.rect)
			smooth.append(b.kind == "gate")


## Where something placed at x stands: the ground, or the raised ground under it.
func stand_y(x: float) -> float:
	var y := ground
	for b: Dictionary in blocks:
		var r: Rect2 = b.rect
		if b.kind == "plateau" and x >= r.position.x and x <= r.end.x and r.position.y < y:
			y = r.position.y
	return y


func _add_foe(kind: String, at: float, roam: float) -> Foe:
	var f := Foe.new()
	f.kind = kind
	f.spec = FOES[kind]
	f.hp = f.spec.hp
	f.x = at
	f.y = stand_y(at)
	f.home = at
	f.facing = -1
	f.state = "idle"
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
	for s in solids:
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
func skip_to(beat: String) -> void:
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
		var m := {"trench": 2, "siege": 3, "tower": 5, "front": 6, "after": 7}
		if not m.has(beat):
			return
		lit = int(m[beat])
		iris.x = float(lanterns[lit]) + 14.0
		iris.y = lantern_y[lit]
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


func is_slash() -> bool:
	return iris.state == "light" and iris.combo == 2 and iris.stance == "red"


func attack_spec() -> Dictionary:
	if is_slash():
		return SLASH
	if iris.state == "light":
		return LIGHT[iris.combo]
	if iris.state == "heavy":
		return HEAVY
	return {}


func _lead(spec: Dictionary) -> int:
	return spec.startup + (iris.swap if iris.state == "heavy" else 0)


## "windup", "active", "recovery" or "" when not attacking.
func phase() -> String:
	var spec := attack_spec()
	if spec.is_empty():
		return ""
	if iris.t < _lead(spec):
		return "windup"
	return "active" if iris.t < _lead(spec) + spec.active else "recovery"


func _start_light(index: int) -> void:
	iris.weapon = "sword"
	iris.enter("light")
	iris.combo = index
	iris.queued = false
	iris.queued_axe = false
	iris.struck = []
	iris.landed_hit = false


## linked: she comes straight from a landed cut or a parry, so the axe is already moving.
func _start_heavy(linked: bool) -> void:
	iris.swap = 0 if linked else int(HEAVY.swap)
	iris.weapon = "axe"
	iris.queued_axe = false
	iris.link = 0
	iris.enter("heavy")
	iris.struck = []
	iris.landed_hit = false


## Color is a layer over the sword, axe and shield. It can change at any moment, mid-swing too:
## what counts is the color she wears at the instant of contact.
func _swap_stance(color: String) -> void:
	if color != "" and not (color == "red" and has_red):
		events.append({"type": "locked"})
		return
	iris.stance = "" if iris.stance == color else color
	events.append({"type": "stance", "color": iris.stance})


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
	else:
		var pole := pole_x()
		p.facing = -bearer.facing if absf(pole - p.x) < 1.0 else (1 if pole > p.x else -1)
		p.enter("take")


## Held keys: left, right. Pressed this frame: jump, light, heavy, parry, dodge, red, gray.
func _control(input: Dictionary) -> void:
	var p := iris
	if led:
		_follow_lead()
		return
	var dir := int(input.get("right", false)) - int(input.get("left", false))
	p.want = dir
	if p.state == "dead" or p.state == "pickup" or p.state == "end" or p.state == "take" or p.state == "sit" or p.state == "sob":
		return
	if input.get("jump", false):
		p.buf_jump = JUMP_BUFFER
	if input.get("parry", false):
		p.buf_parry = PARRY_BUFFER
	if input.get("dodge", false):
		p.buf_dodge = DODGE_BUFFER
	if input.get("light", false):
		p.buf_light = ATTACK_BUFFER
	if input.get("heavy", false) and has_axe:
		p.buf_heavy = ATTACK_BUFFER
	var jump: bool = p.buf_jump > 0
	if input.get("red", false):
		_swap_stance("red")
	elif input.get("gray", false) and p.stance != "":
		_swap_stance(p.stance)
	var ph := phase()
	# A hop cancels any light swing, but the heavy only once it has landed or missed.
	var can_dodge: bool = p.dodge_cooldown == 0 and (
		p.state == "free" or p.state == "light" or (p.state == "heavy" and ph == "recovery"))

	if p.buf_dodge > 0 and can_dodge:
		# with no direction held she hops back, away from what she faces
		p.dodge_dir = dir if dir != 0 else -p.facing
		p.cling = 0
		p.kick = 0
		p.buf_jump = 0
		p.buf_parry = 0
		p.buf_dodge = 0
		if p.state == "heavy":
			p.weapon = "sword"
		p.enter("dodge")
		events.append({"type": "dodge"})
		return
	if p.state == "light":
		# presses made during a cut are kept until it ends, the axe as well as the next cut
		if p.buf_light > 0 and p.combo < 2:
			p.queued = true
			p.buf_light = 0
		if p.buf_heavy > 0:
			p.queued_axe = true
			p.buf_heavy = 0
	if p.state == "light" and ph == "recovery":
		if p.buf_parry > 0:
			# the shield can cut a sword's recovery short, as the hop can
			if p.landed_hit:
				p.link = LINK_WINDOW
			p.queued = false
			p.queued_axe = false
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
			_start_heavy(p.landed_hit or p.free > 0)
			return
		elif p.landed_hit and jump and p.jumps > 0:
			# a cut that landed can be carried into the air
			p.enter("free")
	if p.state != "free":
		return

	if jump and p.cling != 0 and not p.on_ground:
		# kick off the wall she is holding; it gives her air jump back
		p.buf_jump = 0
		p.vy = WALL_JUMP_VEL
		p.vx = -p.cling * WALL_KICK
		p.facing = -p.cling
		p.kick = KICK_FRAMES
		p.jumps = 1
		p.cling = 0
		events.append({"type": "jump", "wall": true, "air": true})
	else:
		if p.kick == 0:
			if dir != 0:
				p.facing = dir
			p.vx = dir * RUN_SPEED
		if jump and p.jumps > 0:
			p.buf_jump = 0
			var from_ground: bool = p.on_ground or p.coyote > 0
			events.append({"type": "jump", "wall": false, "air": not from_ground})
			p.vy = JUMP_VEL if from_ground else DOUBLE_JUMP_VEL
			p.coyote = 0
			p.jumps -= 1
			p.on_ground = false
			p.kick = 0
	if p.buf_parry > 0:
		p.buf_parry = 0
		p.enter("parry")
	elif p.buf_light > 0:
		# the next cut of the chain if the last one has only just ended, or else the first.
		# If the axe is waiting too, the cut still comes first and the axe follows it.
		var axe_after := p.buf_heavy > 0
		p.buf_light = 0
		p.buf_heavy = 0
		_start_light(p.combo + 1 if p.chain > 0 else 0)
		p.queued_axe = axe_after
	elif p.buf_heavy > 0:
		p.buf_heavy = 0
		_start_heavy(p.free > 0 or p.link > 0)


func _advance() -> void:
	var p := iris
	# the chain stays open only while she does nothing else
	if p.chain > 0:
		p.chain = p.chain - 1 if p.state == "free" else 0
	if p.state == "free" or p.state == "end":
		return
	p.t += 1
	match p.state:
		"light", "heavy":
			var spec := attack_spec()
			if p.t >= _lead(spec) + spec.active + spec.recovery:
				if p.state == "light" and p.landed_hit:
					p.link = LINK_WINDOW
				if p.state == "light" and p.combo < 2:
					# an unhurried J is still the next cut: the chain need not be pressed out fast
					p.chain = CHAIN_WINDOW
				p.weapon = "sword"  # the axe goes back over her shoulder
				p.enter("free")
		"parry":
			if p.t >= PARRY.active + PARRY.recovery:
				p.enter("free")
		"dodge":
			if p.t >= DODGE.frames:
				p.enter("free")
				p.dodge_cooldown = DODGE.cooldown
		"hurt":
			if p.t >= HURT_FRAMES:
				p.enter("free")
		"shove":
			if p.t >= SHOVE_FRAMES:
				p.enter("free")
		"pickup":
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


## The floor under a point: the ground, a roof or a ledge. `before` is where her feet were last
## frame, because roofs and ledges only catch her from above. INF over a pit.
func floor_at(x: float, before: float) -> float:
	var floor_y := ground
	for p: Array in pits:
		if x > p[0] and x < p[1]:
			floor_y = INF
	for s in solids:
		if x > s.position.x - HALF + 0.5 and x < s.end.x + HALF - 0.5 \
				and before <= s.position.y + 0.01 and s.position.y < floor_y:
			floor_y = s.position.y
	for f in platforms:
		if x >= f.position.x and x <= f.end.x and before <= f.position.y and f.position.y < floor_y:
			floor_y = f.position.y
	return floor_y


func _physics() -> void:
	var p := iris
	if p.kick > 0:
		p.kick -= 1
	match p.state:
		"free":
			pass
		"dodge":
			p.vx = p.dodge_dir * float(DODGE.speed if p.dodge_dir == p.facing else DODGE.back_speed)
		"hurt", "dead", "shove":
			p.vx *= 0.88
		"pickup", "end", "take", "sit", "sob":
			p.vx = 0.0
		_:
			# a cut, a swing or the shield plants her feet. In the air it costs her nothing:
			# she keeps the speed she left the ground with, so a press over a pit does not drop her.
			if p.on_ground:
				p.vx *= 0.7

	var before := p.y
	p.vy = minf(p.vy + GRAVITY, MAX_FALL)

	# sideways, stopping at walls
	var nx := p.x + p.vx
	p.wall = 0
	var no_hold := false
	for i in solids.size():
		var s := solids[i]
		if p.y > s.position.y + 0.01 and p.y - TALL < s.end.y \
				and nx + HALF > s.position.x and nx - HALF < s.end.x:
			if p.x < s.position.x + s.size.x * 0.5:
				nx = s.position.x - HALF
				p.wall = 1
			else:
				nx = s.end.x + HALF
				p.wall = -1
			no_hold = smooth[i]
	var lo := left_edge
	var hi := width - HALF - 2.0
	if locked.x >= 0.0:
		lo = locked.x
		hi = locked.y
	if p.y > ground + 0.5:
		# below the ground line she is in a pit, and a pit has sides
		for pit: Array in pits:
			if p.x > pit[0] and p.x < pit[1]:
				lo = float(pit[0]) + HALF
				hi = float(pit[1]) - HALF
	else:
		# A blow or a hop does not carry her over a lip she was beside. A blow lifts her off her
		# feet, so that one holds in the air too, as long as she is near the ground. A hop
		# backward is the safe step away from a blow, so it holds at any height: a foe may be
		# winding up as she comes down from the jump over the pit, and a step back from it
		# must not drop her in. A hop forward in the air is hers to make.
		var knocked: bool = (p.state == "hurt" or p.state == "shove" or p.state == "dead") and p.y > ground - 24.0
		var hopping: bool = p.state == "dodge" and ((p.on_ground and absf(p.y - ground) < 0.5) or p.dodge_dir != p.facing)
		if knocked or hopping:
			for pit: Array in pits:
				if p.x <= float(pit[0]):
					hi = minf(hi, float(pit[0]) - 1.0)
				elif p.x >= float(pit[1]):
					lo = maxf(lo, float(pit[1]) + 1.0)
	var went := clampf(nx, lo, hi)
	if absf(went - (p.x + p.vx)) > 0.01:
		p.vx = 0.0  # stopped by something: she is not running any more
	p.x = went

	# holding toward a wall while falling: she catches it and slides
	p.cling = 0
	if p.state == "free" and not p.on_ground and p.wall != 0 and p.want == p.wall \
			and p.vy > 0.0 and p.kick == 0 and not no_hold:
		p.cling = p.wall
		p.vy = minf(p.vy, CLING_SLIDE)
		p.facing = p.wall
		p.jumps = maxi(p.jumps, 1)

	p.y += p.vy
	if p.state == "dead" and p.y > ground + 74.0:
		# she fell into a pit as she went down: no need to fall forever
		p.y = ground + 74.0
		p.vy = 0.0
	var floor_y := floor_at(p.x, before)
	if p.y >= floor_y:
		p.y = floor_y
		p.vy = 0.0
		if not p.on_ground:
			events.append({"type": "land"})
		p.on_ground = true
		p.jumps = 2
		p.cling = 0
	else:
		if p.on_ground:
			p.coyote = COYOTE  # walked off an edge: for a moment the ground jump is still hers
		elif p.coyote > 0:
			p.coyote -= 1
			if p.coyote == 0:
				p.jumps = mini(p.jumps, 1)
		p.on_ground = false


## Whether `to` is within a blow from `from`. A long body is easier to reach than its middle.
func _in_reach(from: Actor, to: Actor, reach: float, girth := 0.0) -> bool:
	var dx := (to.x - from.x) * from.facing
	if dx <= -8.0 - girth or dx >= reach + girth or absf(to.y - from.y) >= 34.0:
		return false
	# a wall between them stops a blade both ways
	var lo := minf(from.x, to.x)
	var hi := maxf(from.x, to.x)
	for s in solids:
		if s.position.x >= lo and s.end.x <= hi and s.position.y < minf(from.y, to.y) - 12.0:
			return false
	return true


func _iris_hits() -> void:
	if phase() != "active":
		return
	var spec := attack_spec()
	var heavy := iris.state == "heavy"
	if iris.t == _lead(spec):
		# Every cut made on the ground steps in a little, unless something already stands right
		# in front of her. In the air there is no step: she keeps the speed she has.
		if iris.on_ground:
			var crowded := false
			for f: Foe in foes:
				var gap: float = (f.x - iris.x) * iris.facing - float(f.spec.get("girth", 0.0))
				if f.state != "dead" and f.state != "gone" and not _untouchable(f) and gap > -10.0 and gap < 14.0 and absf(f.y - iris.y) < 34.0:
					crowded = true
			iris.vx = 0.0 if crowded else iris.facing * (2.0 if heavy or iris.combo == 2 else 1.3)
		events.append({"type": "swing", "heavy": heavy, "color": iris.stance, "slash": is_slash(),
			"pos": Vector2(iris.x + iris.facing * 30.0, iris.y - 26.0), "facing": iris.facing})
	for f: Foe in foes:
		if f.state == "dead" or f.state == "gone" or iris.struck.has(f) or _untouchable(f):
			continue
		if not _in_reach(iris, f, spec.reach, f.spec.get("girth", 0.0)):
			continue
		iris.struck.append(f)
		var at := Vector2(clampf(iris.x + iris.facing * 26.0, f.x - 30.0, f.x + 30.0), f.y - f.spec.tall * 0.55)
		if _turned_aside(f, heavy):
			# it met the blade and sent it back: nothing lands
			iris.vx = -iris.facing * 2.2
			events.append({"type": "glance", "foe": f.kind, "pos": at})
			continue
		iris.landed_hit = true
		landed += 1
		f.flash = 8
		events.append({"type": "hit", "heavy": heavy, "foe": f.kind, "pos": at})
		_damage(f, int(spec.damage), heavy)
	# the red she took from the banner: the slash opens what is sealed
	if is_slash():
		for s: Dictionary in seals:
			var ahead: float = (s.x - iris.x) * iris.facing
			# She has to stand on the floor the door stands on, which is the lower of the two
			# sides of it: the kennel's door is down in the trench, not up on the bank over it.
			var door_floor := maxf(stand_y(s.x - 1.0), stand_y(s.x + 1.0))
			if not s.open and ahead > -12.0 and ahead < SEAL_REACH and absf(door_floor - iris.y) < 20.0:
				s.open = true
				if s.block >= 0:
					blocks[s.block].open = true
					_stand_blocks()
				events.append({"type": "seal_open", "id": s.id, "pos": Vector2(s.x, iris.y - 24.0)})


## Some things do not let a cut land.
##  Sable, between swings, turns her sword aside with the haft: that is how she is shown the parry.
##  The bell keeper takes sword and axe alike on its bell unless it is reeling from a parry.
##  The banner bearer turns both aside with the pole unless it is reeling from a parry, driving the
##  pole into the ground, or drawing back after a thrust or a sweep. So each needs what it teaches:
##  the keeper a parry, the bearer a parry of the pole or a way past the blow.
func _turned_aside(f: Foe, heavy: bool) -> bool:
	if f.kind == "sable" and not heavy and (f.state == "approach" or f.state == "idle" or f.state == "recover" or f.state == "guard"):
		f.facing = 1 if iris.x >= f.x else -1
		# guarding does not buy her time: Sable's next swing comes when it was going to
		f.count = f.t if f.state == "approach" else (f.count + f.t if f.state == "guard" else 0)
		f.enter("guard")
		return true
	if f.kind == "keeper":
		return f.state != "stagger"
	if f.kind == "bearer":
		return f.state != "stagger" and f.state != "plant" and f.state != "thrust_recover" and f.state != "sweep_recover"
	return false


func _damage(f: Foe, amount: int, heavy: bool) -> void:
	match f.kind:
		"sable":
			# training: nothing she does can hurt Sable, but the axe would still stagger them
			if heavy and f.state != "stagger":
				f.enter("stagger")
		"husk":
			f.hp -= amount
			f.awake = true
			if f.hp <= 0:
				_kill(f)
			elif f.poise == 0 and f.state != "windup" and f.state != "strike" and f.state != "stagger" and f.state != "recover":
				# A cut makes it flinch, and then it comes on: it will not flinch again for `poise`
				# frames. Once its arm is back nothing but killing it stops the blow. And a cut
				# never pulls it out of its reeling after a parry or its recovery after a swing:
				# those are her openings, and a flinch there would end them and start its answer.
				f.enter("hit")
				f.poise = int(f.spec.poise)
				f.x = clampf(f.x + iris.facing * 5.0, f.lo, f.hi)
		"keeper":
			# only reached while it reels from a parry: the bell turns everything else aside
			var before := f.hp
			f.hp -= amount
			if f.hp <= 0:
				_kill(f)
				return
			if before * 2 > int(f.spec.hp) and f.hp * 2 <= int(f.spec.hp):
				# half gone: from here its bell comes down twice
				events.append({"type": "keeper_half", "pos": Vector2(f.x, f.y - f.spec.tall)})
		"beast":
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
	f.hp = 0
	f.bleed = 0
	f.enter("dead")
	events.append({"type": "kill", "foe": f.kind, "pos": Vector2(f.x, f.y - f.spec.tall * 0.5)})
	if f.kind == "keeper":
		court_on = false
		locked = Vector2(-1, -1)
		spark_live = true
		events.append({"type": "keeper_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "bearer":
		front_on = false
		locked = Vector2(-1, -1)
		events.append({"type": "bearer_down", "pos": Vector2(f.x, f.y)})
	elif f.kind == "beast" and f.wakes == "red":
		# the last of them, and the one who raised it is watching
		events.append({"type": "herd_last", "pos": Vector2(float(herd[-1].x), float(herd[-1].y) - 60.0)})


func _awake(f: Foe) -> bool:
	if f.wakes == "red" and not has_red:
		return false
	match f.kind:
		"sable":
			return training == "on" or training == "quiet"
		"keeper":
			return court_on
		"bearer":
			return front_on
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
		f.awake = dx < f.spec.sight and absf(iris.y - f.y) < 60.0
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
	if f.state == "dead":
		return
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
	# after the red comes back, what is left out here strikes in red
	if f.kind == "beast":
		f.color = "red" if has_red else ""
	if _beside_her(f):
		_think_mate(f)
		return
	match f.kind:
		"beast":
			_think_beast(f)
		"thrower":
			_think_thrower(f)
		"bearer":
			_think_bearer(f)
		_:
			_think_melee(f)


## Sable, the husks, the bell keeper: walk up, wind up, strike, recover.
func _think_melee(f: Foe) -> void:
	if f.kind == "husk" and _goes_for_sable(f) and (f.state == "idle" or f.state == "approach" or f.state == "strike"):
		_husk_at_sable(f)
		return
	var s := f.spec
	var dx := iris.x - f.x
	match f.state:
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
			elif f.t > s.rest and absf(iris.y - f.y) < 34.0:
				f.enter("windup")
				f.hit_done = false
				f.tolled = false
				f.echo = false
				# worn down, the keeper swings twice
				f.second = f.kind == "keeper" and f.hp * 2 <= int(s.hp)
		"windup":
			_toll(f, int(s.windup))
			if f.t >= s.windup:
				f.enter("strike")
				f.hit_done = false
		"again":
			_toll(f, int(s.again))
			if f.t >= s.again:
				f.enter("strike")
				f.hit_done = false
				f.echo = true
		"strike":
			if not f.hit_done and f.t >= int(s.get("lands", 0)) and _in_reach(f, iris, s.reach):
				_resolve_strike(f)
			if f.state == "strike" and f.t >= s.active:
				if f.second:
					f.second = false
					f.tolled = false
					f.facing = 1 if dx >= 0 else -1
					f.enter("again")
				else:
					f.enter("recover")
		"recover":
			if f.t >= s.recovery:
				f.enter("approach")
		"stagger":
			if f.t >= s.stagger:
				f.enter("approach")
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


## The cue to parry: the keeper's bell rings, or a blade or a claw catches the light, CUE frames
## before the blow lands. The same gap for all of them, so what the yard teaches holds in the
## ruins and the court.
func _toll(f: Foe, length: int) -> void:
	if f.tolled:
		return
	if f.spec.has("toll") and f.t >= length - int(f.spec.toll):
		f.tolled = true
		events.append({"type": "toll", "second": f.state == "again",
			"pos": Vector2(f.x + f.facing * 6.0, f.y - f.spec.tall - 26.0)})
	elif f.spec.has("cue") and f.t >= length - int(f.spec.cue):
		f.tolled = true
		# who glints, and roughly where its weapon is, for a picture that carries no mark of its
		# own: Sable's axe is up behind her head, a husk's claw is low in front of it
		var at := Vector2(f.x - f.facing * 10.0, f.y - f.spec.tall - 38.0)
		if f.kind != "sable":
			at = Vector2(f.x + f.facing * 6.0, f.y - 10.0)
		events.append({"type": "glint", "who": f, "pos": at})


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
			if above and absf(dx) < 110.0:
				f.facing = -f.facing
				var off := clampf(f.x + f.facing * s.speed * 3.0, f.lo, f.hi)
				f.moving = absf(off - f.x) > 0.01
				f.x = off
			elif absf(dx) > s.sight - 20.0:
				var nx := clampf(f.x + f.facing * s.speed, f.lo, f.hi)
				f.moving = absf(nx - f.x) > 0.01
				f.x = nx
			elif not above and f.t > s.rest and absf(p.y - f.y) < 34.0:
				f.hit_done = false
				if absf(dx) < s.toss_range:
					f.enter("toss_tell")
					# its horns catch the light as its head goes down: the same cue as a blade's,
					# and the toss lands on the first frame after the tell, CUE frames from now
					events.append({"type": "glint", "who": f, "pos": Vector2(f.x + f.facing * 58.0, f.y - 42.0)})
				else:
					f.enter("tell")
					events.append({"type": "rake", "pos": Vector2(f.x + f.facing * 20.0, f.y)})
		"tell":
			# it follows her with its head until just before it goes: walking past it is no answer
			if f.t < int(s.tell) - 6:
				f.facing = 1 if dx >= 0 else -1
			if f.t >= s.tell and dx * f.facing < -8.0:
				# she slipped past it in those last frames: it wheels round and rakes again, briefly
				f.facing = -f.facing
				f.t = int(s.tell) - 20
				events.append({"type": "rake", "pos": Vector2(f.x + f.facing * 20.0, f.y)})
			elif f.t >= s.tell and dx * f.facing < 10.0 and absf(p.y - f.y) < 34.0:
				# she is under its head, too close for the charge to catch her: it tosses instead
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
				if ahead > 4.0 and ahead < s.front + 8.0 and p.y > f.y - 40.0 and p.y < f.y + 20.0:
					_resolve_strike(f, false, 5.2)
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
				var b := Bolt.new()
				b.x = f.x + f.facing * 28.0
				b.y = f.y - 26.0
				b.vx = f.facing * s.bolt_speed
				b.from_x = b.x
				bolts.append(b)
				events.append({"type": "loose", "pos": Vector2(b.x, b.y)})
		"loose":
			if f.t >= s.loose:
				f.enter("settle")
		"settle":
			if f.t >= s.settle:
				f.enter("idle")
		"stagger":
			if f.t >= s.stagger:
				f.enter("idle")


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
		elif absf(b.x - p.x) < 7.0 and b.y > p.y - 42.0 and b.y < p.y - 2.0:
			_bolt_meets_iris(b)
	bolts = bolts.filter(func(b: Bolt) -> bool: return b.live)


func _bolt_meets_iris(b: Bolt) -> void:
	var p := iris
	if p.state == "dead" or p.state == "pickup" or p.state == "end" or p.state == "sob":
		return
	var dodging: bool = p.state == "dodge" and p.t >= DODGE.safe_from and p.t <= DODGE.safe_to
	if dodging or p.safe > 0:
		return
	if p.state == "parry" and p.t < PARRY.active and b.vx * p.facing < 0.0:
		b.vx = -b.vx * 1.25
		b.turned = true
		b.bleeds = p.stance == "red"
		b.from_x = b.x
		parries += 1
		events.append({"type": "parry", "foe": "bolt", "color": p.stance, "pos": Vector2(b.x, b.y)})
		p.enter("free")
		p.free = FREE_WINDOW
		p.safe = 8
		p.buf_parry = 0  # a second press made before the bolt arrived must not raise a second shield now
		_count_parry(null)
		return
	b.live = false
	_hurt(1, signf(b.vx) * 2.6, Vector2(b.x, b.y), "bolt")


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
			if f.t >= s.stagger:
				f.enter("approach")
		"plant":
			if f.t >= s.plant:
				f.enter("approach")


## A blow reaches her. cloth: it cannot be parried at all.
func _resolve_strike(f: Foe, cloth := false, push := 3.4) -> void:
	var p := iris
	if p.state == "dead" or p.state == "pickup" or p.state == "end" or p.state == "sob":
		return
	var dodging: bool = p.state == "dodge" and p.t >= DODGE.safe_from and p.t <= DODGE.safe_to
	if dodging or p.safe > 0:
		return
	var facing_it := (f.x - p.x) * p.facing >= -8.0  # and whatever she is standing in
	f.hit_done = true
	if not cloth and p.state == "parry" and p.t < PARRY.active and facing_it:
		if p.stance != "" and f.color != "" and f.color != p.stance:
			# the wrong color: the shield holds, but she is thrown back and nothing mends
			events.append({"type": "block", "pos": Vector2((p.x + f.x) / 2.0, p.y - 24.0)})
			p.enter("shove")
			p.vx = f.facing * 4.2
			p.vy = -1.4
			p.safe = 20
			return
		# a clean parry: the event says which color she wore for it ("" for the gray she was born with)
		parries += 1
		events.append({"type": "parry", "foe": f.kind, "color": p.stance,
			"pos": Vector2(p.x + p.facing * 12.0, p.y - 24.0)})
		f.second = false
		f.enter("stagger")
		p.enter("free")  # the free combo window
		p.free = FREE_WINDOW
		p.safe = 12
		p.buf_parry = 0  # a second press made before the blow must not raise a second shield now
		if p.stance == "red" and int(f.spec.hp) > 0:
			# a red parry leaves the attacker bleeding, whatever color its blow was
			# (Sable has no health to lose: nothing done in the yard can hurt them)
			f.bleed = BLEED_TICKS
			f.bleed_t = 0
		_count_parry(f)
		return
	# Sable's blows only knock her down: nobody loses at training. The second of a pair costs one less.
	_hurt(maxi(0, int(f.spec.damage) - (1 if f.echo else 0)), f.facing * push, Vector2(p.x, p.y - 22.0), f.kind)


## by: what struck her, a foe's kind or "bolt".
func _hurt(damage: int, push: float, at: Vector2, by: String) -> void:
	var p := iris
	taken += 1
	events.append({"type": "hurt", "pos": at, "by": by})
	led = false  # a blow ends a lead; if she is still near enough when she is up, it begins again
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


func _count_parry(f: Foe) -> void:
	heal_count += 1
	if heal_count >= PARRIES_TO_HEAL:
		heal_count = 0
		if iris.hp < MAX_HP:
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
	led = false
	p.enter("free")


## Back to the last lantern she lit, whole again, with nothing lost: the parries she has counted
## toward her next mend are kept too.
func _respawn() -> void:
	_to_lantern()
	iris.hp = MAX_HP
	bolts.clear()
	for f: Foe in foes:
		if f.state == "dead" or f.state == "gone":
			continue
		f.x = f.home
		f.awake = false
		f.second = false
		f.echo = false
		f.bleed = 0
		f.enter("idle")
		if f.kind == "keeper" or f.kind == "bearer":
			f.hp = int(f.spec.hp)
			f.planted = false
			f.count = 0
	court_on = false
	front_on = false
	locked = Vector2(-1, -1)
	if stage == "gray" and village != "over":
		_mate_place(mini(lit, 1))  # Sable comes back to her lantern with her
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
		p.hp -= PIT_COST
		events.append({"type": "fell"})
		if p.hp <= 0:
			_respawn()
		else:
			_to_lantern()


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
			if p.state == "free" or p.state == "light":
				if absf(sable.x - p.x) > 1.0:
					p.facing = 1 if sable.x > p.x else -1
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
	# the way on
	if has_red and not done and p.x >= exit_x and p.on_ground and p.state == "free":
		done = true
		p.vx = 0.0
		p.enter("end")
		events.append({"type": "exit"})


func step(input: Dictionary = {}) -> void:
	frame += 1
	events = []
	var from_x := iris.x
	if iris.dodge_cooldown > 0:
		iris.dodge_cooldown -= 1
	if iris.safe > 0:
		iris.safe -= 1
	if iris.free > 0:
		iris.free -= 1
	if iris.link > 0:
		iris.link -= 1
	if iris.buf_jump > 0:
		iris.buf_jump -= 1
	if iris.buf_parry > 0 and iris.state != "light":
		# a shield pressed during a cut is kept to the cut's end, as the next cut and the axe are
		iris.buf_parry -= 1
	if iris.buf_dodge > 0:
		iris.buf_dodge -= 1
	if iris.buf_light > 0:
		iris.buf_light -= 1
	if iris.buf_heavy > 0:
		iris.buf_heavy -= 1
	_control(input)
	_physics()
	_iris_hits()
	for f: Foe in foes:
		_foe_think(f)
	_bolts_fly()
	_advance()
	_story_common(from_x)
	if stage == "gray":
		_story_gray()
	else:
		_story_red()
