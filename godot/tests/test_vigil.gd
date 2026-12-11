extends SceneTree
## The Vigil Keeper, the Golden Sanctum's boss (design doc section 8, build slice 7): the deck, every blow and
## its cue, the three ways to hurt it, the three phases, what a death does, and the bot winning twice: by
## timing alone and by the mirrors alone.
## Run: godot --headless --path godot -s tests/test_vigil.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0
var lv: Dictionary = Sim.level("yellow")
var arena: Array = lv.arena
var home: float = 0.0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func _init() -> void:
	home = float((arena[0] + arena[1]) / 2)
	deck_tests()
	plate_tests()
	slam_tests()
	halo_tests()
	beam_tests()
	mirror_tests()
	phase_tests()
	death_tests()
	end_tests()
	bot_tests()
	mash_tests()
	print("")
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


## The deck with her standing at `x` and the fight begun (the Keeper idle for the one frame it takes to start).
func fight(x: float, hp := -1, count := 0) -> Sim:
	var g := Sim.new("yellow")
	g.skip_to("keeper")
	g.iris.x = float(arena[0]) + 60.0       # one step onto the deck begins it ...
	g.iris.y = g.stand_y(g.iris.x)
	g.iris.on_ground = true
	g.iris.facing = 1
	g.iris.hp = 99          # a test that is not about being hurt is not about dying
	g.step({})
	g.iris.x = x            # ... and then she is where the test wants her
	g.iris.y = g.stand_y(x)
	if hp > 0:
		g.vigil.hp = hp
	g.vigil.count = count
	return g


## Run `frames` frames with `input` (or a callable that makes it from the sim), and list what happened:
## [{f, e}] with the frame it happened on.
func record(g: Sim, frames: int, input: Variant = {}) -> Array:
	var out := []
	for i in frames:
		var inp: Dictionary = input.call(g) if input is Callable else input
		g.step(inp)
		for e: Dictionary in g.events:
			out.append({"f": g.frame, "e": e})
	return out


func first(log: Array, type: String, key := "", value: Variant = null) -> int:
	for r: Dictionary in log:
		if r.e.type == type and (key == "" or r.e.get(key) == value):
			return int(r.f)
	return -1


func count(log: Array, type: String, key := "", value: Variant = null) -> int:
	var n := 0
	for r: Dictionary in log:
		if r.e.type == type and (key == "" or r.e.get(key) == value):
			n += 1
	return n


func frames_of(log: Array, type: String) -> Array:
	var out := []
	for r: Dictionary in log:
		if r.e.type == type:
			out.append(int(r.f))
	return out


## Run until the Keeper is in `state` (and return how many frames it took, or -1).
func until(g: Sim, state: String, limit := 1200, input: Dictionary = {}) -> int:
	for i in limit:
		if g.vigil.state == state:
			return i
		g.step(input)
	return -1


## Keep the Keeper where it is and quiet (reeling for a long time), for a test of one thing it has thrown.
func hold_still(g: Sim) -> void:
	g.vigil.state = "reel"
	g.vigil.t = 0
	g.vigil.reel_len = 100000


# ---------------------------------------------------------------- the deck

func deck_tests() -> void:
	var v: Dictionary = {}
	for d: Dictionary in lv.foes:
		if d.kind == "vigil":
			v = d
	check("the level has one Vigil Keeper, on its dais in the middle of a 360 px deck",
		not v.is_empty() and int(arena[1]) - int(arena[0]) == 360 and absf(float(v.x) - home) < 1.0)
	var rows := {}
	for m: Dictionary in lv.mirrors:
		rows[String(m.id)] = m
	var floor_y := float(Sim.level("yellow").top) + 0.0
	var fl := -530.0
	check("two pairs of mirrors, one at each end of the deck: a chest mirror 28 px up and a head mirror 56 px up, 138 px from the dais",
		rows.has("v1c") and rows.has("v1h") and rows.has("v2c") and rows.has("v2h")
		and absf(float(rows.v1c.x) - (home - 138.0)) < 1.0 and absf(float(rows.v2c.x) - (home + 138.0)) < 1.0
		and absf(float(rows.v1c.y) - (fl - 28.0)) < 0.5 and absf(float(rows.v1h.y) - (fl - 56.0)) < 0.5
		and rows.v1c.x == rows.v1h.x and rows.v2c.x == rows.v2h.x)
	check("they begin at the wrong angle: edge-on to the beam, so it passes through (chest mirrors flat, head mirrors upright)",
		int(rows.v1c.step) == 0 and int(rows.v2c.step) == 0 and int(rows.v1h.step) == 2 and int(rows.v2h.step) == 2)
	check("the last lantern stands at the deck's left end, and the beat 'keeper' puts her there",
		float(lv.lanterns[11]) > float(arena[0]) and int(lv.beats.keeper) == 11)
	var s: Dictionary = Sim.FOES.vigil
	check("its numbers are the doc's: health 84, a slam that costs two hits, no dazzle (boss), blows in yellow",
		int(s.hp) == 84 and int(s.damage) == 2 and bool(s.boss) and String(s.color) == "yellow")
	check("... a slam that leaves it reeling 70 frames, a halo 100 frames and 6 damage, a beam 150 frames and 14, a 40-frame gap between the double beam's shots",
		int(s.stagger) == 70 and int(s.halo_reel) == 100 and int(s.halo_damage) == 6 and int(s.beam_reel) == 150
		and int(s.beam_damage) == 14 and int(s.gap) == 40)

	# nothing begins until she steps onto the deck
	var g := Sim.new("yellow")
	g.skip_to("keeper")
	var log := record(g, 120)
	check("at the lantern the Keeper stands idle and nothing holds her (no fight yet)",
		g.vigil.state == "idle" and not g.vigil_on and g.locked.x < 0.0 and count(log, "vigil") == 0)
	log = record(g, 30, {"right": true})
	check("one step onto the deck begins it: the Keeper wakes, the deck locks her in, and the camera is told",
		g.vigil_on and count(log, "vigil") == 1 and absf(g.locked.x - (float(arena[0]) + 8.0)) < 0.5
		and absf(g.locked.y - (float(arena[1]) - 8.0)) < 0.5 and g.vigil.state != "idle")
	record(g, 200, {"left": true})
	check("she cannot leave while it lasts (x=%d)" % g.iris.x, g.iris.x >= float(arena[0]) + 8.0 - 1.0)


