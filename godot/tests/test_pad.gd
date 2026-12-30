extends SceneTree
## Checks for playing on a controller (pad.gd and main.gd): the buttons' names, the rumble table, and the pause
## card's buttons, by pressing them.
## Run: godot --headless --path godot -s tests/test_pad.gd

const Pad := preload("res://pad.gd")
var failed := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("FAIL  " + what)


func _press(m: Node, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = true
	m._unhandled_input(e)


func _initialize() -> void:
	_check(Pad.family("Sony DualSense") == "ps" and Pad.family("PS4 Controller") == "ps", "a PlayStation pad is known")
	_check(Pad.family("Nintendo Switch Pro Controller") == "nintendo", "a Nintendo pad is known")
	_check(Pad.family("Xbox Series X Controller") == "xbox" and Pad.family("") == "xbox", "anything else reads as Xbox")
	_check(Pad.word("X", "ps") == "SQUARE" and Pad.word("A", "nintendo") == "B" and Pad.word("STICK", "ps") == "STICK", "button names")
	_check(Pad.rumble_of({"type": "hit", "heavy": true}) == Pad.HEAVY_HIT and Pad.rumble_of({"type": "jump"}).is_empty(), "what rumbles")

	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.saving = false
	_press(m, JOY_BUTTON_START)
	_check(m.paused and m.on_pad, "Start pauses")
	var shapes: bool = m.shapes
	var rumble: bool = m.rumble
	var hollow: bool = m.hollow
	_press(m, JOY_BUTTON_LEFT_SHOULDER)
	_press(m, JOY_BUTTON_RIGHT_SHOULDER)
	_press(m, JOY_BUTTON_X)
	_check(m.shapes != shapes and m.rumble != rumble and m.hollow != hollow, "the pause card's settings")
	_press(m, JOY_BUTTON_A)
	_check(m.paused and not m.pressed.has("jump"), "a play button does nothing while paused")
	_press(m, JOY_BUTTON_B)
	_check(not m.paused and not m.pressed.has("dodge"), "B goes back to the game without a dodge")
	m.wheel.open = true
	_press(m, JOY_BUTTON_DPAD_DOWN)
	_check(m.wheel_fav == 3 and not m.wheel_assign, "the d-pad picks a favorite on the wheel")
	m.wheel.open = false
	m.wheel_fav = 0
	_press(m, JOY_BUTTON_DPAD_DOWN)
	_check(m.wheel_fav == 0, "and only there")
	m.pad_family = "ps"
	_check(m._key("parry") == "R1" and m._key("jump") == "CROSS", "prompts use the pad's own names")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_J
	e.pressed = true
	m._unhandled_input(e)
	_check(m._key("parry") == "L", "and the keys' names once a key is pressed")
	print("test_pad: %s" % ("ok" if failed == 0 else "%d failed" % failed))
	quit(1 if failed > 0 else 0)
