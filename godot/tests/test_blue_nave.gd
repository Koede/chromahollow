extends SceneTree
## The blue world's Wing 2 and 3 (the Nave, the belfry and the undercroft), every room solved by a scripted run with the ways that
## must fail: the mourners in the shallows, the pallbearer across the drained nave, the choir's tide, the belfry's tears and the
## flooded undercroft. Run: godot --headless --path godot -s tests/test_blue_nave.gd

const Sim := preload("res://sim.gd")

var failures := 0
var seen := {}


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func run(g: Sim, frames: int, input: Dictionary = {}) -> void:
	for i in frames:
		g.step(input)
		for e: Dictionary in g.events:
			seen[e.type] = true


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


func at(beat: String) -> Sim:
	var g := Sim.new("blue")
	g.skip_to(beat)
	g.step({"blue": true})
	seen = {}
	return g


func foes_of(g: Sim, kind: String) -> Array:
	var out := []
	for f: Sim.Foe in g.foes:
		if f.kind == kind:
			out.append(f)
	return out


## Parries the foe's blow in blue, at the right moment, and says whether it froze.
func parry_it(g: Sim, f: Sim.Foe) -> bool:
	var ready := until(g, func(_h: Sim) -> bool: return f.state == "windup" and f.t >= int(f.spec.windup) - 4, 600)
	if not ready:
		return false
	g.step({"parry": true})
	return until(g, func(_h: Sim) -> bool: return f.frozen > 0, 14)


## The pallbearer's slam is a strong one: no shield, but a hop through it in blue freezes it all the same.
func dodge_it(g: Sim, f: Sim.Foe) -> bool:
	var ready := until(g, func(_h: Sim) -> bool: return f.state == "windup" and f.t >= g.windup_of(f, int(f.spec.windup)) - 4, 600)
	if not ready:
		return false
	g.step({"dodge": true})
	return until(g, func(_h: Sim) -> bool: return f.frozen > 0, 14)


func veil() -> void:
	var g := at("veil")
	var ms := foes_of(g, "mourner")
	check("veil: two mourners wait in the shallows", g.lit == 9 and ms.size() >= 2 and not g.water_at(5800.0).is_empty() and not g.water_at(5800.0).deep)
	var dry := at("veil")
	var wet := at("veil")
	dry.iris.x = 5600.0
	wet.iris.x = 5720.0
	run(dry, 30, {"right": true})
	run(wet, 30, {"right": true})
	check("veil: she wades the shallows slower than she walks the stone", wet.iris.x - 5720.0 < (dry.iris.x - 5600.0) * 0.85)
	var m: Sim.Foe = ms[0]
	walk_to(g, 5800.0)
	check("veil: the first mourner wakes as she comes near", until(g, func(_h: Sim) -> bool: return m.awake, 200, {"right": true}))
	check("veil: a blue parry freezes the mourner", parry_it(g, m) and seen.has("freeze"))
	# frozen, it stands where it is: she walks up through the shallows and cuts it down before it thaws
	var cuts := 0
	var thawed := false
	while m.state != "dead" and cuts < 400:
		g.step({"light": cuts % 14 == 0 and absf(m.x - g.iris.x) < 40.0, "right": absf(m.x - g.iris.x) > 24.0})
		thawed = thawed or (m.frozen == 0 and m.state != "dead")
		cuts += 1
	check("veil: the mourner falls to the sword while it is frozen", m.state == "dead" and not thawed)


## Cuts at a foe in front of her for up to `cap` frames, closing to it, until `done` holds.
func cut_at(g: Sim, f: Sim.Foe, done: Callable, cap := 300) -> bool:
	var n := 0
	while n < cap and not done.call(f):
		g.step({"light": n % 14 == 0 and absf(f.x - g.iris.x) < 44.0, "right": f.x - g.iris.x > 30.0, "left": g.iris.x - f.x > 30.0})
		n += 1
	return done.call(f)


