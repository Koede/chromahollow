extends SceneTree
## The Violet Hospice's stance (sim.gd): the lock and the chord into purple, the four-cut chain and its rend, the
## bruise, the brittle ice (a red slash shatters a slab and a frozen foe), the seams, and the purple blows.
## Slice 3 of the purple build plan.
## Run: godot --headless --path godot -s tests/test_purple_stance.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")
const ColorInput := preload("res://color_input.gd")
const Colors := preload("res://colors.gd")

var failures := 0
var seen := {}


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func step1(g: Sim, input: Dictionary = {}) -> void:
	g.step(input)
	for e: Dictionary in g.events:
		seen[e.type] = int(seen.get(e.type, 0)) + 1


func run(g: Sim, frames: int, input: Dictionary = {}) -> void:
	for i in frames:
		step1(g, input)


func saw(g: Sim, kind: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == kind:
			return true
	return false


## The Hospice debug room, with purple granted, her at x on the ground facing right, wearing `stance`.
func room(x: float, stance: String) -> Sim:
	var g := Sim.new("purple_room")
	g.iris.x = x
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = stance
	seen.clear()
	return g


## A foe of hers: a husk with plenty of health (so that damage can be read off it), put 20 px in front of her and
## kept from striking back.
func dummy(g: Sim, hp := 60) -> Sim.Foe:
	var f := g._add_foe("husk", g.iris.x + 20.0, 0.0)
	f.hp = hp
	f.awake = false
	f.keep_awake = false
	return f


## Press J once and let the cut play out. Returns the cuts that began.
func cut(g: Sim, frames := 40) -> void:
	step1(g, {"light": true})
	run(g, frames)


func settle(g: Sim, f: Sim.Foe) -> void:
	# a husk that is awake and winding up would strike her: keep it from doing so
	f.awake = false
	f.state = "idle"
	f.t = 0


func chord(first: String, second: String, gap: int) -> Array:
	var frames := []
	for i in gap:
		frames.append([first])
	for i in 5:
		frames.append([first, second])
	frames.append([])
	return frames


func drive(g: Sim, ci: ColorInput, frames: Array) -> bool:
	var locked := false
	for down: Array in frames:
		var ask: Variant = ci.step(down, Vector2.ZERO, g.iris.stance)
		step1(g, {"color": ask} if ask != null else {})
		locked = locked or saw(g, "locked")
	return locked


func _init() -> void:
	# ---- the lock and the chord
	var g := Sim.new("purple")
	g.select_color("purple")
	check("purple is locked until the Matron's gift: the stance stays, and the locked cue shows", g.iris.stance == "" and saw(g, "locked"))
	var ci := ColorInput.new()
	var locked := drive(g, ci, chord("red", "blue", 2))
	check("the chord before purple is taken shows the locked cue and leaves the first key's color on", locked and g.iris.stance == "red")
	g.grant("purple")
	g.select_color("")
	ci = ColorInput.new()
	drive(g, ci, chord("red", "blue", 2))
	check("two presses within 6 frames mix, once purple is hers: she wears it", g.iris.stance == "purple")
	g.select_color("")
	ci = ColorInput.new()
	drive(g, ci, chord("red", "blue", 7))
	check("... 7 frames apart is not the mix (it is magenta, which she does not own)", g.iris.stance != "purple")
	g.select_color("")
	step1(g, {"color": "purple"})
	check("a pick wears it, and a pick of it again keeps it", g.iris.stance == "purple" and (func() -> bool:
		step1(g, {"color": "purple"})
		return g.iris.stance == "purple").call())
	var lone := Sim.new()
	lone.grant("purple")
	lone.select_color("purple")
	check("it wants red and blue as well as the gift: purple alone is locked", lone.iris.stance == "" and saw(lone, "locked"))
	lone.grant("red")
	lone.grant("blue")
	lone.select_color("purple")
	check("... and all three wear it", lone.iris.stance == "purple")

	# ---- no shield in purple
	g = room(100.0, "purple")
	step1(g, {"parry": true})
	check("the shield does nothing in purple, and the cue shows", saw(g, "no_parry") and g.iris.state == "free")

	# ---- the chain: four cuts, the third the rend
	g = room(100.0, "purple")
	var specs := []
	var combos := []
	for i in 5:
		step1(g, {"light": true})
		for k in 80:
			if g.iris.state == "light":
				specs.append(g.attack_spec())
				combos.append(g.iris.combo)
				break
			step1(g)
		run(g, 24)
	check("a purple chain has four cuts and then begins again", combos == [0, 1, 2, 3, 0])
	check("the third cut is the rend: the slash's startup, active and recovery, reach 64, damage 2",
		specs[2].startup == 7 and specs[2].active == 5 and specs[2].recovery == 18 and specs[2].reach == 64.0 and specs[2].damage == 2)
	check("the fourth is a short extra cut", specs[3].reach == 40.0 and specs[3].damage == 2)
	var top := {}
	for color: String in ["red", "blue", "purple"]:
		g = room(100.0, color)
		var most := 0
		for i in 400:
			step1(g, {"light": i % 5 == 0})
			if g.iris.state == "light":
				most = maxi(most, g.iris.combo)
		top[color] = most
	check("mashing J: purple reaches a fourth cut and every other color stops at three, as before (%s)" % str(top),
		top.purple == 3 and top.red == 2 and top.blue == 2)
	g = room(100.0, "purple")
	g.iris.y = g.ground - 40.0
	g.iris.vy = -1.0
	g.iris.on_ground = false
	step1(g, {"light": true})
	check("in the air the cut is an ordinary one, not the rend", g.iris.aloft and not g.is_rend())

	# ---- the bruise
	g = room(100.0, "purple")
	var f := dummy(g)
	cut(g, 6)
	check("a purple hit leaves a bruise for 240 frames", f.hp < 60 and f.bruise > 230 and seen.get("bruise", 0) == 1)
	var hp0 := f.hp
	settle(g, f)
	g.iris.stance = "red"
	run(g, 30)
	cut(g, 4)
	var dealt: int = hp0 - f.hp
	check("the next hit from any stance deals double (red's first cut is 1: %d) and clears the mark" % dealt, dealt == 2 and f.bruise == 0)
	settle(g, f)
	hp0 = f.hp
	run(g, 30)
	cut(g, 4)
	check("... and the one after that is ordinary again", hp0 - f.hp == 1 and f.bruise == 0)
	g = room(100.0, "purple")
	f = dummy(g)
	cut(g, 6)
	run(g, 235)
	check("a bruise is gone after 240 frames", f.bruise > 0 and f.bruise <= 8 or f.bruise == 0)
	run(g, 10)
	check("... for good", f.bruise == 0)
	g = room(300.0, "purple")
	f = dummy(g)
	cut(g, 6)
	g.iris.x = 400.0
	run(g, 3)
	check("no bruise carries across a room", f.bruise == 0)
	# ---- brittle: the red slash shatters a frozen foe, a purple chain does not
	g = room(100.0, "red")
	f = dummy(g)
	f.frozen = 150
	var chain_to := func(gg: Sim, n: int) -> void:
		for i in n:
			step1(gg, {"light": true})
			run(gg, 14)
	chain_to.call(g, 3)
	run(g, 30)
	check("a red slash on a frozen foe shatters it: triple damage (9) and the freeze ends", 60 - f.hp >= 9 and f.frozen == 0 and seen.get("shatter", 0) == 1)
	g = room(100.0, "red")
	f = dummy(g)
	f.frozen = 150
	step1(g, {"light": true})
	run(g, 20)
	check("a red cut that is not the slash leaves it frozen and hurts it as ordinary", f.frozen > 0 and 60 - f.hp == 1 and seen.get("shatter", 0) == 0)
	g = room(100.0, "purple")
	f = dummy(g)
	f.frozen = 150
	chain_to.call(g, 3)
	run(g, 30)
	check("a purple chain on a frozen foe bruises it and does not shatter it", f.frozen > 0 and seen.get("shatter", 0) == 0 and (f.bruise > 0 or seen.get("bruise", 0) > 0))
	g = room(100.0, "red")
	f = dummy(g)
	chain_to.call(g, 2)
	run(g, 14)
	f.frozen = 150
	f.bruise = 200
	var before := f.hp
	step1(g, {"light": true})
	run(g, 30)
	check("a bruised, frozen foe takes triple from the slash, not six times: the largest applies (%d)" % (before - f.hp),
		before - f.hp == 9 and f.bruise == 0 and f.frozen == 0)
	g = Sim.new("red")
	g.iris.stance = "red"
	check("outside the Hospice a frozen foe is shattered by nothing yet (the rule is the Hospice's)", g.veins == null)

	# ---- brittle ice: the red slash shatters a slab
	g = room(520.0, "blue")
	run(g, 12)
	step1(g, {"light": true})
	run(g, 30)
	check("(a slab in the throat, to be broken)", g.ice.kind == "vslab" and g.veins.throats[0].plugged)
	g.iris.x = 500.0
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = "purple"
	for i in 3:
		step1(g, {"light": true})
		run(g, 14)
	run(g, 30)
	check("a purple chain does not break the slab", g.ice.kind == "vslab" and seen.get("shatter", 0) == 0)
	g.iris.stance = "red"
	g.iris.x = 500.0
	g.iris.facing = 1
	for i in 3:
		step1(g, {"light": true})
		run(g, 14)
	run(g, 30)
	check("a red slash does: the slab is gone, the dam is broken, with its event", g.ice.is_empty() and not g.veins.throats[0].plugged \
		and seen.get("shatter", 0) == 1 and seen.get("thaw", 0) == 1)
	g = room(520.0, "blue")
	run(g, 12)
	step1(g, {"light": true})
	run(g, 30)
	g.iris.x = 420.0
	g.iris.facing = 1
	g.iris.stance = "red"
	for i in 3:
		step1(g, {"light": true})
		run(g, 14)
	run(g, 30)
	check("... but not one beyond its reach (120 px away)", g.ice.kind == "vslab")

	# ---- seams and the rend
	var opens := func(stance: String, from: float, cuts: int, aloft: bool) -> bool:
		var gg := room(from, stance)
		if aloft:
			gg.iris.y = gg.ground - 300.0
			gg.iris.on_ground = false
		for i in cuts:
			step1(gg, {"light": true})
			run(gg, 14)
		run(gg, 30)
		return bool(gg.seams[0].open)
	check("a seam is a wall, there from the start", Sim.new("purple_room").blocks[Sim.new("purple_room").seams[0].block].kind == "seam")
	check("the rend (the third purple cut) opens a seam 30 px ahead of her", opens.call("purple", 1300.0, 3, false))
	check("... the first two cuts do not", not opens.call("purple", 1300.0, 2, false))
	check("... a red slash does not", not opens.call("red", 1300.0, 3, false))
	check("... a blue cut does not", not opens.call("blue", 1300.0, 3, false))
	check("... 80 px away is beyond the reach", not opens.call("purple", 1250.0, 3, false))
	check("... in the air it is an ordinary cut", not opens.call("purple", 1300.0, 3, true))
	g = room(1300.0, "purple")
	for i in 3:
		step1(g, {"light": true})
		run(g, 14)
	run(g, 30)
	check("an opened seam fires its event with its reward and leaves the wall open", seen.get("seam", 0) == 1 and g.blocks[g.seams[0].block].open)
	g.iris.x = 100.0
	run(g, 5)
	g.iris.x = 1300.0
	run(g, 5)
	check("... and stays open for the run, whatever rooms she leaves", g.seams[0].open and g.blocks[g.seams[0].block].open and g.rooms[3].solved)
	g = room(1300.0, "purple")
	for i in 3:
		step1(g, {"light": true})
		run(g, 14)
	run(g, 30)
	g.iris.stance = "purple"
	for i in 3:
		step1(g, {"light": true})
		run(g, 14)
	check("the rend opens no sluice and no sealed way: it works on seams only", seen.get("sluice_open", 0) == 0 and seen.get("seal_open", 0) == 0)
	g = room(90.0, "purple")
	for i in 3:
		step1(g, {"light": true})
		run(g, 14)
	run(g, 30)
	check("... a rend at a red sluice does nothing to it", not g.veins.sluice_by_id("s1").open)

	# ---- the purple blows: either parent answers them, yellow only blocks
	check("a purple blow is met by red, blue and white, and not by yellow", Colors.blow_matches("red", "purple") and Colors.blow_matches("blue", "purple") \
		and Colors.blow_matches("", "purple") and not Colors.blow_matches("yellow", "purple"))
	check("... and she cannot parry with purple itself, nor with any mix", not Colors.can_parry("purple"))

	# ---- the eye and the shapes
	var eye: Color = Colors.rgb("purple")
	check("her eye is violet in purple (blue and red, little green)", eye.b > eye.g and eye.r > eye.g and eye.b >= eye.r - 0.05)
	var text := FileAccess.get_file_as_string("res://main.gd")
	check("a purple blow has its own shape and tone for the shapes toggle (F2)", text.contains('"purple": "wedge"') and text.contains('"purple": 0.9'))

	# ---- the bot walks the debug level to the end, and opens the seam with the rend
	g = Sim.new("purple_room")
	var bot := Bot.new()
	var frames := 0
	var deaths := 0
	while frames < 16000 and g.iris.x < float(g.exit_x) - 12.0:
		step1(g, bot.decide(g))
		frames += 1
		if g.iris.state == "dead":
			deaths += 1
	check("the bot walks all four rooms, the rend included, to the door (%d frames, %d falls)" % [frames, deaths],
		g.iris.x >= float(g.exit_x) - 12.0 and deaths == 0 and g.seams[0].open and g.rooms[3].solved)

	print("%d failed" % failures)
	quit(1 if failures else 0)
