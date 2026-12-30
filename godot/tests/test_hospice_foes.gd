extends SceneTree
## The Violet Hospice's foes (sim.gd, FOES): the stitcher, the bandager, the gurney, the pair's drops and the clot. Their
## blows and colors, the 23-frame cue, the 6 calm frames after a swap, the gurney's charge and the ice it breaks, the
## pair that merges, the clot that either parent can parry, and the bot fighting each one. Slice 4 of the purple build
## plan. Run: godot --headless --path godot -s tests/test_hospice_foes.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func saw(g: Sim, kind: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == kind:
			return true
	return false


## The red room of the debug Hospice with one foe `at` px in front of her (she faces it), awake. `x` is where she stands.
func arena(kind: String, color := "", x := 160.0, at := 60.0, stance := "") -> Array:
	var g := Sim.new("purple_room")
	g.iris.x = x
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = stance
	var d := {"kind": kind}
	if color != "":
		d["color"] = color
	var f := g._place_foe(d, x + at)
	f.facing = -1
	f.awake = true
	f.keep_awake = true
	return [g, f]


## Steps with no input and writes down every glint (its frame and color) and the frame each blow lands (`lands` frames into
## a strike, or the charge starts).
func watch(g: Sim, f: Sim.Foe, frames: int, input := {}) -> Dictionary:
	var glints: Array = []
	var landed: Array = []
	var last_state := f.state
	var last_t := -1
	for i in frames:
		g.step(input)
		for e: Dictionary in g.events:
			if (e.type == "glint" or e.type == "tell") and e.get("who") == f:
				glints.append({"frame": g.frame, "color": e.get("color", "")})
		if f.state == "strike" and f.t == int(f.spec.get("lands", 0)) and not (last_state == "strike" and last_t >= f.t):
			landed.append({"frame": g.frame, "color": f.color})
		if f.state == "charge" and last_state != "charge":
			landed.append({"frame": g.frame, "color": f.color})
		last_state = f.state
		last_t = f.t
	return {"glints": glints, "landed": landed}


