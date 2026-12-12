extends SceneTree
## Taking purple (sim.gd `_story_purple`, `_take_purple`, `_warp_doors`; bot.quiet): the Matron sits on her bed, the
## troughs drain, the skylight opens, the purple leaves her linen for Iris, the shortcut to the Rotunda, the seam on the
## Rotunda's ledge, the Quiet Ward (the Cot, the Bruise Hall, the Ledger), the dock and the ferry. Slice 8 of the purple
## build plan. Run: godot --headless --path godot -s tests/test_hospice_ending.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func matron_of(g: Sim) -> Sim.Foe:
	for f: Sim.Foe in g.foes:
		if f.kind == "matron":
			return f
	return null


func run(g: Sim, frames: int, input := {}) -> Dictionary:
	var seen := {}
	for i in frames:
		g.step(input)
		for e: Dictionary in g.events:
			seen[e.type] = int(seen.get(e.type, 0)) + 1
	return seen


## The Hospice at the moment the Matron falls, with Iris `x` in her hall.
func beaten(x := 11300.0) -> Sim:
	var g := Sim.new("purple")
	g.iris.x = x
	g.iris.y = g.ground
	var m := matron_of(g)
	m.awake = true
	g._kill(m)
	return g


## The same, some way on: she has taken purple (a place in the Rotunda, or wherever).
func with_purple(x: float, y := -1.0) -> Sim:
	var g := beaten(11300.0)
	g.grant("purple")
	g.exit_x = g.dock_x
	g.iris.x = x
	g.iris.y = g.ground if y < 0.0 else y
	return g


func rend(g: Sim) -> void:
	g.iris.stance = "purple"
	g.iris.facing = 1
	for i in 3:
		g.step({"light": true})
		run(g, 14)
	run(g, 30)


