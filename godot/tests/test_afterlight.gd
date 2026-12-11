extends SceneTree
## Taking the yellow and the Afterlight (design doc sections 8 and 9, build slice 8): the scene after the Keeper
## falls, the road east of the deck (the shine opens a gate, a Cog blocks the road, an eye's turned beam lights a
## lens), green's half-gate, the lamplighter and the way out, and the bot walking the lot.
## Run: godot --headless --path godot -s tests/test_afterlight.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0
var lv: Dictionary = Sim.level("yellow")
var arena: Array = lv.arena


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func _init() -> void:
	level_tests()
	take_tests()
	road_tests()
	eye_tests()
	green_tests()
	end_tests()
	mash_tests()
	print("")
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


## At the lantern beyond the deck's door, the Keeper down and the yellow hers (the beat "afterlight").
func after() -> Sim:
	var g := Sim.new("yellow")
	g.skip_to("afterlight")
	return g


func run(g: Sim, frames: int, input: Dictionary = {}) -> Array:
	var out := []
	for i in frames:
		g.step(input)
		for e: Dictionary in g.events:
			out.append(e)
	return out


func count(log: Array, type: String, key := "", value: Variant = null) -> int:
	var n := 0
	for e: Dictionary in log:
		if e.type == type and (key == "" or e.get(key) == value):
			n += 1
	return n


func machine(g: Sim, id: String) -> Dictionary:
	for m: Dictionary in g.machines.list:
		if m.id == id:
			return m
	return {}


func gate_open(g: Sim, id: String) -> bool:
	return bool(g.blocks[int(machine(g, id).bi)].open)


func place(g: Sim, x: float, facing := 1) -> void:
	g.iris.x = x
	g.iris.y = g.stand_y(x)
	g.iris.facing = facing
	g.iris.on_ground = true
	g.iris.vx = 0.0
	g.iris.vy = 0.0


# ---------------------------------------------------------------- the level

func level_tests() -> void:
	var lanterns: Array = lv.lanterns
	check("the road lies east of the deck: a lantern past the deck's door, the way out at %d inside a world %d wide" % [lv.exit, lv.width],
		float(lanterns[12]) > float(arena[1]) and float(lv.exit) < float(lv.width) and float(lv.exit) > float(lanterns[12]))
	check("the beat 'afterlight' is that lantern, and the six beats still name a lantern each", int(lv.beats.afterlight) == 12
		and int(lv.beats.keeper) == 11)
	var g := Sim.new("yellow")
	g.skip_to("keeper")
	run(g, 40)
	check("the deck's east door is shut while she has no yellow (40 frames on)", not gate_open(g, "g_deck"))
	g.grant("yellow")
	run(g, 40)
	check("... and opens when it is hers", gate_open(g, "g_deck"))
	var eye: Dictionary = {}
	var cog: Dictionary = {}
	for d: Dictionary in lv.foes:
		if d.kind == "lenseye" and float(d.x) > 5000.0:
			eye = d
		if d.kind == "cog" and float(d.x) > 5000.0:
			cog = d
	check("the road has an eye at the height of her chest and an awake Cog between the shine's gate and it",
		not eye.is_empty() and not cog.is_empty() and bool(cog.awake) and float(cog.x) < float(eye.x)
		and absf((float(eye.y) - 8.0) - (float(lv.top) * 0.0 + (-530.0 - 20.0))) < 0.5)
	var gates := []
	for m: Dictionary in lv.machines:
		if String(m.kind) == "gate" and float(m.x) > float(arena[1]):
			gates.append(String(m.id))
	check("the road's gates: the deck's door, the old outer gate (her shine) and the court's (the eye's beam): %s" % str(gates),
		gates == ["g_deck", "g_a1", "g_a3"] and float(lv.machines.back().x) < float(lv.exit))
	var sockets := {}
	for s: Dictionary in lv.sockets:
		sockets[String(s.id)] = s
	check("no lamp feeds the ring or the lens (only her own light reaches them), and the court's lens is a wide one",
		sockets.has("s_a1") and sockets.has("s_a3") and float(sockets.s_a3.get("half", 6.0)) > 6.0 and lv.lamps.all(
			func(l: Dictionary) -> bool: return float(l.x) < float(arena[0])))
	# every lantern from the first to the road's: a flood fill is the tower's own test; here the road's own order
	var xs := []
	for s in ["s_a1", "s_a3", "s_gy"]:
		xs.append(float(sockets[s].x))
	check("the ring, the court's lens and green's door stand in the order she meets them", xs[0] < xs[1] and xs[1] < xs[2] and xs[2] < float(lv.exit))


