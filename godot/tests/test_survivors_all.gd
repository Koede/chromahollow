extends SceneTree
## Every colored world has its lingering survivor, who can be reached and met, and who settles in the hub once that
## world's color is hers (GAME_DESIGN: "one per world"). Run: godot --headless --path godot -s tests/test_survivors_all.gd

const Sim := preload("res://sim.gd")
const WORLDS := {"blue": "chorister", "yellow": "lamplighter", "orange": "baker", "purple": "nurse", "green": "seedkeeper"}
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func _init() -> void:
	for w: String in WORLDS:
		var g := Sim.new(w)
		check("%s has its survivor" % w, g.survivors.here.size() == 1 and g.survivors.here[0].id == WORLDS[w])
		var s: Dictionary = g.survivors.here[0]
		g.iris.x = float(s.x)
		g.iris.y = g.stand_y(float(s.x))
		g.iris.vx = 0.0
		g.iris.on_ground = true
		var met := false
		for i in 120:
			g.step({})
			g.iris.vx = 0.0
			for e: Dictionary in g.events:
				met = met or (e.type == "survivor_met" and e.id == WORLDS[w])
		check("%s: standing beside them she meets them (ground there: %s)" % [w, g.iris.y], met)
	var carry := {"hub": true, "from": "last_tree", "has_axe": true, "met": WORLDS.values(),
		"owned": ["red", "yellow", "blue", "green", "orange", "purple"]}
	var h := Sim.new("home", carry)
	check("all five settle in the hub once their colors are hers", h.survivors.in_hub().size() == 5)
	carry.owned = ["red", "blue"]
	h = Sim.new("home", carry)
	check("only blue's chorister while she owns just red and blue", h.survivors.in_hub().size() == 1)
	var xs := {}
	for s: Dictionary in h.survivors.settled:
		xs[int(s.x)] = true
	check("no two share a spot", xs.size() == 5)
	print("%d failed" % failures)
	quit()
