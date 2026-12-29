extends RefCounted
## The last keeper and the endings (GAME_DESIGN "Final Boss and Endings"; docs/plan.md "The last keeper and the endings").
##
## The fight. The keeper (a Foe of kind "chromarch") hoarded every color to keep it from being fought over again, and
## it wields every color she has restored out of fear: one phase for the gray it begins with, then one for each color
## she owns (red, yellow, blue, then orange, green, purple), and a last "prism" phase that strings them together and
## adds the leaning colors she has taken. Each phase is HP_PER_PHASE of its health (a good reel is worth about a dozen); every phase begins its round of
## blows again. Its blows glance every blade off except while it reels from a parry. A parry in the phase's own color
## (or a parent of it, for a mixed color) opens it longer than a gray one, and what each color does to a foe on its
## own (red bleeds, blue freezes, orange echoes and burns, green poisons, purple bruises) works on it as on anyone;
## it cannot be killed by any of that: its health never goes below 1.
##
## The last phase. At 1 health it stops. It stands in the hall with its arms down, waiting to see what she does:
##   keep     a cut at it lands (nothing glances now): she takes the color. It dies unwilling; the ending is "keeper".
##   stay     she walks back out, past STAY_BACK west of the hall: she cannot bring herself to do either, and goes home
##            with every color still hers. The keeper is left standing.
##   release  she stands beside it, still, for RELEASE_HOLD frames: her colors leave her one by one (tertiaries first,
##            red last, one every RELEASE_GAP frames; the one she wears goes back to gray), the keeper closes its
##            eyes and smiles, the first color to bloom opens behind it, it turns and walks into it and is gone, and that
##            light goes out across the hall as the first band of the bloom. Once the first has gone she cannot take it back.
##
## The endings (`ending_for`): by how many of the twelve colors were hers when the fight began (`colors`) -
##   bloom (all twelve: the true ending, the doc's release route where the world fully blooms), dawn (SOME or more), ash
##   (fewer); keep is "keeper", walking away is "stay". All of these numbers are first guesses.
##
## Rules only: the Sim calls `load_level`, `story` (a frame at a time, once the stage's story runs) and the hooks below
## (`pick`, `reel`, `guard_kill`, `damaged`, `reset`, `awake`); events go out for the view (finale_view.gd).

const Colors := preload("res://colors.gd")

const HP_PER_PHASE := 30
const GRACE := 60                # frames after it stands in which a cut still in the air does nothing (a cut is not a choice)
const FLOOR_HP := 1              # the keeper is never killed by her blows: it stands at this
const RELEASE_HOLD := 150        # frames beside it, still, before the colors begin to leave her
const RELEASE_GAP := 110         # frames between one color leaving and the next
const SMILE := 150               # frames the keeper smiles with its eyes closed after the last color has gone
const OPEN := 50                 # ... then the first color to bloom opens, on the side of it away from her
const WALK := 110                # ... it turns from her and walks the GO px into it
const MELT := 80                 # ... and goes into the color
const FADE := OPEN + WALK + MELT # frames from the smile's end to the bloom
const GO := 44.0                 # how far off the first color opens (less at the hall's ends)
const KEEP_FRAMES := 320         # frames from the cut to the keeper's end, when she keeps the color
const END_FRAMES := 120          # frames from the last beat to `done`
const STAY_BACK := 120.0          # how far west of the hall she must walk, leaving it standing, to have chosen to stay
const STAND_X := 52.0            # how near she must be to the keeper to count as beside it
const FULL := 12                 # colors for the full bloom
const SOME := 6                  # colors for the partial one
const BEGIN_X := 34.0            # how far into the hall the fight begins

const COLOR_ORDER := ["red", "yellow", "blue", "orange", "green", "purple"]
## Which color leaves first: the leaning colors, then the mixed, then the primaries, red (the first she took) last.
const LEAVE_ORDER := ["vermilion", "amber", "lime", "teal", "indigo", "magenta", "orange", "green", "purple", "blue", "yellow", "red"]
## Its round of blows in each phase (indexes into SPEC.blows): 0 sweep, 1 slam (low), 2 lash (quick), 3 sunder (heavy).
const PATTERNS := {"gray": [0, 1, 0, 1], "red": [0, 2, 0, 3], "yellow": [2, 2, 1, 0], "blue": [1, 0, 1, 3],
	"orange": [0, 1, 2, 3], "green": [1, 2, 1, 0], "purple": [3, 0, 2, 1], "prism": [0, 1, 2, 3, 2, 1, 3]}

