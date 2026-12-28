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
		if made >= cuts and g.iris.state == "free" or made == 0 and i > 30:
			break
	return n


## The axe, in this color.
func axe(g: Sim, color: String, x: float, y: float, facing: int) -> int:
	put(g, x, y, facing)
	g._wear(color)
	var n := 0
	for i in 110:
		n += tick(g, {"heavy": i == 0})
		if i > 20 and g.iris.state == "free":
			break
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


## The best she can do for height with no spring: a run, both jumps and the dash, over many timings, up held for a ledge.
## Returns whether she ever stood at `high`.
func climbs(g: Sim, x: float, y: float, high: float) -> bool:
	for dj in range(13, 29, 2):
		for dash in [-1, 25, 29, 33, 37, 41, 45]:
			for from: float in [-150.0, -110.0, -70.0, -20.0]:
				put(g, x + from, y, 1)
				g.iris.jumps = 2
				g.iris.dash_ready = true
				g.iris.dodge_cooldown = 0
				g._wear("")
				for i in 90:
					g.step({"right": true, "up": true, "jump": i == 0 or i == dj, "dodge": i == dash})
					if g.iris.on_ground and absf(g.iris.y - high) < 1.0:
						return true
					if i > 20 and g.iris.on_ground:
						break
	return false


## The lime way: the third cut plants a spring under the ledge, she steps on it, and jumps once more at the top.
func spring_up(g: Sim, x: float, y: float) -> int:
	var n := chain(g, "lime", x - 30.0, y, 1)
	put(g, x, y, 1)
	var jumped := false
	for i in 140:
		var top: bool = not jumped and not g.iris.on_ground and g.iris.vy > -0.6
		n += tick(g, {"up": true, "jump": top})
		jumped = jumped or top
	return n


## The same with nothing held but the jump: a spring under her, and the second jump at any time near the top of its throw.
## Returns the tries that did not reach it.
func plain_springs(w: String, id: String) -> int:
	var missed := 0
	for off in [-20.0, -10.0, 0.0, 10.0, 20.0]:
		for late in [-2.5, -1.0, 0.0]:
			var g := world(w, [w, "lime"])
			alone(g)
			var s := g.secrets.get_secret(id)
			put(g, s.x + off, g.stand_y(s.x + off), 1)
			g._wear("lime")
			g.tert.springs = [{"x": g.iris.x, "y": g.iris.y, "t": 0, "cool": 0}]
			var jumped := false
			for i in 140:
				var now: bool = not jumped and not g.iris.on_ground and g.iris.vy > late
				tick(g, {"jump": now})
				jumped = jumped or now
			missed += 0 if s.open else 1
	return missed


## One that is opened on foes: with them dead nothing points to it, and a fall brings them back.
func wants_foes(w: String, id: String, owned: Array) -> void:
	var g := world(w, owned)
	var s := g.secrets.get_secret(id)
	var there: Array = g.secrets._foes_at(s)
	check("%s is pointed to while its foes are up" % id, there.size() >= g.secrets._wants(s) and g.secrets.pointed(s))
	for f: Variant in there:
		g._damage(f, 99, true, "cut")
	for i in 120:
		put(g, s.x - 300.0, g.stand_y(s.x - 300.0), 1)
		g.step({})
	check("... not once they are dead", not g.secrets.pointed(s) and g.raven._spot().get("id", "") != id)
	g.iris.hp = 0
	g._respawn()
	g.step({})
	check("... and a fall brings them back, whole", g.secrets.pointed(s) and there.all(func(f: Variant) -> bool:
		return f.state != "dead" and f.state != "gone" and f.hp == int(f.spec.hp)))
	g = world(w, owned, [id])
	var kin: Array = g.secrets._foes_at(g.secrets.get_secret(id))
	for f: Variant in kin:
		g._damage(f, 99, true, "cut")
	for i in 120:
		g.step({})
	g._respawn()
	check("... but not once it is found", kin.all(func(f: Variant) -> bool: return f.state == "dead" or f.state == "gone"))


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
	var s := g.secrets.get_secret(id)
	if g.secrets._wants(s) == 0:   # (one that is opened on foes is pointed to only while they are up)
		alone(g)
	for k: Dictionary in g.survivors.here:
		g.survivors.met[k.id] = true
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
	g = world(w, [w].filter(func(k: String) -> bool: return k != s.needs[0]))
	put(g, from, y, 1)
	check("... nor before she can open it", g.raven._spot().get("id", "") != id)


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	for w: String in ["red", "yellow", "blue", "green", "orange", "purple"]:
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


# ---------------------------------------------------------------- the Golden Sanctum

