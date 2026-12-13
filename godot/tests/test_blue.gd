extends SceneTree
## Run: godot --headless --path godot -s tests/test_blue.gd
## The blue world: the crossing, and every room of Wing 1 solved by a scripted run, with the ways
## that must fail.

const Sim := preload("res://sim.gd")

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


## Steps until cond(g) holds, or `cap` frames. Returns whether it held. Remembers the events it saw.
var seen := {}
func until(g: Sim, cond: Callable, cap := 900, input: Dictionary = {}) -> bool:
	for i in cap:
		if cond.call(g):
			return true
		g.step(input)
		for e: Dictionary in g.events:
			seen[e.type] = true
	return cond.call(g)


func walk_to(g: Sim, x: float, cap := 900) -> void:
	until(g, func(h: Sim) -> bool: return h.iris.x >= x, cap, {"right": true})


## Off a ledge to the right: a jump, the second jump at the top, then (cut) a cut low over water at
## `top`, and/or (dash) an air dash on the way down.
func hop(g: Sim, cut: bool, top := 156.0, dash := false) -> void:
	var t := 0
	var second := false
	var cut_done := false
	var dashed := false
	var y0 := g.iris.y
	while t < 300:
		var input := {"right": true}
		if t == 0:
			input["jump"] = true
		if not second and g.iris.vy > 0.0 and t > 5:
			input["jump"] = true
			second = true
		elif cut and second and not cut_done and g.iris.vy > 0.0 and g.iris.y > top - 42.0:
			input["light"] = true
			cut_done = true
		elif dash and second and not dashed and g.iris.vy > 0.0:
			input["dodge"] = true
			dashed = true
		g.step(input)
		for e: Dictionary in g.events:
			seen[e.type] = true
		t += 1
		if (g.iris.on_ground and t > 12) or g.iris.y > maxf(y0, g.ground) + 8.0:
			return


## A short hop from the lip down onto the slab just made: steer only until she is over it.
func onto_slab(g: Sim) -> void:
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.x >= float(h.ice.x) - 6.0, 60, {"right": true})
	until(g, func(h: Sim) -> bool: return h.iris.on_ground, 90)


func at(beat: String) -> Sim:
	var g := Sim.new("blue")
	g.skip_to(beat)
	g.step({"blue": true})
	seen = {}
	return g


func landed(g: Sim, past: float, y := 150.0) -> bool:
	return g.iris.on_ground and absf(g.iris.y - y) < 0.5 and g.iris.x > past


## Onto the ferryman's boat from the jetty.
func aboard() -> Sim:
	var g := Sim.new("blue")
	until(g, func(h: Sim) -> bool: return h.on_boat(), 200, {"right": true})
	g.step({})
	return g


func crossing() -> void:
	var g := Sim.new("blue")
	g.step({"blue": true})
	check("crossing: blue is locked on the jetty", g.iris.stance == "" and not g.has_blue)
	g = aboard()
	run(g, 2)
	check("crossing: stepping aboard grants blue and the boat pushes off", g.has_blue and g.boat.on)
	g.step({"blue": true})
	var x0 := g.iris.x
	var b0: float = g.boat.x
	until(g, func(h: Sim) -> bool: return h.boat.x >= h.boat.to, 3000)
	check("crossing: the boat carries her and stalls short of the far side",
		g.on_boat() and absf((g.iris.x - x0) - (g.boat.x - b0)) < 0.01)
	var dry := aboard()
	until(dry, func(h: Sim) -> bool: return h.boat.x >= h.boat.to, 3000)
	walk_to(dry, dry.boat.x + 44.0)
	hop(dry, false, 156.0, true)
	var fell := until(dry, func(h: Sim) -> bool: return h.lit == 0 and h.iris.x < 60.0 and h.boat.x == h.boat.from, 600)
	check("crossing: without ice she sinks and comes back to the jetty, and the boat comes back for her", fell and not dry.boat.on)
	walk_to(g, g.boat.x + 44.0)
	hop(g, true)
	check("crossing: a blue cut low over the water freezes a slab, and she lands on it", g.on_ice())
	walk_to(g, g.ice.x + 10.0)
	hop(g, false)
	check("crossing: from the slab she reaches the landing", landed(g, 846.0))


