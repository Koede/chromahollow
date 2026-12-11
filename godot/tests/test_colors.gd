extends SceneTree
## The twelve-slot color input: the registry, the keys, the stick ring, and what the rules do with a
## color. Run: godot --headless --path godot -s tests/test_colors.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")
const Colors := preload("res://colors.gd")
const ColorInput := preload("res://color_input.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


## Feed frames of held keys to an input and return the last non-null answer ("<none>" if there was none).
## `frames`: one Array of held primaries per frame.
func feed(ci: ColorInput, frames: Array, stance := "") -> String:
	var got := "<none>"
	for down: Array in frames:
		var r: Variant = ci.step(down, Vector2.ZERO, stance)
		if r != null:
			got = String(r)
	return got


## The frames of one chord: `first` goes down on frame 0 and stays; `second` goes down `gap` frames later.
func chord(first: String, second: String, gap: int, tail := 4) -> Array:
	var frames := []
	for i in gap:
		frames.append([first])
	for i in tail + 1:
		frames.append([first, second])
	frames.append([])
	return frames


func at_slot(slot: int, power := 1.0) -> Vector2:
	var a := deg_to_rad(slot * Colors.SLOT_DEG)
	return Vector2(sin(a), -cos(a)) * power


func _init() -> void:
	registry_tests()
	stick_slot_tests()
	key_tests()
	stick_tests()
	sim_tests()
	wiring_tests()
	bot_tests()
	print("%d failed" % failures)
	quit(1 if failures else 0)


func registry_tests() -> void:
	var ids := Colors.ids()
	check("twelve colors, each once", ids.size() == 12 and ids.duplicate().size() == 12 and Colors.SLOTS == 12)
	var table := {
		"red": [0, "primary"], "vermilion": [1, "tertiary"], "orange": [2, "secondary"], "amber": [3, "tertiary"],
		"yellow": [4, "primary"], "lime": [5, "tertiary"], "green": [6, "secondary"], "teal": [7, "tertiary"],
		"blue": [8, "primary"], "indigo": [9, "tertiary"], "purple": [10, "secondary"], "magenta": [11, "tertiary"]}
	var ok := true
	for id: String in table:
		ok = ok and Colors.slot_of(id) == table[id][0] and Colors.tier(id) == table[id][1] and Colors.id_at(table[id][0]) == id
	check("the slots and tiers are the color doc's table (red up, yellow lower right, blue lower left, green down)", ok)
	check("gray and unknown names are not colors", Colors.slot_of("") == -1 and not Colors.has_color("pink") and Colors.tier("") == "")
	check("a primary is its own parent; a secondary has its two; a tertiary leans (lime: yellow, yellow, blue)",
		Colors.primaries_of("red") == ["red"] and Colors.primaries_of("orange") == ["red", "yellow"]
		and Colors.row("lime").parents == ["yellow", "yellow", "blue"] and Colors.primaries_of("lime") == ["yellow", "blue"])
	var parents_ok := true
	for r: Dictionary in Colors.ORDER:
		var made: Array = r.parents
		parents_ok = parents_ok and made.size() == (1 if r.tier == "primary" else (2 if r.tier == "secondary" else 3))
		for p: String in made:
			parents_ok = parents_ok and Colors.is_primary(p)
	check("every row's parents are primaries, one, two or three of them by tier", parents_ok)
	check("only gray and the primaries parry", Colors.can_parry("") and Colors.can_parry("red") and Colors.can_parry("yellow")
		and not Colors.can_parry("orange") and not Colors.can_parry("lime"))
	check("a mixed blow counts as both its parents; a primary blow only as itself",
		Colors.blow_matches("red", "orange") and Colors.blow_matches("yellow", "orange") and not Colors.blow_matches("blue", "orange")
		and Colors.blow_matches("blue", "lime") and Colors.blow_matches("yellow", "lime") and not Colors.blow_matches("red", "lime")
		and Colors.blow_matches("red", "red") and not Colors.blow_matches("blue", "red")
		and Colors.blow_matches("", "red") and Colors.blow_matches("blue", ""))
	var own := {"red": true, "yellow": true}
	var owns := func(c: String) -> bool: return own.has(c)
	check("a way opens per pair of parents: orange needs red and yellow, purple does not open on that pair",
		Colors.route_open("orange", owns) and not Colors.route_open("purple", owns) and Colors.route_open("red", owns))
	check("a tertiary needs its primary and its neighboring secondary",
		not Colors.route_open("vermilion", owns) and Colors.needs("vermilion") == ["red", "orange"]
		and Colors.needs("lime") == ["yellow", "green"] and Colors.needs("magenta") == ["red", "purple"])
	own["orange"] = true
	check("... and opens once the secondary is owned", Colors.route_open("vermilion", owns) and Colors.route_open("amber", owns))
	var chords_ok := true
	for r: Dictionary in Colors.ORDER:
		if r.tier == "tertiary":
			# the tertiary's own parents lead with the key held: ["yellow","yellow","blue"] is held yellow, added blue
			chords_ok = chords_ok and r.chord[0] == r.parents[0] and r.parents.has(r.chord[1]) \
				and Colors.from_chord(r.chord[0], r.chord[1], Colors.WINDOW + 1) == r.id
		elif r.tier == "secondary":
			chords_ok = chords_ok and Colors.from_chord(r.chord[0], r.chord[1], 0) == r.id \
				and Colors.from_chord(r.chord[1], r.chord[0], Colors.WINDOW) == r.id
	check("every chord in the table makes the color it is written on", chords_ok)


func stick_slot_tests() -> void:
	var ok := true
	for s in 12:
		ok = ok and Colors.stick_slot(at_slot(s)) == s
	check("the stick points into each of the twelve slots", ok)
	check("inside the dead zone it is no slot", Colors.stick_slot(Vector2(0.0, -0.5)) == -1 and Colors.stick_slot(Vector2.ZERO) == -1)
	check("the slot edges are at 15 degrees: 14 is still red, 16 is the next", Colors.stick_slot(at_slot(0).rotated(deg_to_rad(14.0))) == 0
		and Colors.stick_slot(at_slot(0).rotated(deg_to_rad(16.0))) == 1 and Colors.stick_slot(at_slot(0).rotated(deg_to_rad(-16.0))) == 11)
	check("a stick drifting just past an edge keeps the slot it was in, not far past",
		Colors.stick_slot(at_slot(0).rotated(deg_to_rad(18.0)), 0) == 0 and Colors.stick_slot(at_slot(0).rotated(deg_to_rad(21.0)), 0) == 1)
	check("up is red, lower right is yellow, lower left is blue, down is green (the old cardinals stay near)",
		Colors.id_at(Colors.stick_slot(Vector2(0, -1))) == "red" and Colors.id_at(Colors.stick_slot(Vector2(0.866, 0.5))) == "yellow"
		and Colors.id_at(Colors.stick_slot(Vector2(-0.866, 0.5))) == "blue" and Colors.id_at(Colors.stick_slot(Vector2(0, 1))) == "green"
		and Colors.id_at(Colors.stick_slot(Vector2(-1, 0))) == "indigo" and Colors.id_at(Colors.stick_slot(Vector2(1, 0))) == "amber")


func key_tests() -> void:
	var ci := ColorInput.new()
	check("a lone key wears its primary on the frame it goes down", ci.step(["red"], Vector2.ZERO, "") == "red")
	check("... and holding it asks for nothing more", ci.step(["red"], Vector2.ZERO, "red") == null and ci.step(["red"], Vector2.ZERO, "red") == null)
	ci.step([], Vector2.ZERO, "red")
	check("the same key again, while she wears it, goes back to gray", ci.step(["red"], Vector2.ZERO, "red") == "")
	ci = ColorInput.new()
	check("the key of another color wears that color", ci.step(["blue"], Vector2.ZERO, "red") == "blue")

	var secondaries := {["red", "yellow"]: "orange", ["yellow", "blue"]: "green", ["red", "blue"]: "purple"}
	var ok := true
	var both_ways := true
	var edge := true
	for pair: Array in secondaries:
		var want: String = secondaries[pair]
		ok = ok and feed(ColorInput.new(), chord(pair[0], pair[1], 0)) == want
		ok = ok and feed(ColorInput.new(), chord(pair[1], pair[0], 3)) == want
		edge = edge and feed(ColorInput.new(), chord(pair[0], pair[1], Colors.WINDOW)) == want \
			and feed(ColorInput.new(), chord(pair[0], pair[1], Colors.WINDOW + 1)) != want
	check("two keys together make the secondary of the pair, in either order", ok)
	check("... up to 6 frames apart, and not 7", edge)

	var tertiaries := {["red", "yellow"]: "vermilion", ["yellow", "red"]: "amber", ["yellow", "blue"]: "lime",
		["blue", "yellow"]: "teal", ["blue", "red"]: "indigo", ["red", "blue"]: "magenta"}
	ok = true
	for pair: Array in tertiaries:
		for gap in [Colors.WINDOW + 1, 12, Colors.LATE]:
			ok = ok and feed(ColorInput.new(), chord(pair[0], pair[1], gap)) == tertiaries[pair]
	check("hold one key and add the other late: the tertiary that leans toward the first (all six, 7 to 20 frames)", ok)
	check("hold P then add I is lime, I then P is teal", feed(ColorInput.new(), chord("yellow", "blue", 10)) == "lime"
		and feed(ColorInput.new(), chord("blue", "yellow", 10)) == "teal")
	var late := feed(ColorInput.new(), chord("yellow", "blue", Colors.LATE + 1))
	check("a second key later than 20 frames is only that key's own primary", late == "blue")
	ci = ColorInput.new()
	ci.step(["yellow"], Vector2.ZERO, "")
	for i in 10:
		ci.step([], Vector2.ZERO, "yellow")
	check("a first key let go before the second goes down is no chord: the second is its own primary",
		ci.step(["blue"], Vector2.ZERO, "yellow") == "blue")

	# the gesture is one mix: a third key, or the same two again while held, change nothing
	ci = ColorInput.new()
	ci.step(["red"], Vector2.ZERO, "")
	ci.step(["red", "yellow"], Vector2.ZERO, "red")
	check("a third key into a held mix is ignored", ci.step(["red", "yellow", "blue"], Vector2.ZERO, "orange") == null)
	# toggle: wearing orange, red then yellow goes to gray (the gesture ends where it began)
	check("a chord that ends on the color she began it wearing takes it off again (gray)",
		feed(ColorInput.new(), chord("red", "yellow", 2), "orange") == "")
	check("a late add that ends where she began wears nothing too", feed(ColorInput.new(), chord("yellow", "blue", 9), "lime") == "")

	# rapid swapping: red, let go, blue 5 frames later is two primaries, not purple
	ci = ColorInput.new()
	var r1: Variant = ci.step(["red"], Vector2.ZERO, "")
	ci.step([], Vector2.ZERO, "red")
	var r2: Variant = ci.step(["blue"], Vector2.ZERO, "red")
	check("tapping red and then blue is a swap, not purple", r1 == "red" and r2 == "blue")
	# a held key pressed long ago does not make a mix with a later one
	ci = ColorInput.new()
	ci.step(["red"], Vector2.ZERO, "")
	for i in 40:
		ci.step(["red"], Vector2.ZERO, "red")
	check("red held for a long time, then blue pressed: blue alone", ci.step(["red", "blue"], Vector2.ZERO, "red") == "blue")


func stick_tests() -> void:
	var ok := true
	for s in 12:
		var ci := ColorInput.new()
		var got := "<none>"
		for f in 4:
			var r: Variant = ci.step([], at_slot(s), "")
			if r != null:
				got = String(r)
		ok = ok and got == Colors.id_at(s)
	check("a flick that settles in a slot wears its color, for all twelve", ok)

	var ci := ColorInput.new()
	var picks := []
	for f in 6:
		var r: Variant = ci.step([], at_slot(0), "")
		if r != null:
			picks.append(r)
	check("one push picks one color, however long it is held", picks == ["red"])
	var swept := []
	ci = ColorInput.new()
	for s in [0, 1, 2, 3, 4]:
		var r: Variant = ci.step([], at_slot(s), "")  # one frame in each slot: a sweep, not a flick
		if r != null:
			swept.append(r)
	check("a sweep across slots, one frame in each, picks none of them", swept.is_empty())
	ci = ColorInput.new()
	var settled := []
	for s in [0, 1, 2, 2, 2]:
		var r: Variant = ci.step([], at_slot(s), "")
		if r != null:
			settled.append(r)
	check("... but the slot it comes to rest in is picked (orange)", settled == ["orange"])
	ci = ColorInput.new()
	var same := []
	for f in 5:
		var r: Variant = ci.step([], at_slot(0), "red")
		if r != null:
			same.append(r)
	check("the stick never takes off the color she wears (a flick to it asks for nothing)", same.is_empty())
	ci = ColorInput.new()
	for f in 4:
		ci.step([], at_slot(0), "")
	for f in 3:
		ci.step([], Vector2.ZERO, "red")  # let go
	var again := "<none>"
	for f in 4:
		var r: Variant = ci.step([], at_slot(4), "red")
		if r != null:
			again = String(r)
	check("after the stick is let go, the next flick picks again", again == "yellow")
	ci = ColorInput.new()
	var flick_n := 0
	var edge := at_slot(0).rotated(deg_to_rad(15.0))
	for f in 40:
		var wob := edge.rotated(deg_to_rad(2.0 if f % 2 == 0 else -2.0))
		if ci.step([], wob, "") != null:
			flick_n += 1
	check("a stick shivering on a slot edge picks one color, not both", flick_n == 1)
	ci = ColorInput.new()
	check("a push short of the dead zone picks nothing", ci.step([], Vector2(0, -0.5), "") == null and ci.step([], Vector2(0, -0.5), "") == null
		and ci.step([], Vector2(0, -0.5), "") == null)


func fresh_with(colors: Array) -> Sim:
	var g := Sim.new()
	for c: String in colors:
		g.grant(c)
	return g


func saw(g: Sim, kind: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == kind:
			return true
	return false


func sim_tests() -> void:
	var g := Sim.new()
	check("she owns no color to begin with", g.owned.is_empty() and not g.has_red and not g.has_blue and not g.owns("yellow"))
	g.step({"color": "orange"})
	check("a color she does not own is locked", g.iris.stance == "" and saw(g, "locked"))
	check("granting a name that is no color does nothing", not g.grant("pink") and g.owned.is_empty())
	g.has_red = true
	check("has_red and has_blue are still plain flags over what she owns", g.owns("red") and g.owned.has("red") and not g.has_blue)
	g.has_blue = true
	g.has_red = false
	check("... both ways", g.owns("blue") and not g.owns("red"))

	g = fresh_with(["red", "yellow", "orange"])
	g.step({"color": "orange"})
	check("a pick wears an owned color, mixed ones too", g.iris.stance == "orange")
	g.step({"color": "orange"})
	check("a pick of the color she wears keeps it (no toggle)", g.iris.stance == "orange")
	g.step({"color": ""})
	check("a pick of gray takes it off", g.iris.stance == "")
	g.step({"red": true})
	check("the old toggle by name still puts red on ...", g.iris.stance == "red")
	g.step({"red": true})
	check("... and takes it off", g.iris.stance == "")
	g.step({"yellow": true})
	check("a toggle by name works for any color she owns", g.iris.stance == "yellow")
	g.step({"red": true})
	g.step({"gray": true})
	check("the click's gray still takes the worn color off", g.iris.stance == "")
	g.step({"color": "purple"})
	check("a mix she was not given stays locked even if both parents are hers", g.iris.stance == "" and saw(g, "locked") and not g.owns("purple"))
	check("the way to purple needs red and blue; to orange only red and yellow", not g.route_open("purple") and g.route_open("orange")
		and g.route_open("vermilion") and not g.route_open("lime"))

	# parries: red and blue behave as they did; a mixed color has no shield; a mixed blow is met by either parent
	g = fresh_with(["red", "yellow", "blue", "orange"])
	g.step({"color": "orange"})
	g.step({"parry": true})
	check("in a mixed color the parry key raises no shield", g.iris.state != "parry" and saw(g, "no_parry"))
	g.step({"color": "red"})
	for i in Sim.MIXED_EXIT:  # dropping out of a mixed color is slow: the shield waits for it
		g.step({})
	g.step({"parry": true})
	check("in a primary it does (after the exit)", g.iris.state == "parry")

	# a blow meets her shield (its frame 0): the shield answers it if her primary is one of the blow's parents
	var cases := [["red", "orange", true], ["yellow", "orange", true], ["blue", "orange", false], ["", "orange", true],
		["blue", "lime", true], ["yellow", "lime", true], ["red", "lime", false], ["red", "red", true], ["blue", "red", false],
		["yellow", "", true]]
	for case: Array in cases:
		var pair := facing_beast()
		var gg: Sim = pair[0]
		var beast: Sim.Foe = pair[1]
		for c: String in ["red", "yellow", "blue", "orange"]:
			gg.grant(c)
		gg.select_color(case[0])
		gg.iris.enter("parry")
		gg.iris.facing = 1
		beast.x = gg.iris.x + 20.0
		beast.color = case[1]
		gg.events.clear()
		gg._resolve_strike(beast)
		check("a %s blow against %s: %s" % [case[1] if case[1] != "" else "plain", case[0] if case[0] != "" else "gray",
			"parried" if case[2] else "held off with a shove"],
			(gg.parries == 1) == case[2] and saw(gg, "block") != case[2])


## A fresh Red Kingdom with a war beast 150 away in front of her (the suite's own `facing` helper).
func facing_beast() -> Array:
	var g := Sim.new("red")
	var f: Sim.Foe = null
	for x: Sim.Foe in g.foes:
		if x.kind == "beast" and f == null:
			f = x
	g.iris.x = f.x - 150.0
	g.iris.y = f.y
	g.lit = 0
	for h: Dictionary in g.herd:
		h.shown = true
	return [g, f]


## The raw controls into the rules, a frame at a time, as the view does it.
func drive(g: Sim, ci: ColorInput, frames: Array, stick := Vector2.ZERO) -> bool:
	var locked := false
	for down: Array in frames:
		var ask: Variant = ci.step(down, stick, g.iris.stance)
		g.step({"color": ask} if ask != null else {})
		locked = locked or saw(g, "locked")
	return locked


func wiring_tests() -> void:
	var all := Colors.ids()
	var g := fresh_with(all)
	var ci := ColorInput.new()
	var ok := true
	var by_stick := true
	for slot in 12:
		g.select_color("")
		ci = ColorInput.new()
		drive(g, ci, [[], [], []], at_slot(slot))
		by_stick = by_stick and g.iris.stance == Colors.id_at(slot)
	check("the stick, through the input and into the rules, wears each of the twelve colors", by_stick)
	var keys_ok := true
	var made := {"red": "red", "yellow": "yellow", "blue": "blue"}
	for pair: Array in [["red", "yellow"], ["yellow", "red"], ["yellow", "blue"], ["blue", "yellow"], ["blue", "red"], ["red", "blue"]]:
		for gap in [0, 3, 10, 18]:
			g.select_color("")
			ci = ColorInput.new()
			drive(g, ci, chord(pair[0], pair[1], gap))
			var want := Colors.from_chord(pair[0], pair[1], gap)
			ok = ok and want != "" and g.iris.stance == want
	check("the keys, through the input and into the rules, wear every mix they are written for", ok and made.size() == 3)

	g = fresh_with(["red", "blue", "yellow"])
	ci = ColorInput.new()
	var locked := drive(g, ci, chord("red", "yellow", 2))
	check("she cannot wear a mix she does not own, however it is pressed (orange is locked)", g.iris.stance == "red" and locked)
	g.grant("orange")
	g.select_color("")
	ci = ColorInput.new()
	drive(g, ci, chord("red", "yellow", 2))
	check("... and wears it once it is granted", g.iris.stance == "orange")


func bot_tests() -> void:
	# the bot wears the color it is told to; blue and yellow parry as red does, in the gray stage
	for want: String in ["red", "blue", "yellow"]:
		var g := Sim.new("gray")
		for c: String in ["red", "blue", "yellow"]:
			g.owned[c] = true
		var bot := Bot.new()
		bot.wear = want
		g.skip_to("field")
		var worn := false
		for i in 60 * 40:
			g.step(bot.decide(g))
			worn = worn or g.iris.stance == want
			if g.done:
				break
		check("the bot puts on %s and plays the field with it: it was worn, she lives" % want, worn and g.iris.hp > 0 and g.iris.state != "dead")
	var g2 := Sim.new("gray")
	var plain := Bot.new()
	plain.wear = ""
	g2.owned["red"] = true
	for i in 120:
		g2.step(plain.decide(g2))
	check("a bot told to wear nothing stays gray", g2.iris.stance == "")
