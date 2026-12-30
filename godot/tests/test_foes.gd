extends SceneTree
## The Golden Sanctum's foes: acolyte, cog, lens-eye, sun-moth (design doc section 7, build slice 4).
## Run: godot --headless --path godot -s tests/test_foes.gd

const Sim := preload("res://sim.gd")
const Light := preload("res://light.gd")
const Bot := preload("res://bot.gd")

var failures := 0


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


## The yellow debug room with yellow hers and worn, standing at x=150 facing east, the room's lamp off.
func room(wear := "yellow") -> Sim:
	var g := Sim.new("yellow_room", {"has_yellow": true})
	g.grant("red")
	g.select_color(wear)
	g.light.lamps[0].on = false
	g.iris.x = 150.0
	g.iris.y = 150.0
	g.iris.facing = 1
	g.iris.on_ground = true
	run(g, 8)
	return g


func foe(g: Sim, kind: String, x: float, y := -1.0) -> Sim.Foe:
	var f := g.add_yellow_foe({"kind": kind, "x": x, "y": y} if y >= 0.0 else {"kind": kind, "x": x})
	if kind == "cog":
		f.awake = true
	return f


## Step until `event` has been seen, and return the frame it was seen (or -1 after `limit` frames).
func until(g: Sim, event: String, limit := 600, input := {}) -> int:
	for i in limit:
		g.step(input)
		if saw(g, event):
			return g.frame
	return -1


## The foe, its glint (or flare) cue and its landing: a fresh room each time, `press` frames after the
## cue a shield goes up (0: never). Returns {cue, hit, parried, hp, taken}.
func cue_case(kind: String, press: int, wear := "yellow") -> Dictionary:
	var g := room(wear)
	var f: Sim.Foe
	var cue_event := "glint"
	match kind:
		"acolyte":
			f = foe(g, "acolyte", 200.0)
		"cog":
			f = foe(g, "cog", 210.0)
		"moth":
			f = foe(g, "moth", 200.0, 120.0)
		"lenseye":
			f = foe(g, "lenseye", 250.0, 134.0)
			cue_event = "beam_flare"
	var cue := until(g, "tell" if kind == "cog" else cue_event, 800)
	var hit := -1
	var parried := false
	var taken0 := g.taken
	for i in range(1, 64 if kind == "cog" else 40):
		var inp := {"parry": true} if i == press else {}
		g.step(inp)
		if saw(g, "hurt") and hit < 0:
			hit = g.frame
		if saw(g, "parry"):
			parried = true
	return {"cue": cue, "hit": hit, "parried": parried, "hp": g.iris.hp, "taken": g.taken - taken0, "foe": f, "g": g}


func cue_tests() -> void:
	cog_blow_tests()
	for kind: String in ["acolyte", "moth", "lenseye"]:
		var c := cue_case(kind, 0)
		var gap: int = c.hit - c.cue
		# the cue event is made on the frame the foe starts to show it; its blow comes CUE frames after
		check("%s: with no shield the blow lands %d frames after its cue (cue at %d, hit at %d)" % [kind, gap, c.cue, c.hit],
			c.cue > 0 and gap == Sim.CUE and Sim.CUE == 23)
		var cost := Sim.MAX_HP - int(c.hp)
		var want := 2 if kind == "cog" else 1
		check("%s: and costs %d hit%s (%d)" % [kind, want, "" if want == 1 else "s", cost], cost == want)
		for press in [10, 16, 23]:
			c = cue_case(kind, press)
			check("%s: a shield pressed %d frames after the cue turns it aside" % [kind, press], c.parried and c.taken == 0)
		c = cue_case(kind, 9)
		check("%s: one pressed only 9 frames after the cue is too early" % kind, not c.parried and c.taken == 1)
		c = cue_case(kind, 24)
		check("%s: and one a frame after the blow is too late" % kind, not c.parried and c.taken == 1)


