extends CanvasLayer
## On-screen controls for a phone or tablet: a floating stick on the left for movement and, on the
## right, buttons for jump, the sword (J), the axe (K), the shield (L), the dodge, the four color
## keys (U I O P), and small ones for gray, pause and restart.
##
## It reuses the keyboard rather than adding a way in beside it: each control presses and releases
## the very key it stands for (Input.parse_input_event), so the game and its rules read it exactly
## as they read a keyboard, and nothing in the rules or the tests knows touch exists. The view is
## 320x180 art frame; the buttons are laid out in those units and the ones on the right and bottom
## edges are moved out by however much the view is bigger (384x216), so they sit at the edges.
##
## It stays hidden until it is needed: on a touch device (a phone's browser, or any screen that
## reports touch) it shows, and on a desktop it shows on the first finger that touches the screen.

const STICK_ZONE_X := 140.0       # a touch left of this (and below the top row) takes the stick
const STICK_RADIUS := 24.0
const STICK_DEAD := 0.4           # as the controller's stick: sideways past 0.4,
const STICK_DEAD_V := 0.6         # up or down past 0.6 (so a tilted run never turns J into a plunge)
const GRAY_PAD := JOY_BUTTON_RIGHT_STICK
const GRAY_DEVICE := 99      # no real pad: main.gd tells the touch button's press from a controller's
const CHORD := -2                  # a button that stands for two color keys at once: blue and yellow, which make green

## id: [center, radius, key, color]; held while the finger is down
const BUTTONS := {
	"jump":   [Vector2(294, 142), 15.0, KEY_SPACE, Color(0.85, 0.85, 0.9)],
	"light":  [Vector2(266, 154), 13.0, KEY_J, Color(0.85, 0.85, 0.9)],
	"heavy":  [Vector2(270, 124), 11.0, KEY_K, Color(0.85, 0.85, 0.9)],
	"parry":  [Vector2(241, 146), 11.0, KEY_L, Color(0.6, 0.75, 0.95)],
	"dodge":  [Vector2(296, 112), 11.0, KEY_SHIFT, Color(0.85, 0.85, 0.9)],
	"red":    [Vector2(228, 18), 9.0, KEY_U, Color(0.9, 0.25, 0.25)],
	"blue":   [Vector2(250, 18), 9.0, KEY_I, Color(0.3, 0.45, 0.95)],
	"green":  [Vector2(272, 18), 9.0, CHORD, Color(0.3, 0.8, 0.4)],
	"yellow": [Vector2(294, 18), 9.0, KEY_P, Color(0.95, 0.85, 0.3)],
	"shine":  [Vector2(240, 118), 9.0, KEY_E, Color(0.95, 0.85, 0.3)],   # the Golden Sanctum: held
	"pause":  [Vector2(16, 28), 8.0, KEY_ESCAPE, Color(0.7, 0.7, 0.7)],
	"restart": [Vector2(36, 28), 8.0, KEY_R, Color(0.7, 0.7, 0.7)],
	"gray":   [Vector2(206, 18), 9.0, -1, Color(0.6, 0.6, 0.6)],   # the stick's click: back to gray
}
const LABELS := {"jump": "^", "light": "J", "heavy": "K", "parry": "L", "shine": "E", "dodge": ">>", "pause": "II",
	"restart": "R", "gray": "-"}

var shown := false
var stick_touch := -1
var stick_origin := Vector2.ZERO
var stick_now := Vector2.ZERO
var finger := {}                  # touch index -> id of the button it holds
var held := {}                    # key -> true while pressed by this node
var paint: Control
var off := Vector2.ZERO           # how much bigger the view is than 320x180


## `force` shows it at once (tests, and a ?touch address on a desktop).
func _init(force := false) -> void:
	layer = 100
	shown = force


func _ready() -> void:
	off = (get_viewport().get_visible_rect().size - Vector2(320, 180)).max(Vector2.ZERO)
	process_mode = Node.PROCESS_MODE_ALWAYS
	paint = Control.new()
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.draw.connect(_paint)
	add_child(paint)
	if not shown and _touch_device():
		shown = true
	_apply()


func _touch_device() -> bool:
	if DisplayServer.is_touchscreen_available():
		return true
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		return bool(JavaScriptBridge.eval("(navigator.maxTouchPoints > 0) || ('ontouchstart' in window)", true))
	return false


func _apply() -> void:
	paint.visible = shown
	paint.queue_redraw()
	if shown:
		# a phone's screen is rarely 16:9, and whole-number scaling would leave wide black margins
		get_window().content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()


