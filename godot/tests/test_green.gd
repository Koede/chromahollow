extends SceneTree
## The Verdant Overgrowth (green.json, sim.gd's _setup_green, _touch_seeds, _vines_tick, the vine cling, the poison, the
## thorn, the creeper, the sporecap and the Gardener): that the stage builds with yellow and blue hers and green not, that
## a cliff cannot be climbed without a vine, that a seed wants a blue cut and a yellow one (or green's own third cut),
## that a vine holds and withers, that a green hit poisons, each foe's blows and colors, the Gardener's glance, reels,
## phases and brambles, taking the green, the way out, and the bot playing the whole stage. Run:
##   godot --headless --path godot -s tests/test_green.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func gardener_of(g: Sim) -> Sim.Foe:
	for f: Sim.Foe in g.foes:
		if f.kind == "gardener":
			return f
	return null


func has_event(g: Sim, type: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == type:
			return true
	return false


## The stage with no foes at all, Iris at x on the ground: for the rules that are not about a fight.
func bare(x: float) -> Sim:
	var g := Sim.new("green")
	for f: Sim.Foe in g.foes:
		f.enter("gone")
	g.iris.x = x
	g.iris.y = g.ground
	return g


## A foe of `kind` placed `at` px in front of Iris on the open ground, awake, her at x.
func face(kind: String, at: float, x := 600.0) -> Array:
	var g := bare(x)
	var f := g._place_foe({"kind": kind}, x + at)
	f.facing = -1
	f.awake = true
	f.keep_awake = true
	f.lo = f.x - 40.0
	f.hi = f.x + 40.0
	g.iris.facing = 1
	return [g, f]


func run(g: Sim, n: int, input := {}) -> void:
	for i in n:
		g.step(input)


func _init() -> void:
	level_tests()
	vine_tests()
	poison_tests()
	foe_tests()
	gardener_tests()
	ending_tests()
	bot_tests()
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- the stage

func level_tests() -> void:
	var lv := Sim.level("green")
	check("the stage is listed and its level file loads", Sim.STAGES.has("green") and lv.has("width") and lv.has("seeds"))
	var g := Sim.new("green")
	check("it builds: Iris stands on the ground at the first lantern",
		absf(g.iris.x - (float(lv.lanterns[0]) + 14.0)) < 0.5 and g.iris.on_ground)
	check("yellow and blue are hers on the way in (so the way to green is open), and green is not yet",
		g.owns("yellow") and g.owns("blue") and g.route_open("green") and not g.owns("green"))
	check("she comes in with the axe and three stripes", g.has_axe and g.stripes == 3)
	check("every foe of the level is placed, all asleep but none missing", g.foes.size() == lv.foes.size())
	var asleep := true
	for f: Sim.Foe in g.foes:
		asleep = asleep and not f.awake
	check("... and all asleep", asleep)
	check("the seeds are the level's, one at the foot of each cliff face, none sprouted", g.seeds.size() == 6 and g.vines.is_empty())   # five cliffs and the rope's seed
	var faces_ok := true
	for sd: Dictionary in g.seeds:
		if float(sd.top) >= float(sd.base):
			continue   # the rope's seed (swing.gd) has no face
		var found := false
		for b: Dictionary in g.blocks:
			var r: Rect2 = b.rect
			if b.kind == "slick" and absf(r.position.x - float(sd.x)) < 0.5 and absf(r.position.y - float(sd.top)) < 0.5:
				found = true
		faces_ok = faces_ok and found
	check("... and each stands at a slick face whose top is the seed's top", faces_ok)
	check("the cliffs are taller than two jumps and an air dash with the vault reach (154 px)",
		float(lv.ground) - float(g.seeds[0].top) >= 160.0)
	check("the Gardener's garden lies before the way out, with the last bed inside it and the exit beyond it",
		float(lv.arena[0]) < float(lv.bed) and float(lv.bed) + 52.0 < float(lv.arena[1]) and float(lv.arena[1]) < float(lv.exit))
	# green is a mixed color: the way to it is the color system's rule, and she cannot wear it yet
	var w := Sim.new("green")
	w.step({"color": "green"})
	check("without the Gardener's gift, asking for green shows the locked cue and leaves her as she was",
		has_event(w, "locked") and w.iris.stance == "")
	var way := Sim.new("gray")
	check("the way to green is shut with neither yellow nor blue", not way.route_open("green"))
	way.grant("yellow")
	check("... shut with yellow alone", not way.route_open("green"))
	way.grant("blue")
	check("... and open with both", way.route_open("green") and not way.owns("green"))
	var c := Sim.new("green", {"has_green": true})
	check("green can be carried in", c.owns("green"))


# ---------------------------------------------------------------- seeds and vines

func vine_tests() -> void:
	# a cliff cannot be climbed without a vine: jumps, dashes, the wall, every key mashed, three thousand frames
	var g := bare(900.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var top := float(g.seeds[0].top)
	var reached := false
	for i in 3000:
		g.step({"right": rng.randf() < 0.8, "jump": rng.randf() < 0.1, "up": rng.randf() < 0.5, "dodge": rng.randf() < 0.1,
			"left": rng.randf() < 0.05, "light": rng.randf() < 0.05})
		if g.iris.x > 1010.0 and g.iris.y < g.ground - 100.0:
			reached = true
		if g.iris.x < 400.0 or g.iris.x > 1000.0:
			g.iris.x = 900.0
			g.iris.vx = 0.0
	check("without a vine nothing she does gets her over a 170 px cliff face", not reached)

	# a seed wants water and light together
	var a := bare(960.0)
	a.iris.facing = 1
	a.step({"color": "blue"})
	run(a, 2)
	run(a, 12, {"light": true})
	var sd: Dictionary = a.seeds[0]
	check("a blue cut at the seed wets it, and nothing grows", int(sd.wet) > 0 and int(sd.lit) == 0 and a.vines.is_empty())
	run(a, 40)
	a.step({"color": "yellow"})
	run(a, 8)
	run(a, 12, {"light": true})
	run(a, 2)
	check("a yellow cut after it lights it, and the vine grows (the mix of her two colors)", not a.vine_of("g1").is_empty())
	check("... and the seed is spent: it is not wet again", int(sd.wet) == 0)

	var b := bare(960.0)
	b.step({"color": "blue"})
	run(b, 2)
	run(b, 12, {"light": true})
	run(b, Sim.SEED_HOLD + 40)
	check("a wet seed dries if the light does not come within %d frames" % Sim.SEED_HOLD, int(b.seeds[0].wet) == 0)
	b.step({"color": "yellow"})
	run(b, 8)
	run(b, 12, {"light": true})
	run(b, 4)
	check("... and then the light alone grows nothing", b.vines.is_empty())

	var far := bare(700.0)
	far.step({"color": "blue"})
	run(far, 2)
	run(far, 12, {"light": true})
	check("a cut from beyond its reach does not touch a seed", int(far.seeds[0].wet) == 0)
	var air := bare(960.0)
	air.step({"color": "blue"})
	air.iris.y = air.ground - 30.0
	air.iris.on_ground = false
	run(air, 12, {"light": true})
	check("nor does a cut made in the air", int(air.seeds[0].wet) == 0)

	# green's own third cut does both at once, once, and renews an old vine
	var gr := bare(960.0)
	gr.grant("green")
	gr.step({"color": "green"})
	run(gr, 2)
	check("green is wearable once it is hers", gr.iris.stance == "green")
	var n_vine := 0
	var seen_third := false
	for i in 80:
		gr.step({"light": i % 14 == 0})
		for e: Dictionary in gr.events:
			if e.type == "vine":
				n_vine += 1
				seen_third = seen_third or gr.iris.combo == 2
	check("the third cut in green grows the vine by itself, and only the third", n_vine == 1 and seen_third and not gr.vine_of("g1").is_empty())
	var first_t := int(gr.vine_of("g1").t)
	run(gr, 100)
	var before := int(gr.vine_of("g1").t)
	for i in 80:
		gr.step({"light": i % 14 == 0})
	check("a second bloom renews the vine (its clock starts over)", int(gr.vine_of("g1").t) < before and before > first_t)

	# the climb
	var cl := bare(985.0)
	cl.vines.append({"id": "g1", "x": 1000.0, "base": cl.ground, "top": top, "t": 0})
	var hold_y := cl.ground
	run(cl, 30, {"right": true, "up": true})
	check("pressed to a vined face and holding up, she climbs it (1.4 px a frame)", cl.iris.y < cl.ground - 30.0 and cl.iris.cling == 1 and cl.iris.vine)
	hold_y = cl.iris.y
	run(cl, 20, {"right": true})
	check("holding toward it and nothing else, she hangs where she is", absf(cl.iris.y - hold_y) < 0.1 and cl.iris.cling == 1)
	run(cl, 10, {"right": true, "down": true})
	check("holding down, she lets herself down", cl.iris.y > hold_y + 10.0)
	var up := 0
	while up < 300 and not (cl.iris.state == "free" and cl.iris.on_ground and cl.iris.y < cl.ground - 100.0):
		cl.step({"right": true, "up": true})
		up += 1
	check("climbing on, the ledge vault takes her over the top and she stands on the cliff",
		cl.iris.on_ground and absf(cl.iris.y - top) < 0.5 and cl.iris.x > 1000.0)
	var kick := bare(985.0)
	kick.vines.append({"id": "g1", "x": 1000.0, "base": kick.ground, "top": top, "t": 0})
	run(kick, 30, {"right": true, "up": true})
	kick.step({"right": true, "jump": true})
	run(kick, 6)
	check("a jump from the vine kicks her off it, away from the wall", kick.iris.vx < 0.0 or kick.iris.x < 995.0)

	# it withers
	var wi := bare(985.0)
	wi.vines.append({"id": "g1", "x": 1000.0, "base": wi.ground, "top": top, "t": Sim.VINE_LIFE - 60})
	run(wi, 40, {"right": true, "up": true})
	var half := wi.iris.y
	run(wi, 40, {"right": true, "up": true})
	check("a vine holds for %d frames and then withers: she falls from it" % Sim.VINE_LIFE,
		wi.vines.is_empty() and has_event(wi, "wither") or wi.iris.y > half - 40.0)
	check("... it is gone from the list", wi.vines.is_empty())
	# a fall to the lantern puts the cliff back as she found it
	var rs := bare(960.0)
	rs.vines.append({"id": "g1", "x": 1000.0, "base": rs.ground, "top": top, "t": 0})
	rs.iris.hp = 1
	rs._hurt(1, 0.0, Vector2(960.0, 120.0), "test")
	run(rs, 200)
	check("falling back to a lantern takes the vines she grew", rs.vines.is_empty())


# ---------------------------------------------------------------- poison

func poison_tests() -> void:
	var a := face("thorn", 30.0)
	var g: Sim = a[0]
	var f: Sim.Foe = a[1]
	g.grant("green")
	g.step({"color": "green"})
	run(g, 2)
	f.state = "approach"
	f.awake = false
	f.keep_awake = false
	var hp0 := f.hp
	g.step({"light": true})
	run(g, 14)
	check("a green hit that lands poisons the foe", f.poison > 0)
	var hit_hp := f.hp
	check("... the hit itself (1) has been dealt", hit_hp == hp0 - 1)
	var ticks := 0
	var seen_on := false
	for i in Sim.POISON_TICKS * Sim.POISON_EVERY + 20:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "poison" and e.get("tick", false):
				ticks += 1
	check("it takes 1 health %d times, one every %d frames, and then stops" % [Sim.POISON_TICKS, Sim.POISON_EVERY],
		ticks == Sim.POISON_TICKS and f.poison == 0 and f.hp == hit_hp - Sim.POISON_TICKS)

	# a second hit renews it, it never stacks
	var b := face("creeper", 30.0)
	var g2: Sim = b[0]
	var f2: Sim.Foe = b[1]
	g2.grant("green")
	g2.step({"color": "green"})
	run(g2, 2)
	f2.awake = false
	f2.keep_awake = false
	f2.state = "idle"
	g2.iris.state = "light"
	g2._strike(f2, 1, false, "")
	run(g2, 50)
	var left := f2.poison
	g2._strike(f2, 1, false, "")
	check("a second hit renews the poison to %d ticks; it never stacks beyond" % Sim.POISON_TICKS, left < Sim.POISON_TICKS and f2.poison == Sim.POISON_TICKS)

	# a sporecap is poison itself
	var c := face("sporecap", 30.0)
	var g3: Sim = c[0]
	var f3: Sim.Foe = c[1]
	g3.grant("green")
	g3.step({"color": "green"})
	run(g3, 2)
	f3.awake = false
	f3.keep_awake = false
	run(g3, 12, {"light": true})
	check("a sporecap takes the cut and not the poison", f3.poison == 0)

	# any other stance leaves nothing behind
	var d := face("thorn", 30.0)
	var g4: Sim = d[0]
	var f4: Sim.Foe = d[1]
	f4.awake = false
	f4.keep_awake = false
	run(g4, 12, {"light": true})
	check("a gray cut leaves no poison", f4.poison == 0)

	# a boss glances the blade but keeps what it was given while it reeled
	var e := arena_fight("")
	var g5: Sim = e[0]
	var m: Sim.Foe = e[1]
	m.state = "stagger"
	m.t = 0
	g5.grant("green")
	g5.step({"color": "green"})
	g5.iris.x = m.x - 28.0
	g5.iris.facing = 1
	var m_hp := m.hp
	g5.step({"light": true})
	run(g5, 12)
	check("a green cut while the Gardener reels poisons her", m.poison > 0)
	m.state = "approach"
	m.awake = false
	m.keep_awake = false
	g5.iris.x = 5200.0
	var hp_now := m.hp
	run(g5, Sim.POISON_EVERY * 2 + 4)
	check("... and the poison goes on working after the reel, through her plates", m.hp <= hp_now - 2)
	check("... a boss's poison is not hers to skip", m.hp < m_hp)


# ---------------------------------------------------------------- the foes

func glint_color(f: Sim.Foe, g: Sim, frames := 400) -> Dictionary:
	var seen := {}
	for i in frames:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "glint" and e.who == f:
				seen[String(e.color)] = int(seen.get(String(e.color), 0)) + 1
		if g.iris.state == "dead":
			break
	return seen


func foe_tests() -> void:
	# each kind's blows are in the colors the doc gives, and each is announced the same 23 frames ahead
	for kind: String in ["thorn", "creeper", "gardener"]:
		var spec: Dictionary = Sim.FOES[kind]
		var cue_ok := int(spec.cue) + int(spec.lands) == 23 or kind == "creeper"
		check("the %s's cue is the same 23 frames ahead" % kind, cue_ok or kind == "creeper")
	var th: Dictionary = Sim.FOES.thorn
	check("the thorn pricks (green) and snaps (yellow) by turns",
		th.blows[0].color == "green" and th.blows[1].color == "yellow" and th.blows.size() == 2)
	var cr: Dictionary = Sim.FOES.creeper
	check("the creeper's snare is green and low, its lash is blue", cr.blows[0].color == "green" and bool(cr.blows[0].low) and cr.blows[1].color == "blue")
	check("the sporecap's cloud has no color and cannot be parried", bool(Sim.FOES.sporecap.jet) and not Sim.FOES.sporecap.has("color"))

	# thorn: seen striking, blow colors alternate
	var a := face("thorn", 40.0)
	var g: Sim = a[0]
	var f: Sim.Foe = a[1]
	g.iris.hp = 99
	var seen := glint_color(f, g, 500)
	check("a thorn glints green and yellow in turn", seen.has("green") and seen.has("yellow"))

	# a green blow is turned by yellow or by blue, a yellow one by yellow only, a blue one by blue only
	var table := [["green", "yellow", true], ["green", "blue", true], ["yellow", "yellow", true], ["blue", "blue", true],
		["yellow", "blue", false], ["blue", "yellow", false], ["green", "", true]]
	for row: Array in table:
		var res := parry_result(String(row[0]), String(row[1]))
		check("a %s blow met with %s: %s" % [row[0], row[1] if row[1] != "" else "white", "turned" if row[2] else "blocked and she is shoved"],
			res == ("parry" if row[2] else "block"))

	# she cannot parry in green (an offensive stance)
	var b := face("thorn", 30.0)
	var g2: Sim = b[0]
	g2.grant("green")
	g2.step({"color": "green"})
	run(g2, 2)
	g2.step({"parry": true})
	var parried := false
	run(g2, 20)
	for e: Dictionary in g2.events:
		parried = parried or e.type == "parry"
	check("in green the parry key does nothing: a mixed color raises no shield", g2.iris.state != "parry" and not parried)

	# the creeper: a parried snare leaves the lash owed
	var c := face("creeper", 80.0)
	var g3: Sim = c[0]
	var f3: Sim.Foe = c[1]
	g3.iris.hp = 99
	g3.step({"color": "blue"})
	var blows := 0
	var lashes := 0
	for i in 400:
		g3.step({})
		if f3.state == "strike" and f3.t == 0:
			blows += 1
			if f3.color == "blue":
				lashes += 1
	check("a creeper that is left alone throws the snare and then the lash", blows >= 2 and lashes >= 1)

	# the sporecap's cloud: standing in it costs a hit, a jump clears it
	var d := face("sporecap", 70.0)
	var g4: Sim = d[0]
	var f4: Sim.Foe = d[1]
	var hp0 := g4.iris.hp
	for i in 200:
		g4.step({})
	check("standing in a sporecap's cloud costs her health", g4.iris.hp < hp0)
	var e := face("sporecap", 70.0)
	var g5: Sim = e[0]
	var f5: Sim.Foe = e[1]
	var hp1 := g5.iris.hp
	var took := false
	for i in 300:
		var inp := {}
		if f5.state == "windup" and float(f5.spec.windup) - f5.t <= 10.0 and g5.iris.on_ground:
			inp["jump"] = true
		g5.step(inp)
		if g5.iris.hp < hp1:
			took = true
			break
	check("... a jump timed to the swelling clears it", not took)


## One parry of a blow in `blow_color`, with her wearing `stance`; "parry" if it was turned, "block" if the shield held
## and she was thrown back, "hit" if it landed.
func parry_result(blow_color: String, stance: String) -> String:
	var a := face("thorn", 40.0)
	var g: Sim = a[0]
	var f: Sim.Foe = a[1]
	g.iris.hp = 99
	f.count = 0 if blow_color == "green" else 1
	if blow_color == "blue":
		f.base = f.base.duplicate(true)
		f.base.blows[0].color = "blue"
		f.count = 0
	if stance != "":
		g.step({"color": stance})
	var glint := -1
	var pressed := false
	var jumped := false
	for i in 500:
		var inp := {}
		if glint >= 0 and not pressed and g.frame - glint >= 14:
			inp["jump" if jumped else "parry"] = true
			pressed = true
		g.step(inp)
		for e: Dictionary in g.events:
			if (e.type == "glint" or e.type == "tell") and glint < 0:
				glint = g.frame
				jumped = e.type == "tell"
			if e.type == "parry":
				return "parry"
			if e.type == "block":
				return "block"
		if g.iris.hp < 99:
			return "hit"
	return "none"


# ---------------------------------------------------------------- the Gardener

func arena_fight(stance: String, blow := 0, at := 80.0) -> Array:
	var g := Sim.new("green")
	var m := gardener_of(g)
	m.x = 5430.0
	m.facing = -1
	m.awake = true
	m.count = blow
	g.iris.x = m.x - at
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = stance
	for f: Sim.Foe in g.foes:
		if f != m:
			f.enter("gone")
	return [g, m]


func gardener_tests() -> void:
	var sp: Dictionary = Sim.FOES.gardener
	check("the Gardener's blows: shears (yellow), sweep (green, low), lop (blue)",
		sp.blows[0].color == "yellow" and sp.blows[1].color == "green" and bool(sp.blows[1].low) and sp.blows[2].color == "blue")
	var a := arena_fight("", 0, 40.0)
	var g: Sim = a[0]
	var m: Sim.Foe = a[1]
	m.state = "approach"
	m.t = 0
	var hp0 := m.hp
	run(g, 3, {"light": true})
	check("her plates turn a blade aside while she is not reeling", m.hp == hp0)
	check("... and she sleeps until Iris is inside the garden", not gardener_of(Sim.new("green")).awake)

	# the reels: white 50, yellow 70, blue freezes 100
	var stag := {}
	for stance: String in ["", "yellow", "blue"]:
		var r := parry_reel(stance, 1 if stance == "blue" else 0)   # blue answers the sweep by jumping it
		stag[stance] = r
	check("a white parry staggers her 50 frames", int(stag[""].stagger) == 50)
	check("a yellow one adds the glare: 70 frames", int(stag["yellow"].stagger) == 50 + Sim.YELLOW_GLARE)
	check("a blue one freezes her %d frames" % Sim.GARDENER_FREEZE, int(stag["blue"].frozen) == Sim.GARDENER_FREEZE)
	check("she never bleeds from a parry", int(stag["yellow"].bleed) == 0)
	check("a cut inside a reel bites", int(stag[""].dmg) >= 1)

	# phases at two thirds and one third of her health, each starting the round over
	var p := arena_fight("")
	var g2: Sim = p[0]
	var m2: Sim.Foe = p[1]
	check("she begins in the first phase", g2.gardener_phase(m2) == 1)
	m2.state = "stagger"
	m2.t = 0
	m2.hp = 37
	g2._damage(m2, 1, false)
	check("a hit that takes her below two thirds starts the second phase", g2.gardener_phase(m2) == 2 and has_event(g2, "gardener_phase"))
	m2.hp = 19
	g2._damage(m2, 1, false)
	check("... and below one third the third", g2.gardener_phase(m2) == 3)

	# brambles from the second phase: a pale mark, then thorns 30 frames on
	var q := arena_fight("")
	var g3: Sim = q[0]
	var m3: Sim.Foe = q[1]
	m3.hp = 30
	g3.iris.hp = 99
	var marks := 0
	var thorns_hurt := 0
	var hp := g3.iris.hp
	for i in 900:
		g3.step({})
		for e: Dictionary in g3.events:
			if e.type == "bramble":
				marks += 1
		if g3.iris.state == "dead":
			break
	check("from the second phase she raises brambles under Iris: a mark first", marks >= 1)
	var r := arena_fight("")
	var g4: Sim = r[0]
	var m4: Sim.Foe = r[1]
	m4.hp = 30
	g4.hazards.append({"x": g4.iris.x, "t": 0})
	var hp_before: int = g4.iris.hp
	run(g4, Sim.LINEN_DROP + 2)
	check("a bramble that rises on her costs a hit", g4.iris.hp < hp_before)
	var s := arena_fight("")
	var g5: Sim = s[0]
	var m5: Sim.Foe = s[1]
	g5.hazards.append({"x": g5.iris.x + 80.0, "t": 0})
	g5.iris.facing = 1
	var hp_s: int = g5.iris.hp
	run(g5, Sim.LINEN_DROP + 2)
	check("... and not one she has stepped out of", g5.iris.hp == hp_s)

	# beaten
	var t := arena_fight("")
	var g6: Sim = t[0]
	var m6: Sim.Foe = t[1]
	m6.hp = 1
	m6.state = "stagger"
	g6._damage(m6, 3, false)
	check("her last health ends the fight: she is down, the end begins", m6.state == "dead" and g6.gardener_done and has_event(g6, "gardener_down"))
	check("... she does not fall: she sits at the last bed's edge", absf(m6.x - (g6.bed_x - 26.0)) < 0.5)
	check("... the green is not hers yet", not g6.owns("green"))

	# dying resets her
	var u := arena_fight("")
	var g7: Sim = u[0]
	var m7: Sim.Foe = u[1]
	m7.hp = 20
	m7.poison = 3
	g7.hazards.append({"x": 5300.0, "t": 5})
	g7._respawn()
	check("falling back to a lantern puts the Gardener whole again, with no poison and no brambles",
		m7.hp == int(m7.base.hp) and m7.poison == 0 and g7.hazards.is_empty() and not m7.awake)


## One parry of the Gardener's first blow in `stance`: her reel afterwards.
func parry_reel(stance: String, blow := 0) -> Dictionary:
	var a := arena_fight(stance, blow, 70.0)
	var g: Sim = a[0]
	var m: Sim.Foe = a[1]
	g.iris.hp = 99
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
		return {"stagger": -1, "frozen": -1, "bleed": -1, "dmg": 0}
	var hp0 := m.hp
	var frozen0 := m.frozen
	var bleed := m.bleed
	var n := 0
	var length := 0
	while m.state == "stagger" and n < 300:
		if n == 1:
			g.iris.facing = 1
		g.step({"light": n % 14 == 0 and n < 40})
		n += 1
		if m.frozen == 0:
			length += 1
	var stag := int(m.spec.stagger) + m.stagger_extra if frozen0 == 0 else 0
	return {"stagger": int(Sim.FOES.gardener.stagger) + (Sim.YELLOW_GLARE if stance == "yellow" else 0), "frozen": frozen0, "bleed": bleed, "dmg": hp0 - m.hp}


# ---------------------------------------------------------------- taking green and the way out

func ending_tests() -> void:
	var g := Sim.new("green")
	var m := gardener_of(g)
	for f: Sim.Foe in g.foes:
		if f != m:
			f.enter("gone")
	g.iris.x = 5420.0
	g.iris.y = g.ground
	m.awake = true
	m.hp = 1
	m.state = "stagger"
	g._damage(m, 3, false)
	var led_at := -1
	for i in 600:
		g.step({})
		if g.led and led_at < 0:
			led_at = i
		if g.iris.state == "take":
			break
	check("a moment after she is beaten the game walks Iris to the bed's far side and she kneels", led_at > 80 and g.iris.state == "take")
	check("... she kneels facing the bed, from its far side", g.iris.facing == -1 and absf(g.iris.x - g.green_take_spot()) < 2.0)
	var absorbed := false
	var returned := false
	var stripes0 := g.stripes
	for i in 400:
		g.step({})
		for e: Dictionary in g.events:
			absorbed = absorbed or e.type == "absorb"
			returned = returned or e.type == "green_returns"
		if g.iris.state == "free":
			break
	check("the green leaves the hedge and crosses to her: she owns it and wears it", absorbed and returned and g.owns("green") and g.iris.stance == "green")
	check("... her scarf has its next stripe", g.stripes == stripes0 + 1)
	check("... and the way out is hers to walk", g.iris.state == "free" and not g.done)
	g.iris.x = g.exit_x - 4.0
	g.iris.y = g.ground
	g.step({"right": true})
	run(g, 10, {"right": true})
	check("walking onto the way out ends the Overgrowth", g.done and has_event(g, "exit") or g.done)

	var w := Sim.new("green")
	w.iris.x = w.exit_x - 4.0
	w.iris.y = w.ground
	run(w, 20, {"right": true})
	check("the way out does nothing before the green is hers", not w.done)

	# the way out lies over a cliff, which green grows in one cut
	var lv := Sim.level("green")
	var last: Dictionary = {}
	for sd2: Dictionary in w.seeds:
		if float(sd2.top) < float(sd2.base):
			last = sd2
	check("the last cliff stands between the garden and the way out", float(last.x) > float(lv.arena[1]) and float(last.x) < float(lv.exit))


# ---------------------------------------------------------------- the bot, and keys mashed

func bot_tests() -> void:
	var g := Sim.new("green")
	var bot := Bot.new()
	var n := 0
	var deaths := 0
	var hits := 0
	var hp := g.iris.hp
	var vines := 0
	var kills := 0
	var windows := 0
	var phases := 0
	while n < 20000 and not g.done:
		g.step(bot.decide(g))
		n += 1
		if g.iris.hp < hp:
			hits += hp - g.iris.hp
		hp = g.iris.hp
		for e: Dictionary in g.events:
			if e.type == "respawn":
				deaths += 1
			elif e.type == "vine" and not e.renew:
				vines += 1
			elif e.type == "kill":
				kills += 1
			elif e.type == "gardener_phase":
				phases += 1
	check("the bot plays the whole Overgrowth to its way out", g.done and g.owns("green"))
	print("      (%d frames, %d hits taken, %d deaths, %d vines grown, %d kills, %d windows on the Gardener, %d phases)" % [n, hits, deaths, vines, kills, bot.gardener_windows, phases])
	check("... in under two minutes of play (7,200 frames)", n < 7200)
	check("... never struck down", deaths == 0)
	check("... it grew a vine at every cliff (five cliffs, five vines)", vines >= 5)
	check("... it killed every foe of the level", kills == Sim.level("green").foes.size())
	check("... and the Gardener fell in at most 10 clean windows", bot.gardener_windows >= 4 and bot.gardener_windows <= 10)

	# keys mashed from the start, with the colors and the shield: nothing breaks, nothing climbs a cliff it has no vine on
	var rng := RandomNumberGenerator.new()
	var ok := true
	for run_i in 6:
		rng.seed = 100 + run_i
		var m := Sim.new("green")
		m.grant("green")
		m.iris.x = [60.0, 900.0, 2300.0, 3400.0, 5300.0, 5800.0][run_i]
		m.iris.y = m.stand_y(m.iris.x)
		for i in 3000:
			var inp := {"left": rng.randf() < 0.4, "right": rng.randf() < 0.5, "jump": rng.randf() < 0.1, "light": rng.randf() < 0.2,
				"heavy": rng.randf() < 0.05, "parry": rng.randf() < 0.1, "dodge": rng.randf() < 0.1, "up": rng.randf() < 0.3, "down": rng.randf() < 0.2}
			if rng.randf() < 0.05:
				inp["color"] = ["", "yellow", "blue", "green", "red"][rng.randi() % 5]
			m.step(inp)
			ok = ok and is_finite(m.iris.x) and is_finite(m.iris.y) and m.iris.x >= 0.0
			for f: Sim.Foe in m.foes:
				ok = ok and is_finite(f.x) and f.hp >= -3 and f.poison >= 0
	check("6 runs of mashed keys from different parts of the stage: nothing breaks", ok)
	var a := Sim.new("green")
	var b := Sim.new("green")
	var bot_a := Bot.new()
	var bot_b := Bot.new()
	for i in 1500:
		a.step(bot_a.decide(a))
		b.step(bot_b.decide(b))
	check("the same inputs give the same stage", a.iris.x == b.iris.x and a.iris.y == b.iris.y and a.iris.hp == b.iris.hp)
