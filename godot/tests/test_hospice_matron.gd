extends SceneTree
## The Matron (sim.gd, FOES["matron"], _matron_*): her blows and colors, the glance that turns everything aside but a
## reel, the window a parry opens (red 70, white 50, blue freezes her 100, 90 in the third phase), the slash that
## shatters her frozen, her three phases (stitch pairs, linen columns, a gurney, the lamp round, the dark), her reset,
## the door that opens when the cistern hardens, and the bot beating her by both routes. Slice 7 of the purple build
## plan. Run: godot --headless --path godot -s tests/test_hospice_matron.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func matron_of(g: Sim) -> Sim.Foe:
	for f: Sim.Foe in g.foes:
		if f.kind == "matron":
			return f
	return null


## The whole Hospice with Iris `at` px from the Matron, who is awake, in the arena.
func arena(stance: String, blow := 0, at := 50.0) -> Array:
	var g := Sim.new("purple")
	g.grant("purple")
	var m := matron_of(g)
	m.x = 11430.0
	m.facing = -1
	m.awake = true
	m.count = blow
	g.iris.x = m.x - at
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = stance
	return [g, m]


## Plays one parry with `first` and then `script` ([frames, input] pairs) and tells what the window dealt.
func window(first: String, blow: int, script: Array) -> Dictionary:
	var a := arena(first, blow, 80.0)
	var g: Sim = a[0]
	var m: Sim.Foe = a[1]
	var glint := -1
	var pressed := false
	var jumped := false
	var parried := false
	for i in 600:
		var inp := {}
		if glint >= 0 and not pressed and g.frame - glint >= 14:
			inp["jump" if jumped else "parry"] = true
			pressed = true
		g.step(inp)
		for e: Dictionary in g.events:
			if (e.type == "glint" or e.type == "tell") and glint < 0:
				glint = g.frame
				jumped = e.type == "tell"
			if e.type == "parry" or e.type == "evade":
				parried = true
		if parried:
			break
	if not parried:
		return {"ok": false}
	var hp0 := m.hp
	var frozen0 := m.frozen
	while not g.iris.on_ground:   # a blow she jumped leaves her in the air: she comes down first
		g.step({})
	for step: Array in script:
		for k in int(step[0]):
			g.step(step[1])
	var extra := 0
	while (m.state == "stagger" or m.frozen > 0) and extra < 200:
		g.step({})
		extra += 1
	return {"ok": true, "dmg": hp0 - m.hp, "frozen0": frozen0}


func chain(n: int, color := "") -> Array:
	var s := []
	if color != "":
		s.append([2, {"color": color}])
	for i in n:
		s.append([1, {"light": true}])
		s.append([8, {}])
	return s


## Bot against the Matron from the door of the Long Ward. Returns what happened, frame by frame.
func fight(plain: bool, limit := 6000) -> Dictionary:
	var g := Sim.new("purple")
	g.iris.x = 11190.0
	g.iris.y = g.ground
	g.grant("purple")
	var bot := Bot.new()
	bot.matron_plain = plain
	var m := matron_of(g)
	var r := {"frames": 0, "taken": 0, "parries": 0, "stitches": 0, "linen": 0, "dark_at": -1, "gurney_at": -1,
		"glint_in_freeze": 0, "lamp_phases": [], "phases": [], "stitch_gaps": [], "linen_phase": [], "down": false,
		"dark_phase": 0, "lamp_before_p3": false}
	var glints: Array = []
	var stitch_at := -1
	var pair_first := 0
	var n := 0
	while n < limit and m.state != "dead" and g.iris.state != "dead":
		var was_frozen := m.frozen > 0
		g.step(bot.decide(g))
		n += 1
		for e: Dictionary in g.events:
			match e.type:
				"parry", "evade":
					if e.get("foe") == "matron":
						r.parries += 1
				"stitch":
					r.stitches += 1
					stitch_at = n
				"linen":
					r.linen += 1
					r.linen_phase.append(g.matron_phase(m))
				"dark":
					r.dark_at = n
					r.dark_phase = g.matron_phase(m)
				"matron_phase":
					r.phases.append(int(e.phase))
				"matron_down":
					r.down = true
				"glint", "tell":
					if e.get("who") == m:
						glints.append(n)
						if was_frozen:
							r.glint_in_freeze += 1
						if String(e.get("color", "")) == "purple":
							r.lamp_phases.append(g.matron_phase(m))
						if stitch_at == -2:
							r.stitch_gaps.append(n - pair_first)
							stitch_at = -1
						elif stitch_at >= 0:
							pair_first = n
							stitch_at = -2
		if r.gurney_at < 0:
			for f: Sim.Foe in g.foes:
				if f.kind == "gurney" and f.x >= float(g.arena[0]) - 40.0 and f.state != "dead" and f.state != "gone":
					r.gurney_at = n
	r.frames = n
	r.taken = g.taken
	r.hp = m.hp
	r.iris = g.iris.state
	r.glints = glints
	return r


