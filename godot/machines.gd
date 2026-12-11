extends RefCounted
## The Golden Sanctum's dead machinery: what a lit socket wakes. Rules only, like sim.gd; a machine
## is a wall or a platform whose rectangle moves, so it plugs into the sim's `blocks` and `platforms`
## and the sim's physics needs to know nothing about it. The sim owns one of these in the yellow
## stage and calls step() once a frame, after the light.
##
## Every machine names the socket that feeds it. It runs while that socket is lit and rests when it
## goes dark (a main lamp feeds its machines for good).
##
##   gate       {id, x, y, w, h, socket}              a portcullis; opens in 30 frames, closes in 20
##   lift       {id, x, w, y0, y1, socket, cycle?}    a platform that rises from y0 to y1 and sinks back; a
##                                                    `cycle` lift keeps on going up and down while powered
##   conveyor   {id, x, y, w, speed, socket}          carries what stands on the floor at y, either way
##   turntable  {id, x, y, r, offset, socket}         a bar on a pivot with a pad at each end
##   piston     {id, x, y, h, dir, reach, offset, socket}   the one that hurts: a head that strikes sideways
##
## (A shutter and a relay lamp are the light's own: see light.gd.)

const GATE_OPEN := 30            # frames a powered gate takes to open
const GATE_CLOSE := 20           # ... and an unpowered one to close
const LIFT_UP := 1.2             # px a frame a powered lift rises
const LIFT_DOWN := 0.8           # ... and an unpowered one sinks: slowly, so a jump off is always fair
const LIFT_HEAD := 8.0           # the lift stops this far short of anything solid over it, or over her head
const LIFT_THICK := 4.0
const LIFT_REST := 120           # frames a cycling lift waits at either end, for someone to step on or off
const LIFT_WIDTH := 32.0
const TURN_SWING := 90           # frames a turntable takes to swing 180 degrees ...
const TURN_PERIOD := 240         # ... and then rests until this many frames have passed
const TURN_RADIUS := 28.0
const TURN_PAD := 16.0           # the width of the pad at each end of the bar
const CONVEYOR_SPEED := 1.0
const PISTON_PERIOD := 120
const PISTON_WARN := 24          # frames of warning before the strike
const PISTON_STRIKE := 12        # frames the head is out
const PISTON_REACH := 40.0
const PISTON_PUSH := 2.6

var sim = null                   # the Sim that owns this (untyped: sim.gd preloads this file)
var list: Array = []             # the machines, in the order the level names them


func _init(owner_sim) -> void:
	sim = owner_sim


## Read the level's `machines`. Call after the sim has its walls and platforms.
func load_level(lv: Dictionary) -> void:
	for d: Dictionary in lv.get("machines", []):
		add_machine(d)
	sim._stand_blocks()


func add_machine(d: Dictionary) -> Dictionary:
	var m := d.duplicate()
	m.id = String(d.get("id", ""))
	m.socket = String(d.get("socket", ""))
	m.on = false
	match String(d.kind):
		"gate":
			m.open = 0.0
			m.bi = sim.blocks.size()
			sim.blocks.append({"rect": Rect2(m.x, m.y, m.w, m.h), "kind": "gate", "open": false, "hanging": false})
			sim._stand_blocks()
		"lift":
			m.w = float(d.get("w", LIFT_WIDTH))
			m.y = float(d.y0)
			m.pi = sim.platforms.size()
			m.up = true            # a cycling lift: which way it goes next, and how long it rests first
			m.rest = 0
			sim.platforms.append(Rect2(m.x, m.y, m.w, LIFT_THICK))
		"conveyor":
			m.speed = float(d.get("speed", CONVEYOR_SPEED))
		"turntable":
			m.r = float(d.get("r", TURN_RADIUS))
			m.phase = TURN_SWING + (int(d.get("offset", 0)) % (TURN_PERIOD - TURN_SWING))   # starts at rest
			m.flip = 0
			m.pi = sim.platforms.size()
			sim.platforms.append(Rect2())
			sim.platforms.append(Rect2())
			_place_pads(m)
		"piston":
			m.dir = int(d.get("dir", 1))
			m.reach = float(d.get("reach", PISTON_REACH))
			m.h = float(d.get("h", 20.0))
			m.phase = -1
	list.append(m)
	return m


## Dead again, as after a death: lifts down, gates shut, turntables still, pistons in.
func reset() -> void:
	for m: Dictionary in list:
		m.on = false
		match String(m.kind):
			"gate":
				m.open = 0.0
				_set_gate(m)
			"lift":
				m.y = float(m.y0)
				m.up = true
				m.rest = 0
				sim.platforms[int(m.pi)] = Rect2(m.x, m.y, m.w, LIFT_THICK)
			"turntable":
				m.phase = TURN_SWING
				m.flip = 0
				_place_pads(m)
			"piston":
				m.phase = -1


