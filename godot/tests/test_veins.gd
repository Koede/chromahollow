extends SceneTree
## The Violet Hospice's veins (veins.gd), in the debug room purple_room.json: the flow, the sluice, the valve, the
## dam and the thaw, the gates, and the rooms that reset. Slice 1 of the purple build plan.
## Run: godot --headless --path godot -s tests/test_veins.gd

const Sim := preload("res://sim.gd")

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


func count(g: Sim, kind: String) -> int:
	var n := 0
	for e: Dictionary in g.events:
		n += 1 if e.type == kind else 0
	return n


## A fresh debug room with her standing at x, facing right, in a stance.
func room(x := 40.0, stance := "") -> Sim:
	var g := Sim.new("purple_room")
	g.iris.x = x
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = stance
	seen.clear()
	return g


## Cuts until the third (the slash) has been swung once, then lets the swing finish. Returns the slashes made.
func slash_once(g: Sim) -> int:
	g.iris.stance = "red"
	var slashes := 0
	for i in 90:
		var press: bool = slashes == 0 and i % 6 == 0
		step1(g, {"light": press})
		for e: Dictionary in g.events:
			if e.type == "swing" and e.get("slash", false):
				slashes += 1
	run(g, 40)
	return slashes


## One blue cut, and the swing it starts finishing.
func ice_cut(g: Sim) -> void:
	g.iris.stance = "blue"
	run(g, 12)
	step1(g, {"light": true})
	run(g, 30)


func flow_at(g: Sim, vein: String) -> bool:
	return g.veins.present(vein)