func _init() -> void:
	# --- her spec ---
	var g0 := Sim.new("purple")
	var m0 := matron_of(g0)
	check("the Hospice ends with the Matron in the Long Ward", m0 != null and m0.x > 11400.0)
	check("she has 60 health", m0.hp == 60)
	var blows: Array = Sim.FOES["matron"].blows
	check("three blows: thrust red, sweep blue, lamp purple",
		blows.size() == 3 and blows[0].color == "red" and blows[1].color == "blue" and blows[2].color == "purple")
	check("every blow has the 23-frame cue (cue 21 + lands 2)", int(Sim.FOES["matron"].cue) == 21 and int(Sim.FOES["matron"].lands) == 2)
	check("her three phases begin at 40 and 20 health",
		_phase(g0, m0, 41) == 1 and _phase(g0, m0, 40) == 2 and _phase(g0, m0, 21) == 2 and _phase(g0, m0, 20) == 3)
	check("a level key marks her arena", g0.arena.size() == 2 and g0.arena[0] < m0.x and m0.x < g0.arena[1])

	# --- she glances blows off ---
	var a := arena("", 0, 40.0)
	var g: Sim = a[0]
	var m: Sim.Foe = a[1]
	m.enter("idle")
	var hp := m.hp
	for i in 3:
		g.step({"light": true})
		for k in 10:
			g.step({})
	check("an idle Matron glances a gray chain off", m.hp == hp)

	# --- the window ---
	var red := window("red", 0, chain(3, "red"))
	var blue_red := window("blue", 1, chain(3, "red"))   # her sweep, jumped in blue
	var blue_blue := window("blue", 1, chain(3, "blue"))
	var white := window("", 0, chain(3, ""))
	var riposte := window("red", 0, [[1, {"light": true}], [30, {}]])
	var crush := window("red", 0, [[1, {"heavy": true}], [50, {}]])
	var jk := window("blue", 1, [[1, {"light": true}], [20, {}], [1, {"heavy": true}], [50, {}]])
	print("window damage: red ", red.get("dmg"), " blue+red ", blue_red.get("dmg"), " blue+blue ", blue_blue.get("dmg"),
		" white ", white.get("dmg"), " riposte ", riposte.get("dmg"), " crush ", crush.get("dmg"), " J+K ", jk.get("dmg"))
	check("a red parry staggers her 70 frames and a red chain deals 7", red.ok and red.dmg == 7 and red.frozen0 == 0)
	check("a blue parry freezes her for 100 frames", blue_red.ok and blue_red.frozen0 == 100)
	check("a red slash on the frozen Matron shatters her for 13 in one window", blue_red.dmg == 13)
	check("the same window without the swap to red deals only 6", blue_blue.dmg == 6)
	check("a white parry and a gray chain deal 6", white.dmg == 6)
	check("a lone riposte deals 3", riposte.dmg == 3)
	check("no other route reaches the shatter's 13", maxi(maxi(red.dmg, white.dmg), maxi(maxi(crush.dmg, jk.dmg), blue_blue.dmg)) <= 9)

	# --- the phases and what each adds ---
	var free := fight(false)
	var plain := fight(true)
	print("freeze route: ", _short(free))
	print("plain route:  ", _short(plain))
	check("the bot beats her by the freeze route, untouched", free.down and free.taken == 0 and free.iris != "dead")
	check("the bot beats her by the plain route, untouched", plain.down and plain.taken == 0 and plain.iris != "dead")
	check("the freeze route is the quicker one", free.frames * 10 <= plain.frames * 9)
	check("the freeze route needs fewer openings", free.parries < plain.parries)   # a jumped sweep opens her on either route
	check("she moves from phase 1 to 2 to 3", free.phases == [2, 3])
	check("linen columns fall only in the second and third phase", free.linen > 0 and not free.linen_phase.has(1))
	check("a gurney is pushed in during the second phase", free.gurney_at > 0)
	check("a stitch pair has its second blow soon after the first",
		plain.stitches > 0 and plain.stitch_gaps.size() > 0 and plain.stitch_gaps.all(func(x: int) -> bool: return x > 23 and x <= 90))
	check("the lamp round, the purple blow, is only in the third phase", free.lamp_phases.size() > 0 and free.lamp_phases.all(func(p: int) -> bool: return p == 3))
	check("the room darkens in the third phase", free.dark_at > 0 and free.dark_phase == 3)
	check("no new cue starts while she is frozen", free.glint_in_freeze == 0)

	# --- the end and the reset ---
	var e := arena("red", 0, 80.0)
	var ge: Sim = e[0]
	var me: Sim.Foe = e[1]
	me.hp = 10
	ge.dark = true
	ge.hazards.append({"x": 1.0, "t": 0})
	me.hp = 1
	ge._damage(me, 5, false)
	check("her death ends the dark, the linen and sets matron_done", me.state == "dead" and ge.matron_done and not ge.dark and ge.hazards.is_empty())
	var r := arena("red", 0, 80.0)
	var gr: Sim = r[0]
	var mr: Sim.Foe = r[1]
	mr.hp = 15
	mr.count = 5
	gr.dark = true
	gr.hazards.append({"x": 1.0, "t": 0})
	gr._respawn()
	check("she is whole again when Iris comes back", mr.hp == 60 and mr.count == 0 and not gr.dark and gr.hazards.is_empty())

	# --- the door ---
	var gd := Sim.new("purple")
	gd.grant("purple")
	check("the Long Ward's door is shut at the start", not gd.veins.gate_by_id("gD4").open)
	check("the cistern basin feeds the Rotunda's vessel", String(gd.veins.basin_by_id("C").vessel) == "VP")
	gd.veins._harden(gd.veins.basin_by_id("C"))
	for i in 3:
		gd.step({})
	check("the door lifts when the cistern hardens", gd.veins.gate_by_id("gD4").open)

	# --- a mash run ---
	var gm := Sim.new("purple")
	gm.iris.x = 11190.0
	gm.iris.y = gm.ground
	gm.grant("purple")
	var mm := matron_of(gm)
	var crash := false
	for i in 3000:
		var inp := {}
		match i % 7:
			0:
				inp["light"] = true
			1:
				inp["parry"] = true
			2:
				inp["heavy"] = true
			3:
				inp["color"] = ["red", "blue", "", "purple"][(i / 7) % 4]
			4:
				inp["right"] = true
			5:
				inp["jump"] = true
		gm.step(inp)
		if gm.iris.state == "dead":
			for k in 200:
				gm.step({})
				if gm.iris.state != "dead":
					break
		if mm.hp < 0 or mm.hp > 60:
			crash = true
	check("a mash of every button leaves her health in range", not crash)

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func _phase(g: Sim, m: Sim.Foe, hp: int) -> int:
	m.hp = hp
	var p := g.matron_phase(m)
	m.hp = 60
	return p


func _short(r: Dictionary) -> String:
	return "frames=%d taken=%d parries=%d phases=%s stitches=%d linen=%d gurney_at=%d dark_at=%d gaps=%s lamp=%s" % [
		r.frames, r.taken, r.parries, str(r.phases), r.stitches, r.linen, r.gurney_at, r.dark_at,
		str(r.stitch_gaps), str(r.lamp_phases)]
