extends SceneTree
## The last keeper and the endings (finale.gd, companion.gd, hub.gd's gate, FOES["chromarch"], final.json): its phases follow the
## colors she owns, its blows and reels, the floor it cannot be killed below, the last phase (keep or release), every ending
## (bloom, true, dawn, ash, keeper), the hidden eye, the companion and the yard that opens the hall. A scripted player
## (parry on the cue in the phase's color, cut in the reel) plays the whole fight.
## Run: godot --headless --path godot -s tests/test_finale.gd

const Sim := preload("res://sim.gd")
const Finale := preload("res://finale.gd")
const Colors := preload("res://colors.gd")

const ALL := ["red", "yellow", "blue", "orange", "green", "purple", "vermilion", "amber", "lime", "teal", "indigo", "magenta"]

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func hall(owned: Array, extra := {}) -> Sim:
	var carry := {"owned": owned, "has_axe": true}
	carry.merge(extra, true)
	return Sim.new("final", carry)


## Her next input against the keeper: face it, answer the blow in its color on the cue, cut in the reel, keep a little away.
func player(g: Sim, wear := true) -> Dictionary:
	var p := g.iris
	var k = g.finale.keeper
	var out := {}
	if p.state == "dead" or g.done:
		return out
	var toward := 1 if k.x >= p.x else -1
	var dist := absf(k.x - p.x)
	if wear and p.state == "free":
		var want := ""
		if k.color != "":
			want = k.color if Colors.is_primary(k.color) else String(Colors.primaries_of(k.color)[0])
		if want == "" or g.owns(want):
			out["color"] = want
	if k.state == "windup" or k.state == "again":
		var eta := float(k.spec.windup) - float(k.t) + float(k.spec.get("lands", 0))
		if p.state == "free":
			if p.facing != toward:
				out["right" if toward > 0 else "left"] = true
			elif eta <= 6.0 and dist < float(k.spec.reach) + 16.0:
				out["parry"] = true
			elif dist > float(k.spec.reach) - 14.0:
				out["right" if toward > 0 else "left"] = true
		return out
	if k.state == "stagger":
		if dist > 34.0 and p.state == "free":
			out["right" if toward > 0 else "left"] = true
		elif p.state == "free" and p.facing != toward:
			out["right" if toward > 0 else "left"] = true
		else:
			out["light"] = true
		return out
	if p.state == "free":
		if dist > 70.0:
			out["right" if toward > 0 else "left"] = true
		elif dist < 40.0:
			out["left" if toward > 0 else "right"] = true
		elif p.facing != toward:
			out["right" if toward > 0 else "left"] = true
	return out


## Plays the fight until the keeper stands (or she dies, or the frames run out). Returns what was seen.
func fight(g: Sim, limit := 20000, keep_hp := 0) -> Dictionary:
	var r := {"frames": 0, "phases": [], "begin": false, "stand": false, "taken0": g.taken, "glints": {}, "parries": 0, "dead": false}
	var k = g.finale.keeper
	g.iris.x = float(g.finale.arena[0]) + 60.0
	g.iris.y = g.ground
	var n := 0
	while n < limit:
		var inp := player(g)
		g.step(inp)
		n += 1
		if keep_hp > 0 and g.iris.hp > keep_hp:
			g.iris.hp = keep_hp
		for e: Dictionary in g.events:
			match e.type:
				"finale_begin":
					r.begin = true
				"finale_phase":
					r.phases.append(String(e.phase))
				"parry":
					r.parries += 1
				"glint":
					if e.get("who") == k:
						r.glints[String(e.color)] = int(r.glints.get(String(e.color), 0)) + 1
				"keeper_stands":
					r.stand = true
				"death":
					r.dead = true
		if r.stand or r.dead:
			break
	r.frames = n
	r.taken = g.taken - int(r.taken0)
	return r


func run(g: Sim, frames: int, input := {}) -> Dictionary:
	var seen := {}
	for i in frames:
		g.step(input)
		for e: Dictionary in g.events:
			seen[e.type] = int(seen.get(e.type, 0)) + 1
	return seen