func yellow() -> void:
	var hall := -130.0
	var road := -530.0
	var up := func(x: float, y: float, dir: int) -> Callable:
		return func(g: Sim) -> int:
			alone(g)
			put(g, x, y, dir)
			g._wear("yellow")
			var n := 0
			for i in 40:
				n += tick(g, {"up": true, "shine": true})
			return n
	ask("yellow", "yellow_lamps", [[1570.0, 1], [1590.0, -1]], hall, up.call(1570.0, hall, 1))
	ask("yellow", "yellow_road", [[2770.0, 1], [2790.0, -1]], -330.0, up.call(2770.0, -330.0, 1))
	var slant := func(g: Sim) -> int:
		alone(g)
		put(g, 3870.0, road, 1)
		g._wear("yellow")
		var n := 0
		for i in 40:
			n += tick(g, {"up": true, "right": i > 2, "shine": true})
		return n
	ask("yellow", "yellow_lamplighter", [[3870.0, 1], [4030.0, -1], [3940.0, 1]], road, slant)
	var g := world("yellow", ["yellow"])
	check("straight up, the Lenswalk's hood is in the way", up.call(3940.0, road, 1).call(g) == 0)

	# only her own light: every lamp there is, turned on it from every side
	g = world("yellow", ["yellow"])
	alone(g)
	for id: String in ["yellow_lamps", "yellow_road", "yellow_lamplighter"]:
		var s := g.secrets.get_secret(id)
		put(g, s.x - 60.0, s.floor, 1)
		for d in 8:
			var from: Vector2 = Vector2(s.lens[0], s.lens[1]) - g.light.DIRS[d] * 50.0
			g.light.add_lamp("t%s%d" % [id, d], from, d, true)
	var n := 0
	for i in 60:
		n += tick(g)
	check("no lamp's beam lights them, from any side", n == 0 and g.light.beams.size() >= 24)
	check("and they are nothing to the tower's own beams", not g.light.sockets.values().any(func(k: Dictionary) -> bool: return absf(k.x - 1580.0) < 4.0 or absf(k.x - 2780.0) < 4.0 or absf(k.x - 3950.0) < 4.0))

	# the amber one wants the two acolytes
	var both := func(g2: Sim) -> int:
		var two: Array = g2.foes.filter(func(f: Variant) -> bool: return f.kind == "acolyte" and absf(f.x - 1370.0) < 150.0)
		var m := 0
		for f: Variant in two:
			f.enter(f.rest_state)
			f.hp = int(f.spec.hp)
			m += chain(g2, "amber", f.x - 24.0, hall, 1, 1)
		return m
	ask("yellow", "yellow_moth", [[1340.0, 1], [1400.0, -1]], hall, both)
	g = world("yellow", ["yellow", "amber"])
	var a: Variant = g.foes.filter(func(f: Variant) -> bool: return f.kind == "acolyte" and absf(f.x - 1370.0) < 150.0)[0]
	check("one in resin is not enough", chain(g, "amber", a.x - 24.0, hall, 1, 1) == 0 and a.resin > 0)
	wants_foes("yellow", "yellow_moth", ["yellow", "amber"])

	# the lime one
	var ledge := -680.0
	ask("yellow", "yellow_view", [[5230.0, 1], [5250.0, -1]], road, func(g2: Sim) -> int:
		alone(g2)
		return spring_up(g2, 5240.0, road))
	g = world("yellow", ALL.filter(func(k: String) -> bool: return k != "lime"))
	alone(g)
	check("no jump of hers reaches the ledge over the last road", not climbs(g, 5240.0, road, ledge))
	check("a spring and a jump reach it with nothing else held", plain_springs("yellow", "yellow_view") == 0)
	var high := g.secrets.get_secret("yellow_view")
	check("it is off the screen from the road, so the raven and a mark wait down there", high.mark[1] > road - 60.0 and high.perch[1] == road)
	put(g, 5240.0, ledge, 1)
	check("... and to stand there without lime finds nothing", tick(g) == 0 and g.iris.on_ground)

	# the half-gate: the low lens from the ground, the high one from the top of a jump
	var gate := func(g2: Sim) -> int:
		alone(g2)
		var m := shine(g2, 5780.0, road, 1)
		put(g2, 5780.0, road, 1)
		for i in 160:
			m += tick(g2, {"shine": true, "jump": g2.iris.on_ground and i % 3 == 0})
		return m
	ask("yellow", "yellow_garden", [[5780.0, 1]], road, gate)
	check("the gate stands open on the next visit, both lenses burning", world("yellow", ["yellow", "blue"], ["yellow_garden"]).green_open())
	g = world("yellow", ["yellow"])
	gate.call(g)
	check("without blue the gate is shut", not g.green_open())
	g = Sim.new("yellow", {"owned": ["red", "blue"]})
	check("on a first run nothing there is pointed to", g.secrets.here.all(func(s: Dictionary) -> bool: return not g.secrets.openable(s)))


