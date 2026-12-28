extends SceneTree
## Going back to a finished world: that each of the six has its own way in Gray Hollow, in its own color, that in gray the
## village leads only to new worlds as it always did, that the world she comes back to is quiet, and that both of its ends
## bring her home to where she left from.
## Run: godot --headless --path godot -s tests/test_back.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")
const Save := preload("res://save.gd")
const PATH := "user://test_back.json"
const SIX := ["red", "yellow", "blue", "orange", "green", "purple"]
const ALL := SIX + ["vermilion", "amber", "lime", "teal", "indigo", "magenta"]
const WAY := {"red": "tree_spark", "blue": "jetty", "purple": "jetty", "yellow": "field_light", "orange": "court_embers", "green": "last_tree"}
const KEEPERS := ["bearer", "weeper", "vigil", "hearthwarden", "gardener", "matron"]

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func hub(owned: Array) -> Sim:
	return Sim.new("home", {"hub": true, "owned": owned, "from": "", "has_axe": true})


func visit(world: String) -> Sim:
	return Sim.new(world, {"hub": true, "visit": true, "owned": SIX.duplicate(), "from": WAY[world], "has_axe": true})


func put(g: Sim, x: float, y := 150.0) -> void:
	g.iris.x = x
	g.iris.y = y
	g.iris.vx = 0.0
	g.iris.vy = 0.0
	g.iris.on_ground = true
	g.iris.enter("free")


func wait(g: Sim, frames: int) -> void:
	for i in frames:
		g.step({})


func saw(g: Sim, frames: int, type: String) -> bool:
	var yes := false
	for i in frames:
		g.step({})
		for e: Dictionary in g.events:
			yes = yes or e.type == type
	return yes


## Takes this way as it is laid now, to its end. Returns the world it led to, or "".
func take(g: Sim, id: String) -> String:
	var d: Dictionary = g.hub.dep(id)
	match String(d.kind):
		"ferry":
			put(g, 60.0)
			wait(g, 110)
		"spark":
			put(g, float(d.x))
			wait(g, 140)
		"shine":
			put(g, float(d.x))
			wait(g, 120)
			put(g, float(d.door[0]), float(d.door[1]))
			wait(g, 40)
		"reveal":
			for s: Array in d.stones:
				put(g, float(s[0]) - 4.0 if s == d.stones[0] else float(s[0]) + 8.0, 150.0 if s == d.stones[0] else float(s[1]) + 4.0)
				g.iris.y = 150.0 if s == d.stones[0] else float(d.stones[d.stones.find(s) - 1][1])
				g.step({})
			put(g, float(d.door[0]), float(d.door[1]))
			wait(g, 40)
	return g.depart


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty():
		ways()
		sharing()
		quiet_worlds()
		by_the_way_in()
		falls_near_the_way_in()
		raven()
		await through_the_game()
	for w: String in (a if not a.is_empty() else SIX):
		through(w)
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func ways() -> void:
	for w: String in SIX:
		var g := hub(SIX)
		g._wear(w)
		var to := take(g, WAY[w])
		check("%s: worn in the village, its own way leads back to it" % w, to == w and g.visiting and g.depart_from == WAY[w])
		var opened := 0
		var h := hub(SIX)
		h._wear(w)
		for d: Dictionary in h.hub.deps:
			opened += 1 if h.hub.goes_back(h, d) else 0
		check("... and only that one", opened == 1)
		var no := hub(["red"] + SIX.filter(func(k: String) -> bool: return k != w and k != "red"))
		if w != "red":
			no.iris.stance = w
			check("... and not before she has it", not no.hub.goes_back(no, no.hub.dep(WAY[w])))
	# in gray the village is as it was
	var g := hub(["red"])
	check("in gray the ferryman still rows to a new world", take(g, "jetty") == "blue" and not g.visiting)
	g = hub(["red"])
	check("in gray the light still leads to a new world", take(g, "field_light") == "yellow" and not g.visiting)
	g = hub(["red", "yellow", "blue"])
	check("in gray the last tree still grows the way to a new world", take(g, "last_tree") == "green" and not g.visiting)
	g = hub(["red", "yellow"])
	check("in gray the embers still lead to a new world", take(g, "court_embers") == "orange" and not g.visiting)
	g = hub(ALL)
	put(g, 3462.0)
	check("in gray nothing takes her at the last tree", not saw(g, 400, "depart"))