func _init() -> void:
	# --- the rules that are only numbers ---
	check("a fight with no colors has one phase", Finale.phases_for([]) == ["gray"])
	check("red and blue give two more, in the order red, blue after yellow", Finale.phases_for(["blue", "red"]) == ["gray", "red", "blue"])
	check("all twelve: gray, six colors, the prism", Finale.phases_for(ALL).size() == 8 and Finale.phases_for(ALL)[-1] == "prism")
	check("a leaning color alone gives the prism after its parents' phases", Finale.phases_for(["red", "yellow", "orange", "vermilion"]) == ["gray", "red", "yellow", "orange", "prism"])
	check("health is a phase's worth a phase and one to stand on", Finale.total_hp(8) == 8 * Finale.HP_PER_PHASE + 1 and Finale.total_hp(1) == Finale.HP_PER_PHASE + 1)
	var ok_phase := true
	for n in [1, 3, 8]:
		var hp: int = Finale.total_hp(n)
		ok_phase = ok_phase and Finale.phase_at(hp, n) == 0 and Finale.phase_at(Finale.FLOOR_HP, n) == n - 1
		for i in n:
			ok_phase = ok_phase and Finale.phase_at(hp - i * Finale.HP_PER_PHASE, n) == i and Finale.phase_at(hp - (i + 1) * Finale.HP_PER_PHASE + 1, n) == i
	check("the phase follows the health, the last ending at the floor", ok_phase)
	check("every ending: release at full color is the bloom", Finale.ending_for("release", 12, false, false) == "bloom")
	check("... the secret true ending when the eye is open", Finale.ending_for("release", 12, true, false) == "true")
	check("... or when the companion is hers", Finale.ending_for("release", 12, false, true) == "true")
	check("... a secret without all the color is only what the color gave", Finale.ending_for("release", 7, true, true) == "dawn")
	check("some color is the partial one", Finale.ending_for("release", Finale.SOME, false, false) == "dawn" and Finale.ending_for("release", 11, false, false) == "dawn")
	check("a little is the bleak one", Finale.ending_for("release", 3, false, false) == "ash" and Finale.ending_for("release", 5, true, true) == "ash")
	check("keeping it is its own, however much she has", Finale.ending_for("keep", 12, true, true) == "keeper" and Finale.ending_for("keep", 0, false, false) == "keeper")

	# --- the hall ---
	var g := hall(ALL)
	var k: Sim.Foe = g.finale.keeper
	check("the stage loads with the last keeper in its hall", g.stage == "final" and k != null and k.kind == "chromarch" and g.arena.size() == 2)
	check("its spec is the finale's, a boss that glances every blade", k.spec.boss and k.base.blows.size() == 4)
	check("she owns what she carried in", g.owns("red") and g.owns("magenta") and Finale.kit_of(g).size() == 12)
	for i in 120:
		g.step({})
	check("it sleeps until she is in the hall", g.finale.mode == "idle" and k.state == "idle" and g.locked.x < 0.0)
	g.iris.x = float(g.arena[0]) + 20.0
	g.iris.y = g.ground
	for i in 10:
		g.step({})
	check("not yet at its threshold", g.finale.mode == "idle")
	g.iris.x = float(g.arena[0]) + Finale.BEGIN_X + 10.0
	var seen := run(g, 6)
	check("past the threshold the fight begins and holds her in", g.finale.mode == "fight" and g.locked.x >= 0.0 and seen.has("finale_begin"))
	check("it has a phase for every color and its health to match", g.finale.phases.size() == 8 and k.hp == Finale.total_hp(8) and g.finale.colors == 12)

	# its blows: colors by phase, every one glinting before it lands
	var glints := {}
	var g2 := hall(ALL)
	var res := fight(g2, 60000)
	check("the scripted player brings it to its last phase", res.stand and not res.dead)
	print("   frames %d, taken %d, parries %d, phases %s" % [res.frames, res.taken, res.parries, res.phases])
	check("it went through every phase in order", res.phases == ["red", "yellow", "blue", "orange", "green", "purple", "prism"])
	check("it wielded gray blows, and every color she has", res.glints.has("") and res.glints.has("red") and res.glints.has("blue") and res.glints.has("yellow") and res.glints.has("orange") and res.glints.has("green") and res.glints.has("purple"))
	check("the prism phase gave it the leaning colors as well", res.glints.has("vermilion") or res.glints.has("amber") or res.glints.has("lime") or res.glints.has("teal") or res.glints.has("indigo") or res.glints.has("magenta"))
	check("it stands at one health, arms down, and attacks no more", g2.finale.mode == "stand" and g2.finale.keeper.hp == 1 and g2.finale.keeper.state == "stand")
	var before := g2.taken
	var hold_seen := run(g2, 90)
	check("standing, it does no harm", g2.taken == before and not hold_seen.has("hurt"))

	# --- it is never killed by a blow, a bleed or a burn ---
	var g3 := hall(ALL)
	g3.iris.x = float(g3.arena[0]) + 60.0
	g3.iris.y = g3.ground
	run(g3, 10)
	var k3: Sim.Foe = g3.finale.keeper
	k3.hp = 3
	k3.bleed = 8
	k3.poison = 8
	k3.ember = 8
	run(g3, 900)
	check("bleed, poison and burn leave it standing at one", k3.hp == 1 and k3.state != "dead" and g3.finale.mode == "stand")

	# --- the phase's reel: the color it wields gives the longer one ---
	var longer := _reel_length(["red", "yellow", "blue"], "red", "red")
	var plain := _reel_length(["red", "yellow", "blue"], "red", "")
	print("   reel in its red phase: red parry %d, gray parry %d" % [longer, plain])
	check("in a colored phase the matching parry opens it longer than a gray one", longer > plain and plain > 0)

	# --- a fall does not undo what she has done ---
	var g4 := hall(["red", "blue", "yellow"])
	var r4 := fight(g4, 20000)
	check("a three-color fight has gray, red, yellow, blue", r4.phases == ["red", "yellow", "blue"])
	g4.iris.hp = 0
	g4.iris.enter("dead")
	run(g4, 5)
	check("(standing) dying in front of it does not start the fight again", g4.finale.mode == "stand" and g4.finale.keeper.hp == 1)
	var g5 := hall(["red", "blue", "yellow"])
	g5.iris.x = float(g5.arena[0]) + 60.0
	g5.iris.y = g5.ground
	run(g5, 30)
	g5.finale.keeper.hp -= Finale.HP_PER_PHASE + 2
	run(g5, 4)
	check("hurt, it is in its second phase", g5.finale.shown == 1)
	g5.iris.hp = 1
	g5._hurt(1, 0.0, g5.iris.position if false else Vector2(g5.iris.x, g5.iris.y), "test")
	for i in 600:
		g5.step({"retry": true, "jump": false})
		if g5.iris.state != "dead":
			break
	check("a fall puts the fight back as it was", g5.finale.mode == "idle" or g5.finale.mode == "fight")

	# --- the last phase: keep ---
	var gk := hall(ALL)
	fight(gk, 60000)
	gk.iris.x = gk.finale.keeper.x - 30.0
	gk.iris.facing = 1
	gk.iris.vx = 0.0
	var early := false
	for i in 20:
		gk.step({"light": true} if i % 12 == 0 else {})
		for e: Dictionary in gk.events:
			early = early or e.type == "keep"
	check("a cut still in the air as it stands is not a choice", not early and gk.finale.mode == "stand")
	run(gk, Finale.GRACE)
	var cut := false
	var kept := {}
	for i in 40:
		gk.step({"light": true} if i % 12 == 0 else {})
		for e: Dictionary in gk.events:
			cut = cut or e.type == "keep"
			kept[e.type] = 1
	check("a cut at it, standing, is the choice to keep", cut and gk.finale.choice == "keep" and gk.finale.mode == "keep")
	for i in Finale.KEEP_FRAMES + Finale.END_FRAMES + 20:
		gk.step({})
		for e: Dictionary in gk.events:
			kept[e.type] = 1
	check("it falls, unwilling, and the ending is the keeper's", kept.has("keeper_falls") and kept.has("keeper_ending") and gk.finale.ending == "keeper")
	check("the stage is over with every color still hers", gk.done and gk.owns("red") and gk.owns("magenta") and kept.has("ending"))

	# --- the last phase: release ---
	for case: Array in [["all twelve", ALL, false, false, "bloom"], ["all twelve, companion", ALL, false, true, "true"],
			["all twelve, hidden eye", ALL, true, false, "true"], ["six", ["red", "yellow", "blue", "orange", "green", "purple"], false, false, "dawn"],
			["the primaries", ["red", "yellow", "blue"], false, false, "ash"]]:
		var gr := _released(case[1], case[2], case[3])
		check("release with %s: the ending is %s" % [case[0], case[4]], gr.finale.ending == case[4] and gr.done)
		check("... and every color left her, red the last", gr.finale.released.size() == (case[1] as Array).size() and gr.finale.released[-1] == "red" and not gr.owns("red"))
	var g6 := hall(ALL)
	fight(g6, 60000)
	run(g6, 50)   # (the lunge and the cut she was in settle)
	g6.iris.x = g6.finale.keeper.x - 30.0
	g6.iris.facing = 1
	g6.iris.stance = "blue"
	var fresh := run(g6, Finale.RELEASE_HOLD / 2)
	check("not at once: it waits to see", g6.finale.mode == "stand" and fresh.has("release_hint"))
	g6.iris.x -= 90.0
	run(g6, Finale.RELEASE_HOLD)
	check("away from it nothing is released", g6.finale.mode == "stand")
	g6.iris.x = g6.finale.keeper.x - 30.0
	var begun := run(g6, Finale.RELEASE_HOLD + 4)
	check("beside it, still, long enough, she releases", g6.finale.mode == "release" and begun.has("release_begin"))
	var left := run(g6, Finale.RELEASE_GAP * 3)
	check("then the colors go, one at a time", left.get("color_leaves", 0) >= 2 and g6.finale.released.size() >= 2 and g6.finale.released[0] == "vermilion")
	check("what she wore is gone from her with it", g6.iris.stance == "" or g6.owns(g6.iris.stance))
	var cutting := false
	g6.iris.facing = 1
	for i in 30:
		g6.step({"light": true} if i % 10 == 0 else {})
		for e: Dictionary in g6.events:
			cutting = cutting or e.type == "keep"
	check("once begun it cannot be taken back: a cut no longer keeps it", not cutting and g6.finale.choice == "release")

	# --- it is a danger, and the eye at her limit ---
	var gd := hall(ALL)
	gd.iris.x = float(gd.arena[0]) + 60.0
	gd.iris.y = gd.ground
	run(gd, 6)
	gd.iris.x = gd.finale.keeper.x - 120.0
	var hurt := run(gd, 900)
	check("left alone with it she is hurt", hurt.get("hurt", 0) > 0 or gd.iris.state == "dead" or gd.iris.hp < Sim.MAX_HP)
	var ge := hall(["red", "blue", "yellow"])
	ge.iris.hp = 1
	var re := fight(ge, 60000, 1)
	check("reaching its last phase on her last health opens the hidden eye", re.stand and ge.finale.eye and ge.iris.hp == 1)
	var gn := hall(["red", "blue", "yellow"])
	var rn := fight(gn, 60000)
	check("with health to spare it stays shut", rn.stand and not gn.finale.eye)

	# --- the companion and the yard ---
	var hub := {"hub": true, "from": "", "owned": ["red"], "has_axe": true}
	var h := Sim.new("home", hub)
	check("the companion sits on the roof, unfound", h.companion.waiting() and not h.companion.found)
	h.iris.x = float(h.companion.spot.x) - 200.0
	h.iris.y = h.ground
	run(h, 300)
	check("far from it, it is not found", not h.companion.found)
	h.iris.x = float(h.companion.spot.x)
	h.iris.y = float(h.companion.spot.y)
	h.iris.vx = 0.0
	h.iris.on_ground = true
	var found := run(h, 30)
	check("not at once", not h.companion.found)
	found = run(h, 60)
	check("standing still beside it she finds it", h.companion.found and found.has("companion_found"))
	h.iris.x += 120.0
	run(h, 90)
	check("it follows, a little behind", h.companion.found and absf(h.companion.x - h.iris.x) < 160.0 and h.companion.x < h.iris.x + 1.0)
	var carried := Sim.new("final", {"owned": ALL, "has_axe": true, "companion": true})
	check("it travels in the carry to the last hall", carried.companion.found)
	check("the hall has no roof to find it on", not carried.companion.waiting())

	var yard := Sim.new("home", {"hub": true, "from": "", "owned": ["red", "blue", "yellow"], "has_axe": true})
	var gate: Dictionary = yard.hub.dep("sable_yard")
	check("the hub has the yard, a gate", not gate.is_empty() and gate.kind == "gate")
	yard.iris.x = float(gate.x)
	yard.iris.y = yard.ground
	yard.iris.on_ground = true
	var hush := run(yard, Sim.Hub.GATE_STAY - 20)
	check("standing in it the yard goes quiet, then the gray opens", hush.has("gate_hush") and hush.has("gate_open") and yard.depart == "")
	run(yard, 40)
	check("and then it takes her to the hall", yard.depart == "final" and yard.done and yard.depart_from == "sable_yard")
	var no := Sim.new("home", {"hub": true, "from": "", "owned": ["red", "blue"], "has_axe": true})
	no.iris.x = float(gate.x)
	no.iris.y = no.ground
	run(no, Sim.Hub.GATE_STAY + 60)
	check("without all three primaries the yard stays a yard", no.depart == "" and not no.done)
	var walking := Sim.new("home", {"hub": true, "from": "", "owned": ["red", "blue", "yellow"], "has_axe": true})
	walking.iris.x = float(gate.x)
	walking.iris.y = walking.ground
	for i in Sim.Hub.GATE_STAY * 3:
		walking.step({"right": i % 100 < 50, "left": i % 100 >= 50})
	check("walking about in it does not", walking.depart == "")

	quit(1 if failures > 0 else 0)


