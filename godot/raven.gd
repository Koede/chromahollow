extends RefCounted
## The companion: a raven (GAME_DESIGN: "something keeps her company without really talking ... reacts to the world with sounds
## and little animations"). The doc left the creature open between a small gray animal and a cracked brush; a raven was chosen
## because it can go ahead of her and show a way without a word. It never speaks, never fights, is never hit and changes nothing
## about the rules: this file only decides where it is, what it is doing and when it makes a sound. main.gd (raven_paint.gd)
## draws it; the Sim calls `step` once a frame, after the survivors, and the events go out as
## {type: "raven_flap" | "raven_land" | "raven_croak", pos}.
##
## What it does, in this order of liking:
##   show   an unmet survivor, a `nooks` spot the level lists ({x}), or a secret she could open now (secrets.gd), within
##          SHOW_X of her: it flies there and lands, and tilts its head toward it, until she has met them (or walked past
##          and away). It does not do this at a spot she has already stood beside, so it never nags.
##   guide  if she has made no headway for GUIDE_IDLE frames (her furthest x has not grown by 40) and the way out is known,
##          it flies ahead along it, lands GUIDE_AHEAD px on, and waits there; each time she comes up to it, it goes on.
##          The hub's way out is the nearest open door (`hub.deps`), the stages' is `exit_x`.
##   rest   standing still for REST_FRAMES, it lands on the nearest ledge or the ground beside her and preens.
##   follow otherwise it trails behind and above her, a little loose.
## It never gets nearer her than about 14 px or farther than about 140 (it comes back if she is quicker than it).

const SHOW_X := 380.0
const GUIDE_IDLE := 540
const GUIDE_AHEAD := 230.0
const GUIDE_COME := 60.0       # she is this near its perch: it goes on
const LEAD_GIVE_UP := 900       # frames of leading in which she has not come up to it once: it lets her be
const REST_FRAMES := 80
const SPEED := 3.1
const TAKEOFF := 9             # frames the wings beat before it leaves a perch
const SEEN_X := 40.0           # she has "seen" a nook once she has stood this near it
const SEEN_Y := 30.0           # ... and, for a secret, this near its floor

var sim
var x := 0.0
var y := 0.0
var face := 1
var mode := "follow"            # follow, show, guide, rest
var on_perch := false
var perch_t := 0
var target := Vector2.ZERO
var tilt := 0                   # frames left of a head tilt toward `look_x`
var look_x := 0.0
var spots: Array = []           # {id, x, kind} what it can show
var seen := {}                  # nook id -> true
var best_x := 0.0
var idle := 0
var still := 0
var leading := false            # it has begun to lead her on: it keeps on hopping ahead while she follows
var lead_t := 0
var guide_at := -1.0            # where a guide perch is waiting, or -1
var flap := 0                   # frame counter for the wings (the view reads it)
var _croak_at := 0
var _id := ""                   # the spot it is showing now


func _init(game) -> void:
	sim = game


func load_level(lv: Dictionary) -> void:
	var i := 0
	for n: Dictionary in lv.get("nooks", []):
		spots.append({"id": "nook%d" % i, "x": float(n.x), "kind": String(n.get("kind", "nook"))})
		i += 1
	var p = sim.iris
	x = p.x - 24.0
	y = p.y - 30.0
	best_x = p.x
	target = Vector2(x, y)


## Where the raven would land at x: on what stands there.
func _floor(at_x: float) -> float:
	return sim.stand_y(at_x) - 4.0


func _in_pit(at_x: float) -> bool:
	for pit: Array in sim.pits:
		if at_x >= float(pit[0]) - 6.0 and at_x <= float(pit[1]) + 6.0:
			return true
	return false


func _safe(at_x: float, dir := 0.0) -> float:
	## a landing x: not over a pit (steps off to its near lip)
	var w := clampf(at_x, 8.0, float(sim.width) - 8.0)
	for pit: Array in sim.pits:
		if w >= float(pit[0]) - 6.0 and w <= float(pit[1]) + 6.0:
			var near_left := absf(w - float(pit[0])) < absf(w - float(pit[1]))
			if dir != 0.0:
				near_left = dir < 0.0
			w = float(pit[0]) - 10.0 if near_left else float(pit[1]) + 10.0
	return w


## The nearest thing worth showing: an unmet survivor of this stage or an unseen nook.
func _spot() -> Dictionary:
	var p = sim.iris
	var best := {}
	var best_d := SHOW_X
	for s: Dictionary in sim.survivors.here:
		if not sim.survivors.met.has(s.id):
			var d := absf(float(s.x) - p.x)
			if d < best_d and d > 70.0:   # nearer than that she has found them
				best = {"id": String(s.id), "x": float(s.x)}
				best_d = d
	for s: Dictionary in spots:
		if not seen.has(s.id):
			var d := absf(float(s.x) - p.x)
			if d < best_d and d > SEEN_X:
				best = {"id": String(s.id), "x": float(s.x)}
				best_d = d
	for s: Dictionary in sim.secrets.here:
		if sim.secrets.openable(s) and not seen.has(s.id):
			var d := absf(s.x - p.x)
			if d < best_d:
				best = {"id": String(s.id), "x": s.x}
				if s.has("perch"):
					best.perch = Vector2(float(s.perch[0]), float(s.perch[1]) - 4.0)
				best_d = d
	for s: Dictionary in sim.secrets.calls:   # in the hub: the way back to a world with one of them in it
		var d := absf(s.x - p.x)
		if not seen.has(s.id) and d < best_d:
			best = {"id": String(s.id), "x": s.x}
			best_d = d
	return best


