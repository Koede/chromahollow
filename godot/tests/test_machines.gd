extends SceneTree
## The Golden Sanctum's machines, one small debug room each: a lit socket wakes them and a dark one
## lets them rest, and none of them crushes her.
## Run: godot --headless --path godot -s tests/test_machines.gd

const Sim := preload("res://sim.gd")
const Light := preload("res://light.gd")
const Machines := preload("res://machines.gd")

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


## The yellow stage with Iris out of the way, and a socket "p" that powers whatever is built, which
## a test turns on and off by hand (a main-lamp style latch).
func room() -> Sim:
	var g := Sim.new("yellow_room")
	g.iris.x = 560.0
	g.light.add_socket("p", Vector2(10, 10), 0, "spark")
	run(g, 3)
	return g


func power(g: Sim, on: bool) -> void:
	g.light.sockets.p.done = on
	g.light.sockets.p.timer = 0
	g.light.sockets.p.lit = on


func stand_at(g: Sim, x: float, y: float) -> void:
	g.iris.x = x
	g.iris.y = y
	g.iris.vx = 0.0
	g.iris.vy = 0.0
	g.iris.on_ground = true
	g.iris.state = "free"
	g.iris.t = 0


func lift_tests() -> void:
	var g := room()
	var m := g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 150, "y1": 60, "socket": "p"})
	power(g, true)
	var frames := 0
	while float(m.y) > 60.0 and frames < 300:
		g.step()
		frames += 1
	check("a powered lift rises 90 px at 1.2 a frame, in 75 frames (%d)" % frames, frames == 75 and float(m.y) == 60.0)
	run(g, 100)
	check("... and holds at the top", float(m.y) == 60.0)
	power(g, false)
	frames = 0
	while float(m.y) < 150.0 and frames < 300:
		g.step()
		frames += 1
	check("an unpowered lift sinks at 0.8 a frame, in 113 frames (%d)" % frames, frames == 113 and float(m.y) == 150.0)
	check("the lift is a platform the sim already knows", g.platforms[int(m.pi)].position.y == 150.0)
	# riding it
	g = room()
	m = g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 150, "y1": 60, "socket": "p"})
	stand_at(g, 116.0, 150.0)
	power(g, true)
	var off := 0
	for i in 75:
		g.step()
		if not g.iris.on_ground or absf(g.iris.y - float(m.y)) > 0.01:
			off += 1
	check("she rides it up, on her feet the whole way (off it on %d frames)" % off, off == 0 and absf(g.iris.y - 60.0) < 0.01)
	power(g, false)
	off = 0
	for i in 113:
		g.step()
		if not g.iris.on_ground or absf(g.iris.y - float(m.y)) > 0.01:
			off += 1
	check("... and down again as it sinks, a jump off always fair (off it on %d frames)" % off, off == 0 and absf(g.iris.y - 150.0) < 0.01)
	# a cycling lift keeps going while powered: up in 75 frames, a rest of 120, down in 75, a rest of 120, and again
	g = room()
	m = g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 150, "y1": 60, "socket": "p", "cycle": true})
	power(g, true)
	var trail := []
	for i in 480:
		g.step()
		trail.append(float(m.y))
	check("a cycling lift rises (75 frames), rests at the top (120), sinks at the same pace (75), rests at the foot (120), and rises again (y %d at 75, %d at 190, %d at 280, %d at 390, %d at 470)"
		% [trail[74], trail[189], trail[279], trail[389], trail[469]],
		trail[74] == 60.0 and trail[189] == 60.0 and trail[279] == 150.0 and trail[389] == 150.0 and trail[469] < 150.0)
	power(g, false)
	run(g, 130)
	check("and once unpowered it settles at its foot like any other lift and starts afresh when lit again", float(m.y) == 150.0)
	power(g, true)
	run(g, 10)
	check("... (it goes up at once: the cycle begins at the foot with no rest owed)", float(m.y) < 150.0)
	# she rides a cycling lift up, steps off at the top, and comes down only if she stays
	g = room()
	m = g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 150, "y1": 60, "socket": "p", "cycle": true})
	stand_at(g, 116.0, 150.0)
	power(g, true)
	run(g, 100)
	check("a rider is carried up and is still on it during the rest at the top", absf(g.iris.y - 60.0) < 0.01 and g.iris.on_ground)
	# no crush from below: a lift rising under a beam stops 8 px below it, and 8 + her height if she rides it
	g = room()
	g.add_block(100, 20, 40, 40, "beam")        # a beam hanging over the lift, its underside at y = 40
	m = g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 150, "y1": 20, "socket": "p"})
	power(g, true)
	run(g, 200)
	check("a lift with nobody on it stops 8 px under the beam (y %.1f)" % float(m.y), absf(float(m.y) - 48.0) < 0.01)
	g = room()
	g.add_block(100, 20, 40, 40, "beam")
	m = g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 150, "y1": 20, "socket": "p"})
	stand_at(g, 116.0, 150.0)
	power(g, true)
	var worst := 999.0
	for i in 200:
		g.step()
		worst = minf(worst, (g.iris.y - Sim.TALL) - 40.0)
	check("... and 48 px with her on it, so her head never meets the beam (least gap %.1f)" % worst, worst >= 7.99)
	# no crush from above: a lift sinking onto someone standing under it stops 8 px over her head
	g = room()
	m = g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 120, "y1": 40, "socket": "p"})
	power(g, true)
	run(g, 120)
	check("the lift is up", float(m.y) == 40.0)
	stand_at(g, 116.0, 150.0)         # under it: her head at 110
	power(g, false)
	run(g, 200)
	var gap := (g.iris.y - Sim.TALL) - (float(m.y) + Machines.LIFT_THICK)
	check("a lift sinking onto her stops 8 px over her head (gap %.1f)" % gap, gap >= 7.99 and gap < 9.0)
	g.iris.x = 200.0
	run(g, 200)
	check("... and goes on down once she has moved out from under it", float(m.y) == 120.0)


