extends SceneTree
## The Golden Sanctum's tower: its level file, its rooms one by one, and the bot walking all of it
## (design doc section 9, build slices 5 and 6).
## Run: godot --headless --path godot -s tests/test_tower.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")
const Light := preload("res://light.gd")

var failures := 0
var lv: Dictionary = Sim.level("yellow")


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func run(g: Sim, frames: int, input: Dictionary = {}) -> void:
	for i in frames:
		g.step(input)


func saw(g: Sim, kind: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == kind:
			return true
	return false


func _init() -> void:
	structure_tests()
	cut_tests()
	room_tests()
	moth_hall_tests()
	eye_tests()
	lift_tests()
	beat_tests()
	story_tests()
	bot_tests()
	mash_tests()
	print("")
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


## The tower with nobody in it yet, and her standing at `x` on whatever floor is there.
func tower(x := -1.0) -> Sim:
	var g := Sim.new("yellow")
	if x >= 0.0:
		g.iris.x = x
		g.iris.y = g.stand_y(x)
		g.iris.on_ground = true
	return g


func ids(list: Array) -> Array:
	return list.map(func(d: Dictionary) -> String: return String(d.id))


func unique(list: Array) -> bool:
	var seen := {}
	for id: String in list:
		if seen.has(id):
			return false
		seen[id] = true
	return true


# ---------------------------------------------------------------- the level file

func structure_tests() -> void:
	var lamps := ids(lv.lamps)
	var mirrors := ids(lv.mirrors)
	var sockets := ids(lv.sockets)
	var machines := ids(lv.machines)
	check("every lamp, mirror, socket and machine has a name of its own (%d, %d, %d, %d)"
		% [lamps.size(), mirrors.size(), sockets.size(), machines.size()],
		unique(lamps) and unique(mirrors) and unique(sockets) and unique(machines))

	var bad := []
	for m: Dictionary in lv.machines:
		if String(m.get("socket", "")) != "" and not sockets.has(String(m.socket)):
			bad.append(m.id)
		if String(m.get("socket", "")) == "" and not m.has("marks") and not m.has("owns"):
			bad.append(m.id + " (fed by nothing)")
	for l: Dictionary in lv.lamps:
		if String(l.get("power", "")) != "" and not sockets.has(String(l.power)):
			bad.append(l.id)
	for m: Dictionary in lv.mirrors:
		if String(m.get("seized", "")) != "" and not sockets.has(String(m.seized)):
			bad.append(m.id)
	for f: Dictionary in lv.foes:
		if String(f.get("socket", "")) != "" and not sockets.has(String(f.socket)):
			bad.append(f.kind)
	check("every socket a machine, relay lamp, seized mirror or sleeping cog names is in the level (%s)" % ",".join(bad), bad.is_empty())

	var order := true
	for i in range(1, lv.lanterns.size()):
		order = order and float(lv.lanterns[i]) > float(lv.lanterns[i - 1]) + 100.0
	check("the lanterns run left to right, at least 100 px apart (%d of them)" % lv.lanterns.size(), order)

	var g := tower()
	var lantern_ok := true
	for i in lv.lanterns.size():
		var lx := float(lv.lanterns[i])
		for s: Rect2 in g.solids:
			if s.position.x < lx + 16.0 and s.end.x > lx - 16.0 and s.position.y < g.stand_y(lx) - 1.0:
				lantern_ok = false          # a wall within 16 px of a lantern, or the lantern inside one
	check("no lantern stands in or against a wall", lantern_ok)

	var beats_ok := true
	for beat: String in Sim.YELLOW_BEATS:
		beats_ok = beats_ok and lv.beats.has(beat) and int(lv.beats[beat]) < lv.lanterns.size()
	var seq := true
	for i in range(1, Sim.YELLOW_BEATS.size()):
		seq = seq and int(lv.beats[Sim.YELLOW_BEATS[i]]) >= int(lv.beats[Sim.YELLOW_BEATS[i - 1]])
	check("the six beats each name a lantern, in order", beats_ok and seq)

	check("the exit lies inside the world, past the last gate",
		float(lv.exit) < float(lv.width) and float(lv.exit) > float(lv.machines.back().x))

	# the floors: each lift joins the floor on its left (at y0) to the one on its right (at y1)
	var lifts_ok := true
	var shaft_ok := true
	for m: Dictionary in lv.machines:
		if String(m.kind) != "lift":
			continue
		var x0 := float(m.x)
		var x1 := x0 + float(m.get("w", 32.0))
		lifts_ok = lifts_ok and absf(g.stand_y(x0 - 4.0) - float(m.y0)) < 0.5 and absf(g.stand_y(x1 + 4.0) - float(m.y1)) < 0.5
		# the shaft has a ledge to fall onto, 40 px under the pad's foot
		shaft_ok = shaft_ok and absf(g.stand_y(x0 + 8.0) - (float(m.y0) + 40.0)) < 0.5 and bool(m.get("cycle", false))
	check("each lift's foot is level with the floor on its left and its top with the floor on its right", lifts_ok)
	check("each lift cycles, and a fall into its shaft lands on a ledge 40 px under its foot", shaft_ok)

	var plan_ok := true
	var at_ok := true
	for i in lv.plan.size():
		var e: Dictionary = lv.plan[i]
		at_ok = at_ok and float(e.at) < float(e.use) and float(e.at) < float(e.past)
		if i > 0:
			at_ok = at_ok and float(e.at) > float(lv.plan[i - 1].at)
		for a: Dictionary in e.do:
			if a.has("cut"):
				plan_ok = plan_ok and mirrors.has(String(a.cut)) and int(a.to) >= 0 and int(a.to) < 4
			elif a.has("wait"):
				plan_ok = plan_ok and sockets.has(String(a.wait))
		plan_ok = plan_ok and sockets.has(String(e.socket))
	check("the bot's plan names mirrors and sockets that exist, in the order she meets them (%d rooms)" % lv.plan.size(), plan_ok and at_ok)

	# the doc's three marks: the tiers' main lamps, one per tier above the first floor
	var tiers := []
	for s: Dictionary in lv.sockets:
		if int(s.get("tier", 0)) > 0:
			tiers.append(int(s.tier))
	tiers.sort()
	check("three tiers carry a mark (1, 2, 3), each a main lamp", tiers == [1, 2, 3])

	# every foe stands on a floor of its own tier and none of them inside a wall
	var foes_ok := true
	for f: Sim.Foe in g.foes:
		if f.state == "gone":
			continue
		for s: Rect2 in g.solids:
			if f.x > s.position.x and f.x < s.end.x and f.y > s.position.y + 1.0 and f.y - 4.0 < s.end.y and not f.spec.get("fixed", false) and not f.spec.get("flies", false):
				foes_ok = false
	check("no foe is placed inside a wall (%d of them)" % g.foes.size(), foes_ok)


# ---------------------------------------------------------------- cuts and rooms

## Where her sword's tip is when she stands at x facing `face` (as in Sim._cut_turns_mirror).
func tip_at(g: Sim, x: float, face: int) -> Vector2:
	return Vector2(x + face * 36.0, g.stand_y(x) - Sim.TALL * 0.5)


func cut_tests() -> void:
	var g := tower()
	var bad := []
	var cuts := 0
	for e: Dictionary in lv.plan:
		for a: Dictionary in e.do:
			if a.has("cut"):
				cuts += 1
				var m: Dictionary = g.light.mirrors[String(a.cut)]
				var d := tip_at(g, float(a.at), int(a.face)).distance_to(Vector2(m.x, m.y))
				if d > Light.MIRROR_REACH - 4.0:
					bad.append("%s %.0f" % [a.cut, d])
				# and it is the nearest mirror to that tip, so the swing turns this one and no other
				for id: String in g.light.mirrors:
					if id != String(a.cut) and tip_at(g, float(a.at), int(a.face)).distance_to(Vector2(g.light.mirrors[id].x, g.light.mirrors[id].y)) <= d:
						bad.append("%s nearer than %s" % [id, a.cut])
	check("every cut of the plan is made from where the sword's tip is within 24 px of the mirror, and no other is nearer (%d cuts) %s"
		% [cuts, ",".join(bad)], bad.is_empty())

	# the sword turns a mirror one step, so the plan's cuts are counted in swings (the axe turns two)
	var swings := 0
	var most := 0
	for e: Dictionary in lv.plan:
		var room := 0
		for a: Dictionary in e.do:
			if a.has("cut"):
				room += posmod(int(a.to) - int(g.light.mirrors[String(a.cut)].step), 4)
		most = maxi(most, room)
		swings += room
	check("the plan asks %d sword cuts in all, no room more than %d" % [swings, most], most <= 4)

	# the latch rule: a spark holds 360 frames and she needs 180 of them to spare, whatever she walks
	var latched := true
	var why := []
	for e: Dictionary in lv.plan:
		var kind := String(g.light.sockets[String(e.socket)].kind)
		var hold: int = Light.SOCKET_HOLD[kind]
		var last := 0.0
		for a: Dictionary in e.do:
			if a.has("cut"):
				last = float(a.at)
		var walk := absf(float(e.use) - last)
		if absf(walk - float(e.walk)) > 0.5:
			latched = false
			why.append("%s walk %d is not %d" % [e.id, e.walk, walk])
		if hold > 0 and walk / Sim.RUN_SPEED + 180.0 > float(hold):
			latched = false
			why.append("%s: %d px is too far for a %s" % [e.id, walk, kind])
	check("each room's socket stays lit while she walks from her last cut to what it works, with 180 frames to spare %s" % ",".join(why), latched)


## Set mirrors to the plan's steps for the rooms named, directly (a cut is a step, whatever the swing).
func apply(g: Sim, rooms: Array) -> void:
	for e: Dictionary in lv.plan:
		if rooms.has(String(e.id)):
			for a: Dictionary in e.do:
				if a.has("cut"):
					var m: Dictionary = g.light.mirrors[String(a.cut)]
					m.step = int(a.to)
					m.pending = int(a.to)


func room_tests() -> void:
	# with nothing touched, the only sockets that burn are the ones fed by lamps that never go out
	var g := tower()
	run(g, 10)
	var lit := []
	for s: Dictionary in g.light.sockets.values():
		if s.lit:
			lit.append(String(s.id))
	lit.sort()
	check("at the start only the lift's, the conveyor's and the pistons' sockets burn (%s)" % ",".join(lit),
		lit == ["s3a", "s3d", "s_open"])

	# each room: the mirrors as the plan sets them light the room's socket; as they begin, they do not
	for room: String in ["1b", "2a", "2b", "2c", "3a", "3c"]:
		g = tower(100.0)
		run(g, 10)
		var goal := ""
		for e: Dictionary in lv.plan:
			if String(e.id) == room:
				goal = String(e.socket)
		var dark_first := not g.light.is_lit(goal)
		# the rooms that follow another's socket need that one lit too
		apply(g, ["3a"] if room == "3c" else [room])
		run(g, 30)
		if room == "3c":
			# 3c's relay lamp is fed by 3a's slow socket, and the mark needs 3c's mirror turned
			apply(g, ["3a", "3c"])
			run(g, 30)
		check("room %s: dark at first, and with its mirrors set %s burns (%s)" % [room, goal, "yes" if g.light.is_lit(goal) else "no"],
			dark_first and g.light.is_lit(goal))

	# no single wrong turn is enough: of every setting of a room's mirrors only the ones the plan names burn the socket
	var counts := {}
	for e: Dictionary in lv.plan:
		var room := String(e.id)
		if room == "4a" or room == "4c":
			continue          # these two are lit by an eye's beam (eye_tests)
		var mirror_ids := []
		for a: Dictionary in e.do:
			if a.has("cut") and not mirror_ids.has(String(a.cut)):
				mirror_ids.append(String(a.cut))
		var combos := 1
		for i in mirror_ids.size():
			combos *= 4
		var winners := 0
		for c in combos:
			var t := tower()
			var v := c
			for id: String in mirror_ids:
				t.light.mirrors[id].step = v % 4
				t.light.mirrors[id].pending = v % 4
				v = v / 4
			if room == "3c":
				apply(t, ["3a"])     # the relay needs 3a's socket
				t.light.mirrors["m3e"].step = c % 4
				t.light.mirrors["m3e"].pending = c % 4
			run(t, 4)
			if t.light.is_lit(String(e.socket)):
				winners += 1
		counts[room] = "%d/%d" % [winners, combos]
		check("room %s: %s of the ways its %d mirror%s can be set light %s" % [room, counts[room], mirror_ids.size(),
			"" if mirror_ids.size() == 1 else "s", e.socket], winners >= 1 and winners * 4 <= combos + 3)

	# the Cog hall: lit from near, the cog wakes; lit from afar, it sleeps on
	g = tower(1444.0)
	g.iris.facing = 1
	run(g, 12)
	var cog: Sim.Foe = g.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "cog" and f.socket == "s2b")[0]
	apply(g, ["2b"])
	run(g, 60)
	check("the cog hall's cut is made from 196 px away, where the dormant cog does not wake (state %s)" % cog.state, not cog.awake and g.light.is_lit("s2b"))
	g = tower(1500.0)
	g.iris.facing = 1
	run(g, 12)
	cog = g.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "cog" and f.socket == "s2b")[0]
	apply(g, ["2b"])
	run(g, 12)
	check("lit from 140 px away it wakes", cog.awake)

	# the forecourt's lamplighter: a flash as she comes by, a gate that opens, and nothing before then
	g = tower()
	run(g, 5)
	check("the forecourt's first gate is shut and its socket dark until she comes by", not g.light.is_lit("s1a") and g.blocks.size() > 0)
	var seen_flash := false
	for i in 120:
		g.step({"right": true})
		seen_flash = seen_flash or saw(g, "flash")
	check("the lamplighter's lamp flashes as she passes x=100 and the gate has opened by x=%d" % g.iris.x,
		seen_flash and g.light.is_lit("s1a"))
	var gate_open := false
	for m: Dictionary in g.machines.list:
		if m.id == "g1a":
			gate_open = float(m.open) > 0.99
	check("... and the first gate stands open", gate_open)