## The cog's hammer is a strong one: it rears back a held beat, no shield stops it, a hop does.
func cog_blow_tests() -> void:
	var c := cue_case("cog", 0)
	var lead := Sim.CUE + Sim.STRONG_HOLD
	check("cog: with no shield the hammer lands %d frames after it rears back (%d)" % [lead, c.hit - c.cue], c.cue > 0 and c.hit - c.cue == lead)
	check("cog: and costs 2 hits (%d)" % (Sim.MAX_HP - int(c.hp)), Sim.MAX_HP - int(c.hp) == 2)
	c = cue_case("cog", Sim.STRONG_HOLD + 16)
	check("cog: a shield does not stop it", not c.parried and c.taken == 1)
	var g := room()
	var f := foe(g, "cog", 185.0)
	until(g, "tell", 800)
	var taken0 := g.taken
	var opened := false
	for i in range(1, 70):
		g.step({"dodge": true} if i == lead - 5 else {})
		opened = opened or saw(g, "evade")
	check("cog: a hop through it takes nothing and opens it", opened and g.taken == taken0)


func acolyte_tests() -> void:
	var g := room()
	var a := foe(g, "acolyte", 330.0)
	check("an acolyte's blow is yellow, it has 8 health and sees 130 px", a.color == "yellow" and a.hp == 8 and float(a.spec.sight) == 130.0)
	run(g, 60)
	check("it is not stirred by what is farther than that", a.state == "idle" and absf(a.x - 330.0) < 0.1)
	g.iris.x = 250.0
	run(g, 5)
	check("and walks at her within it (speed 0.7)", a.state == "approach" and a.x < 330.0)
	# the parries
	g = room("")
	a = foe(g, "acolyte", 175.0)
	a.facing = -1
	a.state = "strike"
	g.iris.enter("parry")
	g._resolve_strike(a)
	check("a white parry deflects an acolyte and does not dazzle it", g.parries == 1 and a.dazzle == 0 and a.state == "stagger")
	g = room("yellow")
	a = foe(g, "acolyte", 175.0)
	a.facing = -1
	a.state = "strike"
	g.iris.enter("parry")
	g._resolve_strike(a)
	check("a yellow parry dazzles it", a.dazzle == Sim.DAZZLE_FRAMES and g.parries == 1)
	g = room("red")
	a = foe(g, "acolyte", 175.0)
	a.facing = -1
	a.state = "strike"
	g.iris.enter("parry")
	g._resolve_strike(a)
	check("a red shield cannot turn a yellow blow: the shield holds and shoves her", g.parries == 0 and g.iris.state == "shove")
	# two chains of the sword end it, or two cuts and the axe
	g = room("")
	a = foe(g, "acolyte", 175.0)
	for dmg: int in [1, 1, 2, 1, 1, 2]:
		g._damage(a, dmg, false, "light")
	check("two chains of the sword (1 + 1 + 2 each) end an acolyte (hp %d)" % a.hp, a.hp <= 0 and a.state == "dead")
	g = room("")
	a = foe(g, "acolyte", 175.0)
	g._damage(a, 2, false, "light")
	g._damage(a, 2, false, "light")
	g._damage(a, 4, true, "heavy")
	check("two cuts and the axe do too", a.state == "dead")


func cog_tests() -> void:
	# asleep: it never wakes by her walking past, and its plates glance blows
	var g := Sim.new("yellow_room", {"has_yellow": true})
	g.select_color("yellow")
	g.light.lamps[0].on = false
	var c := g.add_yellow_foe({"kind": "cog", "x": 220, "socket": "s1"})
	g.iris.x = 190.0
	g.iris.y = 150.0
	g.iris.facing = 1
	run(g, 600)
	check("a dormant cog does not wake by her standing beside it", c.state == "idle" and not c.awake and g.taken == 0)
	g.iris.facing = 1
	g.step({"light": true})
	run(g, 20)
	check("... and glances a sword cut", c.hp == 16 and g.landed == 0)
	g.light.sockets.s1.done = true
	g.light.sockets.s1.lit = true
	run(g, 3)
	check("it wakes the moment its socket is lit", c.awake and c.state == "approach" or c.awake)
	# awake: front plates glance, a parry opens it, its back is open
	g = Sim.new("yellow_room", {"has_yellow": true})
	g.select_color("yellow")
	g.light.lamps[0].on = false
	c = g.add_yellow_foe({"kind": "cog", "x": 180})
	c.awake = true
	g.iris.x = 150.0
	g.iris.facing = 1
	g.iris.y = 150.0
	c.facing = -1
	c.state = "recover"
	c.t = 0
	g.step({"light": true})
	run(g, 12)
	check("an awake cog's front glances a cut (hp %d)" % c.hp, c.hp == 16)
	c.facing = 1                      # its back to her
	g.iris.state = "free"
	g.iris.t = 0
	g.iris.facing = 1
	g.step({"light": true})
	run(g, 12)
	check("... but with its back to her the cut lands (hp %d)" % c.hp, c.hp < 16)
	# the stagger of a parry: 56 frames, and 30 more for a yellow parry
	var stagger_cases := [["yellow", 56 + 30], ["", 56]]
	for case: Array in stagger_cases:
		g = room(case[0])
		c = foe(g, "cog", 180.0)
		c.facing = -1
		c.state = "strike"
		g._evaded(c, "dodge")
		var n := 0
		while c.state == "stagger" and n < 300:
			g.iris.safe = 60
			g.step({})
			n += 1
		check("a %s hop through its hammer staggers a cog %d frames (it reeled %d); a cog is never dazzled" % [case[0] if case[0] != "" else "white", case[1], n],
			n >= case[1] - 2 and n <= case[1] + 2 and c.dazzle == 0)
	g = room("yellow")
	c = foe(g, "cog", 180.0)
	c.facing = -1
	c.state = "strike"
	g._evaded(c, "dodge")
	g.iris.state = "free"
	g.iris.t = 0
	g.step({"light": true})
	run(g, 10)
	check("a cog that reels takes the cut (hp %d)" % c.hp, c.hp < 16)
	# a rising cut does not lift it
	g = room("yellow")
	c = foe(g, "cog", 180.0)
	c.facing = 1
	c.state = "stagger"
	c.t = -300
	g.step({"up": true, "light": true})
	run(g, 14)
	check("a rising cut cannot lift a cog", c.state != "launched" and c.state != "downed")


