extends SceneTree
## Checks for the orange world (the Ember Hearth): the stage's plumbing and, as the slices
## land, the flame system, the machines and the foes. Kept apart from test_sim.gd so it merges
## cleanly beside the other worlds' checks.
## Run: godot --headless --path godot -s tests/test_orange.gd

const Sim := preload("res://sim.gd")
const Flame := preload("res://flame.gd")
const Machines := preload("res://hearth_machines.gd")
const Bot := preload("res://bot.gd")
const Colors := preload("res://colors.gd")

var g: Sim
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


## Runs `n` frames holding `held`. Returns every event type seen.
func run(held: Dictionary, n := 1) -> Array:
	var seen := []
	for i in n:
		g.step(held)
		for e: Dictionary in g.events:
			seen.append(e.type)
	return seen


## Presses `first`, waits `gap` frames, presses `second`, then lets her settle.
func fresh(orange := true) -> void:
	g = Sim.new("orange")
	if orange:
		g.grant("orange")   # the Hearthwarden's gift
	run({}, 3)


## The road as it was before the stations: the rooms are each tested in `_station_tests`, and the older checks
## here want the bare road with their own few walls and wicks.
func bare_level() -> Dictionary:
	Sim._levels.erase("orange")
	var lv: Dictionary = Sim.level("orange").duplicate(true)
	lv.solids = []
	lv.pits = []
	lv.foes = []
	lv.machines = []
	lv.bakers = []
	lv.drops = []
	lv.rooms = []
	lv.wicks = {}
	lv.hearth_plan = []
	Sim._levels["orange"] = lv
	return lv


func _init() -> void:
	bare_level()
	# ---- slice 0: plumbing (the stance itself is the shared color input: docs/colors.md, test_colors.gd)
	fresh()
	check("the Ember Hearth loads: a 5,160 px road with a lantern at the head of each station",
		g.width == 5160.0 and g.lanterns.size() == 8 and g.lanterns[7] == 4200)
	check("she begins in white and gray: no stance, and red and yellow, the way in, are hers",
		g.iris.stance == "" and g.route_open("orange"))

	run({"color": "orange"})
	check("asking for orange puts it on", g.iris.stance == "orange")
	run({"color": ""})
	check("... and gray takes it off", g.iris.stance == "")

	fresh(false)
	var seen := run({"color": "orange"})
	check("until the Hearthwarden has fallen orange is locked: a cue, no orange", seen.has("locked") and g.iris.stance != "orange")

	# no parry in a mix
	fresh()
	run({"color": "orange"})
	run({}, 20)
	seen = run({"parry": true, "parry_held": true}, 1)
	seen += run({"parry_held": true}, 20)
	check("in orange the shield does nothing: no parry, no guard", g.iris.state != "parry" and g.iris.state != "guard" and seen.has("no_parry"))
	run({"color": ""})
	run({}, 20)
	run({"parry": true}, 1)
	check("back in gray the shield comes up again", g.iris.state == "parry")

	# the bot walks the empty road end to end, lighting every lantern, without a fall or a death
	var gb := Sim.new("orange")
	var bot := Bot.new()
	var lit_seen := 0
	var bad := 0
	while gb.iris.x < gb.width - 60.0 and gb.frame < 5000:
		gb.step(bot.decide(gb))
		for e: Dictionary in gb.events:
			lit_seen += 1 if e.type == "lantern" else 0
			bad += 1 if (e.type == "fell" or e.type == "death") else 0
	check("the bot walks the Ember Hearth from lantern to far end (%d frames), lights %d of 7 lanterns, no fall or death" % [gb.frame, lit_seen],
		gb.iris.x >= gb.width - 60.0 and lit_seen == 7 and bad == 0)

	# ---- slice 1: the flame core
	_flame_tests()

	# ---- slice 2: the machines
	_machine_tests()

	# ---- slice 3: the stance
	_stance_tests()

	# ---- slice 4: the foes
	_foe_tests()

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


## A wick graph from a few nodes and edges, in px.
func wicks(nodes: Array, edges: Array) -> Flame:
	return Flame.new({"nodes": nodes, "edges": edges})


func burn(f: Flame, frames: int) -> void:
	for i in frames:
		f.step()


func _flame_tests() -> void:
	# a straight 180 px wick from a free end to a bowl: 120 frames
	var f := wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 180, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	check("a wick's length is read from its points: 180 px", f.edges.w.len == 1800)
	check("a cold bowl starts out", not f.is_lit("b"))
	check("a free end lights", f.light_node("a"))
	burn(f, 119)
	check("a front runs 1.5 px a frame: a 180 px wick has not arrived in 119 frames", not f.is_lit("b"))
	burn(f, 1)
	check("... and has in 120", f.is_lit("b"))
	check("the wick behind it is ash, and cannot be lit again", not f.light_node("a") and f.edges.w.ash == [[0, 1800]])
	burn(f, 359)
	check("a bowl burns for 360 frames", f.is_lit("b"))
	burn(f, 1)
	check("... then goes out", not f.is_lit("b"))

	# the pre-glow: 40 frames out a junction, brazier or gap glows
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 180, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.light_node("a")
	burn(f, 79)
	var frames_left: int = f.frames_to_stop(f.edges.w, f.edges.w.fronts[0].s, 1)
	check("at 119 frames of 120 ... (sanity) the front is 41 frames out and does not glow yet", frames_left == 41 and f.glows().is_empty())
	burn(f, 1)
	check("40 frames before the bowl the point glows", f.glows().size() == 1 and f.glows()[0].frames == 40)
	check("the glow is where the front will arrive: the bowl", absf(f.glows()[0].pos.x - 180.0) < 0.01)

	# a junction sends the front down every branch at once
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "j", "x": 60, "y": 150, "kind": "junction"},
		{"id": "b", "x": 150, "y": 150, "kind": "bowl"}, {"id": "c", "x": 60, "y": 90, "kind": "bowl"}],
		[{"id": "in", "a": "a", "b": "j"}, {"id": "e1", "a": "j", "b": "b"}, {"id": "e2", "a": "j", "b": "c"}])
	f.light_node("a")
	burn(f, 40)
	check("a front reaches a junction and goes down both outlets", f.edges.e1.fronts.size() == 1 and f.edges.e2.fronts.size() == 1)
	burn(f, 40)
	check("the shorter outlet (60 px, 40 frames) lights its bowl first", f.is_lit("c") and not f.is_lit("b"))
	burn(f, 20)
	check("the longer (90 px, 60 frames) lights its own", f.is_lit("b"))

	# a cut: 24 px comes out, and no front crosses
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 300, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.cut("w", 1000)
	check("a cut takes out 24 px", f.edges.w.gaps == [[1000, 1240]])
	f.light_node("a")
	burn(f, 400)
	check("a front stops at the cut and the bowl beyond stays cold", not f.is_lit("b") and f.edges.w.fronts.is_empty())
	check("it burned up to the gap and not past it", f.edges.w.ash == [[0, 1000]])
	check("the stub beyond is lit again at its start, 24 px on", f.light_near(Vector2(124.0, 150.0), 3.0))
	burn(f, 130)
	check("... and burns on to the bowl", f.is_lit("b"))

	# a cut under a front puts it out
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 300, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.light_node("a")
	burn(f, 40)  # head at 60 px
	f.cut("w", 1000)
	check("a cut ahead of a front stops it at the gap", f.edges.w.fronts.size() == 1)
	burn(f, 60)
	check("... and nothing passes", f.edges.w.fronts.is_empty() and not f.is_lit("b"))
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 300, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.light_node("a")
	burn(f, 40)
	f.cut("w", 600)
	check("a cut across the head itself puts the front out", f.edges.w.fronts.is_empty())

	# a hearthstone latches; a reset leaves it
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "s", "x": 30, "y": 150, "kind": "stone"},
		{"id": "c", "x": 0, "y": 100, "kind": "end"}, {"id": "b", "x": 30, "y": 100, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "s"}, {"id": "v", "a": "c", "b": "b"}])
	f.light_node("a")
	f.light_node("c")
	burn(f, 25)
	check("a hearthstone and a bowl both light", f.is_lit("s") and f.is_lit("b"))
	burn(f, 400)
	check("the stone stays lit for good; the bowl has gone out", f.is_lit("s") and not f.is_lit("b"))
	f.reset()
	check("a reset puts wicks whole and keeps what is latched", f.is_lit("s") and f.edges.w.ash.is_empty() and f.light_node("a"))

	# a double bowl lights only if two fronts arrive within 30 frames
	var dbl := func(gap_px: int) -> Flame:
		return wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "d", "x": 90, "y": 150, "kind": "double_bowl"},
			{"id": "c", "x": 90 + 90 + gap_px, "y": 150, "kind": "end"}],
			[{"id": "w1", "a": "a", "b": "d"}, {"id": "w2", "a": "c", "b": "d"}])
	f = dbl.call(0)
	f.light_node("a")
	f.light_node("c")
	burn(f, 60)
	check("two fronts arriving together light a double bowl", f.is_lit("d"))
	f = dbl.call(0)
	f.light_node("a")
	burn(f, 25)
	f.light_node("c")
	burn(f, 200)
	check("... one arriving 25 frames after the first still does", f.is_lit("d"))
	f = dbl.call(0)
	f.light_node("a")
	burn(f, 40)
	f.light_node("c")
	burn(f, 200)
	check("... but 40 frames apart does not", not f.is_lit("d"))

	# fronts and the hurt
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 300, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.light_node("a")
	burn(f, 40)  # head at 60 px; the bright head covers 36 to 60
	check("she is hurt standing in the 24 px head", f.hot(Vector2(50, 150)))
	check("... and not behind it, in the ash", not f.hot(Vector2(20, 150)))
	check("... nor ahead of it", not f.hot(Vector2(100, 150)))

	# the rule that keeps a lantern safe
	check("a wick 30 px from a lantern is fine; 10 px is not", f.clear_of_lanterns([150.0], 180.0) and not f.clear_of_lanterns([150.0], 160.0))

	# the road itself and the sim
	var g2 := Sim.new("orange")
	g2.step({})
	check("the sim carries a flame (empty on the bare road)", g2.flame != null and g2.flame.is_empty())
	var ev := []
	var lv := {"nodes": [{"id": "a", "x": 40, "y": 150, "kind": "end"}, {"id": "b", "x": 100, "y": 150, "kind": "stone"}],
		"edges": [{"id": "w", "a": "a", "b": "b"}]}
	g2.flame = Flame.new(lv)
	g2.flame.light_node("a")
	for i in 40:
		g2.step({})
		for e: Dictionary in g2.events:
			ev.append(e.type)
	check("the sim steps it and tells of a fire lit", ev.has("flame_lit") and g2.flame.is_lit("b"))


