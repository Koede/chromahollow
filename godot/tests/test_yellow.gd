extends SceneTree
## The yellow stance: the shine, the dazzle and the turned beam (design doc section 4, build slice 3).
## Run: godot --headless --path godot -s tests/test_yellow.gd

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


## The yellow debug room with yellow hers and worn, standing at `x` on the floor facing east. The room's
## lamp, mirror, socket and gate are as the debug room has them.
func game(x := 150.0, worn := "yellow") -> Sim:
	var g := Sim.new("yellow_room", {"has_yellow": true})
	g.grant("red")
	g.select_color(worn)
	g.iris.x = x
	g.iris.y = 150.0
	g.iris.facing = 1
	g.iris.on_ground = true
	run(g, 12)
	return g


## The beam she makes: the last non-hostile beam the light has, or null.
func shine_beam(g: Sim) -> Light.Beam:
	for b: Light.Beam in g.light.beams:
		if b.owner_id == "iris":
			return b
	return null


func frames_shining(g: Sim, frames: int, input: Dictionary) -> int:
	var n := 0
	for i in frames:
		g.step(input)
		if g.iris.shining:
			n += 1
	return n


func shine_tests() -> void:
	var g := game(150.0, "")
	g.step({"shine": true})
	check("in gray the shine key does nothing", not g.iris.shining and shine_beam(g) == null)
	g = Sim.new("yellow_room")
	g.iris.stance = "yellow"
	g.step({"shine": true})
	check("and without yellow in her hands, wearing it by hand does nothing either", not g.iris.shining)
	g = game(150.0, "red")
	g.step({"shine": true})
	check("another color has no shine", not g.iris.shining)

	g = game()
	g.step({"shine": true})
	check("in yellow, holding the shine key lights her shield", g.iris.shining and saw(g, "shine_on"))
	var b := shine_beam(g)
	check("... a beam leaves her shield, ahead of her and at chest height",
		b != null and b.points[0].is_equal_approx(g.shield_pos()) and not b.hostile and b.hurts_foes == 0
		and g.shield_pos().x > g.iris.x and g.shield_pos().y < g.iris.y - 10.0)
	check("... it runs east, as she faces, and passes the mirror laid along it",
		b.points.size() >= 2 and b.points[1].x > 250.0 and absf(b.points[1].y - b.points[0].y) < 0.01)
	var cut := Sim.new("yellow_room", {"has_yellow": true})
	check("the shine key is in the sim's own input, not the color picker's", not cut.iris.shining)

	# held to the end: 180 frames, then 60 dark
	g = game()
	var lit := frames_shining(g, 180, {"shine": true})
	check("held, the shine lasts 180 frames (%d)" % lit, lit == 180)
	g.step({"shine": true})
	check("... and then the shield is dark and cooling", not g.iris.shining and g.iris.shine_cool == 60 and saw(g, "shine_off"))
	var dark := 1
	while dark < 200 and not _shines_next(g):
		dark += 1
	check("... for 60 frames (%d) with the key still held, and then it lights again" % dark, dark == 60 and g.iris.shining)

	# let go early: no cool-down
	g = game()
	run(g, 50, {"shine": true})
	g.step({})
	check("letting go early ends it, with no cool-down", not g.iris.shining and g.iris.shine_cool == 0 and g.iris.shine_t == 0)
	g.step({"shine": true})
	check("... and it lights again at once", g.iris.shining)

	# half speed
	var plain := game(100.0)
	run(plain, 30, {"right": true})
	var walked: float = plain.iris.x - 100.0
	var slow := game(100.0)
	run(slow, 30, {"right": true, "shine": true})
	var crept: float = slow.iris.x - 100.0
	check("while she shines she moves at half speed (%.1f against %.1f)" % [crept, walked],
		walked > 20.0 and absf(crept - walked * 0.5) < 1.5)

	# what she can and cannot do while it shines
	g = game()
	g.step({"shine": true})
	g.step({"shine": true, "jump": true})
	check("she can jump while she shines", g.iris.shining and not g.iris.on_ground and g.iris.vy < 0.0)
	for name: String in ["light", "heavy", "parry", "dodge"]:
		g = game()
		g.step({"shine": true})
		var before: String = g.iris.state
		g.step({"shine": true, name: true})
		check("while she shines the %s key does nothing (%s)" % [name, g.iris.state], g.iris.state == before and g.iris.shining)
	g = game()
	run(g, 5, {"shine": true})
	g.step({"shine": true, "down": true, "dodge": true})
	check("... nor can she slide", g.iris.state != "slide" and g.iris.shining)
	# a key pressed just before she lit the shield does not come out when she lets go
	g = game()
	g.step({"parry": true, "shine": true})
	var s0: String = g.iris.state
	run(g, 12, {"shine": true})
	g.step({})
	check("a parry pressed as the shine lit does not come out when she lets go (%s)" % g.iris.state, g.iris.state != "parry" and s0 != "parry")

	# a blow ends it
	g = game()
	run(g, 40, {"shine": true})
	g._hurt(1, 2.0, Vector2(150, 130), "test")
	g.step({"shine": true})
	check("a blow that hurts her ends the shine and costs no cool-down", not g.iris.shining or g.iris.state == "hurt")
	check("... (it is dark while she is hurt)", g.iris.state != "free" and not g.iris.shining)

	# the beam does not hurt foes
	g = game()
	var husk := g._add_foe("husk", 260.0, 0.0)
	husk.facing = -1
	husk.state = "idle"
	run(g, 60, {"shine": true})
	check("her shine does not hurt what it falls on (husk hp %d)" % husk.hp, husk.hp == 8 and g.light.beams.size() >= 1)

	# the shine lights a socket through a mirror, and the lit socket holds
	g = game()
	g.light.lamps[0].on = false      # the room's own lamp would light it too
	g.light.mirrors.m1.step = 1
	run(g, 4, {"shine": true})
	check("shone at a turned mirror, it throws the beam on to the socket and lights it", g.light.is_lit("s1"))
	run(g, 5, {})
	check("... and the spark holds a moment after she lets go", g.light.is_lit("s1"))
	run(g, 400, {})
	check("... and goes out after the spark's 360 frames", not g.light.is_lit("s1"))

	# a death puts the shield out
	g = game()
	run(g, 10, {"shine": true})
	g._to_lantern()
	check("sent back to a lantern, she is not shining", not g.iris.shining and g.iris.shine_cool == 0)