func _init() -> void:
	# --- the level ---
	var g0 := Sim.new("purple")
	check("the level is 13,120 px with a dock, a bed and a Ledger", g0.width == 13120 and g0.dock_x > 0.0 and g0.bed_x > 11200.0 and g0.ledger_x > 12700.0)
	check("the design lint passes (a Stitcher and a Pair in the Bruise Hall count as two)", g0.veins.lint().is_empty() and g0.veins.lint_foes().is_empty())
	check("two seams: the Rotunda's on its ledge, the Cot's on the floor", g0.seams.size() == 2 and float(g0.seams[0].floor) == 84.0 and float(g0.seams[1].floor) < 0.0)
	check("a wall shuts the Long Ward's far end, so the Quiet Ward is only through the seam", _walk_stops(g0, 11540.0, 11590.0))
	var bruise := 0
	for f: Sim.Foe in g0.foes:
		bruise += 1 if f.x > 12080.0 and f.x < 12720.0 else 0
	check("the Bruise Hall holds a Stitcher and a Pair", bruise == 3)

	# --- the end of the Matron ---
	var g := beaten()
	var m := matron_of(g)
	check("she does not fall: she is walked to the bed's edge", m.state == "dead" and absf(m.x - (g.bed_x - 26.0)) < 1.0 and g.ending_t == 0)
	var seen := run(g, 61)
	check("the troughs run dry 60 frames on", seen.get("troughs_dry", 0) == 1)
	seen = run(g, 60)
	check("the skylight opens 120 frames on", seen.get("skylight", 0) == 1)
	check("purple is not hers yet, until she kneels", not g.owns("purple") and g.led)
	var events := {}
	for i in 400:
		g.step({})
		for e: Dictionary in g.events:
			events[e.type] = int(events.get(e.type, 0)) + 1
		if g.iris.state == "free" and g.owns("purple"):
			break
	check("she is brought to the bed's far side and kneels; the purple crosses to her", events.get("absorb", 0) == 1 and events.get("purple_returns", 0) == 1 and g.owns("purple"))
	check("her eye is violet, the scarf takes a third stripe and the way out is the dock", g.iris.stance == "purple" and g.stripes == 3 and g.exit_x == g.dock_x)
	run(g, 60)
	check("the orderly sets the lamp down", g.ending_t > 0)
	check("the body and the linen are left: she stays beaten", m.state == "dead" and g.matron_done)

	# --- doors ---
	g = beaten(11300.0)
	g.owned["purple"] = true
	g.iris.x = 11180.0
	g.iris.y = g.ground
	run(g, 1, {"left": true})
	g.iris.x = 11172.0
	seen = run(g, 12, {"left": true})
	check("the shortcut takes her from the Long Ward's door to the Rotunda", seen.get("warp", 0) == 1 and g.iris.x < 2600.0 and g.iris.x > 2400.0)
	var gn := Sim.new("purple")
	gn.iris.x = 11172.0
	gn.iris.y = gn.ground
	gn.iris.facing = -1
	seen = run(gn, 12, {"left": true})
	check("... but not before she has beaten the Matron", seen.get("warp", 0) == 0 and gn.iris.x < 11172.0)

	# --- the Rotunda's seam ---
	var gr := with_purple(2470.0, 84.0)
	rend(gr)
	check("the Rotunda's seam tears for the rend, from the ledge it stands on", gr.seams[0].open)
	gr = with_purple(2470.0)
	rend(gr)
	check("... and not from the floor beneath", not gr.seams[0].open)
	gr = with_purple(2470.0, 84.0)
	gr.iris.stance = "red"
	gr.iris.facing = 1
	for i in 3:
		gr.step({"light": true})
		run(gr, 14)
	check("... nor for a red slash", not gr.seams[0].open)
	gr = with_purple(2500.0, 84.0)
	gr.iris.x = 2450.0
	seen = run(gr, 120, {"right": true})
	check("the door to the Quiet Ward does not open while the seam stands: it is a wall", seen.get("warp", 0) == 0 and gr.iris.x < 2490.0)
	gr = with_purple(2470.0, 84.0)
	rend(gr)
	seen = run(gr, 40, {"right": true})
	check("with the seam torn, walking through takes her into the Quiet Ward", seen.get("warp", 0) == 1 and gr.iris.x > 11600.0 and gr.iris.x < 11800.0)
	var lantern := -1
	for i in gr.lanterns.size():
		if absf(float(gr.lanterns[i]) - 11620.0) < 1.0:
			lantern = i
	check("... where the lantern is the one she lights", lantern >= 0 and gr.lit == lantern)
	gr.iris.x = 11640.0
	seen = run(gr, 60, {"left": true})
	check("... and the door at its west end leads back to the Rotunda", seen.get("warp", 0) == 1 and gr.iris.x < 2600.0)

	# --- the Ledger, the dock and the ferry ---
	var gl := with_purple(12880.0)
	gl.iris.hp = 2
	seen = run(gl, 40, {"right": true})
	check("walking into the Ledger mends her", seen.get("ledger", 0) == 1 and gl.iris.hp == gl.max_hp())
	seen = run(gl, Sim.LEDGER_WAIT + 10)
	check("the orderly writes, then goes with her to the dock", gl.ledger_done and seen.get("warp", 0) == 1 and gl.iris.x < 200.0)
	var gd := with_purple(150.0)
	gd.ledger_done = true
	seen = run(gd, 200, {"left": true})
	check("walking onto the ferry ends the Hospice", gd.done and gd.iris.state == "end" and seen.get("exit", 0) == 1)
	var gu := Sim.new("purple")
	gu.iris.x = 150.0
	gu.iris.y = gu.ground
	run(gu, 200, {"left": true})
	check("... but not before purple is hers, and the Matron beaten", not gu.done and gu.iris.x < 60.0)

	# --- the bot ---
	var plain := _bot_run(false)
	var quiet := _bot_run(true)
	print("home: ", plain.frames, " frames; quiet: ", quiet.frames)
	check("the bot beats the walk from the Matron's end to the ferry in %d frames, untouched" % plain.frames, plain.done and plain.taken == 0 and plain.owns and not plain.ledger)
	check("... and with the Quiet Ward it opens both seams, beats the Stitcher and the Pair and reaches the ferry in %d frames" % quiet.frames,
		quiet.done and quiet.ledger and quiet.owns and quiet.seams == 2 and quiet.taken <= 2 and quiet.iris != "dead")
	check("... the Quiet Ward's foes are all dead", quiet.foes_dead)

	# --- a mash run through the Quiet Ward ---
	var gm := with_purple(11640.0)
	var crash := false
	for i in 3000:
		var inp := {}
		match i % 7:
			0:
				inp["light"] = true
			1:
				inp["parry"] = true
			2:
				inp["heavy"] = true
			3:
				inp["color"] = ["red", "blue", "", "purple"][(i / 7) % 4]
			4:
				inp["right"] = true
			5:
				inp["jump"] = true
		gm.step(inp)
		if gm.iris.state == "dead":
			for k in 200:
				gm.step({})
				if gm.iris.state != "dead":
					break
		if gm.iris.x < -5.0 or gm.iris.x > gm.width + 5.0:
			crash = true
	check("a mash of every button keeps her inside the Hospice", not crash)

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


## Whether walking right from `from` stops short of `to` (a wall in between).
func _walk_stops(g: Sim, from: float, to: float) -> bool:
	var gg := Sim.new("purple")
	gg.iris.x = from
	gg.iris.y = gg.ground
	run(gg, 200, {"right": true})
	return gg.iris.x < to


## The bot from the Matron's end: the straight walk home, or with the Quiet Ward on the way.
func _bot_run(quiet: bool) -> Dictionary:
	var g := Sim.new("purple")
	g.iris.x = 11190.0
	g.iris.y = g.ground
	var bot := Bot.new()
	bot.quiet = quiet
	var n := 0
	while n < 20000 and not g.done and g.iris.state != "dead":
		g.step(bot.decide(g))
		n += 1
	var opened := 0
	for z: Dictionary in g.seams:
		opened += 1 if z.open else 0
	var dead := true
	for f: Sim.Foe in g.foes:
		if f.x > 11600.0 and f.state != "dead":
			dead = false
	return {"frames": n, "done": g.done, "taken": g.taken, "owns": g.owns("purple"), "ledger": g.ledger_done, "seams": opened,
		"iris": g.iris.state, "foes_dead": dead}
