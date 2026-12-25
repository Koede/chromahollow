extends SceneTree
## Checks for the on-screen touch controls (touch.gd): that fingers press and release the same
## keys a keyboard would, so the game reads them unchanged.
## Run: godot --headless --path godot -s tests/test_touch.gd

const Touch := preload("res://touch.gd")
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func touch(t: Touch, index: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = down
	t._input(e)
	Input.flush_buffered_events()   # parsed events wait for the next frame; the game's poll sees them then


func drag(t: Touch, index: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	t._input(e)
	Input.flush_buffered_events()   # parsed events wait for the next frame; the game's poll sees them then


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var t := Touch.new(true)
	root.add_child(t)
	t.off = Vector2.ZERO   # these checks use the 320x180 layout
	await process_frame
	var k := func(code: Key) -> bool: return Input.is_physical_key_pressed(code)

	# the stick: pushed right it holds D, back to the middle it lets go, left holds A
	touch(t, 0, Vector2(60, 120), true)
	check("a touch only lands the stick, nothing is held", not k.call(KEY_D) and not k.call(KEY_A))
	drag(t, 0, Vector2(60 + 20, 120))
	check("stick right holds D", k.call(KEY_D) and not k.call(KEY_A))
	drag(t, 0, Vector2(60 + 4, 120))
	check("a small push inside the dead zone lets D go", not k.call(KEY_D))
	drag(t, 0, Vector2(60 - 22, 120))
	check("stick left holds A", k.call(KEY_A) and not k.call(KEY_D))
	drag(t, 0, Vector2(60 - 22, 120 - 22))
	check("stick up-left holds W and A", k.call(KEY_W) and k.call(KEY_A))
	touch(t, 0, Vector2(38, 98), false)
	check("lifting the finger lets go of all of it", not k.call(KEY_A) and not k.call(KEY_W))

	# buttons, and two at once
	var jump: Vector2 = Touch.BUTTONS.jump[0]
	var light: Vector2 = Touch.BUTTONS.light[0]
	touch(t, 1, jump, true)
	touch(t, 2, light + Vector2(2, 2), true)
	check("jump and sword held together", k.call(KEY_SPACE) and k.call(KEY_J))
	touch(t, 1, jump, false)
	check("lifting jump leaves the sword held", not k.call(KEY_SPACE) and k.call(KEY_J))
	touch(t, 2, light, false)

	# every color key, and a chord of two
	var keys := {"red": KEY_U, "blue": KEY_I, "yellow": KEY_P}   # green is a chord, checked below
	for id: String in keys:
		touch(t, 3, Touch.BUTTONS[id][0], true)
		check("%s button holds its key" % id, k.call(keys[id]))
		touch(t, 3, Touch.BUTTONS[id][0], false)
		check("%s button lets go" % id, not k.call(keys[id]))
	touch(t, 3, Touch.BUTTONS.red[0], true)
	touch(t, 4, Touch.BUTTONS.blue[0], true)
	check("red and blue chord", k.call(KEY_U) and k.call(KEY_I))
	t.release_all()
	Input.flush_buffered_events()
	check("release_all lets go of everything", not k.call(KEY_U) and not k.call(KEY_I))

	# the stick does not take a touch that lands on the right half where there is no button
	touch(t, 5, Vector2(200, 100), true)
	check("a touch on the right with no button does nothing", t.stick_touch < 0)
	touch(t, 5, Vector2(200, 100), false)

	# the other buttons exist and are on screen
	for id: String in Touch.BUTTONS:
		var b: Array = Touch.BUTTONS[id]
		var p: Vector2 = b[0]
		check("%s button is inside the 320x180 view" % id, p.x - b[1] >= 0 and p.x + b[1] <= 320 and p.y - b[1] >= 0 and p.y + b[1] <= 180)

	# there is no green key: the green button holds blue and yellow together
	touch(t, 5, t._center("green"), true)
	check("the green button holds I and P, and not the color wheel's O", k.call(KEY_I) and k.call(KEY_P) and not k.call(KEY_O))
	touch(t, 5, t._center("green"), false)
	check("... and lets both go", not k.call(KEY_I) and not k.call(KEY_P))
	touch(t, 6, t._center("shine"), true)
	check("the shine button holds E", k.call(KEY_E))
	touch(t, 6, t._center("shine"), false)
	print("%d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
