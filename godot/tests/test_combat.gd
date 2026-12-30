extends SceneTree
## The wearing guard, the late dodge, armor and (later) the rhythm and the weakness.
## Run: godot --headless --path godot -s tests/test_combat.gd

const Sim := preload("res://sim.gd")
const Colors := preload("res://colors.gd")
const Wheel := preload("res://color_wheel.gd")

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


# Run `frames` steps and say whether an event of this kind came up in any of them.
func saw_within(g: Sim, kind: String, frames: int, input: Dictionary = {}) -> bool:
	var seen := false
	for i in frames:
		g.step(input)
		seen = seen or saw(g, kind)
	return seen


func blow_in(f: Sim.Foe, steps: int) -> void:
	var lands := int(f.spec.get("lands", 0))
	f.hit_done = false
	if steps <= lands - 1:
		f.enter("strike")
		f.t = lands - 1 - steps
	else:
		f.enter("windup")
		f.t = int(f.spec.windup) - 1 + lands - steps
		f.tolled = true


# Training has begun; Sable's blow lands after `steps` more steps. Iris is in range and facing them.
func yard(steps: int) -> Sim:
	var g := Sim.new()
	g.training = "on"
	g.iris.x = 1710.0
	g.sable.x = 1750.0
	blow_in(g.sable, steps)
	return g


# A guard is up (key held) and Sable is about to swing; returns how many blows it took to break.
func blows_to_break() -> Array:
	var g := yard(1)
	g.sable.enter("recover")
	g.step({"parry": true, "parry_held": true})
	run(g, int(Sim.PARRY.active) + 2, {"parry_held": true})
	var blows := 0
	var broke := false
	for i in 8:
		if g.iris.state != "guard":
			break
		blow_in(g.sable, 1)
		for k in 14:
			g.step({"parry_held": true})
			if saw(g, "guard_block"):
				blows += 1
			if saw(g, "guard_break"):
				broke = true
				blows += 1
		if broke:
			break
	return [broke, blows, g]


func guard_tests() -> void:
	var r := blows_to_break()
	check("a held guard wears down: ordinary blows eventually break it", r[0])
	check("... after exactly three blows at the default weight", r[1] == 3)
	var g: Sim = r[2]
	check("a broken guard staggers her open (shove, no safe frames, nothing hurt yet)",
		g.iris.state == "shove" and g.iris.broken and g.iris.safe == 0 and g.taken == 0)
	check("... and refills the bar to half", absf(g.iris.guard_bar - Sim.GUARD_BAR.max * Sim.GUARD_BAR.after) < 0.5)
	run(g, int(Sim.SHOVE_FRAMES) + 2)
	check("... the stagger outlasts an ordinary shove", g.iris.state == "shove")
	run(g, int(Sim.GUARD_BAR.stagger))
	check("... then she is free again", g.iris.state == "free")

	# open in the stagger: the next blow hurts
	g = yard(1)
	g.sable.enter("recover")
	g.iris.guard_bar = 5.0
	g.step({"parry": true, "parry_held": true})
	run(g, int(Sim.PARRY.active) + 2, {"parry_held": true})
	blow_in(g.sable, 1)
	run(g, 4, {"parry_held": true})
	check("a blow into a broken guard cannot be blocked: stagger", g.iris.state == "shove" and g.iris.broken)
	g.iris.safe = 0
	blow_in(g.sable, 1)
	run(g, 5)
	check("(training: Sable's blow only knocks her down, but it lands where a guard no longer is)", g.iris.state == "hurt")

	# a parry never drains the bar
	g = yard(8)
	g.step({"parry": true})
	run(g, 12)
	check("a clean parry costs nothing from the guard", g.parries == 1 and g.iris.guard_bar == Sim.GUARD_BAR.max)

	# the bar mends only with the guard down, after a delay
	g = Sim.new()
	g.iris.x = 2020.0
	g.iris.guard_bar = 30.0
	run(g, int(Sim.GUARD_BAR.delay) - 2)
	check("the bar waits before it mends", g.iris.guard_bar == 30.0)
	run(g, 200)
	check("... then mends while the guard is down", g.iris.guard_bar > 30.0 + 20.0 and g.iris.guard_bar <= Sim.GUARD_BAR.max)
	g.iris.guard_bar = 30.0
	g.iris.guard_idle = 100
	g.step({"parry": true, "parry_held": true})
	run(g, 60, {"parry_held": true})
	check("... and does not mend while the guard is up", g.iris.state == "guard" and g.iris.guard_bar < 31.0)