# ---------------------------------------------------------------- the take

func take_tests() -> void:
	var g := Sim.new("yellow")
	g.skip_to("keeper")
	g.iris.hp = 99
	g.iris.x = float(arena[0]) + 60.0
	g.iris.y = g.stand_y(g.iris.x)
	g.iris.on_ground = true
	g.step({})
	var v := g.vigil
	place(g, v.x - 90.0)
	v.hp = 6
	g.halo = {"x": v.x - 30.0, "vx": 4.5, "t": 20, "turned": true}
	run(g, 20)
	check("the Keeper is down and she has nothing yet", v.state == "dead" and not g.owns("yellow") and g.iris.stance != "yellow")
	var stripes := g.stripes
	var log := []
	var led := false
	var kneel_at := -1
	var grant_at := -1
	var free_at := -1
	var f0 := g.frame
	var knelt_x := 0.0
	for i in 420:
		g.step({"right": true, "left": false})      # keys held: nothing she presses counts while she is led and kneels
		led = led or g.led
		for e: Dictionary in g.events:
			log.append(e)
			if e.type == "absorb":
				kneel_at = g.frame - f0
				knelt_x = g.iris.x
			if e.type == "granted":
				grant_at = g.frame - f0
			if e.type == "daylight":
				free_at = g.frame - f0
	check("after a pause the game walks her to the Keeper's feet and she kneels (led %s), and the yellow leaves the lens: it comes %d frames in"
		% [led, kneel_at], led and kneel_at > 90 and count(log, "absorb") == 1)
	check("it takes %d frames to reach her (the red's %d), then it is hers: the stance is yellow and the scarf has one more stripe (%d to %d)"
		% [grant_at - kneel_at, Sim.ABSORB_FRAMES, stripes, g.stripes],
		grant_at - kneel_at == Sim.ABSORB_FRAMES and g.owns("yellow") and g.iris.stance == "yellow" and g.stripes == stripes + 1
		and count(log, "yellow_returns") == 1)
	check("she rises %d frames later, the roof opens (daylight) and the level goes on: not over, free to move (%s)"
		% [free_at - grant_at, g.iris.state], free_at - grant_at == Sim.TAKE_RISE and g.iris.state == "free" and not g.done
		and count(log, "daylight") == 1)
	check("the deck's east door stands open", gate_open(g, "g_deck"))
	check("she knelt %d px west of the Keeper's body, which stays where it fell: dead, not reset" % int(v.x - knelt_x), v.state == "dead" and absf(knelt_x - (v.x - Sim.TAKE_STAND)) < 3.0)

	# struck down once the yellow is hers: back at the lantern past the door, the Keeper still down
	log = run(g, 3)
	g.iris.hp = 1
	g._hurt(1, 0.0, Vector2(g.iris.x, g.iris.y - 20.0), "husk")
	log = run(g, Sim.DEAD_FRAMES + 20)
	check("struck down on the deck she comes back to its lantern ... (x=%d)" % g.iris.x, count(log, "respawn") == 1 and g.owns("yellow"))
	check("... and the Keeper is not brought back: it lies dead, and the deck does not lock her in again",
		v.state == "dead" and not g.vigil_on and g.locked.x < 0.0)


# ---------------------------------------------------------------- the road