## The keeper's spec (sim.gd FOES["chromarch"]). Every blow glints 23 frames ahead like everyone's; the color of a blow is
## the phase's, set in `pick`; a hit costs one (the sunder, two).
const SPEC := {"speed": 0.5, "windup": 46, "active": 6, "recovery": 52, "stagger": 50, "owed": 30, "reach": 72.0,
	"range": 60.0, "rest": 90, "hp": 13, "damage": 1, "sight": 0.0, "tall": 92.0, "girth": 18.0, "die": 140, "again": 40,
	"cue": 21, "lands": 2, "poise": 9999, "boss": true, "no_bruise": false, "no_bleed": false, "calm": true, "gap_cut": 14,
	"blows": [{"name": "sweep", "color": "", "windup": 46, "active": 6, "recovery": 52, "reach": 72.0},
		{"name": "slam", "color": "", "windup": 54, "active": 12, "recovery": 58, "reach": 130.0, "low": true},
		{"name": "lash", "color": "", "windup": 36, "active": 5, "recovery": 44, "reach": 60.0},
		{"name": "sunder", "color": "", "windup": 62, "active": 8, "recovery": 66, "reach": 90.0, "damage": 2}]}

var sim                          # the Sim
var keeper = null                # the Foe
var arena: Array = []            # the hall [x0, x1]
var mode := "idle"               # idle, fight, stand, release, keep, stayed, ended
var phases: Array = []           # the phase names this fight has, in order
var colors := 0                  # how many of the twelve were hers when the fight began
var kit: Array = []              # ... which
var shown := 0                   # the phase announced last
var hold := 0                    # frames she has stood beside the standing keeper
var queue: Array = []            # the colors still to leave
var leave_t := 0
var released: Array = []         # the colors that have left
var first := ""                  # the first color to bloom, once it has opened (the first band of the bloom; "" when she had none)
var spot := 0.0                  # where it opened: the keeper ends here, and the bloom spreads from here
var from_x := 0.0                # where the keeper stood and smiled, and the way it faced: its glaive stays lying there
var from_facing := 1
var heading := 1                  # the way it goes: the side she is not on
var skip := false                # (looking at the endings: the fight is already won, `--at=stand`)
var choice := ""                 # "" until she has chosen, then "release", "keep" or "stay"
var ending := ""                 # the ending, once it is known
var t := 0                       # frames since the choice
var taken_here := 0              # hits she took in the fight (for the view's sake)
var allow_kill := false
var stood_t := 0                 # frames since it stood


func _init(game) -> void:
	sim = game


func load_level(lv: Dictionary, _carry: Dictionary) -> void:
	if lv.has("arena"):
		arena = [float(lv.arena[0]), float(lv.arena[1])]


func active() -> bool:
	return not arena.is_empty() and keeper != null


## The phases a fight with these colors has: gray, one for each of the six she owns, and the prism when she owns a leaning one.
static func phases_for(owned_ids: Array) -> Array:
	var out := ["gray"]
	for c: String in COLOR_ORDER:
		if owned_ids.has(c):
			out.append(c)
	for c: String in owned_ids:
		if Colors.tier(c) == "tertiary":
			out.append("prism")
			break
	return out


## Which colors count (the twelve, in the order she owns them).
static func kit_of(g) -> Array:
	var out := []
	for c: String in Colors.ids():
		if g.owns(c):
			out.append(c)
	return out


static func total_hp(n_phases: int) -> int:
	return HP_PER_PHASE * n_phases + FLOOR_HP


## The phase index for this much health (0 is the first; the last phase is over at FLOOR_HP).
static func phase_at(hp: int, n_phases: int) -> int:
	return clampi(n_phases - 1 - int(floor(float(hp - FLOOR_HP - 1) / float(HP_PER_PHASE))), 0, n_phases - 1)


## The ending for a choice, how many colors were hers. Pure: the tests use it.
static func ending_for(chose: String, n_colors: int) -> String:
	if chose == "keep":
		return "keeper"
	if chose == "stay":
		return "stay"
	if n_colors >= FULL:
		return "bloom"
	if n_colors >= SOME:
		return "dawn"
	return "ash"


func phase_name() -> String:
	if phases.is_empty():
		return "gray"
	return String(phases[clampi(shown, 0, phases.size() - 1)])


## The color the keeper's blows carry in this phase ("" gray). The prism cycles the colors she has.
func blow_color(blow_n: int) -> String:
	var ph := phase_name()
	if ph == "gray":
		return ""
	if ph == "prism":
		var own := kit if not kit.is_empty() else kit_of(sim)
		var pool: Array = []
		for c: String in own:
			if c != "":
				pool.append(c)
		return String(pool[blow_n % pool.size()]) if not pool.is_empty() else ""
	return ph


func awake(f) -> bool:
	return mode == "fight" and f.state != "stand"