func moth_hall_tests() -> void:
	var g := tower(3300.0)
	run(g, 4)
	var moths: Array = g.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "moth")
	check("the sun-moths begin on their beam and the far socket is dark from the first frame (%d moths)" % moths.size(),
		moths.size() == 3 and moths[0].state == "feed" and not g.light.is_lit("s4b"))
	run(g, 200)
	var all_feed := moths.all(func(f: Sim.Foe) -> bool: return f.state == "feed")
	check("all three go on feeding where they sit along the beam, the front one stopping it (x=%d, %d, %d)" % [moths[0].x, moths[1].x, moths[2].x],
		all_feed and not g.light.is_lit("s4b")
		and g.light.blockers.filter(func(b: Dictionary) -> bool: return String(b.get("kind", "moth")) == "moth").size() == 3)
	# kill them west to east: the beam creeps on, a moth at a time
	moths.sort_custom(func(a: Sim.Foe, b: Sim.Foe) -> bool: return a.x < b.x)
	moths[0].enter("dead")
	run(g, 3)
	moths[1].enter("dead")
	run(g, 3)
	check("with two of three gone the beam still does not reach it", not g.light.is_lit("s4b"))
	moths[2].enter("dead")
	run(g, 3)
	check("with the third gone the beam lights it", g.light.is_lit("s4b"))
	# a death puts the moths that live back on the beam, at once, and does not light the socket for free
	g = tower(3300.0)
	g.skip_to("lenswalk")
	run(g, 20)
	g.iris.hp = 1
	g._hurt(1, 0.0, Vector2(g.iris.x, g.iris.y - 20.0), "husk")
	var lit_after := false
	for i in Sim.DEAD_FRAMES + 300:
		g.step({})
		lit_after = lit_after or g.light.is_lit("s4b")
	var again: Array = g.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "moth" and f.state == "feed")
	check("struck down there, she comes back and the moths are on their beam again (%d), and the socket was not lit for a moment by it"
		% again.size(), again.size() == 3 and not lit_after)