func road_tests() -> void:
	var g := after()
	check("the beat 'afterlight': yellow is worn, the Keeper is down, she stands at the lantern past the door",
		g.owns("yellow") and g.iris.stance == "yellow" and g.vigil.state == "dead" and g.lit == 12 and absf(g.iris.x - 4714.0) < 1.0
		and not g.done)
	# the shine: without yellow worn it does nothing, with it the ring lights and the old gate opens
	g = after()
	place(g, 4750.0)
	g.iris.stance = ""
	run(g, 40, {"shine": true})
	check("shining in gray lights nothing: the ring stays dark and the gate shut", not g.light.is_lit("s_a1") and not gate_open(g, "g_a1"))
	g = after()
	place(g, 4750.0)
	var log := run(g, 40, {"shine": true})
	check("shining in yellow at the ring lights it (a flash of her lamp %d) and the old outer gate opens" % count(log, "shine_on"),
		g.light.is_lit("s_a1") and gate_open(g, "g_a1") and count(log, "shine_on") == 1)
	var lit_for := 0
	for i in 500:
		g.step({})
		if g.light.is_lit("s_a1"):
			lit_for += 1
	check("it is a spark: the gate stays open about 360 frames after she stops (%d) and then shuts again" % lit_for,
		lit_for >= 300 and lit_for <= 400 and not gate_open(g, "g_a1"))
	# a flat, level shine goes only to the ring from anywhere along the line: from the lantern too
	g = after()
	place(g, 4720.0)
	run(g, 10, {"shine": true})
	check("the ring is lit from the lantern's side as well (the shine runs the whole length of the line)", g.light.is_lit("s_a1"))
	# the Cog: awake and on the road
	g = after()
	var cog: Sim.Foe = g.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "cog" and f.x > 5000.0)[0]
	check("the Cog beyond the gate is awake, and stands on the road at %d" % cog.x, cog.awake and cog.state != "dead" and cog.x > 4860.0)


# ---------------------------------------------------------------- the eye

func eye_of(g: Sim) -> Sim.Foe:
	return g.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "lenseye" and f.x > 5000.0)[0]


## Stand at x facing east in yellow, shield up when the eye's cue says so, aim the beam where asked, for `frames`.
func eye_run(x: float, aim: Vector2i, stance := "yellow", frames := 400) -> Dictionary:
	var g := after()
	g.iris.stance = stance
	g.iris.hp = 99
	place(g, x)
	var eye := eye_of(g)
	var log := []
	for i in frames:
		var input := {}
		if eye.state == "flare" and eye.t >= Sim.CUE - 5:
			input["aim"] = aim                       # held through the frame the beam finds her
			if g.iris.state == "free":
				input["parry"] = true
		g.step(input)
		for e: Dictionary in g.events:
			log.append(e)
	return {"g": g, "log": log, "eye": eye}


func eye_tests() -> void:
	var r := eye_run(5390.0, Vector2i(1, -1))
	var g: Sim = r.g
	var eye: Sim.Foe = r.eye
	check("the eye looks along the road, level with her chest, and flares at her (%d flares)" % count(r.log, "beam_flare"),
		count(r.log, "beam_flare") >= 1 and eye.locked_dir == 4)
	check("a yellow shield raised at the cue, aimed up and to the front, turns its beam: the court's lens burns and the gate beyond opens",
		count(r.log, "parry", "foe", "beam") >= 1 and g.light.is_lit("s_a3") and gate_open(g, "g_a3") and g.iris.hp == 99)
	for off in [-14.0, 14.0]:
		var near := eye_run(5390.0 + off, Vector2i(1, -1))
		check("the same from %d px %s of that spot (the wide lens forgives)" % [absi(int(off)), "short" if off < 0.0 else "past"],
			near.g.light.is_lit("s_a3"))
	var far := eye_run(5340.0, Vector2i(1, -1))
	check("but not from 50 px short of it: the beam goes past the lens", count(far.log, "parry", "foe", "beam") >= 1 and not far.g.light.is_lit("s_a3"))
	var flat := eye_run(5390.0, Vector2i.ZERO)
	check("with nothing aimed it goes back the way it came, at the eye (it is hurt: %d of %d) and the lens stays dark"
		% [flat.eye.hp, int(Sim.FOES.lenseye.hp)], flat.eye.hp < int(Sim.FOES.lenseye.hp) and not flat.g.light.is_lit("s_a3"))
	var gray := eye_run(5390.0, Vector2i(1, -1), "")
	check("a gray shield only ends the beam (a block): the lens stays dark and she is not hurt (%d)" % gray.g.iris.hp,
		not gray.g.light.is_lit("s_a3") and gray.g.iris.hp == 99 and count(gray.log, "parry") >= 1)
	# no one at the lens: she can light it with the shine as well, as the plan for the ring does
	g = after()
	place(g, 5390.0)
	g.iris.facing = 1
	run(g, 6, {"shine": true, "aim": Vector2i(1, -1)})
	check("her own shine, aimed the same way, lights the lens too", g.light.is_lit("s_a3"))
	# it is a spark: the gate shuts again, and the beam is wanted again
	g = after()
	place(g, 5390.0)
	run(g, 6, {"shine": true, "aim": Vector2i(1, -1)})
	run(g, 400)
	check("the lens is a spark too: after 360 frames it is dark and the gate shut", not g.light.is_lit("s_a3") and not gate_open(g, "g_a3"))


