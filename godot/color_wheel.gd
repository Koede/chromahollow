extends RefCounted
## The quick-select color wheel: hold a key (O, or the left trigger), time slows, the twelve slots
## show, and aiming at one and letting go wears it. It sits beside the timed chords (color_input.gd),
## which stay: the wheel is the way to a color she has no chord memorized for, or a calm moment to
## choose one in. No engine input is read here: the view feeds `step`, the tests feed it by hand.
##
## Aiming: the right stick points at a slot (Colors.stick_slot); without a stick, `cycle` (-1 or 1,
## one press) walks the hover through the colors she owns, in slot order, from what she wears.
## Favorites: FAVORITES slots, each a color id or "". While the wheel is open, `fav` (1 to 4) wears
## favorite number n at once; `assign` with `fav` stores the aimed-at color in favorite n instead.
## Letting go with a slot aimed wears it (nothing aimed: nothing changes, so a tap cancels).
##
## While it is open the view runs the game one frame in WHEEL_SLOW and stops the stick from also
## flicking colors through color_input.

const Colors := preload("res://colors.gd")

const FAVORITES := 4
const WHEEL_SLOW := 4     # the game runs one frame in this many while the wheel is held

var open := false
var hover := -1           # the slot aimed at, -1 for none
var favorites: Array = ["red", "blue", "yellow", ""]
var _near := -1


## Run one frame. `held`: the wheel key is down. `stick`: the right stick. `owns`: Callable(id) -> bool.
## Returns null, or the color id to wear ("" never comes from here: the click of the stick is gray).
func step(held: bool, stick: Vector2, stance: String, owns: Callable, cycle := 0, fav := 0, assign := false) -> Variant:
	var out: Variant = null
	if held and not open:
		open = true
		hover = -1
		_near = -1
	if open:
		if stick.length() >= Colors.DEAD:
			_near = Colors.stick_slot(stick, _near)
			hover = _near
		elif stick.length() < Colors.RELEASE and cycle == 0 and _near >= 0 and hover == _near:
			pass  # a stick let go keeps what it was aimed at, so the press can be let go after it
		if cycle != 0:
			hover = _walk(hover, cycle, stance, owns)
			_near = hover
		if fav >= 1 and fav <= FAVORITES:
			if assign:
				if hover >= 0 and owns.call(Colors.id_at(hover)):
					favorites[fav - 1] = Colors.id_at(hover)
			else:
				var id := String(favorites[fav - 1])
				if id != "" and owns.call(id) and id != stance:
					out = id
	if open and not held:
		open = false
		if out == null and hover >= 0:
			var id := Colors.id_at(hover)
			if owns.call(id) and id != stance:
				out = id
		hover = -1
		_near = -1
	return out


## The next owned slot from `from` (or from what she wears when nothing is aimed), either way round.
func _walk(from: int, dir: int, stance: String, owns: Callable) -> int:
	var start := from if from >= 0 else Colors.slot_of(stance)
	var s := start
	for i in Colors.SLOTS:
		s = posmod(s + dir, Colors.SLOTS)
		if owns.call(Colors.id_at(s)):
			return s
	return start
