class_name FoeArt
extends RefCounted
## The foes of the other worlds, each one baked as a sheet in its world's own color by
## docs/studio/tools/bake-foes.js (art/foe_<name>.png). This picks the frame a foe's state asks for, gives each
## world its own way of standing and going, and draws over the sprite what leaves the body: a jet, a strip of
## cloth, smoke, drips, stars and the Sanctum's lenses. Nothing here blinks and the cue is always the weapon.

const Colors := preload("res://colors.gd")
const Sim := preload("res://sim.gd")

## The worlds whose husks are their own people and not Gray Hollow's (the husk's rules, another figure).
const HUSK_WORLDS := ["blue", "vermilion", "amber", "lime", "teal", "indigo", "magenta"]

const WORLD := {"pike": "red", "bulwark": "red", "hookman": "red", "dropper": "red", "scrambler": "red", "warden": "red", "lieutenant": "red",
	"stitcher": "purple", "bandager": "purple", "gurney": "purple", "drop": "purple", "clot": "purple", "matron": "purple",
	"thorn": "green", "creeper": "green", "sporecap": "green", "gardener": "green",
	"mourner": "blue", "pallbearer": "blue", "weeper": "blue", "hearthwarden": "orange", "tender": "orange", "hearth_hound": "orange", "bellows": "orange",
	"foreman": "vermilion", "curator": "amber", "groundskeeper": "lime", "harbormaster": "teal", "astronomer": "indigo",
	"impresario": "magenta", "mannequin": "magenta",
	"acolyte": "yellow", "cog": "yellow", "lenseye": "yellow", "moth": "yellow", "vigil": "yellow"}

## The kinds that wear their world's trouble over them and have fever rising off them.
const FEVERED := ["stitcher", "matron", "bandager"]

## Ticks a walking frame is held: a march, a waddle, never still, adrift.
const PACE := {"red": 6, "purple": 7, "green": 9, "blue": 10, "orange": 8, "vermilion": 8, "amber": 8, "lime": 4, "teal": 7,
	"indigo": 9, "magenta": 6, "yellow": 8}


static func world_of(kind: String, stage := "") -> String:
	return stage if kind == "husk" else String(WORLD.get(kind, ""))


## The atlas entry a foe is drawn from, or "" if it is not one of these.
static func sheet_of(kind: String, stage := "") -> String:
	if kind == "husk":
		return "foe_husk_" + stage if HUSK_WORLDS.has(stage) else ""
	return "foe_" + kind if WORLD.has(kind) else ""


## A place in one of the sheet's animations, `p` of the way through it.
static func _at(anim: Dictionary, name: String, p: float) -> int:
	var run: Array = anim[name]
	return int(run[0]) + clampi(int(p * float(run[1])), 0, int(run[1]) - 1)


static func _cycle(anim: Dictionary, name: String, k: int) -> int:
	var run: Array = anim[name]
	return int(run[0]) + posmod(k, int(run[1]))


