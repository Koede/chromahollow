extends SceneTree
## Gray Hollow as the hub (hub.gd, the level's `hub` list): that it is Gray Hollow with nobody in
## it, that each way out opens only for someone who owns what it needs, that each is found by its
## own method (the ferryman, the light, the path that shows itself), and that the last step of
## each hands the view the world she is going to.
## Run: godot --headless --path godot -s tests/test_hub.gd

const Sim := preload("res://sim.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func hub(owned: Array, from := "") -> Sim:
	return Sim.new("home", {"hub": true, "owned": owned, "from": from, "has_axe": true})


func put(g: Sim, x: float, y := 1.0e9) -> void:
	g.iris.x = x
	g.iris.y = g.stand_y(x) if y > 1.0e8 else y
	g.iris.vx = 0.0
	g.iris.vy = 0.0
	g.iris.on_ground = true


func wait(g: Sim, frames: int) -> void:
	for i in frames:
		g.step({})


func saw(g: Sim, type: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == type:
			return true
	return false


func _init() -> void:
	var lv := Sim.level("home")
	check("the level has a hub list with the ferry, the light, two paths, the spark back and the Sable yard gate", lv.has("hub") and lv.hub.departures.size() == 6)
	var g := hub(["red"])
	check("the hub is Gray Hollow with red hers and nobody to fight", g.hub != null and g.has_red and g.has_axe and g.stage == "home"
		and g.sable.state == "gone" and g.keeper.state == "gone")
	check("the first time she is on the tower seat where the walk home ended", absf(g.iris.x - g.home_x) < 1.0)
	check("it does not end of itself", not g.done and g.depart == "")
	wait(g, 600)
	check("standing about on the seat takes her nowhere", not g.done and g.depart == "")
	check("a plain walk home (no carry) has no hub", Sim.new("home").hub == null)

	# what each way needs
	var d: Dictionary
	d = g.hub.dep("jetty")
	check("with red only, the ferryman rows to blue", g.hub.world_of(g, d) == "blue")
	check("the light is open to someone with red", g.hub.world_of(g, g.hub.dep("field_light")) == "yellow")
	check("the embers want red and yellow", g.hub.world_of(g, g.hub.dep("court_embers")) == "")
	check("the last tree takes red, yellow and blue to the Overgrowth", hub(["red", "yellow", "blue"]).hub.world_of(hub(["red", "yellow", "blue"]), g.hub.dep("last_tree")) == "green")
	var two := hub(["red", "blue"])
	check("with blue taken the ferryman's second ride is purple", two.hub.world_of(two, two.hub.dep("jetty")) == "purple")
	var all := hub(["red", "blue", "purple"])
	check("with both taken the third ride is indigo (blue and purple)", all.hub.world_of(all, all.hub.dep("jetty")) == "indigo")
	var lagoon := hub(["red", "blue", "purple", "green"])
	check("with green too the ferry takes her to the lagoon before the observatory", lagoon.hub.world_of(lagoon, lagoon.hub.dep("jetty")) == "teal")
	var sea := hub(["red", "blue", "purple", "green", "teal", "indigo"])
	check("with all of its worlds taken the ferry has nowhere left", sea.hub.world_of(sea, sea.hub.dep("jetty")) == "")
	var lamb := hub(["red", "yellow", "orange"])
	check("amber's light is open to yellow and orange", lamb.hub.world_of(lamb, lamb.hub.dep("field_light")) == "amber")
	check("vermilion's embers are open to red and orange", lamb.hub.world_of(lamb, lamb.hub.dep("court_embers")) == "vermilion")
	var rw := hub(["red", "yellow"])
	check("red and yellow open the embers", rw.hub.world_of(rw, rw.hub.dep("court_embers")) == "orange")
	check("... and a world she has taken is not offered again", rw.hub.world_of(rw, rw.hub.dep("field_light")) == "")

	# the ferryman: she must stay
	var f := hub(["red"])
	put(f, 60.0)
	wait(f, 59)
	check("he does not come at once", not saw(f, "ferry_come") and f.hub.dep("jetty").phase == "wait")
	wait(f, 3)
	check("he comes to someone who stays", f.hub.dep("jetty").phase == "here")
	put(f, 400.0)
	wait(f, 120)
	check("if she walks away he waits and does not take her", not f.done and f.depart == "")
	put(f, 60.0)
	var left := false
	for i in 80:
		f.step({})
		left = left or saw(f, "depart")
	check("when she stays again he rows her to blue", left and f.depart == "blue" and f.done and f.depart_from == "jetty")
	var back := hub(["red", "blue"], "jetty")
	check("she comes back to the jetty by the way she left", back.iris.x < 100.0 and back.iris.x > 44.0)

	# the light: stand in the shaft and it makes the path
	var l := hub(["red"])
	put(l, 1300.0)
	wait(l, 3)
	put(l, 1700.0)
	wait(l, 3)
	check("the shaft opens as she comes near", l.hub.dep("field_light").seen == 1)
	var plat0 := l.platforms.size()
	put(l, 1500.0)
	wait(l, 200)
	check("walking past does nothing", l.platforms.size() == plat0)
	put(l, 1790.0)
	wait(l, 44)
	check("standing in the shaft lights it and starts the stair", l.hub.dep("field_light").phase == "laying")
	wait(l, 7 * 8)
	check("the stair is laid, step by step, as platforms she can stand on", l.hub.dep("field_light").phase == "open" and l.platforms.size() == plat0 + 7)
	put(l, 2088.0, -46.0)
	wait(l, 40)
	check("standing in the door at the top takes her to the Golden Sanctum", l.depart == "yellow" and l.done)
	var short := hub(["red"])
	put(short, 1790.0)
	wait(short, 30)
	put(short, 1400.0)
	wait(short, 200)
	check("leaving the shaft early lets the light go", short.hub.dep("field_light").phase == "dim" and short.hub.dep("field_light").t < 30)

	# the path that shows itself: one stone ahead of her feet
	var o := hub(["red", "yellow"])
	var base := o.platforms.size()
	put(o, 3000.0)
	wait(o, 3)
	check("the way is not there from far off", o.platforms.size() == base and o.hub.dep("court_embers").shown == 0)
	put(o, 3100.0)
	wait(o, 3)
	check("a glow shows the first stone from a way off", o.hub.dep("court_embers").seen == 1)
	put(o, 3190.0)
	wait(o, 3)
	check("the first stone shows itself as she comes to it", o.hub.dep("court_embers").shown == 1)
	put(o, 3390.0)
	wait(o, 3)
	check("a stone does not show before the one under it has", o.hub.dep("court_embers").shown == 1)
	for i in 5:
		var s: Array = o.hub.dep("court_embers").stones[mini(int(o.hub.dep("court_embers").shown), 4)]
		put(o, float(s[0]) + 10.0, float(s[1]))
		wait(o, 3)
	check("each stone shows once she stands on the last, and then the door is open", o.hub.dep("court_embers").phase == "open" and o.platforms.size() == base + 5)
	put(o, 3405.0, 20.0)
	wait(o, 40)
	check("the door takes her to the Ember Hearth", o.depart == "orange" and o.done)

	# the ledges she can stand on really are reachable by jumping
	check("the first stone is a jump from the ground", 150.0 - float(lv.hub.departures[2].stones[0][1]) < 55.0)
	var rise_ok := true
	for dep: Dictionary in lv.hub.departures:
		var pts: Array = dep.get("steps", dep.get("stones", []))
		for i in range(1, pts.size()):
			rise_ok = rise_ok and absf(float(pts[i][1]) - float(pts[i - 1][1])) <= 32.0 and absf(float(pts[i][0]) - float(pts[i - 1][0])) <= 52.0
	check("no step of any path is more than a double jump from the one before", rise_ok)

	# the view's side: events carry what it needs
	var e := hub(["red"])
	put(e, 60.0)
	var seen := {}
	for i in 120:
		e.step({})
		for ev: Dictionary in e.events:
			seen[ev.type] = true
	check("the departure's events are sent for the view", seen.has("ferry_come") and seen.has("depart"))

	print("%d failed" % failures)
	quit(failures)
