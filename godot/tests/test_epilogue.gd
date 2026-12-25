extends SceneTree
## After the ending: walking away from the standing keeper (she stays), the fire the survivors sit round, and the record of
## endings seen. Run: godot --headless --path godot -s tests/test_epilogue.gd

const Sim := preload("res://sim.gd")
const Finale := preload("res://finale.gd")
const Epilogue := preload("res://epilogue.gd")
const Scarf := preload("res://scarf.gd")
const Colors := preload("res://colors.gd")

const PATH := "user://test_endings.json"
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


## A hall with the keeper already standing, and her beside the hall's west end.
func standing() -> Sim:
	var g := Sim.new("final", {"owned": ["red", "yellow", "blue"], "has_axe": true})
	g.iris.x = float(g.finale.arena[0]) + 60.0
	g.iris.y = g.ground
	for i in 30:
		g.step({})
	g.finale.keeper.hp = 1
	for i in 5:
		g.step({})
	return g


func _init() -> void:
	var g := standing()
	check("the keeper stands, and the way back is open", g.finale.mode == "stand" and g.locked.x < 0.0)
	var seen := {}
	var ids: Array = []
	for i in 900:
		g.step({"left": g.finale.mode == "stand"})
		for e: Dictionary in g.events:
			seen[e.type] = true
			if e.type == "ending":
				ids.append(e.id)
		if g.done:
			break
	check("walking away is the choice to stay", g.finale.choice == "stay" and seen.has("stayed"))
	check("the ending is \"stay\", told once", g.done and ids == ["stay"])
	check("she keeps every color", g.owns("red") and g.owns("yellow") and g.owns("blue"))
	check("nothing was released or kept", not seen.has("release_begin") and not seen.has("keep"))
	g = standing()
	g.iris.x = float(g.finale.arena[0]) - 40.0
	for i in 30:
		g.step({})
	check("stepping just outside the hall is not yet a choice", g.finale.mode == "stand" and g.finale.choice == "")

	var carry := {"hub": true, "from": "sable_yard", "has_axe": true, "owned": ["red", "blue"],
		"met": ["drummer", "chorister"], "epilogue": "stay"}
	var h := Sim.new("home", carry)
	var there := h.survivors.in_hub()
	var near := there.size() == 2
	for s: Dictionary in there:
		near = near and absf(float(s.x) - Epilogue.FIRE_X) <= 200.0
	check("after staying, those she met sit round the fire", near)
	var talks: Array = []
	h.iris.x = Epilogue.FIRE_X
	h.iris.y = h.stand_y(Epilogue.FIRE_X)
	for i in 200:
		h.step({})
		for e: Dictionary in h.events:
			if e.type == "survivor_talk":
				talks.append(h.frame)
	check("they speak one at a time", talks.size() == 2 and int(talks[1]) - int(talks[0]) >= 180)
	carry.epilogue = "bloom"
	h = Sim.new("home", carry)
	var xs: Array = []
	for s: Dictionary in h.survivors.in_hub():
		xs.append(int(s.x))
	check("after any other ending they keep their own places", xs == [260, 1065])

	var v := Sim.new("home", {"hub": true, "has_axe": true, "owned": ["red"]})
	var spots: Array = [Epilogue.FIRE_X, Epilogue.MARK_X - 18.0, Epilogue.MARK_X, Epilogue.MARK_X + 18.0]
	for i in 12:
		spots.append(Epilogue.FIRE_X + (-1.0 if i % 2 == 0 else 1.0) * 30.0 * float(i / 2 + 1))
	for s: Dictionary in v.survivors.settled:
		if ["red", "vermilion", "amber", "lime", "teal", "indigo", "magenta"].has(s.world):
			spots.append(float(s.x))
	var flat := true
	for x: float in spots:
		var over_pit := false
		for pit: Array in v.pits:
			over_pit = over_pit or (x > float(pit[0]) and x < float(pit[1]))
		flat = flat and not over_pit and v.stand_y(x) == v.ground
	check("the fire, the seats, the candles and the new neighbors stand on open ground", flat)

	check("the scarf keeps the order she took them in", Epilogue.in_order(["blue", "red", "amber"], ["red", "yellow", "blue"]) == ["blue", "red", "yellow"])
	var scarf := Scarf.new()
	scarf.reset(Vector2(100, 100), 1, 0.3)
	scarf.step(Vector2(100, 100), Vector2.ZERO, 1, 0.3, 200.0, false)
	var img: Image = scarf.image(Vector2.ZERO, Colors.ids(), 1.0, Color(0, 0, 0, 0)).image
	var found := {}
	for y in img.get_height():
		for x in img.get_width():
			var px := img.get_pixel(x, y)
			for id: String in Colors.ids():
				var rgb := Colors.rgb(id)
				for want: Color in [rgb, rgb.lightened(0.4), rgb.darkened(0.45)]:   # the cloth is lit, plain or in shade
					if px.a > 0.5 and absf(px.r - want.r) < 0.006 and absf(px.g - want.g) < 0.006 and absf(px.b - want.b) < 0.006:
						found[id] = true
	check("twelve colors all show on the scarf (missing: %s)" % str(Colors.ids().filter(func(id: String) -> bool: return not found.has(id))), found.size() == 12)

	DirAccess.remove_absolute(PATH)
	var rec := Epilogue.load_record(PATH)
	check("no file, no record", rec.is_empty())
	Epilogue.remember(rec, "ash", PATH)
	Epilogue.remember(rec, "ash", PATH)
	Epilogue.remember(rec, "nonsense", PATH)
	Epilogue.remember(rec, "stay", PATH)
	check("each ending is saved once and read back", Epilogue.load_record(PATH) == ["ash", "stay"])
	check("the count reads out of five", Epilogue.count_line(rec) == "2 OF 5 ENDINGS SEEN")
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	check("a broken file is an empty record", Epilogue.load_record(PATH).is_empty())
	DirAccess.remove_absolute(PATH)
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)
