extends SceneTree
## The reopening secrets (secrets.gd): that each stays shut without its color, opens once with its own move, is open on the
## next visit and after the game is closed, and that the raven points to it only while it can be opened.
## Run: godot --headless --path godot -s tests/test_secrets.gd

const Sim := preload("res://sim.gd")
const Save := preload("res://save.gd")
const PATH := "user://test_secrets.json"
const ALL := ["red", "yellow", "blue", "orange", "green", "purple", "vermilion", "amber", "lime", "teal", "indigo", "magenta"]

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func hub(owned: Array, found: Array = []) -> Sim:
	return Sim.new("home", {"hub": true, "owned": owned, "from": "", "has_axe": true, "found": found})


func put(g: Sim, x: float, y: float, facing: int) -> void:
	g.iris.x = x
	g.iris.y = y
	g.iris.vx = 0.0
	g.iris.vy = 0.0
	g.iris.on_ground = true
	g.iris.facing = facing
	g.iris.enter("free")


## The whole chain of cuts in this color, from here. Returns how many secrets that opened.
func chain(g: Sim, color: String, x: float, y: float, facing: int, cuts := 3) -> int:
	put(g, x, y, facing)
	g._wear(color)
	var n := 0
	for i in 110:
		var cut: bool = i % 6 == 0 and (g.iris.state == "free" and i < 10 or g.iris.state == "light" and g.iris.combo < cuts - 1)
		g.step({"light": true} if cut else {})
		for e: Dictionary in g.events:
			n += 1 if e.type == "secret" else 0
	return n


func _init() -> void:
	gray_hollow()
	raven_in_the_village()
	the_bell()
	await saving()
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func gray_hollow() -> void:
	check("Gray Hollow has its three only once it is the hub", hub(["red"]).secrets.here.size() == 3
		and Sim.new("gray").secrets.here.is_empty() and Sim.new("home").secrets.here.is_empty())
	# id, color, cuts it takes, where she stands, which way she faces
	for t: Array in [["gray_door", "red", 3, 2750.0, 1], ["gray_ice", "blue", 1, 1190.0, 1], ["gray_window", "yellow", 1, 1572.0, -1]]:
		var id: String = t[0]
		var color: String = t[1]
		var without: Array = ALL.filter(func(k: String) -> bool: return k != color and (k != "red"))
		var g := hub(["red"] + without)
		if color == "red":
			g.owned.erase("red")   # the hub always has red: take it away to see the door stay shut
		var n := 0
		for k: String in [""] + g.owned.keys():
			n += chain(g, k, t[3], 150.0, t[4])
		check("%s stays shut in every other color" % id, n == 0 and not g.secrets.get_secret(id).open and not g.secrets.openable(g.secrets.get_secret(id)))
		g = hub(["red", color])
		if int(t[2]) == 3:
			check("%s: two cuts are not enough" % id, chain(g, color, t[3], 150.0, t[4], 2) == 0)
		check("%s: turned away from it, nothing" % id, chain(g, color, t[3], 150.0, -int(t[4])) == 0)
		check("%s opens to %s, once" % [id, color], chain(g, color, t[3], 150.0, t[4]) == 1 and g.secrets.found.keys() == [id])
		check("%s does not open twice" % id, chain(g, color, t[3], 150.0, t[4]) == 0)
		var again := hub(["red", color], g.secrets.found.keys())
		check("%s is still open on the next visit" % id, again.secrets.get_secret(id).open and chain(again, color, t[3], 150.0, t[4]) == 0)
	# the lane by the tower is a deep one: she can kick up its walls and out again
	var deep := hub(["red", "blue"])
	put(deep, 1190.0, 150.0, 1)
	var out := false
	var way := 1
	for i in 900:
		var p := deep.iris
		if p.cling != 0:
			way = p.cling
			deep.step({"right": way > 0, "left": way < 0, "jump": true})   # a kick off the wall she holds
			way = -way
		else:
			deep.step({"right": way > 0, "left": way < 0, "jump": p.on_ground and i % 2 == 0})
		out = out or (p.on_ground and p.y <= 0.0)
	check("she can climb out of the lane by the tower", out)
	var up := hub(["red", "yellow"])
	check("from the roof over it the window is out of reach", chain(up, "yellow", 1545.0, 92.0, 1) == 0)


## Found already, so that the raven has no way back to show and looks only at the village's own.
const ELSEWHERE := ["yellow_lamps", "yellow_road", "yellow_lamplighter"]


func raven_in_the_village() -> void:
	for t: Array in [["gray_door", ["red"], 2600.0], ["gray_window", ["red", "yellow"], 1700.0]]:
		var g := hub(t[1], ELSEWHERE)
		var s: Dictionary = g.secrets.get_secret(t[0])
		var there := false
		for i in 400:
			put(g, t[2], 150.0, 1)
			g.step({})
			there = there or (g.raven.mode == "show" and g.raven.on_perch and g.raven.look_x == s.x)
		check("the raven lands by %s while it can be opened" % t[0], there)
		put(g, s.x + 20.0, 150.0, -1)
		g.step({})
		put(g, t[2], 150.0, 1)
		g.step({})
		check("... and leaves it be once she has stood there", g.raven._spot().get("id", "") != t[0])
		g = hub(t[1], [t[0]])
		put(g, t[2], 150.0, 1)
		check("... or once it is found", g.raven._spot().get("id", "") != t[0])
	var none := hub(["red"])
	put(none, 1700.0, 150.0, 1)
	check("it does not point at one she cannot open yet", none.raven._spot().get("id", "") != "gray_window")
	var lane := hub(["red", "blue"])
	lane.secrets.open(lane.secrets.get_secret("gray_door"))
	var down := false
	for i in 500:
		put(lane, 1130.0, 0.0, 1)
		lane.step({})
		down = down or (lane.raven.on_perch and lane.raven.y > 140.0)
	check("from the roofs it goes down into the lane by the tower to show the water", down)