func _init() -> void:
	# ---- the level
	var g := room()
	var vs = g.veins
	check("the level's veins are read, with their lengths", vs.veins.size() == 14 and absf(float(vs.veins.r1.len) - 160.0) < 0.01 \
		and absf(float(vs.veins.ba.len) - 114.0) < 0.01)
	check("only the veins no valve or fork feeds are sources", vs.flows.has("r1") and vs.flows.has("b1") and vs.flows.size() == 6)
	check("a sluice and a throat know how far along their vein they stand", absf(float(vs.sluices[0].d) - 80.0) < 0.01 \
		and absf(float(vs.throats[0].d) - 60.0) < 0.01)

	# ---- flow
	run(g, 20)
	check("a flow runs at 2 px a frame", absf(float(vs.flows.r1.front) - 40.0) < 0.01)
	run(g, 100)
	check("a closed sluice stops the red flow where the seam is", absf(float(vs.flows.r1.front) - 80.0) < 0.01 and not flow_at(g, "r1"))
	check("and nothing is behind it: the gate stays shut", not vs.gates[0].open and not g.blocks[0].open)
	run(g, 60)
	check("the blue flow runs to the end of its vein and on down the drain", flow_at(g, "b1") and flow_at(g, "bb") and not flow_at(g, "ba"))
	check("a flow that reaches an end with no gate is just a drain: it opens nothing", not vs.gates[1].open)

	# ---- the sluice
	g = room(90.0, "red")
	check("a slash opens a sluice 30 px ahead of her", slash_once(g) == 1 and vs_open(g, "s1"))
	check("... with its event", seen.get("sluice_open", 0) == 1)
	g = room(40.0, "red")
	slash_once(g)
	check("... and not one 80 px ahead, beyond the 64 px reach", not vs_open(g, "s1"))
	g = room(125.0, "red")
	slash_once(g)
	check("... but one just behind her is cut too (as a sealed way is)", vs_open(g, "s1"))
	g = room(140.0, "red")
	slash_once(g)
	check("... and one well behind her is not", not vs_open(g, "s1"))
	g = room(90.0, "blue")
	run(g, 5)
	for i in 70:
		g.step({"light": i % 6 == 0})
	check("a blue cut opens nothing: only the red slash does", not vs_open(g, "s1"))
	g = room(90.0, "red")
	slash_once(g)
	var again := slash_once(g)
	check("a second slash on an open sluice does nothing, and its event does not repeat", again >= 1 and seen.get("sluice_open", 0) == 1)

	# ---- red flow after the slash, and the valve
	g = room(90.0, "red")
	run(g, 20)
	slash_once(g)
	run(g, 100)
	check("an open sluice lets the red through, to the valve and down its first branch (a dead end)", flow_at(g, "r1") and flow_at(g, "rb") and not flow_at(g, "ra"))
	check("... which opens nothing", not g.veins.gates[0].open)
	g.iris.x = 170.0
	g.iris.y = g.ground
	g.iris.facing = 1
	slash_once(g)
	check("a slash flips the valve to its other branch", g.veins.valves[0].branch == "b" and seen.get("valve", 0) == 1)
	run(g, 120)
	check("the flow runs again down the new branch, to the gate", flow_at(g, "ra") and g.veins.gates[0].open)
	check("the gate takes its wall away", g.blocks[0].open and seen.get("gate_open", 0) == 1)
	check("and the room is solved, and stays so", g.rooms[0].solved and seen.get("room_solved", 0) == 1)

	# a valve flips once a swing and is slow to flip again
	g = room(170.0, "red")
	g.step({})
	g.iris.stance = "red"
	var flips := 0
	for i in 200:
		g.step({"light": i % 5 == 0})
		for e: Dictionary in g.events:
			flips += 1 if e.type == "valve" else 0
	check("a valve flips no more than once every %d frames (%d flips in 200 frames of mashing)" % [g.veins.VALVE_WAIT, flips], flips >= 2 and flips <= 200 / g.veins.VALVE_WAIT)
	var before: String = g.veins.valves[0].branch
	g = room(170.0, "red")
	slash_once(g)
	var one: String = g.veins.valves[0].branch
	slash_once(g)
	check("a second slash flips it back", one == "b" and g.veins.valves[0].branch == "a" and before != "")

	# the flow beyond a flipped valve is gone, and the new branch fills from the valve on
	g = room(90.0, "red")
	slash_once(g)
	run(g, 200)
	check("before the flip the red stands at the end of the dead branch", flow_at(g, "rb"))
	g.iris.x = 170.0
	g.iris.y = g.ground
	slash_once(g)
	check("a flip empties the old branch at once", not flow_at(g, "rb") and float(g.veins.flows.r1.front) <= float(g.veins.veins.r1.len) + 84.0)

	# ---- the throat, the dam and the thaw
	g = room(520.0, "blue")
	run(g, 200)
	check("without a dam the blue fork takes its default, the drain", flow_at(g, "bb") and not flow_at(g, "ba") and not g.veins.gates[1].open)
	ice_cut(g)
	check("a blue cut at the throat lays a slab that plugs it: a dam", g.veins.throats[0].plugged and g.ice.kind == "vslab" and seen.get("dam", 0) == 1)
	check("... and the slab is a ledge", g.platforms.size() > g.base_platforms.size())
	run(g, 60)
	check("the fork turns the flow to the other branch", not flow_at(g, "bb") and flow_at(g, "ba"))
	run(g, 60)
	check("it reaches the gate and opens it", g.veins.gates[1].open and g.blocks[1].open and g.rooms[1].solved)
	var t0: int = g.ice.t if not g.ice.is_empty() else -1
	run(g, 240)
	check("the slab thaws after its 240 frames, with a crack before it", g.ice.is_empty() and seen.get("thaw", 0) == 1 and seen.get("ice_crack", 0) == 1 and t0 >= 0)
	check("... and the throat is open again, the drain runs, and the gate stays open", not g.veins.throats[0].plugged and flow_at(g, "bb") and g.veins.gates[1].open)

	# a second slab restarts the count
	g = room(520.0, "blue")
	ice_cut(g)
	run(g, 150)
	var age: int = g.ice.t
	ice_cut(g)
	check("a second slab in the throat restarts its 240 frames, and the dam never lapses",
		g.ice.t < age and g.veins.throats[0].plugged and seen.get("thaw", 0) == 0 and seen.get("dam", 0) == 1)

	# a slab elsewhere on the channel is only a stepping stone
	g = room(455.0, "blue")
	ice_cut(g)
	check("a slab away from the throat makes a ledge and plugs nothing", g.ice.kind == "vslab" and g.ice.throat == "" and not g.veins.throats[0].plugged)
	g = room(300.0, "blue")
	ice_cut(g)
	check("a cut over no water makes no ice", g.ice.is_empty())
	g = room(520.0, "red")
	run(g, 12)
	g.step({"light": true})
	run(g, 30)
	check("only a blue cut makes ice", g.ice.is_empty())

	# ---- rooms reset unless solved
	g = room(90.0, "red")
	slash_once(g)
	check("the sluice is open", vs_open(g, "s1"))
	g.iris.x = 400.0
	g.iris.y = g.ground
	run(g, 5)
	check("leaving an unsolved room shuts its sluice and empties its flow", not vs_open(g, "s1") and seen.get("room_reset", 0) == 1 \
		and float(g.veins.flows.r1.front) < 12.0)
	g = room(90.0, "red")
	slash_once(g)
	g.iris.x = 170.0
	slash_once(g)
	run(g, 300)
	check("... a solved one keeps what she did", g.rooms[0].solved and g.veins.gates[0].open)
	g.iris.x = 400.0
	g.iris.y = g.ground
	run(g, 5)
	check("... leaving it changes nothing", g.veins.gates[0].open and g.blocks[0].open and g.veins.valves[0].branch == "b" and seen.get("room_reset", 0) == 0)
	g = room(520.0, "blue")
	ice_cut(g)
	g.iris.x = 100.0
	g.iris.y = g.ground
	run(g, 5)
	check("leaving a room melts the slab in it", g.ice.is_empty() and seen.get("room_reset", 0) == 1)
	g = room(90.0, "red")
	slash_once(g)
	g._respawn()
	run(g, 2)
	check("coming back from a fall, an unsolved room is as it was", not vs_open(g, "s1"))

	# ---- the plans: the shortest way to solve each room, by brute force from its first state
	var lv := Sim.level("purple_room")
	for room_id: String in ["red_room", "blue_room"]:   # Two Basins is test_basins.gd's
		var plan: Array = lv.plans[room_id]
		check("plan for %s is %d moves and solves it" % [room_id, plan.size()], solves(room_id, plan))
		var shortest := shortest_plan(room_id, plan.size())
		check("... and no plan of %d fewer moves does" % [plan.size() - shortest.size() if shortest.size() < plan.size() else 1], shortest.size() == plan.size())

	# ---- key mashing never corrupts the flow
	var keys := ["left", "right", "up", "down", "jump", "light", "heavy", "parry", "dodge", "red", "blue"]
	var broken := ""
	var runs := 0
	for start in [30.0, 100.0, 170.0, 330.0, 500.0]:
		for n in 3:
			seed(9100 + runs)
			runs += 1
			var m := Sim.new("purple_room")
			m.iris.x = start
			m.iris.y = m.ground
			m.grant("purple")
			for f in 1500:
				var input := {}
				for k: String in keys:
					if randf() < 0.15:
						input[k] = true
				m.step(input)
				for src: String in m.veins.flows:
					var fl: Dictionary = m.veins.flows[src]
					if float(fl.front) < -0.01 or float(fl.front) > float(fl.len) + 0.01 or float(fl.len) > 1000.0:
						broken = "flow %s front %s len %s at run %d frame %d" % [src, fl.front, fl.len, runs, f]
				var kind: String = String(m.ice.get("kind", ""))
				if kind != "" and kind != "vslab":
					broken = "ice kind %s" % kind
				for t: Dictionary in m.veins.throats:
					if t.plugged and String(m.ice.get("throat", "")) != t.id:
						broken = "throat %s plugged without a slab" % t.id
				if broken != "":
					break
			if broken != "":
				break
		if broken != "":
			break
	check("%d runs of mashed keys from every part of the room: the flow state stays whole %s" % [runs, broken], broken == "")

	print("%d failed" % failures)
	quit(1 if failures else 0)