func _shines_next(g: Sim) -> bool:
	g.step({"shine": true})
	return g.iris.shining


func aim_tests() -> void:
	# the 8 directions of the shine, by what she holds
	var table := [
		["right", {"right": true}, 0], ["up+right", {"right": true, "up": true}, 7],
		["up", {"up": true}, 6], ["up+left", {"left": true, "up": true}, 5],
		["left", {"left": true}, 4], ["down+left", {"left": true, "down": true}, 3],
		["down", {"down": true}, 2], ["down+right", {"right": true, "down": true}, 1]]
	for row: Array in table:
		var g := game(300.0)
		g.iris.x = 300.0
		var input: Dictionary = row[1].duplicate()
		input["shine"] = true
		g.step(input)
		var aim: int = g.iris.shine_aim
		check("holding %s aims the shine along direction %d (it aims %d)" % [row[0], row[2], aim], aim == row[2])
	var g2 := game()
	g2.iris.facing = -1
	g2.step({"shine": true})
	check("holding nothing, the shine goes straight ahead (west, as she faces)", g2.iris.shine_aim == 4)
	var g3 := game()
	g3.step({"shine": true, "aim": Vector2i(1, -1)})
	check("the pad's stick says it outright (north-east)", g3.iris.shine_aim == 7)


func parried_husk(stance: String, color := "") -> Array:
	var g := game(150.0, stance)
	var f := g._add_foe("husk", 170.0, 0.0)
	f.facing = -1
	f.color = color
	f.state = "strike"
	g.iris.facing = 1
	g.iris.enter("parry")
	g.events.clear()
	g._resolve_strike(f)
	return [g, f]