func bearers() -> void:
	var g := at("bearers")
	var w := g.basin("nave")
	var pb: Sim.Foe = foes_of(g, "pallbearer")[0]
	check("bearers: the nave is a full cistern, and a pallbearer stands past it", w.deep and pb.x > 6800.0)
	var n := at("bearers")
	walk_to(n, 6560.0)
	run(n, 4, {"right": true})
	check("bearers: without the bell the nave drowns her", until(n, func(_h: Sim) -> bool: return seen.has("drowned"), 400, {"right": true}))
	seen = {}
	walk_to(g, 6400.0)
	g.step({"light": true})
	until(g, func(h: Sim) -> bool: return h.gates.nave, 30)
	check("bearers: a cut rings the bell and the nave drains", g.gates.nave and until(g, func(_h: Sim) -> bool: return w.dry, 400))
	walk_to(g, 6556.0)
	until(g, func(h: Sim) -> bool: return h.iris.y > 185.0, 60, {"right": true})
	walk_to(g, 6750.0, 400)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.on_ground and absf(h.iris.y - 150.0) < 0.5 and h.iris.x > 6760.0, 200, {"right": true})
	check("bearers: she crosses the bed and climbs out the far side", g.iris.on_ground and absf(g.iris.y - 150.0) < 0.5 and g.iris.x > 6760.0 and not seen.has("drowned"))
	check("bearers: the pallbearer wakes", until(g, func(_h: Sim) -> bool: return pb.awake, 200))
	var hp0 := pb.hp
	# its coffin turns the blade from the front
	until(g, func(_h: Sim) -> bool: return absf(pb.x - g.iris.x) < 44.0, 400, {"right": true})
	g.step({"light": true})
	run(g, 14)
	check("bearers: a cut from the front glances off the coffin", pb.hp == hp0)
	check("bearers: its slam is hopped through in blue, and the bearer is frozen", dodge_it(g, pb))
	var hit := cut_at(g, pb, func(f: Sim.Foe) -> bool: return f.hp < hp0)
	check("bearers: frozen, it can be cut", hit)
	# cut while it reels, hop through when it rears back again
	for i in 1500:
		if pb.state == "dead":
			break
		var rearing := pb.state == "windup" and pb.t == g.windup_of(pb, int(pb.spec.windup)) - 4
		var open := pb.state == "stagger" or pb.frozen > 0
		g.step({"dodge": rearing, "light": open and i % 14 == 0 and absf(pb.x - g.iris.x) < 44.0,
			"right": not rearing and pb.x - g.iris.x > 30.0, "left": not rearing and g.iris.x - pb.x > 30.0})
	check("bearers: it falls to hops and the cuts that follow", pb.state == "dead")


func choir() -> void:
	var g := at("choir")
	var w := g.basin("choir")
	var m: Sim.Foe = null
	for f: Sim.Foe in foes_of(g, "mourner"):
		if f.x > 7500.0 and f.x < 7800.0:
			m = f
	check("choir: a mourner stands on the high wall, past the tidal well", m != null and absf(m.y + 10.0) < 0.5)
	walk_to(g, 7396.0)
	run(g, 10)
	g.step({"light": true})
	run(g, 2)
	check("choir: at low tide the well is too shallow to freeze", g.ice.is_empty() and not w.deep)
	run(g, 30)
	until(g, func(h: Sim) -> bool: return h.tide_stage() == "rise" and float(w.top) <= 190.0, 1200)
	g.step({"light": true})
	check("choir: on the rising tide a cut freezes it", g.ice.get("kind", "") == "slab")
	run(g, 19)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.x >= 7414.0, 60, {"right": true})
	until(g, func(h: Sim) -> bool: return h.on_ice(), 120)
	until(g, func(_h: Sim) -> bool: return float(w.top) <= 30.01, 400)
	check("choir: high tide carries her up", g.on_ice() and g.iris.y < 40.0)
	g.step({"right": true, "jump": true})
	until(g, func(h: Sim) -> bool: return h.iris.on_ground and absf(h.iris.y + 10.0) < 0.5, 200, {"right": true})
	check("choir: and she steps onto the high wall", g.iris.on_ground and absf(g.iris.y + 10.0) < 0.5)
	seen = {}
	check("choir: the mourner wakes", until(g, func(_h: Sim) -> bool: return m.awake, 300, {"right": true}))
	var hp := g.iris.hp
	check("choir: its wail, not answered, costs a hit", until(g, func(h: Sim) -> bool: return h.iris.hp < hp or seen.has("hurt"), 300) and g.iris.hp < hp)
	var k := at("choir")
	k.iris.x = 7500.0
	k.iris.y = -10.0
	k.iris.stance = ""
	var m2: Sim.Foe = null
	for f: Sim.Foe in foes_of(k, "mourner"):
		if f.x > 7500.0 and f.x < 7800.0:
			m2 = f
	until(k, func(_h: Sim) -> bool: return m2.awake, 300, {"right": true})
	var cued := until(k, func(_h: Sim) -> bool: return m2.state == "windup" and m2.t >= int(m2.spec.windup) - 4, 600)
	k.step({"parry": true})
	check("choir: a white parry deflects the wail and does not freeze it",
		cued and until(k, func(_h: Sim) -> bool: return m2.state == "stagger", 14) and m2.frozen == 0)


## Off a ledge to the right: a jump, the second jump at the top, then (cut) a cut low over water at `top`, and/or (dash) an air dash
## on the way down. (The same hop as test_blue.gd's.)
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