func step() -> void:
	for m: Dictionary in list:
		var on: bool = String(m.socket) != "" and sim.light != null and sim.light.is_lit(String(m.socket))
		if m.has("marks"):
			on = sim.marks_lit() >= int(m.marks)      # the Oculus seal: it opens when this many marks burn
		if m.has("owns"):
			on = sim.owns(String(m.owns))             # the deck's east door: it opens when the yellow is hers
		if on != bool(m.on):
			m.on = on
			sim.events.append({"type": "machine_on" if on else "machine_off", "id": m.id})
		match String(m.kind):
			"gate":
				_gate(m, on)
			"lift":
				_lift(m, on)
			"conveyor":
				_conveyor(m, on)
			"turntable":
				_turntable(m, on)
			"piston":
				_piston(m, on)


## `v` a step of at most `rate` toward `to`, landing on it exactly when it is within a hair of it (so
## that 90 px at 1.2 a frame is 75 frames, not 76 for the sake of a rounding).
func _approach(v: float, to: float, rate: float) -> float:
	if absf(to - v) <= rate + 1e-6:
		return to
	return v + rate if to > v else v - rate


# ---------------------------------------------------------------- who is where

## Iris's body, and a foe's, as the rectangles that machines care about.
func _iris_rect() -> Rect2:
	var p = sim.iris
	var h: float = sim.height(p)
	return Rect2(p.x - sim.HALF, p.y - h, sim.HALF * 2.0, h)


func _foe_rect(f) -> Rect2:
	var girth: float = maxf(float(f.spec.get("girth", 8.0)), 4.0)
	var tall: float = float(f.spec.get("tall", 36.0))
	return Rect2(f.x - girth, f.y - tall, girth * 2.0, tall)


func _live_foes() -> Array:
	var out: Array = []
	for f in sim.foes:
		if f.state != "dead" and f.state != "gone":
			out.append(f)
	return out


## Anything standing on a surface at `y` between `x0` and `x1`: Iris, and the foes. Each is returned
## as the actor itself, so the caller can move it.
func _standing(x0: float, x1: float, y: float) -> Array:
	var out: Array = []
	var p = sim.iris
	if p.on_ground and absf(p.y - y) < 0.6 and p.x >= x0 and p.x <= x1 and p.state != "dead":
		out.append(p)
	for f in _live_foes():
		if absf(f.y - y) < 0.6 and absf(f.vy) < 0.01 and f.x >= x0 and f.x <= x1:
			out.append(f)
	return out


## Whether moving `who` sideways by dx would put it inside a wall.
func _blocked(who, dx: float) -> bool:
	var r: Rect2 = _iris_rect() if who == sim.iris else _foe_rect(who)
	r.position.x += dx
	r = r.grow(-0.5)
	for s: Rect2 in sim.solids:
		if r.intersects(s):
			return true
	return false


# ---------------------------------------------------------------- the gate

func _set_gate(m: Dictionary) -> void:
	var b: Dictionary = sim.blocks[int(m.bi)]
	var open: float = float(m.open)
	b.rect = Rect2(m.x, m.y, m.w, float(m.h) * (1.0 - open))
	b.open = open >= 0.999
	b.hanging = open > 0.001 and not b.open
	sim._stand_blocks()


## Anyone standing in the gate's way, shut or not.
func gate_occupied(m: Dictionary) -> bool:
	var full := Rect2(m.x, m.y, m.w, m.h)
	if _iris_rect().intersects(full) and sim.iris.state != "dead":
		return true
	for f in _live_foes():
		if _foe_rect(f).intersects(full):
			return true
	return false


func _gate(m: Dictionary, on: bool) -> void:
	var was: float = float(m.open)
	var now := was
	if on:
		now = was + 1.0 / float(GATE_OPEN)
	elif not gate_occupied(m):
		now = was - 1.0 / float(GATE_CLOSE)     # it will not close on whoever stands in it
	# whole frames, so a gate is open on exactly the 30th and shut on exactly the 20th
	now = 1.0 if now > 0.9999 else (0.0 if now < 0.0001 else now)
	if now != was:
		m.open = now
		_set_gate(m)


# ---------------------------------------------------------------- the lift

## The y of the underside of the lowest wall over the lift's width that is above `y`, or -INF.
func _ceiling(m: Dictionary, y: float) -> float:
	var best := -INF
	for s: Rect2 in sim.solids:
		if s.end.y <= y and s.position.x < float(m.x) + float(m.w) and s.end.x > float(m.x):
			best = maxf(best, s.end.y)
	return best


