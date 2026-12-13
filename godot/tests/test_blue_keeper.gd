extends SceneTree
## The Weeping Keeper (sim.gd, FOES["weeper"], _weeper_*), the water of its fight (the wave, the tears, the flood), the end of it
## (the arena drains, she kneels at the altar, the blue crosses to her eye, the cathedral drains) and the ferry out. Run:
## godot --headless --path godot -s tests/test_blue_keeper.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func keeper_of(g: Sim) -> Sim.Foe:
	for f: Sim.Foe in g.foes:
		if f.kind == "weeper":
			return f
	return null


func run(g: Sim, frames: int, input := {}) -> Dictionary:
	var seen := {}
	for i in frames:
		g.step(input)
		for e: Dictionary in g.events:
			seen[e.type] = int(seen.get(e.type, 0)) + 1
	return seen


## The Altar with the Keeper awake and Iris `at` px from it, in `stance`, `blow` the next blow it picks (0 slam, 1 wave, 2 tears).
func altar(stance: String, blow := 0, at := 70.0) -> Array:
	var g := Sim.new("blue")
	g.grant("blue")
	var w := keeper_of(g)
	w.x = 10120.0
	w.facing = -1
	w.awake = true
	w.count = blow
	g.iris.x = w.x - at
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = stance
	return [g, w]


## Steps until the foe's blow `lands` frames after its wind-up begins, returning how many frames the glint showed before the blow.
func slam_cue() -> void:
	var a := altar("blue", 0)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var glint := -1
	var landed := -1
	var hp := g.iris.hp
	for i in 400:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "glint" and e.who == w and glint < 0:
				glint = g.frame
			if e.type == "hurt" and landed < 0:
				landed = g.frame
		if landed >= 0:
			break
	check("slam: it glints CUE frames before the blow lands, and the blow is blue and costs two", glint > 0 and landed - glint == Sim.CUE and w.color == "blue" and g.iris.hp == hp - 2)


func glance() -> void:
	var a := altar("blue", 0, 40.0)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	w.state = "idle"
	var hp := w.hp
	for i in 6:
		g.step({"light": true})
		run(g, 14)
	check("glance: sword and axe turn off it while it is not reeling", w.hp == hp)
	g.step({"heavy": true})
	run(g, 60)
	check("glance: the axe too", w.hp == hp)


## One slam, parried in `stance` at the cue, then cuts until the window closes. Returns {frozen, hp lost, parried, block}.
func parried(stance: String) -> Dictionary:
	var a := altar(stance, 0, 66.0)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var hp := w.hp
	var ok := false
	var block := false
	for i in 200:
		if w.state == "windup" and w.t >= int(w.spec.windup) - 4:
			g.step({"parry": true})
			ok = true
			break
		g.step({})
	var frozen := 0
	var parry_seen := false
	for i in 24:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "parry":
				parry_seen = true
			if e.type == "block":
				block = true
		frozen = maxi(frozen, w.frozen)
	if parry_seen:
		# the window as the bot plays it: the riposte, then the chain in red, then the axe
		var bot := Bot.new()
		var n := 0
		while n < 300 and w.state == "stagger":
			g.step(bot.decide(g))
			n += 1
	return {"ok": ok, "frozen": frozen, "lost": hp - w.hp, "parried": parry_seen, "block": block, "state": w.state}


func parries() -> void:
	var blue := parried("blue")
	check("parry: a blue parry freezes it for 110 frames and opens it to the sword (%d off it)" % blue.lost, blue.parried and blue.frozen >= 100 and blue.lost >= 8)
	var white := parried("")
	check("parry: a white one staggers it and does not freeze it", white.parried and white.frozen == 0 and white.lost >= 1)
	check("parry: the freeze costs it more than the plain stagger", blue.lost > white.lost)
	var red := parried("red")
	check("parry: a red shield on a blue blow is thrown back and counts for nothing", red.block and not red.parried and red.lost == 0)