# ---------------------------------------------------------------- the Drowned Cathedral

## Up by the stars, in indigo: from each to the next with a jump, and the second jump where one is not enough.
func by_stars(g: Sim, from: Vector2, high: float) -> int:
	put(g, from.x, from.y, 1)
	g._wear("indigo")
	var n := 0
	for st: Rect2 in g.tert.stars + [Rect2(high_x(g), high, 1.0, 4.0)]:
		var to := st.get_center().x
		var t := 0
		var twice := false
		for i in 150:
			var p := g.iris
			var there: bool = p.on_ground and absf(p.y - st.position.y) < 1.5
			if there and i > 2:
				break
			var input := {"up": true}
			if p.on_ground:
				t += 1
				twice = false
				input["jump"] = t % 4 == 1
			elif not twice and p.vy > -1.0:
				input["jump"] = true
				twice = true
			if absf(to - p.x) > 3.0:
				input["right" if to > p.x else "left"] = true
			n += tick(g, input)
	for i in 10:
		n += tick(g)
	return n


func high_x(g: Sim) -> float:
	for s: Dictionary in g.secrets.here:
		if s.how == "stand":
			return s.x
	return 0.0


func blue() -> void:
	ask("blue", "blue_songbook", [[5470.0, 1], [5530.0, -1]], 150.0, func(g: Sim) -> int: return chain(g, "green", 5470.0, 150.0, 1))
	ask("blue", "blue_window", [[7760.0, 1], [7820.0, -1]], 150.0, func(g: Sim) -> int: return chain(g, "purple", 7760.0, 150.0, 1))
	ask("blue", "blue_rowboat", [[1080.0, 1], [1130.0, -1]], 150.0, func(g: Sim) -> int: return chain(g, "teal", 1080.0, 150.0, 1))
	ask("blue", "blue_chart", [[7990.0, 1], [8050.0, -1]], 150.0, func(g: Sim) -> int:
		alone(g)
		return by_stars(g, Vector2(7930.0, 150.0), -92.0))
	var g := world("blue", ALL.filter(func(k: String) -> bool: return k != "indigo"))
	alone(g)
	check("no jump of hers reaches the gallery from the ground", not climbs(g, 8042.0, 150.0, -92.0))
	check("... nor from the top of the wall before it", not climbs(g, 7690.0, -10.0, -92.0))
	g = world("blue", ["blue", "indigo"])
	alone(g)
	put(g, 7982.0, 56.0, 1)
	g.step({})
	check("in any other color the stars do not hold her", not g.iris.on_ground)

	# stars, ice and the boat in one level
	g = Sim.new("blue")
	check("the boat holds her on a first crossing", g.tert.active and g.platforms.any(func(r: Rect2) -> bool: return r.position.x == float(g.boat.x) and r.size.x == float(g.boat.w)))
	put(g, 80.0, 150.0, 1)
	for i in 200:
		g.step({})
	check("... and carries her out", g.iris.on_ground and g.boat.moved > 60.0 and g.on_boat())
	g = world("blue", ["blue", "indigo"])
	alone(g)
	g._wear("indigo")
	g.ice = {"kind": "slab", "x": 1850.0, "y": 100.0, "t": 0, "w": {}}
	g.step({})
	var slab := func() -> bool: return g.platforms.any(func(r: Rect2) -> bool: return absf(r.get_center().x - 1850.0) < 1.0 and r.position.y == 100.0)
	check("a slab of ice and the stars hold together", slab.call() and g.platforms.has(g.tert.stars[0]))
	put(g, 1850.0, 100.0, 1)
	for i in 30:
		g.step({})
	check("... and she stands on it", g.iris.on_ground and g.iris.y == 100.0)
	g = Sim.new("blue", {"owned": ["red"]})
	check("on a first run nothing there is pointed to, and no star is seen", not g.tert.stars_seen()
		and g.secrets.here.all(func(s: Dictionary) -> bool: return not g.secrets.openable(s)))


# ---------------------------------------------------------------- the Verdant Overgrowth