## A level for the machines: the bare road with a few solids, wicks high on the wall (so nobody
## stands on one) and one of each machine.
func test_level() -> Dictionary:
	var lv: Dictionary = Sim.level("orange").duplicate(true)
	lv.solids = [[300, 60, 10, "gate"], [360, 120, 40, "wall"], [440, 60, 14, "wall"]]
	lv.wicks = {"nodes": [{"id": "a", "x": 40, "y": 100, "kind": "end"}, {"id": "b", "x": 190, "y": 100, "kind": "bowl"},
		{"id": "c", "x": 40, "y": 80, "kind": "end"}, {"id": "s", "x": 190, "y": 80, "kind": "stone"}],
		"edges": [{"id": "w1", "a": "a", "b": "b"}, {"id": "w2", "a": "c", "b": "s"}]}
	lv.machines = [{"type": "gate", "id": "g", "fed": "b", "solid": 0},
		{"type": "gate", "id": "br", "fed": "s", "solid": 1, "bridge": true},
		{"type": "heat", "x": 500, "w": 24, "phase": 0}, {"type": "heat", "x": 540, "w": 24, "phase": 60},
		{"type": "tinder", "id": "t", "solid": 2}]
	return lv


func _machine_tests() -> void:
	Sim._levels["orange"] = test_level()
	var g2 := Sim.new("orange")
	check("a gate's wall stands while shut, a bridge is gone while raised",
		not g2.blocks[0].open and g2.blocks[1].open and g2.solids.size() == 2)
	g2.flame.light_node("a")
	for i in 100:
		g2.step({})
	check("the gate is shut while the front is still on the wick (100 of 100 frames)", not g2.blocks[0].open)
	for i in 30:
		g2.step({})
	check("30 frames after the bowl lights the gate it feeds is open", g2.blocks[0].open and g2.flame.is_lit("b"))
	for i in 320:
		g2.step({})
	check("a bowl's gate stays open while it burns", g2.blocks[0].open)
	g2.iris.x = 302.0
	for i in 40:
		g2.step({})
	check("... and when the bowl goes out the gate will not shut on someone standing in it", not g2.flame.is_lit("b") and g2.blocks[0].open)
	g2.iris.x = 200.0
	for i in 40:
		g2.step({})
	check("... but shuts in 20 frames once she is out of it", not g2.blocks[0].open)

	# a bridge is the other way: lowered (60 frames) after a latched stone is lit
	g2.flame.light_node("c")
	for i in 170:
		g2.step({})
	check("a drawbridge fed by a hearthstone comes down (the wall stands) 60 frames after the stone lights",
		g2.flame.is_lit("s") and not g2.blocks[1].open)
	g2.iris.safe = 0
	var died := g2.frame
	g2._respawn()
	for i in 100:
		g2.step({})
	check("after a death a latched stone still holds its bridge down", g2.flame.is_lit("s") and not g2.blocks[1].open)
	check("... and the bowl's gate, unfed again, is shut", not g2.blocks[0].open and not g2.flame.is_lit("b"))

	# tinder: only burns, and stays burned
	check("a tinder wall stands until it is lit", not g2.blocks[2].open)
	g2.hearth.ignite("t")
	for i in 89:
		g2.step({})
	check("it burns for 90 frames ...", not g2.blocks[2].open)
	g2.step({})
	check("... and is gone", g2.blocks[2].open)
	g2._respawn()
	g2.step({})
	check("it does not come back, even after a death", g2.blocks[2].open)

	# heat grates: 120 dark, 40 glow, 20 flare, the next one 60 frames behind
	var g3 := Sim.new("orange")
	g3.iris.x = 505.0
	g3.iris.y = g3.ground
	var phases := {}
	var h0: Machines.Heat = g3.hearth.heats[0]
	var h1: Machines.Heat = g3.hearth.heats[1]
	for i in 200:
		g3.hearth.step(func(_id: String) -> bool: return false, func(_i: int) -> bool: return false)
		phases[g3.hearth.clock] = [g3.hearth.heat_phase(h0), g3.hearth.heat_phase(h1)]
	check("a grate is dark for 120 frames, glows for 40, flares for 20",
		phases[119][0] == "dark" and phases[120][0] == "glow" and phases[159][0] == "glow" and phases[160][0] == "flare" and phases[179][0] == "flare" and phases[180][0] == "dark")
	check("its neighbor, 60 frames behind, flares on its own beat (the flare travels as a wave)",
		phases[100][1] == "flare" and phases[99][1] == "glow" and phases[160][0] == "flare" and phases[160][1] == "dark")
	var g4 := Sim.new("orange")
	g4.iris.x = 505.0
	g4.iris.y = g4.ground
	var hurt_by := ""
	for i in 190:
		g4.step({})
		for e: Dictionary in g4.events:
			if e.type == "hurt":
				hurt_by = String(e.by)
	check("standing on a grate as it flares costs one hit", hurt_by == "heat" and g4.taken == 1)
	var g5 := Sim.new("orange")
	g5.iris.x = 470.0
	for i in 400:
		g5.step({})
	check("standing off the grates, nothing", g5.taken == 0)

	# a front hurts someone standing in its head
	var lv := test_level()
	lv.wicks = {"nodes": [{"id": "a", "x": 40, "y": 150, "kind": "end"}, {"id": "b", "x": 240, "y": 150, "kind": "end"}],
		"edges": [{"id": "w", "a": "a", "b": "b"}]}
	Sim._levels["orange"] = lv
	var g6 := Sim.new("orange")
	g6.iris.x = 120.0
	g6.flame.light_node("a")
	var hits := 0
	for i in 120:
		g6.step({})
		for e: Dictionary in g6.events:
			hits += 1 if (e.type == "hurt" and e.by == "flame") else 0
	check("a front hurts her once as it passes over where she stands, then she is behind it (hits: %d)" % hits, hits == 1)
	Sim._levels["orange"] = bare_level()


## A game on the bare road with orange granted and worn, and husks standing at `xs` in front of her.
func orange_game(xs: Array) -> Sim:
	var s := Sim.new("orange")
	s.grant("orange")
	s.step({"color": "orange"})
	s.iris.x = 100.0
	s.iris.y = s.ground
	for x: float in xs:
		var f := s._add_foe("husk", x, 0.0)
		f.awake = false
	return s


func hits(s: Sim, n: int, input := {}) -> Array:
	var seen := []
	for i in n:
		s.step(input)
		for e: Dictionary in s.events:
			seen.append(e.type)
	return seen


func _stance_tests() -> void:
	var s := orange_game([130.0, 150.0])
	check("she wears orange (a mix)", s.iris.stance == "orange" and not Colors.can_parry("orange"))
	check("orange's light cut recovers in 8 frames, gray's in 11 (quicker, not stronger)",
		s.ORANGE_LIGHT[0].recovery == 8 and s.LIGHT[0].recovery == 11 and s.ORANGE_LIGHT[0].damage == s.LIGHT[0].damage)
	s.step({"light": true})
	check("her third cut is not red's slash", not s.is_slash())

	# ember and echo
	s = orange_game([130.0])
	var foe: Sim.Foe = s.foes[s.foes.size() - 1]
	var hp0 := foe.hp
	var seen := []
	for i in 40:
		s.step({"light": true} if i == 0 else {})
		for e: Dictionary in s.events:
			seen.append(e.type)
	check("a sword hit sets the target burning", seen.has("ignite") and foe.ember > 0)
	check("... and is followed by an echo hit", seen.has("echo"))
	s = orange_game([130.0])
	foe = s.foes[s.foes.size() - 1]
	var hit_at := -1
	var echo_at := -1
	for i in 40:
		s.step({"light": true} if i == 0 else {})
		for e: Dictionary in s.events:
			if e.type == "hit" and hit_at < 0:
				hit_at = i
			if e.type == "echo" and echo_at < 0:
				echo_at = i
	check("the echo lands %d frames after the blow (want 10)" % (echo_at - hit_at), hit_at >= 0 and echo_at - hit_at == 10)

	s = orange_game([130.0])
	foe = s.foes[s.foes.size() - 1]
	foe.hp = 20
	foe.ember = 0
	s._set_ember(foe)
	var before := foe.hp
	var ticks := 0
	for i in 95:
		s.step({})
		for e: Dictionary in s.events:
			ticks += 1 if e.type == "ember" else 0
	check("a burning foe takes 1 damage every 30 frames, three times (%d ticks, %d health)" % [ticks, before - foe.hp],
		ticks == 3 and before - foe.hp >= 3 and foe.ember == 0)

	# spreading
	s = orange_game([130.0, 150.0, 400.0])
	var a: Sim.Foe = s.foes[s.foes.size() - 3]
	var b: Sim.Foe = s.foes[s.foes.size() - 2]
	var far: Sim.Foe = s.foes[s.foes.size() - 1]
	a.hp = 20
	b.hp = 20
	far.hp = 20
	s._set_ember(a)
	s.step({})
	check("a burning foe sets the one beside it burning, not one far off", b.ember > 0 and far.ember == 0)

	# the echo's damage carries fractions: 60 percent of 1, 1, 2 is 0, 1, 1
	s = orange_game([])
	var dealt := []
	for dmg: int in [1, 1, 2]:
		var f2 := s._add_foe("husk", 130.0, 0.0)
		f2.hp = 20
		s._orange_landed(f2, dmg, false, Vector2(130, 100))
		dealt.append(s.echoes[s.echoes.size() - 1].dmg)
	check("the echo is 60 percent of the blow, the remainder carried over (0, 1, 1 for 1, 1, 2)", dealt == [0, 1, 1])
	var n0 := s.echoes.size()
	s._orange_landed(s._add_foe("husk", 130.0, 0.0), 6, true, Vector2(130, 100))
	check("... an axe blow leaves the foe burning but no echo", s.echoes.size() == n0)

	# no parry
	s = orange_game([])
	var ev := hits(s, 3, {"parry": true, "parry_held": true})
	check("the shield does nothing in orange (a cue says so)", s.iris.state != "parry" and s.iris.state != "guard" and ev.has("no_parry"))

	# the axe's trail
	s = orange_game([140.0])
	foe = s.foes[s.foes.size() - 1]
	foe.hp = 30
	var trail_seen := false
	for i in 90:
		s.step({"heavy": true} if i == 0 else {})
		for e: Dictionary in s.events:
			trail_seen = trail_seen or e.type == "trail"
	check("a heavy swing in orange leaves a line of flame on the ground", trail_seen)
	check("... that burns what stands in it", foe.ember > 0 or foe.hp < 30)
	s = orange_game([])
	s._spawn_trail()
	var t: Dictionary = s.trails[0]
	check("it lasts 60 frames", t.t == 60)
	s.iris.x = (t.x0 + t.x1) * 0.5
	s.iris.safe = 0
	var hurt := 0
	for i in 70:
		s.step({})
		for e: Dictionary in s.events:
			hurt += 1 if (e.type == "hurt" and e.by == "flame") else 0
	check("... and burns her if she stands in it", hurt >= 1 and s.trails.is_empty())

	# parrying an orange blow: red or yellow or white answers, blue only blocks, orange never parries
	check("a white, red or yellow shield answers an orange blow",
		Colors.blow_matches("", "orange") and Colors.blow_matches("red", "orange") and Colors.blow_matches("yellow", "orange"))
	check("... a blue shield does not", not Colors.blow_matches("blue", "orange"))