## The frame of its sheet a foe shows now.
static func frame_of(d: Dictionary, f: Sim.Foe, tick: int, stage := "") -> int:
	var a: Dictionary = d.anim
	var spec := f.spec
	var t := float(f.t)
	var clock := tick + int(f.home)      # no two of them move in step
	match f.state:
		"halo_windup", "halo_recover", "beam_recover", "fire":
			# the Vigil Keeper's raised staff is its slam, and its open plates are when it can be cut: the halo and
			# the beam show neither (their cues are the rings drawn over it)
			return _cycle(a, "rest", clock / 14)
		"windup", "drop_tell", "tell", "toss_tell", "slam_windup", "flare":
			# up quickly and held there, so the blow to come can be read
			var key: String = {"drop_tell": "tell", "tell": "tell", "toss_tell": "toss_tell"}.get(f.state, "windup")
			return _at(a, "windup", t / maxf(float(spec.get(key, 21)) * 0.6, 1.0))
		"again":
			return _at(a, "windup", 0.4 + t / maxf(float(spec.get("again", 20)), 1.0))
		"strike", "toss", "slam", "beam", "crush":
			return _at(a, "strike", t / 8.0)
		"fall":
			return _at(a, "strike", 0.0)
		"charge":
			return _cycle(a, "walk", f.t / 3)
		"recover", "toss_recover":
			return _at(a, "recover", t / maxf(float(spec.get("toss_recover" if f.state == "toss_recover" else "recovery", 20)), 1.0))
		"skid":
			return _at(a, "recover", t / maxf(float(spec.get("skid", 30)), 1.0))
		"slam_recover":
			# the Vigil Keeper's plates stand open for a while after a slam
			if f.t <= int(spec.get("open", 0)):
				return _at(a, "stagger", t / 16.0)
		"stagger", "reel":
			return _at(a, "stagger", t / 16.0)
		"hit":
			return _at(a, "stagger", t / maxf(float(spec.get("hit_stun", 14)), 1.0))
		"launched":
			return _cycle(a, "launch", tick / 4)
		"downed":
			# down, lying, and up again the way it fell
			var up := clampf((t - (Sim.DOWNED - 10.0)) / 10.0, 0.0, 1.0)
			return _at(a, "die", minf(0.6 + t / 12.0, 1.0) - up)
		"dead":
			return _at(a, "die", t / maxf(float(spec.get("die", 40)) * 0.6, 1.0))
	if f.kind == "moth":
		return _cycle(a, "walk", clock / 3)
	if f.kind == "cog" and not f.awake:
		return _cycle(a, "rest", 0)
	if f.moving:
		return _cycle(a, "walk", clock / int(PACE.get(world_of(f.kind, stage), 7)))
	return _cycle(a, "rest", clock / 14)


## Each world's way of standing and going, in whole pixels off where the rules have the foe.
static func sway(f: Sim.Foe, stage: String, tick: int) -> Vector2:
	if f.state != "idle" and f.state != "approach":
		return Vector2.ZERO
	var t := float(tick + int(f.home))
	match world_of(f.kind, stage):
		"blue":
			return Vector2(roundf(sin(t / 34.0) * 2.0), 0.0)                   # swaying with a tide
		"purple":
			return Vector2(roundf(sin(t * 1.9)) if int(t) % 110 < 24 else 0.0, 0.0)  # a shiver that comes and goes
		"green":
			return Vector2(roundf(sin(t / 46.0)), 0.0)                         # creaking like a bough
		"lime":
			return Vector2(0.0, -roundf(absf(sin(t / 9.0)) * (5.0 if f.moving else 1.5)))  # never still
		"teal":
			return Vector2(roundf(sin(t / 15.0) * 2.0), 0.0)                   # a deck under it that is not there
		"indigo":
			return Vector2(0.0, roundf(sin(t / 26.0) * 2.0))                   # adrift
		"magenta":
			return Vector2(roundf(sin(t / 20.0) * 1.5), 0.0)                   # playing to the house
	return Vector2.ZERO