## The keeper chooses its next blow (sim.gd `_next_blow`).
func pick(f) -> void:
	var ph := phase_name()
	if shown != int(f.phase_seen):
		f.phase_seen = shown
		f.count = 0
	var pat: Array = PATTERNS[ph]
	var i: int = pat[f.count % pat.size()]
	var n: int = f.count
	f.count += 1
	sim._set_blow(f, i)
	f.color = blow_color(n)


## The reel from a parry: gray 50 frames, 30 more for the phase's own color (or a parent of it), 20 fewer for a gray parry
## in a colored phase. It never bleeds out of its floor: that is `guard_kill`.
func reel(f, stance: String) -> void:
	f.stagger_extra = 0
	var ph := phase_name()
	if ph == "gray" or ph == "prism":
		if stance != "":
			f.stagger_extra = 20
		return
	if stance == "":
		f.stagger_extra = -20
	elif Colors.blow_matches(stance, ph):
		f.stagger_extra = 30


## Something that would kill it (a hit, a bleed, a burn): it stands at FLOOR_HP instead, unless the ending lets it die.
func guard_kill(f) -> bool:
	if allow_kill:
		return false
	f.hp = FLOOR_HP
	f.bleed = 0
	f.ember = 0
	f.poison = 0
	return true


## A cut of hers lands on it (only while it reels, or stands). Standing, that is the keep.
func damaged(f, amount: int) -> void:
	if mode == "stand":
		if stood_t >= GRACE:
			_choose("keep")
		return
	f.hp = maxi(FLOOR_HP, f.hp - amount)


func reset(f) -> void:
	if mode == "stand" or mode == "release" or mode == "keep" or mode == "stayed" or mode == "ended":
		return   # the fight is won; she cannot lose it by falling
	mode = "idle"
	shown = 0
	hold = 0
	f.hp = int(f.base.hp)
	f.count = 0
	f.phase_seen = 0
	f.stitch = false
	f.spec = f.base.merged(f.base.blows[0], true)
	f.color = ""
	f.enter("idle")
	sim.locked = Vector2(-1, -1)


func _choose(what: String) -> void:
	choice = what
	t = 0
	if what == "keep":
		mode = "keep"
		sim.events.append({"type": "keep", "pos": Vector2(keeper.x, keeper.y - 60.0)})
		return
	if what == "stay":
		mode = "stayed"
		ending = ending_for("stay", colors)
		sim.events.append({"type": "stayed", "pos": Vector2(sim.iris.x, sim.iris.y - 40.0)})
		return
	mode = "release"
	queue = []
	for c: String in LEAVE_ORDER:
		if sim.owns(c):
			queue.append(c)
	leave_t = RELEASE_GAP - 30
	sim.events.append({"type": "release_begin", "pos": Vector2(keeper.x, keeper.y - 60.0), "n": queue.size()})


## A frame of the whole thing (the Sim's story for the stage).
func story() -> void:
	var p = sim.iris
	if not active() or sim.done:
		return
	match mode:
		"idle":
			if keeper.state == "idle" and p.x > float(arena[0]) + BEGIN_X and p.on_ground and p.state != "dead":
				_begin()
				if skip:
					keeper.hp = FLOOR_HP
		"fight":
			_fight()
		"stand":
			_stand()
		"release":
			_release()
		"keep":
			_keep()
		"stayed":
			t += 1
			if t >= END_FRAMES:
				_finish()
		"ended":
			t += 1
			if t >= END_FRAMES and not sim.done:
				_finish()


func _begin() -> void:
	kit = kit_of(sim)
	colors = kit.size()
	phases = phases_for(kit)
	shown = 0
	keeper.hp = total_hp(phases.size())
	keeper.count = 0
	keeper.phase_seen = 0
	mode = "fight"
	sim.locked = Vector2(float(arena[0]) + 8.0, float(arena[1]) - 8.0)
	sim.stripes = clampi(maxi(sim.stripes, 1 + colors / 3), 1, 4)
	sim.events.append({"type": "finale_begin", "phases": phases.duplicate(), "pos": Vector2(keeper.x, keeper.y - 80.0)})


func _fight() -> void:
	var f = keeper
	var p = sim.iris
	var now := phase_at(f.hp, phases.size())
	if now != shown:
		shown = now
		f.count = 0
		sim.events.append({"type": "finale_phase", "phase": String(phases[shown]), "n": shown, "pos": Vector2(f.x, f.y - float(f.spec.tall))})
	if f.hp <= FLOOR_HP and f.state != "dead":
		_stand_up()