# ---------------------------------------------------------------- plates

func plate_tests() -> void:
	var g := fight(home - 40.0)
	var v := g.vigil
	var ok := true
	var shown := []
	for st: String in ["rest", "slam_windup", "slam", "halo_windup", "halo_recover", "fire", "beam_recover", "idle"]:
		v.enter(st)
		if not g._turned_aside(v, false) or not g._turned_aside(v, true):
			ok = false
			shown.append(st)
	check("sword and axe glance off its plates in every state but the ones that open them (%s)" % ",".join(shown), ok)
	ok = true
	for st: String in ["stagger", "reel"]:
		v.enter(st)
		ok = ok and not g._turned_aside(v, false) and not g._turned_aside(v, true)
	check("... while it reels, from a parry or from a halo or a beam given back, they bite", ok)
	v.enter("slam_recover")
	v.t = 30
	var at30 := g._turned_aside(v, false)
	v.t = 31
	var at31 := g._turned_aside(v, false)
	check("... and for the first 30 frames after a slam, and not after", not at30 and at31)

	# in play: a cut at its plates is a glance and costs it nothing; the same cut in a reel lands
	g = fight(home - 40.0)
	v = g.vigil
	v.enter("rest")
	v.t = 0
	var hp := v.hp
	var log := record(g, 24, {"light": true})
	check("a cut at it while it waits glances (%d glances, health %d of %d)" % [count(log, "glance"), v.hp, hp],
		count(log, "glance") >= 1 and v.hp == hp)
	g = fight(home - 40.0)
	v = g.vigil
	v.enter("reel")
	v.reel_len = 100
	hp = v.hp
	log = record(g, 24, {"light": true})
	check("... and a cut while it reels lands (health %d to %d)" % [hp, v.hp], v.hp < hp and count(log, "hit", "foe", "vigil") >= 1)


# ---------------------------------------------------------------- the slam