func eye_tests() -> void:
	# each eye hangs over its room and, standing where the plan says, she is not in its line; the mirror she cut sends its beam home
	for room: String in ["4a", "4c"]:
		var e: Dictionary = {}
		for r: Dictionary in lv.plan:
			if String(r.id) == room:
				e = r
		var cut: Dictionary = e.do[0]
		var g := tower(float(cut.at))
		g.iris.facing = int(cut.face)
		apply(g, [room])
		run(g, 400)
		check("room %s: standing at x=%d with the mirror turned, the eye's beam lights %s and never touches her (taken %d)"
			% [room, cut.at, e.socket, g.taken], g.light.is_lit(String(e.socket)) and g.taken == 0)
	# and with the mirror as it begins the eye's beam goes nowhere
	var g := tower(3338.0)
	g.iris.facing = -1
	run(g, 400)
	check("with the first eye's mirror as it begins her socket stays dark (it throws the beam away up and to the right)", not g.light.is_lit("s4a"))
	# standing right under it, she is in its line: the beam comes straight down on her
	g = tower(3242.0)
	run(g, 300)
	check("an eye fires down at whoever stands under it (taken %d)" % g.taken, g.taken > 0)
	# the eyes hang where the screen shows them (the camera holds 100 px over her feet) and the main lamps too
	var high := []
	var floors := Sim.new("yellow")
	for f: Dictionary in lv.foes:
		if f.kind == "lenseye" and floors.stand_y(float(f.x)) - float(f.y) > 100.0:
			high.append("eye %d" % f.x)
	for s: Dictionary in lv.sockets:
		if floors.stand_y(float(s.x)) - float(s.y) > 100.0 and String(s.id) != "s_open":
			high.append(String(s.id))
	for l: Dictionary in lv.lamps:
		if floors.stand_y(float(l.x)) - float(l.y) > 100.0:
			high.append(String(l.id))
	check("every eye, lamp and socket hangs within 100 px of its floor, where the camera shows it (%s)" % ",".join(high), high.is_empty())