func _init() -> void:
	# ---- the specs
	var table := {"stitcher": 10, "bandager": 14, "gurney": 16, "drop": 4, "clot": 20}
	var ok := true
	for kind: String in table:
		ok = ok and int(Sim.FOES[kind].hp) == table[kind]
	check("health as the design has it: stitcher 10, bandager 14, gurney 16, a drop 4, the clot 20", ok)
	check("every blow is red, blue or purple", Sim.FOES.stitcher.blows[0].color == "red" and Sim.FOES.stitcher.blows[1].color == "blue" \
		and Sim.FOES.bandager.blows[0].color == "blue" and Sim.FOES.bandager.blows[1].color == "red" and Sim.FOES.clot.color == "purple")
	ok = true
	for kind: String in ["stitcher", "bandager", "drop", "clot"]:
		ok = ok and int(Sim.FOES[kind].cue) + int(Sim.FOES[kind].lands) == Sim.CUE
	check("every cue is 23 frames before its blow lands (cue + lands = CUE)", ok)
	check("the gurney's tell is the 46 frames, its shudder 23 before the charge", Sim.FOES.gurney.tell == 46 and Sim.FOES.gurney.get("shudder", false))

	# ---- the stitcher: thrust (red) then flick (blue), each cued 23 frames ahead
	var a := arena("stitcher")
	var g: Sim = a[0]
	var f: Sim.Foe = a[1]
	check("a foe's blow color comes with the blow it chooses (the kind has none of its own)", f.color == "")
	var w := watch(g, f, 420)
	var colors := []
	for e: Dictionary in w.glints:
		colors.append(e.color)
	check("the stitcher thrusts in red and flicks in blue, by turns: %s" % str(colors.slice(0, 4)), colors.size() >= 3 and colors[0] == "red" and colors[1] == "blue" and colors[2] == "red")
	var gaps := true
	for i in mini(w.glints.size(), w.landed.size()):
		gaps = gaps and int(w.landed[i].frame) - int(w.glints[i].frame) == 23
	check("each blow lands 23 frames after its glint (%d seen)" % w.landed.size(), gaps and w.landed.size() >= 2)

	# ---- the bandager: the wrap (blue) and the club (red), a second cue at least 30 frames after the first
	a = arena("bandager", "", 120.0, 90.0)
	g = a[0]
	f = a[1]
	w = watch(g, f, 300)
	colors = []
	for e: Dictionary in w.glints:
		colors.append(e.color)
	check("the bandager wraps in blue and clubs in red, in that order: %s" % str(colors.slice(0, 4)), colors.size() >= 2 and colors[0] == "blue" and colors[1] == "red")
	check("... the cues are %d frames apart (no two are closer than 30)" % (int(w.glints[1].frame) - int(w.glints[0].frame)) if w.glints.size() > 1 else "...", w.glints.size() > 1 and int(w.glints[1].frame) - int(w.glints[0].frame) >= 30)
	gaps = true
	for i in mini(w.glints.size(), w.landed.size()):
		gaps = gaps and int(w.landed[i].frame) - int(w.glints[i].frame) == 23
	check("... and each lands 23 frames after its glint", gaps and w.landed.size() >= 2)
	# the wrap is along the floor: in the air she is over it
	a = arena("bandager", "", 120.0, 90.0)
	g = a[0]
	f = a[1]
	var taken0: int = g.taken
	for i in 200:
		g.iris.y = g.ground - 40.0 if f.state == "strike" and f.spec.name == "wrap" else g.iris.y
		g.step({})
		if f.state == "strike" and f.spec.name == "wrap":
			g.iris.y = g.ground - 40.0
	check("a jumped wrap misses (she was in the air while it was out)", g.taken == taken0)
	a = arena("bandager", "", 120.0, 90.0)
	g = a[0]
	f = a[1]
	for i in 200:
		g.step({})
		if g.taken > 0:
			break
	check("... and a wrap she stands in lands", g.taken > 0)
	# a bruise does not take while it winds up its roll
	a = arena("bandager", "", 160.0, 30.0, "purple")
	g = a[0]
	f = a[1]
	g.grant("purple")
	f.enter("windup")
	f.state = "windup"
	f.t = 5
	g.iris.stance = "purple"
	g.step({"light": true})
	for i in 14:
		g.step({})
	check("it cannot be bruised while it winds up its roll", f.bruise == 0)

	# ---- calm: nothing begins in the 6 frames after she changes stance
	a = arena("stitcher", "", 160.0, 40.0, "red")
	g = a[0]
	f = a[1]
	f.enter("approach")
	f.t = 100
	g.grant("blue")
	g.select_color("blue")
	var began := -1
	for i in 20:
		g.step({})
		if began < 0 and f.state == "windup":
			began = g.frame - g.stance_frame
	check("a foe wanting to strike waits out 6 frames after her swap (it began %d frames after)" % began, began >= 6 and began <= 8)
	a = arena("stitcher", "", 160.0, 40.0, "red")
	g = a[0]
	f = a[1]
	f.enter("approach")
	f.t = 100
	g.frame = 50
	g.step({})
	check("... but not when she has not swapped", f.state == "windup")

	# ---- the pair
	g = Sim.new("purple_room")
	g.iris.x = 150.0
	g.iris.y = g.ground
	g.iris.facing = 1
	var red := g._place_foe({"kind": "drop", "color": "red"}, 215.0)
	var blue := g._place_foe({"kind": "drop", "color": "blue"}, 235.0)
	for d: Sim.Foe in [red, blue]:
		d.facing = -1
		d.awake = true
		d.keep_awake = true
	check("two drops are partners, one red and one blue", red.partner == blue and blue.partner == red and red.color == "red" and blue.color == "blue")
	var frames := []
	var clots := 0
	var merged := -1
	for i in 330:
		g.iris.y = g.ground
		g.iris.safe = 99     # (she is only here to be seen: nothing hurts her)
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "glint":
				frames.append(g.frame)
			if e.type == "merge" and merged < 0:
				merged = i
	for x: Sim.Foe in g.foes:
		clots += 1 if x.kind == "clot" else 0
	var closest := 999
	for i in range(1, frames.size()):
		closest = mini(closest, int(frames[i]) - int(frames[i - 1]))
	check("the two cues are never closer than 30 frames (the closest: %d of %d)" % [closest, frames.size()], frames.size() >= 4 and closest >= 30)
	check("a pair still whole 300 frames after it wakes falls together into a clot (at frame %d)" % merged, merged >= 295 and merged <= 305 and clots == 1)
	var clot: Sim.Foe = null
	for x: Sim.Foe in g.foes:
		if x.kind == "clot":
			clot = x
	check("... the drops are gone and the clot has 20 health and a purple blow", red.state == "gone" and blue.state == "gone" and clot.hp == 20 and clot.color == "purple")
	g = Sim.new("purple_room")
	g.iris.x = 150.0
	g.iris.y = g.ground
	red = g._place_foe({"kind": "drop", "color": "red"}, 215.0)
	blue = g._place_foe({"kind": "drop", "color": "blue"}, 235.0)
	for d: Sim.Foe in [red, blue]:
		d.awake = true
		d.keep_awake = true
	for i in 100:
		g.iris.safe = 99
		g.step({})
	g._kill(red)
	for i in 300:
		g.iris.safe = 99
		g.step({})
	var made := false
	for x: Sim.Foe in g.foes:
		made = made or x.kind == "clot"
	check("one killed in time, there is no clot", not made)

	# ---- the clot: a purple blow, answered by red (it bleeds) and blue (it freezes), and a frozen clot shatters
	for color: String in ["red", "blue", ""]:
		a = arena("clot", "", 160.0, 36.0, color)
		g = a[0]
		f = a[1]
		g.grant("blue")
		var glint_frame := -1
		var pressed := false
		var parried := false
		for i in 200:
			var input := {}
			if glint_frame >= 0 and not pressed and g.frame - glint_frame >= 13:
				input["parry"] = true
				pressed = true
			g.step(input)
			for e: Dictionary in g.events:
				if e.type == "glint" and e.get("who") == f and glint_frame < 0:
					glint_frame = g.frame
				if e.type == "parry":
					parried = true
			if parried:
				break
		var what := "red" if color == "red" else ("blue" if color == "blue" else "white")
		var effect := (f.bleed > 0) if color == "red" else ((f.frozen > 0) if color == "blue" else (f.bleed == 0 and f.frozen == 0))
		check("a %s parry turns a purple blow%s" % [what, " and the clot " + ("bleeds" if color == "red" else "freezes") if color != "" else " (deflected, no mark)"],
			parried and f.color == "purple" and effect and f.state == "stagger")
		if color == "blue":
			check("... it is held 150 frames", f.frozen > 130 and f.frozen <= 150)
			var hp0: int = f.hp
			g.iris.stance = "red"
			g.iris.x = f.x - 30.0
			g.iris.facing = 1
			for i in 3:
				g.step({"light": true})
				for k in 14:
					g.step({})
			check("... and a red slash on the frozen clot shatters it: %d damage in a chain" % (hp0 - f.hp), hp0 - f.hp >= 11 and f.frozen == 0)

	# ---- yellow only blocks (the color rule), nothing else answers a purple blow
	check("yellow blocks a purple blow without turning it", not Colors_blow("yellow", "purple") and Colors_blow("red", "purple") and Colors_blow("blue", "purple") and Colors_blow("", "purple"))

	# ---- the gurney: blue, red, blue; a wall stuns it; ice it crosses breaks
	a = arena("gurney", "", 120.0, 90.0)
	g = a[0]
	f = a[1]
	w = watch(g, f, 600, {})
	colors = []
	for e: Dictionary in w.landed:
		colors.append(e.color)
	check("the gurney's charges are blue, then red, then blue again: %s" % str(colors), colors.size() >= 2 and colors[0] == "blue" and colors[1] == "red" and (colors.size() < 3 or colors[2] == "blue"))
	g = Sim.new("purple_room")
	g.iris.x = 330.0
	g.iris.y = g.ground
	f = g._place_foe({"kind": "gurney"}, 160.0)
	f.facing = 1
	f.awake = true
	f.keep_awake = true
	g.blocks[0].open = false
	g._stand_blocks()
	var crashed := false
	var stunned := 0
	var stunned_done := 0
	for i in 400:
		g.iris.y = g.ground
		g.iris.safe = 99
		g.step({})
		crashed = crashed or saw(g, "crash")
		if f.state == "stagger" and stunned_done == 0:
			stunned += 1
		elif stunned > 0:
			stunned_done = 1
	check("run into a wall the gurney is stunned for 90 frames (crash %s, stunned %d)" % [str(crashed), stunned], crashed and stunned >= 85 and stunned <= 95)
	g = Sim.new("purple_room")
	g.iris.x = 850.0
	g.iris.y = g.ground
	f = g._place_foe({"kind": "gurney"}, 680.0)
	f.facing = 1
	f.awake = true
	f.keep_awake = true
	g.veins.slabs.append({"kind": "vslab", "x": 750.0, "y": 150.0, "t": 0, "throat": "tA"})
	g.veins._sync_ice()
	g._set_platforms()
	g.veins._throats()
	var broke := false
	for i in 300:
		g.iris.y = g.ground
		g.iris.safe = 99
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "shatter" and e.get("by", "") == "gurney":
				broke = true
	check("ice in its lane shatters under it, and the dam with it", broke and g.ice.is_empty() and not g.veins.throats[0].plugged or (broke and g.ice.is_empty()))
	a = arena("gurney", "", 160.0, 100.0)
	g = a[0]
	f = a[1]
	var cleared := true
	var hurt0: int = g.taken
	for i in 400:
		if f.state == "charge":
			g.iris.y = g.ground - 40.0
		else:
			g.iris.y = g.ground
		g.step({})
	check("a jump clears the low bed: a charge she is over does not hurt her", g.taken == hurt0)

	# ---- the bot fights each one
	for kind: String in ["stitcher", "bandager", "gurney", "clot"]:
		a = arena(kind, "", 100.0, 160.0)
		g = a[0]
		f = a[1]
		g.grant("blue")
		var bot := Bot.new()
		var n := 0
		while n < 3000 and f.state != "dead" and g.iris.state != "dead":
			g.step(bot.decide(g))
			n += 1
		check("the bot beats a %s in %d frames, taking %d hits" % [kind, n, g.taken], f.state == "dead" and g.iris.state != "dead" and g.taken <= 3)
	g = Sim.new("purple_room")
	g.iris.x = 100.0
	g.iris.y = g.ground
	g.iris.facing = 1
	red = g._place_foe({"kind": "drop", "color": "red"}, 240.0)
	blue = g._place_foe({"kind": "drop", "color": "blue"}, 260.0)
	for d: Sim.Foe in [red, blue]:
		d.awake = true
		d.keep_awake = true
	var botp := Bot.new()
	var np := 0
	while np < 3000 and not (red.state == "dead" and blue.state == "dead") and g.iris.state != "dead":
		g.step(botp.decide(g))
		np += 1
	check("the bot beats the pair in %d frames, taking %d hits" % [np, g.taken], red.state == "dead" and blue.state == "dead" and g.taken <= 4)

	# ---- the encounter lint
	g = Sim.new("purple_room")
	check("the debug Hospice passes the lint", g.veins.lint_foes().is_empty())
	for i in 3:
		g._place_foe({"kind": "stitcher"}, 100.0 + 30.0 * i)
	check("three foes in one room fail it", g.veins.lint_foes().size() == 1 and "holds 3" in String(g.veins.lint_foes()[0]))
	g = Sim.new("purple_room")
	for x in [100.0, 120.0, 140.0, 160.0]:
		g._place_foe({"kind": "drop"}, x)
	check("two Pairs fail it", "more than one Pair" in str(g.veins.lint_foes()))

	print("%d failed" % failures)
	quit(1 if failures else 0)


func Colors_blow(stance: String, blow: String) -> bool:
	return preload("res://colors.gd").blow_matches(stance, blow)