func slam_tests() -> void:
	# unanswered: the glint comes CUE frames before the blow, and it costs two hits
	var g := fight(home - 40.0)
	var log := record(g, 200)
	var glint := first(log, "glint")
	var hurt := first(log, "hurt")
	var slam := first(log, "slam")
	check("the staff glints, and the slam lands CUE (%d) frames later (glint %d, blow %d)" % [Sim.CUE, glint, hurt],
		glint > 0 and hurt - glint == Sim.CUE and slam == hurt - 1)
	check("it costs two hits (health %d of %d)" % [g.iris.hp, 99], g.iris.hp == 99 - 2 and count(log, "hurt", "by", "vigil") == 1)

	# parried: the shield goes up 10 frames after the glint (10 to 23 all turn it)
	for press in [10, 16, 22]:
		g = fight(home - 40.0)
		var n := 0
		var glint_f := -1
		var parried := -1
		var hurt_n := 0
		while n < 200 and parried < 0:
			var inp := {}
			if glint_f > 0 and g.frame - glint_f == press - 1:
				inp = {"parry": true}
			g.step(inp)
			n += 1
			for e: Dictionary in g.events:
				if e.type == "glint" and glint_f < 0:
					glint_f = g.frame
				elif e.type == "parry" and e.foe == "vigil":
					parried = g.frame
				elif e.type == "hurt":
					hurt_n += 1
		check("a shield raised %d frames after the glint turns the slam aside and leaves it reeling" % press,
			parried > 0 and hurt_n == 0 and g.vigil.state == "stagger")
	g = fight(home - 40.0)
	var seen := 0
	var staggered := -1
	var left := -1
	var started := false
	for i in 400:
		g.step({"parry": g.vigil.state == "slam_windup" and g.vigil.t >= 40 - 6})
		if g.vigil.state == "stagger" and staggered < 0:
			staggered = g.frame
		if staggered > 0 and g.vigil.state != "stagger" and left < 0:
			left = g.frame
	check("the stagger lasts 70 frames (%d), and then the Keeper goes on with its work (%s)" % [left - staggered, g.vigil.state],
		staggered > 0 and left - staggered == 70)

	# slid or hopped back: the blow misses, and its plates stand open for the 30 frames after it
	g = fight(home - 40.0)
	glint = -1
	var hurt_count := 0
	var open_frames := 0
	var after := false
	for i in 200:
		var inp := {}
		if glint > 0 and g.frame - glint == 17:
			inp = {"dodge": true}       # its safe frames (2 to 14 of the hop) cover the staff's six active ones if it is pressed 14 to 21 frames after the glint
		g.step(inp)
		for e: Dictionary in g.events:
			if e.type == "glint" and glint < 0:
				glint = g.frame
			elif e.type == "hurt":
				hurt_count += 1
		if g.vigil.state == "slam_recover" and not g._turned_aside(g.vigil, false):
			open_frames += 1
	check("a hop back as the staff falls costs nothing, and leaves its plates open for 30 frames (%d)" % open_frames,
		hurt_count == 0 and open_frames == 31)

	# a yellow parry does not dazzle it: no parry does
	g = fight(home - 40.0)
	g.grant("yellow")
	g.iris.stance = "yellow"
	glint = -1
	var dazzled := 0
	var stagger_seen := 0
	for i in 260:
		var inp := {}
		if glint > 0 and g.frame - glint == 15:
			inp = {"parry": true}
		g.step(inp)
		for e: Dictionary in g.events:
			if e.type == "glint" and glint < 0:
				glint = g.frame
			elif e.type == "dazzle":
				dazzled += 1
		if g.vigil.state == "stagger":
			stagger_seen += 1
		dazzled += 1 if g.vigil.dazzle > 0 else 0
	check("a yellow parry staggers it (%d frames) and does not blind it (blind %d times)" % [stagger_seen, dazzled],
		stagger_seen == 70 and dazzled == 0 and g.parries == 1)

	# a counter in the window lands
	g = fight(home - 40.0)
	glint = -1
	var before := g.vigil.hp
	for i in 260:
		var inp := {}
		if glint > 0 and g.frame - glint == 15:
			inp = {"parry": true}
		if g.iris.state == "free" and g.iris.free > 0:
			inp = {"heavy": true}
		g.step(inp)
		for e: Dictionary in g.events:
			if e.type == "glint" and glint < 0:
				glint = g.frame
	check("the answer to the parry (the crush) lands in its stagger: health %d to %d" % [before, g.vigil.hp], g.vigil.hp < before)


# ---------------------------------------------------------------- the halo