func sharing() -> void:
	# the tree: red on the ground, green up it
	var g := hub(SIX)
	g._wear("green")
	put(g, 3462.0)
	wait(g, 300)
	check("in green, standing at the tree does not send her to the Red Kingdom", not g.done and g.hub.world_of(g, g.hub.dep("last_tree")) == "green")
	g = hub(SIX)
	g._wear("red")
	check("in red, the tree does not grow green's way", g.hub.world_of(g, g.hub.dep("last_tree")) == "lime")
	# the jetty: the color she wears decides, and changing it begins the wait again
	g = hub(["red", "blue"])
	put(g, 60.0)
	wait(g, 70)
	check("the ferryman comes for a new ride", g.hub.dep("jetty").phase == "here" and g.hub.dep("jetty").leads == "purple")
	g._wear("blue")
	wait(g, 40)
	check("... putting on blue sends for him again", not g.done and g.hub.dep("jetty").phase == "wait")
	wait(g, 80)
	check("... and then he rows her back to the Cathedral", g.depart == "blue" and g.visiting)
	# a path whose end changes under her feet, and one that goes out
	g = hub(SIX)
	g._wear("green")
	var d: Dictionary = g.hub.dep("last_tree")
	put(g, 3478.0)
	g.step({})
	check("the first step grows as she comes near", int(d.shown) == 1)
	put(g, 3490.0, 120.0)
	g._wear("")
	wait(g, 3)
	check("taking the color off on the way up leaves the way as it was", d.leads == "green" and int(d.shown) >= 1)
	put(g, 3478.0)
	g._wear("")
	wait(g, 3)
	check("... and down on the ground it is the new world's again", d.leads == "lime")
	check("... with its door still to be reached", take(g, "last_tree") == "lime" and not g.visiting)
	g = hub(SIX + ["amber"])
	var n := g.platforms.size()
	g._wear("yellow")
	put(g, 1790.0)
	wait(g, 100)
	check("the light lays its stair for yellow", g.platforms.size() == n + 7)
	g._wear("")
	wait(g, 2)
	check("... and takes it up again when there is nowhere left for it to go", g.platforms.size() == n and g.hub.dep("field_light").leads == "")
	g._wear("yellow")
	check("... and lays it again", take(g, "field_light") == "yellow")


func quiet_worlds() -> void:
	for w: String in SIX:
		var g := visit(w)
		var up := 0
		var ordinary := 0
		for f: Sim.Foe in g.foes:
			if f.state != "gone" and f.state != "dead":
				if KEEPERS.has(f.kind):
					up += 1
				else:
					ordinary += 1
		check("%s, come back to: its keeper is gone and ordinary foes are there (%d)" % [w, ordinary], up == 0 and ordinary > 0)
		check("... its color is hers", g.owns(w))
		wait(g, 400)
		check("... and standing where she came in does not send her home at once", not g.done)
		g.iris.hp = 0
		g._respawn()
		up = 0
		for f: Sim.Foe in g.foes:
			up += 1 if KEEPERS.has(f.kind) and f.state != "gone" and f.state != "dead" else 0
		wait(g, 5)
		check("... and after a fall it is still quiet", up == 0 and not g.done)
		var first := Sim.new(w, {"owned": SIX.filter(func(k: String) -> bool: return k != w)})
		check("... while a first visit is what it was", first.quiet == null)
	var r := visit("red")
	check("the field does not fight its waves again", r.waves_done and r.blocks[r.field_gate].open)


func by_the_way_in() -> void:
	for w: String in SIX:
		var g := visit(w)
		var s: Vector2 = g.quiet.start
		put(g, s.x + 120.0, g.stand_y(s.x + 120.0))
		g.step({})
		put(g, s.x, s.y)
		var hush := saw(g, 100, "home_hush")
		check("%s: gone off and come back, standing still where she came in brings her home" % w, hush and saw(g, 100, "depart")
			and g.depart == "home" and g.depart_from == WAY[w])