func font() -> void:
	var g := at("font")
	var w := g.basin("font")
	check("font: the font is dry, and a fall", w.dry)
	walk_to(g, 1035.0)
	g.step({"light": true})
	until(g, func(h: Sim) -> bool: return h.gates.font, 30)
	check("font: a cut rings its bell, and no ice comes of it", g.gates.font and seen.has("bell") and g.ice.is_empty())
	check("font: the font fills to its lips", until(g, func(_h: Sim) -> bool: return float(w.top) <= 156.01, 400) and w.deep)
	walk_to(g, 1136.0)
	run(g, 10)
	g.step({"light": true})
	run(g, 30)
	walk_to(g, float(g.ice.x) - 4.0)
	run(g, 20)
	hop(g, true)
	walk_to(g, float(g.ice.x) + 10.0)
	hop(g, false, 156.0, true)
	check("font: two slabs and a dash across", landed(g, 1480.0))
	var n := at("font")
	walk_to(n, 1136.0)
	run(n, 10)
	n.step({"light": true})
	run(n, 2)
	check("font: without the bell there is nothing to freeze", n.ice.is_empty())
	run(n, 30)
	hop(n, false, 156.0, true)
	check("font: and the dry font is a fall", until(n, func(h: Sim) -> bool: return h.iris.x < 1000.0 and h.iris.on_ground, 300))


func twins() -> void:
	var g := at("twins")
	var west := g.basin("west")
	var east := g.basin("east")
	var before: float = (west.x1 - west.x0) * float(west.top) + (east.x1 - east.x0) * float(east.top)
	walk_to(g, 1655.0)
	g.step({"light": true})
	until(g, func(h: Sim) -> bool: return h.gates.twins, 30)
	check("twins: the bell opens the way between the cisterns", g.gates.twins)
	until(g, func(_h: Sim) -> bool: return float(west.top) >= 169.99, 600)
	var after: float = (west.x1 - west.x0) * float(west.top) + (east.x1 - east.x0) * float(east.top)
	check("twins: the water stands level, and none is lost", absf(float(west.top) - float(east.top)) < 0.01 and absf(before - after) < 0.01)
	walk_to(g, 1934.0)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.on_ground and absf(h.iris.y - 150.0) < 0.5 and h.iris.x > 1940.0, 300, {"right": true})
	check("twins: she wades the west cistern and climbs out", landed(g, 1940.0))
	walk_to(g, 2036.0)
	run(g, 10)
	g.step({"light": true})
	run(g, 19)
	onto_slab(g)
	run(g, 20)
	hop(g, true, 170.0)
	walk_to(g, float(g.ice.x) + 10.0)
	hop(g, false, 170.0, true)
	check("twins: two slabs on the east cistern and across", landed(g, 2380.0))
	var n := at("twins")
	walk_to(n, 1760.0)
	check("twins: without the bell the west cistern drowns her", until(n, func(_h: Sim) -> bool: return seen.has("drowned"), 600))


func well() -> void:
	var g := at("well")
	var w := g.basin("well")
	walk_to(g, 2616.0)
	run(g, 10)
	g.step({"light": true})
	run(g, 2)
	check("well: at low tide the well is too shallow to freeze", g.ice.is_empty() and not w.deep)
	run(g, 30)
	until(g, func(h: Sim) -> bool: return h.tide_stage() == "rise" and float(w.top) <= 190.0, 1200)
	g.step({"light": true})
	check("well: on the rising tide a cut freezes it", g.ice.get("kind", "") == "slab")
	run(g, 19)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.x >= 2634.0, 60, {"right": true})
	until(g, func(h: Sim) -> bool: return h.on_ice(), 120)
	check("well: she stands on the slab as the water lifts it", g.on_ice())
	until(g, func(_h: Sim) -> bool: return float(w.top) <= 30.01, 400)
	check("well: high tide carries her up", g.on_ice() and g.iris.y < 40.0)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.on_ground and absf(h.iris.y + 10.0) < 0.5, 200, {"right": true})
	check("well: and she steps onto the high wall", g.iris.on_ground and absf(g.iris.y + 10.0) < 0.5)


func culvert() -> void:
	var g := at("culvert")
	walk_to(g, 3156.0)
	run(g, 10)
	var toll := func(h: Sim) -> bool:
		for e: Dictionary in h.events:
			if e.type == "tide_toll" and e.next == "fall":
				return true
		return false
	until(g, toll, 1700)
	g.step({"light": true})
	check("culvert: the slab is made as the ebb is tolled", g.ice.get("kind", "") == "slab")
	run(g, 19)
	walk_to(g, 3172.0, 60)
	run(g, 10)
	check("culvert: she is on the slab, under the low roof", g.on_ice())
	until(g, func(h: Sim) -> bool: return h.ice.is_empty() or float(h.ice.x) >= 3343.9, 300)
	check("culvert: the ebb carries the slab through", not g.ice.is_empty() and g.on_ice())
	walk_to(g, 3348.0, 60)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return landed(h, 3360.0), 200, {"right": true})
	check("culvert: and she climbs out on the far side", landed(g, 3360.0))


