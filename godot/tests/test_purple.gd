extends SceneTree
## The Violet Hospice (purple.json). Slice 0, plumbing: that the stage loads, that red and blue are
## already hers on the way in and purple is not, that its rooms are read from the level file, and
## that stepping it, by the bot and by random keys, breaks nothing. Later slices add their checks here.
## Run: godot --headless --path godot -s tests/test_purple.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func _init() -> void:
	var lv := Sim.level("purple")
	check("the stage is listed and its level file loads", Sim.STAGES.has("purple") and lv.has("width") and lv.has("ground"))
	var g := Sim.new("purple")
	check("the stage builds: Iris stands on the ground at the first lantern",
		g.stage == "purple" and absf(g.iris.x - (float(lv.lanterns[0]) + 14.0)) < 0.5 and g.iris.on_ground)
	check("red and blue are hers on the way in, and purple is not yet", g.has_red and g.has_blue and not g.owns("purple"))
	var asleep := true
	for f: Sim.Foe in g.foes:
		asleep = asleep and not f.awake
	check("the Hospice's foes are the level's and all asleep", g.foes.size() == lv.foes.size() and asleep)
	check("the level's rooms are read, in order, unsolved",
		g.rooms.size() == lv.rooms.size() and g.rooms.size() >= 5 and g.rooms[0].id == "dock" and not g.rooms[0].solved)
	var spans_ok := true
	for i in g.rooms.size():
		spans_ok = spans_ok and float(g.rooms[i].x0) < float(g.rooms[i].x1) \
			and (i == 0 or float(g.rooms[i].x0) == float(g.rooms[i - 1].x1))
	check("the rooms tile the stage with no gap or overlap, from 0 to its far end", spans_ok and float(g.rooms[-1].x1) == float(lv.width))
	check("room_at finds the room she stands in, and nothing outside",
		g.room_at(10.0).id == "dock" and g.room_at(2100.0).id == "rotunda" and g.room_at(-5.0).is_empty() and g.room_at(float(lv.width) + 5.0).is_empty())
	check("the way out (before the Matron falls) is inside the Long Ward", g.room_at(g.exit_x).id == "long_ward")

	# the flags travel in the carry dictionary, as the axe does
	var c := Sim.new("purple", {"has_purple": true})
	check("purple can be carried in", c.owns("purple") and c.has_red and c.has_blue)
	var gray := Sim.new("gray", {"has_red": true, "has_blue": true})
	check("so can red and blue", gray.has_red and gray.has_blue and not gray.owns("purple"))
	check("a plain Gray Hollow still starts with none", not Sim.new("gray").has_red and not Sim.new("gray").has_blue and not Sim.new("gray").owns("purple"))

	# the way in is the color system's own rule: both parents of purple
	var way := Sim.new("gray")
	check("the way to purple is shut with neither or one of red and blue", not way.route_open("purple"))
	way.grant("red")
	check("... still shut with red alone", not way.route_open("purple"))
	way.grant("blue")
	check("... and open with red and blue", way.route_open("purple") and not way.owns("purple"))
	var w := Sim.new("purple")
	w.step({"color": "purple"})
	var locked := false
	for e: Dictionary in w.events:
		locked = locked or e.type == "locked"
	check("without the Matron's gift, asking for purple shows the locked cue and leaves her gray", locked and w.iris.stance == "")
	w.grant("purple")
	w.step({"color": "purple"})
	check("once granted, the same request wears it", w.iris.stance == "purple")

	# stepping: she stands, runs, and keeps her feet; the stance swaps still work
	var s := Sim.new("purple")
	for i in 120:
		s.step({})
	check("she stands still when nothing is pressed", s.iris.on_ground and absf(s.iris.x - (float(lv.lanterns[0]) + 14.0)) < 0.5)
	s.step({"right": true})
	for i in 60:
		s.step({"right": true})
	check("she runs right", s.iris.x > float(lv.lanterns[0]) + 60.0)
	g = Sim.new("purple")
	var bot := Bot.new()
	var deaths := 0
	for i in 60 * 240:
		g.step(bot.decide(g))
		for e: Dictionary in g.events:
			deaths += 1 if e.type == "death" else 0
		if g.iris.x >= g.exit_x - 4.0:
			break
	check("the bot walks the Hospice to its far door without a fall (frame %d)" % g.frame, g.iris.x >= g.exit_x - 4.0 and deaths == 0)

	# random keys from the start of every room never break it
	var keys := ["left", "right", "up", "down", "jump", "light", "heavy", "parry", "dodge", "red", "blue"]
	var broken := ""
	var runs := 0
	for r: Dictionary in g.rooms:
		for n in 3:
			seed(7000 + runs)
			runs += 1
			var m := Sim.new("purple")
			m.iris.x = float(r.x0) + 20.0
			m.iris.y = m.stand_y(m.iris.x)
			for f in 1200:
				var input := {}
				for k: String in keys:
					if randf() < 0.15:
						input[k] = true
				m.step(input)
				if not is_finite(m.iris.x) or not is_finite(m.iris.y) or m.iris.x < -1.0 or m.iris.x > float(lv.width) + 1.0:
					broken = "%s run %d frame %d x=%s" % [r.id, n, f, m.iris.x]
					break
			if broken != "":
				break
		if broken != "":
			break
	check("%d runs of mashed keys from every room: nothing breaks %s" % [runs, broken], broken == "")

	print("%d failed" % failures)
	quit(1 if failures else 0)