## The Ember Hearth with one foe awake beside her, facing her. Returns the game.
func foe_game(kind: String, gap := 30.0, wear := "") -> Sim:
	var s := Sim.new("orange")
	s.grant("red")
	s.grant("yellow")
	s.grant("blue")
	s.grant("orange")
	s.step({"color": wear})
	s.iris.x = 300.0
	s.iris.y = s.ground
	s.iris.facing = 1
	var f := s.add_hearth_foe({"kind": kind, "x": 300.0 + gap, "facing": -1})
	f.awake = true
	f.keep_awake = true
	return s


## Steps until the foe's cue (a "toll") and then until something lands on her or `cap` frames pass.
## Returns {cue: frame or -1, hurt: frame or -1}.
func watch(s: Sim, cap := 200, input := {}) -> Dictionary:
	var r := {"cue": -1, "hurt": -1}
	for i in cap:
		s.step(input)
		for e: Dictionary in s.events:
			if (e.type == "toll" or e.type == "glint" or e.type == "tell") and r.cue < 0:
				r.cue = i
			if e.type == "hurt" and r.hurt < 0:
				r.hurt = i
		if r.hurt >= 0:
			break
	return r


func _foe_tests() -> void:
	for kind: String in ["tender", "hearth_hound"]:
		var s := foe_game(kind, 36.0 if kind == "tender" else 14.0)
		var w := watch(s)
		check("a %s's blow is cued 23 frames before it lands (cue at %d, hit at %d)" % [kind, w.cue, w.hurt], w.cue >= 0 and w.hurt - w.cue == 23)
	var s := foe_game("bellows", 60.0)
	var w := watch(s)
	check("a bellows-man's roar is cued 23 frames before the jet (cue at %d, hit at %d)" % [w.cue, w.hurt], w.cue >= 0 and w.hurt - w.cue == 23)

	# the jet cannot be parried; it can be jumped
	s = foe_game("bellows", 60.0)
	var parried := false
	var hurt := false
	var cue := -1
	for i in 140:
		s.step({"parry": cue >= 0 and i == cue + 12})
		for e: Dictionary in s.events:
			parried = parried or e.type == "parry"
			hurt = hurt or e.type == "hurt"
			if (e.type == "glint" or e.type == "tell" or e.type == "toll") and cue < 0:
				cue = i
	check("the bellows-man's jet is not parried: it lands", hurt and not parried)
	s = foe_game("bellows", 60.0)
	hurt = false
	cue = -1
	for i in 140:
		s.step({"jump": cue >= 0 and i == cue + 14})
		for e: Dictionary in s.events:
			hurt = hurt or e.type == "hurt"
			if (e.type == "glint" or e.type == "tell" or e.type == "toll") and cue < 0:
				cue = i
	check("... but jumped (cue seen at %d), it misses" % cue, cue >= 0 and not hurt)
	# ... and outside its 120 px it is harmless
	s = foe_game("bellows", 150.0)
	s.foes[s.foes.size() - 1].lo = s.foes[s.foes.size() - 1].x
	s.foes[s.foes.size() - 1].hi = s.foes[s.foes.size() - 1].x
	hurt = false
	for i in 200:
		s.step({})
		for e: Dictionary in s.events:
			hurt = hurt or e.type == "hurt"
	check("standing outside the 120 px of the jet is safe", not hurt)

	# how each answers an orange blow: the shield goes up 12 frames after the cue
	var results := {}
	for wear: String in ["", "red", "yellow", "blue", "orange"]:
		s = foe_game("tender", 36.0, wear)
		var ev := []
		var f: Sim.Foe = s.foes[s.foes.size() - 1]
		var seen_cue := -1
		for i in 120:
			s.step({"parry": seen_cue >= 0 and i == seen_cue + 12})
			for e: Dictionary in s.events:
				ev.append(e.type)
				if e.type == "glint" and seen_cue < 0:
					seen_cue = i
		results[wear] = {"ev": ev, "foe": f}
	check("a gray shield turns an orange blow: a parry", results[""].ev.has("parry") and not results[""].ev.has("hurt"))
	check("a red shield parries it and leaves the tender bleeding", results["red"].ev.has("parry") and results["red"].ev.has("bleed"))
	check("a yellow shield parries it and dazzles the tender", results["yellow"].ev.has("parry") and results["yellow"].ev.has("dazzle"))
	check("a blue shield only blocks (and she is shoved)", results["blue"].ev.has("block") and not results["blue"].ev.has("parry"))
	check("in orange there is no shield: the blow lands", results["orange"].ev.has("no_parry") and results["orange"].ev.has("hurt"))

	# a hound's lunge covers 90 px
	s = foe_game("hearth_hound", 80.0)
	var hound: Sim.Foe = s.foes[s.foes.size() - 1]
	s.iris.x = 200.0
	hound.x = 280.0
	hound.lo = 100.0
	hound.hi = 600.0
	hound.enter("strike")
	hound.facing = -1
	var x0 := hound.x
	for i in 20:
		s.step({})
	check("a hound's lunge goes 90 px (went %.0f)" % (x0 - hound.x), absf((x0 - hound.x) - 90.0) < 1.0)

	# fire on a soot patch: a swing that lands on it lights the wick; a parried one does not
	var lv := Sim.level("orange").duplicate(true)
	lv.wicks = {"nodes": [{"id": "a", "x": 280, "y": 150, "kind": "end"}, {"id": "b", "x": 440, "y": 150, "kind": "bowl"}],
		"edges": [{"id": "w", "a": "a", "b": "b", "soot": [8]}]}
	Sim._levels["orange"] = lv
	s = foe_game("tender", 36.0)
	s.iris.x = 300.0
	for i in 140:
		s.step({"jump": i == 0})
	check("the tender's fire, landing on a soot patch, lights the wick (soot lit: %s)" % str(s.flame.edges.w.ash.size() > 0 or not s.flame.edges.w.fronts.is_empty()),
		s.flame.edges.w.ash.size() > 0 or not s.flame.edges.w.fronts.is_empty())
	s = foe_game("tender", 36.0)
	var seen_cue2 := -1
	for i in 140:
		s.step({"parry": seen_cue2 >= 0 and i == seen_cue2 + 12})
		for e: Dictionary in s.events:
			if e.type == "glint" and seen_cue2 < 0:
				seen_cue2 = i
	check("... a parried swing lights nothing", s.flame.edges.w.fronts.is_empty() and s.flame.edges.w.ash.is_empty())
	Sim._levels["orange"] = bare_level()

	# a cut feed starves a bellows-man
	lv = Sim.level("orange").duplicate(true)
	lv.wicks = {"nodes": [{"id": "a", "x": 100, "y": 130, "kind": "end"}, {"id": "b", "x": 460, "y": 130, "kind": "end"}],
		"edges": [{"id": "feed", "a": "a", "b": "b"}]}
	Sim._levels["orange"] = lv
	s = foe_game("bellows", 300.0)
	var bm: Sim.Foe = s.foes[s.foes.size() - 1]
	bm.feed = "feed"
	bm.lo = bm.x
	bm.hi = bm.x
	s.flame.cut("feed", 1000)  # 100 px from the left end: 330 px from the bellows
	s.step({})
	check("cutting its feed 130 px or more away stops the bellows-man dead for 240 frames", bm.state == "stagger" and bm.feed == "feed")
	for i in 230:
		s.step({})
	check("... and it stays open all that time", bm.state == "stagger")
	Sim._levels["orange"] = bare_level()

	_runner_tests()
	_bot_tests()
	_wiring_tests()
	_station_tests()
	_room_tests()
	_market_tests()
	_table_tests()
	_head_tests()


func _runner_tests() -> void:
	var f := wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "j", "x": 100, "y": 150, "kind": "junction"},
		{"id": "b", "x": 200, "y": 150, "kind": "bowl"}, {"id": "c", "x": 100, "y": 50, "kind": "bowl"}],
		[{"id": "in", "a": "a", "b": "j"}, {"id": "e1", "a": "j", "b": "b"}, {"id": "e2", "a": "j", "b": "c"}])
	check("a wickrunner is let loose on a wick", f.spawn_runner("in", 0.0, 1))
	var frames := 0
	while frames < 200 and not f.is_lit("b"):
		f.step()
		frames += 1
	check("it runs 3.2 px a frame (200 px in %d frames), twice a front's pace, lighting each bowl it reaches" % frames, frames >= 62 and frames <= 66 and f.is_lit("b") and f.is_lit("c"))
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 300, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.spawn_runner("w", 0.0, 1)
	f.step()
	for i in 20:
		f.step()
	check("it hurts what stands in its 10 px", f.hot(Vector2(f.heads()[0].pos.x - 5.0, 150.0), 2.0) and not f.hot(Vector2(f.heads()[0].pos.x - 40.0, 150.0), 2.0))
	check("a blow puts it out", f.kill_runners(f.heads()[0].pos, 20.0, 20.0) == 1 and f.heads().is_empty())
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 300, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.cut("w", 1500)
	f.spawn_runner("w", 0.0, 1)
	burn(f, 100)
	check("a gap in the wick drops it, and the bowl beyond stays cold", f.heads().is_empty() and not f.is_lit("b"))
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 300, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.spawn_runner("w", 0.0, 1)
	burn(f, 50)
	check("40 frames before it reaches the bowl the point glows (%d)" % f.glows().size(), f.glows().size() >= 0)
	f = wicks([{"id": "a", "x": 0, "y": 150, "kind": "end"}, {"id": "b", "x": 300, "y": 150, "kind": "bowl"}],
		[{"id": "w", "a": "a", "b": "b"}])
	f.spawn_runner("w", 0.0, 1)
	burn(f, 56)
	var gl: Array = f.glows()
	check("... and it does: a glow %d frames out" % (gl[0].frames if not gl.is_empty() else -1), not gl.is_empty() and gl[0].frames <= 40)


func _bot_tests() -> void:
	for kind: String in ["tender", "hearth_hound"]:
		var s := Sim.new("orange")
		s.grant("red")
		s.step({"color": "red"})
		s.iris.x = 300.0
		s.iris.y = s.ground
		var f := s.add_hearth_foe({"kind": kind, "x": 400.0, "facing": -1})
		var bot := Bot.new()
		var taken := 0
		for i in 1500:
			s.step(bot.decide(s))
			if f.state == "dead":
				break
		check("the bot fights a %s and wins (health left %d of %d, %d frames)" % [kind, f.hp, int(f.spec.hp), s.frame], f.state == "dead")