func late_dodge_tests() -> void:
	# the blow lands on the first frames of the hop: a late dodge
	var g := yard(3)
	g.iris.guard_bar = 20.0
	g.step({"dodge": true})
	var got := saw_within(g, "late_dodge", 8)
	check("a hop made at the last moment is a late dodge", got and g.taken == 0)
	check("... it gives back part of the guard", g.iris.guard_bar >= 20.0 + Sim.GUARD_BAR.late_dodge - 0.1)
	check("... and opens a sword window (J lunges, the axe has no answer)", g.iris.free > 0 and g.iris.free_sword)

	# a hop that is early (the blow lands late in it) is only a dodge
	g = yard(11)
	g.iris.guard_bar = 20.0
	g.step({"dodge": true})
	got = saw_within(g, "late_dodge", 16)
	check("an early hop dodges the blow but gives nothing back", not got and g.taken == 0 and g.iris.guard_bar < 21.0)


func armor_tests() -> void:
	var g := Sim.new()
	g.iris.x = 1710.0
	g.lit = 1
	var f := g._add_foe("husk", 1740.0, 10.0)
	f.armor = 2
	f.awake = true
	var hp0 := f.hp
	g.iris.facing = 1
	var seen_glance := false
	for i in 40:
		g.step({"light": i == 0})
		seen_glance = seen_glance or saw(g, "glance")
	check("the sword glances off armor and does it no harm", seen_glance and f.hp == hp0 and f.armor == 2)
	g = Sim.new()
	g.iris.x = 1710.0
	g.lit = 1
	g.has_axe = true
	f = g._add_foe("husk", 1740.0, 10.0)
	f.armor = 1
	f.awake = true
	g.iris.facing = 1
	var broke := false
	for i in 80:
		g.step({"heavy": i == 0})
		broke = broke or saw(g, "armor_break")
	check("the axe breaks armor, and the foe reels", broke and f.armor == 0)


func weak_tests() -> void:
	# the keeper is soft to red: a quarter more, never required
	var out := []
	for stance in ["", "red", "blue"]:
		var g := Sim.new()
		g.iris.stance = stance
		var k := g.keeper
		var before := k.hp
		for i in 6:
			g._damage(k, 4, false)
			if k.state == "dead":
				break
		out.append(before - k.hp)
	check("gray and the wrong color do the plain damage to the keeper", out[0] == 24 and out[2] == 24)
	check("the color it is soft to does a quarter more (6 blows of 4 -> 30)", out[1] == 30)
	var g := Sim.new()
	g.iris.stance = "red"
	g._damage(g.keeper, 1, false)
	check("small blows add up to the quarter instead of rounding it away", g.keeper.hp == int(Sim.FOES.keeper.hp) - 1)
	g._damage(g.keeper, 1, false)
	g._damage(g.keeper, 1, false)
	g._damage(g.keeper, 1, false)
	check("... the fourth one pays it out", g.keeper.hp == int(Sim.FOES.keeper.hp) - 5)


