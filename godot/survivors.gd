extends RefCounted
## The lingering survivor of each color's people (GAME_DESIGN: "one per world; when you restore their color they settle in
## the hub as a quiet shopkeeper or lorekeeper"). Two lists, both optional, both in level files:
##
##   a world's `survivors`        [{id, x, line}]   met where they stand: she stops beside one for MEET_FRAMES and they
##                                                  let something slip (`line`, one sentence); they are then "met"
##   the hub's `hub.survivors`    [{id, world, x, line}]  stand in Gray Hollow once she has met them AND owns `world`'s
##                                                  color (the world's boss has fallen); they speak when she comes near
##
## After the ending where she stays (`carry.epilogue` "stay") the hub's survivors sit round her fire instead of their own
## places, and speak one at a time.
##
## `met` is what she has met; it travels between stages with the carry dictionary ("met"). Rules only: the Sim calls `step`
## once a frame, events go out as {type: "survivor_met" | "survivor_talk", id, line, pos}, and main.gd draws and says them.

const MEET_FRAMES := 40        # standing near, still, before they speak
const MEET_X := 36.0
const TALK_X := 40.0
const TALK_GAP := 600          # frames before a hub survivor speaks to her again
const FIRE_GAP := 30.0         # round the fire: how far apart they sit ...
const TURN_GAP := 180          # ... and frames between one speaking and the next

const Epilogue := preload("res://epilogue.gd")

var sim
var here: Array = []           # the world's survivors
var settled: Array = []        # the hub's
var met := {}                  # id -> true
var near_t := {}               # id -> frames she has stood beside them
var spoke := {}                # id -> the frame a hub survivor last spoke
var gathered := false          # they are round the fire
var last_talk := -TURN_GAP


func _init(game) -> void:
	sim = game


func load_level(lv: Dictionary, carry: Dictionary) -> void:
	for id: String in carry.get("met", []):
		met[id] = true
	for d: Dictionary in lv.get("survivors", []):
		here.append({"id": String(d.id), "x": float(d.x), "line": String(d.line)})
	for d: Dictionary in lv.get("hub", {}).get("survivors", []):
		settled.append({"id": String(d.id), "world": String(d.world), "x": float(d.x), "line": String(d.line)})
	if String(carry.get("epilogue", "")) == "stay":
		_gather()


## Seats on both sides of the fire, nearest first, for those who are there.
func _gather() -> void:
	gathered = true
	var n := 0
	for s: Dictionary in settled:
		if met.has(s.id):
			var side := -1.0 if n % 2 == 0 else 1.0
			s.x = Epilogue.FIRE_X + side * FIRE_GAP * float(n / 2 + 1)
			n += 1


## The hub's survivors who are there now: met, and their color hers.
func in_hub() -> Array:
	var out: Array = []
	if sim.stage != "home" or sim.hub == null:
		return out
	for s: Dictionary in settled:
		if met.has(s.id) and sim.owns(String(s.world)):
			out.append(s)
	return out


func step() -> void:
	var p = sim.iris
	if sim.done or p.state != "free" or not p.on_ground:
		return
	for s: Dictionary in here:
		if met.has(s.id):
			continue
		if absf(p.x - float(s.x)) <= MEET_X and absf(p.vx) < 0.1:
			near_t[s.id] = int(near_t.get(s.id, 0)) + 1
			if int(near_t[s.id]) >= MEET_FRAMES:
				met[s.id] = true
				sim.events.append({"type": "survivor_met", "id": s.id, "line": s.line, "pos": Vector2(float(s.x), sim.stand_y(float(s.x)) - 34.0)})
		else:
			near_t[s.id] = 0
	for s: Dictionary in in_hub():
		if absf(p.x - float(s.x)) <= TALK_X and sim.frame - int(spoke.get(s.id, -TALK_GAP)) >= TALK_GAP:
			if gathered and sim.frame - last_talk < TURN_GAP:
				continue
			last_talk = sim.frame
			spoke[s.id] = sim.frame
			sim.events.append({"type": "survivor_talk", "id": s.id, "line": s.line, "pos": Vector2(float(s.x), sim.stand_y(float(s.x)) - 34.0)})
