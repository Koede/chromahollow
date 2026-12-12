extends SceneTree
## The Violet Hospice's Cold Ward and Dispensary (purple.json): several slabs at once, the fork and its gate,
## the glass wall, the two throats, the door that wants both vessels, the basins, the Pair's room and the cistern's
## second slab; and the bot walking the whole level to the Long Ward. Slice 6 of the purple build plan.
## Run: godot --headless --path godot -s tests/test_hospice_cold.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func run(g: Sim, frames: int, input := {}) -> void:
	for i in frames:
		g.step(input)


func at(x: float, stance := "blue", y := -1.0) -> Sim:
	var g := Sim.new("purple")
	g.iris.x = x
	g.iris.y = g.ground if y < 0.0 else y
	g.iris.facing = 1
	g.iris.stance = stance
	return g


func cond(g: Sim, word: String) -> bool:
	return g.veins.cond(word)


## One slash at a seam, from 30 px short of it.
func slash(g: Sim, x: float, y := -1.0) -> void:
	g.iris.x = x - 30.0
	g.iris.y = g.ground if y < 0.0 else y
	g.iris.facing = 1
	g.iris.vx = 0.0
	g.iris.vy = 0.0
	g.iris.stance = "red"
	run(g, 14)
	var swung := false
	for i in 60:
		g.step({"light": not swung and i % 6 == 0})
		for e: Dictionary in g.events:
			if e.type == "swing" and e.get("slash", false):
				swung = true
	run(g, 40)