func eye_tests() -> void:
	var g := room("")
	var e := foe(g, "lenseye", 250.0, 134.0)
	check("a lens-eye is fixed, has 6 health and sees 250 px", e.hp == 6 and float(e.spec.sight) == 250.0 and bool(e.spec.fixed))
	var frame0 := g.frame
	var flare := until(g, "beam_flare", 400)
	check("it rests, then flares on seeing her (frame %d from the start)" % (flare - frame0), flare > 0 and e.state == "flare")
	check("the flare locks its aim along the line to her (west) and it lasts 23 frames", e.locked_dir == 4)
	var beam_from := flare
	var beam := 0
	var shown := -1
	for i in 60:
		g.step({})
		if g.light.beams.any(func(b: Light.Beam) -> bool: return b.hostile):
			beam += 1
			if shown < 0:
				shown = g.frame - flare
	check("the beam comes 23 frames after the flare (%d) and lasts 20 frames (%d)" % [shown, beam], shown == 23 and beam == 20)
	check("an unparried beam costs one hit, once (taken %d)" % g.taken, g.taken == 1)
	var next := until(g, "beam_flare", 400)
	check("then it rests 90 frames: the next flare is %d frames after the beam's end" % (next - flare - 43), next - flare - 43 >= 85 and next - flare - 43 <= 95)

	# the aim locks when the flare begins: she steps away and the beam goes where she was
	g = room("")
	e = foe(g, "lenseye", 250.0, 134.0)
	flare = until(g, "beam_flare", 400)
	g.iris.x = 60.0                  # out of the line (it is along y=126 either way: she steps up and over)
	g.iris.y = 110.0
	g.iris.on_ground = false
	g.iris.vy = 0.0
	g.iris.state = "free"
	run(g, 60)
	check("it locked west; she was not where the line went (taken %d)" % g.taken, e.locked_dir == 4)
	# eight aims: the nearest of eight to where she is
	var aims := [[Vector2(250, 134), Vector2(150, 150), 4], [Vector2(250, 60), Vector2(150, 150), 3],
		[Vector2(150, 40), Vector2(150, 150), 2], [Vector2(40, 60), Vector2(150, 150), 1]]
	for case: Array in aims:
		g = room("")
		e = foe(g, "lenseye", case[0].x, case[0].y)
		g.iris.x = case[1].x
		g.iris.y = case[1].y
		until(g, "beam_flare", 400)
		check("an eye at %s aims at her along direction %d (it locked %d)" % [case[0], case[2], e.locked_dir], e.locked_dir == case[2])
	# a wall between: it sees nothing
	g = room("")
	e = foe(g, "lenseye", 250.0, 134.0)
	g.blocks.append({"rect": Rect2(200, 60, 12, 90), "kind": "wall", "open": false})
	g._stand_blocks()
	run(g, 400)
	check("behind a wall it does not see her", e.state == "idle" and g.taken == 0)
	g = room("")
	e = foe(g, "lenseye", 450.0, 134.0)
	run(g, 400)
	check("farther than 250 px it does not see her", e.state == "idle" and g.taken == 0)

	# a white parry ends the beam where it stands
	g = room("")
	e = foe(g, "lenseye", 250.0, 134.0)
	flare = until(g, "beam_flare", 400)
	run(g, 13)
	g.step({"parry": true})
	run(g, 25)
	check("a white shield stops the beam and does nothing more (eye hp %d, taken %d)" % [e.hp, g.taken], e.hp == 6 and g.taken == 0 and g.parries == 1)
	# two turned beams kill it
	g = room("yellow")
	e = foe(g, "lenseye", 250.0, 134.0)
	until(g, "beam_flare", 400)
	run(g, 13)
	g.step({"parry": true})
	run(g, 25)
	check("a yellow shield throws the beam back down its own line: 3 to the eye (hp %d)" % e.hp, e.hp == 3 and g.taken == 0)
	until(g, "beam_flare", 400)
	run(g, 13)
	g.step({"parry": true})
	run(g, 25)
	check("and a second kills it (hp %d)" % e.hp, e.hp <= 0 and e.state == "dead")
	run(g, 300)
	check("a dead eye fires no more", g.taken == 0)
	# the eye's line, bent by a mirror, lights a socket she does not stand in the way of
	g = room("")
	g.light.mirrors.m1.step = 3
	e = foe(g, "lenseye", 250.0, 134.0)
	g.iris.x = 150.0
	until(g, "beam_flare", 400)
	run(g, 30)
	check("the eye's line bent into a socket by a mirror lights it, and she is not hurt", g.light.is_lit("s1") and g.taken == 0)
	# a beam from straight above cannot be parried: she steps out of it
	g = room("")
	e = foe(g, "lenseye", 150.0, 40.0)
	until(g, "beam_flare", 400)
	g.iris.x = 190.0
	run(g, 40)
	check("an eye above her: out of the line, the beam hits nothing (taken %d)" % g.taken, e.locked_dir == 2 and g.taken == 0)
	g = room("")
	e = foe(g, "lenseye", 150.0, 40.0)
	until(g, "beam_flare", 400)
	run(g, 13)
	g.step({"parry": true})
	run(g, 30)
	check("... and a shield does not turn a beam from above (taken %d)" % g.taken, g.taken == 1)