func step_room() -> void:
	var g := at("step")
	var husk: Sim.Foe = null
	for f: Sim.Foe in g.foes:
		if f.kind == "husk":
			husk = f
	walk_to(g, 3550.0)
	var ready := until(g, func(_h: Sim) -> bool: return husk.state == "windup" and husk.t == int(husk.spec.windup) - 4, 400)
	g.step({"parry": true})
	until(g, func(_h: Sim) -> bool: return husk.frozen > 0, 12)
	check("step: a blue parry freezes the husk", ready and husk.frozen > 0)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.x >= husk.x - 2.0, 60, {"right": true})
	until(g, func(h: Sim) -> bool: return h.iris.on_ground, 60)
	check("step: she stands on its head", g.iris.on_ground and absf(g.iris.y - (husk.y - float(husk.spec.tall))) < 0.5)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.vy > 0.0, 60, {"right": true})
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.vy > 0.0, 60, {"right": true})
	g.step({"up": true, "dodge": true})
	until(g, func(h: Sim) -> bool: return h.iris.on_ground, 120, {"right": true})
	check("step: from the frozen husk she reaches the high wall", absf(g.iris.y + 10.0) < 0.5)
	var k := at("step")
	for f: Sim.Foe in k.foes:
		if f.kind == "husk":
			f.enter("dead")
	check("step: a killed husk rises again", until(k, func(_h: Sim) -> bool: return seen.has("reform"), 400))


func stair() -> void:
	var g := at("stair")
	walk_to(g, 4080.0)
	run(g, 10)
	g.step({"light": true})
	check("stair: a cut freezes the falling water into a wall", g.ice.get("kind", "") == "fall")
	run(g, 19)
	until(g, func(h: Sim) -> bool: return h.iris.wall == 1, 60, {"right": true})
	g.step({"right": true, "jump": true})
	# the climb: a kick each time she holds the ice
	var climbed := false
	for i in 240:
		g.step({"right": true, "jump": g.iris.cling == 1})
		if g.iris.on_ground and g.iris.y <= -19.5:
			climbed = true
			break
	check("stair: she climbs the frozen fall onto the ledge", climbed)
	var n := at("stair")
	walk_to(n, 4100.0)
	n.ice_cool = 0
	n.step({"light": true})
	check("stair: standing in the water, a cut freezes nothing", n.ice.is_empty())


func weep() -> void:
	var g := at("weep")
	var w := g.basin("weep")
	walk_to(g, 4440.0)
	run(g, 10)
	g.step({"light": true})
	check("weep: a cut freezes the fall at its spout", g.ice.get("kind", "") == "fall")
	until(g, func(_h: Sim) -> bool: return float(w.top) >= 166.01, 300)
	check("weep: with the fall stopped the basin drains", float(w.top) >= 166.0)
	walk_to(g, 4694.0)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return landed(h, 4700.0), 200, {"right": true})
	check("weep: she crosses the bed and climbs out", landed(g, 4700.0) and not seen.has("drowned"))
	var n := at("weep")
	walk_to(n, 4500.0, 200)
	check("weep: while it falls the basin drowns her", until(n, func(_h: Sim) -> bool: return seen.has("drowned"), 600))


func cistern() -> void:
	var g := at("cistern")
	var w := g.basin("cistern")
	walk_to(g, 4860.0)
	run(g, 10)
	g.step({"light": true})
	until(g, func(h: Sim) -> bool: return h.gates.tears, 30)
	check("cistern: the bell sets the tears falling", g.gates.tears)
	walk_to(g, 4956.0)
	run(g, 10)
	until(g, func(_h: Sim) -> bool: return float(w.top) <= 160.0, 400)
	g.step({"light": true})
	run(g, 19)
	walk_to(g, float(g.ice.x) - 4.0)
	run(g, 20)
	hop(g, true)
	walk_to(g, float(g.ice.x) - 4.0)
	run(g, 20)
	hop(g, true)
	check("cistern: a chain of slabs across the rising water", g.on_ice() and g.iris.x > 5200.0)
	walk_to(g, minf(float(g.ice.x) + 10.0, 5300.0))
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.x >= 5316.0, 60, {"right": true})
	g.step({"right": true, "light": true})
	check("cistern: a cut in the air freezes the falling tears", g.ice.get("kind", "") == "fall")
	var climbed := false
	for i in 300:
		g.step({"right": true, "jump": g.iris.cling == 1})
		if g.iris.on_ground and g.iris.y <= -119.5:
			climbed = true
			break
	check("cistern: she climbs the frozen tears onto the wall", climbed)
	# (it used to end the stage here: past the cistern's wall the cathedral goes on, into the Nave, and only the blue taken at the
	# Altar and the dock end it)
	walk_to(g, 5600.0, 400)
	check("cistern: past the wall she walks on into the Nave, and the stage does not end", g.iris.x >= 5600.0 and not g.done and g.lit == 9)


func _init() -> void:
	crossing()
	font()
	twins()
	well()
	culvert()
	step_room()
	stair()
	weep()
	cistern()
	print("%d failed" % failures)
	quit(1 if failures else 0)
