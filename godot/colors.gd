extends RefCounted
## The color registry: every color she can ever wear, as data. The wheel is twelve 30 degree slots
## (the color-system doc, sections 3 and 5): three primaries, three secondaries between them, and a
## tertiary on each side of every secondary. Nothing here changes how the game plays by itself; the
## rules (sim.gd) and the view (main.gd) ask this file what a color is.
##
## A world that brings a color in does not touch the input: it grants the color
## (`Sim.grant("orange")`, usually when its boss falls) and gives the color's stance its power. Its
## entry below is already here. To change what a color is called, how it looks on the ring, or what
## it needs, edit its row.
##
## Fields of a row:
##   id       what the rest of the game calls it: the stance's name (`Sim.Iris.stance`) and a foe's blow color
##   name     what the player reads
##   tier     "primary", "secondary" or "tertiary"
##   rgb      the placeholder color on the ring and in her eye (art can replace it later)
##   parents  the primaries it is made of; a tertiary names its leaning primary twice (lime: yellow, yellow, blue)
##   chord    the keys that bring it: a primary has its own key; a secondary is these two pressed together
##            (inside WINDOW frames, either order); a tertiary is the first held and the second added late
##   needs    the colors she must already own for the way to it to open (per pair of parents: orange needs
##            red and yellow; a tertiary needs its primary and its neighboring secondary)
## The row's place in ORDER is its slot, clockwise from straight up.

const WINDOW := 6        # frames: two color keys pressed this close together are one chord (a secondary)
const LATE := 20         # frames: a second key added later than WINDOW and no later than this, with the first
                         # still held, is a late add (a tertiary)
const SLOTS := 12
const SLOT_DEG := 30.0
const DEAD := 0.6        # the stick must be pushed this far to pick a slot
const RELEASE := 0.4     # and must come back inside this to be counted as let go
const HYSTERESIS := 4.0  # degrees past a slot's edge the stick may drift before it counts as the next slot
const SETTLE := 2        # frames the stick must stay in a slot before it picks it (a sweep across slots picks none)

const KEY_OF := {KEY_U: "red", KEY_I: "blue", KEY_P: "yellow"}   # the three color keys (O is free)

const ORDER: Array[Dictionary] = [
	{"id": "red", "name": "RED", "tier": "primary", "rgb": "ff4438", "parents": ["red"], "chord": ["red"], "needs": []},
	{"id": "vermilion", "name": "VERMILION", "tier": "tertiary", "rgb": "ff5a2a", "parents": ["red", "red", "yellow"],
		"chord": ["red", "yellow"], "needs": ["red", "orange"]},
	{"id": "orange", "name": "ORANGE", "tier": "secondary", "rgb": "ff8a2b", "parents": ["red", "yellow"],
		"chord": ["red", "yellow"], "needs": ["red", "yellow"]},
	{"id": "amber", "name": "AMBER", "tier": "tertiary", "rgb": "ffb12e", "parents": ["yellow", "yellow", "red"],
		"chord": ["yellow", "red"], "needs": ["yellow", "orange"]},
	{"id": "yellow", "name": "YELLOW", "tier": "primary", "rgb": "ffd83d", "parents": ["yellow"], "chord": ["yellow"], "needs": []},
	{"id": "lime", "name": "LIME", "tier": "tertiary", "rgb": "b5e234", "parents": ["yellow", "yellow", "blue"],
		"chord": ["yellow", "blue"], "needs": ["yellow", "green"]},
	{"id": "green", "name": "GREEN", "tier": "secondary", "rgb": "3fc761", "parents": ["yellow", "blue"],
		"chord": ["yellow", "blue"], "needs": ["yellow", "blue"]},
	{"id": "teal", "name": "TEAL", "tier": "tertiary", "rgb": "26b5a8", "parents": ["blue", "blue", "yellow"],
		"chord": ["blue", "yellow"], "needs": ["blue", "green"]},
	{"id": "blue", "name": "BLUE", "tier": "primary", "rgb": "3d9bff", "parents": ["blue"], "chord": ["blue"], "needs": []},
	{"id": "indigo", "name": "INDIGO", "tier": "tertiary", "rgb": "5a4fd6", "parents": ["blue", "blue", "red"],
		"chord": ["blue", "red"], "needs": ["blue", "purple"]},
	{"id": "purple", "name": "PURPLE", "tier": "secondary", "rgb": "9a5cf0", "parents": ["red", "blue"],
		"chord": ["red", "blue"], "needs": ["red", "blue"]},
	{"id": "magenta", "name": "MAGENTA", "tier": "tertiary", "rgb": "d93fa0", "parents": ["red", "red", "blue"],
		"chord": ["red", "blue"], "needs": ["red", "purple"]},
]