func vs_open(g: Sim, id: String) -> bool:
	return bool(g.veins.sluice_by_id(id).open)


# ---------------------------------------------------------------- plans

## Do one move of a plan in a fresh or running room: she is put where the move needs, then makes it.
func act(g: Sim, move: Array) -> void:
	var vs = g.veins
	match String(move[0]):
		"slash":
			var s: Dictionary = vs.sluice_by_id(String(move[1]))
			g.iris.x = float(s.x) - 30.0
			g.iris.y = g.ground
			g.iris.facing = 1
			slash_once(g)
		"flip":
			var v: Dictionary = vs.valve_by_id(String(move[1]))
			g.iris.x = float(v.x) - 30.0
			g.iris.y = g.ground
			g.iris.facing = 1
			slash_once(g)
		"plug":
			var t: Dictionary = vs.throat_by_id(String(move[1]))
			g.iris.x = float(t.x) - 20.0
			g.iris.y = g.ground
			g.iris.facing = 1
			ice_cut(g)
	run(g, 200)


func room_solved(g: Sim, room_id: String) -> bool:
	for r: Dictionary in g.rooms:
		if r.id == room_id:
			return r.solved
	return false


func solves(room_id: String, plan: Array) -> bool:
	var g := Sim.new("purple_room")
	g.iris.y = g.ground
	for move: Array in plan:
		act(g, move)
	return room_solved(g, room_id)


## The moves a room offers: every sluice and valve in it, and its throats.
func moves_of(room_id: String) -> Array:
	var lv := Sim.level("purple_room")
	var room: Dictionary = {}
	for r: Dictionary in lv.rooms:
		if r.id == room_id:
			room = r
	var out: Array = []
	for s: Dictionary in lv.get("sluices", []):
		if float(s.x) >= float(room.x0) and float(s.x) < float(room.x1):
			out.append(["slash", String(s.id)])
	for v: Dictionary in lv.get("valves", []):
		if float(v.x) >= float(room.x0) and float(v.x) < float(room.x1):
			out.append(["flip", String(v.id)])
	for t: Dictionary in lv.get("throats", []):
		if float(t.x) >= float(room.x0) and float(t.x) < float(room.x1):
			out.append(["plug", String(t.id)])
	return out


## The shortest sequence of moves that solves a room, found by trying every one up to `limit` long.
func shortest_plan(room_id: String, limit: int) -> Array:
	var moves := moves_of(room_id)
	var frontier: Array = [[]]
	for depth in limit + 1:
		var next: Array = []
		for seq: Array in frontier:
			if solves(room_id, seq):
				return seq
			for m: Array in moves:
				var s := seq.duplicate()
				s.append(m)
				next.append(s)
		frontier = next
	return []


func _unused() -> void:
	pass