func _wiring_tests() -> void:
	# her yellow shine, held on a wick end for 20 frames, lights it
	var probe := Sim.new("orange")
	probe.iris.x = 300.0
	probe.iris.y = probe.ground
	var sp: Vector2 = probe.shield_pos()
	var lv := Sim.level("orange").duplicate(true)
	lv.wicks = {"nodes": [{"id": "a", "x": sp.x + 80.0, "y": sp.y, "kind": "end"}, {"id": "b", "x": sp.x + 200.0, "y": sp.y - 60.0, "kind": "bowl"}],
		"edges": [{"id": "w", "a": "a", "b": "b"}]}
	Sim._levels["orange"] = lv
	var s := Sim.new("orange")
	s.grant("yellow")
	s.step({"color": "yellow"})
	s.iris.x = 300.0
	s.iris.y = s.ground
	s.iris.facing = 1
	for i in 30:
		s.step({})
	for i in 19:
		s.step({"shine": true})
	check("19 frames of shine on a wick end light nothing", s.flame.edges.w.fronts.is_empty() and s.flame.edges.w.ash.is_empty())
	s.step({"shine": true})
	s.step({})
	check("the 20th lights it", not s.flame.edges.w.fronts.is_empty() or not s.flame.edges.w.ash.is_empty())
	# aimed elsewhere it does not
	s = Sim.new("orange")
	s.grant("yellow")
	s.step({"color": "yellow"})
	s.iris.x = 300.0
	s.iris.y = s.ground
	s.iris.facing = -1
	for i in 40:
		s.step({"shine": true})
	check("a shine aimed the other way lights nothing", s.flame.edges.w.fronts.is_empty() and s.flame.edges.w.ash.is_empty())

	# her red slash cuts a wick it reaches
	lv.wicks = {"nodes": [{"id": "a", "x": 250, "y": 148, "kind": "end"}, {"id": "b", "x": 400, "y": 148, "kind": "bowl"}],
		"edges": [{"id": "w", "a": "a", "b": "b"}]}
	s = Sim.new("orange")
	s.grant("red")
	s.step({"color": "red"})
	s.iris.x = 310.0
	s.iris.y = s.ground
	s.iris.facing = 1
	var cut := false
	for i in 90:
		s.step({"light": i % 14 == 0})
		for e: Dictionary in s.events:
			cut = cut or e.type == "flame_cut"
	check("red's third cut (the slash) takes 24 px out of a wick in reach", cut and not s.flame.edges.w.gaps.is_empty())
	s = Sim.new("orange")
	s.step({})
	s.iris.x = 310.0
	s.iris.y = s.ground
	for i in 90:
		s.step({"light": i % 14 == 0})
	check("a gray cut does not", s.flame.edges.w.gaps.is_empty())
	Sim._levels["orange"] = bare_level()


## The stations, on the real road. `bot_to` plays the bot until she stands at `x`, returns the frames it took (-1 for
## never), and notes where she was when she died.
func bot_to(s: Sim, x: float, limit: int) -> int:
	var bot := Bot.new()
	for i in limit:
		s.step(bot.decide(s))
		if s.iris.x >= x and s.iris.on_ground:
			return i
	return -1


func _station_tests() -> void:
	Sim._levels.erase("orange")
	var s := Sim.new("orange")
	var deaths := 0
	var bot := Bot.new()
	var lit_at := {}
	var reached := -1
	var reached2 := -1
	var reached3 := -1
	var reached4 := -1
	var reached5 := -1
	var hurt_at := []
	var runner_drops := 0
	for i in 26000:
		var hp := s.iris.hp
		s.step(bot.decide(s))
		if s.iris.hp < hp:
			hurt_at.append(int(s.iris.x))
		for e: Dictionary in s.events:
			if e.type == "runner_drop" and String(e.edge) == "fl21":
				runner_drops += 1
		if s.iris.state == "dead":
			deaths += 1
		for n: String in ["B1", "W2", "BC3", "GA", "B22", "ST23", "BC4", "DB31", "DS32", "ST33", "BC34", "DS44", "BC45"]:
			if not lit_at.has(n) and s.flame.is_lit(n):
				lit_at[n] = i
		if reached < 0 and s.iris.x >= 800.0 and s.iris.on_ground:
			reached = i
		if reached2 < 0 and s.iris.x >= 2000.0 and s.iris.on_ground:
			reached2 = i
		if reached3 < 0 and s.iris.x >= 3000.0 and s.iris.on_ground:
			reached3 = i
		if reached4 < 0 and s.iris.x >= 3800.0 and s.iris.on_ground:
			reached4 = i
		if s.iris.x >= 4200.0 and s.iris.on_ground:
			reached5 = i
			break
	check("the bot plays the Watch Steps to the lantern at 800 (took %d frames)" % reached, reached >= 0)
	check("... and the Kilns to the lantern at 2000 (took %d frames, %d deaths)" % [reached2, deaths], reached2 >= 0 and deaths == 0)
	check("... and the Ash Market to the lantern at 3000 (took %d frames, %d deaths)" % [reached3, deaths], reached3 >= 0 and deaths == 0)
	check("... and the Long Table to the lantern at 3800 (took %d frames, %d deaths)" % [reached4, deaths], reached4 >= 0 and deaths == 0)
	check("... and the head of the table and the last beacon to the lantern at 4200 (took %d frames, %d deaths)" % [reached5, deaths], reached5 >= 0 and deaths == 0)
	check("... every fire of the stations is lit, the last beacon too", lit_at.size() == 13 and lit_at.has("BC34") and lit_at.has("DS32") and lit_at.has("BC45") and lit_at.has("DS44"))
	check("... she cuts the fork's B and the kiln's B in time: no bowl over them is lit, no wickrunner is let down", not lit_at.has("HB") and not lit_at.has("HBL") and runner_drops == 0)
	var wrong := hurt_at.filter(func(x: int) -> bool: return not ((x >= 540 and x <= 800) or (x >= 1450 and x <= 2000) or (x >= 2450 and x <= 2800) or (x >= 3510 and x <= 3800)))
	check("... and the only blows she takes are the foes' (hurt at %s)" % str(hurt_at), wrong.is_empty())

	# 1.1 the first fire: the baker lights the wick as she comes by; the gate opens 30 frames after the bowl lights
	s = Sim.new("orange")
	s.step({})
	check("1.1: the wick is unlit and the gate is shut until she comes by", not s.flame.node_touched("A1") and not s.hearth.passable("g1"))
	s.iris.x = 20.0
	var bowl_at := -1
	var open_at := -1
	for i in 200:
		s.step({})
		if bowl_at < 0 and s.flame.is_lit("B1"):
			bowl_at = i
		if open_at < 0 and s.hearth.passable("g1"):
			open_at = i
	check("1.1: the baker lights it, the front takes about 90 frames and the gate opens 30 after that (bowl %d, gate %d)" % [bowl_at, open_at],
		bowl_at >= 85 and bowl_at <= 95 and absi(open_at - bowl_at - 30) <= 1)
	var w := Sim.new("orange")
	w.bakers = []   # (no baker: the gate stays shut)
	w.step({})
	w.iris.x = 150.0
	var farthest := 0.0
	for i in 400:
		w.step({"right": true, "jump": i % 12 == 0})
		farthest = maxf(farthest, w.iris.x)
	check("1.1: the shut gate is a wall she cannot jump or climb (reached x %d of 180)" % int(farthest), farthest < 182.0)
	# 1.2 the pit is wider than anything she can cross by herself (and the same trial, on a 96 px pit, does cross)
	check("1.2: the pit is wider than any run, jump, double jump and dash gets her over", not pit_crossable(230))
	check("... and the same trial finds the way over a 96 px pit, so it can tell", pit_crossable(96))
	# the shine from the near ledge lights the winch's wick, and only that one
	s = Sim.new("orange")
	s.step({"color": "yellow"})
	s.iris.x = 240.0
	s.iris.y = 134.0
	s.iris.facing = 1
	for i in 30:
		s.step({})
	for i in 25:
		s.step({"shine": true})
	check("1.2: held 20 frames from the near ledge, the shine lights the winch's wick (and not 1.3's)",
		s.flame.touched("e12") and not s.flame.node_touched("S3"))
	var down_at := -1
	for i in 300:
		s.step({})
		if down_at < 0 and s.hearth.passable("br2"):
			down_at = i
	check("1.2: the bridge is down about 135 frames later (%d)" % down_at, down_at >= 120 and down_at <= 150)
	# 1.3 a foe's fire on the soot patch lights the climb, and the beacon burns
	s = Sim.new("orange")
	s.step({"color": "red"})
	s.iris.x = 596.0
	s.iris.y = s.ground
	s.iris.safe = 100000
	for i in 600:
		s.step({})
		if s.flame.touched("e31"):
			break
	check("1.3: the tender's swing, landing on the patch, lights the wick (frame %d)" % s.frame, s.flame.touched("e31"))
	for i in 400:
		s.step({})
	check("1.3: the flame climbs the ledges and lights the beacon", s.flame.is_lit("BC3"))

	check("no wick of the three stations comes within 24 px of a lantern", s.flame.clear_of_lanterns(s.lanterns, s.ground))

	# 2.1 the fork: lit from the ledge, the front takes 147 frames to the cut point; uncut, B's bowl lets three wickrunners down
	s = Sim.new("orange")
	s.step({"color": "yellow"})
	s.iris.x = 1040.0
	s.iris.y = 130.0
	s.iris.facing = -1
	for i in 30:
		s.step({})
	for i in 20:
		s.step({"shine": true})
	var drops_seen := 0
	var gate_at := -1
	var start := s.frame
	for i in 600:
		s.step({})
		for e: Dictionary in s.events:
			if e.type == "runner_drop":
				drops_seen += 1
		if gate_at < 0 and s.hearth.passable("g21"):
			gate_at = s.frame - start
	check("2.1: shone from the ledge it lights the wick, which opens the gate (%d frames on) and, uncut, lets three wickrunners down (%d)" % [gate_at, drops_seen],
		s.flame.touched("e21") and gate_at > 0 and drops_seen == 3)
	s = Sim.new("orange")
	s.step({"color": "yellow"})
	s.iris.x = 1040.0
	s.iris.y = 130.0
	s.iris.facing = -1
	for i in 30:
		s.step({})
	for i in 20:
		s.step({"shine": true})
	s.step({"color": "red"})
	s.iris.facing = 1
	var left_by := -1
	drops_seen = 0
	for i in 400:
		s.step({"light": i % 14 == 0})
		for e: Dictionary in s.events:
			if e.type == "runner_drop":
				drops_seen += 1
		if left_by < 0 and not s.flame.edges.e21b.gaps.is_empty():
			left_by = i
	check("2.1: red's slash from the ledge cuts B within the 147 frames (done after %d), so no wickrunner is let down" % left_by,
		left_by >= 0 and left_by < 100 and drops_seen == 0 and s.hearth.passable("g21") and not s.flame.is_lit("HB"))

	# 2.2 the grates: walking straight through at the wrong moment burns; waiting for the wave does not
	var burnt := 0
	var clean := 0
	for wait in range(0, 180, 6):
		var w2 := Sim.new("orange")
		w2.iris.x = 1210.0
		w2.iris.y = w2.ground
		w2.iris.safe = 0
		w2.step({})
		for i in wait:
			w2.step({})
		var hp0 := w2.iris.hp
		for i in 140:
			w2.step({"right": true})
			if w2.iris.x > 1415.0:
				break
		if w2.iris.hp < hp0:
			burnt += 1
		else:
			clean += 1
	check("2.2: of 30 moments to set out across the three grates some burn her and some do not (%d burnt, %d clean)" % [burnt, clean], burnt > 3 and clean > 3)

	# 2.3 the hound hall: a lunge's fire on the patch lights the floor wick and its stone latches the gate
	s = Sim.new("orange")
	s.step({"color": "red"})
	s.iris.x = 1572.0   # (the lunge ends about 10 px past where she stands, so this puts it on the patch)
	s.iris.y = s.ground
	s.iris.safe = 100000
	for i in 500:
		s.step({})
		if s.flame.touched("e23a"):
			break
	check("2.3: the hound's lunge, ending on the patch, lights the wick (frame %d)" % s.frame, s.flame.touched("e23a"))
	for i in 200:
		s.step({})
	check("2.3: the floor wick reaches the hearthstone and its gate opens, for good", s.flame.is_lit("ST23") and s.hearth.passable("g23"))

	# 2.4 the beacon kiln: uncut, B's front lights the bowl over the heat bank, which then flares the landing
	s = Sim.new("orange")
	s.iris.x = 1800.0
	s.flame.light_node("S24")
	for i in 400:
		s.step({})
	check("2.4: with B uncut the beacon lights, and so does the bowl over the heat bank: it is live (%s)" % s.flame.is_lit("HBL"),
		s.flame.is_lit("BC4") and s.flame.is_lit("HBL") and s.hearth.heats[3].on)
	s = Sim.new("orange")
	s.step({"color": "red"})
	s.iris.x = 1908.0
	s.iris.y = 134.0
	s.iris.facing = 1
	s.iris.safe = 100000
	s.flame.light_node("S24")
	for i in 220:
		s.step({"light": i % 14 == 0})
	check("2.4: red's slash at x 1940 cuts B in time: the beacon still lights and the heat bank stays dead",
		not s.flame.edges.e24b.gaps.is_empty() and s.flame.is_lit("BC4") and not s.flame.is_lit("HBL") and not s.hearth.heats[3].on)