# ---------------------------------------------------------------- green's half-gate

func green_tests() -> void:
	var g := after()
	place(g, 5770.0)
	check("green's door stands past the court's gate, beside the way out, and is not in it: nothing solid near it",
		float(lv.green.x) > 5700.0 and float(lv.green.x) < float(lv.exit) and absf(g.stand_y(float(lv.green.x)) - g.stand_y(float(lv.exit))) < 0.5)
	check("both its lenses start dark, and it is shut", not g.light.is_lit("s_gy") and not g.light.is_lit("s_gb") and not g.green_open())
	run(g, 30, {"shine": true})
	check("her shine lights the yellow lens ...", g.light.is_lit("s_gy"))
	run(g, 700)
	check("... for good (a main lamp): it is still lit 700 frames later", g.light.is_lit("s_gy"))
	g.iris.hp = 1
	g._hurt(1, 0.0, Vector2(g.iris.x, g.iris.y - 20.0), "husk")
	run(g, Sim.DEAD_FRAMES + 20)
	check("... and after a death", g.light.is_lit("s_gy"))
	check("the blue lens stays dark, so the door stays shut: it waits for blue's world (open %s)" % g.green_open(),
		not g.light.is_lit("s_gb") and not g.green_open())
	# not by a slanting shine either, nor from a jump: the lens belongs to blue and no beam of yellow's lights it
	var slant := after()
	place(slant, 5788.0)
	run(slant, 40, {"shine": true, "aim": Vector2i(1, -1)})
	check("a shine aimed up and ahead crosses the blue lens and lights nothing there (it burns for blue only)",
		not slant.light.is_lit("s_gb") and not slant.green_open())
	var hop := after()
	place(hop, 5770.0)
	var lit_by_jump := false
	for i in 60:
		hop.step({"shine": true, "jump": i == 0})
		lit_by_jump = lit_by_jump or hop.light.is_lit("s_gb")
	check("... nor a flat shine held through a jump", not lit_by_jump)
	var blue := after()
	blue.grant("blue")
	place(blue, 5788.0)
	run(blue, 40, {"shine": true, "aim": Vector2i(1, -1)})
	place(blue, 5770.0)
	run(blue, 10, {"shine": true})
	check("with blue in hand the same two shines burn both lenses and the door opens (a test of what blue's world will do)",
		blue.light.is_lit("s_gb") and blue.light.is_lit("s_gy") and blue.green_open())
	var bot_g := after()
	place(bot_g, float(lv.exit) - 30.0)
	run(bot_g, 40, {"right": true})
	check("and it does not block the way out: she reaches the end with it shut", bot_g.done and not bot_g.green_open())


# ---------------------------------------------------------------- the way out

