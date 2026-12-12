extends SceneTree
## The Violet Hospice's basins and vessels (veins.gd), in the debug room purple_room.json's Two Basins: the stir,
## the dusk-glass that sets, the bowl it fills, the rooms that stay solved, the slab lint, and the bot
## solving the room by walking. Slice 2 of the purple build plan.
## Run: godot --headless --path godot -s tests/test_basins.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0
var seen := {}


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func step1(g: Sim, input: Dictionary = {}) -> void:
	g.step(input)
	for e: Dictionary in g.events:
		seen[e.type] = int(seen.get(e.type, 0)) + 1


func run(g: Sim, frames: int, input: Dictionary = {}) -> void:
	for i in frames:
		step1(g, input)


## A fresh debug room with her at x on the ground, facing right, in a stance.
func room(x := 660.0, stance := "") -> Sim:
	var g := Sim.new("purple_room")
	g.iris.x = x
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = stance
	seen.clear()
	return g


func slash_once(g: Sim) -> void:
	g.iris.stance = "red"
	var slashes := 0
	for i in 90:
		var press: bool = slashes == 0 and i % 6 == 0
		step1(g, {"light": press})
		for e: Dictionary in g.events:
			if e.type == "swing" and e.get("slash", false):
				slashes += 1
	run(g, 40)


func ice_cut(g: Sim) -> void:
	g.iris.stance = "blue"
	run(g, 12)
	step1(g, {"light": true})
	run(g, 30)


func put(g: Sim, x: float) -> void:
	g.iris.x = x
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.vx = 0.0
	g.iris.vy = 0.0


func hard(g: Sim, id: String) -> bool:
	return bool(g.veins.basin_by_id(id).hard)


## Opens A's sluice by a real slash, and lays a slab at A's throat by a real cut.
func start_a(g: Sim) -> void:
	put(g, 660.0)
	slash_once(g)
	put(g, 730.0)
	ice_cut(g)


func bridge_up(g: Sim) -> bool:
	for r: Rect2 in g.platforms:
		if r.position.x <= 900.0 and r.end.x >= 1020.0 and absf(r.position.y - g.ground) < 1.0:
			return true
	return false