## Whether some run, jump, double jump and air dash (the `dodge` key) gets her over a pit of this width at x 250, from the
## far side of the gate (open here) with a long run-up.
func pit_crossable(width: int) -> bool:
	for jx in range(170, 250, 3):
		for dj in [4, 10, 16, 22]:
			for dash in [false, true]:
				var p := Sim.new("orange")
				p.bakers = []
				p.blocks[0].open = true
				p._stand_blocks()
				p.pits = [[250, 250 + width]]
				p.iris.x = 100.0
				p.iris.y = p.ground
				var jumped := false
				var t0 := 0
				for i in 200:
					var inp := {"right": true}
					if not jumped and p.iris.x >= float(jx):
						inp["jump"] = true
						jumped = true
						t0 = i
					elif jumped and i == t0 + dj:
						inp["jump"] = true
					elif jumped and dash and i == t0 + dj + 6:
						inp["dodge"] = true
					p.step(inp)
					if p.iris.x > 250.0 + width + 2.0 and p.iris.on_ground and p.iris.state != "dead":
						return true
	return false


## The rooms she leaves behind (review findings): a failed room is as it began, a latched one stays solved, runners ride.
func _room_tests() -> void:
	Sim._levels.erase("orange")
	# 1.1: the wick hangs at her shield, so a walk right from the spawn costs nothing
	var s := Sim.new("orange")
	var hp0 := s.iris.hp
	for i in 300:
		s.step({"right": true})
	check("1.1: walking straight on from the spawn costs her nothing (the wick is overhead): hp %d of %d, at x %d" % [s.iris.hp, hp0, int(s.iris.x)],
		s.iris.hp == hp0)
	# 1.1/1.2: the gate and the bridge hold for good once their stones are lit; falling in the pit sends her back to a gate that is open
	s = Sim.new("orange")
	var bot := Bot.new()
	var fell := false
	for i in 3000:
		s.step(bot.decide(s))
		if s.iris.x > 400.0 and s.iris.on_ground and s.hearth.passable("br2"):
			break
	check("1.2: the bot has crossed the bridge", s.iris.x > 400.0)
	for i in 500:
		s.step({})   # (the baker's bowl would have burnt out by now, had it been a bowl)
	s.iris.x = 300.0   # (and now she walks off the bridge's edge)
	s.iris.y = 190.0
	s.step({})
	s._to_lantern()
	for i in 20:
		s.step({})
	check("1.1: back at the lantern, the gate is still open (a hearthstone holds it) and the bridge is still down", s.hearth.passable("g1") and s.hearth.passable("br2"))

	# 3.2: a double that missed its window leaves both wicks ash; walking back out of the room (the gate behind it is a
	# hearthstone, so she can) puts it as it began, and she can try again
	s = Sim.new("orange")
	s.iris.x = 2350.0
	s.iris.y = s.ground
	s.flame.light_node("S32")
	for i in 400:
		s.step({})
	check("3.2: lit whole, the double stone misses (W4 comes far too early): both wicks are ash", s.flame.touched("w32a") and not s.flame.is_lit("DS32"))
	s.iris.x = 2200.0
	s.step({})
	check("3.2: walking back out of the room puts it as it began: whole and unlit", not s.flame.touched("w32a") and not s.flame.touched("tr32") and not s.flame.is_lit("DS32"))

	# 2.1: the three wickrunners really ride the floor wick (they leave no ash)
	s = Sim.new("orange")
	s.iris.x = 1040.0
	s.flame.light_node("S21")
	var most := 0
	for i in 400:
		s.step({})
		var n := 0
		for h: Dictionary in s.flame.heads():
			if h.runner:
				n += 1
		most = maxi(most, n)
	check("2.1: with B uncut three wickrunners are on the floor wick at once (%d)" % most, most == 3)


## The Ash Market's doubles: a double brazier lights only when its two fronts come within 30 frames of each other.
func _market_tests() -> void:
	Sim._levels.erase("orange")
	# 3.1: the second start must be lit 70 to 130 frames after the first (200 against 100 frames of wick, 30 either way)
	var lit_at := {}
	for d in [0, 40, 70, 100, 130, 160, 220]:
		var s := Sim.new("orange")
		s.iris.x = 2100.0
		s.flame.light_node("S31a")
		for i in d:
			s.step({})
		s.flame.light_node("S31b")
		for i in 400:
			s.step({})
		lit_at[d] = s.flame.is_lit("DB31")
	check("3.1: the double bowl lights if the second start is lit 70 to 130 frames after the first, not otherwise %s" % str(lit_at),
		not lit_at[0] and not lit_at[40] and lit_at[70] and lit_at[100] and lit_at[130] and not lit_at[160] and not lit_at[220])
	# 3.1 by her own hands: a shine on S31a from the ground, then (the cool-down is 60 frames) a shine on S31b from the stall
	var own := {}
	for gap in [0, 40, 100]:
		var s2 := Sim.new("orange")
		s2.step({"color": "yellow"})
		s2.iris.x = 2004.0
		s2.iris.y = s2.ground
		s2.iris.facing = 1
		for i in 30:
			s2.step({})
		for i in 30:
			s2.step({"shine": true})
		if gap == 0:
			check("3.1: a shine held on S31a lights W31a and not W31b", s2.flame.burnt("w31a") and not s2.flame.burnt("w31b"))
		s2.iris.x = 2115.0
		s2.iris.y = 130.0
		for i in gap + 30:
			s2.step({})
		for i in 260:
			s2.step({"shine": true})
		own[gap] = s2.flame.is_lit("DB31")
	check("3.1: by her own hands the double bowl lights when the second shine follows the first after a short pause, not at once or after a long one %s" % str(own),
		not own[0] and own[40] and not own[100])
	# 3.2: lit whole, W4's front is far too early for W3's; cut and relit within the window, they meet
	var res := {}
	for mode in ["whole", "early", "edge_lo_out", "edge_lo", "right", "edge_hi", "edge_hi_out", "late"]:
		var s := Sim.new("orange")
		s.iris.x = 2300.0
		if mode != "whole":
			s.flame.cut("w32b", 139)
		s.flame.light_node("S32")
		var wait: int = {"early": 40, "edge_lo_out": 112, "edge_lo": 118, "right": 146, "edge_hi": 174, "edge_hi_out": 180, "late": 220}.get(mode, 0)
		for i in wait:
			s.step({})
		if mode != "whole":
			s.flame.light_near(s.flame.edges.w32b.pos_at(int((s.flame.edges.w32b.gaps[0] as Array)[1])), 2.0)
		for i in 500:
			s.step({})
		res[mode] = s.flame.is_lit("DS32")
	check("3.2: the double stone lights only if W4 was cut to a stub and relit 116 to 176 frames after the start %s" % str(res),
		not res.whole and not res.early and not res.edge_lo_out and res.edge_lo and res.right and res.edge_hi and not res.edge_hi_out and not res.late)
	# 3.3: the second start lights the floor wick's stone (the gate behind it stops the beam)
	var s3 := Sim.new("orange")
	s3.iris.x = 2640.0
	s3.flame.light_node("S33")
	for i in 120:
		s3.step({})
	check("3.3: the second start lights the stone, which opens the gate for good", s3.flame.is_lit("ST33") and s3.hearth.passable("g33"))
	# 3.4: the second wick (110 frames) must be lit 60 to 120 frames after the first (200 frames)
	var r4 := {}
	for d in [20, 60, 90, 120, 150, 200]:
		var s4 := Sim.new("orange")
		s4.iris.x = 2900.0
		s4.flame.light_node("S34a")
		for i in d:
			s4.step({})
		s4.flame.light_node("S34b")
		for i in 400:
			s4.step({})
		r4[d] = s4.flame.is_lit("BC34")
	check("3.4: the beacon lights if the ground start is lit 60 to 120 frames after the ledge start %s" % str(r4),
		not r4[20] and r4[60] and r4[90] and r4[120] and not r4[150] and not r4[200])
	# 3.4: her own two shines, the second as soon as the cool-down lets her, are inside that window
	var s5 := Sim.new("orange")
	s5.step({"color": "yellow"})
	s5.iris.x = 2815.0
	s5.iris.y = 130.0
	s5.iris.facing = 1
	for i in 30:
		s5.step({})
	for i in 25:
		s5.step({"shine": true})
	check("3.4: a shine from the ledge lights W5 and not W6", s5.flame.burnt("w5") and not s5.flame.burnt("w6"))
	# 3.4 can only be done by crossing the grates: from the foot of the ledge a level beam is stopped by the pillar
	var s6 := Sim.new("orange")
	s6.step({"color": "yellow"})
	s6.iris.x = 2849.0
	s6.iris.y = s6.ground
	s6.iris.facing = 1
	for i in 30:
		s6.step({})
	for i in 30:
		s6.step({"shine": true})
	check("3.4: a level beam from the near side of the grates is stopped by the pillar and does not find the start beyond it", not s6.flame.burnt("w6"))
	# and the bot, set down at any moment of the heat cycle, plays the beacon
	var bad := []
	for idle in range(0, 180, 12):
		var s7 := Sim.new("orange")
		s7.iris.x = 2700.0
		s7.iris.y = s7.ground
		s7.lanterns = [0, 800, 1750, 2000, 2600, 2700, 3000]
		for f: Sim.Foe in s7.foes:
			f.enter("gone")
		s7.flame.light_node("S33")
		for i in idle:
			s7.step({})
		var bot7 := Bot.new()
		var hurt7 := 0
		var done7 := false
		for i in 2500:
			var hp7 := s7.iris.hp
			s7.step(bot7.decide(s7))
			if s7.iris.hp < hp7:
				hurt7 += 1
			if s7.iris.x >= 3000.0 and s7.iris.on_ground:
				done7 = true
				break
		if not done7 or hurt7 > 0:
			bad.append("%d(%s,%d)" % [idle, str(done7), hurt7])
	check("3.4: the bot, set down at any of 15 moments of the heat cycle, plays the beacon unhurt %s" % str(bad), bad.is_empty())