func dazzle_tests() -> void:
	var pair := parried_husk("yellow")
	var g: Sim = pair[0]
	var f: Sim.Foe = pair[1]
	check("a yellow parry staggers the foe as any does", f.state == "stagger" and g.parries == 1)
	check("... and dazzles it for 150 frames", f.dazzle == Sim.DAZZLE_FRAMES and Sim.DAZZLE_FRAMES == 150 and saw(g, "dazzle"))
	g.iris.enter("free")
	g.iris.x = 40.0             # out of its way
	g.iris.facing = 1
	var started := false
	var left_at := -1
	var begun := false
	var moved_from := 0.0
	for i in 400:
		g.step({})
		if f.state == "windup" or f.state == "strike":
			begun = true
		if f.dazzle < Sim.DAZZLE_FRAMES and not started:
			started = true
			moved_from = f.x
			left_at = i
		if f.dazzle == 0 and started:
			break
	var span := 0
	while f.dazzle > 0 and span < 400:
		span += 1
		g.step({})
	check("the stagger runs its 50 frames, and then it is blind for 150 more (the stagger ended at frame %d)" % left_at,
		left_at >= 45 and left_at <= 55)
	check("a dazzled foe begins no blow while it is blind", not begun)

	# half speed, straight on
	pair = parried_husk("yellow")
	g = pair[0]
	f = pair[1]
	g.iris.enter("free")
	g.iris.x = 20.0
	f.lo = 100.0
	f.hi = 280.0
	run(g, 52)
	var x0 := f.x
	var face := f.facing
	run(g, 20)
	var dx: float = (f.x - x0) * face
	check("blind, the husk walks at half its speed on the way it faces (%.2f px in 20 frames, speed 0.7)" % dx,
		absf(dx - 0.7 * 0.5 * 20.0) < 1.0)
	var span2 := 0
	while f.dazzle > 0 and span2 < 400:
		g.step({})
		span2 += 1
	check("it is blind for the full 150 frames (%d more after the first 20)" % span2, span2 >= 125 and span2 <= 135)

	# it sees again afterwards
	g.iris.x = f.x - 20.0
	g.iris.y = f.y
	g.iris.facing = 1
	g.iris.enter("free")
	var attacked := false
	for i in 200:
		g.step({})
		if f.state == "windup":
			attacked = true
			break
		g.iris.x = f.x - 20.0
	check("... and then it comes at her again", attacked)

	# struck while blind it stays blind
	pair = parried_husk("yellow")
	g = pair[0]
	f = pair[1]
	g.iris.enter("free")
	g.iris.x = 100.0
	run(g, 60)
	var left_before: int = f.dazzle
	g._damage(f, 2, false, "light")
	run(g, 3)
	check("a cut while it is blind does not wake it (dazzle %d -> %d)" % [left_before, f.dazzle], f.dazzle > 0 and f.dazzle <= left_before and f.hp == 6)

	# the other parries do not dazzle
	pair = parried_husk("")
	check("a gray parry does not dazzle", pair[1].dazzle == 0 and pair[0].parries == 1)
	pair = parried_husk("red")
	check("a red parry bleeds it, and does not dazzle", pair[1].dazzle == 0 and pair[1].bleed > 0)
	# a red blow against a yellow shield: the shield holds and shoves her, nothing is dazzled
	pair = parried_husk("yellow", "red")
	check("a red blow against the yellow shield shoves her and dazzles nothing",
		pair[1].dazzle == 0 and pair[0].parries == 0 and saw(pair[0], "block") and pair[0].iris.state == "shove")
	# a yellow blow against the yellow shield is a clean parry
	pair = parried_husk("yellow", "yellow")
	check("a yellow blow against the yellow shield is a clean parry and dazzles", pair[1].dazzle == Sim.DAZZLE_FRAMES)
	pair = parried_husk("yellow", "orange")
	check("so is an orange blow (yellow is one of its parents)", pair[1].dazzle == Sim.DAZZLE_FRAMES)

	# who is not dazzled
	g = game()
	var eyeless := g._add_foe("husk", 170.0, 0.0)
	eyeless.spec = eyeless.spec.duplicate()
	eyeless.spec["eyeless"] = true
	eyeless.facing = -1
	eyeless.state = "strike"
	g.iris.enter("parry")
	g._resolve_strike(eyeless)
	check("an eyeless foe is not dazzled, it staggers 30 frames longer instead", eyeless.dazzle == 0 and eyeless.stagger_extra == 30)
	var held := 0
	while eyeless.state == "stagger" and held < 300:
		g.iris.safe = 100
		g.step({})
		held += 1
	check("... (the stagger lasts %d frames: 50 and 30)" % held, held >= 79 and held <= 82)
	g = game()
	var boss := g._add_foe("keeper", 170.0, 0.0)
	boss.spec = boss.spec.duplicate()
	boss.spec["boss"] = true
	boss.facing = -1
	boss.state = "strike"
	g.iris.enter("parry")
	g._resolve_strike(boss)
	check("a boss is not dazzled by any parry", boss.dazzle == 0 and boss.state == "stagger" and g.parries == 1)
	g = game()
	var sable := g._add_foe("sable", 170.0, 0.0)
	sable.facing = -1
	sable.state = "strike"
	g.iris.enter("parry")
	g._resolve_strike(sable)
	check("Sable has no health to lose and no eyes to dazzle", sable.dazzle == 0)
	for kind: String in ["beast", "thrower", "bearer"]:
		g = game()
		var other := g._add_foe(kind, 170.0, 0.0)
		other.facing = -1
		other.state = "strike"
		g.iris.enter("parry")
		g._resolve_strike(other)
		check("a %s is not dazzled" % kind, other.dazzle == 0)

	# killed while blind
	pair = parried_husk("yellow")
	g = pair[0]
	f = pair[1]
	g._kill(f)
	check("a foe that dies while it is blind is not blind any more", f.dazzle == 0)


