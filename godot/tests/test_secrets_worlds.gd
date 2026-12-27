extends SceneTree
## The reopening secrets out in the finished worlds (secrets.gd), each by the same five questions: does it stay shut without
## its color, whatever she does; does the one move open it, once; is it open on the next visit; does the raven show it only
## while it can be opened; and, for the high ledges, is the best she can do without the color not enough.
## Run: godot --headless --path godot -s tests/test_secrets_worlds.gd [-- a world]

const Sim := preload("res://sim.gd")
const ALL := ["red", "yellow", "blue", "orange", "green", "purple", "vermilion", "amber", "lime", "teal", "indigo", "magenta"]

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func world(w: String, owned: Array, found: Array = []) -> Sim:
	var g := Sim.new(w, {"hub": true, "visit": true, "owned": owned, "from": "jetty", "has_axe": true, "found": found})
	return g


## Nobody about, so that only she and the place are tried.
func alone(g: Sim) -> void:
	for f: Variant in g.foes:
		f.enter("gone")


func put(g: Sim, x: float, y: float, facing: int) -> void:
	g.iris.x = x
	g.iris.y = y
	g.iris.vx = 0.0
	g.iris.vy = 0.0
	g.iris.on_ground = true
	g.iris.facing = facing
	g.iris.hp = g.max_hp()
	g.iris.enter("free")


## Step once; how many secrets that opened.
func tick(g: Sim, input: Dictionary = {}) -> int:
	g.step(input)
	return g.events.filter(func(e: Dictionary) -> bool: return e.type == "secret").size()


## `cuts` cuts of the chain in this color from here, one after the other. The chain starts again when it is through.
func chain(g: Sim, color: String, x: float, y: float, facing: int, cuts := 3) -> int:
	put(g, x, y, facing)
	g._wear(color)
	var n := 0
	var made := 0
	var was: int = g.swing_n
	for i in 60 * cuts:
		g.iris.vx = 0.0
		n += tick(g, {"light": true} if made < cuts and i % 4 == 0 else {})
		if g.swing_n != was:
			made += 1
			was = g.swing_n
	return n


## The axe, in this color.
func axe(g: Sim, color: String, x: float, y: float, facing: int) -> int:
	put(g, x, y, facing)
	g._wear(color)
	var n := 0
	for i in 110:
		n += tick(g, {"heavy": i == 0})
	return n


## Her light, held a while in each direction it goes.
func shine(g: Sim, x: float, y: float, facing: int) -> int:
	put(g, x, y, facing)
	g._wear("yellow")
	var n := 0
	for aim: Dictionary in [{}, {"up": true}, {"up": true, "right": facing > 0, "left": facing < 0}]:
		for i in 90:
			var held := aim.duplicate()
			held["shine"] = true
			n += tick(g, held)
	return n


## Everything she has, in every color she owns, on both sides of it.
func everything(g: Sim, xs: Array, y: float) -> int:
	var n := 0
	for color: String in [""] + g.owned.keys():
		for t: Array in xs:
			n += chain(g, color, t[0], y, t[1], 4)
			n += axe(g, color, t[0], y, t[1])
	if g.owns("yellow"):
		for t: Array in xs:
			n += shine(g, t[0], y, t[1])
	return n


func open_ways(g: Sim) -> void:
	for w: Dictionary in g.seals:
		w.open = true


## The five questions but the last. `how` is given the Sim and does the move; it returns how many secrets opened.
func ask(w: String, id: String, xs: Array, y: float, how: Callable, extra: Array = [], before := Callable()) -> void:
	var needs: Array = []
	var probe := world(w, ALL)
	needs = probe.secrets.get_secret(id).needs
	for miss: String in needs:
		var g := world(w, ALL.filter(func(k: String) -> bool: return k != miss))
		alone(g)
		open_ways(g)
		if before.is_valid():
			before.call(g)
		everything(g, xs, y)
		var s := g.secrets.get_secret(id)
		check("%s stays shut without %s" % [id, miss], not s.open and not g.secrets.openable(s) and not g.secrets.found.has(id))
	var g := world(w, needs + extra)
	open_ways(g)
	check("%s opens, once" % id, how.call(g) == 1 and g.secrets.found.keys() == [id])
	check("%s does not open twice" % id, how.call(g) == 0)
	var again := world(w, needs + extra, [id])
	check("%s is open on the next visit" % id, again.secrets.get_secret(id).open and not again.secrets.openable(again.secrets.get_secret(id)))
	raven(w, id, needs + extra, y)