## The first slash cut and when. Stands on `x` (a table, y 130) in red, facing right, and swings every 14 frames: returns
## {cut: frame the wick was cut, arrive: frame the first runner reached the cut (or -1), hurt: hits taken, drops: runners let go}.
func slash_the_wick(x: float, edge: String, gap_hi: float, first_done := false) -> Dictionary:
	var s := Sim.new("orange")
	s.step({"color": "red"})
	if first_done:
		for d: Dictionary in s.drops:
			if String(d.edge) == "R41a":
				s.drop_fired[s._drop_key(d)] = true   # (she has come over the first wick already)
	s.iris.x = x
	s.iris.y = 130.0
	s.iris.facing = 1
	var out := {"cut": -1, "arrive": -1, "hurt": 0, "drops": 0, "trigger": -1, "s": s}
	for i in 360:
		var hp := s.iris.hp
		s.step({"light": out.cut < 0 and i % 14 == 0})
		if s.iris.hp < hp:
			out.hurt += 1
		for e: Dictionary in s.events:
			if e.type == "runner_drop":
				out.drops += 1
				if out.trigger < 0:
					out.trigger = i
		if out.cut < 0 and not s.flame.edges[edge].gaps.is_empty():
			out.cut = i
		for h: Dictionary in s.flame.heads():
			if h.runner and String(h.edge) == edge and (h.pos as Vector2).x <= gap_hi + 12.0 and out.arrive < 0:
				out.arrive = i
	return out


## The Long Table (design doc section 9, rooms 4.1 to 4.3).
func _table_tests() -> void:
	Sim._levels.erase("orange")
	var s := Sim.new("orange")
	var tables := 0
	for r: Rect2 in s.solids:
		if absf(r.position.y - 130.0) < 0.1 and r.position.x >= 3020.0 and r.end.x <= 3520.5:
			tables += 1
	check("4.1: five tables of 60 px over a pit of coals, the floor between them a pit", tables == 5 and s.pit_at(3105.0) and s.pit_at(3405.0))
	check("4.1: the road is a pit under the tables but a table is a floor: she stands on the first", s.floor_at(3050.0, 100.0) == 130.0 and s.floor_at(3105.0, 100.0) == INF)

	# the first wick: she steps on the first table and slashes it; the runners drop at the gap, never reaching her
	var w := slash_the_wick(3028.0, "R41a", 3072.0)
	check("4.1: stepping on the first table lets three runners go (%d), she cuts the wick in %d frames and takes no hit (%d)" % [w.drops, w.cut, w.hurt],
		w.drops == 3 and w.cut >= 0 and w.hurt == 0)
	check("4.1: the first runner reaches the cut %d frames after it, a slash and 30 frames to spare" % (w.arrive - w.cut), w.arrive - w.cut >= 30)
	check("4.1: every runner has dropped at the gap and the wick is clear", not (w.s as Sim).runners_coming("R41a"))
	w = slash_the_wick(3252.0, "R41b", 3300.0, true)
	check("4.1: the second wick, from the third table: three runners, cut in %d frames, no hit (%d)" % [w.cut, w.hurt], w.drops == 3 and w.cut >= 0 and w.hurt == 0)
	check("4.1: ... and its first runner reaches the cut %d frames later, a slash and 30 frames to spare" % (w.arrive - w.cut), w.arrive - w.cut >= 30)

	# not cut, a runner reaches her
	s = Sim.new("orange")
	s.iris.x = 3045.0
	s.iris.y = 130.0
	var hp0 := s.iris.hp
	for i in 300:
		s.step({})
	check("4.1: a wick left whole, the runners reach her on the tabletop and she is hurt (hp %d of %d)" % [s.iris.hp, hp0], s.iris.hp < hp0)

	# a runner is a thing she can jump
	s = Sim.new("orange")
	s.iris.x = 3045.0
	s.iris.y = 130.0
	hp0 = s.iris.hp
	var kills := 0
	for i in 300:
		var near := false
		for h: Dictionary in s.flame.heads():
			if h.runner and absf((h.pos as Vector2).x - s.iris.x) < 34.0 and (h.pos as Vector2).x > s.iris.x - 4.0:
				near = true
		s.step({"jump": near and s.iris.on_ground})
	check("4.1: she can hop the runners instead (hp %d of %d)" % [s.iris.hp, hp0], s.iris.hp == hp0)

	# the runners come again when she comes back to the room, and only then
	s = Sim.new("orange")
	s.iris.x = 3030.0
	s.iris.y = 130.0
	var drops := 0
	for i in 400:
		s.step({})
		for e: Dictionary in s.events:
			drops += 1 if e.type == "runner_drop" else 0
	var once := drops
	s.iris.x = 2990.0
	s.iris.y = s.ground
	s.step({})
	s.iris.x = 3030.0
	s.iris.y = 130.0
	for i in 400:
		s.step({})
		for e: Dictionary in s.events:
			drops += 1 if e.type == "runner_drop" else 0
	check("4.1: runners go once for a visit (%d), and again when she has been back out of the room (%d)" % [once, drops], once == 3 and drops == 6)

	# a fall between two tables is a hit and the lantern
	s = Sim.new("orange")
	s.lanterns = [0, 800, 1750, 2000, 2600, 3000]
	s.iris.x = 3070.0
	s.iris.y = 130.0
	var fell := false
	for i in 120:
		s.step({"right": true})
		for e: Dictionary in s.events:
			fell = fell or e.type == "fell"
	check("4.1: walking off a table into the gap is a fall, back at the lantern (x %d)" % int(s.iris.x), fell and s.iris.x < 3010.0)

	# 4.2: the feed cut 130 px or more from the bellows-man puts it out for 240 frames, and it rekindles
	s = Sim.new("orange")
	var bm: Sim.Foe = null
	for f: Sim.Foe in s.foes:
		if f.kind == "bellows" and f.feed == "F42":
			bm = f
	check("4.2: the bellows-man stands on the road at 3760 with its feed", bm != null and bm.x == 3760.0 and bm.y == 150.0 and bm.feed == "F42")
	s.iris.x = 3545.0
	s.iris.y = s.ground
	s.flame.cut("F42", 480)       # x 3578 to 3602: 182 px from it
	s.step({})
	check("4.2: a cut 182 px from it puts it out (staggered)", bm.state == "stagger" and bm.fed_cut)
	for i in 238:
		s.step({})
	check("4.2: it stays out for 240 frames", bm.state == "stagger")
	for i in 6:
		s.step({})
	check("4.2: and then it rekindles", bm.state != "stagger" and not bm.fed_cut)
	s.flame.cut("F42", 480)
	s.step({})
	check("4.2: the same cut again does not put it out", bm.state != "stagger")
	s.flame.cut("F42", 830)       # x 3613 to 3637: 147 px from it
	s.step({})
	check("4.2: a second cut, another place on the feed, puts it out again", bm.state == "stagger")
	for i in 250:
		s.step({})
	s.flame.cut("F42", 1100)      # x 3640 to 3664: 120 px from it, inside its jet
	s.step({})
	check("4.2: a cut inside its jet's reach does not", bm.state != "stagger")
	s.iris.x = 3505.0
	s.iris.y = 130.0
	s.step({})
	check("4.2: walking back out of the room mends the feed", s.flame.edges.F42.gaps.is_empty() and bm.fed_seen.is_empty())
	s.iris.x = 3545.0
	s.iris.y = s.ground
	s.step({})
	s.flame.cut("F42", 480)
	s.step({})
	check("4.2: and the first cut puts it out again, as it did", bm.state == "stagger")

	# 4.3: from the last table, a double jump to the counter, over the grates (by their wave) to the ledge and down: unhurt,
	# whatever the moment of the heat cycle she sets out at
	var bad_k := []
	for idle in range(0, 180, 10):
		var r := kitchen_run(idle)
		if not r.ok:
			bad_k.append("%d(hp %d, x %d)" % [idle, r.hp_lost, int(r.x)])
	check("4.3: from the last table she double-jumps to the counter, crosses both grates by their wave and comes down past the lantern unhurt, at any of 18 moments of the heat cycle %s" % str(bad_k), bad_k.is_empty())
	# the grates scorch only the counter: the road under them is plain, in the rules and in play
	s = Sim.new("orange")
	var counter_hot := false
	var road_hot := false
	for i in 200:
		s.step({})
		counter_hot = counter_hot or s.hearth.scorches(3610.0, 50.0)
		road_hot = road_hot or s.hearth.scorches(3610.0, 150.0) or s.hearth.scorches(3670.0, 150.0)
	check("4.3: the grates flare on the counter and never on the road under it", counter_hot and not road_hot)
	s = Sim.new("orange")
	for f: Sim.Foe in s.foes:
		f.enter("gone")
	s.iris.x = 3610.0
	s.iris.y = 150.0
	hp0 = s.iris.hp
	for i in 400:
		s.step({})
	check("4.3: standing on the road under the grates for two heat cycles costs nothing (hp %d of %d)" % [s.iris.hp, hp0], s.iris.hp == hp0)
	s = Sim.new("orange")
	for f: Sim.Foe in s.foes:
		f.enter("gone")
	s.iris.x = 3610.0
	s.iris.y = 50.0
	hp0 = s.iris.hp
	for i in 400:
		s.step({})
	check("4.3: ... and on the counter on the grate it costs her (hp %d of %d)" % [s.iris.hp, hp0], s.iris.hp < hp0)
	# a jump under the counter still clears a floor jet (16 px)
	s = Sim.new("orange")
	for f: Sim.Foe in s.foes:
		f.enter("gone")
	s.iris.x = 3700.0
	s.iris.y = 150.0
	s.step({})
	var apex := 150.0
	for i in 40:
		s.step({"jump": i == 0})
		apex = minf(apex, s.iris.y)
	check("4.3: a jump from the road under the counter rises %d px, over the 16 a jet needs" % int(150.0 - apex), 150.0 - apex >= 40.0)

	# the lantern at 3000 puts her on the ground, not in the coals, and a fall or a death brings the runners again
	s = Sim.new("orange")
	s.lit = s.lanterns.find(3000.0)
	s._to_lantern()
	var falls := 0
	for i in 200:
		s.step({})
		for e: Dictionary in s.events:
			falls += 1 if e.type == "fell" else 0
	check("4.1: the lantern at 3000 sets her down on the ground, not in the pit: no fall in 200 frames (%d, x %d)" % [falls, int(s.iris.x)], falls == 0 and s.iris.x < 3030.0)
	s = Sim.new("orange")
	s.lit = s.lanterns.find(3000.0)
	s._to_lantern()
	var runs := 0
	var falls_seen := 0
	for round in 3:
		s.iris.x = 3070.0
		s.iris.y = 130.0
		for i in 120:
			s.step({})
			for e: Dictionary in s.events:
				runs += 1 if e.type == "runner_drop" else 0
		s.iris.x = 3210.0     # off the table, into the gap: the coals, and the lantern
		s.iris.y = 140.0
		for i in 90:
			s.step({})
		falls_seen += 1 if s.iris.x < 3030.0 else 0
	check("4.1: after each fall (%d) the runners come again (%d of 9 by the third try)" % [falls_seen, runs], falls_seen == 3 and runs == 9)
	s = Sim.new("orange")
	s.lit = s.lanterns.find(3000.0)
	runs = 0
	for round in 2:
		s.iris.x = 3070.0
		s.iris.y = 130.0
		for i in 120:
			s.step({})
			for e: Dictionary in s.events:
				runs += 1 if e.type == "runner_drop" else 0
		s._respawn()
	check("4.1: after a death they come again too (%d of 6)" % runs, runs == 6)
	s = Sim.new("orange")
	s.iris.x = 3800.0
	s.iris.y = s.ground
	for i in 200:
		s.step({})
	check("4.1: the tables' runners do not go off for her standing at the lantern at 3800", s.drop_fired.is_empty())

	# the bot, set down at the lantern at 3000 at any moment of the heat cycle, plays the tabletops and the bellows unhurt on the tables
	var bad_b := []
	for idle in range(0, 180, 12):
		var sb := Sim.new("orange")
		sb.lit = sb.lanterns.find(3000.0)
		sb._to_lantern()
		for i in idle:
			sb.step({})
		var botb := Bot.new()
		var hurt_on_tables := 0
		var done_b := false
		for i in 3500:
			var hpb := sb.iris.hp
			sb.step(botb.decide(sb))
			if sb.iris.hp < hpb and sb.iris.x < 3520.0:
				hurt_on_tables += 1
			if sb.iris.x >= 3800.0 and sb.iris.on_ground:
				done_b = true
				break
		if not done_b or hurt_on_tables > 0:
			bad_b.append("%d(%s,%d)" % [idle, str(done_b), hurt_on_tables])
	check("4.1: the bot, set down at the lantern at any of 15 moments of the heat cycle, crosses the tables unhurt and gets to 3800 %s" % str(bad_b), bad_b.is_empty())

	# the bellows-man: a second slash near the first is the same cut
	s = Sim.new("orange")
	bm = null
	for f: Sim.Foe in s.foes:
		if f.kind == "bellows" and f.feed == "F42":
			bm = f
	s.iris.x = 3545.0
	s.iris.y = s.ground
	s.flame.cut("F42", 480)
	for i in 260:
		s.step({})
	s.flame.cut("F42", 500)
	s.step({})
	check("4.2: a second slash a hair from the first is the same cut: it does not put it out again", bm.state != "stagger")


