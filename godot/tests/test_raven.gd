extends SceneTree
## The raven companion and color's return. Run: godot --headless --path godot -s tests/test_raven.gd

const Sim := preload("res://sim.gd")
const Bloom := preload("res://bloom.gd")
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func _stand(g, x: float) -> void:
	g.iris.x = x
	g.iris.y = g.stand_y(x)
	g.iris.vx = 0.0
	g.iris.on_ground = true


func _init() -> void:
	# every stage has one, it starts beside her, and walking, it stays close
	for w: String in ["gray", "red", "blue", "yellow", "purple", "green", "orange", "home"]:
		var g := Sim.new(w, {"hub": true, "from": "last_tree", "has_axe": true} if w == "home" else {})
		check("%s: a raven is there, near her" % w, g.raven != null and absf(g.raven.x - g.iris.x) < 60.0)
	var g := Sim.new("green")
	var far := 0.0
	for i in 300:
		g.step({"right": true})
		far = maxf(far, absf(g.raven.x - g.iris.x))
	check("running along, it keeps within 160 px of her (max %.0f)" % far, far < 160.0)

	# resting: standing still, it lands
	g = Sim.new("green")
	_stand(g, 300.0)
	var landed := false
	for i in 400:
		g.step({})
		_stand(g, 300.0)
		for e: Dictionary in g.events:
			landed = landed or e.type == "raven_land"
	check("standing still, it lands beside her (mode %s)" % g.raven.mode, landed and g.raven.on_perch and g.raven.mode == "rest")
	check("... on the ground, not in the air (y %.0f, floor %.0f)" % [g.raven.y, g.stand_y(g.raven.x)], absf(g.raven.y - (g.stand_y(g.raven.x) - 4.0)) < 1.0)

	# showing: an unmet survivor ahead of her, and then it leaves it alone once met
	g = Sim.new("green")
	var s: Dictionary = g.survivors.here[0]
	_stand(g, float(s.x) - 300.0)
	var shown := false
	for i in 400:
		g.step({})
		_stand(g, float(s.x) - 300.0)
		shown = shown or (g.raven.mode == "show" and g.raven.on_perch and absf(g.raven.x - float(s.x)) < 30.0)
	check("it flies to an unmet survivor and lands by them", shown)
	g.survivors.met[s.id] = true
	for i in 30:
		g.step({})
		_stand(g, float(s.x) - 300.0)
	check("once they are met it goes back to her (mode %s)" % g.raven.mode, g.raven.mode != "show")

	# guiding: she stands about, no headway; it goes toward the exit and waits there
	g = Sim.new("blue")
	_stand(g, 200.0)
	var went := false
	for i in 1400:
		g.step({})
		_stand(g, 200.0)
		went = went or g.raven.mode == "guide"
	check("with no headway it guides, ahead of her toward the exit (x %.0f, exit %.0f)" % [g.raven.x, g.exit_x], went and g.raven.x > 380.0 and g.raven.x < g.exit_x)
	check("... and never lands in a pit", not g.raven._in_pit(g.raven.x))
	var x0: float = g.raven.x
	_stand(g, x0 - 20.0)
	for i in 60:
		g.step({})
		_stand(g, x0 - 20.0)
	check("when she comes up to it, it goes on (%.0f -> %.0f)" % [x0, g.raven.x], g.raven.x > x0 + 100.0)

	# nooks listed by a level are shown, once
	g = Sim.new("red")
	g.raven.spots.append({"id": "t1", "x": 900.0, "kind": "nook"})
	_stand(g, 700.0)
	var at_nook := false
	for i in 300:
		g.step({})
		_stand(g, 700.0)
		at_nook = at_nook or (g.raven.on_perch and absf(g.raven.x - 914.0) < 30.0)
	check("it lands at a nook within reach", at_nook)

	# color's return
	var bl := {}
	for i in 100:
		Bloom.step(bl, ["red", "blue"], "red")
	check("a color blooms a little each frame, but not in its own world", float(bl.get("blue", 0.0)) > 0.05 and not bl.has("red"))
	for i in Bloom.RISE:
		Bloom.step(bl, ["blue"], "home")
	check("and is whole after RISE frames, no more", is_equal_approx(float(bl.blue), 1.0))

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)