func _init() -> void:
	# ---- the level, and its lint
	var g := room()
	var vs = g.veins
	check("the two basins and the bowl are read", vs.basins.size() == 2 and vs.vessels.size() == 1 \
		and vs.basin_by_id("A").stir == 30 and vs.basin_by_id("B").vessel == "V")
	check("slab slack: A leaves 155 frames and B 65 (the design wants at least %d)" % vs.SLACK_MIN, \
		absf(vs.slab_slack("A") - 155.0) < 0.5 and absf(vs.slab_slack("B") - 65.0) < 0.5)
	check("the debug room passes the lint", vs.lint().is_empty())
	vs.basin_by_id("B").stir = 300
	check("... a cistern's 300-frame stir on one slab fails it", vs.lint().size() == 1 and "no second slab" in String(vs.lint()[0]))
	vs.basin_by_id("B").second_slab = true
	check("... unless the room has a second slab built in", vs.lint().is_empty())
	check("every real level passes the lint", _all_levels_lint())

	# ---- nothing yet
	g = room()
	run(g, 400)
	check("with a shut sluice and no slab the basin stirs nothing", not hard(g, "A") and g.veins.basin_by_id("A").count == 0 \
		and not bridge_up(g))
	check("... and the pit has no bridge", g.pits.size() == 1)

	# ---- the stir
	g = room()
	start_a(g)
	check("a slash and a slab: the sluice is open and the throat plugged", g.veins.sluice_by_id("sA").open and g.veins.throat_by_id("tA").plugged)
	var a: Dictionary = g.veins.basin_by_id("A")
	var counts := 0
	var stirred := false
	for i in 300:
		step1(g)
		if not hard(g, "A") and int(a.count) > 0:
			counts += 1
			stirred = true
		if hard(g, "A"):
			break
	check("the red and the blue meet at the basin and it stirs, for 30 frames, and sets", stirred and counts == 29 and hard(g, "A"))
	check("... with its events", seen.get("stir", 0) == 1 and seen.get("mix", 0) == 1)
	check("it leaves dusk-glass: a ledge over the pit that she can stand on", bridge_up(g))
	put(g, 880.0)
	run(g, 5)
	g.iris.x = 960.0
	run(g, 30)
	check("... she walks out on it and does not fall", g.iris.y >= g.ground - 1.0 and g.iris.y <= g.ground + 1.0 and g.iris.x > 950.0 and g.iris.state != "dead")
	run(g, 300)
	check("the slab thaws and the glass stays: a basin is hard for good", g.ice.is_empty() and hard(g, "A") and bridge_up(g))
	check("... and the flow went back to the drain", not g.veins.present("bAm") and g.veins.present("bAd"))

	# ---- the stir begins again when either flow stops
	g = room()
	start_a(g)
	a = g.veins.basin_by_id("A")
	var waited := 0
	while int(a.count) < 10 and waited < 400 and not hard(g, "A"):
		step1(g)
		waited += 1
	check("the stir is under way", int(a.count) >= 10 and not hard(g, "A"))
	g.veins.sluice_by_id("sA").open = false
	step1(g)
	check("a red flow that stops sends it back to the start", int(a.count) == 0)
	g.veins.sluice_by_id("sA").open = true
	run(g, 25)
	check("... the red takes its time to come back to the basin", not hard(g, "A") and int(a.count) == 0)
	run(g, 40)
	check("... and then it has to stir the whole 30 again, not finish the old count", not hard(g, "A") and int(a.count) > 0 and int(a.count) < 30)
	run(g, 30)
	check("... which it does", hard(g, "A"))
	g = room()
	start_a(g)
	a = g.veins.basin_by_id("A")
	waited = 0
	while int(a.count) < 10 and waited < 400:
		step1(g)
		waited += 1
	g.veins.throat_by_id("tA").plugged = false
	g.iris.stance = "blue"
	g.ice = {}
	g._set_platforms()
	step1(g)
	step1(g)
	check("... and so does a blue flow that stops (the slab gone)", int(a.count) == 0 and not hard(g, "A"))

	# ---- a flow of one color alone stirs nothing
	g = room()
	put(g, 660.0)
	slash_once(g)
	run(g, 400)
	check("red alone does nothing but wait at the mouth", g.veins.present("rA") and not hard(g, "A") and int(g.veins.basin_by_id("A").count) == 0)
	g = room()
	put(g, 730.0)
	ice_cut(g)
	run(g, 150)
	check("blue alone does nothing either", g.veins.present("bAm") and not hard(g, "A"))

	# ---- how wide a pit is, to need a bridge: her jump and dash cross 220 px, not 260 (the bot's best, a floor
	# for a person's). A real Hospice pit that wants dusk-glass over it is wider than that.
	for width in [220, 260]:
		g = room(850.0)
		g.pits = [[890.0, 890.0 + float(width)]]
		var bot := Bot.new()
		var far := 0.0
		for i in 600:
			var out := {}
			bot._go(g, 1, out)
			step1(g, out)
			if g.iris.state == "dead" or g.iris.y > g.ground + 20.0:
				break
			far = maxf(far, g.iris.x)
		check("a %d px pit %s her (she got as far as %d)" % [width, "crosses" if width < 240 else "stops", int(far)],
			(far > 890.0 + float(width)) == (width < 240))

	# ---- the second basin and the bowl
	g = room()
	start_a(g)
	run(g, 120)
	check("A is hard", hard(g, "A"))
	put(g, 1035.0)
	slash_once(g)
	check("a slash beyond the pit opens B's sluice", g.veins.sluice_by_id("sB").open)
	put(g, 830.0)
	ice_cut(g)
	check("a slab at B's throat dams it", g.veins.throat_by_id("tB").plugged)
	var closed: bool = g.blocks[2].open
	var stir_seen := 0
	for i in 400:
		step1(g)
		if hard(g, "B"):
			break
	check("B stirs and sets within the slab's life", hard(g, "B") and g.ice.t < 240)
	check("B sets the wall away", g.blocks[2].open and not closed and seen.get("gate_open", 0) >= 1)
	check("B fills the bowl, once", g.veins.vessel_by_id("V").full and seen.get("vessel_full", 0) == 1)
	check("the room is solved", g.rooms[2].solved and seen.get("room_solved", 0) >= 1)

	# ---- a solved room stays as it is
	g.iris.x = 400.0
	g.iris.y = g.ground
	run(g, 5)
	check("... leaving it keeps the bridge, the wall and the bowl", bridge_up(g) and g.blocks[2].open and g.veins.vessel_by_id("V").full \
		and hard(g, "A") and hard(g, "B"))
	g._respawn()
	run(g, 2)
	check("... and so does a fall and a return", bridge_up(g) and hard(g, "B") and g.rooms[2].solved)

	# ---- an unsolved room resets
	g = room()
	start_a(g)
	run(g, 120)
	check("A is hard and the room is not solved", hard(g, "A") and not g.rooms[2].solved and bridge_up(g))
	g.veins.vessel_by_id("V").fill = 25
	put(g, 400.0)
	run(g, 5)
	check("leaving an unsolved room un-sets its basins and takes their glass", not hard(g, "A") and not bridge_up(g) and seen.get("room_reset", 0) >= 1)
	check("... the sluice is shut and the stir cleared", not g.veins.sluice_by_id("sA").open and int(g.veins.basin_by_id("A").count) == 0)
	check("... but a bowl keeps what it has", int(g.veins.vessel_by_id("V").fill) == 25 and not g.veins.vessel_by_id("V").full)
	g = room()
	start_a(g)
	run(g, 120)
	g._respawn()
	run(g, 2)
	check("falling back to a lantern resets the room just the same", not hard(g, "A") and not bridge_up(g))

	# ---- a vein that runs into a bowl fills it while the flow stands there
	g = room(520.0, "blue")
	var bowl := {"id": "V2", "color": "blue", "need": 20, "x": 560.0, "y": 130.0, "fill": 0, "full": false}
	g.veins.vessels.append(bowl)
	g.veins.veins.ba.end = {"kind": "vessel", "id": "V2"}
	put(g, 520.0)
	run(g, 100)
	check("a bowl is empty until a flow stands at its vein's end", int(bowl.fill) == 0)
	ice_cut(g)
	run(g, 140)
	check("a flow that reaches it fills it, frame by frame, and it announces when full", bowl.full and seen.get("vessel_full", 0) == 1)
	run(g, 400)
	check("... and it stays full when the flow goes", bowl.full and seen.get("vessel_full", 0) == 1)

	# ---- conditions
	g = room()
	check("conditions: always, never, and the lists a room is solved by", g.veins.cond("always") and not g.veins.cond("never") \
		and g.veins.all_cond("always, always") and not g.veins.all_cond("always,basin:A") and not g.veins.cond("basin:nope") \
		and g.veins.cond("valve:v1=a") and not g.veins.cond("valve:v1=b"))

	# ---- the bot walks it all: the three rooms of the debug level, in order
	g = Sim.new("purple_room")
	var bot := Bot.new()
	var deaths := 0
	var frames := 0
	var solved_at := {}
	while frames < 9000 and not g.rooms[2].solved:
		var out := bot.decide(g)
		step1(g, out)
		frames += 1
		if g.iris.state == "dead":
			deaths += 1
		for r: Dictionary in g.rooms:
			if r.solved and not solved_at.has(r.id):
				solved_at[r.id] = frames
	check("the bot solves the red room, the blue room and the two basins by walking: %s" % str(solved_at), solved_at.size() == 3 and g.rooms[2].solved)
	check("... without a fall (%d frames, %d falls)" % [frames, deaths], deaths == 0)
	check("... and the bowl is full and the bridge stands", g.veins.vessel_by_id("V").full and bridge_up(g))

	# ---- the bot, put down in the room alone, solves just that
	g = Sim.new("purple_room")
	put(g, 660.0)
	g.iris.facing = 1
	bot = Bot.new()
	frames = 0
	while frames < 4000 and not g.rooms[2].solved:
		step1(g, bot.decide(g))
		frames += 1
	check("the bot alone in Two Basins solves it in %d frames" % frames, g.rooms[2].solved and frames < 4000)

	# ---- the plan, by brute force: each move needs her to be able to get there
	var lv := Sim.level("purple_room")
	var plan: Array = lv.plans["two_basins"]
	check("the room's plan is %d moves and solves it" % plan.size(), plan_solves(plan))
	var shortest := shortest_plan(plan.size())
	check("... and no shorter plan does (%d moves is the least)" % shortest.size(), shortest.size() == plan.size())

	# ---- key mashing in the room keeps the basins whole
	var keys := ["left", "right", "up", "down", "jump", "light", "heavy", "parry", "dodge", "red", "blue"]
	var broken := ""
	var runs := 0
	for start in [650.0, 760.0, 900.0, 1040.0, 1100.0]:
		seed(9400 + runs)
		runs += 1
		var m := Sim.new("purple_room")
		m.iris.x = start
		m.iris.y = m.ground
		for f in 1500:
			var input := {}
			for k: String in keys:
				if randf() < 0.15:
					input[k] = true
			m.step(input)
			for b: Dictionary in m.veins.basins:
				if int(b.count) < 0 or int(b.count) > int(b.stir) or (b.hard and b.rects.is_empty() and not b.platform.is_empty()):
					broken = "basin %s count %s at run %d frame %d" % [b.id, b.count, runs, f]
			if hard_without_glass(m):
				broken = "glass missing at run %d frame %d" % [runs, f]
			if broken != "":
				break
		if broken != "":
			break
	check("%d runs of mashed keys across the room: the basins stay whole %s" % [runs, broken], broken == "")

	print("%d failed" % failures)
	quit(1 if failures else 0)


