extends SceneTree
## Checks for the orange world (the Amber Hearth): the mixed stance's plumbing and, as the slices
## land, the flame system, the machines and the foes. Kept apart from test_sim.gd so it merges
## cleanly beside the other worlds' checks.
## Run: godot --headless --path godot -s tests/test_orange.gd

const Sim := preload("res://sim.gd")
const Flame := preload("res://flame.gd")
const Bot := preload("res://bot.gd")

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
func chord(first: String, second: String, gap: int) -> Array:
	var seen := run({first: true})
	seen += run({}, gap - 1)
	seen += run({second: true})
	seen += run({}, 2)
	return seen


func fresh(orange := true) -> void:
	g = Sim.new("orange")
	g.has_orange = orange
	run({}, 3)


func _init() -> void:
	# ---- slice 0: plumbing
	fresh()
	check("the Amber Hearth loads: a 5,160 px road with a lantern at the head of each station",
		g.width == 5160.0 and g.lanterns.size() == 8 and g.lanterns[7] == 4200)
	check("she begins in white and gray: no stance, and she can raise the shield", g.iris.stance == "" and g.can_parry())

	chord("red", "yellow", 3)
	check("U then P three frames apart puts orange on", g.iris.stance == "orange")
	fresh()
	chord("yellow", "red", 5)
	check("P then U five frames apart puts orange on (either order)", g.iris.stance == "orange")
	fresh()
	g.step({"red": true, "yellow": true})
	check("U and P on the same frame put orange on", g.iris.stance == "orange")
	fresh()
	chord("red", "yellow", 7)
	check("... but seven frames apart is no chord: red stays on", g.iris.stance == "red")
	fresh()
	chord("red", "yellow", 6)
	check("six frames apart is the last that counts", g.iris.stance == "orange")

	fresh()
	var seen := chord("red", "yellow", 2)
	chord("red", "yellow", 2)
	check("the chord again takes orange off: back to gray", g.iris.stance == "" and seen.has("stance"))
	fresh()
	run({"red": true}, 1)
	run({}, 20)
	check("... and U alone, with orange not on, still wears pure red", g.iris.stance == "red")
	chord("red", "yellow", 2)
	check("from red, the chord is orange", g.iris.stance == "orange")
	run({}, 20)
	run({"red": true}, 1)
	check("U alone while in orange goes to pure red", g.iris.stance == "red")

	fresh(false)
	seen = chord("red", "yellow", 2)
	check("until the Hearthwarden has fallen the chord is locked: a cue, no orange", seen.has("locked") and g.iris.stance != "orange")
	check("... and she keeps the pure red the first key put on", g.iris.stance == "red")

	# no parry in a mix
	fresh()
	chord("red", "yellow", 2)
	run({}, 20)
	run({"parry": true, "parry_held": true}, 1)
	run({"parry_held": true}, 20)
	check("in orange the shield does nothing: no parry, no guard", g.iris.state != "parry" and g.iris.state != "guard" and not g.can_parry())
	chord("red", "yellow", 2)
	run({}, 20)
	run({"parry": true}, 1)
	check("back in gray the shield comes up again", g.iris.state == "parry" and g.can_parry())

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
	check("the bot walks the Amber Hearth from lantern to far end (%d frames), lights %d of 7 lanterns, no fall or death" % [gb.frame, lit_seen],
		gb.iris.x >= gb.width - 60.0 and lit_seen == 7 and bad == 0)

	# ---- slice 1: the flame core
	_flame_tests()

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