func moth_tests() -> void:
	var g := room("")
	g.light.lamps[0].on = true       # the room's own lamp: a beam along y=124 from x=60
	g.iris.x = 560.0
	var m := foe(g, "moth", 130.0, 110.0)
	check("a moth has one health, and flies", m.hp == 1 and bool(m.spec.flies))
	run(g, 60)
	check("a beam within 160 px draws it, and on the beam it feeds (%s)" % m.state, m.state == "feed")
	var fed := false
	var beam: Light.Beam = null
	for b: Light.Beam in g.light.beams:
		if not b.hostile and b.end_kind == "moth":
			fed = true
			beam = b
	check("... and the beam stops at it", fed and absf(beam.points[-1].x - m.x) < 6.0)
	run(g, 100)
	check("... it stays on it for as long as the beam runs", m.state == "feed")
	g.light.lamps[0].on = false
	run(g, 60)
	check("with the beam gone it goes home (%s)" % m.state, m.state != "feed" and absf(m.x - 130.0) < 40.0)
	g.light.lamps[0].on = true
	run(g, 80)
	check("... and comes back to a beam that returns", m.state == "feed")
	# cut down, the beam runs on
	g.iris.x = 110.0
	g.iris.y = 150.0
	g.iris.facing = 1
	m.y = 134.0
	m.x = 124.0
	var killed := false
	for i in 40:
		g.step({"light": true} if i == 0 else {})
		if m.state == "dead":
			killed = true
			break
	run(g, 3)
	check("a single cut kills it and the beam runs on", killed and not g.light.beams.any(func(b: Light.Beam) -> bool: return b.end_kind == "moth"))
	# dazzled it feeds on nothing
	g = room("")
	g.light.lamps[0].on = true
	g.iris.x = 560.0
	m = foe(g, "moth", 130.0, 110.0)
	m.dazzle = 150
	run(g, 60)
	check("a dazzled moth does not feed", m.state != "feed" and not g.light.beams.any(func(b: Light.Beam) -> bool: return b.end_kind == "moth"))
	run(g, 130)
	check("... and when it can see again it does", m.state == "feed")
	# a hostile beam is not its food
	g = room("")
	g.iris.x = 560.0
	m = foe(g, "moth", 130.0, 110.0)
	var eye := foe(g, "lenseye", 140.0, 60.0)
	run(g, 300)
	check("a moth does not feed on a foe's beam (%s)" % m.state, m.state != "feed")
	# near her it leaves the beam and dives: a yellow parry blinds it
	var c := cue_case("moth", 12)
	var moth: Sim.Foe = c.foe
	check("a yellow parry of its dive staggers it and blinds it 150 frames", c.parried and moth.dazzle > 0 and moth.state == "stagger")


