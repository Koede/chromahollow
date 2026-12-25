extends SceneTree
## What is taken in a world is still hers back in the hub, and every world's end card leads there.
## Run: godot --headless --path godot -s tests/test_carry.gd

var failed := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("FAIL ", what)


func _init() -> void:
	var m: Node2D = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	var worlds: Array = ["blue", "yellow", "purple", "green", "orange", "vermilion", "amber", "lime", "teal", "indigo", "magenta"]
	for w: String in worlds:
		m.game = null
		m.taken = {}
		m.met = {}
		m._begin(w, "", {"hub": true, "owned": ["red"], "has_axe": true})
		m.game.grant(w)
		m.game.lent.erase(w)   # a leaning color is only lent until its keeper falls
		m.game.survivors.met["someone"] = true
		m.game.done = true
		m.end_t = m.YELLOW_CARD + 100
		if w == "yellow":
			var e := InputEventKey.new()   # its card says R
			e.pressed = true
			e.physical_keycode = KEY_R
			m._unhandled_input(e)
		else:
			m.pressed = {"light": true}    # the others say ANY KEY
			m._physics_process(1.0 / 60.0)
		_check(m.stage == "home" and m.game.hub != null, "%s: the end leads to the hub (at %s)" % [w, m.stage])
		_check(m.game.owns(w) and m.game.owns("red"), "%s: its color and red are hers in the hub" % w)
		_check(m.game.survivors.met.has("someone"), "%s: who she met there is remembered" % w)
	# the last card says R (START): both answer it, and it does not begin the hall again
	for press: String in ["key", "pad"]:
		m.game = null
		m.taken = {}
		m.met = {}
		m._begin("final", "", {"owned": ["red", "blue", "yellow"], "has_axe": true})
		m.game.done = true
		m.end_t = m.FinaleView.CARD + 1
		var e: InputEvent
		if press == "key":
			e = InputEventKey.new()
			e.physical_keycode = KEY_R
		else:
			e = InputEventJoypadButton.new()
			e.button_index = JOY_BUTTON_START
		e.pressed = true
		m._unhandled_input(e)
		_check(m.stage == "home" and m.game.hub != null and m.game.owns("blue"), "the last card: %s leads to the hub (at %s)" % [press, m.stage])
	print("test_carry: %s" % ("ok" if failed == 0 else "%d failed" % failed))
	quit(1 if failed > 0 else 0)