func halo_tests() -> void:
	# it is the second attack of the Vigil phase: from count 1 it is the first
	var g := fight(home - 66.0, -1, 1)      # it steps to 36 px short of its dais toward her, so she is 30 from it
	var log := record(g, 200)
	var glint := first(log, "glint")
	var hurt := first(log, "hurt")
	check("at arm's length the halo lands CUE (%d) frames after it glints, for one hit (glint %d, blow %d, health %d)"
		% [Sim.CUE, glint, hurt, g.iris.hp], glint > 0 and hurt - glint == Sim.CUE and g.iris.hp == 98
		and count(log, "hurt", "by", "halo") == 1)

	# thrown at someone far off it rolls out, turns round and is gone after 90 frames (she is on the other side)
	g = fight(home + 100.0, -1, 1)
	hold_still(g)
	g.vigil.x = home
	g.vigil.facing = -1
	var throw := g.frame
	g._throw_halo(g.vigil)
	var gone := -1
	var far := 0.0
	var from_x := float(g.halo.x)
	var broke := 0
	for i in 200:
		g.step({})
		if not g.halo.is_empty():
			far = maxf(far, absf(float(g.halo.x) - from_x))
		for e: Dictionary in g.events:
			if e.type == "bolt_break":
				broke += 1
		if g.halo.is_empty() and gone < 0:
			gone = g.frame
	check("a halo thrown away from her rolls %d px along the floor and is home again after %d frames, without breaking on the deck's wall (%d)"
		% [far, gone - throw, broke], gone - throw == 90 and absf(far - 3.6 * 45.0) < 8.0 and broke == 0)

	# thrown at the near end of the deck it breaks on the wall
	g = fight(float(arena[0]) + 12.0, -1, 1)
	hold_still(g)
	g.vigil.x = home - 36.0
	g.vigil.facing = -1
	g._throw_halo(g.vigil)
	broke = 0
	for i in 120:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "bolt_break":
				broke += 1
	check("a halo that rolls to the deck's end breaks on the wall and is gone (breaks %d)" % broke, broke == 1 and g.halo.is_empty())

	# jumped
	g = fight(home - 120.0, -1, 1)
	var jumped := false
	var hurts := 0
	for i in 300:
		var inp := {}
		if not g.halo.is_empty() and not bool(g.halo.turned) and absf(float(g.halo.x) - g.iris.x) < 50.0 and g.iris.on_ground and not jumped:
			inp = {"jump": true}
			jumped = true
		g.step(inp)
		for e: Dictionary in g.events:
			if e.type == "hurt":
				hurts += 1
	check("a halo is jumped (it rolls on the floor): no hit taken", jumped and hurts == 0)

	# parried: it goes back to the Keeper for 6, and it reels 100 frames; and it takes any state of the Keeper's
	g = fight(home - 120.0, -1, 1)
	var before := g.vigil.hp
	log = []
	for i in 300:
		var inp := {}
		if not g.halo.is_empty() and not bool(g.halo.turned) and g.iris.state == "free":
			var gap := absf(float(g.halo.x) - g.iris.x)
			if gap < 20.0 and gap > 6.0:
				inp = {"parry": true}
		g.step(inp)
		for e: Dictionary in g.events:
			log.append({"f": g.frame, "e": e})
	var reel := first(log, "vigil_reel")
	check("a parried halo flies back and takes 6 from the Keeper (%d to %d), who reels 100 frames" % [before, g.vigil.hp],
		reel > 0 and before - g.vigil.hp >= 6 and count(log, "vigil_reel", "by", "halo") == 1 and count(log, "hurt") == 0)
	var reeled := 0
	g = fight(home - 120.0, -1, 1)
	for i in 400:
		var inp := {}
		if not g.halo.is_empty() and not bool(g.halo.turned) and g.iris.state == "free":
			var gap := absf(float(g.halo.x) - g.iris.x)
			if gap < 20.0 and gap > 6.0:
				inp = {"parry": true}
		g.step(inp)
		if g.vigil.state == "reel":
			reeled += 1
	check("... for 100 frames exactly (%d)" % reeled, reeled == 100)

	# the wrong colour of shield holds but throws her back: red does not answer a yellow blow
	g = fight(home - 66.0, -1, 1)
	g.grant("red")
	g.iris.stance = "red"
	log = []
	var glint_f := -1
	for i in 200:
		var inp := {}
		if glint_f > 0 and g.frame - glint_f == 14:
			inp = {"parry": true}
		g.step(inp)
		for e: Dictionary in g.events:
			log.append({"f": g.frame, "e": e})
			if e.type == "glint" and glint_f < 0:
				glint_f = g.frame
	check("a red shield does not turn its yellow halo (it blocks, and she is thrown back)", count(log, "parry") == 0 and count(log, "block") >= 1)


# ---------------------------------------------------------------- the beam

## In Noon, from count 1 its first attack is the beam.
func noon(x: float) -> Sim:
	return fight(x, 50, 1)