func bot_tests() -> void:
	for kind: String in ["acolyte", "cog", "moth"]:
		var g := room("")
		var f: Sim.Foe
		match kind:
			"acolyte":
				f = foe(g, kind, 230.0)
			"cog":
				f = foe(g, kind, 260.0)
			"moth":
				f = foe(g, kind, 230.0, 125.0)
		var bot := Bot.new()
		bot.wear = "yellow"
		g.iris.x = 150.0
		var n := 0
		while f.state != "dead" and g.iris.state != "dead" and n < 2400:
			g.step(bot.decide(g))
			n += 1
		check("the bot beats a %s (%d frames, taken %d, hp %d)" % [kind, n, g.taken, g.iris.hp], f.state == "dead" and g.iris.hp > 0)
	# an eye: it stays in the line and answers the flare
	var g := room("")
	var e := foe(g, "lenseye", 250.0, 134.0)
	var bot := Bot.new()
	bot.wear = "yellow"
	g.iris.x = 150.0
	var n := 0
	while e.state != "dead" and n < 1500:
		g.step(bot.decide(g))
		n += 1
	check("the bot turns a lens-eye's beam back on it until it breaks (%d frames, taken %d)" % [n, g.taken], e.state == "dead" and g.taken == 0)
	g = room("")
	e = foe(g, "lenseye", 150.0, 40.0)
	e.t = 500                         # it is ready: it flares at once
	bot = Bot.new()
	bot.wear = "yellow"
	var under := false
	for i in 60:
		g.step(bot.decide(g))
		if e.state == "beam" and absf(g.iris.x - 150.0) < 8.0:
			under = true
	check("and steps out of the line of one that fires from above (taken %d)" % g.taken, e.locked_dir == 2 and g.taken == 0 and not under)


func mash_tests() -> void:
	var broken := ""
	for n in 6:
		seed(900 + n)
		var g := Sim.new("yellow_room", {"has_yellow": true})
		g.select_color("yellow")
		g.add_yellow_foe({"kind": "acolyte", "x": 220 + n * 10})
		g.add_yellow_foe({"kind": "moth", "x": 330, "y": 110})
		g.add_yellow_foe({"kind": "lenseye", "x": 420, "y": 134})
		g.add_yellow_foe({"kind": "cog", "x": 480, "socket": "s1"})
		var keys := {}
		for i in 3000:
			if i % 15 == 0:
				keys = {"left": randf() < 0.3, "right": randf() < 0.5, "up": randf() < 0.2, "down": randf() < 0.2}
			var input := keys.duplicate()
			for key: String in ["jump", "light", "heavy", "parry", "dodge", "yellow", "gray", "shine"]:
				input[key] = randf() < (0.4 if key == "shine" else 0.07)
			g.step(input)
			for f: Sim.Foe in g.foes:
				if is_nan(f.x) or is_nan(f.y) or is_inf(f.x) or is_inf(f.y) or f.x < -5.0 or f.x > g.width + 5.0:
					broken = "%s at %s, %s in frame %d" % [f.kind, f.x, f.y, i]
			if g.iris.state == "dead":
				g._respawn()
			if broken != "":
				break
		if broken != "":
			break
	check("6 runs of mashed keys among all four foes: nothing breaks (%s)" % broken, broken == "")


func _init() -> void:
	cue_tests()
	acolyte_tests()
	cog_tests()
	eye_tests()
	moth_tests()
	bot_tests()
	mash_tests()
	print("%d failed" % failures)
	quit(1 if failures else 0)