func _lift(m: Dictionary, on: bool) -> void:
	var old: float = float(m.y)
	var target: float = float(m.y1) if on else float(m.y0)
	var rate := LIFT_UP if on else LIFT_DOWN
	var cycling: bool = on and bool(m.get("cycle", false))
	if cycling:
		# up to the top, a rest, down to the bottom, a rest, and again: so that it can always be met
		rate = LIFT_UP
		target = float(m.y1) if bool(m.up) else float(m.y0)
		if int(m.rest) > 0:
			m.rest -= 1
			return
	elif not on:
		m.up = true
		m.rest = 0
	var ny := _approach(old, target, rate)
	var riders := _standing(float(m.x), float(m.x) + float(m.w), old)
	if ny < old:
		# rising: stop short of a ceiling, and short of one over her head if she rides it
		var roof := _ceiling(m, old)
		var head: float = LIFT_HEAD + (sim.TALL if riders.has(sim.iris) else 0.0)
		ny = maxf(ny, minf(old, roof + head))
	elif ny > old:
		# sinking: it stops 8 px over the head of anyone standing under it
		var p = sim.iris
		var under: bool = p.x + sim.HALF > float(m.x) and p.x - sim.HALF < float(m.x) + float(m.w) \
				and p.y > old + LIFT_THICK and p.state != "dead"
		if under:
			ny = minf(ny, maxf(old, p.y - sim.height(p) - LIFT_HEAD - LIFT_THICK))
	if ny == old:
		if cycling and old == target:
			m.up = not bool(m.up)
			m.rest = LIFT_REST
		return
	m.y = ny
	sim.platforms[int(m.pi)] = Rect2(m.x, ny, m.w, LIFT_THICK)
	# riders go to the platform's own y, as the Rect2 stores it: a hair under it, and she would fall
	for who in riders:
		who.y = sim.platforms[int(m.pi)].position.y


# ---------------------------------------------------------------- the conveyor

func _conveyor(m: Dictionary, on: bool) -> void:
	if not on:
		return
	var dx: float = float(m.speed)
	for who in _standing(float(m.x), float(m.x) + float(m.w), float(m.y)):
		if not _blocked(who, dx):
			who.x += dx


# ---------------------------------------------------------------- the turntable

## Where the bar's two ends are: the first at angle `turn` from east, the second opposite.
func pad_points(m: Dictionary) -> Array:
	var turn: float = PI * float(m.flip)
	if int(m.phase) < TURN_SWING:
		var s: float = float(m.phase) / float(TURN_SWING)
		turn += PI * (s * s * (3.0 - 2.0 * s))     # eased, so the swing starts and ends gently
	var arm := Vector2(cos(turn), -sin(turn)) * float(m.r)
	var c := Vector2(m.x, m.y)
	return [c + arm, c - arm]


func _place_pads(m: Dictionary) -> void:
	var pts := pad_points(m)
	for i in 2:
		var pt: Vector2 = pts[i]
		sim.platforms[int(m.pi) + i] = Rect2(pt.x - TURN_PAD / 2.0, pt.y, TURN_PAD, LIFT_THICK)


func _turntable(m: Dictionary, on: bool) -> void:
	var before := pad_points(m)
	var old_rects: Array = [sim.platforms[int(m.pi)], sim.platforms[int(m.pi) + 1]]
	var riders: Array = []
	for i in 2:
		var r: Rect2 = old_rects[i]
		riders.append(_standing(r.position.x, r.end.x, r.position.y))
	var phase: int = int(m.phase)
	# it runs while powered, and once begun a swing it finishes it: unpowered it only ever comes to rest
	if on or (phase > 0 and phase < TURN_SWING):
		phase += 1
		if phase == TURN_SWING:
			m.flip = 1 - int(m.flip)     # the swing is done: the bar's ends have changed places
		elif phase >= TURN_PERIOD:
			phase = 0
	m.phase = phase
	var after := pad_points(m)
	_place_pads(m)
	for i in 2:
		var d: Vector2 = after[i] - before[i]
		for who in riders[i]:
			who.x += d.x
			who.y = sim.platforms[int(m.pi) + i].position.y


# ---------------------------------------------------------------- the piston

## The head's rectangle while it is out, or an empty one.
func piston_head(m: Dictionary) -> Rect2:
	var phase: int = int(m.phase)
	if phase < 0 or phase >= PISTON_STRIKE:
		return Rect2()
	var out: float = float(m.reach) * minf(1.0, float(phase + 1) / 4.0)
	var x: float = float(m.x) if int(m.dir) > 0 else float(m.x) - out
	return Rect2(x, float(m.y), out, float(m.h))


func piston_warning(m: Dictionary) -> bool:
	return int(m.phase) >= PISTON_PERIOD - PISTON_WARN


func _piston(m: Dictionary, on: bool) -> void:
	m.phase = (int(sim.frame) + int(m.get("offset", 0))) % PISTON_PERIOD if on else -1
	var head := piston_head(m)
	if head.size.x <= 0.0:
		return
	var p = sim.iris
	if p.state == "dead" or int(p.safe) > 0:
		return
	if _iris_rect().intersects(head):
		sim._hurt(1, float(m.dir) * PISTON_PUSH, Vector2(head.get_center()), "piston")