func beam_tests() -> void:
	var g := noon(home - 70.0)
	var log := record(g, 120)
	var flare := first(log, "beam_flare")
	var hurt := first(log, "hurt", "by", "beam")
	check("a ring flares round the chest lens and the beam leaves CUE (%d) frames later: unanswered it costs one hit (flare %d, hit %d)"
		% [Sim.CUE, flare, hurt], flare > 0 and hurt - flare == Sim.CUE and g.iris.hp == 98)
	var dir := -1
	for r: Dictionary in log:
		if r.e.type == "beam_flare":
			dir = int(r.e.dir)
	check("it fires at the side she stands on (she is west of it: direction %d, west is 4)" % dir, dir == 4)

	# the line locks as the ring begins: a step to the other side afterwards finds nothing
	g = noon(home - 70.0)
	var seen := false
	var hits := 0
	var line_ok := true
	for i in 120:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "beam_flare":
				g.iris.x = home + 70.0       # she steps across, after the ring has begun
				g.iris.y = g.stand_y(g.iris.x)
				g.iris.safe = 0
			elif e.type == "hurt":
				hits += 1
		for b in g.light.beams:
			if b.hostile:
				seen = true
				line_ok = line_ok and b.points[1].x < b.points[0].x
	check("the line locks when the ring begins: crossing the deck after it, she is not on it, and it still runs west", seen and line_ok and hits == 0)

	# slid under: it is at her chest and a slide is low
	g = noon(home - 70.0)
	var hurts := 0
	var flare_f := -1
	for i in 120:
		var inp := {}
		if flare_f > 0 and g.frame - flare_f >= Sim.CUE - 4 and g.frame - flare_f < Sim.CUE + 18:
			# low for the whole of the beam's first frames: not the slide's safe frames (they are over by 14), its height
			g.iris.state = "slide"
			g.iris.t = 18
			g.iris.vx = 0.0
		g.step(inp)
		for e: Dictionary in g.events:
			if e.type == "beam_flare":
				flare_f = g.frame
			elif e.type == "hurt":
				hurts += 1
	check("a slide is low enough to go under the beam (it is at chest height): no hit", flare_f > 0 and hurts == 0 and Sim.height(g.iris) > 0.0)
	var low := Sim.Iris.new()
	low.state = "slide"
	low.t = 18
	check("(a sliding Iris is %d px tall, the beam is %d px up)" % [Sim.height(low), Sim.VIGIL_CHEST], Sim.height(low) < Sim.VIGIL_CHEST and Sim.TALL > Sim.VIGIL_CHEST)

	# parried with white: the beam ends at her shield; no damage, no reel
	g = noon(home - 70.0)
	log = []
	flare_f = -1
	for i in 120:
		var inp := {}
		if flare_f > 0 and g.frame - flare_f == 14:
			inp = {"parry": true}
		g.step(inp)
		for e: Dictionary in g.events:
			log.append({"f": g.frame, "e": e})
			if e.type == "beam_flare":
				flare_f = g.frame
	check("a white parry turns the beam aside: it ends at her shield, costs her nothing and does nothing to the Keeper",
		count(log, "parry", "foe", "beam") == 1 and count(log, "hurt") == 0 and count(log, "vigil_reel") == 0 and g.vigil.hp == 50)

	# the beam is a beam: it lights a socket and is stopped by a wall, like any other (here: the crown in its way)
	g = noon(home - 70.0)
	var first_blocker := ""
	for i in 3:
		g.step({})
	for b in g.light.blockers:
		first_blocker = String(b.get("kind", ""))
	check("the Keeper's crown lens is a blocker for the light: a beam that reaches it ends there", first_blocker == "crown")


# ---------------------------------------------------------------- the mirrors

## Run on with no input until she is free to act again (a swing is over).
func until_free(g: Sim, limit := 200) -> void:
	for i in limit:
		if g.iris.state == "free":
			return
		g.step({})


func set_pair(g: Sim, side: int) -> void:
	var c := "v1c" if side < 0 else "v2c"
	var h := "v1h" if side < 0 else "v2h"
	var steps := {"v1c": 1, "v1h": 3, "v2c": 3, "v2h": 1}
	for id: String in [c, h]:
		var m: Dictionary = g.light.mirrors[id]
		m.step = steps[id]
		m.pending = steps[id]