func gate_tests() -> void:
	var g := room()
	var m := g.machines.add_machine({"id": "g", "kind": "gate", "x": 200, "y": 60, "w": 8, "h": 90, "socket": "p"})
	check("a shut gate is a wall", g.solids.has(Rect2(200, 60, 8, 90)))
	stand_at(g, 170.0, 150.0)
	g.iris.facing = 1
	run(g, 60, {"right": true})
	check("... that stops her (x %.1f)" % g.iris.x, g.iris.x < 200.0 - Sim.HALF + 0.5)
	power(g, true)
	var frames := 0
	while float(m.open) < 1.0 and frames < 200:
		g.step()
		frames += 1
	check("a powered gate is open in 30 frames (%d)" % frames, frames == 30)
	check("... and no longer in the way", g.solids.filter(func(r: Rect2) -> bool: return r.position.x == 200.0).is_empty())
	run(g, 60, {"right": true})
	check("so she walks through it (x %.1f)" % g.iris.x, g.iris.x > 215.0)
	# it closes in 20, but not on her
	g.iris.x = 204.0
	g.iris.y = 150.0
	power(g, false)
	run(g, 40)
	check("an unpowered gate will not close on someone standing in it (open %.2f)" % float(m.open), float(m.open) == 1.0)
	g.iris.x = 300.0
	frames = 0
	while float(m.open) > 0.0 and frames < 200:
		g.step()
		frames += 1
	check("... and closes in 20 frames once she has gone (%d)" % frames, frames == 20)
	check("a closed gate is a wall again", g.solids.has(Rect2(200, 60, 8, 90)))
	# halfway it is a hanging block she can slide under, and it is smooth: no hold on it
	power(g, true)
	run(g, 15)
	check("half open it hangs short of the ground", g.hanging.size() > 0 and g.hanging[g.hanging.size() - 1] and g.smooth[g.smooth.size() - 1])
	# nor on a foe
	g = room()
	m = g.machines.add_machine({"id": "g", "kind": "gate", "x": 200, "y": 60, "w": 8, "h": 90, "socket": "p"})
	var husk := g._add_foe("husk", 204.0, 0.0)
	husk.state = "idle"
	husk.y = 150.0
	power(g, true)
	run(g, 30)
	power(g, false)
	run(g, 60)
	check("... or on a foe", float(m.open) == 1.0)