# ---------------------------------------------------------------- the lifts and the floors

func lift_tests() -> void:
	var g := tower(2016.0)
	g.iris.y = g.stand_y(1990.0)         # she is on the Reflectory floor, left of the lift
	g.iris.x = 1990.0
	g.light.sockets["s2m"].done = true
	g.light.sockets["s2m"].lit = true
	var lift: Dictionary = {}
	for m: Dictionary in g.machines.list:
		if m.id == "LB":
			lift = m
	var ys := []
	for i in 1500:
		g.step({})
		if i % 50 == 0:
			ys.append(int(lift.y))
	var top: int = ys.min()
	var low: int = ys.max()
	check("a powered cycling lift goes between its foot (%d) and its top (%d) and back (%s)" % [low, top, str(ys)],
		low == -130 and top == -330)

	# a fall into the shaft: she lands on the ledge, and walks out of it onto the floor
	g = tower()
	g.light.sockets["s2m"].done = true
	g.light.sockets["s2m"].lit = true
	run(g, 200)      # the pad has risen (167 frames) and rests at the top
	g.iris.x = 2016.0
	g.iris.y = -200.0
	g.iris.on_ground = false
	g.iris.vy = 0.0
	run(g, 40)
	var landed := g.iris.y
	var got_out := false
	for i in 120:
		g.step({"left": true, "jump": i % 40 == 0})
		if g.iris.x < 1998.0 and g.iris.on_ground and absf(g.iris.y - -130.0) < 0.5:
			got_out = true
			break
	check("fallen into a lift's shaft with the pad away she lands on its ledge (y=%d) and climbs out onto the floor" % landed,
		absf(landed - -90.0) < 0.5 and got_out)

	# the bot waits at a lift's foot for the pad, and gets on and off it
	g = tower()
	g.skip_to("reflectory")
	g.light.sockets["s2m"].done = true
	g.light.sockets["s2m"].lit = true
	g.iris.x = 1990.0
	g.iris.y = -130.0
	var bot := Bot.new()
	var n := 0
	while g.iris.x < 2060.0 and n < 2000:
		g.step(bot.decide(g))
		n += 1
	run(g, 10)
	check("the bot waits at the foot for the pad, rides it up and walks off onto the Works floor (%d frames, y=%d)" % [n, g.iris.y],
		absf(g.iris.y - -330.0) < 0.5 and g.iris.x > 2040.0)