## Lets go of everything this node is holding, so a finger lost to the browser (a call, a swipe
## from the edge) never leaves her running.
func release_all() -> void:
	for key in held.keys():
		_set_key(key, false)
	finger.clear()
	stick_touch = -1
	stick_now = Vector2.ZERO
	if paint:
		paint.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not shown:
			shown = true
			_apply()
		if event.pressed:
			_down(event.index, event.position)
		else:
			_up(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)


func _down(index: int, pos: Vector2) -> void:
	var id := _button_at(pos)
	if id != "":
		finger[index] = id
		_press(id, true)
	elif stick_touch < 0 and pos.x < STICK_ZONE_X:
		# floating: the stick's middle is wherever the thumb lands
		stick_touch = index
		stick_origin = pos
		stick_now = pos
		_aim_keys()
	paint.queue_redraw()


func _up(index: int) -> void:
	if finger.has(index):
		_press(finger[index], false)
		finger.erase(index)
	if index == stick_touch:
		stick_touch = -1
		stick_now = stick_origin
		_aim_keys()
	paint.queue_redraw()


func _drag(index: int, pos: Vector2) -> void:
	if index == stick_touch:
		stick_now = pos
		_aim_keys()
		paint.queue_redraw()


## The stick's push, -1..1 on each side, with the thumb's reach taken as STICK_RADIUS.
func stick_vector() -> Vector2:
	if stick_touch < 0:
		return Vector2.ZERO
	return (stick_now - stick_origin).limit_length(STICK_RADIUS) / STICK_RADIUS


func _aim_keys() -> void:
	var v := stick_vector()
	_set_key(KEY_A, v.x < -STICK_DEAD)
	_set_key(KEY_D, v.x > STICK_DEAD)
	_set_key(KEY_W, v.y < -STICK_DEAD_V)
	_set_key(KEY_S, v.y > STICK_DEAD_V)


## where a button is drawn and pressed: right-edge ones move right, bottom-edge ones move down
func _center(id: String) -> Vector2:
	var c: Vector2 = BUTTONS[id][0]
	return c + Vector2(off.x if c.x > 160.0 else 0.0, off.y if c.y > 90.0 else 0.0)


func _button_at(pos: Vector2) -> String:
	var best := ""
	var best_d := INF
	for id: String in BUTTONS:
		var b: Array = BUTTONS[id]
		var d := pos.distance_to(_center(id))
		if d <= float(b[1]) + 5.0 and d < best_d:   # a thumb is wider than the picture
			best = id
			best_d = d
	return best


func _press(id: String, down: bool) -> void:
	var key: int = BUTTONS[id][2]
	if key == CHORD:
		for k: int in [KEY_I, KEY_P]:
			_set_key(k, down)
		return
	if key < 0:
		if down:
			var e := InputEventJoypadButton.new()
			e.button_index = GRAY_PAD
			e.device = GRAY_DEVICE
			e.pressed = true
			Input.parse_input_event(e)
		return
	_set_key(key, down)


func _set_key(key: int, down: bool) -> void:
	if bool(held.get(key, false)) == down:
		return
	if down:
		held[key] = true
	else:
		held.erase(key)
	var e := InputEventKey.new()
	e.keycode = key as Key
	e.physical_keycode = key as Key
	e.pressed = down
	Input.parse_input_event(e)


func _paint() -> void:
	if not shown:
		return
	var font := ThemeDB.fallback_font
	for id: String in BUTTONS:
		var b: Array = BUTTONS[id]
		var on := finger.values().has(id)
		var c: Color = b[3]
		var ctr := _center(id)
		paint.draw_circle(ctr, b[1], Color(c.r, c.g, c.b, 0.55 if on else 0.22))
		paint.draw_arc(ctr, b[1], 0.0, TAU, 24, Color(c.r, c.g, c.b, 0.8), 1.0)
		if LABELS.has(id):
			paint.draw_string(font, ctr + Vector2(-b[1], 3.0), LABELS[id], HORIZONTAL_ALIGNMENT_CENTER,
				b[1] * 2.0, 8, Color(1, 1, 1, 0.8))
	# the stick: its ring where the thumb landed (or a faint one where it will), and the knob
	var base := stick_origin if stick_touch >= 0 else Vector2(44, 138 + off.y)
	paint.draw_arc(base, STICK_RADIUS, 0.0, TAU, 32, Color(1, 1, 1, 0.3 if stick_touch >= 0 else 0.15), 1.0)
	var knob := base + stick_vector() * STICK_RADIUS
	paint.draw_circle(knob, 9.0, Color(1, 1, 1, 0.4 if stick_touch >= 0 else 0.15))