func conveyor_tests() -> void:
	for speed: float in [1.0, -1.0]:
		var g := room()
		g.machines.add_machine({"id": "c", "kind": "conveyor", "x": 100, "y": 150, "w": 80, "speed": speed, "socket": "p"})
		stand_at(g, 140.0, 150.0)
		run(g, 20)
		check("an unpowered conveyor is still floor (x %.1f)" % g.iris.x, absf(g.iris.x - 140.0) < 0.01)
		power(g, true)
		run(g, 20)
		check("a powered one carries her %.0f px a frame, 20 px in 20 frames (x %.1f)" % [speed, g.iris.x],
			absf(g.iris.x - (140.0 + speed * 20.0)) < 0.01)
	# she walks on it as on any floor
	var g := room()
	g.machines.add_machine({"id": "c", "kind": "conveyor", "x": 100, "y": 150, "w": 200, "speed": 1.0, "socket": "p"})
	stand_at(g, 120.0, 150.0)
	g.iris.facing = -1
	power(g, true)
	run(g, 30, {"left": true})
	check("she can walk against it (x %.1f)" % g.iris.x, g.iris.x < 120.0 and g.iris.on_ground)
	# it carries a husk too, and a wall stops what it carries
	g = room()
	g.machines.add_machine({"id": "c", "kind": "conveyor", "x": 100, "y": 150, "w": 200, "speed": 1.0, "socket": "p"})
	var husk := g._add_foe("husk", 150.0, 0.0)
	husk.state = "idle"
	husk.y = 150.0
	power(g, true)
	run(g, 20)
	check("a husk standing on it is carried (x %.1f)" % husk.x, husk.x > 160.0)
	g = room()
	g.machines.add_machine({"id": "c", "kind": "conveyor", "x": 100, "y": 150, "w": 400, "speed": 1.0, "socket": "p"})
	stand_at(g, 280.0, 150.0)     # the debug room's wall stands at 300
	power(g, true)
	run(g, 60)
	check("a wall stops what it carries (x %.1f)" % g.iris.x, g.iris.x < 300.0 - Sim.HALF + 0.5)


func turntable_tests() -> void:
	var g := room()
	var m := g.machines.add_machine({"id": "r", "kind": "turntable", "x": 400, "y": 100, "socket": "p"})
	var a: Array = g.machines.pad_points(m)
	check("at rest the bar lies level, a pad at each end", absf(a[0].y - 100.0) < 0.01 and absf(a[1].y - 100.0) < 0.01
		and absf(a[0].x - 428.0) < 0.01 and absf(a[1].x - 372.0) < 0.01)
	run(g, 300)
	check("unpowered it rests where it is", int(m.flip) == 0 and int(m.phase) == Machines.TURN_SWING)
	stand_at(g, 428.0, 100.0)
	power(g, true)
	var frames := 0
	var off := 0
	while int(m.flip) == 0 and frames < 500:
		g.step()
		frames += 1
		if not g.iris.on_ground or absf(g.iris.y - g.platforms[int(m.pi)].position.y) > 0.01 \
				or absf(g.iris.x - (g.platforms[int(m.pi)].position.x + Machines.TURN_PAD / 2.0)) > 0.01:
			off += 1
	check("it rests 150 frames then swings 180 degrees in 90 (%d)" % frames, frames == 240)
	check("she is carried across on it, never off her pad (off on %d frames)" % off, off == 0)
	check("and stands where the other end was (x %.1f y %.1f)" % [g.iris.x, g.iris.y],
		absf(g.iris.x - 372.0) < 0.01 and absf(g.iris.y - 100.0) < 0.01)
	# power cut mid-swing: it finishes the swing and rests
	g = room()
	m = g.machines.add_machine({"id": "r", "kind": "turntable", "x": 400, "y": 100, "socket": "p"})
	power(g, true)
	run(g, 150 + 40)
	check("mid-swing", int(m.phase) > 0 and int(m.phase) < Machines.TURN_SWING)
	power(g, false)
	run(g, 100)
	check("an unpowered turntable finishes the swing it began, and rests (flip %d phase %d)" % [int(m.flip), int(m.phase)],
		int(m.flip) == 1 and int(m.phase) == Machines.TURN_SWING)