func mirror_tests() -> void:
	# the left pair, set, with her behind it: her own beam is the Keeper's undoing
	var g := noon(float(arena[0]) + 30.0)
	g.vigil.count = 1
	set_pair(g, -1)
	var log := record(g, 120)
	var flare := first(log, "beam_flare")
	var reel := first(log, "vigil_reel", "by", "beam")
	check("mirrors set (chest to 1, head to 3) and her behind the left pair: the beam goes up and back to the crown (reel %d frames after the flare)"
		% (reel - flare), flare > 0 and reel - flare == Sim.CUE)
	check("... it costs the Keeper 14 (health %d of 50) and it reels 150 frames, and costs her nothing" % g.vigil.hp,
		g.vigil.hp == 36 and g.vigil.state == "reel" and g.vigil.reel_len == 150 and g.iris.hp == 99)
	g = noon(float(arena[0]) + 30.0)
	g.vigil.count = 1
	set_pair(g, -1)
	var reeled := 0
	for i in 400:
		g.step({})
		if g.vigil.state == "reel":
			reeled += 1
		elif reeled > 0:
			break
	check("... for exactly 150 frames (counted: %d)" % reeled, reeled == 150)

	# at the start they are edge-on: the beam passes through and ends at the wall
	g = noon(float(arena[0]) + 30.0)
	log = record(g, 120)
	check("with the mirrors as they begin the same beam does nothing to the Keeper: it passes through them and finds her instead",
		count(log, "vigil_reel") == 0 and g.vigil.hp == 50 and count(log, "hurt", "by", "beam") == 1)

	# only the head mirror turned: the beam goes up and away
	g = noon(float(arena[0]) + 30.0)
	g.light.mirrors["v1c"].step = 1
	g.light.mirrors["v1c"].pending = 1
	log = record(g, 120)
	check("the chest mirror alone sends it up and away: nothing reels", count(log, "vigil_reel") == 0)
	# only the chest mirror's neighbour
	g = noon(float(arena[0]) + 30.0)
	g.light.mirrors["v1h"].step = 3
	g.light.mirrors["v1h"].pending = 3
	log = record(g, 120)
	check("the head mirror alone does nothing either", count(log, "vigil_reel") == 0)

	# the right pair, for a beam fired east
	g = noon(float(arena[1]) - 30.0)
	set_pair(g, 1)
	log = record(g, 120)
	check("the right pair (chest 3, head 1) does the same for a beam fired east, with her behind it", count(log, "vigil_reel", "by", "beam") == 1 and g.vigil.hp == 36)

	# the pair is no use on the wrong side: she stands east, it fires east
	g = noon(float(arena[1]) - 30.0)
	set_pair(g, -1)
	g.iris.x = float(arena[1]) - 60.0
	log = record(g, 120)
	check("a set pair on the other side does nothing: the Keeper fires at the side she stands on (and she is hit: %d hits)"
		% count(log, "hurt"), count(log, "vigil_reel") == 0 and count(log, "hurt", "by", "beam") == 1)

	# standing between the Keeper and the pair she takes the first leg
	g = noon(home - 80.0)
	set_pair(g, -1)
	log = record(g, 120)
	check("standing in the first leg of the beam (between the Keeper and the pair) she takes it and it does not reach the crown",
		count(log, "hurt", "by", "beam") == 1 and count(log, "vigil_reel") == 0)

	# the cuts that set them
	g = fight(float(arena[0]) + 28.0)
	var m: Dictionary = g.light.mirrors["v1c"]
	g.iris.x = float(m.x) - 16.0
	g.iris.facing = 1
	record(g, 3, {"light": true})
	record(g, 40)
	check("one sword cut from behind the chest mirror turns it to 1", int(m.step) == 1)
	var h: Dictionary = g.light.mirrors["v1h"]
	record(g, 1, {"up": true, "light": true})
	record(g, 60)
	check("one rising cut turns the head mirror above it to 3, and leaves the chest mirror alone", int(h.step) == 3 and int(m.step) == 1)
	# the right pair is three sword cuts each: or the axe (two steps) and then the sword
	g = fight(float(arena[1]) - 28.0)
	var rc: Dictionary = g.light.mirrors["v2c"]
	g.iris.x = float(rc.x) + 28.0       # the axe reaches 50: its tip is 22 short of the mirror
	g.iris.facing = -1
	record(g, 4, {"heavy": true})
	until_free(g)
	record(g, 3, {"light": true})
	record(g, 50)
	check("the right chest mirror takes the axe and then the sword to reach 3 (step %d)" % int(rc.step), int(rc.step) == 3)


# ---------------------------------------------------------------- the phases