func raven(w: String, id: String, owned: Array, y: float) -> void:
	var g := world(w, owned)
	alone(g)
	for s: Dictionary in g.survivors.here:
		g.survivors.met[s.id] = true
	var s := g.secrets.get_secret(id)
	var from: float = s.x - 170.0
	var there := false
	for i in 700:
		put(g, from, y, 1)
		g.step({})
		there = there or (g.raven.mode == "show" and g.raven.on_perch and g.raven.look_x == s.x)
	check("the raven lands by %s" % id, there)
	g = world(w, owned, [id])
	put(g, from, y, 1)
	check("... not once it is found", g.raven._spot().get("id", "") != id)
	g = world(w, [w])
	put(g, from, y, 1)
	check("... nor before she can open it", g.raven._spot().get("id", "") != id)


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	for w: String in ["red"]:
		if only.is_empty() or only.has(w):
			call(w)
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- the Red Kingdom

func red() -> void:
	var road := 124.0
	ask("red", "red_brazier", [[2440.0, 1], [2500.0, -1]], road, func(g: Sim) -> int: return axe(g, "orange", 2440.0, road, 1))
	ask("red", "red_cairn", [[2440.0, 1], [2500.0, -1]], road, func(g: Sim) -> int: return chain(g, "vermilion", 2440.0, road, 1))
	ask("red", "red_playbill", [[2930.0, 1], [2980.0, -1]], road, func(g: Sim) -> int: return chain(g, "magenta", 2925.0, road, 1, 4))
	ask("red", "red_infirmary", [[2280.0, 1], [2250.0, 1]], 150.0, func(g: Sim) -> int: return chain(g, "purple", 2280.0, 150.0, 1))

	var g := world("red", ["red", "orange", "vermilion", "magenta"])
	alone(g)
	check("behind their doors they are out of reach", axe(g, "orange", 2440.0, road, 1) + chain(g, "vermilion", 2440.0, road, 1) + chain(g, "magenta", 2925.0, road, 1, 4) == 0)
	check("the slash opens the shed, and then they are not", chain(g, "red", 2440.0, road, 1) == 0
		and axe(g, "orange", 2440.0, road, 1) == 1 and chain(g, "vermilion", 2440.0, road, 1) == 1)
	open_ways(g)
	check("three cuts on the dummy are not enough", chain(g, "magenta", 2925.0, road, 1, 3) == 0)
	for i in 200:
		g.step({})
	check("... and the count is lost with time", chain(g, "magenta", 2925.0, road, 1, 3) == 0)
	check("cuts that miss the dummy count for nothing", chain(g, "magenta", 2860.0, road, 1, 8) == 0)
	check("the door of a found one is open on the next visit", world("red", ["red"], ["red_cairn"]).seals.any(func(d: Dictionary) -> bool: return d.id == "shed" and d.open))

	g = world("red", ["red", "purple"])
	alone(g)
	put(g, 2280.0, 150.0, 1)
	g._wear("purple")
	g.iris.hp = 1
	g.secrets.open(g.secrets.get_secret("red_infirmary"))
	check("the infirmary mends her fully", g.iris.hp == g.max_hp())
	g.iris.hp = 2
	put_only(g, 2290.0)
	g.step({})
	check("... once a visit", g.iris.hp == 2)
	g = world("red", ["red", "purple"], ["red_infirmary"])
	alone(g)
	put_only(g, 2290.0)
	g.iris.hp = 2
	g.step({})
	check("... and on the next one too", g.iris.hp == g.max_hp())
	g = world("red", ["red", "purple"], ["red_infirmary"])
	g.set_hollow(true)
	put_only(g, 2290.0)
	g.iris.hp = 1
	g.step({})
	check("... but nothing mends in Hollow mode", g.iris.hp == 1)

	# a first run knows nothing of any of it
	g = Sim.new("red")
	check("on a first run nothing there opens or is pointed to", g.secrets.here.all(func(s: Dictionary) -> bool: return not g.secrets.openable(s)))


func put_only(g: Sim, x: float) -> void:
	var hp: int = g.iris.hp
	put(g, x, 150.0, 1)
	g.iris.hp = hp