## A fall before the second lantern puts her back where she came in. Getting up there is not asking to go home.
func falls_near_the_way_in() -> void:
	for w: String in SIX:
		var g := visit(w)
		for f: Sim.Foe in g.foes:
			f.enter("gone")
		for i in 90:
			g.step({"right": true, "jump": g.iris.on_ground and i % 10 == 0})
		var off: float = absf(g.iris.x - g.quiet.start.x)
		g._hurt(9, 0.0, Vector2(g.iris.x, g.iris.y), "test")
		var up := saw(g, 200, "respawn")
		wait(g, 600)
		check("%s: after a fall near the way in she can stand there as long as she likes" % w, off > g.quiet.STRAY and up
			and absf(g.iris.x - g.quiet.start.x) < 2.0 and not g.done)
	var h := visit("purple")
	for i in 60:
		h.step({"left": true})
	check("purple: a step to the dock as she arrives does not end the visit", h.iris.x <= h.dock_x + 10.0 and not h.done)
	for i in 120:
		h.step({"right": true})
	for i in 200:
		if not h.done:
			h.step({"left": true})
	check("... and once she has been away from it, it takes her home", h.done and h.depart == "home")


## The bot from where she comes in to the way out at the far end.
func through(w: String) -> void:
	var g := visit(w)
	var b := Bot.new()
	var t := 0
	var fought := false
	var knelt := false
	if w == "purple":
		# the Hospice's way out is its dock, where she came in: first out to the last ward and round by the Quiet Ward
		b.quiet = true
		put(g, 120.0)
		while g.iris.x < 11155.0 and t < 7000:
			g.step(b.decide(g))
			t += 1
		check("purple: every ward stands open, out to the Matron's", g.iris.x >= 11155.0)
		put(g, 11300.0)
	while not g.done and t < 14000:
		g.step(b.decide(g))
		t += 1
		knelt = knelt or g.iris.state == "take"
		fought = fought or g.locked.x >= 0.0
	check("%s: she walks through it to the far end and home (%d frames)" % [w, t], g.done and g.depart == "home" and g.depart_from == WAY[w])
	check("... with no keeper's fight, and nothing taken twice", not fought and not knelt)


func raven() -> void:
	var lv: Dictionary = Sim.level("red")
	var had: Variant = lv.get("secrets")
	lv["secrets"] = [{"id": "t_red", "needs": ["orange"], "how": "third", "x": 900, "art": ""}]
	var g := hub(["red", "yellow", "orange"])
	check("a world with something new for her calls from its way back", g.secrets.calls.any(func(s: Dictionary) -> bool: return s.world == "red"))
	for s: Dictionary in g.secrets.here:
		g.secrets.open(s)
	var there := false
	for i in 400:
		put(g, 3300.0)
		g.step({})
		there = there or (g.raven.on_perch and absf(g.raven.x - 3462.0) < 30.0)
	check("... and the raven lands there", there)
	check("not while she lacks the color to open it", not hub(["red"]).secrets.calls.any(func(s: Dictionary) -> bool: return s.world == "red"))
	var f := Sim.new("home", {"hub": true, "owned": ["red", "yellow", "orange"], "from": "", "has_axe": true, "found": ["t_red"]})
	check("... nor once it is found", not f.secrets.calls.any(func(s: Dictionary) -> bool: return s.world == "red"))
	if had == null:
		lv.erase("secrets")
	else:
		lv["secrets"] = had


func open_game() -> Node2D:
	var m: Node2D = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	m.saving = true
	m.save_path = PATH
	return m


## Out of the village and back through main.gd: no card, no walk home, every color kept, and the save in between.
func through_the_game() -> void:
	Save.erase(PATH)
	var m: Node2D = await open_game()
	for c: String in ["red", "blue", "yellow"]:
		m.taken[c] = true
	m._begin("home", "", m._hub_carry(""))
	m.game._wear("red")
	put(m.game, 3462.0)
	for i in 420:
		if m.stage == "red":
			break
		m._physics_process(0.016)
	check("the spark takes her back to the Red Kingdom, quiet", m.stage == "red" and m.game.quiet != null)
	m.free()
	m = await open_game()
	check("closing the game there and opening it again does not wake the keeper", m._load_game() and m.stage == "red" and m.game.quiet != null
		and m.game.bearer.state == "dead")
	put(m.game, m.game.exit_x + 4.0, m.game.stand_y(m.game.exit_x + 4.0))
	for i in 420:
		if m.stage != "red":
			break
		m._physics_process(0.016)
	check("out at the far end it is Gray Hollow again, not the walk home", m.stage == "home" and m.game.hub != null)
	check("... at the last tree, with every color she had", absf(m.game.iris.x - 3402.0) < 2.0 and m.game.owns("blue") and m.game.owns("yellow"))
	check("... and in gray, so that she is not sent straight back", m.game.iris.stance == "" and m.game.quiet == null)
	m.free()
	Save.erase(PATH)