## What leaves the body, over the sprite.
static func paint_effects(m, c: CanvasItem, f: Sim.Foe) -> void:
	var sheet := sheet_of(f.kind, m.stage)
	if sheet == "" or f.state == "gone" or f.state == "dead" or f.state == "downed":
		return
	var world := world_of(f.kind, m.stage)
	var col := Colors.rgb(world)
	var rim := Color(col.lightened(0.55), 0.95)
	var eye := col.lightened(0.85)
	var d := float(f.facing)
	var tk: int = m.tick + int(f.home)
	var tall := float(f.spec.get("tall", 44.0))
	var at: Vector2 = m._screen(f.x, f.y)
	# where the weapon's head is and where the eyes are, on the frame it shows
	var mark_w: Vector2 = m._mark_world(f, Vector2(f.x, f.y - tall * 0.5))
	var mark: Vector2 = m._screen(mark_w.x, mark_w.y)
	var head := at + Vector2(0.0, -tall * 0.85)
	var pose: Array = m._foe_pose(f)
	if not pose.is_empty() and pose[0] == sheet:
		var e: Array = m.atlas.clips[sheet].eye[pose[1]]
		head = at + Vector2(d * float(e[0]), float(e[1]))
	var out := 1.0 if f.state == "strike" else (0.5 if f.state == "recover" else 0.0)
	if FEVERED.has(f.kind):
		# the fever still seeps through
		for k in 3:
			var rise := fmod(float(tk) * 0.25 + k * 9.0, 22.0)
			c.draw_rect(Rect2(at.x - 6.0 + k * 6.0, at.y - tall * 0.55 - rise, 1.0, 1.0), Color(eye, 1.0 - rise / 22.0))
	if f.kind in ["mourner", "pallbearer"] or (f.kind == "husk" and world == "blue"):
		for k in 3:
			var fall := fmod(float(tk) * 0.6 + k * 11.0, tall * 0.5)
			c.draw_rect(Rect2(at.x - 8.0 + k * 8.0, at.y - tall * 0.5 + fall, 1.0, 2.0), Color(rim, 0.8))
	match f.kind:
		"husk":
			if world == "teal":
				for k in 3:
					var rise := fmod(float(tk) * 0.15 + k * 4.0, 12.0)
					c.draw_rect(Rect2(head.x + d * (8.0 + rise * 0.4), head.y - rise, 1.0, 1.0), Color(rim, 1.0 - rise / 12.0))
		"weeper":
			for k in 3:
				var ty := fmod(float(tk) * 0.8 + k * 9.0, 28.0)
				c.draw_rect(Rect2(head.x - 3.0 + k * 3.0, head.y + 5.0 + ty, 1.0, 3.0), Color(eye, 1.0 - ty / 28.0))
		"astronomer":
			for k in 3:
				var a := float(m.tick) / 30.0 + k * TAU / 3.0
				_star(c, (at + Vector2(cos(a) * 20.0, -tall * 0.65 + sin(a) * 9.0)).round(), eye)
		"bandager":
			if out > 0.0:
				_strip(c, mark, d, 100.0 * out, tk, Color(0.92, 0.88, 0.95, 0.9))
		"creeper":
			if out > 0.0:
				var end := mark + Vector2(d * 96.0 * out, 2.0)
				c.draw_line(mark, end, col.darkened(0.4), 3.0)
				c.draw_line(mark, end, rim, 1.0)
		"sporecap":
			if f.state == "strike":
				for k in 6:
					var jx := at.x + d * (18.0 + k * 16.0)
					c.draw_circle(Vector2(jx, at.y - tall * 0.6 + sin(float(k) + float(tk) / 3.0) * 3.0), 3.0 - k * 0.3, Color(eye, 0.7))
		"bellows":
			if f.state == "strike":
				for k in 7:
					_flame(c, mark + Vector2(d * (6.0 + k * 15.0), 4.0), 8.0 - k * 0.6, tk + k * 3)
		"curator":
			if f.state == "strike":
				c.draw_rect(Rect2(mark.x - 1.0, mark.y + 4.0, 2.0, maxf(at.y - mark.y - 4.0, 0.0)), Color(col, 0.9))
		"hearthwarden":
			# the coals in its chest flare with the cue, and go dull when what feeds them is cut
			var core := at + Vector2(0.0, -48.0)
			var heat := 0.25 + 0.15 * sin(float(tk) / 10.0) + (0.3 if f.state in ["windup", "again", "strike"] else 0.0)
			if f.fed_cut:
				c.draw_circle(core, 7.0, Color(col.darkened(0.8), 0.75))
			else:
				c.draw_circle(core, 6.0, Color(col.lightened(0.4), heat))
				for k in 3:
					c.draw_line(core + Vector2(-4.0 + k * 4.0, -10.0), core + Vector2(-4.0 + k * 4.0 + sin(float(tk) / 5.0 + k) * 2.0, -15.0 - k % 2 * 3.0), Color(col.lightened(0.3), heat), 1.0)
		"acolyte", "cog", "lenseye", "moth", "vigil":
			_sanctum(m, c, f, at, mark, head)