func _init() -> void:
	var lv := Sim.level("purple")
	var base := Sim.new("purple")
	var widths := {}
	for r: Dictionary in lv.rooms:
		widths[r.id] = int(r.x1) - int(r.x0)

	# ---- the layout
	check("the Cold Ward's rooms are 560, 600, 480, 720 and 480 px",
		[widths.still_water, widths.the_fork, widths.glass_wall, widths.two_throats, widths.blue_feeder] == [560, 600, 480, 720, 480])
	check("the Dispensary's rooms are 640, 760, 600 and 800 px",
		[widths.first_basin, widths.two_basins, widths.the_pair, widths.cistern] == [640, 760, 600, 800])
	var ok := true
	for id: String in ["still_water", "the_fork", "glass_wall", "two_throats", "blue_feeder", "first_basin", "two_basins", "the_pair", "cistern"]:
		ok = ok and widths[id] >= 320 and widths[id] <= 800
	check("every room is 320 to 800 px wide", ok)
	check("the whole design lint passes (slabs, foes, rooms of two)", base.veins.lint().is_empty())
	check("the cistern and the second basin say they have a second slab, the others need none",
		base.veins.basin_by_id("C").second_slab and base.veins.basin_by_id("B").second_slab and not base.veins.basin_by_id("D1").second_slab \
		and base.veins.basin_by_id("C").stir == 300)
	ok = true
	for p: Array in lv.pits:
		if float(p[0]) > 8700.0:
			ok = ok and float(p[1]) - float(p[0]) >= 260.0
	check("the Dispensary's pits are 260 px or more, so they want dusk-glass", ok)
	var near := true
	for r: Dictionary in lv.rooms:
		var lit := false
		for l: float in lv.lanterns:
			lit = lit or (l >= float(r.x0) - float(widths[r.id]) and l < float(r.x1) + 320.0)
		near = near and lit
	check("every room has a lantern within a room's walk", near)

	# ---- Still Water: one slab to a gap, all standing together
	var g := at(5600.0)
	for x: float in [5675.0, 5835.0, 5995.0]:
		g.veins.freeze(x, 150.0)
		run(g, 10)
	check("three slabs stand at once, one over each gap", g.veins.slabs.size() == 3)
	var covered := true
	for x: float in [5675.0, 5835.0, 5995.0]:
		var found := false
		for r: Rect2 in g.platforms:
			found = found or (absf(r.position.y - 150.0) < 0.5 and r.position.x <= x and r.end.x >= x)
		covered = covered and found
	check("... and each is a ledge she can stand on", covered)
	run(g, 250)
	check("they thaw by themselves after 240 frames", g.veins.slabs.is_empty())
	g = at(5600.0)
	g.veins.freeze(5675.0, 150.0)
	run(g, 100)
	var age: int = g.veins.slabs[0].t
	g.veins.freeze(5675.0, 150.0)
	check("a second cut at a spot that holds a slab only restarts it (age %d to %d)" % [age, g.veins.slabs[0].t], g.veins.slabs.size() == 1 and g.veins.slabs[0].t == 0)
	for x: float in [5640.0, 5675.0, 5800.0, 5835.0, 5960.0, 5995.0]:
		g.veins.freeze(x, 150.0)
		run(g, 9)
	check("no more than %d slabs stand: a new one melts the oldest" % g.veins.MAX_SLABS, g.veins.slabs.size() <= g.veins.MAX_SLABS)
	g = at(5600.0, "blue")
	g.iris.x = 5640.0
	run(g, 12)
	g.step({"light": true})
	run(g, 14)
	check("a blue cut at the gap lays one", g.veins.slabs.size() == 1)

	# ---- the Fork: plug the drain and the flow goes to the gate; the gate stays open after the thaw
	g = at(6540.0)
	run(g, 120)
	check("the gate is shut and the flow drains", not cond(g, "gate:gF") and not cond(g, "plug:tF"))
	g.veins.freeze(6555.0, 150.0)
	run(g, 100)
	check("a slab in the throat turns the flow and the gate opens within 100 frames", cond(g, "plug:tF") and cond(g, "gate:gF"))
	run(g, 260)
	check("the slab thaws and the gate stays open", not cond(g, "plug:tF") and cond(g, "gate:gF"))

	# ---- the Glass Wall: red shatters it, blue does nothing, and until then it is a wall
	g = at(6820.0, "blue")
	run(g, 14)
	for i in 40:
		g.step({"light": i % 6 == 0})
	check("a blue cut does not break the glass", not cond(g, "glass:gw"))
	g = at(6820.0, "red")
	for i in 80:
		g.step({"right": true})
	check("she cannot walk through it (stopped at x=%d)" % int(g.iris.x), g.iris.x < 6900.0)
	slash(g, 6900.0)
	check("a red slash shatters it", cond(g, "glass:gw"))
	for i in 80:
		g.step({"right": true})
	check("... and she walks through", g.iris.x > 6960.0)

	# ---- Two Throats: the gate wants both slabs together
	g = at(7500.0, "blue", 110.0)
	g.veins.freeze(7605.0, 110.0)
	run(g, 200)
	check("one slab alone (D2) leaves the gate shut", cond(g, "plug:t2") and not cond(g, "gate:gT"))
	g = at(7500.0, "blue", 110.0)
	g.veins.freeze(7605.0, 110.0)
	run(g, 60)
	g.veins.freeze(7745.0, 150.0)
	run(g, 160)
	check("both slabs open the gate", cond(g, "plug:t2") and cond(g, "plug:t1") and cond(g, "gate:gT"))
	g = at(7500.0, "blue", 110.0)
	g.veins.freeze(7745.0, 150.0)
	run(g, 300)
	check("D1 alone leaves it shut", not cond(g, "gate:gT"))
	g = at(7500.0, "blue", 110.0)
	g.veins.freeze(7605.0, 110.0)
	run(g, 250)
	g.veins.freeze(7745.0, 150.0)
	run(g, 160)
	check("D2 thawed before D1 was laid: still shut", not cond(g, "gate:gT"))
	g = at(7500.0, "blue", 110.0)
	g.veins.freeze(7605.0, 110.0)
	run(g, 60)
	var gur: Sim.Foe = null
	for f: Sim.Foe in g.foes:
		if f.kind == "gurney":
			gur = f
	gur.x = 7640.0
	gur.facing = 1
	gur.awake = true
	gur.keep_awake = true
	g.veins.freeze(7745.0, 150.0)
	var crushed := false
	g.iris.x = 7840.0
	g.iris.y = g.ground
	for i in 200:
		g.iris.y = g.ground - 60.0 if gur.state == "charge" and absf(g.iris.x - gur.x) < 90.0 else g.ground
		g.iris.safe = 99
		g.step({})
		for e: Dictionary in g.events:
			crushed = crushed or (e.type == "shatter" and e.get("by", "") == "gurney")
	check("the Gurney's charge crushes the slab laid in its lane", crushed and not cond(g, "plug:t1"))

	# ---- the way into the Dispensary wants both vessels
	g = at(8340.0, "red")
	for i in 60:
		g.step({"right": true})
	check("the Dispensary's door is shut with the vessels empty (x=%d)" % int(g.iris.x), g.iris.x < 8364.0 and not cond(g, "gate:gDin"))
	g.veins._fill(g.veins.vessel_by_id("VRf"))
	run(g, 4)
	check("... and still shut with only the red one full", not cond(g, "gate:gDin"))
	g.veins._fill(g.veins.vessel_by_id("VBf"))
	run(g, 4)
	check("... and open with both", cond(g, "gate:gDin"))
	check("the Rotunda's blue bowl shows the Cold Ward's", g.veins.vessel_by_id("VB").full)

	# ---- the First Basin: the dusk-glass lays a bridge over a pit she cannot cross
	g = at(8400.0)
	slash(g, 8440.0)
	g.iris.x = 8520.0
	g.iris.y = g.ground
	g.iris.stance = "blue"
	run(g, 14)
	g.veins.freeze(8555.0, 150.0)
	run(g, 160)
	check("red and the slab's blue stir the basin into a bridge", cond(g, "basin:D1") and cond(g, "gate:gDin") == false)
	var bridge := false
	for r: Rect2 in g.platforms:
		bridge = bridge or (r.position.x <= 8730.0 and r.end.x >= 8990.0 and absf(r.position.y - 150.0) < 0.5)
	check("... and the bridge spans the 260 px pit", bridge)

	# ---- the Pair: asleep until its sluice opens, and they merge after 300 frames
	g = at(10000.0, "red")
	var drops: Array = []
	for f: Sim.Foe in g.foes:
		if f.kind == "drop" and f.x < 11000.0:
			drops.append(f)
	run(g, 120)
	check("the drops sleep while the sluice is shut, even with her near", drops.size() == 2 and not drops[0].awake and not drops[1].awake)
	g.iris.x = 10040.0
	slash(g, 9900.0 + 30.0)
	g.iris.x = 10060.0
	g.iris.y = g.ground
	g.iris.safe = 99
	run(g, 20)
	check("... and wake once it is open", cond(g, "sluice:sP") and (drops[0].awake or drops[1].awake))

	# ---- the cistern: one slab cannot carry 300 frames of stir
	g = at(10400.0)
	slash(g, 10440.0)
	g.iris.x = 10830.0
	g.iris.y = g.ground
	g.iris.stance = "blue"
	for f: Sim.Foe in g.foes:
		f.hp = 0
		f.enter("gone")
	run(g, 14)
	g.veins.freeze(10850.0, 150.0)
	run(g, 400)
	check("a single slab thaws before the stir is done: the cistern stays soft", not cond(g, "basin:C") and not cond(g, "plug:tC"))
	g.veins.freeze(10850.0, 150.0)
	var held := 0
	for i in 700:
		for sl: Dictionary in g.veins.slabs:
			if int(sl.t) >= 200:
				g.veins.freeze(10850.0, 150.0)
		g.step({})
		held += 1 if cond(g, "plug:tC") else 0
		if cond(g, "basin:C"):
			break
	check("pressing again as it cracks holds the dam, and it sets (after %d frames)" % held, cond(g, "basin:C"))

	# ---- the bot walks the whole thing
	g = Sim.new("purple")
	var bot := Bot.new()
	var n := 0
	var falls := 0
	var was_y := g.iris.y
	while n < 16000 and not g.matron_done and g.iris.state != "dead":
		g.step(bot.decide(g))
		n += 1
		if g.iris.y > g.ground + 60.0 and was_y <= g.ground + 60.0:
			falls += 1
		was_y = g.iris.y
	check("the bot walks the Hospice and beats the Matron in %d frames" % n, g.matron_done and n < 14000)
	check("... with %d hits, %d falls" % [g.taken, falls], g.taken <= 3 and falls == 0)
	var solved := true
	for r: Dictionary in g.rooms.slice(0, 20):
		solved = solved and r.solved
	check("... every room before the Long Ward is solved", solved)
	var dead := 0
	var main_foes := 0
	for f: Sim.Foe in g.foes:
		if f.x < 11600.0:          # (the Quiet Ward past the seam is slice 8's)
			main_foes += 1
			dead += 1 if f.state == "dead" else 0
	check("... and all %d foes of the main wards are dead" % main_foes, dead == main_foes and main_foes >= 10)
	check("... both vessels full, and the Dispensary's door is open", cond(g, "vessel:VRf") and cond(g, "vessel:VBf") and cond(g, "gate:gDin"))

	# ---- a button-masher cannot break it
	g = Sim.new("purple")
	g.iris.x = 5600.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var keys := ["left", "right", "jump", "light", "heavy", "dodge", "parry"]
	var sane := true
	for i in 4000:
		var input := {}
		for k: String in keys:
			if rng.randf() < 0.18:
				input[k] = true
		g.step(input)
		sane = sane and is_finite(g.iris.x) and is_finite(g.iris.y)
	check("mashing 4000 frames in the Cold Ward leaves her somewhere sane", sane)

	print("%d failed" % failures)
	quit(1 if failures else 0)
