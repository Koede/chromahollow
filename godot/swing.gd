extends RefCounted
## Swinging from vines (green, "grow vines to swing from"). A swing is a rope hung from a branch over a gap,
## and it is there only while its vine is: the level lists `swings` {id, x, y, len}, and the seed with the same
## id (a seed whose top is its base: nothing to climb) grows the rope, a blue cut and a yellow one or green's
## third cut, just as it grows a cliff's vine. The rope lasts as long as any vine does.
##
## Reaching it. In the air, within GRAB_X of the rope and between its branch and its end, she takes hold
## (unless she is going up fast from a jump: a rope is caught on the way down, or over the top of a jump).
## Holding it she is a pendulum: left and right push her the way she is going, jump lets go and throws her
## along the swing with a small lift (the swing's speed is kept as running speed, `carry`, for the throw),
## down lets her drop, and a cut or a blow ends the hold like any other state. A rope that withers drops her.
##
## The rules are here; the Sim calls in at three places: `load_level`, `grab` after each frame's physics, and
## `step` instead of the physics while she is in the "swing" state. Nothing here reads input but what the
## Sim has already put in her (`want`, `held_down`, `buf_jump`).

const GRAB_X := 12.0           # how near the rope she must be to take it
const HAND := 24.0             # her hands are this far above her feet
const PULL := 0.30             # the pendulum's gravity (px per frame squared), a little over the fall's
const PUMP := 0.0045           # radians per frame squared that holding the way she goes adds
const DAMP := 0.9985
const MAX_ANGLE := 1.25        # the rope goes slack past this (about 72 degrees)
const THROW := 1.12            # the release speed against the swing's own
const LIFT := 1.6              # ... and the little lift a release has
const REGRAB := 20             # frames after letting go before a rope can be taken again
const MIN_LEN := 40.0
const TOP_SPEED := 4.2         # the fastest she swings along the arc (px a frame; running is 2.3, the top 2.9)

var sim                        # the Sim
var ropes: Array = []          # {id, x, y, len}
var rope_i := -1               # the rope she holds
var th := 0.0                  # its angle from straight down
var om := 0.0                  # ... and its angular speed
var arm := 0.0                 # the length she hangs at
var cool := 0


func _init(game) -> void:
	sim = game


func load_level(lv: Dictionary) -> void:
	for d: Dictionary in lv.get("swings", []):
		ropes.append({"id": String(d.id), "x": float(d.x), "y": float(d.y), "len": float(d.len)})


## Whether the vine of this rope is alive: the rope hangs only then.
func hangs(r: Dictionary) -> bool:
	return not sim.vine_of(String(r.id)).is_empty()


## The place of her hands on the rope now.
func hands(r: Dictionary) -> Vector2:
	return Vector2(float(r.x) + sin(th) * arm, float(r.y) + cos(th) * arm)


## After the frame's physics: a rope taken by someone airborne who is near it.
func grab() -> void:
	if cool > 0:
		cool -= 1
	var p = sim.iris
	if ropes.is_empty() or p.state != "free" or p.on_ground or cool > 0 or p.vy < -1.0:
		return
	for i in ropes.size():
		var r: Dictionary = ropes[i]
		if not hangs(r):
			continue
		var hy: float = p.y - HAND
		if absf(p.x - float(r.x)) > GRAB_X or hy < float(r.y) + 6.0 or hy > float(r.y) + float(r.len):
			continue
		rope_i = i
		arm = clampf(hy - float(r.y), MIN_LEN, float(r.len))
		# her motion becomes the swing's: the angle she is at, and the speed along it
		th = clampf(asin(clampf((p.x - float(r.x)) / arm, -1.0, 1.0)), -MAX_ANGLE, MAX_ANGLE)
		om = clampf(p.vx / arm * cos(th) - p.vy / arm * sin(th) * 0.5, -0.06, 0.06)
		p.vine = false
		p.cling = 0
		p.carry = 0.0
		p.enter("swing")
		p.jumps = 1
		p.air_cuts = 0
		p.pogoed.clear()
		sim.events.append({"type": "swing_grab", "pos": Vector2(p.x, hy), "id": r.id})
		return


## One frame of the swing, in place of the physics.
func step() -> void:
	var p = sim.iris
	if rope_i < 0 or rope_i >= ropes.size():
		_let_go(false)
		return
	var r: Dictionary = ropes[rope_i]
	if not hangs(r):
		sim.events.append({"type": "swing_drop", "pos": Vector2(p.x, p.y)})
		_let_go(false)
		return
	om += -PULL / arm * sin(th)
	if p.want != 0 and signf(float(p.want)) == signf(om if absf(om) > 0.002 else float(p.want)):
		om += float(p.want) * PUMP
	om *= DAMP
	om = clampf(om, -TOP_SPEED / arm, TOP_SPEED / arm)
	th += om
	if absf(th) > MAX_ANGLE:
		th = clampf(th, -MAX_ANGLE, MAX_ANGLE)
		om *= -0.3
	var h := hands(r)
	p.x = h.x
	p.y = h.y + HAND
	if absf(om) > 0.004:
		p.facing = 1 if om > 0.0 else -1
	p.vx = 0.0
	p.vy = 0.0
	if p.held_down:
		_let_go(false)
		return
	if p.buf_jump > 0:
		p.buf_jump = 0
		_let_go(true)


func _let_go(thrown: bool) -> void:
	var p = sim.iris
	var vx := 0.0
	var vy := 0.0
	if thrown and rope_i >= 0:
		vx = cos(th) * om * arm * THROW
		vy = -sin(th) * om * arm * THROW - LIFT
		p.carry = maxf(0.0, absf(vx) - sim.run_speed(p))
		sim.events.append({"type": "swing_throw", "pos": Vector2(p.x, p.y), "dir": signf(vx)})
	rope_i = -1
	cool = REGRAB
	p.vx = vx
	p.vy = vy
	p.on_ground = false
	p.enter("free")
	p.jumps = maxi(p.jumps, 1)