func beat_tests() -> void:
	var lantern := {"forecourt": 0, "reflectory": 3, "works": 6, "lenswalk": 8, "keeper": 11}
	var marks := {"forecourt": 0, "reflectory": 0, "works": 1, "lenswalk": 2, "keeper": 3}
	for beat: String in lantern:
		var g := tower()
		g.skip_to(beat)
		run(g, 3)
		check("skip_to(%s): at lantern %d on its floor (y=%d), with %d marks burning" % [beat, lantern[beat], g.iris.y, marks[beat]],
			g.lit == int(lantern[beat]) and absf(g.iris.x - (float(lv.lanterns[int(lantern[beat])]) + 14.0)) < 1.0 \
			and absf(g.iris.y - g.stand_y(g.iris.x)) < 0.5 and g.marks_lit() == int(marks[beat]))
	var g := tower()
	g.skip_to("keeper")
	run(g, 60)
	var oc := false
	for m: Dictionary in g.machines.list:
		if m.id == "g_oc":
			oc = float(m.open) > 0.99
	check("skip_to(keeper): the Oculus seal stands open with three marks burning", oc)


func story_tests() -> void:
	# the seal opens at three marks and not before; the tower is over when she walks through
	var g := tower()
	run(g, 5)
	var sealed := true
	for m: Dictionary in g.machines.list:
		if m.id == "g_oc":
			sealed = float(m.open) < 0.01
	check("the Oculus seal is shut while no mark burns", sealed and g.marks_lit() == 0)
	g.light.sockets["s2m"].done = true
	g.light.sockets["s3m"].done = true
	run(g, 5)
	for m: Dictionary in g.machines.list:
		if m.id == "g_oc":
			sealed = float(m.open) < 0.01
	check("... and with two marks", sealed and g.marks_lit() == 2)
	g.light.sockets["s4m"].done = true
	run(g, 40)
	for m: Dictionary in g.machines.list:
		if m.id == "g_oc":
			sealed = float(m.open) < 0.01
	check("... but opens with three", not sealed and g.marks_lit() == 3)
	g.iris.x = float(lv.arena[0]) + 60.0
	g.iris.y = g.stand_y(g.iris.x)
	g.iris.on_ground = true
	run(g, 5)
	check("and with all three burning the deck beyond is hers: the Keeper wakes when she steps on it, and the tower is not over yet",
		g.vigil_on and not g.done)
	g = tower()
	g.iris.x = float(lv.exit) + 2.0
	g.iris.y = g.stand_y(g.iris.x)
	run(g, 5)
	check("without the yellow, standing at the road's end ends nothing", not g.done)