## A hostile beam from `at` going `dir`, fired for `n` frames from now (each frame in turn).
func fire(g: Sim, at: Vector2, dir: int, frames: int, first := {}, life := 0, owner := "eye") -> void:
	if life == 0:
		life = frames
	for i in frames:
		g.beams_hostile.append({"origin": at, "dir": dir, "owner": owner, "left": life - i})
		g.step(first if i == 0 else {})


func beam_parry_tests() -> void:
	# unparried: one hit, then nothing for the rest of the beam
	var g := game(150.0, "")
	fire(g, Vector2(250.0, 126.0), 4, 30)
	check("a beam that meets her unparried costs one hit, once (taken %d, hp %d)" % [g.taken, g.iris.hp], g.taken == 1 and g.iris.hp == Sim.MAX_HP - 1)

	# from behind it cannot be parried
	g = game(150.0, "")
	g.iris.facing = -1
	var started_parry := {"parry": true}
	fire(g, Vector2(250.0, 126.0), 4, 3, started_parry)
	check("a beam at her back is not turned by a shield raised in front", g.taken == 1 and g.parries == 0)

	# white: the shield stops it
	g = game(150.0, "")
	fire(g, Vector2(250.0, 126.0), 4, 25, {"parry": true})
	check("raised in time, the white shield stops a beam where it stands for as long as it lives (parries %d, taken %d)" % [g.parries, g.taken],
		g.parries == 1 and g.taken == 0 and g.turned_beams.is_empty())

	# too late
	g = game(150.0, "")
	g.step({"parry": true})
	run(g, Sim.PARRY.active + 2)
	fire(g, Vector2(250.0, 126.0), 4, 5)
	check("a shield held too long and gone cold does not stop it", g.taken == 1)

	# yellow, no aim: back along itself
	g = game(150.0)
	var husk := g._add_foe("husk", 230.0, 0.0)
	husk.state = "idle"
	husk.facing = -1
	fire(g, Vector2(250.0, 126.0), 4, 12, {"parry": true}, 30)
	check("raised in time, the yellow shield turns it, and holds no hit", g.parries == 1 and g.taken == 0 and not g.turned_beams.is_empty())
	check("... with nothing aimed it goes back the way it came (east)", int(g.turned_beams[0].dir) == 0)
	check("... and the turned beam does 3 to what it meets, once (husk hp %d)" % husk.hp, husk.hp == 5 and g.taken == 0)
	run(g, 60)
	check("... and when the beam is spent, nothing more (hp %d)" % husk.hp, husk.hp == 5 and g.turned_beams.is_empty())

	# yellow, aimed: the turned beam goes where she aims
	g = game(150.0)
	fire(g, Vector2(250.0, 126.0), 4, 3, {"parry": true, "up": true}, 30)
	check("aimed up, the yellow shield throws it up", g.turned_beams.size() == 1 and int(g.turned_beams[0].dir) == 6)

	# yellow: turned onto a mirror it lights a socket
	g = game(150.0)
	g.light.lamps[0].on = false
	fire(g, Vector2(250.0, 126.0), 4, 3, {"parry": true}, 30)
	g.light.mirrors.m1.step = 1      # the mirror turns once she has answered, and the turned beam is thrown at it
	fire(g, Vector2(250.0, 126.0), 4, 10, {}, 27)
	check("a turned beam is light: thrown at a turned mirror it lights the socket", g.light.is_lit("s1"))

	# the hostile beam itself is a beam: bent by a mirror into the socket it lights it
	g = game(300.0, "")
	g.iris.x = 560.0       # out of its way
	g.light.mirrors.m1.step = 3
	for i in 20:
		g.beams_hostile.append({"origin": Vector2(260.0, 126.0), "dir": 4, "owner": "eye", "left": 20 - i})
		g.step()
	var reached := false
	for b: Light.Beam in g.light.beams:
		reached = reached or (b.hostile and b.end_kind == "socket")
	check("a foe's beam, bent by a mirror, lights the socket it reaches (it reached it: %s)" % reached, reached and g.light.is_lit("s1"))


