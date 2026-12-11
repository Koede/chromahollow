extends RefCounted
## Turns the raw color controls into the color she should wear. One step a frame, no engine input
## read here: the view feeds it, and the tests feed it by hand.
##
## Keys: the three primaries each have a key. A press wears that primary at once (no wait). A second
## key pressed while the first is held either upgrades it:
##   - within Colors.WINDOW frames of the first: the secondary of the pair (red + yellow: orange)
##   - after the window and within Colors.LATE frames: the tertiary that leans toward the first key
##     (hold yellow, add blue: lime; hold blue, add yellow: teal)
## A key press that leaves her wearing the color she wore when the gesture began takes it off again
## (gray), as before: "U again goes back to gray".
##
## Stick: twelve 30 degree slots. A flick that settles in a slot wears that slot's color and never
## takes it off (the stick's click is the way back to gray, handled by the view).
##
## `step` returns null when nothing is asked, or the color to wear as a string ("" is gray). The rules
## take it as `{"color": it}` and do not toggle.

const Colors := preload("res://colors.gd")

var _held := {}          # primary id -> frames since its press (0 on the frame it went down)
var _first := ""         # the key a gesture began with, "" when none
var _before := ""        # what she wore when it began
var _done := false       # the gesture has already made its mix: later presses wait for the keys to be let go
var _slot := -1          # the slot the stick is in now (with hysteresis), -1 inside the dead zone
var _settled := 0        # frames the stick has been in it
var _picked := -1        # the slot already picked this push, so one push picks one color
var _live := false       # the stick has been pushed past the dead zone and not yet let go


## `down`: the primary ids whose keys are down this frame (a key tapped and let go between two frames
## is still listed on the frame it was pressed). `stick`: the right stick. `stance`: what she wears.
func step(down: Array, stick: Vector2, stance: String) -> Variant:
	var out: Variant = _keys(down, stance)
	var picked: Variant = _stick(stick, stance)
	return picked if picked != null else out


func _keys(down: Array, stance: String) -> Variant:
	var fresh := []
	for id: String in _held.keys():
		if not down.has(id):
			_held.erase(id)
		else:
			_held[id] += 1
	for id: String in down:
		if not _held.has(id):
			_held[id] = 0
			fresh.append(id)
	if _held.is_empty():
		_first = ""
		_done = false
	var out: Variant = null
	for id: String in fresh:
		var target := id
		if _first != "" and _held.has(_first) and id != _first and int(_held[_first]) <= Colors.LATE:
			if _done:
				continue  # one gesture, one mix
			target = Colors.from_chord(_first, id, int(_held[_first]))
			if target == "":
				continue
			_done = true
		else:
			# a fresh gesture (the first key, or one pressed too late to join the one held)
			_first = id
			_before = stance
			_done = false
		out = "" if target == _before else target
	return out


func _stick(stick: Vector2, stance: String) -> Variant:
	var len := stick.length()
	if len < Colors.RELEASE or (not _live and len < Colors.DEAD):
		if len < Colors.RELEASE:
			_live = false
			_slot = -1
			_settled = 0
			_picked = -1
		return null
	_live = true
	var s := Colors.stick_slot(stick, _slot)
	if s < 0:
		return null  # between the two thresholds: it keeps the slot it had
	if s != _slot:
		_slot = s
		_settled = 1
	else:
		_settled += 1
	if _settled >= Colors.SETTLE and _slot != _picked:
		_picked = _slot
		var id := Colors.id_at(_slot)
		if id != stance:
			return id
	return null


## What the ring should show: the slot the stick points into, or -1.
func slot() -> int:
	return _slot


## Is a color key down, or the stick pushed out? (The view shows the ring while it is.)
func active() -> bool:
	return _live or not _held.is_empty()