# ---------------------------------------------------------------- the bot

func bot_tests() -> void:
	var g := tower()
	var bot := Bot.new()
	var n := 0
	var deaths := 0
	var rooms := []
	while not g.done and n < 9000:
		g.step(bot.decide(g))
		n += 1
		for e: Dictionary in g.events:
			if e.type == "respawn":
				deaths += 1
			elif e.type == "mark":
				rooms.append("%s@%d" % [e.id, n])
	check("the bot plays the tower from the first lantern to the fallen Keeper (%d frames, %d deaths, %d hits taken; marks %s)"
		% [n, deaths, g.taken, ",".join(rooms)], g.done and g.marks_lit() == 3 and n < 9000 and g.owns("yellow"))

	# the same again, frame for frame
	var h := tower()
	var bot2 := Bot.new()
	var m := 0
	while not h.done and m < 9000:
		h.step(bot2.decide(h))
		m += 1
	check("and again, to the frame (deterministic)", m == n and h.taken == g.taken and absf(h.iris.x - g.iris.x) < 0.001)

	# struck down in the middle of a room, she comes back to its lantern and the bot does the room over
	for where: Array in [["works", 2700.0], ["reflectory", 1500.0], ["lenswalk", 3700.0], ["keeper", 4400.0]]:
		g = tower()
		g.skip_to(String(where[0]))
		bot = Bot.new()
		n = 0
		var struck := false
		while not g.done and n < 9000:
			g.step(bot.decide(g))
			n += 1
			if not struck and g.iris.x > float(where[1]):
				struck = true
				g.iris.hp = 1
				g._hurt(1, 0.0, Vector2(g.iris.x, g.iris.y - 20.0), "husk")
		check("struck down at x=%d (%s) she is put back at its lantern, and the bot finishes the tower all the same (%d frames)"
			% [where[1], where[0], n], struck and g.done and n < 9000)


func mash_tests() -> void:
	var broken := ""
	for n in 6:
		seed(700 + n)
		var g := tower()
		var keys := ["left", "right", "jump", "light", "heavy", "parry", "dodge", "up", "down"]
		for i in 2400:
			var input := {}
			for k: String in keys:
				if randf() < 0.3:
					input[k] = true
			if i % 300 == 0:
				g.skip_to(Sim.YELLOW_BEATS[mini(n, 3)])
			g.step(input)
			var p := g.iris
			if is_nan(p.x) or is_nan(p.y) or p.x < 0.0 or p.x > g.width or p.y > g.ground + 300.0 or p.y < float(lv.top) - 100.0:
				broken = "n=%d frame %d at (%f, %f)" % [n, i, p.x, p.y]
				break
		if broken != "":
			break
	check("six runs of 2,400 frames of mashed keys, hopping between the beats, never lose her or break a number (%s)" % broken, broken == "")