func hollow_tests() -> void:
	var g := Sim.new()
	check("by default she has five hits", g.max_hp() == 5 and g.iris.hp == 5)
	g.set_hollow(true)
	check("Hollow mode gives her three", g.max_hp() == 3 and g.iris.hp == 3)
	g.iris.hp = 1
	for i in int(Sim.PARRIES_TO_HEAL):
		g._count_parry(null)
	check("... and parries do not mend", g.iris.hp == 1)
	g.set_hollow(false)
	g.iris.hp = 1
	for i in int(Sim.PARRIES_TO_HEAL):
		g._count_parry(null)
	check("(in the normal game they do)", g.iris.hp == 2)
	g.set_hollow(true)
	g.iris.hp = 0
	g._respawn()
	check("a lantern restores a Hollow health bar to three, not five", g.iris.hp == 3)


# A husk of the second world swings at her; returns [events by frame] of one blow, `n` times in turn.
func husk_swings(world: int, n: int) -> Array:
	var g := Sim.new("red")
	g.world = world
	g.mixes = false   # the rhythms are of the plain swing
	g.iris.x = 1000.0
	g.iris.hp = 99
	g.lit = 1
	var f := g._add_foe("husk", 1022.0, 0.0)
	f.awake = true
	f.facing = -1
	var out := []
	for k in n:
		f.enter("approach")
		f.t = int(f.spec.rest) + 1
		var rec := {"variant": "", "cues": [], "tags": [], "lands": [], "feint": false}
		var started := false
		for i in 260:
			g.iris.safe = 0
			var before := g.taken
			g.step({})
			if f.state == "windup" and not started:
				started = true
				rec.variant = f.variant
			for e: Dictionary in g.events:
				if e.type == "glint" and e.who == f:
					rec.cues.append(i)
					rec.tags.append(String(e.get("tag", "plain")))
				if e.type == "feint":
					rec.feint = true
			if g.taken > before:
				rec.lands.append(i)
			if started and f.state == "recover" and f.t > 2:
				break
		out.append(rec)
		g.iris.x = 1000.0
		f.x = 1022.0
	return out


func rhythm_tests() -> void:
	var one := husk_swings(1, 4)
	var plain := true
	for r: Dictionary in one:
		plain = plain and r.variant == "single" and r.tags == ["plain"] and r.lands.size() == 1 and r.lands[0] - r.cues[0] == Sim.CUE
	check("world one: every swing is single, one cue, landing exactly CUE frames later", plain)
	var two := husk_swings(2, 4)
	check("world two: the rhythms come in order (single, delay, double, feint)",
		[two[0].variant, two[1].variant, two[2].variant, two[3].variant] == ["single", "delay", "double", "feint"])
	var d: Dictionary = two[1]
	check("delay: a slow cue first, then the plain cue, and the blow lands CUE after the plain one",
		d.tags == ["slow", "plain"] and d.lands.size() == 1 and d.lands[0] - d.cues[1] == Sim.CUE)
	check("... and it lands later than a single would have (a press at the slow cue is early)", d.lands[0] - d.cues[0] > Sim.CUE + Sim.DELAY_EXTRA - 3)
	d = two[2]
	check("double: two swings, each with its plain cue CUE before it lands",
		d.tags == ["plain", "plain"] and d.lands.size() == 2 and d.lands[0] - d.cues[0] == Sim.CUE and d.lands[1] - d.cues[1] == Sim.CUE)
	check("... the second DOUBLE_GAP frames after the first", d.lands[1] - d.lands[0] == Sim.DOUBLE_GAP)
	d = two[3]
	check("feint: a feint cue, a draw-back, then the plain cue and one blow CUE after it",
		d.tags == ["feint", "plain"] and d.feint and d.lands.size() == 1 and d.lands[0] - d.cues[1] == Sim.CUE)