## A basin that is hard must have its ledges in the sim's list; one that is not must have none of them.
func hard_without_glass(m: Sim) -> bool:
	for b: Dictionary in m.veins.basins:
		for r: Array in b.platform:
			var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), 4.0)
			if m.base_platforms.has(rect) != bool(b.hard):
				return true
	return false


## Every level file that has basins passes the lint.
func _all_levels_lint() -> bool:
	var ok := true
	for name: String in ["purple", "purple_room"]:
		var g := Sim.new(name)
		if g.veins != null and not g.veins.lint().is_empty():
			print("   lint: ", name, " ", g.veins.lint())
			ok = false
	return ok


# ---------------------------------------------------------------- plans

## Can she get to x in a room as it stands? Beyond a pit, only if a ledge spans it.
func reachable(g: Sim, x: float) -> bool:
	for pit: Array in g.pits:
		if x > float(pit[1]) and float(pit[0]) > 640.0:
			var spanned := false
			for r: Rect2 in g.platforms:
				if r.position.x <= float(pit[0]) + 10.0 and r.end.x >= float(pit[1]) - 10.0 and absf(r.position.y - g.ground) < 1.0:
					spanned = true
			if not spanned:
				return false
	return true


func act(g: Sim, move: Array) -> void:
	var vs = g.veins
	var x := 0.0
	match String(move[0]):
		"slash":
			x = float(vs.sluice_by_id(String(move[1])).x) - 30.0
		"plug":
			x = float(vs.throat_by_id(String(move[1])).x) - 20.0
	if not reachable(g, x):
		run(g, 10)
		return
	put(g, x)
	if String(move[0]) == "slash":
		slash_once(g)
	else:
		ice_cut(g)
	run(g, 200)


func plan_solves(plan: Array) -> bool:
	var g := Sim.new("purple_room")
	g.iris.y = g.ground
	for move: Array in plan:
		act(g, move)
	return g.rooms[2].solved


func shortest_plan(limit: int) -> Array:
	var lv := Sim.level("purple_room")
	var moves: Array = []
	for s: Dictionary in lv.sluices:
		if float(s.x) >= 640.0:
			moves.append(["slash", String(s.id)])
	for t: Dictionary in lv.throats:
		if float(t.x) >= 640.0:
			moves.append(["plug", String(t.id)])
	var frontier: Array = [[]]
	for depth in limit + 1:
		var next: Array = []
		for seq: Array in frontier:
			if plan_solves(seq):
				return seq
			for m: Array in moves:
				var s := seq.duplicate()
				s.append(m)
				next.append(s)
		frontier = next
	return []