## Every color id, in slot order (red first, going clockwise).
static func ids() -> Array:
	var out := []
	for row: Dictionary in ORDER:
		out.append(row.id)
	return out


static func has_color(id: String) -> bool:
	return slot_of(id) >= 0


## The row of a color; empty for gray ("") and anything unknown.
static func row(id: String) -> Dictionary:
	for r: Dictionary in ORDER:
		if r.id == id:
			return r
	return {}


## The slot a color sits in, 0 to 11 clockwise from up; -1 for gray and anything unknown.
static func slot_of(id: String) -> int:
	for i in ORDER.size():
		if ORDER[i].id == id:
			return i
	return -1


static func id_at(slot: int) -> String:
	return String(ORDER[posmod(slot, SLOTS)].id)


static func tier(id: String) -> String:
	return String(row(id).get("tier", ""))


static func is_primary(id: String) -> bool:
	return tier(id) == "primary"


## A secondary or a tertiary.
static func is_mixed(id: String) -> bool:
	var t := tier(id)
	return t == "secondary" or t == "tertiary"


## The color on the ring and in her eye.
static func rgb(id: String) -> Color:
	var r := row(id)
	return Color(String(r.rgb)) if not r.is_empty() else Color("b4b4b4")


## The primaries a color is made of, each once. A primary is itself; gray is none.
static func primaries_of(id: String) -> Array:
	var out := []
	for p: String in row(id).get("parents", []):
		if not out.has(p):
			out.append(p)
	return out


## Only gray and the primaries parry. (A mixed color is offensive: a swap back to a primary is how
## she raises a shield.)
static func can_parry(stance: String) -> bool:
	return stance == "" or is_primary(stance)


## Does the shield she raises in `stance` answer a blow of color `blow`? A blow with no color is
## met by anything; a mixed blow counts as both its parents, so either parent's shield answers it.
static func blow_matches(stance: String, blow: String) -> bool:
	if stance == "" or blow == "":
		return true
	if stance == blow:
		return true
	return primaries_of(blow).has(stance)


## The colors she must own before the way to this one opens.
static func needs(id: String) -> Array:
	return row(id).get("needs", [])


## Has the way to this color opened, given what she owns? (`owns` takes a color id.)
static func route_open(id: String, owns: Callable) -> bool:
	for c: String in needs(id):
		if not owns.call(c):
			return false
	return true


## The color two keys make: `first` was pressed, `second` came `gap` frames later (0 if together).
## Inside WINDOW it is the secondary of the pair, in either order; later, up to LATE, it is the
## tertiary that leans toward `first`. Empty if the keys are the same or it is too late.
static func from_chord(first: String, second: String, gap: int) -> String:
	if first == second or not is_primary(first) or not is_primary(second):
		return ""
	if gap <= WINDOW:
		for r: Dictionary in ORDER:
			if r.tier == "secondary" and r.chord.has(first) and r.chord.has(second):
				return r.id
	elif gap <= LATE:
		for r: Dictionary in ORDER:
			if r.tier == "tertiary" and r.chord[0] == first and r.chord[1] == second:
				return r.id
	return ""


## The slot a stick points into: 0 is straight up, clockwise (the stick's y is down). -1 inside the
## dead zone. `near` is the slot it was in a moment ago, which it keeps until the stick has drifted
## HYSTERESIS degrees past its edge, so a stick resting on a boundary does not flicker.
static func stick_slot(stick: Vector2, near := -1) -> int:
	if stick.length() < DEAD:
		return -1
	var deg := fposmod(rad_to_deg(atan2(stick.x, -stick.y)), 360.0)
	if near >= 0:
		var off := absf(fposmod(deg - near * SLOT_DEG + 180.0, 360.0) - 180.0)
		if off <= SLOT_DEG / 2.0 + HYSTERESIS:
			return near
	return posmod(int(roundf(deg / SLOT_DEG)), SLOTS)