## The length of one reel (frames in "stagger") from a parry in `stance` in the first colored phase, with `kit`.
func _reel_length(kit: Array, phase_color: String, stance: String) -> int:
	var g := hall(kit)
	g.iris.x = float(g.arena[0]) + 60.0
	g.iris.y = g.ground
	run(g, 6)
	var k: Sim.Foe = g.finale.keeper
	k.hp = Finale.total_hp(g.finale.phases.size()) - Finale.HP_PER_PHASE   # the first colored phase
	run(g, 3)
	var glint := -1
	var pressed := false
	var parried := false
	for i in 900:
		var inp := {}
		if p_ok(g):
			inp["color"] = stance
		if glint >= 0 and not pressed and g.frame - glint >= 14:
			inp["parry"] = true
			pressed = true
		g.step(inp)
		k.x = k.x   # (it stays where it is)
		g.iris.x = k.x - 40.0
		for e: Dictionary in g.events:
			if e.type == "glint" and e.get("who") == k and glint < 0:
				glint = g.frame
			if e.type == "parry":
				parried = true
		if parried:
			break
	if not parried:
		return -1
	var n := 0
	for i in 400:
		g.step({})
		if k.state == "stagger":
			n += 1
		elif n > 0:
			break
	return n


func p_ok(g: Sim) -> bool:
	return g.iris.state == "free"


## A fight won and released: the Sim after the last color has gone and the ending has played out.
func _released(kit: Array, eye: bool, companion: bool) -> Sim:
	var g := hall(kit, {"companion": companion})
	fight(g, 60000)
	run(g, Finale.GRACE + 5)
	if eye:
		g.finale.eye = true
	g.iris.x = g.finale.keeper.x - 30.0
	g.iris.facing = 1
	g.iris.vx = 0.0
	var n := 0
	while not g.done and n < 6000:
		g.step({})
		n += 1
	return g
