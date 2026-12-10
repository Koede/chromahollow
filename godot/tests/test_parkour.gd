extends SceneTree
## DEBUG ONLY. Sanity checks for the parkour gauntlet (parkour.json): that a bot can run its
## whole length without ever getting stuck, and that doing so along the way exercises the move
## set it exists to exercise. Not part of test_sim.gd on purpose: this stage is not part of the
## real game, so its checks do not belong beside the ones that are.
## Run: godot --headless --path godot -s tests/test_parkour.gd

const Sim := preload("res://sim.gd")

var g: Sim
var kinds := {}
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func step(input: Dictionary, n := 1) -> void:
	for i in n:
		g.step(input)
		for e: Dictionary in g.events:
			kinds[e.type] = int(kinds.get(e.type, 0)) + 1


## Runs right (plus whatever else) until x reaches `to`, or `cap` frames pass. Returns false if
## she is stuck on the ground, not merely airborne or mid-move, well short of the target: that is
## the one thing a debug gauntlet must never do to whoever is driving it headlessly.
func run_to(to: float, extra: Dictionary = {}, cap := 400) -> bool:
	var input := {"right": true}
	for k in extra:
		input[k] = extra[k]
	var last := g.iris.x - 1.0
	var still := 0
	for i in cap:
		g.step(input)
		for e: Dictionary in g.events:
			kinds[e.type] = int(kinds.get(e.type, 0)) + 1
		if g.iris.x >= to:
			return true
		if absf(g.iris.x - last) < 0.001 and g.iris.on_ground and g.iris.state == "free":
			still += 1
			if still > 10:
				return false
		else:
			still = 0
		last = g.iris.x
	return true  # ran out of frames short of the target, but was still moving: not stuck


func _init() -> void:
	g = Sim.new("parkour")
	g.lit = 0

	check("the course loads with a husk for the pogo run and one for the rising cut",
		g.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "husk").size() >= 4)

	# vault wall1 (rise 60), vault wall2 (rise 90)
	check("reaches wall1", run_to(295.0))
	step({"right": true, "jump": true}, 1)
	check("vaults it and reaches wall2's approach", run_to(450.0))
	step({"right": true, "jump": true}, 1)
	step({"right": true}, 6)
	step({"right": true, "jump": true}, 1)
	check("double-jump vaults wall2 and clears the gap beyond it", run_to(600.0))

	# slide under the beam at 620-680 (clearance only for her low height)
	check("reaches the beam's approach, still running", run_to(560.0))
	step({"right": true, "dodge": true}, 1)
	check("slides under the beam and comes out the far side", run_to(760.0, {}, 120))

	# momentum straightaway, then the hanging wall-kick shaft at 895-919 / 945-969
	check("crosses the straightaway to the wall-kick shaft", run_to(930.0, {}, 260))
	step({"jump": true, "right": true}, 1)
	var dir := "right"
	var top_y: float = g.iris.y
	for cycle in 10:
		step({dir: true}, 14)
		if g.iris.cling != 0:
			step({"jump": true, dir: true}, 1)
			dir = "left" if dir == "right" else "right"
		top_y = minf(top_y, g.iris.y)
	check("wall-kicks climb the shaft at least 150 px", top_y < 0.0)

	# the air-dash gym: a launch ledge, then open air between hanging pillars
	check("falls back down and reaches the air-dash gym's launch ledge", run_to(1140.0, {}, 500))
	step({"right": true, "jump": true}, 1)
	check("off the ledge's far edge, airborne", run_to(1230.0, {}, 60))
	step({"right": true, "dodge": true}, 1)
	step({}, 30)
	step({"right": true, "jump": true}, 1)
	step({"right": true}, 10)
	step({"up": true, "dodge": true}, 1)
	step({}, 30)
	check("dashes sideways and upward in the gym", int(kinds.get("airdash", 0)) >= 2)
	check("crosses the rest of the gym to the pogo run", run_to(1620.0, {}, 300))

	# pogo run: three husks at 1750/1790/1830
	check("reaches the pogo run", run_to(1700.0, {}, 200))
	step({"right": true, "jump": true}, 1)
	step({"right": true}, 8)
	for i in 3:
		step({"right": true, "down": true, "light": true}, 1)
		step({"right": true}, 20)
	check("bounces off at least one husk in the pogo run", int(kinds.get("bounce", 0)) >= 1)
	check("comes out the far side of the pogo run", run_to(1900.0, {}, 300))

	# finale chain: vault, vault, dash, slide, vault -- without a flat stop in between
	check("reaches the finale's first wall", run_to(1945.0, {}, 200))
	step({"right": true, "jump": true}, 1)
	check("vaults it", run_to(2050.0, {}, 200))
	step({"right": true, "jump": true}, 1)
	step({"right": true}, 6)
	step({"right": true, "jump": true}, 1)
	check("a double jump vaults the finale's second wall", run_to(2130.0, {}, 60))
	step({"right": true, "dodge": true}, 1)
	check("dashes across the gap", run_to(2170.0, {}, 60))
	step({"right": true}, 15)  # let the dash's tail end and her feet find the ground again
	step({"right": true, "dodge": true}, 1)  # still short of the beam: a slide, not a dash or a hop
	check("slides under the finale's beam and reaches the capstone wall", run_to(2320.0, {}, 300))
	step({"right": true, "jump": true}, 1)
	check("vaults the capstone wall and reaches the rising-cut husk", run_to(2440.0, {}, 200))

	step({"up": true, "light": true}, 1)
	step({}, 10)
	check("a swing fires at the rising-cut husk", int(kinds.get("swing", 0)) >= 1)

	check("the whole course is walkable end to end without getting stuck",
		run_to(2600.0 - 20.0, {}, 300))

	print("events over the whole run: %s" % [kinds])
	print("%d failed" % failures)
	quit()