func belfry() -> void:
	var g := at("belfry")
	check("belfry: three columns of tears stand in the hall, a bell-ringer beyond the first", g.drips.size() == 3 and g.ringer_x > 8000.0 and g.ringer_x < 8200.0)
	# each column is marked 36 frames before its drop, and the drop is the event
	var marks := []
	var falls := []
	var tolls := 0
	for i in 700:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "drip_mark" and absf(e.pos.x - 8200.0) < 1.0:
				marks.append(g.frame)
			elif e.type == "tear" and absf(e.pos.x - 8200.0) < 1.0:
				falls.append(g.frame)
			elif e.type == "ringer_toll":
				tolls += 1
	var after_first := falls.filter(func(f: int) -> bool: return f > marks[0])
	check("belfry: the mark shows 36 frames before each drop, every 150 frames",
		marks.size() >= 3 and after_first.size() >= 2 and after_first[0] - marks[0] == 36 and after_first[1] - after_first[0] == 150)
	check("belfry: the ringer tolls the hour", tolls >= 1)
	# under a drop as it falls: a hit
	var u := at("belfry")
	u.iris.x = 8200.0
	until(u, func(h: Sim) -> bool: return h.drip_marked(h.drips[0]), 400)
	var hp := u.iris.hp
	run(u, 60)
	check("belfry: a drop on her costs a hit", u.iris.hp == hp - 1 and seen.has("hurt"))
	# a step to the side as the mark shows: nothing
	var s := at("belfry")
	s.iris.x = 8200.0
	until(s, func(h: Sim) -> bool: return h.drip_marked(h.drips[0]), 400)
	s.iris.x = 8200.0 + 40.0
	var hp2 := s.iris.hp
	run(s, 60)
	check("belfry: standing a stride beside the mark, she is not touched", s.iris.hp == hp2)
	# reading the columns: she crosses the hall without a hit
	var c := at("belfry")
	var hurt := 0
	for i in 2000:
		var x: float = c.iris.x
		var hold := false
		for d: Dictionary in c.drips:
			var ph := c.drip_phase(d)
			# the zone a column covers is ~32 px either side: do not step into it unless the drop has just fallen and the next is far off
			if x > float(d.x) - 44.0 and x < float(d.x) - 24.0 and not (ph > 2 and ph < int(d.period) - int(d.mark) - 2):
				hold = true
		c.step({"right": not hold})
		for e: Dictionary in c.events:
			if e.type == "hurt":
				hurt += 1
		if c.iris.x > 8560.0:
			break
	check("belfry: read, the three columns are crossed without a hit", c.iris.x > 8560.0 and hurt == 0)


func undercroft() -> void:
	var g := at("undercroft")
	var w := g.basin("under")
	check("undercroft: the basin is dry", w.dry)
	walk_to(g, 8760.0)
	g.step({"light": true})
	until(g, func(h: Sim) -> bool: return h.gates.under, 30)
	check("undercroft: the bell fills it", g.gates.under and until(g, func(_h: Sim) -> bool: return float(w.top) <= 156.01, 400) and w.deep)
	# three slabs across 440 px of water
	walk_to(g, 8856.0)
	run(g, 10)
	g.step({"light": true})
	run(g, 30)
	walk_to(g, float(g.ice.x) - 4.0)
	run(g, 20)
	hop(g, true)
	walk_to(g, float(g.ice.x) - 4.0)
	run(g, 20)
	hop(g, true)
	walk_to(g, float(g.ice.x) + 10.0)
	hop(g, false, 156.0, true)
	check("undercroft: slabs and a dash across the flooded undercroft", g.iris.on_ground and absf(g.iris.y - 150.0) < 0.5 and g.iris.x > 9300.0)
	var far: Sim.Foe = foes_of(g, "mourner")[-1]
	check("undercroft: a mourner waits on the far shore, and wakes as she lands", far.x > 9400.0 and until(g, func(_h: Sim) -> bool: return far.awake, 200))
	check("undercroft: a blue parry freezes it", parry_it(g, far))
	check("undercroft: she cuts it down", cut_at(g, far, func(f: Sim.Foe) -> bool: return f.state == "dead", 400))
	walk_to(g, 9570.0)
	check("undercroft: the lantern before the Altar lights", g.lit == 14)
	var n := at("undercroft")
	walk_to(n, 8760.0)
	n.step({"light": true})
	run(n, 2)
	run(n, 30)
	walk_to(n, 8880.0)
	check("undercroft: without a slab the water takes her back to the lantern, a hit lost",
		until(n, func(_h: Sim) -> bool: return seen.has("fell") or seen.has("drowned"), 600, {"right": true}) and n.iris.hp < 5)
	var d := at("undercroft")
	walk_to(d, 8856.0)
	hop(d, false, 156.0, true)
	check("undercroft: and the dry basin is a fall", until(d, func(h: Sim) -> bool: return h.iris.x < 8860.0 and h.iris.on_ground, 400))


func _init() -> void:
	veil()
	bearers()
	choir()
	belfry()
	undercroft()
	print("%d failed" % failures)
	quit(1 if failures else 0)