## The Golden Sanctum's cues and lamps.
static func _sanctum(m, c: CanvasItem, f: Sim.Foe, at: Vector2, mark: Vector2, head: Vector2) -> void:
	var pale: Color = m.PALE_YELLOW
	var ink: Color = m.INK_YELLOW
	if f.dazzle > 0 and f.kind != "moth" and f.kind != "lenseye":
		c.draw_rect(Rect2(head.x - 3.0, head.y - 1.0, 7.0, 2.0), ink)     # blinded: its eye is out
	match f.kind:
		"acolyte":
			if f.state in ["windup", "strike"]:
				# the censer swung out on its chain, ringed in ink
				c.draw_arc(mark, 5.0, 0.0, TAU, 14, ink, 1.0)
		"cog":
			if f.awake and f.state == "windup":
				# steam: a ring that opens behind it, the cue for its blow
				var puff := clampf(float(f.t) / 18.0, 0.0, 1.0)
				var from := at + Vector2(-f.facing * 16.0, -float(f.spec.tall) + 6.0)
				c.draw_arc(from, 2.0 + 4.0 * puff, 0.0, TAU, 14, Color(ink, 0.9), 3.0)
				c.draw_arc(from, 2.0 + 4.0 * puff, 0.0, TAU, 14, pale, 1.0)
		"lenseye":
			if f.state == "flare" or f.state == "beam":
				# the ring closes in on the eye over the frames it takes, steadily
				var mid := at - Vector2(0.0, float(f.spec.tall) * 0.5)
				var grow := 1.0 - clampf(float(f.t) / float(Sim.CUE), 0.0, 1.0) if f.state == "flare" else 0.0
				c.draw_arc(mid, 12.0 + 9.0 * grow, 0.0, TAU, 28, Color(ink, 0.9), 3.0)
				c.draw_arc(mid, 12.0 + 9.0 * grow, 0.0, TAU, 28, pale, 1.0)
		"vigil":
			var open: bool = f.state == "stagger" or f.state == "reel" or (f.state == "slam_recover" and f.t <= int(f.spec.open))
			var chest := at - Vector2(0.0, Sim.VIGIL_CHEST)
			var crown := at - Vector2(0.0, Sim.VIGIL_CROWN)
			if f.state == "fire":
				var shot: Dictionary = m.game.vigil_shot(f)
				if not shot.is_empty() and int(shot.eta) > 0:
					var grow := 1.0 - float(shot.eta) / float(Sim.CUE)
					c.draw_arc(chest, 6.0 + 9.0 * grow, 0.0, TAU, 24, Color(1.0, 0.94, 0.55, 0.9), 1.0)
			if open:
				# the crown lens, bright while it can be cut
				c.draw_circle(crown, 4.0, Color(1.0, 1.0, 0.85))
				c.draw_arc(crown, 7.0, 0.0, TAU, 16, Color(1.0, 0.9, 0.5, 0.8), 1.0)
			if f.state == "slam_windup" or f.state == "slam":
				c.draw_circle(mark, 3.0, Color(1.0, 0.97, 0.7))
			if f.state == "halo_windup":
				c.draw_arc(at + Vector2(f.facing * 20.0, -44.0), 7.0, 0.0, TAU, 16, Color(1.0, 0.92, 0.5), 2.0)


## A length of cloth let go, running out ahead.
static func _strip(c: CanvasItem, from: Vector2, d: float, length: float, tk: int, ink: Color) -> void:
	var prev := from
	for k in range(1, 2 + int(length / 8.0)):
		var pt := from + Vector2(d * minf(float(k) * 8.0, length), sin(float(k) * 0.9 + float(tk) / 6.0) * 3.0)
		c.draw_line(prev, pt, ink, 2.0)
		prev = pt


static func _flame(c: CanvasItem, at: Vector2, size: float, tk: int) -> void:
	var sway_x := sin(float(tk) / 5.0) * 1.5
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(-size * 0.6, 0.0), at + Vector2(sway_x, -size * 1.4), at + Vector2(size * 0.6, 0.0), at + Vector2(0.0, size * 0.3)]), Color(1.0, 0.62, 0.1))
	c.draw_circle(at, maxf(size * 0.3, 1.0), Color(1.0, 0.92, 0.55))


static func _star(c: CanvasItem, at: Vector2, col: Color) -> void:
	c.draw_rect(Rect2(at.x - 2.0, at.y, 5.0, 1.0), col)
	c.draw_rect(Rect2(at.x, at.y - 2.0, 1.0, 5.0), col)