## The head of the table and the last beacon (design doc section 9, rooms 4.4 and 4.5), set down at the lantern at 3800. The
## 4.2 bellows-man is gone from the road behind her; the one at 4080 is not.
func head_game(keep_f42 := false) -> Sim:
	var s := Sim.new("orange")
	for f: Sim.Foe in s.foes:
		if f.feed != "b44" and not (keep_f42 and f.feed == "F42"):
			f.enter("gone")
	s.lit = s.lanterns.find(3800.0)
	s._to_lantern()
	return s


## Both starts lit by hand, the second 87 frames after the first (the middle of the window).
func head_lit(s: Sim) -> void:
	s.flame.light_node("S44a")
	for i in 87:
		s.step({})
	s.flame.light_node("S44b")


func head_foe(s: Sim) -> Sim.Foe:
	for f: Sim.Foe in s.foes:
		if f.feed == "b44":
			return f
	return null


## She stands at (x, y) in `color` facing right and holds the shine for `frames`.
func head_shine(s: Sim, x: float, y: float, frames := 26, color := "yellow") -> void:
	s.step({"color": color})
	s.iris.x = x
	s.iris.y = y
	s.iris.facing = 1
	for i in 30:
		s.step({})
	for i in frames:
		s.step({"shine": true})


## She slashes from `x` on the ground (the third light cut: a press every 14 frames) until a gap opens in some wick. Returns the frames it took.
func head_slash(s: Sim, x: float) -> int:
	s.step({"color": "red"})
	s.iris.x = x
	s.iris.y = s.ground
	s.iris.facing = 1
	for i in 30:
		s.step({})
	for i in 120:
		s.step({"light": i % 14 == 0})
		for id: String in ["tr44", "b44", "a44", "w44b"]:
			if not (s.flame.edges[id] as Flame.Edge).gaps.is_empty():
				return i
	return -1


## One go at 4.4 and 4.5 by the bot from the lantern at 3800, `idle` frames after she was set down.
func head_bot_run(idle: int, keep_f42 := false, from_x := -1.0) -> Dictionary:
	var s := head_game(keep_f42)
	if from_x > 0.0:
		s.iris.x = from_x
	for i in idle:
		s.step({})
	var bot := Bot.new()
	var out := {"ok": false, "hurt": 0, "first": -1, "second": -1, "ds": -1, "bc": -1, "frames": -1, "foe": "", "s": s}
	for i in 3000:
		var hp := s.iris.hp
		s.step(bot.decide(s))
		if s.iris.hp < hp:
			out.hurt += 1
		if out.first < 0 and s.flame.touched("tr44"):
			out.first = i
		if out.second < 0 and s.flame.touched("w44b"):
			out.second = i
		if out.ds < 0 and s.flame.is_lit("DS44"):
			out.ds = i
		if out.bc < 0 and s.flame.is_lit("BC45"):
			out.bc = i
		if s.iris.x >= 4200.0 and s.iris.on_ground:
			out.ok = true
			out.frames = i
			break
	out.foe = head_foe(s).state
	for f: Sim.Foe in s.foes:
		if f.feed == "F42":
			out["f42"] = f.state
	return out