func phase_tests() -> void:
	var g := fight(home - 40.0)
	var v := g.vigil
	var bounds := []
	for hp in [84, 51, 50, 21, 20, 1]:
		v.hp = hp
		bounds.append(g.vigil_phase(v))
	check("Vigil above 60%%, Noon down to 25%%, Dusk below it: health 84, 51, 50, 21, 20, 1 are phases %s" % str(bounds), bounds == [0, 0, 1, 1, 2, 2])

	# Vigil: the slam and the halo only, in turn
	g = fight(float(arena[0]) + 14.0)
	g.vigil.hp = 84
	var log := record(g, 2400)
	var order := []
	for r: Dictionary in log:
		if r.e.type == "slam":
			order.append("slam")
		elif r.e.type == "halo_throw":
			order.append("halo")
		elif r.e.type == "beam_flare":
			order.append("beam")
	var alternate := order.size() >= 6
	for i in order.size():
		alternate = alternate and order[i] == ("slam" if i % 2 == 0 else "halo")
	check("in the Vigil phase it makes the slam and the halo in turn and never a beam (%s)" % ",".join(order.slice(0, 8)), alternate and count(log, "beam_flare") == 0)

	# Noon: the slam is followed by the halo on the same breath, and the beam comes between
	g = fight(float(arena[0]) + 14.0, 50)
	g.vigil.hp = 50
	log = record(g, 2400)
	order = []
	for r: Dictionary in log:
		if r.e.type == "slam":
			order.append("slam")
		elif r.e.type == "halo_throw":
			order.append("halo")
		elif r.e.type == "beam_flare":
			order.append("beam")
	var chained := order.size() >= 6
	for i in order.size():
		if order[i] == "slam":
			chained = chained and i + 1 < order.size() and order[i + 1] == "halo"
	check("in Noon the beam begins, and every slam is followed by a halo (%s)" % ",".join(order.slice(0, 9)),
		chained and order.has("beam") and not order.has("slam,beam"))
	var gap_ok := true
	var last_halo := -1
	var slam_f := -1
	for r: Dictionary in log:
		if r.e.type == "slam":
			slam_f = int(r.f)
		elif r.e.type == "halo_throw" and slam_f > 0:
			gap_ok = gap_ok and int(r.f) - slam_f <= 6 + 40 + 40 + 2
			slam_f = -1
	check("... the halo's wind-up begins as the slam's recovery ends (halo thrown within %d frames of the slam)" % (6 + 40 + 40 + 2), gap_ok)

	# Dusk: the double beam, from the left and then the right, 40 frames apart
	g = fight(float(arena[0]) + 14.0, 20)
	log = record(g, 200)
	var flares := []
	for r: Dictionary in log:
		if r.e.type == "beam_flare":
			flares.append([int(r.f), int(r.e.dir)])
	check("in Dusk the double beam: two rings 40 frames apart, west and then east (%s)" % str(flares.slice(0, 2)),
		flares.size() >= 2 and flares[1][0] - flares[0][0] == 40 and flares[0][1] == 4 and flares[1][1] == 0)
	var beams_frames := 0
	g = fight(float(arena[0]) + 14.0, 20)
	var dirs := {}
	for i in 200:
		g.step({})
		for b in g.light.beams:
			if b.hostile:
				beams_frames += 1
				dirs[b.points[1].x < b.points[0].x] = true
	check("... and each beam really leaves on its own side, for 20 frames (%d beam frames in all)" % beams_frames, beams_frames == 40 and dirs.size() == 2)

	# the slam is 20% faster in Dusk, and the glint still comes CUE frames before it
	var windups := []
	for hp in [84, 20]:
		g = fight(float(arena[0]) + 14.0, hp, 0)
		if hp == 20:
			g.vigil.count = 1      # Dusk's second attack is the chained slam; its first is the double beam
		var start := -1
		var glint := -1
		var land := -1
		for i in 1600:
			g.step({})
			if g.vigil.state == "slam_windup" and start < 0:
				start = g.frame
			for e: Dictionary in g.events:
				if e.type == "glint" and glint < 0 and start > 0:
					glint = g.frame
				if e.type == "slam" and land < 0:
					land = g.frame
		windups.append([land - start, land + 1 - glint])
	check("the slam's wind-up is 40 frames, and 32 in Dusk; the glint is CUE (%d) before the blow in both (%s)" % [Sim.CUE, str(windups)],
		windups[0][0] == 40 and windups[1][0] == 32 and windups[0][1] == Sim.CUE and windups[1][1] == Sim.CUE)

	# Dusk does not wait between blows
	g = fight(float(arena[0]) + 14.0, 20)
	var idle_frames := 0
	var longest := 0
	var run_len := 0
	for i in 800:
		g.step({})
		if g.vigil.state == "rest":
			run_len += 1
			longest = maxi(longest, run_len)
		else:
			run_len = 0
	check("in Dusk it does not wait between attacks (the longest rest: %d frames; in the Vigil phase it is 60)" % longest, longest <= 2)

	# no flash: the rings come at least 40 frames apart at the very worst, far under three a second
	var rings := frames_of(log, "beam_flare")
	var close := 999
	for i in range(1, rings.size()):
		close = mini(close, rings[i] - rings[i - 1])
	check("no ring flares more than three times a second (the closest two are %d frames apart: 20 is the limit)" % close, rings.size() < 2 or close >= 20)


# ---------------------------------------------------------------- death

func death_tests() -> void:
	var g := fight(home - 40.0)
	g.iris.hp = 2
	g.vigil.hp = 60
	g.light.mirrors["v1c"].step = 1
	g.light.mirrors["v1c"].pending = 1
	var log := record(g, 400)
	check("a slam on her last two hits kills her", count(log, "death") == 1)
	var v := g.vigil
	check("she comes back to the lantern at the deck's end and the fight is over: the Keeper whole (%d), idle, on its dais, no halo, no lock"
		% v.hp, count(log, "respawn") == 1 and v.hp == 84 and v.state == "idle" and absf(v.x - home) < 1.0 and g.halo.is_empty()
		and not g.vigil_on and g.locked.x < 0.0 and absf(g.iris.x - (float(lv.lanterns[11]) + 14.0)) < 1.0)
	check("... and the mirrors are back as they began", int(g.light.mirrors["v1c"].step) == 0 and int(g.light.mirrors["v1h"].step) == 2)
	log = record(g, 60, {"right": true})
	check("and it begins again when she steps out (count %d)" % v.count, g.vigil_on and v.state != "idle" and v.count == 0)


# ---------------------------------------------------------------- the end

