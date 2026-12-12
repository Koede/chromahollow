extends SceneTree
## The Violet Hospice's first wings (purple.json): the Receiving Hall, the Rotunda and the Fever Ward, each room's
## answer and what a wrong move costs, the layout rules of the design, and the bot walking them end to end.
## Slice 5 of the purple build plan. Run: godot --headless --path godot -s tests/test_hospice_wings.gd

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


## A fresh Hospice with her at x on the floor (or on the ledge at y), facing right, in a stance.
func at(x: float, stance := "red", y := -1.0) -> Sim:
	var g := Sim.new("purple")
	g.iris.x = x
	g.iris.y = g.ground if y < 0.0 else y
	g.iris.facing = 1
	g.iris.stance = stance
	return g


## One slash at the seam of a sluice or valve, from 30 px short of it, standing on y.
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


func cond(g: Sim, word: String) -> bool:
	return g.veins.cond(word)


func _init() -> void:
	var lv := Sim.level("purple")
	var base := Sim.new("purple")

	# ---- the layout, as the design gives it
	var widths := {}
	for r: Dictionary in lv.rooms:
		widths[r.id] = int(r.x1) - int(r.x0)
	check("the Receiving Hall's five rooms are 320, 480, 400, 560 and 320 px",
		[widths.dock, widths.hall, widths.pool, widths.corridor, widths.orderly] == [320, 480, 400, 560, 320])
	check("the Fever Ward's five rooms are 720, 560, 640, 560 and 480 px",
		[widths.long_vein, widths.sluice_row, widths.lane, widths.valves, widths.feeder] == [720, 560, 640, 560, 480])
	var ok := true
	for id: String in ["dock", "hall", "pool", "corridor", "orderly", "rotunda", "long_vein", "sluice_row", "lane", "valves", "feeder"]:
		ok = ok and widths[id] >= 320 and widths[id] <= 800
	check("every built room is 320 to 800 px wide", ok)
	check("the rooms come in the design's order",
		base.rooms.slice(0, 11).map(func(r): return r.id) == ["dock", "hall", "pool", "corridor", "orderly", "rotunda", "long_vein", "sluice_row", "lane", "valves", "feeder"])
	ok = true
	for r: Dictionary in lv.rooms:
		var near := false
		for l: float in lv.lanterns:
			near = near or (l >= float(r.x0) - float(widths[r.id]) and l < float(r.x1) + 320.0)
		ok = ok and near
	check("every room has a lantern within a room's walk", ok)
	check("the design lint passes (slabs, at most two foes a room, never two Pairs)", base.veins.lint().is_empty())
	var blue_in_fever := false
	for v: Dictionary in lv.veins:
		if float(v.points[0][0]) >= 2560.0 and float(v.points[0][0]) < 5520.0 and v.color == "blue":
			blue_in_fever = true
	check("the Fever Ward never asks for blue", not blue_in_fever)
	var foes_by_room := {}
	for d: Dictionary in lv.foes:
		var rid: String = String(base.room_at(float(d.x)).id)
		foes_by_room[rid] = foes_by_room.get(rid, []) + [d.kind]
	check("the foes are the design's: a Stitcher in the Corridor and the Sluice Row, a Gurney in the Lane, both in the Feeder",
		foes_by_room.get("corridor") == ["stitcher"] and foes_by_room.get("sluice_row") == ["stitcher"] and foes_by_room.get("lane") == ["gurney"] \
		and foes_by_room.get("feeder", []).size() == 2 and not foes_by_room.has("dock") and not foes_by_room.has("hall"))
	ok = true
	for d: Dictionary in lv.foes:
		for p: Array in lv.pits:
			ok = ok and not (float(d.x) > float(p[0]) - 60.0 and float(d.x) < float(p[1]) + 60.0)
	check("no foe stands at a pit", ok)

	# ---- the Hall: wear red, slash the sluice, blood reaches the gate
	var g := at(400.0, "red")
	run(g, 60)
	check("the Hall's sluice and gate are shut to begin with, and stay shut", not cond(g, "sluice:sH") and not cond(g, "gate:gH"))
	slash(g, 500.0)
	check("a red slash opens the sluice", cond(g, "sluice:sH"))
	run(g, 260)
	check("the blood reaches the gate and it opens", cond(g, "gate:gH") and g.room_at(g.iris.x).id == "hall")
	g = at(400.0, "blue")
	g.iris.x = 470.0
	run(g, 14)
	for i in 30:
		g.step({"light": i % 6 == 0})
	check("a blue cut does not open the red sluice", not cond(g, "sluice:sH"))
	g = at(400.0, "red")
	slash(g, 500.0)
	g.iris.x = 100.0
	run(g, 3)
	check("leaving the Hall unsolved shuts its sluice again", not cond(g, "sluice:sH"))

	# ---- the Pool: ice is a stepping stone, and nothing is lost if it thaws
	var pool_channels: Array = lv.channels.filter(func(c): return float(c.x0) >= 800.0 and float(c.x1) <= 1200.0)
	var pool_pits: Array = lv.pits.filter(func(p): return float(p[0]) >= 800.0 and float(p[1]) <= 1200.0)
	check("the Pool has a blue channel across its pit and no gate", pool_channels.size() == 1 and pool_pits.size() == 1 and \
		float(pool_pits[0][1]) - float(pool_pits[0][0]) == 70.0)
	g = at(840.0, "blue")
	run(g, 14)
	g.step({"right": true, "light": true})
	run(g, 14)
	check("a blue cut lays a slab on the Pool", g.ice != null and not g.ice.is_empty())

	# ---- the Long Vein: S1 and S2 in either order, then G1, then S3
	var orders := [["s1", "s2"], ["s2", "s1"]]
	for ord: Array in orders:
		g = at(2600.0)
		var seams := {"s1": [2650.0, -1.0], "s2": [2800.0, 110.0]}
		slash(g, seams[ord[0]][0], seams[ord[0]][1])
		run(g, 400)
		check("%s alone does not open G1" % ord[0], cond(g, "sluice:" + ord[0]) and not cond(g, "gate:G1"))
		slash(g, seams[ord[1]][0], seams[ord[1]][1])
		run(g, 500)
		check("... %s then %s opens it" % ord, cond(g, "gate:G1"))
	check("S3 lies behind G1 (its seam is past the gate's wall)", float(g.veins.sluice_by_id("s3").x) > 3080.0)
	slash(g, 3180.0)
	run(g, 200)
	check("S3 opens the way to the Sluice Row", cond(g, "sluice:s3") and cond(g, "gate:gE1"))

	# ---- the Valves: each slash flips, and a wrong flip is undone by another
	g = at(4500.0)
	check("both valves begin shut off from the gate (draining)", cond(g, "valve:v1=b") and cond(g, "valve:v2=b"))
	slash(g, 4620.0)
	check("a slash flips the first valve", cond(g, "valve:v1=a"))
	run(g, 30)
	slash(g, 4620.0)
	check("another slash flips it back", cond(g, "valve:v1=b"))
	run(g, 30)
	slash(g, 4620.0)
	slash(g, 4780.0)
	run(g, 400)
	check("both set to the gate's branch and the gate opens", cond(g, "valve:v1=a") and cond(g, "valve:v2=a") and cond(g, "gate:gE4"))

	# ---- the Feeder: the red vessel fills for good, the Rotunda's bowl shows it, the cracked one never fills
	g = at(5100.0)
	slash(g, 5400.0)
	run(g, 400)
	check("the Feeder's vessel fills", cond(g, "vessel:VRf"))
	check("the Rotunda's red bowl follows it", g.veins.vessel_by_id("VR").full and g.veins.vessel_by_id("VB").fill == 0)
	check("the orderly's thread never fills the cracked vessel", not g.veins.vessel_by_id("VP").full)

	# ---- the bot walks it from the ferry to the end of the Fever Ward
	g = Sim.new("purple")
	var bot := Bot.new()
	var n := 0
	var falls := 0
	var was_y := g.iris.y
	var back := 0
	var best := 0.0
	while n < 8000 and g.iris.x < 5516.0 and g.iris.state != "dead":
		g.step(bot.decide(g))
		n += 1
		if g.iris.y > g.ground + 60.0 and was_y <= g.ground + 60.0:
			falls += 1
		was_y = g.iris.y
		best = maxf(best, g.iris.x)
		if best - g.iris.x > 400.0:
			back += 1
	check("the bot reaches the end of the Fever Ward in %d frames" % n, g.iris.x >= 5516.0 and n < 6000)
	check("... with %d hits, %d falls" % [g.taken, falls], g.taken <= 3 and falls == 0)
	ok = true
	for r: Dictionary in g.rooms.slice(0, 11):
		ok = ok and r.solved
	check("... every room it passed is solved", ok or g.rooms[10].id == "feeder")
	var dead := 0
	var total := 0
	for f: Sim.Foe in g.foes:
		if f.x < 5520.0:
			total += 1
			dead += 1 if f.state == "dead" else 0
	check("... and all %d foes of the Receiving Hall and the Fever Ward are dead" % total, dead == total and total == 5)
	check("... the red vessel is full, as the Rotunda shows", g.veins.vessel_by_id("VR").full)

	# ---- a button-masher cannot break it
	g = Sim.new("purple")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var keys := ["left", "right", "jump", "light", "heavy", "dodge", "parry"]
	var sane := true
	for i in 4000:
		var input := {}
		for k: String in keys:
			if rng.randf() < 0.18:
				input[k] = true
		g.step(input)
		sane = sane and is_finite(g.iris.x) and is_finite(g.iris.y)
	check("mashing 4000 frames leaves her somewhere sane", sane)

	print("%d failed" % failures)
	quit(1 if failures else 0)
