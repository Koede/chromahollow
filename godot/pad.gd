extends RefCounted
## The controller's own business, apart from what its buttons do (main.gd): what the buttons are called on the
## kind of pad in her hands, and how it rumbles. Nothing here reads input or changes the rules.

## The names the prompts are written with are an Xbox pad's. A PlayStation or Nintendo pad says its own, by
## where the button sits: Godot's A is the bottom face button whatever is printed on it.
const RENAMED := {
	"ps": {"A": "CROSS", "B": "CIRCLE", "X": "SQUARE", "Y": "TRIANGLE", "LB": "L1", "RB": "R1", "LT": "L2",
		"START": "OPTIONS", "BACK": "SHARE"},
	"nintendo": {"A": "B", "B": "A", "X": "Y", "Y": "X", "LB": "L", "RB": "R", "LT": "ZL",
		"START": "PLUS", "BACK": "MINUS"},
}

## What shakes the pad: weak motor, strong motor (0 to 1) and seconds. Only what she would feel in her hands.
## A plain jump, step or swing through the air is left still, so that what does shake means something.
const RUMBLE := {
	"hit": [0.25, 0.0, 0.07],
	"glance": [0.3, 0.1, 0.08],
	"parry": [0.5, 0.6, 0.14],       # the blow meeting her shield: the one to feel most clearly
	"guard_block": [0.3, 0.2, 0.1],
	"guard_break": [0.6, 0.7, 0.25],
	"armor_crack": [0.3, 0.3, 0.1],
	"armor_break": [0.5, 0.7, 0.22],
	"hurt": [0.4, 0.9, 0.25],
	"death": [0.6, 1.0, 0.5],
	"chop_land": [0.2, 0.5, 0.12],
	"crush": [0.4, 0.8, 0.2],
}
const HEAVY_HIT := [0.4, 0.5, 0.12]   # the axe landing


## "xbox", "ps" or "nintendo", from the name the system gives the pad. Anything unknown is read as Xbox.
static func family(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for word: String in ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony"]:
		if n.contains(word):
			return "ps"
	for word: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if n.contains(word):
			return "nintendo"
	return "xbox"


static func word(xbox_name: String, fam: String) -> String:
	return RENAMED.get(fam, {}).get(xbox_name, xbox_name)


## The rumble for one of the rules' events, or [] for none.
static func rumble_of(e: Dictionary) -> Array:
	var type := String(e.get("type", ""))
	if type == "hit" and bool(e.get("heavy", false)):
		return HEAVY_HIT
	return RUMBLE.get(type, [])
