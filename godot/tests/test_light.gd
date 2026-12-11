extends SceneTree
## The Golden Sanctum's light: the trace, the sockets, the mirrors, and the yellow stage's plumbing.
## Run: godot --headless --path godot -s tests/test_light.gd

const Sim := preload("res://sim.gd")
const Light := preload("res://light.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func run(g: Sim, frames: int, input: Dictionary = {}) -> void:
	for i in frames:
		g.step(input)


func saw(g: Sim, kind: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == kind:
			return true
	return false


## A light with an open floor 1000 px down and a world 4000 wide, so only what a test places stops a beam.
func open_room() -> Light:
	var l := Light.new()
	l.ground = 1000.0
	l.width = 4000.0
	return l


## The direction a beam takes off a mirror, worked out with vectors instead of the formula: reflect
## the beam's vector in the mirror's line and see which of the eight directions it is.
func reflected(d: int, step: int) -> int:
	var v: Vector2 = Light.DIRS[d]
	var line: Vector2 = Light.DIRS[step]
	var r := 2.0 * v.dot(line) * line - v
	for i in 8:
		if r.distance_to(Light.DIRS[i]) < 0.001:
			return i
	return -1


func reflection_tests() -> void:
	var bad := 0
	for d in 8:
		for step in 4:
			var want := reflected(d, step)
			var got := Light.reflect(d, step)
			if want != got:
				bad += 1
				print("      reflect d=%d step=%d: wanted %d, got %d" % [d, step, want, got])
	check("every direction against every mirror angle reflects as the vectors say (32 of 32)", bad == 0)
	# and the trace agrees with the formula, one mirror at a time
	bad = 0
	for d in 8:
		for step in 4:
			var l := open_room()
			var at := Vector2(1000, 500)
			l.add_mirror("m", at, step)
			var back: Vector2 = Light.DIRS[posmod(d + 4, 8)] * 100.0
			var b := l.trace(at + back, d, false, "t")
			var want := Light.reflect(d, step)
			var along: bool = d % 4 == step
			# a beam along the line passes through; any other leaves the pivot as the formula says
			var heading := d
			if not along:
				var out: Vector2 = b.points[b.points.size() - 1] - b.points[1]
				heading = -1
				for i in 8:
					if out.length() > 1.0 and out.normalized().distance_to(Light.DIRS[i]) < 0.001:
						heading = i
			if heading != want:
				bad += 1
				print("      trace d=%d step=%d: left heading %d, wanted %d" % [d, step, heading, want])
	check("a beam traced through a mirror leaves it the way the formula says (32 of 32)", bad == 0)
	var l := open_room()
	l.add_mirror("m", Vector2(1000, 500), 1)
	var b := l.trace(Vector2(900, 400), 1, false, "t")   # along the mirror's own line
	check("a beam running along a mirror's line passes through it", b.bounces == 0 and b.end_kind != "mirror"
		and b.points.size() == 2)


func beam_end_tests() -> void:
	var l := open_room()
	l.solids.append(Rect2(500, 400, 20, 200))
	var b := l.trace(Vector2(100, 500), 0, false, "t")
	check("a beam stops at a solid", b.end_kind == "solid" and is_equal_approx(b.points[-1].x, 500.0))
	l = open_room()
	b = l.trace(Vector2(100, 500), 0, false, "t")
	check("a beam runs out at 960 px", b.end_kind == "range" and is_equal_approx(b.points[-1].x, 100.0 + Light.BEAM_LEN))
	l = open_room()
	b = l.trace(Vector2(3500, 500), 0, false, "t")
	check("a beam stops at the edge of the world", b.end_kind == "edge" and is_equal_approx(b.points[-1].x, 4000.0))
	l = open_room()
	b = l.trace(Vector2(100, 500), 2, false, "t")
	check("a beam stops at the floor", b.end_kind == "solid" and is_equal_approx(b.points[-1].y, 1000.0))
	# a shutter is a wall while its socket is dark, and not while it is lit
	l = open_room()
	l.add_socket("s", Vector2(0, 0), 0)
	l.add_shutter("u", Rect2(500, 400, 4, 200), "s")
	b = l.trace(Vector2(100, 500), 0, false, "t")
	check("a beam stops at a shut shutter", b.end_kind == "shutter" and is_equal_approx(b.points[-1].x, 500.0))
	l.sockets.s.lit = true
	b = l.trace(Vector2(100, 500), 0, false, "t")
	check("... and goes through it once its socket is lit", b.end_kind == "range")
	# a lamp set into a wall is not stopped by that wall
	l = open_room()
	l.solids.append(Rect2(90, 400, 30, 200))
	b = l.trace(Vector2(100, 500), 0, false, "t")
	check("a beam that starts inside a wall ignores that wall", b.end_kind == "range")
	# eight mirrors in a row, each turning it back: it ends at the 8th bounce, and a closed loop ends
	l = open_room()
	l.add_mirror("a", Vector2(500, 500), 3)    # "/": east -> north
	l.add_mirror("b", Vector2(500, 460), 1)    # "\": north -> west
	l.add_mirror("c", Vector2(460, 460), 3)    # "/": west -> south
	l.add_mirror("d", Vector2(460, 500), 1)    # "\": south -> east, back to the start
	b = l.trace(Vector2(480, 500), 0, false, "t")
	check("a closed loop of four mirrors ends the beam on the 8th bounce, and harms nothing",
		b.end_kind == "bounces" and b.bounces == Light.MAX_BOUNCES)
	check("... and the trace of it is finite", b.points.size() <= Light.MAX_BOUNCES + 3)


func socket_tests() -> void:
	# a socket on a wall that looks west is lit by a beam traveling east into it, not by one from behind
	for case: Array in [["from its face", Vector2(100, 500), 0, true], ["from behind it", Vector2(900, 500), 4, false],
			["along its plate", Vector2(500, 900), 6, false]]:
		var l := open_room()
		l.add_socket("s", Vector2(500, 500), 4, "spark")   # face 4: it looks west
		l.add_lamp("l", case[1], int(case[2]), true)
		l.step()
		check("a socket is lit %s: %s" % [case[0], case[3]], l.is_lit("s") == bool(case[3]))
	# within one step of face-on lights it; two steps off does not
	for d in 8:
		var l := open_room()
		l.add_socket("s", Vector2(500, 500), 4, "spark")
		var origin: Vector2 = Vector2(500, 500) - Light.DIRS[d] * 100.0
		l.add_lamp("l", origin, d, true)
		l.step()
		var want := d == 0 or d == 1 or d == 7
		if l.is_lit("s") != want:
			check("a socket facing west is lit by a beam heading %d: %s" % [d, want], false)
	check("a socket lit within one step of face-on, and not beyond it", true)
	# two beams meeting one socket light it as one; nothing adds up
	var l := open_room()
	l.add_socket("s", Vector2(500, 500), 4, "spark")
	l.add_lamp("a", Vector2(100, 500), 0, true)
	l.add_lamp("b", Vector2(100, 600), 1, true)    # SE: not toward it
	l.add_lamp("c", Vector2(100, 400), 7, true)    # NE: not toward it
	l.step()
	check("a socket lit by one of several beams is simply lit", l.is_lit("s"))
	# a hostile beam is a beam: a lens-eye's line bent into a socket lights it (design doc, the Lenswalk)
	l = open_room()
	l.add_socket("s", Vector2(500, 500), 4, "spark")
	l.step([{"origin": Vector2(100, 500), "dir": 0, "hostile": true, "owner": "eye"}])
	check("a hostile beam that reaches a socket lights it", l.is_lit("s"))


func latch_tests() -> void:
	for kind: String in ["spark", "slow", "main"]:
		var l := open_room()
		l.add_socket("s", Vector2(500, 500), 4, kind)
		l.add_lamp("l", Vector2(100, 500), 0, true)
		l.step()
		check("a %s socket is lit by the beam" % kind, l.is_lit("s"))
		l.lamps[0].on = false
		var held := 0
		for i in 2000:
			l.step()
			if not l.is_lit("s"):
				break
			held += 1
		var want: int = 2000 if kind == "main" else int(Light.SOCKET_HOLD[kind])
		check("... and holds %s frames after the beam leaves (held %d)" % ["for good" if kind == "main" else str(want), held],
			held == want)
	# the hold starts again when the beam comes back
	var l := open_room()
	l.add_socket("s", Vector2(500, 500), 4, "spark")
	l.add_lamp("l", Vector2(100, 500), 0, true)
	l.step()
	l.lamps[0].on = false
	for i in 300:
		l.step()
	l.lamps[0].on = true
	l.step()
	l.lamps[0].on = false
	var held := 0
	while held < 1000:
		l.step()
		if not l.is_lit("s"):
			break
		held += 1
	check("a beam that comes back starts the hold again (held %d)" % held, held == 360)
	# lit and faded are told as events, once each
	l = open_room()
	l.add_socket("s", Vector2(500, 500), 4, "spark")
	l.add_lamp("l", Vector2(100, 500), 0, true)
	var lit_events := 0
	var fade_events := 0
	for i in 500:
		if i == 5:
			l.lamps[0].on = false
		l.step()
		for e: Dictionary in l.events:
			lit_events += int(e.type == "socket_lit")
			fade_events += int(e.type == "socket_fade")
		l.events = []
	check("one socket_lit and one socket_fade tell its life", lit_events == 1 and fade_events == 1)
	# a powered lamp fires only while its socket is lit, a frame behind it
	l = open_room()
	l.add_socket("s", Vector2(500, 500), 4, "spark")
	l.add_lamp("a", Vector2(100, 500), 0, true)
	l.add_lamp("b", Vector2(100, 700), 0, false, "s")
	l.add_socket("t", Vector2(500, 700), 4, "spark")
	l.step()
	check("a powered lamp is dark until its socket is lit", not l.is_lit("t"))
	l.step()
	check("... then fires, a frame behind the socket", l.is_lit("t"))
	# two lamps that power each other's sockets settle and stay settled
	l = open_room()
	l.add_socket("s1", Vector2(500, 500), 4, "slow")
	l.add_socket("s2", Vector2(500, 700), 4, "slow")
	l.add_lamp("a", Vector2(100, 500), 0, false, "s2")
	l.add_lamp("b", Vector2(100, 700), 0, false, "s1")
	for i in 100:
		l.step()
	check("two lamps that power each other's sockets stay dark, with no loop", not l.is_lit("s1") and not l.is_lit("s2"))


func mirror_turn_tests() -> void:
	var l := open_room()
	l.add_mirror("m", Vector2(500, 500), 0)
	var tip := Vector2(520, 500)
	check("a swing that reaches a mirror turns it", l.cut_turns_mirror(tip, 1))
	var frames := 0
	while int(l.mirrors.m.step) == 0 and frames < 100:
		l.step()
		frames += 1
	check("a sword cut turns it one step, after 12 frames (%d)" % frames, int(l.mirrors.m.step) == 1 and frames == Light.TURN_FRAMES)
	check("... and it ignores a second cut straight after", not l.cut_turns_mirror(tip, 1))
	for i in Light.TURN_FRAMES * 2:
		l.step()
	check("... until its deaf time is over", l.cut_turns_mirror(tip, 2))
	for i in Light.TURN_FRAMES:
		l.step()
	check("an axe swing turns it two steps (1 + 2 = 3)", int(l.mirrors.m.step) == 3)
	for i in Light.TURN_FRAMES * 2:
		l.step()
	l.cut_turns_mirror(tip, 2)
	for i in Light.TURN_FRAMES:
		l.step()
	check("four angles, so it wraps (3 + 2 = 1)", int(l.mirrors.m.step) == 1)
	# the nearest of two, and only one
	l = open_room()
	l.add_mirror("near", Vector2(500, 500), 0)
	l.add_mirror("far", Vector2(515, 500), 0)
	l.cut_turns_mirror(Vector2(510, 500), 1)
	for i in Light.TURN_FRAMES:
		l.step()
	check("one swing turns the nearest mirror and no other", int(l.mirrors.far.step) == 1 and int(l.mirrors.near.step) == 0)
	# out of reach
	l = open_room()
	l.add_mirror("m", Vector2(500, 500), 0)
	check("a swing out of reach turns nothing", not l.cut_turns_mirror(Vector2(500 + Light.MIRROR_REACH + 5.0, 500), 1))
	# the beam keeps its old angle while the mirror turns, and jumps at the end
	l = open_room()
	l.add_lamp("l", Vector2(400, 500), 0, true)
	l.add_mirror("m", Vector2(500, 500), 3)    # "/": the beam goes north
	l.step()
	var first: Light.Beam = l.beams[0]
	check("the beam bounces north off a '/' mirror", first.points.size() == 3 and first.points[2].y < 500.0)
	l.cut_turns_mirror(Vector2(500, 500), 1)   # to step 0: along the beam, which then passes through
	for i in Light.TURN_FRAMES - 1:
		l.step()
		first = l.beams[0]
		if first.points.size() != 3 or first.points[2].y >= 500.0:
			check("the beam does not move before the turn ends", false)
	l.step()
	first = l.beams[0]
	check("... and jumps to the new angle when it does (now straight on)", first.bounces == 0)
	# a seized mirror refuses until its socket is lit
	l = open_room()
	l.add_socket("s", Vector2(900, 500), 4, "spark")
	l.add_mirror("m", Vector2(500, 600), 0, "s")
	check("a seized mirror will not turn while its socket is dark", not l.cut_turns_mirror(Vector2(500, 600), 1))
	l.sockets.s.lit = true
	check("... and turns once it is lit", l.cut_turns_mirror(Vector2(500, 600), 1))
	# a death sends small sockets and mirrors back, and not a main lamp
	l = open_room()
	l.add_socket("a", Vector2(500, 500), 4, "spark")
	l.add_socket("b", Vector2(500, 600), 4, "main")
	l.add_lamp("x", Vector2(100, 500), 0, true)
	l.add_lamp("y", Vector2(100, 600), 0, true)
	l.add_mirror("m", Vector2(200, 300), 0)
	l.step()
	l.cut_turns_mirror(Vector2(200, 300), 1)
	for i in Light.TURN_FRAMES:
		l.step()
	l.reset_small()
	check("a death sends the small sockets and the mirrors back; a main lamp stays lit",
		not l.is_lit("a") and l.is_lit("b") and int(l.mirrors.m.step) == 0)


func stage_tests() -> void:
	var g := Sim.new("yellow_room")
	check("the yellow stage loads and a test can step it", g.light != null and g.stage == "yellow_room")
	run(g, 60)
	check("... with nobody in it to fight and nothing to tell", g.foes.size() == 2 and not g.done)
	check("yellow is not hers until it is given", not g.has_yellow)
	g.step({"yellow": true})
	check("so wearing it is refused", g.iris.stance == "" and saw(g, "locked"))
	g = Sim.new("yellow_room", {"has_yellow": true})
	check("a carried has_yellow is kept", g.has_yellow)
	g.step({"yellow": true})
	check("and then the yellow key puts yellow on", g.iris.stance == "yellow")
	for beat: String in Sim.YELLOW_BEATS:
		g = Sim.new("yellow_room")
		g.skip_to(beat)
		run(g, 10)
		check("skip_to(%s) starts in the middle and steps (has yellow: %s)" % [beat, g.has_yellow],
			g.iris.on_ground and g.has_yellow == (beat == "afterlight"))
	# the first beam of the debug room: a lamp, a transparent mirror, a floor socket
	g = Sim.new("yellow_room")
	run(g, 5)
	check("the debug room's lamp runs into its wall and lights nothing", not g.light.is_lit("s1"))
	g.iris.x = 180.0
	g.iris.y = 150.0
	g.iris.facing = 1
	run(g, 12)           # let her settle
	g.step({"light": true})
	check("a sword cut beside the mirror turns it (it begins to turn)", saw(g, "mirror_turn") and g.light.mirrors.m1.turning > 0)
	var lit_at := -1
	for i in 60:
		g.step()
		if saw(g, "socket_lit"):
			lit_at = i
			break
	check("... and when the turn ends the beam drops onto the socket and lights it (frame %d)" % lit_at,
		g.light.is_lit("s1") and lit_at >= 0)
	run(g, 40)
	check("... and the socket opens the gate that was stopping the lamp's beam", float(g.machines.list[0].open) == 1.0)
	# the axe turns it two: a vertical mirror, which sends the beam back
	g = Sim.new("yellow_room")
	g.iris.x = 170.0      # the axe reaches farther than the sword, so she stands farther back
	g.iris.y = 150.0
	g.iris.facing = 1
	run(g, 12)
	g.step({"heavy": true})
	run(g, 80)
	check("an axe swing beside the mirror turns it two steps", int(g.light.mirrors.m1.step) == 2)
	# the same inputs give the same state
	var a := Sim.new("yellow_room")
	var b := Sim.new("yellow_room")
	var seq := [{"light": true}, {}, {}, {"heavy": true}, {"dir": 1}, {}, {"light": true}]
	for i in 600:
		var inp: Dictionary = seq[i % seq.size()]
		a.step(inp)
		b.step(inp)
	var ha := [a.iris.x, a.iris.y, a.light.mirrors.m1.step, a.light.sockets.s1.timer, a.frame]
	var hb := [b.iris.x, b.iris.y, b.light.mirrors.m1.step, b.light.sockets.s1.timer, b.frame]
	check("the same inputs give the same state after 600 frames", ha == hb)


func mash_tests() -> void:
	var broken := ""
	for n in 8:
		seed(2000 + n)
		var g := Sim.new("yellow_room", {"has_yellow": true})
		g.iris.x = 150.0 + n * 20.0
		var keys_down := {}
		for i in 3000:
			if i % 20 == 0:
				keys_down = {"left": randf() < 0.3, "right": randf() < 0.6, "up": randf() < 0.2, "down": randf() < 0.2}
			var input := keys_down.duplicate()
			for key: String in ["jump", "light", "heavy", "parry", "dodge", "red", "yellow", "gray"]:
				input[key] = randf() < 0.06
			g.step(input)
			var m: Dictionary = g.light.mirrors.m1
			if int(m.step) < 0 or int(m.step) > 3 or int(m.turning) < 0 or int(m.turning) > Light.TURN_FRAMES:
				broken = "mirror out of range at %d" % i
			elif g.iris.x < 0.0 or g.iris.x > g.width:
				broken = "left the stage at %d" % i
		if broken != "":
			break
	check("8 runs of mashed keys in the yellow stage: nothing breaks (%s)" % broken, broken == "")


func _init() -> void:
	reflection_tests()
	beam_end_tests()
	socket_tests()
	latch_tests()
	mirror_turn_tests()
	stage_tests()
	mash_tests()
	print("%d failed" % failures)
	quit(1 if failures else 0)
