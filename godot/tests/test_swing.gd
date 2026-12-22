extends SceneTree
## Swinging from vines (swing.gd, green.json's `swings`): the rope hangs only while its seed's vine is grown, she takes
## hold of it in the air, swings, pumps, lets go with a throw and drops with the vine's withering. Run:
##   godot --headless --path godot -s tests/test_swing.gd

const Sim := preload("res://sim.gd")
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func bare() -> Sim:
	var g := Sim.new("green")
	for f: Sim.Foe in g.foes:
		f.enter("gone")
	return g


func _init() -> void:
	var g := bare()
	var r: Dictionary = g.swinger.ropes[0]
	check("the level has a rope over the pit", g.swinger.ropes.size() == 1 and float(r.x) > 2420.0 and float(r.x) < 2600.0)
	check("no rope hangs before its vine is grown", not g.swinger.hangs(r))
	# in the air at the rope with no vine: nothing is taken
	g.iris.x = float(r.x)
	g.iris.y = float(r.y) + 70.0
	g.iris.on_ground = false
	g.iris.vy = 1.0
	g.step({})
	check("no vine, no hold", g.iris.state == "free")
	# grow the vine through its seed (green's third cut would too; here the seeds are touched directly)
	var sd: Dictionary = {}
	for s: Dictionary in g.seeds:
		if s.id == "s1":
			sd = s
	g._grow(sd)
	check("the grown seed hangs the rope", g.swinger.hangs(r))
	g.iris.x = float(r.x) + 2.0
	g.iris.y = float(r.y) + 70.0
	g.iris.on_ground = false
	g.iris.vy = 1.0
	g.swinger.cool = 0
	g.step({"right": true})
	check("airborne at the rope she takes hold", g.iris.state == "swing")
	var start := g.iris.x
	var best := 0.0
	for i in 140:
		g.step({})
		best = maxf(best, absf(g.iris.x - float(r.x)))
	check("she swings out on both sides", best > 8.0)
	check("she hangs from the rope, below the branch", g.iris.y - 24.0 > float(r.y) and g.iris.y < g.ground)
	# pumping: hold the way she goes and the swing grows
	var amp_free := best
	var g2 := bare()
	g2._grow(g2.seeds[g2.seeds.size() - 1] if g2.seeds[g2.seeds.size() - 1].id == "s1" else sd)
	g2.iris.x = float(r.x) + 2.0
	g2.iris.y = float(r.y) + 70.0
	g2.iris.on_ground = false
	g2.iris.vy = 1.0
	g2.step({"right": true})
	var best2 := 0.0
	for i in 140:
		g2.step({"right": true} if g2.swinger.om > 0.0 else {"left": true})
		best2 = maxf(best2, absf(g2.iris.x - float(r.x)))
	check("holding the way she goes pumps the swing", best2 > amp_free)
	# let go with a jump: thrown along the swing
	var guard := 0
	while (g2.swinger.om < 0.04 or absf(g2.swinger.th) > 0.5) and guard < 400 and g2.iris.state == "swing":
		g2.step({})
		guard += 1
	var vx_before := g2.swinger.om
	g2.step({"jump": true})
	print("  throw: state=", g2.iris.state, " vx=", g2.iris.vx, " vy=", g2.iris.vy, " om=", vx_before)
	check("jump lets go and throws her", g2.iris.state == "free" and g2.iris.vx > 0.5 and g2.iris.vy < 0.0 + 1.0)
	check("she cannot grab again at once", g2.swinger.cool > 0)
	# across the pit: from the lip, swing and release over the far side, land past 2600
	var g3 := bare()
	g3._grow(sd.duplicate())
	g3.iris.x = 2400.0
	g3.iris.y = g3.ground
	var landed := false
	var crossed := false
	var f := 0
	var phase := 0
	while f < 900 and not crossed:
		f += 1
		var inp := {}
		var p := g3.iris
		if p.state == "free" and p.on_ground and p.x < 2430.0 and phase == 0:
			inp = {"right": true, "jump": true}
			phase = 1
		elif p.state == "free" and phase == 1:
			inp = {"right": true}
			if p.x > 2455.0 and p.vy > 0.0:
				inp = {"right": true, "jump": true}   # the double jump, out over the gap
		elif p.state == "swing":
			inp = {"right": true} if g3.swinger.om > 0.0 else {"left": true}
			if p.x > float(r.x) + 25.0 and g3.swinger.om > 0.0:
				inp = {"jump": true}
		g3.step(inp)
		if p.state == "free" and p.on_ground and p.x > 2605.0:
			crossed = true
	check("she crosses the pit by the rope and lands past it", crossed)
	# the vine withers, the rope drops her
	var g4 := bare()
	g4._grow(sd.duplicate())
	g4.iris.x = float(r.x)
	g4.iris.y = float(r.y) + 70.0
	g4.iris.on_ground = false
	g4.iris.vy = 1.0
	g4.step({})
	for v: Dictionary in g4.vines:
		v.t = Sim.VINE_LIFE - 2
	for i in 5:
		g4.step({})
	check("a withered rope drops her", g4.iris.state != "swing")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