func piston_tests() -> void:
	var g := room()
	var m := g.machines.add_machine({"id": "n", "kind": "piston", "x": 300, "y": 130, "h": 20, "dir": 1, "socket": "p"})
	stand_at(g, 320.0, 150.0)
	run(g, 300)
	check("an unpowered piston never strikes", g.iris.hp == Sim.MAX_HP and g.taken == 0)
	power(g, true)
	var warn := 0
	var hurt_at := -1
	for i in Machines.PISTON_PERIOD:
		g.step()
		if g.machines.piston_warning(m):
			warn += 1
		if saw(g, "hurt") and hurt_at < 0:
			hurt_at = i
	check("a powered one warns for 24 frames before each strike (%d)" % warn, warn == Machines.PISTON_WARN)
	check("... and the strike costs her one hit (hp %d of %d)" % [g.iris.hp, Sim.MAX_HP], g.iris.hp == Sim.MAX_HP - 1 and g.taken == 1)
	check("... the only one in a whole cycle, though she lies in its way for the rest of it", g.taken == 1)
	# out of its reach she is never touched
	g = room()
	m = g.machines.add_machine({"id": "n", "kind": "piston", "x": 300, "y": 130, "h": 20, "dir": 1, "socket": "p"})
	stand_at(g, 200.0, 150.0)
	power(g, true)
	run(g, 480)
	check("beyond its reach it never touches her", g.taken == 0)
	# the head is out for 12 frames and reaches 40 px
	g = room()
	m = g.machines.add_machine({"id": "n", "kind": "piston", "x": 300, "y": 130, "h": 20, "dir": 1, "socket": "p"})
	power(g, true)
	var out := 0
	var widest := 0.0
	for i in 240:
		g.step()
		var head: Rect2 = g.machines.piston_head(m)
		if head.size.x > 0.0:
			out += 1
			widest = maxf(widest, head.size.x)
	check("the head is out for 12 frames of each 120 and reaches 40 px (%d frames, %.0f px)" % [out / 2, widest],
		out == 24 and widest == 40.0)
	# a death sends machines back to dead
	g = room()
	var lift := g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 150, "y1": 60, "socket": "p"})
	var gate := g.machines.add_machine({"id": "g", "kind": "gate", "x": 200, "y": 60, "w": 8, "h": 90, "socket": "p"})
	power(g, true)
	run(g, 90)
	check("a lift and a gate are up and open", float(lift.y) == 60.0 and float(gate.open) == 1.0)
	g.iris.hp = 0
	g._respawn()
	check("a death sends them back to dead (lift %.0f, gate %.1f)" % [float(lift.y), float(gate.open)],
		float(lift.y) == 150.0 and float(gate.open) == 0.0 and g.solids.has(Rect2(200, 60, 8, 90)))
	# events tell it
	g = room()
	g.machines.add_machine({"id": "t", "kind": "lift", "x": 100, "w": 32, "y0": 150, "y1": 60, "socket": "p"})
	power(g, true)
	g.step()
	var on := saw(g, "machine_on")
	power(g, false)
	g.step()
	check("machine_on and machine_off tell it", on and saw(g, "machine_off"))


func _init() -> void:
	lift_tests()
	gate_tests()
	conveyor_tests()
	turntable_tests()
	piston_tests()
	print("%d failed" % failures)
	quit(1 if failures else 0)