## Every id there is, read from the level files.
func every() -> Array:
	var ids: Array = Sim.level("gray").hub.secrets.map(func(s: Dictionary) -> String: return s.id)
	for w: String in Sim.Quiet.WORLDS:
		ids.append_array(Sim.level(w).get("secrets", []).map(func(s: Dictionary) -> String: return s.id))
	return ids


## Three clean parries: what her health is after them.
func mended(g: Sim, hp: int) -> int:
	g.iris.hp = hp
	for i in Sim.PARRIES_TO_HEAL:
		g._count_parry(null)
	return g.iris.hp


func the_bell() -> void:
	var all := every()
	var once := {}
	for id: String in all:
		once[id] = true
	check("the levels hold %d secrets, no two of one name" % Sim.Secrets.COUNT, all.size() == Sim.Secrets.COUNT and once.size() == all.size())
	var most := all.slice(1)
	for t: Array in [[most, 5, false], [all, 6, true]]:
		var g := hub(ALL, t[0])
		var tolls := 0
		for i in 3200:
			g.step({})
			tolls += g.events.filter(func(e: Dictionary) -> bool: return e.type == "bell_home").size()
		check("with %d found she has %d hits and the bell %s" % [t[0].size(), t[1], "tolls" if t[2] else "is silent"],
			g.max_hp() == t[1] and g.iris.hp == t[1] and (tolls >= 2) == t[2] and (tolls == 0) != t[2])
		check("... parries mend her up to that and no further", mended(g, t[1] - 1) == t[1] and mended(g, t[1]) == t[1])
		g = Sim.new("red", {"hub": true, "visit": true, "owned": ALL, "from": "jetty", "has_axe": true, "found": t[0]})
		check("... out in the worlds too", g.max_hp() == t[1] and g.iris.hp == t[1])
		g = Sim.new("final", {"hub": true, "owned": ALL, "has_axe": true, "found": t[0]})
		check("... and before the last keeper", g.max_hp() == t[1] and g.iris.hp == t[1])
		g.set_hollow(true)
		check("... but Hollow mode stays at three", g.max_hp() == 3 and g.iris.hp == 3 and mended(g, 2) == 2)
	var last := hub(ALL, most)
	last.iris.hp = 2
	last.secrets.open(last.secrets.get_secret(all[0]))
	check("the last one found, the bell is heard at once and she has one hit more", last.max_hp() == 6 and last.iris.hp == 3
		and last.events.any(func(e: Dictionary) -> bool: return e.type == "bell_home" and e.first))
	last = hub(ALL, most)
	last.set_hollow(true)
	last.iris.hp = 2
	last.secrets.open(last.secrets.get_secret(all[0]))
	check("... though in Hollow mode it mends nothing", last.iris.hp == 2)


func open_game() -> Node2D:
	var m: Node2D = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	m.saving = true
	m.save_path = PATH
	return m


func saving() -> void:
	Save.erase(PATH)
	var m: Node2D = await open_game()
	var shapes := {}
	for c: String in ALL:
		shapes[m.SHAPE_ROWS[m._shape_name(c)]] = c
	check("each of the twelve colors has a shape of its own to mark its secrets", shapes.size() == ALL.size())
	m.taken = {"red": true, "yellow": true}
	m._begin("home", "", m._hub_carry(""))
	m.game.secrets.open(m.game.secrets.get_secret("gray_window"))
	m._react()
	m.free()   # no closing notice at all
	m = await open_game()
	check("a secret is kept the moment it is found", m._load_game() and m.game.secrets.get_secret("gray_window").open and m.found.has("gray_window"))
	m._begin(m.stage, "", {"hub": true, "owned": ["red"], "from": ""})
	check("... and when the stage is begun again", m.game.secrets.get_secret("gray_window").open)
	m._begin("red", "", {})
	m._begin("home", "", m._hub_carry(""))
	check("... and through another world", m.game.secrets.get_secret("gray_window").open)
	m.free()

	m = await open_game()
	m._load_game()
	for id: String in every():
		m.found[id] = true
	m._begin("home", "", m._hub_carry(""))
	m._write_save()
	m.free()
	m = await open_game()
	check("the sixth hit is there after the game is closed", m._load_game() and m.game.max_hp() == 6 and m.game.iris.hp == 6)
	m.free()

	# a save from before there were secrets
	var old := Save.read(PATH)
	old.erase("found")
	old.carry.erase("found")
	Save.write(old, PATH)
	m = await open_game()
	check("an older save still loads, with nothing found", m._load_game() and m.found.is_empty() and m.game.owns("yellow"))
	m.found = {"gray_door": true}
	m._new_game()
	check("a new game has found nothing", m.found.is_empty() and m.game.secrets.found.is_empty())
	m.free()
	Save.erase(PATH)