## Where the way on is, from here: the stage's exit, or the hub's nearest open door. -1 if none.
func _way() -> float:
	var p = sim.iris
	if sim.stage == "home" and sim.hub != null:
		var best := -1.0
		for d: Dictionary in sim.hub.deps:
			if sim.hub.world_of(sim, d) == "" and String(d.phase) != "open":
				continue
			var dx := -1.0
			if d.has("door"):
				dx = float(d.door[0])
			elif String(d.kind) == "ferry":
				dx = (float(d.x0) + float(d.x1)) * 0.5
			if dx >= 0.0 and (best < 0.0 or absf(dx - p.x) < absf(best - p.x)):
				best = dx
		return best
	return sim.exit_x if sim.exit_x > 0.0 else -1.0


func step() -> void:
	var p = sim.iris
	flap += 1
	if tilt > 0:
		tilt -= 1
	# headway: her furthest x grows, or she is not idle
	if p.x > best_x + 40.0:
		best_x = p.x
		idle = 0
	else:
		idle += 1
	for s: Dictionary in spots:   # a nook is seen once she has stood near it
		if absf(p.x - float(s.x)) <= SEEN_X:
			seen[s.id] = true
	for s: Dictionary in sim.secrets.here:   # ... and a secret, once she has stood at it with the color to open it
		if absf(p.x - s.x) <= SEEN_X and absf(p.y - s.floor) <= SEEN_Y and p.on_ground and sim.secrets.openable(s):
			seen[s.id] = true
	for s: Dictionary in sim.secrets.calls:
		if absf(p.x - s.x) <= SEEN_X and absf(p.y - s.floor) <= SEEN_Y and p.on_ground:
			seen[s.id] = true
	if absf(p.vx) < 0.1 and p.on_ground:
		still += 1
	else:
		still = 0
	if p.vx > 0.3:
		face = 1
	elif p.vx < -0.3:
		face = -1

	if absf(x - p.x) > 900.0 and mode == "follow" or absf(x - p.x) > 2400.0:
		x = p.x - 30.0 * float(face)   # she was taken somewhere far (a lantern, a stage's start): it is simply there
		y = p.y - 40.0
		on_perch = false

	var want_mode := "follow"
	var sp := _spot()
	if not sp.is_empty():
		want_mode = "show"
		target = sp.perch if sp.has("perch") else Vector2(_safe(float(sp.x) + 14.0 * float(face)), _floor(float(sp.x)))
		_id = String(sp.id)
		look_x = float(sp.x)
	elif (idle >= GUIDE_IDLE or leading) and _way() >= 0.0 and absf(_way() - p.x) > 90.0 and lead_t < LEAD_GIVE_UP and sim.locked.x < 0.0:
		want_mode = "guide"
		if not leading:
			leading = true
			lead_t = 0
		lead_t += 1
		var dir: float = signf(_way() - p.x)
		if guide_at < 0.0 or absf(p.x - guide_at) <= GUIDE_COME:
			var step_to: float = p.x + dir * GUIDE_AHEAD
			guide_at = _safe(clampf(step_to, minf(p.x, _way()), maxf(p.x, _way())), dir)
			lead_t = 0
		target = Vector2(guide_at, _floor(guide_at))
		look_x = _way()
	elif still >= REST_FRAMES:
		leading = false
		want_mode = "rest"
		var rx: float = _safe(p.x - 26.0 * float(face))
		target = Vector2(rx, _floor(rx))
		look_x = p.x
	else:
		guide_at = -1.0
		leading = false
		# trail behind and above, drifting a little
		var bob: float = sin(float(flap) / 23.0) * 5.0
		var fx: float = p.x - 30.0 * float(face) + sin(float(flap) / 37.0) * 10.0
		target = Vector2(fx, p.y - 38.0 + bob)
	if want_mode != "guide" and want_mode != "show":
		guide_at = -1.0
	if want_mode == "follow" and mode != "follow":
		perch_t = 0
	mode = want_mode

	var perched_goal := mode != "follow"
	var to := target - Vector2(x, y)
	var d := to.length()
	if perched_goal and d < 3.0:
		if not on_perch:
			on_perch = true
			perch_t = 0
			sim.events.append({"type": "raven_land", "pos": Vector2(x, y)})
		perch_t += 1
		x = target.x
		y = target.y
		face = 1 if look_x >= x else -1
		if perch_t == 20 and mode != "rest":
			tilt = 40
		if perch_t % 240 == 120 and mode == "show" and sim.frame - _croak_at > 600:
			_croak_at = sim.frame
			sim.events.append({"type": "raven_croak", "pos": Vector2(x, y)})
		return
	if on_perch and perched_goal and d >= 3.0 and perch_t < TAKEOFF:
		perch_t += 1   # the wings open before it goes
		return
	if on_perch:
		on_perch = false
		sim.events.append({"type": "raven_flap", "pos": Vector2(x, y)})
	var sp_v := minf(SPEED + (1.5 if absf(p.vx) > 2.0 else 0.0), d * 0.12 + 0.6)
	if d > 0.001:
		x += to.x / d * sp_v
		y += to.y / d * sp_v
	# a wide way off from her: hurry back
	if mode == "follow" and absf(x - p.x) > 140.0:
		x = lerpf(x, p.x, 0.08)
	if mode == "follow" and absf(x - p.x) < 14.0 and absf(y - (p.y - 30.0)) < 14.0:
		y -= 1.0
	if mode == "follow":
		face = 1 if to.x >= 0.0 else -1
		if face != (1 if p.vx >= 0.0 else -1) and absf(p.vx) > 0.3:
			face = 1 if p.vx > 0.0 else -1
	if flap % 14 == 0 and mode != "follow":
		sim.events.append({"type": "raven_flap", "pos": Vector2(x, y)})
	if not sp.has("perch"):   # a perch of its own may be under a roof, or down between two walls
		y = minf(y, _floor(x))