func mash_tests() -> void:
	var broken := ""
	for n in 8:
		seed(7100 + n)
		var g := Sim.new("yellow_room", {"has_yellow": true})
		g.iris.x = 120.0 + n * 25.0
		g._add_foe("husk", 400.0 + n * 10.0, 80.0)
		var keys := {}
		for i in 3000:
			if i % 15 == 0:
				keys = {"left": randf() < 0.3, "right": randf() < 0.5, "up": randf() < 0.25, "down": randf() < 0.2}
			var input := keys.duplicate()
			for key: String in ["jump", "light", "heavy", "parry", "dodge", "yellow", "gray", "shine", "shine", "shine"]:
				input[key] = randf() < (0.5 if key == "shine" else 0.07)
			if randf() < 0.01:
				g.beams_hostile.append({"origin": Vector2(g.iris.x + 80.0, g.iris.y - 24.0), "dir": 4, "owner": "eye", "left": 20})
			g.step(input)
			var p: Sim.Iris = g.iris
			if p.shine_t < 0 or p.shine_t > int(Sim.SHINE.max):
				broken = "shine_t %d at %d" % [p.shine_t, i]
			elif p.shine_cool < 0 or p.shine_cool > int(Sim.SHINE.cool):
				broken = "shine_cool %d at %d" % [p.shine_cool, i]
			elif p.shining and (p.shine_cool > 0 or p.stance != "yellow"):
				broken = "shining in cool-down or out of yellow at %d" % i
			elif p.shining and (p.state != "free" and p.state != "jump" and p.state != "fall" and p.state != "land" and p.state != "walk"):
				broken = "shining in state %s at %d" % [p.state, i]
			elif p.x < 0.0 or p.x > g.width:
				broken = "left the stage at %d" % i
			if broken != "":
				break
		if broken != "":
			break
	check("8 runs of mashed keys with the shine and stray beams: nothing breaks (%s)" % broken, broken == "")
	var a := Sim.new("yellow_room", {"has_yellow": true})
	var b := Sim.new("yellow_room", {"has_yellow": true})
	var seq := [{"yellow": true}, {"shine": true}, {"shine": true, "right": true}, {}, {"parry": true}, {"shine": true, "up": true}]
	for i in 900:
		a.step(seq[i % seq.size()])
		b.step(seq[i % seq.size()])
	var ha := [a.iris.x, a.iris.y, a.iris.shine_t, a.iris.shine_cool, a.light.sockets.s1.timer, a.frame]
	var hb := [b.iris.x, b.iris.y, b.iris.shine_t, b.iris.shine_cool, b.light.sockets.s1.timer, b.frame]
	check("the same inputs give the same shine", ha == hb)


func _init() -> void:
	shine_tests()
	aim_tests()
	dazzle_tests()
	beam_parry_tests()
	mash_tests()
	print("%d failed" % failures)
	quit(1 if failures else 0)
