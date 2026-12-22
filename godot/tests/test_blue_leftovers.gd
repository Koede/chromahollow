extends SceneTree
## The blue world's leftovers: the sea things in the shallows, the bell-ringer's wordless lesson and the ferryman rowing her out.
## Run: godot --headless --path godot -s tests/test_blue_leftovers.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func run(g: Sim, frames: int, input := {}) -> Dictionary:
	var seen := {}
	for i in frames:
		g.step(input)
		for e: Dictionary in g.events:
			seen[e.type] = int(seen.get(e.type, 0)) + 1
	return seen


func sea_of(g: Sim, kind: String) -> Sim.Foe:
	for f: Sim.Foe in g.foes:
		if f.kind == kind:
			return f
	return null


func sea_things() -> void:
	var g := Sim.new("blue")
	g.grant("blue")
	for kind in ["crab", "eel", "jellyfish", "angler"]:
		var f := sea_of(g, kind)
		check("sea: a %s lives in the level" % kind, f != null)
		if f == null:
			continue
		var w := g.water_at(f.x)
		check("sea: the %s stands in shallows she can wade, not in deep water" % kind, not w.is_empty() and not w.deep)
		check("sea: the %s's ground is its water's width and no more" % kind,
			f.lo >= float(w.x0) and f.hi <= float(w.x1) and f.hi > f.lo)
		check("sea: the %s's blows are blue (a blue parry freezes it)" % kind, f.color == "blue")
		# the bot reaches it and ends it
		var h := Sim.new("blue")
		h.grant("blue")
		var t := sea_of(h, kind)
		h.iris.x = maxf(t.x - 150.0, float(w.x0) + 8.0)
		h.iris.y = h.stand_y(h.iris.x)
		h.lit = 0
		for li in h.lanterns.size():
			if float(h.lanterns[li]) <= h.iris.x:
				h.lit = li
		var bot := Bot.new()
		for i in 2400:
			h.step(bot.decide(h))
			if t.state == "dead":
				break
		check("sea: the bot can reach and beat the %s (%d frames, %d hits taken)" % [kind, h.frame, h.taken], t.state == "dead")
		check("sea: the %s never left its water" % kind, t.x >= t.lo - 0.5 and t.x <= t.hi + 0.5)
	# the crab's pincer is low, and a jump clears it
	var c := Sim.new("blue")
	c.grant("blue")
	var crab := sea_of(c, "crab")
	crab.x = 2500.0
	crab.facing = 1
	crab.awake = true
	c.iris.x = 2470.0
	c.iris.y = c.ground
	var hp := c.iris.hp
	var swung := false
	for i in 300:
		c.step({})
		if crab.state == "windup" or crab.state == "strike":
			swung = true
			c.iris.y = c.ground - 24.0   # in the air
			c.iris.vy = 0.0
		elif swung:
			break
	check("sea: the crab's low pincer misses her in the air", swung and c.iris.hp == hp)


func lesson() -> void:
	var g := Sim.new("blue")
	check("lesson: the level has a ringer's lesson beside the first room, not begun", not g.lesson.is_empty() and int(g.lesson.t) < 0)
	g.grant("blue")
	var gates_before := g.gates.duplicate()
	var waters_before := g.waters.size()
	g.iris.x = 500.0
	g.iris.y = g.ground
	var seen := run(g, 4)
	check("lesson: nothing happens while she is far", int(g.lesson.t) < 0 and not seen.has("lesson_begin"))
	g.iris.x = float(g.lesson.x) - 200.0
	var all := {}
	var puddle_low := 1.0
	var iced := 0.0
	var rx_min := 99999.0
	for i in Sim.LESSON_END + 20:
		g.iris.x = float(g.lesson.x) - 200.0   # she stays where she watches from
		g.step({})
		for e: Dictionary in g.events:
			all[e.type] = int(all.get(e.type, 0)) + 1
		puddle_low = minf(puddle_low, float(g.lesson.water))
		iced = maxf(iced, float(g.lesson.ice))
		rx_min = minf(rx_min, float(g.lesson.rx))
	check("lesson: he walks to his bell, rings it once, the water drops, the puddle freezes, and it ends",
		all.get("lesson_begin", 0) == 1 and all.get("lesson_ring", 0) == 1 and all.get("lesson_freeze", 0) == 1 and all.get("lesson_end", 0) == 1)
	check("lesson: the puddle's water falls and the ice closes over it", puddle_low < 0.3 and iced >= 0.99)
	check("lesson: the ringer walked to his bell", rx_min <= float(g.lesson.bell) - 15.0)
	check("lesson: it is scenery: no gate, basin or pit changed", g.gates == gates_before and g.waters.size() == waters_before)
	run(g, 700)
	check("lesson: it plays once", int(g.lesson.t) == Sim.LESSON_END)
	# without the blue the lesson waits
	var d := Sim.new("blue")
	d.iris.x = float(d.lesson.x) - 100.0
	run(d, 30)
	check("lesson: it waits until the blue is hers", int(d.lesson.t) < 0 or d.owns("blue"))


func row_out() -> void:
	var g := Sim.new("blue")
	g.skip_to("altar")
	g.drained = true
	g.weeper_done = true
	g.stripes = 2
	g.iris.x = g.exit_x - 30.0
	g.iris.y = g.ground
	var seen := {}
	var started := -1
	for i in 600:
		g.step({"right": true} if not g.rowing else {})
		for e: Dictionary in g.events:
			seen[e.type] = int(seen.get(e.type, 0)) + 1
		if g.rowing and started < 0:
			started = g.frame
		if g.done:
			break
	check("row: at the dock the ferryman rows her out before the stage ends", seen.get("row_begin", 0) == 1 and started > 0 and g.frame - started >= Sim.ROW_FRAMES - 1)
	check("row: the stage ends with the exit, with her aboard and the boat moved on", g.done and seen.get("exit", 0) == 1
		and g.ferryman_x > g.exit_x + 50.0 and absf(g.iris.x - g.ferryman_x) < 20.0 and g.iris.state == "end")
	check("row: the boat stays inside the level", g.ferryman_x < g.width)
	# the dock does nothing before the blue is taken
	var e := Sim.new("blue")
	e.skip_to("altar")
	e.iris.x = e.exit_x - 30.0
	run(e, 200, {"right": true})
	check("row: she is not rowed out with a living Keeper", not e.rowing and not e.done)


func art() -> void:
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/atlas.json"))
	var ok := atlas.has("blue")
	if ok:
		for layer: String in ["sky", "far", "mid"]:
			ok = ok and atlas.blue.has(layer) and FileAccess.file_exists("res://art/" + String(atlas.blue[layer].file))
	check("art: the cathedral has its own baked sky, far arcade and nave (bake-blue-stage.js)", ok)
	check("art: the walk home has a blue overlay of accents (bake-home-blue.js)", atlas.has("home_blue")
		and FileAccess.file_exists("res://art/" + String(atlas.home_blue.accents.file)))
	var lv: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level.json"))
	check("art: the blue overlay is as wide as the village", ok and int(atlas.home_blue.accents.w) == int(lv.width))
	var bl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://blue.json"))
	check("art: the backdrop's slow layers reach the end of the cathedral", int(atlas.blue.mid.w) >= int(bl.width) * 0.5 and int(atlas.blue.far.w) >= int(bl.width) * 0.22)


func _init() -> void:
	art()
	sea_things()
	lesson()
	row_out()
	print("%d failed" % failures)
	quit(failures)