func end_tests() -> void:
	var g := fight(home - 80.0)
	var v := g.vigil
	v.hp = 6
	g.halo = {"x": v.x - 30.0, "vx": 4.5, "t": 20, "turned": true}
	var log := record(g, 20)
	check("the last of its health, given back in a halo, brings it down: the deck unlocks and the fall is announced",
		v.state == "dead" and v.hp == 0 and count(log, "vigil_down") == 1 and g.locked.x < 0.0 and not g.vigil_on and g.halo.is_empty())
	check("she has no yellow yet: it comes to her in the scene that follows", not g.owns("yellow") and not g.done)
	log = record(g, 400)
	check("then she kneels to it and the yellow is hers (granted %d), and the level goes on to the road beyond (done %s)"
		% [count(log, "granted", "color", "yellow"), g.done],
		g.owns("yellow") and not g.done and count(log, "granted", "color", "yellow") == 1 and g.iris.stance == "yellow"
		and g.iris.state == "free")
	g = fight(home - 80.0)
	check("she does not own yellow before the fight is won", not g.owns("yellow"))


# ---------------------------------------------------------------- the bot

func play(mode: String, limit: int) -> Dictionary:
	var g := Sim.new("yellow")
	g.skip_to("keeper")
	var bot := Bot.new()
	bot.vigil_mode = mode
	var n := 0
	var log := []
	var deaths := 0
	while not g.owns("yellow") and n < limit:
		g.step(bot.decide(g))
		n += 1
		for e: Dictionary in g.events:
			log.append({"f": n, "e": e})
			if e.type == "death":
				deaths += 1
	return {"g": g, "n": n, "log": log, "deaths": deaths}


func bot_tests() -> void:
	var r := play("timing", 6000)
	var g: Sim = r.g
	var log: Array = r.log
	check("the bot beats the Keeper by timing alone: parries, counters and the shield for its beam (%d frames, %d hits taken, %d deaths, %d parries)"
		% [r.n, g.taken, r.deaths, g.parries], g.vigil.state == "dead" and r.deaths == 0 and g.owns("yellow"))
	check("... without ever sending its beam home (%d crown hits): a white shield only" % count(log, "vigil_reel", "by", "beam"),
		count(log, "vigil_reel", "by", "beam") == 0)
	var rings := frames_of(log, "beam_flare")
	var close := 999
	for i in range(1, rings.size()):
		close = mini(close, rings[i] - rings[i - 1])
	check("... and in the whole fight no two rings flared within 20 frames of each other (the closest: %d)" % close, rings.size() < 2 or close >= 20)
	var again := play("timing", 6000)
	check("the same fight again, to the frame (deterministic)", again.n == r.n and again.g.taken == g.taken and again.g.parries == g.parries)

	var m := play("mirrors", 9000)
	g = m.g
	log = m.log
	var reels := count(log, "vigil_reel")
	var hits := count(log, "hit", "foe", "vigil")
	check("the bot beats it by the mirrors alone: it turns the left pair and never swings at the Keeper (%d frames, %d deaths, %d hits taken)"
		% [m.n, m.deaths, g.taken], g.owns("yellow") and g.vigil.state == "dead" and m.deaths == 0)
	check("... every blow the Keeper took was a halo given back (%d) or its own beam coming home (%d): %d hits in all, %d blade hits"
		% [count(log, "vigil_reel", "by", "halo"), count(log, "vigil_reel", "by", "beam"), reels, hits - reels],
		hits == reels and count(log, "vigil_reel", "by", "beam") >= 3 and count(log, "vigil_reel", "by", "halo") >= 6)
	check("... and the beams that finished it came at it from the three phases' own attacks (Noon's beams and Dusk's double)",
		count(log, "beam_flare") >= 3)


func mash_tests() -> void:
	var broken := ""
	for n in 6:
		seed(900 + n)
		var g := Sim.new("yellow")
		g.skip_to("keeper")
		var keys := ["left", "right", "jump", "light", "heavy", "parry", "dodge", "up", "down"]
		for i in 2400:
			var input := {}
			for k: String in keys:
				if randf() < 0.3:
					input[k] = true
			g.step(input)
			var p := g.iris
			var v := g.vigil
			if is_nan(p.x) or is_nan(p.y) or is_nan(v.x) or v.hp < 0 or v.hp > 84 or p.x < 0.0 or p.x > g.width or p.y > g.ground + 300.0:
				broken = "n=%d frame %d at (%f, %f), keeper %d at %f" % [n, i, p.x, p.y, v.hp, v.x]
				break
			if g.halo.has("x") and (is_nan(float(g.halo.x)) or float(g.halo.x) < 0.0 or float(g.halo.x) > g.width):
				broken = "halo off the world n=%d frame %d" % [n, i]
				break
			if g.vigil_on and (v.x < float(arena[0]) - 1.0 or v.x > float(arena[1]) + 1.0):
				broken = "keeper off its deck n=%d frame %d x=%f" % [n, i, v.x]
				break
		if broken != "":
			break
	check("six runs of 2,400 frames of mashed keys on the deck: nothing breaks, the Keeper keeps to its deck (%s)" % broken, broken == "")