func end_tests() -> void:
	var g := after()
	var bot := Bot.new()
	var n := 0
	var log := []
	var deaths := 0
	while not g.done and n < 3000:
		g.step(bot.decide(g))
		n += 1
		for e: Dictionary in g.events:
			log.append(e)
			if e.type == "death":
				deaths += 1
	check("the bot walks the Afterlight: the ring, the Cog, the eye and the way out (%d frames, %d deaths, %d hits taken)" % [n, deaths, g.taken],
		g.done and n < 2500 and deaths == 0)
	check("it parried the Cog and the eye and lit both locks with what it was given (%d parries, ring %s, court lens %s)"
		% [g.parries, g.light.is_lit("s_a1"), g.light.is_lit("s_a3")], g.parries >= 3 and count(log, "machine_on", "id", "g_a3") == 1
		and count(log, "machine_on", "id", "g_a1") == 1 and count(log, "shine_on") >= 1)
	check("it lit green's yellow lens as it went by, and the door stays shut", g.light.is_lit("s_gy") and not g.green_open())
	check("the lamplighter flashes once as the road ends, and the level is over", count(log, "flash", "last", true) == 1 and count(log, "exit") == 1
		and g.iris.state == "end")
	# the eye put out before she gets there: nothing to turn, so the bot lights the lens with its own shine
	var dead := after()
	var bot4 := Bot.new()
	for f: Sim.Foe in dead.foes:
		if f.kind == "lenseye" and f.x > 5000.0:
			f.enter("dead")
			f.t = 999
	var d := 0
	while not dead.done and d < 3000:
		dead.step(bot4.decide(dead))
		d += 1
	check("with the court's eye already out the bot lights the lens with its own shine and finishes the road (%d frames)" % d,
		dead.done and d < 3000)
	var h := after()
	var bot2 := Bot.new()
	var m := 0
	while not h.done and m < 3000:
		h.step(bot2.decide(h))
		m += 1
	check("and again, to the frame (deterministic)", m == n and h.taken == g.taken and absf(h.iris.x - g.iris.x) < 0.001)
	# the whole of it, from the deck: the fight, the take and the road, by the bot
	var w := Sim.new("yellow")
	w.skip_to("keeper")
	var bot3 := Bot.new()
	var k := 0
	var died := 0
	var took := -1
	while not w.done and k < 7000:
		w.step(bot3.decide(w))
		k += 1
		for e: Dictionary in w.events:
			if e.type == "death":
				died += 1
			if e.type == "granted" and took < 0:
				took = k
	check("and from the deck's first step to the last card: the Keeper falls, the yellow is taken (frame %d), the road is walked (%d frames, %d deaths)"
		% [took, k, died], w.done and took > 0 and k < 5500 and died == 0 and w.owns("yellow") and w.stripes >= 1)
	# struck down on the road, she is put back at its lantern and the bot goes on
	for where: Array in [["the Cog", 5000.0], ["the court", 5500.0]]:
		var s := after()
		var b := Bot.new()
		var c := 0
		var struck := false
		while not s.done and c < 5000:
			s.step(b.decide(s))
			c += 1
			if not struck and s.iris.x > float(where[1]):
				struck = true
				s.iris.hp = 1
				s._hurt(1, 0.0, Vector2(s.iris.x, s.iris.y - 20.0), "husk")
		check("struck down at %s (x=%d) she comes back to the road's lantern and the bot finishes it all the same (%d frames)"
			% [where[0], where[1], c], struck and s.done and c < 5000)


func mash_tests() -> void:
	var broken := ""
	for n in 4:
		seed(1300 + n)
		var g := after()
		var keys := ["left", "right", "jump", "light", "heavy", "parry", "dodge", "up", "down", "shine"]
		for i in 2400:
			var input := {}
			for k: String in keys:
				if randf() < 0.3:
					input[k] = true
			if i % 400 == 0:
				g.skip_to("afterlight")
			g.step(input)
			var p := g.iris
			if is_nan(p.x) or is_nan(p.y) or p.x < 0.0 or p.x > g.width or p.y > g.ground + 300.0 or p.y < float(lv.top) - 100.0:
				broken = "n=%d frame %d at (%f, %f)" % [n, i, p.x, p.y]
				break
		if broken != "":
			break
	check("four runs of 2,400 frames of mashed keys on the road never lose her or break a number (%s)" % broken, broken == "")