func green() -> void:
	ask("green", "green_can", [[2650.0, -1], [2610.0, 1]], 150.0, func(g: Sim) -> int: return chain(g, "teal", 2650.0, 150.0, -1))
	ask("green", "green_nest", [[2790.0, 1], [2810.0, -1]], 150.0, func(g: Sim) -> int:
		alone(g)
		return spring_up(g, 2800.0, 150.0))
	var g := world("green", ALL.filter(func(k: String) -> bool: return k != "lime"))
	alone(g)
	check("no jump of hers reaches the bough", not climbs(g, 2800.0, 150.0, 0.0))
	check("a spring and a jump reach it with nothing else held", plain_springs("green", "green_nest") == 0)
	check("... nor a throw off the vine over the pit", not swings_to(g, 0.0) and swung > 0)
	for q: Array in [g.platforms, g.base_platforms]:
		q.append(Rect2(2766.0, 30.0, 68.0, 4.0))
	check("(the same tries do reach one 120 px up)", climbs(g, 2800.0, 150.0, 30.0))


var swung := 0


## Off the vine's rope at every point of its swing, then the jump she has left and the dash.
func swings_to(g: Sim, high: float) -> bool:
	for off in range(4, 100, 8):
		for dj in [6, 12, 18, 24]:
			for dash in [-1, 20, 30]:
				put(g, 2494.0, 118.0, 1)
				g._wear("")
				g.iris.on_ground = false
				g.iris.jumps = 1
				g.iris.dash_ready = true
				g.swinger.cool = 0
				var t := -1
				var held := 0
				for i in 260:
					var on: bool = g.iris.state == "swing"
					held += 1 if on else 0
					if t >= 0 or (held > 0 and not on):
						t += 1
						swung += 1
					g.step({"right": true, "up": true, "jump": (on and held == off) or t == dj, "dodge": t == dash})
					if g.iris.on_ground and absf(g.iris.y - high) < 1.0:
						return true
					if i > 10 and (g.iris.on_ground or g.iris.y > 190.0):
						break
	return false


# ---------------------------------------------------------------- the Ember Hearth

func orange() -> void:
	ask("orange", "orange_pantry", [[4205.0, 1], [4255.0, -1]], 150.0, func(g: Sim) -> int:
		alone(g)
		return chain(g, "vermilion", 4205.0, 150.0, 1))
	var two := func(g: Sim) -> int:
		var n := 0
		var tenders: Array = g.foes.filter(func(f: Variant) -> bool: return f.kind == "tender" and absf(f.x - 2720.0) < 80.0 and f.home > 2700.0)
		alone(g)
		for i in 2:
			var f: Variant = tenders[i]
			f.enter(f.rest_state)
			f.hp = int(f.spec.hp)
			f.x = 2660.0 + 80.0 * i
			n += chain(g, "amber", f.x - 24.0, 150.0, 1, 1)
		return n
	ask("orange", "orange_honey", [[2690.0, 1], [2750.0, -1]], 150.0, two)
	wants_foes("orange", "orange_honey", ["orange", "amber"])


# ---------------------------------------------------------------- the Violet Hospice

func purple() -> void:
	ask("purple", "purple_sky", [[2150.0, 1], [2230.0, -1]], 150.0, func(g: Sim) -> int:
		alone(g)
		return by_stars(g, Vector2(2130.0, 150.0), -114.0))
	var g := world("purple", ALL.filter(func(k: String) -> bool: return k != "indigo"))
	alone(g)
	check("no jump of hers reaches the dome from the floor", not climbs(g, 2196.0, 150.0, -114.0))
	check("... nor from the Rotunda's ledge", not climbs(g, 2340.0, 84.0, -114.0) and not climbs(g, 2420.0, 84.0, -114.0))
	var show := func(g2: Sim, where: float, cuts: int) -> int:
		var n := 0
		var f: Variant = g2.foes.filter(func(q: Variant) -> bool: return q.kind == "stitcher")[0]
		alone(g2)
		for i in cuts:
			f.enter(f.rest_state)
			f.hp = int(f.spec.hp)
			f.x = where
			n += chain(g2, "magenta", where - 24.0, 150.0, 1, 1)
		return n
	ask("purple", "purple_stage", [[1670.0, 1], [1730.0, -1]], 150.0, func(g2: Sim) -> int: return show.call(g2, 1580.0, 4))
	g = world("purple", ["purple", "magenta"])
	check("three landed cuts on the stitcher are not enough", show.call(g, 1580.0, 3) == 0)
	g = world("purple", ["purple", "magenta"])
	check("nor four a long way off", show.call(g, 1400.0, 4) == 0)
	wants_foes("purple", "purple_stage", ["purple", "magenta"])
	# the slabs of ice she lays hold beside the stars
	g = world("purple", ["purple", "blue", "indigo"])
	alone(g)
	g.veins.slabs.append({"x": 2300.0, "y": 100.0, "t": 0})
	g.tert.step()
	check("a slab of ice and the stars hold together", g.platforms.any(func(r: Rect2) -> bool: return r.position.y == 100.0 and absf(r.get_center().x - 2300.0) < 1.0))