func exit_tests() -> void:
	var g := Sim.new()
	g.iris.x = 2020.0
	g.lit = 1
	for c in ["red", "yellow", "blue", "orange", "green"]:
		g.grant(c)
	g.step({"color": "orange"})
	check("entering a mixed color is instant", g.iris.stance == "orange" and g.iris.exit_lock == 0)
	g.step({"color": "green"})
	check("... and so is mixed to mixed", g.iris.stance == "green" and g.iris.exit_lock == 0)
	g.step({"color": "red"})
	check("dropping back to a primary starts the exit", g.iris.stance == "red" and g.iris.exit_lock == Sim.MIXED_EXIT - 0)
	g.step({"parry": true})
	check("... the shield will not rise during it", g.iris.state != "parry")
	run(g, Sim.MIXED_EXIT)
	g.step({"parry": true})
	check("... and rises once it is over (%d frames)" % Sim.MIXED_EXIT, g.iris.state == "parry")
	g = Sim.new()
	g.iris.x = 2020.0
	g.lit = 1
	g.grant("red")
	g.grant("yellow")
	g.grant("orange")
	g.step({"color": "orange"})
	g.step({"gray": true})
	check("gray out of a mixed color is slow too", g.iris.stance == "" and g.iris.exit_lock > 0)
	g = Sim.new()
	g.iris.x = 2020.0
	g.lit = 1
	g.grant("red")
	g.step({"color": "red"})
	g.step({"parry": true})
	check("from gray or a primary the shield is as quick as ever", g.iris.state == "parry")


func wheel_tests() -> void:
	var owned := {"red": true, "blue": true, "yellow": true, "orange": true}
	var owns := func(id: String) -> bool: return owned.get(id, false)
	var w := Wheel.new()
	var out: Variant = w.step(true, Vector2.ZERO, "", owns)
	check("holding the key opens the wheel and changes nothing", w.open and out == null)
	out = w.step(true, Vector2(0.9, 0.0), "", owns)  # stick right = 90 degrees = slot 3 = amber? slot 3 is amber
	check("the stick aims at a slot", w.hover == 3)
	out = w.step(true, Vector2(0.0, -0.9), "", owns)
	check("... straight up is red (slot 0)", w.hover == 0)
	out = w.step(false, Vector2.ZERO, "", owns)
	check("letting go wears the aimed color", out == "red" and not w.open)
	w = Wheel.new()
	w.step(true, Vector2(0.9, 0.0), "", owns)
	out = w.step(false, Vector2.ZERO, "", owns)
	check("a slot she does not own is not worn", out == null)
	w = Wheel.new()
	w.step(true, Vector2.ZERO, "", owns)
	out = w.step(false, Vector2.ZERO, "", owns)
	check("a tap with nothing aimed cancels", out == null)
	# without a stick: cycle through what she owns from what she wears
	w = Wheel.new()
	w.step(true, Vector2.ZERO, "red", owns)
	w.step(true, Vector2.ZERO, "red", owns, 1)
	check("cycling steps to the next owned color (red then orange)", w.hover == Colors.slot_of("orange"))
	w.step(true, Vector2.ZERO, "red", owns, 1)
	check("... then yellow", w.hover == Colors.slot_of("yellow"))
	w.step(true, Vector2.ZERO, "red", owns, -1)
	w.step(true, Vector2.ZERO, "red", owns, -1)
	w.step(true, Vector2.ZERO, "red", owns, -1)
	check("... and back round the other way (blue)", w.hover == Colors.slot_of("blue"))
	# favorites
	w = Wheel.new()
	w.step(true, Vector2.ZERO, "", owns)
	out = w.step(true, Vector2.ZERO, "", owns, 0, 2)
	check("a favorite number wears the color stored in it at once", out == "blue")
	w.step(true, Vector2(0.0, -0.9), "blue", owns)
	w.step(true, Vector2(0.0, -0.9), "blue", owns, 0, 4, true)
	check("assigning stores the aimed color", w.favorites[3] == "red")
	w.step(true, Vector2(0.9, 0.0), "blue", owns, 0, 3, true)
	check("(an unowned slot cannot be stored)", w.favorites[2] == "yellow")
	check("time slows by a fixed factor while it is held", Wheel.WHEEL_SLOW >= 3)


func _init() -> void:
	exit_tests()
	wheel_tests()
	rhythm_tests()
	weak_tests()
	hollow_tests()
	guard_tests()
	late_dodge_tests()
	armor_tests()
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)