func wave_tests() -> void:
	var a := altar("blue", 1, 90.0)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var warn := -1
	var release := -1
	var hp := g.iris.hp
	for i in 300:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "warn" and warn < 0:
				warn = g.frame
			if e.type == "wave" and release < 0:
				release = g.frame
		if release >= 0:
			break
	check("wave: it lifts its arms CUE frames before the wave leaves it, and there is no glint to parry", warn > 0 and release - warn == Sim.CUE)
	check("wave: it runs along the floor toward her", g.tide_waves.size() == 1 and g.tide_waves[0].dir == -1)
	var seen := run(g, 60)
	check("wave: standing still, she is struck for one", g.iris.hp == hp - 1 and seen.has("wave_break"))
	# a jump clears it: taken a few frames after the warning, as the wave leaves the Keeper
	var b := altar("blue", 1, 90.0)
	var gb: Sim = b[0]
	var hpb := gb.iris.hp
	until_to(gb, func(h: Sim) -> bool:
		for e: Dictionary in h.events:
			if e.type == "warn":
				return true
		return false, 200)
	run(gb, Sim.CUE - 6)
	gb.step({"jump": true})
	var jumped := false
	for i in 60:
		gb.step({})
		jumped = jumped or not gb.iris.on_ground
	check("wave: a jump taken a few frames before it leaves the Keeper clears it", jumped and gb.iris.hp == hpb)
	# a blue cut freezes it, and it is a step
	var c := altar("blue", 1, 130.0)
	var gc: Sim = c[0]
	until_wave(gc)
	var n := 0
	while n < 80 and not (not gc.tide_waves.is_empty() and absf(gc.tide_waves[0].x - gc.iris.x) < 52.0):
		gc.step({})
		n += 1
	gc.step({"light": true})
	check("wave: a blue cut at it freezes it into a step", not gc.tide_waves.is_empty() and gc.tide_waves[0].frozen > 0)
	var xw: float = gc.tide_waves[0].x
	run(gc, 30)
	check("wave: the frozen wave stands where it was", absf(gc.tide_waves[0].x - xw) < 0.01)
	gc.iris.x = xw - 20.0
	gc.iris.y = gc.ground
	gc.iris.vx = 0.0
	run(gc, 3, {"right": true})
	gc.step({"jump": true})
	until_to(gc, func(h: Sim) -> bool: return h.iris.on_ground and h.iris.y < h.ground - 20.0, 60)
	check("wave: she can stand on the frozen wave", gc.iris.on_ground and gc.iris.y < gc.ground - 20.0 and absf(gc.iris.x - xw) < 20.0)
	run(gc, Sim.WAVE_LIFE + 10)
	check("wave: and it melts", gc.tide_waves.is_empty())


func until_wave(g: Sim) -> void:
	for i in 400:
		if not g.tide_waves.is_empty():
			return
		g.step({})


func until_to(g: Sim, cond: Callable, cap: int, input := {}) -> bool:
	for i in cap:
		if cond.call(g):
			return true
		g.step(input)
	return cond.call(g)


## The Altar in the second phase with the tears next (its round is slam, tears, wave, ...).
func tears_altar() -> Array:
	var a := altar("blue", 1, 90.0)
	a[1].hp = 50
	return a


func tears_tests() -> void:
	var a := tears_altar()
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var marked := -1
	var dropped := -1
	var xs := []
	for i in 400:
		g.step({})
		for e: Dictionary in g.events:
			if e.type == "tears_mark":
				if marked < 0:
					marked = g.frame
				xs.append(e.pos.x)
			if e.type == "tear" and dropped < 0 and e.pos.x > 9600.0:
				dropped = g.frame
		if dropped >= 0:
			break
	xs.sort()
	check("tears: marks stand on the floor TEARS_MARK frames before the first drop", marked > 0 and dropped - marked == Sim.TEARS_MARK)
	check("tears: five columns, one at her feet, the rest a stride apart", xs.size() == 5 and absf(xs[2] - g.iris.x) < 0.01 and absf(xs[3] - xs[2] - Sim.TEARS_STEP) < 0.01)
	var hp := g.iris.hp
	run(g, 60)
	check("tears: standing in a column she is struck", g.iris.hp == hp - 1)
	var b := tears_altar()
	var gb: Sim = b[0]
	var xb := 0.0
	until_to(gb, func(h: Sim) -> bool: return not h.tears.is_empty(), 300)
	xb = gb.iris.x + Sim.TEARS_STEP * 0.5
	var hpb := gb.iris.hp
	until_to(gb, func(h: Sim) -> bool: return h.iris.x >= xb, 30, {"right": true})
	run(gb, 60)
	check("tears: stepping into the gap beside it, she is not touched", gb.iris.hp == hpb and absf(gb.iris.x - xb) < 6.0)


func phases() -> void:
	var a := altar("blue", 0, 90.0)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	check("phases: three, at 50 and 25 health", w.hp == 76 and g.weeper_phase(w) == 1)
	w.hp = 50
	g._damage(w, 1, false)
	check("phases: below 50 it weeps tears, from a first slam", g.weeper_phase(w) == 2 and w.count == 0)
	w.hp = 25
	w.state = "stagger"
	g._damage(w, 1, false)
	check("phases: below 25 the arena floods and she wades", g.weeper_phase(w) == 3)
	g.step({})
	check("phases: the water stands on the floor and slows her", g.flooded and not g.water_at(10000.0).is_empty() and not g.water_at(10000.0).deep)
	var dry := altar("blue", 0, 90.0)
	var gd: Sim = dry[0]
	var wet := altar("blue", 0, 90.0)
	var gw: Sim = wet[0]
	gw._flood(true)
	run(gd, 20, {"left": true})
	run(gw, 20, {"left": true})
	check("phases: in the flood she is slower", (10030.0 - gw.iris.x) < (10030.0 - gd.iris.x) * 0.8)
	# the pattern: every phase starts over with a slam
	var seq := []
	var h := altar("blue", 0)
	var gh: Sim = h[0]
	var wh: Sim.Foe = h[1]
	wh.hp = 40
	for k in 6:
		gh._weeper_pick(wh)
		seq.append(String(wh.spec.name))
	check("phases: the second phase goes slam, tears, wave, slam, tears, wave", seq == ["slam", "tears", "wave", "slam", "tears", "wave"])


