extends RefCounted
## What the Amber Hearth's flame works: gates and drawbridges fed by a lit brazier, heat grates on a
## cycle, and tinder that only burns. Rules only; sim.gd stands the walls and does the hurting.
## Design: the orange world document, section 5. Numbers are first guesses from there.
##
## Level file shape ("machines" in the stage file, all optional):
##   {"type": "gate", "id": "g1", "fed": "<brazier node id>", "solid": <index into solids>,
##    "open": 30, "close": 20, "bridge": false}
##   {"type": "heat", "x": 400, "w": 24, "phase": 0}
##   {"type": "tinder", "id": "t1", "solid": <index into solids>}
## A gate is a wall while shut and open once `open` frames have run on a fed brazier; unfed it
## shuts again in `close` frames, but never on someone standing in it. A bridge (`"bridge": true`)
## is the other way round: there once lowered, gone when raised.

const OPEN_FRAMES := 30          # a gate opens in 30 frames ...
const CLOSE_FRAMES := 20         # ... and closes in 20 when unfed
const BRIDGE_FRAMES := 60        # a drawbridge takes longer to come down
const HEAT_DARK := 120           # a heat grate is dark for 120 frames,
const HEAT_GLOW := 40            # glows 40 as the warning,
const HEAT_FLARE := 20           # and flares for 20, which hurts (one hit)
const HEAT_CYCLE := HEAT_DARK + HEAT_GLOW + HEAT_FLARE
const HEAT_STAGGER := 60         # neighboring grates start this far apart, so the flare travels as a wave
const TINDER_FRAMES := 90        # tinder burns away in 90 frames and does not come back


class Gate:
	var id := ""
	var fed := ""
	var solid := -1
	var bridge := false
	var open_frames := OPEN_FRAMES
	var close_frames := CLOSE_FRAMES
	var t := 0                    # 0 shut ... open_frames open

	func is_open() -> bool:
		return t >= open_frames

	## Whether the way is clear to walk: open for a gate, lowered for a bridge. The wall stands when not.
	func wall_stands() -> bool:
		return is_open() if bridge else not is_open()


class Heat:
	var x := 0.0
	var w := 24.0
	var phase := 0
	var y := -1.0                 # the height of the floor it is in (feet y); -1: any, a grate in the road itself
	var fed := ""                 # a brazier that wakes it ("" is always on): a heat bank under a wick that has to burn first
	var on := true


class Tinder:
	var id := ""
	var solid := -1
	var t := -1                   # -1 not lit, else frames it has burned
	var gone := false


var gates: Array = []
var heats: Array = []
var tinders: Array = []
var events: Array = []
var clock := 0


func _init(list: Array = []) -> void:
	for d: Dictionary in list:
		match String(d.type):
			"gate":
				var g := Gate.new()
				g.id = String(d.get("id", ""))
				g.fed = String(d.fed)
				g.solid = int(d.solid)
				g.bridge = bool(d.get("bridge", false))
				g.open_frames = int(d.get("open", BRIDGE_FRAMES if g.bridge else OPEN_FRAMES))
				g.close_frames = int(d.get("close", CLOSE_FRAMES))
				gates.append(g)
			"heat":
				var h := Heat.new()
				h.x = float(d.x)
				h.w = float(d.get("w", 24.0))
				h.phase = int(d.get("phase", 0))
				h.y = float(d.get("y", -1.0))
				h.fed = String(d.get("fed", ""))
				h.on = h.fed == ""
				heats.append(h)
			"tinder":
				var t := Tinder.new()
				t.id = String(d.id)
				t.solid = int(d.solid)
				tinders.append(t)


## One frame. `lit` says whether a brazier is lit (a node id), `occupied` whether somebody stands in
## a gate's wall (its index in the level's solids). Returns the solids whose standing changed.
func step(lit: Callable, occupied: Callable) -> Array:
	events = []
	clock += 1
	var changed := []
	for g: Gate in gates:
		var was := g.wall_stands()
		if bool(lit.call(g.fed)):
			g.t = mini(g.t + 1, g.open_frames)
		elif g.t > 0 and not (g.is_open() and bool(occupied.call(g.solid))):
			# unfed: it shuts, but never on someone in the way (it waits, open, until she is out)
			g.t = maxi(0, g.t - maxi(1, ceili(float(g.open_frames) / float(g.close_frames))))
		if g.wall_stands() != was:
			changed.append(g.solid)
			events.append({"type": "gate_open" if not g.wall_stands() else "gate_shut", "gate": g.id})
	for h: Heat in heats:
		if h.fed != "":
			h.on = bool(lit.call(h.fed))
	for t: Tinder in tinders:
		if t.t >= 0 and not t.gone:
			t.t += 1
			if t.t >= TINDER_FRAMES:
				t.gone = true
				changed.append(t.solid)
				events.append({"type": "tinder_gone", "tinder": t.id})
	return changed


## Sets a tinder wall alight (the kindle, or a front that reaches it). It burns for TINDER_FRAMES
## and is gone for good. Returns whether it caught.
func ignite(id: String) -> bool:
	for t: Tinder in tinders:
		if t.id == id and t.t < 0:
			t.t = 0
			events.append({"type": "tinder_lit", "tinder": id})
			return true
	return false


## Every solid a machine stands or lowers, for setting the level up.
func all_solids() -> Array:
	var out := []
	for g: Gate in gates:
		out.append(g.solid)
	for t: Tinder in tinders:
		out.append(t.solid)
	return out


## A room as it began: gates shut (a lit latched stone opens its gate again at once). Tinder that has
## burned stays burned. Returns the solids that may have changed.
func reset() -> Array:
	var out := []
	for g: Gate in gates:
		g.t = 0
		out.append(g.solid)
	for t: Tinder in tinders:
		if not t.gone:
			t.t = -1
	return out


func tinder_gone(solid: int) -> bool:
	for t: Tinder in tinders:
		if t.solid == solid and t.gone:
			return true
	return false


## Whether the gate or bridge `id` lets her through now: open for a gate, lowered for a bridge.
func passable(id: String) -> bool:
	for g: Gate in gates:
		if g.id == id:
			return g.is_open()
	return false


func gate_for(solid: int) -> Gate:
	for g: Gate in gates:
		if g.solid == solid:
			return g
	return null


## Where a heat grate is in its cycle: "dark", "glow" or "flare".
func heat_phase(h: Heat) -> String:
	var c := (clock + h.phase) % HEAT_CYCLE
	if c < HEAT_DARK:
		return "dark"
	if c < HEAT_DARK + HEAT_GLOW:
		return "glow"
	return "flare"


## Whether a flaring grate covers the foot at x: one hit.
## A grate with a floor of its own (`y`) scorches only what stands on that floor, not a lane above or below it.
func _same_floor(h: Heat, y: float) -> bool:
	return h.y < 0.0 or y < 0.0 or absf(y - h.y) < 14.0


func scorches(x: float, y := -1.0) -> bool:
	for h: Heat in heats:
		if h.on and heat_phase(h) == "flare" and x >= h.x and x <= h.x + h.w and _same_floor(h, y):
			return true
	return false


## Whether any live grate overlapping x0 to x1 will be flaring at some frame from `t0` to `t1` from now.
func flares_between(x0: float, x1: float, t0: int, t1: int, y := -1.0) -> bool:
	for h: Heat in heats:
		if not h.on or h.x > x1 or h.x + h.w < x0 or not _same_floor(h, y):
			continue
		for t in range(t0, t1 + 1):
			if (clock + t + h.phase) % HEAT_CYCLE >= HEAT_DARK + HEAT_GLOW:
				return true
	return false
