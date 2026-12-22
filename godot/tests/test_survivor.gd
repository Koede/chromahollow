extends SceneTree
## The survivor of the Overgrowth (survivors.gd): met by standing beside them, carried to the hub in `met`, and settled in
## Gray Hollow only once the world's color is hers. Run:   godot --headless --path godot -s tests/test_survivor.gd

const Sim := preload("res://sim.gd")
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func has_event(g: Sim, type: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == type:
			return true
	return false


func _init() -> void:
	var g := Sim.new("green")
	for f: Sim.Foe in g.foes:
		f.enter("gone")
	check("the Overgrowth has its seedkeeper", g.survivors.here.size() == 1 and g.survivors.here[0].id == "seedkeeper")
	g.iris.x = 4900.0
	g.iris.y = g.ground
	var spoke := false
	for i in 30:
		g.step({})
		spoke = spoke or has_event(g, "survivor_met")
	check("far from them nothing is said", not spoke and g.survivors.met.is_empty())
	g.iris.x = float(g.survivors.here[0].x) - 20.0
	for i in Sim.Survivors.MEET_FRAMES - 5:
		g.step({})
	check("not at once", g.survivors.met.is_empty())
	for i in 10:
		g.step({})
		spoke = spoke or has_event(g, "survivor_met")
	check("standing beside them for a moment they speak, once", spoke and g.survivors.met.has("seedkeeper"))
	var again := false
	for i in 120:
		g.step({})
		again = again or has_event(g, "survivor_met")
	check("... and do not speak again", not again)

	# the hub: only the met, and only once their color is hers
	var carry := {"hub": true, "from": "last_tree", "has_axe": true, "owned": ["red", "yellow", "blue"], "met": ["seedkeeper"]}
	var h := Sim.new("home", carry)
	check("met but green not hers: not in the hub", h.survivors.in_hub().is_empty())
	carry.owned = ["red", "yellow", "blue", "green"]
	h = Sim.new("home", carry)
	check("met and green hers: settled in the hub", h.survivors.in_hub().size() == 1)
	carry.met = []
	h = Sim.new("home", carry)
	check("green hers but never met: not in the hub", h.survivors.in_hub().is_empty())
	carry.met = ["seedkeeper"]
	h = Sim.new("home", carry)
	var sx: float = h.survivors.in_hub()[0].x
	h.iris.x = sx - 20.0
	h.iris.y = h.stand_y(h.iris.x)
	var talked := false
	for i in 4:
		h.step({})
		talked = talked or has_event(h, "survivor_talk")
	check("coming near, they speak", talked)
	var again2 := false
	for i in 200:
		h.step({})
		again2 = again2 or has_event(h, "survivor_talk")
	check("... and wait before speaking again", not again2)
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