func reset() -> void:
	var a := altar("blue", 0, 90.0)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	w.hp = 20
	g._flood(true)
	g.tide_waves.append({"x": 10000.0, "dir": -1, "t": 0, "frozen": 0})
	g.iris.hp = 1
	g._hurt(1, 0.0, Vector2.ZERO, "test")
	run(g, Sim.DEAD_FRAMES + 4)
	check("reset: dying puts the Keeper, the flood and the waves back", w.hp == 76 and not g.flooded and g.tide_waves.is_empty() and w.count == 0 and g.iris.x < 9700.0)


func bot_fight() -> void:
	var g := Sim.new("blue")
	g.skip_to("altar")
	var bot := Bot.new()
	var w := keeper_of(g)
	var parries := 0
	for i in 8000:
		g.step(bot.decide(g))
		for e: Dictionary in g.events:
			if e.type == "parry" and e.foe == "weeper":
				parries += 1
		if g.weeper_done:
			break
	check("bot: it beats the Keeper untouched, by parries, jumps and steps", g.weeper_done and g.taken == 0 and parries >= 5 and bot.waves_jumped > 0 and bot.tears_dodged > 0)
	check("bot: the fight takes about half a minute to a minute (%d frames, %d parries)" % [g.frame, parries], g.frame > 1200 and g.frame < 3600)


func ending() -> void:
	var g := Sim.new("blue")
	g.skip_to("altar")
	g.iris.x = 10100.0
	var w := keeper_of(g)
	w.awake = true
	g._kill(w)
	check("ending: the Keeper's death is noted and nothing is hers yet", g.weeper_done and not g.drained and g.stripes == 1)
	var seen := run(g, 70)
	check("ending: the arena's water drains", seen.has("arena_drain") and not g.flooded)
	until_to(g, func(h: Sim) -> bool: return h.iris.state == "take", 300)
	check("ending: she is walked to the altar and kneels", g.iris.state == "take" and absf(g.iris.x - g.blue_take_spot()) < 4.0 and g.iris.facing == 1)
	var seen2 := run(g, Sim.TAKE_KNEEL + Sim.ABSORB_FRAMES + 2)
	check("ending: the blue leaves the veil and crosses to her eye; the scarf takes its second stripe",
		seen2.has("absorb") and seen2.has("blue_returns") and g.stripes == 2 and g.iris.stance == "blue" and g.drained)
	run(g, Sim.TAKE_RISE + 4)
	check("ending: she rises and the cathedral drains", g.iris.state == "free" and not seen2.is_empty())
	var well := g.basin("cistern")
	g.basin("font").top = 156.0
	run(g, 400)
	check("ending: every basin goes down to its bed and stays there", g.basin("font").dry and absf(float(g.basin("font").top) - float(g.basin("font").bed)) < 0.01)
	check("ending: the ferryman waits at the dock, and the stage is not over", g.ferryman_x > g.altar_x and not g.done)
	g.iris.x = g.exit_x - 40.0
	g.iris.y = g.ground
	until_to(g, func(h: Sim) -> bool: return h.done, 200, {"right": true})
	check("ending: at the dock the stage ends", g.done)
	# the dock does not end it before the blue is taken
	var e := Sim.new("blue")
	e.skip_to("altar")
	e.iris.x = e.exit_x - 40.0
	run(e, 200, {"right": true})
	check("ending: past a living Keeper the dock does nothing", not e.done)


func full_run() -> void:
	var g := Sim.new("blue")
	g.skip_to("altar")
	var bot := Bot.new()
	for i in 12000:
		g.step(bot.decide(g))
		if g.done:
			break
	check("run: the bot plays the Altar from its lantern to the dock, takes the blue and leaves (%d frames, %d hit)" % [g.frame, g.taken],
		g.done and g.drained and g.taken == 0 and g.stripes == 2)


func _init() -> void:
	slam_cue()
	glance()
	parries()
	wave_tests()
	tears_tests()
	phases()
	reset()
	bot_fight()
	ending()
	full_run()
	print("%d failed" % failures)
	quit(1 if failures else 0)