func _stand_up() -> void:
	var f = keeper
	var p = sim.iris
	f.hp = FLOOR_HP
	f.bleed = 0
	f.ember = 0
	f.poison = 0
	f.frozen = 0
	f.enter("stand")
	f.facing = 1 if p.x >= f.x else -1
	mode = "stand"
	hold = 0
	stood_t = 0
	sim.locked = Vector2(-1, -1)   # the way back is open: she may walk out
	sim.events.append({"type": "keeper_stands", "pos": Vector2(f.x, f.y - 70.0), })


func _stand() -> void:
	var p = sim.iris
	var f = keeper
	stood_t += 1
	f.facing = 1 if p.x >= f.x else -1
	if p.x < float(arena[0]) - STAY_BACK and p.on_ground and p.state == "free":
		_choose("stay")
		return
	var near: bool = absf(p.x - f.x) <= STAND_X and p.on_ground and p.state == "free" and absf(p.vx) < 0.1
	hold = hold + 1 if near else maxi(0, hold - 2)
	if hold == 40:
		sim.events.append({"type": "release_hint", "pos": Vector2(p.x, p.y - 40.0)})
	if hold >= RELEASE_HOLD:
		_choose("release")


func _release() -> void:
	var f = keeper
	var p = sim.iris
	t += 1
	if first == "" or leave_t <= SMILE + OPEN:
		f.facing = 1 if p.x >= f.x else -1
	if not queue.is_empty():
		leave_t += 1
		if leave_t >= RELEASE_GAP:
			leave_t = 0
			var c: String = queue.pop_front()
			released.append(c)
			if p.stance == c:
				sim._wear("")
			sim.owned[c] = false
			sim.events.append({"type": "color_leaves", "color": c, "n": released.size(), "of": colors,
				"pos": Vector2(p.x, p.y - 28.0)})
		return
	# the last has gone: it closes its eyes and smiles, then it goes into the first color to bloom
	leave_t += 1
	if leave_t == 1:
		sim.events.append({"type": "keeper_smiles", "pos": Vector2(f.x, f.y - 76.0)})
	if leave_t == SMILE + 1 and not kit.is_empty():
		_open()
	if first != "" and leave_t > SMILE + OPEN:
		if leave_t == SMILE + OPEN + 1:
			from_facing = f.facing
			f.facing = heading
		f.x = lerpf(from_x, spot, clampf(float(leave_t - SMILE - OPEN) / float(WALK), 0.0, 1.0))
	if leave_t >= SMILE + FADE:
		_bloom()


## The first color to bloom opens: the first band of the bloom to come, waiting for it.
func _open() -> void:
	first = String(kit[0])
	from_x = keeper.x
	from_facing = keeper.facing
	heading = -1 if sim.iris.x >= from_x else 1
	spot = clampf(from_x + GO * float(heading), minf(from_x, float(arena[0]) + 40.0), maxf(from_x, float(arena[1]) - 40.0))
	sim.events.append({"type": "first_color", "color": first, "pos": Vector2(spot, keeper.y - 50.0)})


## How far it has gone into the first color, for the picture: [the light open, the way walked, itself gone], each 0 to 1.
func going() -> Array:
	if mode != "release" or not queue.is_empty() or first == "":
		return [0.0, 0.0, 0.0]
	var n := float(leave_t - SMILE)
	return [clampf(n / OPEN, 0.0, 1.0), clampf((n - OPEN) / WALK, 0.0, 1.0), clampf((n - OPEN - WALK) / MELT, 0.0, 1.0)]


## (For looking at the endings.) The fight already won, and her beside the keeper: stay still and she releases, cut and she keeps it.
func skip_to_stand() -> void:
	skip = true
	sim.iris.x = keeper.x - 34.0
	sim.iris.y = sim.ground


func _bloom() -> void:
	ending = ending_for("release", colors)
	mode = "ended"
	t = 0
	sim.locked = Vector2(-1, -1)
	keeper.enter("gone")
	sim.events.append({"type": "bloom", "ending": ending, "colors": colors, "pos": Vector2(keeper.x, keeper.y - 60.0)})


func _keep() -> void:
	t += 1
	var p = sim.iris
	if t == 1:
		sim.events.append({"type": "keeper_falls", "pos": Vector2(keeper.x, keeper.y - 60.0)})
	if t == KEEP_FRAMES:
		allow_kill = true
		sim._kill(keeper)
		allow_kill = false
		ending = ending_for("keep", colors)
		mode = "ended"
		t = 0
		sim.events.append({"type": "keeper_ending", "ending": ending, "pos": Vector2(p.x, p.y - 40.0)})


func _finish() -> void:
	var p = sim.iris
	sim.done = true
	p.vx = 0.0
	p.enter("end")
	sim.events.append({"type": "ending", "id": ending, "colors": colors})