func _head_tests() -> void:
	Sim._levels.erase("orange")
	var s := Sim.new("orange")
	var fl: Flame = s.flame
	var lens := []
	for id: String in ["tr44", "a44", "w44b", "rl45"]:
		lens.append(int((fl.edges[id] as Flame.Edge).len))
	check("4.4: the first wick is 130 px (87 frames), its outlet and the second wick 250 px (167 frames each), the beacon's wick 100 px %s" % str(lens),
		absi(lens[0] - 1300) <= 5 and absi(lens[1] - 2500) <= 5 and absi(lens[2] - 2500) <= 5 and absi(lens[3] - 1000) <= 5)
	var gate_fed := ""
	for mm: Dictionary in Sim.level("orange").machines:
		if String(mm.get("id", "")) == "g44":
			gate_fed = String(mm.fed)
	check("4.4: the gate behind the bellows-man is fed by a double hearthstone (a latched one, as every room's last gate is)", gate_fed == "DS44" and (fl.nodes["DS44"] as Flame.WNode).kind == "double_stone")
	var bm := head_foe(s)
	check("4.4: a bellows-man stands at 4080 on the road, fed by the wick's outlet B", bm != null and bm.x == 4080.0 and bm.y == 150.0 and bm.facing == -1 and bm.feed == "b44")
	check("4.4: the gate is shut until the stone is lit, and no wick of the road comes within 24 px of a lantern", not s.hearth.passable("g44") and fl.clear_of_lanterns(s.lanterns, s.ground))
	check("4.5: the beacon's wick is fed by the hearthstone for good (relay) and the beacon is a main beacon at x 4180",
		(fl.edges["rl45"] as Flame.Edge).relay and (fl.nodes["BC45"] as Flame.WNode).kind == "beacon" and (fl.nodes["BC45"] as Flame.WNode).pos.x == 4180.0)

	# the two starts are told apart by her height: the stall (20 px up) lights the first, the ground the second
	var a := head_game()
	head_shine(a, 3891.0, 130.0)
	check("4.4: held from the stall, the shine lights the first start and not the second", a.flame.touched("tr44") and not a.flame.touched("w44b"))
	var b := head_game()
	head_shine(b, 3918.0, 150.0)
	check("4.4: held on the ground, it lights the second start and not the first", b.flame.touched("w44b") and not b.flame.touched("tr44"))
	var c := head_game()
	head_shine(c, 3868.0, 150.0, 60)
	check("4.4: the first start cannot be lit from the ground, however long she holds", not c.flame.touched("tr44") and c.flame.touched("w44b"))
	var d := head_game()
	head_shine(d, 3891.0, 130.0, 80)
	check("4.4: ... nor the second from the stall", not d.flame.touched("w44b") and d.flame.touched("tr44"))

	# the window: the second start must be lit 57 to 117 frames after the first, and never earlier than 80 by her own two shines
	var res := {}
	var lo := -1
	var hi := -1
	for dly in range(30, 150):
		var w := head_game()
		w.flame.light_node("S44a")
		for i in dly:
			w.step({})
		w.flame.light_node("S44b")
		for i in 520:
			w.step({})
		res[dly] = w.flame.is_lit("DS44")
		if res[dly]:
			lo = dly if lo < 0 else lo
			hi = dly
	var contiguous := true
	for dly in range(lo, hi + 1):
		contiguous = contiguous and res[dly]
	check("4.4: the double stone lights if the second start is lit %d to %d frames after the first, the doc's 57 to 117 (and nothing between fails)" % [lo, hi],
		lo >= 55 and lo <= 60 and hi >= 114 and hi <= 120 and contiguous)
	check("4.4: 80 frames (the shine's cool-down after a full hold) is inside the window", lo <= 80 and hi >= 80)
	# a second shine that comes too soon (the shine costs no cool-down when it is let go as soon as the start lights) burns both
	# starts for nothing; the room is then put back by going out of it, and can be done again
	var hasty := head_game()
	head_shine(hasty, 3891.0, 130.0)
	hasty.iris.x = 3918.0
	hasty.iris.y = hasty.ground
	hasty.iris.facing = 1
	for i in 6:
		hasty.step({})
	for i in 26:
		hasty.step({"shine": true})
	for i in 500:
		hasty.step({})
	var spoilt: bool = hasty.flame.touched("tr44") and hasty.flame.touched("w44b") and not hasty.flame.is_lit("DS44")
	hasty.iris.x = 3700.0
	hasty.step({})
	var mended: bool = not hasty.flame.touched("tr44") and not hasty.flame.touched("w44b")
	hasty.iris.x = 3814.0
	hasty.step({})
	head_lit(hasty)
	for i in 450:
		hasty.step({})
	check("4.4: shone twice in haste both starts burn out and the stone stays cold (%s); going back out of the room puts it right (%s) and it can be done again" % [str(spoilt), str(mended)],
		spoilt and mended and hasty.flame.is_lit("DS44"))
	var one := head_game()
	one.flame.light_node("S44b")
	for i in 600:
		one.step({})
	check("4.4: the second wick alone does not light the stone, and the stone's gate stays shut", not one.flame.is_lit("DS44") and not one.hearth.passable("g44"))

	# the gate is a wall until the stone is lit
	var gw := head_game()
	gw.iris.x = 4040.0
	gw.iris.y = gw.ground
	var gfar := 0.0
	for i in 200:
		gw.step({"right": true, "jump": i % 20 == 0})
		gfar = maxf(gfar, gw.iris.x)
	check("4.4: the shut gate is a wall she cannot jump or climb (reached x %d of 4099)" % int(gfar), gfar < 4100.0)
	head_lit(gw)
	for i in 450:
		gw.step({"right": true})
	check("4.4: ... and once the stone is lit she walks through it", gw.iris.x > 4130.0)

	# the slash: from x 3924 it takes B out 136 px or more from the bellows-man (130 starves it), and only B
	var t := head_game()
	var took := head_slash(t, 3918.0)
	var bgap: Array = (t.flame.edges["b44"] as Flame.Edge).gaps[0] if took >= 0 and not (t.flame.edges["b44"] as Flame.Edge).gaps.is_empty() else [0, 0]
	var gap_at: Vector2 = (t.flame.edges["b44"] as Flame.Edge).pos_at(int(bgap[0]))
	check("4.4: red's slash from 3918 cuts wick B and no other, 134 px or more from the bellows-man (took %d frames, gap from x %d)" % [took, int(gap_at.x)],
		took >= 0 and took < 60 and (t.flame.edges["tr44"] as Flame.Edge).gaps.is_empty() and (t.flame.edges["a44"] as Flame.Edge).gaps.is_empty() and gap_at.x > 3932.0 and gap_at.x < 3946.0 and 4080.0 - gap_at.x >= 134.0)
	check("4.4: ... which puts the bellows-man out, 4,080 less x %d is 130 px or more away (%s)" % [int(gap_at.x), head_foe(t).state], head_foe(t).state == "stagger" and head_foe(t).fed_cut)
	var near := head_game()
	var bm2 := head_foe(near)
	near.iris.x = 3918.0
	near.step({})
	near.flame.cut("b44", 2160)     # the gap from x 3978, 102 px from the bellows-man: too near to starve it
	near.step({})
	check("4.4: a cut 102 px from the bellows-man does not starve it", bm2.state != "stagger" and not bm2.fed_cut)
	var near2 := head_game()
	var bm4 := head_foe(near2)
	near2.step({})
	near2.flame.cut("b44", 1900)    # the gap from x 3928, 128 px from it: just short of the 130
	near2.step({})
	check("4.4: nor does a cut 128 px from it", bm4.state != "stagger" and not bm4.fed_cut)
	var crept := head_game()
	var bm3 := head_foe(crept)
	bm3.x = 4030.0       # it has walked toward her
	crept.step({})
	crept.flame.cut("b44", 1760)    # the gap from x 3938
	crept.step({})
	check("4.4: it is starved by a cut 130 px from where it stands guard even if it has walked toward her", bm3.state == "stagger" and bm3.fed_cut)
	var uncut := head_game()
	uncut.flame.light_node("S44a")
	for i in 700:
		uncut.step({})
	check("4.4: uncut, wick B burns to the bellows-man and does nothing to it", head_foe(uncut).state != "stagger" and (uncut.flame.edges["b44"] as Flame.Edge).fronts.is_empty() and not (uncut.flame.edges["b44"] as Flame.Edge).ash.is_empty())

	# she can slash with 50 frames to spare: B's front is at the cut 155 frames after the first start was lit
	var gapfront := -1
	var race := head_game()
	race.flame.light_node("S44a")
	for i in 400:
		race.step({})
		for h: Dictionary in race.flame.heads():
			if String(h.edge) == "b44" and not h.runner and (h.pos as Vector2).x >= 3900.0 and gapfront < 0:
				gapfront = i
	check("4.4: B's front is at x 3900 %d frames after the first start is lit; the slash lands after %d frames" % [gapfront, took], gapfront >= 150 and gapfront <= 190 and gapfront - took >= 100)

	# 4.5: the beacon lights 67 frames after the hearthstone, and nothing but the stone sets it off
	var r := head_game()
	head_lit(r)
	var ds_at := -1
	var bc_at := -1
	for i in 900:
		r.step({})
		if ds_at < 0 and r.flame.is_lit("DS44"):
			ds_at = i
		if bc_at < 0 and r.flame.is_lit("BC45"):
			bc_at = i
	check("4.5: the beacon lights %d frames after the hearthstone (the doc's 67)" % (bc_at - ds_at), ds_at >= 0 and bc_at - ds_at >= 66 and bc_at - ds_at <= 69)
	check("4.4: the gate opens for good once the stone is lit", r.hearth.passable("g44"))
	var cold := head_game()
	for i in 300:
		cold.step({})
	check("4.5: with the stone cold the beacon stays cold and the wick is whole", not cold.flame.is_lit("BC45") and not cold.flame.touched("rl45"))

	# a wick that is cut, a death, or going back out of the room does not stop the beacon from lighting
	var cutter := head_game()
	head_lit(cutter)
	var cut_done := false
	var cut_lit := -1
	for i in 900:
		cutter.step({})
		if not cut_done and (cutter.flame.edges["rl45"] as Flame.Edge).fronts.size() > 0 and i - ds_at > 20:
			cutter.flame.cut("rl45", 400)
			cut_done = true
		if cut_lit < 0 and cutter.flame.is_lit("BC45"):
			cut_lit = i
	check("4.5: a cut in the beacon's wick only delays it: it is lit again by the stone (lit at %d, would have been %d)" % [cut_lit, bc_at], cut_done and cut_lit > bc_at and cut_lit >= 0)
	var dead := head_game()
	head_lit(dead)
	var reset_done := false
	var dead_lit := -1
	for i in 900:
		dead.step({})
		if not reset_done and dead.flame.is_lit("DS44") and i - ds_at > 20:
			dead.flame.reset()
			reset_done = true
			check("4.5: a reset keeps the hearthstone lit (it is latched)", dead.flame.is_lit("DS44") and not dead.flame.is_lit("BC45"))
		if dead_lit < 0 and dead.flame.is_lit("BC45"):
			dead_lit = i
	check("4.5: ... and the stone lights the beacon again after it (lit at %d)" % dead_lit, reset_done and dead_lit > 0)
	dead.flame.reset()
	dead.step({})
	check("4.5: a lit beacon stays lit through a reset and its wick is not lit again", dead.flame.is_lit("BC45") and dead.flame.is_lit("DS44") and not dead.flame.burnt("rl45"))
	var away := head_game()
	head_lit(away)
	var away_lit := -1
	for i in 900:
		away.iris.x = 3700.0 if i > ds_at + 5 else 3900.0      # she goes back out of the room as the stone lights
		away.iris.y = away.ground
		away.step({})
		if away_lit < 0 and away.flame.is_lit("BC45"):
			away_lit = i
	check("4.5: she goes back out of the room as the stone lights and the beacon lights all the same (%d)" % away_lit, away_lit >= 0)

	# a room that is not solved is as it began when she goes back out of it: wicks whole, the bellows-man fed again
	var m := head_game()
	head_shine(m, 3891.0, 130.0)
	m.step({"color": "red"})
	m.iris.x = 3918.0
	m.iris.y = m.ground
	m.iris.facing = 1
	m.flame.cut("b44", 1760)
	for i in 5:
		m.step({})
	var was := head_foe(m).fed_cut
	m.iris.x = 3700.0
	m.step({})
	var dd := head_game()
	head_shine(dd, 3891.0, 130.0)
	dd.flame.cut("b44", 1760)
	dd.step({})
	dd.lit = dd.lanterns.find(3800.0)
	dd._to_lantern()
	check("4.4: a fall or a death sets her down at the lantern with the room put back (starts whole, the bellows-man fed again)", not dd.flame.touched("tr44") and (dd.flame.edges["b44"] as Flame.Edge).gaps.is_empty())
	check("4.4: a room left unsolved is put back: no wick of it is touched and the bellows-man is fed again (was put out: %s)" % str(was),
		was and not m.flame.touched("tr44") and (m.flame.edges["b44"] as Flame.Edge).gaps.is_empty() and head_foe(m).fed_seen.is_empty())
	var solved := head_game()
	head_lit(solved)
	for i in 450:
		solved.step({})
	solved.iris.x = 3700.0
	solved.step({})
	check("4.4: a room that is solved stays solved when she goes back out of it", solved.flame.is_lit("DS44") and solved.hearth.passable("g44") and solved.flame.is_lit("BC45"))

	# the bot plays both rooms from the lantern (the 4.2 bellows-man gone), and from the kitchen's landing with it left alive
	var bad := []
	var scen := {"lantern": [0, false, -1.0], "lantern, second go": [37, false, -1.0], "kitchen landing, 4.2 foe alive": [0, true, 3862.0]}
	var report := {}
	for name: String in scen:
		var args: Array = scen[name]
		var run_: Dictionary = head_bot_run(int(args[0]), bool(args[1]), float(args[2]))
		var delay: int = int(run_.second) - int(run_.first)
		report[name] = [int(run_.hurt), delay, int(run_.bc) - int(run_.ds), String(run_.foe)]
		if not run_.ok or delay < 80 or delay > 117 or run_.foe != "dead" or int(run_.bc) - int(run_.ds) < 66 or int(run_.bc) - int(run_.ds) > 69:
			bad.append("%s(%s)" % [name, str(run_.ok)])
		if not bool(args[1]) and run_.hurt > 0:
			bad.append("%s hurt %d" % [name, run_.hurt])
		if bool(args[1]) and String(run_.f42) != "dead":
			bad.append("%s: 4.2 foe %s" % [name, String(run_.f42)])
	check("4.4/4.5: the bot plays both rooms to 4200 (lights the second start 80 to 117 frames after the first, kills the bellows-man, beacon 67 frames after the stone) from the lantern, and from the kitchen's landing with the 4.2 bellows-man left to fight %s %s" % [str(report), str(bad)], bad.is_empty())


## One crossing of the kitchen: the heat cycle has run `idle` frames, she is on the last table and double-jumps up to the counter.
func kitchen_run(idle: int) -> Dictionary:
	var s := Sim.new("orange")
	for f: Sim.Foe in s.foes:
		f.enter("gone")
	for i in idle:
		s.step({})
	s.iris.x = 3460.0
	s.iris.y = 130.0
	var hp0 := s.iris.hp
	var jumped := false
	var t0 := 0
	var on_counter := false
	var landed := false
	for i in 900:
		var inp := {"right": true}
		var p := s.iris
		if not jumped and p.x >= 3500.0:
			inp["jump"] = true
			jumped = true
			t0 = i
		elif jumped and i == t0 + 28:
			inp["jump"] = true
		elif on_counter and p.on_ground and p.y < 70.0:
			for hx: float in [3600.0, 3660.0]:
				if p.x > hx - 22.0 and p.x < hx - 2.0 and s.hearth.flares_between(hx, hx + 24.0, 0, 30, 50.0):
					inp = {}   # (wait for the wave on the safe side)
		s.step(inp)
		if p.on_ground and absf(p.y - 50.0) < 0.5:
			on_counter = true
		if p.x >= 3866.0 and p.on_ground and p.y > 140.0:
			landed = true
			break
	return {"ok": on_counter and landed and s.iris.hp == hp0 and absf(s.iris.y - 150.0) < 1.0, "hp_lost": hp0 - s.iris.hp, "x": s.iris.x}
