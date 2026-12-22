extends RefCounted
## The companion (GAME_DESIGN: "a small gray creature, or a cracked paintbrush that hums when color is near"; final design
## open). Here it is the small gray creature: it sits out of the way in Gray Hollow (the hub's `companion` {x, y}, on a
## roof) and is found by standing still beside it for FIND_FRAMES. From then on it follows her, LAG frames behind, through
## every stage (`found` travels in the carry dictionary as "companion"), and it hums when she passes a lantern. It says
## nothing. It is one of the two secrets that open the true ending (finale.gd).
##
## Rules only: the Sim calls `load_level` and `step`; events: "companion_found", "companion_hum".

const FIND_FRAMES := 60
const FIND_X := 30.0
const FIND_Y := 36.0
const LAG := 36
const HUM_X := 40.0
const HUM_GAP := 400

var sim
var spot := {}                  # {x, y} in the hub, or empty
var found := false
var near_t := 0
var trail: Array = []           # where she has been, a frame at a time (newest last)
var x := 0.0
var y := 0.0
var facing := 1
var last_hum := -HUM_GAP


func _init(game) -> void:
	sim = game


func load_level(lv: Dictionary, carry: Dictionary) -> void:
	found = bool(carry.get("companion", false))
	spot = lv.get("hub", {}).get("companion", {})
	if found:
		x = sim.iris.x - 14.0
		y = sim.iris.y


## Where it sits before she has found it (it is only there in the hub).
func waiting() -> bool:
	return not found and not spot.is_empty() and sim.stage == "home" and sim.hub != null


func step() -> void:
	var p = sim.iris
	if waiting():
		x = float(spot.x)
		y = float(spot.y)
		if absf(p.x - x) <= FIND_X and absf(p.y - y) <= FIND_Y and p.on_ground and p.state == "free" and absf(p.vx) < 0.1:
			near_t += 1
			if near_t >= FIND_FRAMES:
				found = true
				trail.clear()
				sim.events.append({"type": "companion_found", "pos": Vector2(x, y - 10.0)})
		else:
			near_t = 0
		return
	if not found:
		return
	trail.append(Vector2(p.x, p.y))
	while trail.size() > LAG:
		trail.pop_front()
	var at: Vector2 = trail[0]
	if absf(at.x - x) > 0.2:
		facing = 1 if at.x > x else -1
	x = at.x
	y = at.y
	for lx: float in sim.lanterns:
		if absf(p.x - lx) <= HUM_X and sim.frame - last_hum >= HUM_GAP:
			last_hum = sim.frame
			sim.events.append({"type": "companion_hum", "pos": Vector2(x, y - 12.0)})
