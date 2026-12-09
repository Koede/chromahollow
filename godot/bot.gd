extends RefCounted
## Plays the game by a few plain rules. The tests use it to prove each stage can be finished from
## its first step to its last, and `--bot` lets the game play itself.

const Sim := preload("res://sim.gd")

const SIGHT := {"husk": 110.0, "sable": 110.0, "keeper": 110.0, "beast": 240.0, "thrower": 250.0, "bearer": 220.0}
const STEP := Sim.RUN_SPEED + 0.1  # anything nearer than one stride counts as there


func decide(g: Sim) -> Dictionary:
	var p := g.iris
	# nothing to press while she is down, kneeling, or being walked to where she kneels
	if g.done or g.led or p.state == "dead" or p.state == "pickup" or p.state == "take" or p.state == "sit" or p.state == "sob":
		return {}
	var out := {}
	# once she has the red, she wears it
	if g.has_red and p.stance != "red":
		out["red"] = true

	# a bolt about to reach her: face where it came from and turn it back
	for b: Sim.Bolt in g.bolts:
		if b.turned or (p.x - b.x) * b.vx <= 0.0 or b.y < p.y - 42.0 or b.y > p.y - 2.0:
			continue
		if absf(b.x - p.x) / absf(b.vx) <= 7.0:
			var toward := -int(signf(b.vx))
			if p.state == "free":
				if p.facing != toward:
					out["right" if toward > 0 else "left"] = true
				else:
					out["parry"] = true
			return out

	# the nearest thing that can hurt her, if it is close and on her level
	var foe: Sim.Foe = null
	var best := 1e9
	for f: Sim.Foe in g.foes:
		if f.state == "dead" or f.state == "gone":
			continue
		if f.wakes == "red" and not g.has_red:
			continue
		if f.kind == "sable" and g.training != "on" and g.training != "quiet":
			continue
		if (f.kind == "keeper" and not g.court_on) or (f.kind == "bearer" and not g.front_on):
			continue
		# nothing to be done about one she cannot get at: past the edge of a fight she is held in, or
		# over a wall or bank from her. Going back for it only walks her up and down that wall.
		if g.locked.x >= 0.0 and (f.x < g.locked.x - 4.0 or f.x > g.locked.y + 4.0):
			continue
		if _wall_between(g, p.x, f.x, minf(p.y, f.y)):
			continue
		# a bolt thrower she is behind can do her no harm: leave it
		if f.kind == "thrower" and (p.x - f.x) * f.facing < 0.0:
			continue
		var d := absf(f.x - p.x)
		if d < float(SIGHT[f.kind]) and d < best and absf(f.y - p.y) < 34.0:
			best = d
			foe = f
	if foe == null:
		_travel(g, out)
	elif foe.kind == "beast":
		_fight_beast(g, foe, out)
	elif foe.kind == "bearer":
		_fight_bearer(g, foe, out)
	else:
		_fight(g, foe, out)
	return out


## Whether something solid stands between two places whose top is more than 12 px above `top`
## (the higher of the two): the same test as a blade's in Sim._in_reach.
func _wall_between(g: Sim, a: float, b: float, top: float) -> bool:
	for s: Rect2 in g.solids:
		if s.position.x >= minf(a, b) and s.end.x <= maxf(a, b) and s.position.y < top - 12.0:
			return true
	return false


## Walk one way, getting over whatever is in it: jump at walls and pit edges, kick up walls she
## catches, and use the second jump if a pit is opening under her.
func _go(g: Sim, dir: int, out: Dictionary) -> void:
	var p := g.iris
	out["right" if dir > 0 else "left"] = true
	if p.cling != 0:
		out["jump"] = true
	elif p.on_ground:
		if p.wall == dir:
			out["jump"] = true
		for pit: Array in g.pits:
			var edge: float = pit[0] if dir > 0 else pit[1]
			if (edge - p.x) * dir > 0.0 and (edge - p.x) * dir < 4.0:
				out["jump"] = true
	elif p.vy > 1.0 and p.jumps > 0 and p.y > g.ground - 30.0:
		for pit: Array in g.pits:
			if p.x > pit[0] - 4.0 and p.x < pit[1] + 4.0:
				out["jump"] = true
	if g.stage == "gray" and g.village != "over":
		# on the village roofs she goes as Sable showed her: a leap from each roof's edge, and the
		# second jump when a wall stops her in the air
		if p.on_ground and p.y < g.ground - 1.0 and g.floor_at(p.x + dir * 6.0, p.y) > p.y + 4.0:
			out["jump"] = true
		elif not p.on_ground and p.cling == 0 and p.wall == dir and p.jumps > 0 and p.kick == 0:
			out["jump"] = true


## Close with it and cut it down; a landed cut flows straight into the axe.
func _press(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var toward := 1 if foe.x >= p.x else -1
	var gap: float = absf(foe.x - p.x) - float(foe.spec.get("girth", 0.0))
	if gap > 24.0:
		_go(g, toward, out)
	elif p.state == "free" and p.facing != toward and absf(foe.x - p.x) >= 6.0:
		# turn to it; but not when she stands on its middle, where every step would carry her across
		# it and turn her again: there she strikes as she stands, and a blade reaches a little behind her
		out["right" if toward > 0 else "left"] = true
	elif g.has_axe and p.state == "light" and p.landed_hit and foe.state == "stagger":
		out["heavy"] = true
	else:
		out["light"] = true


## Face it, and raise the shield when its blow is `eta` frames away.
func _answer(g: Sim, foe: Sim.Foe, eta: float, out: Dictionary) -> void:
	var p := g.iris
	var toward := 1 if foe.x >= p.x else -1
	if p.state != "free":
		return
	if p.facing != toward:
		out["right" if toward > 0 else "left"] = true
	elif eta <= 6.0:
		out["parry"] = true


## Sable, the husks, the bell keeper, and the bolt throwers (whose bolts are dealt with above).
func _fight(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var s := foe.spec
	var dist := absf(foe.x - p.x)
	var eta := 999.0
	if foe.state == "windup":
		eta = float(s.windup) - foe.t
	elif foe.state == "again":
		eta = float(s.again) - foe.t
	elif foe.state == "strike":
		eta = 0.0
	if eta < 999.0 and dist < float(s.reach) + 10.0:
		_answer(g, foe, eta, out)
	else:
		_press(g, foe, out)


func _fight_beast(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var s := foe.spec
	var ahead := (p.x - foe.x) * foe.facing  # how far in front of its horns she stands
	var eta := 999.0
	match foe.state:
		"tell":
			eta = float(s.tell) - foe.t + maxf(0.0, (ahead - float(s.front) - 8.0) / float(s.charge_speed))
		"charge":
			if ahead > 0.0:
				eta = maxf(0.0, (ahead - float(s.front) - 8.0) / float(s.charge_speed))
		"toss_tell":
			if absf(foe.x - p.x) < float(s.toss_reach) + 10.0:
				eta = float(s.toss_tell) - foe.t
		"toss":
			eta = 0.0
	if eta < 999.0:
		_answer(g, foe, eta, out)
	elif foe.state == "charge":
		pass  # it has gone by: let it run itself out
	else:
		_press(g, foe, out)


func _fight_bearer(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var s := foe.spec
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	match foe.state:
		"thrust_windup":
			if dist < float(s.thrust_reach) + 12.0:
				_answer(g, foe, float(s.thrust_windup) - foe.t, out)
		"thrust":
			_answer(g, foe, 0.0, out)
		"sweep_windup", "again":
			# the cloth cannot be turned aside: be in the air when it comes
			if float(s[foe.state]) - foe.t <= 3.0 and p.on_ground and p.state == "free" and dist < float(s.sweep_reach) + 16.0:
				out["jump"] = true
		"sweep":
			if p.on_ground and p.state == "free" and foe.t < 4:
				out["jump"] = true
		"stagger", "thrust_recover", "sweep_recover", "plant":
			_press(g, foe, out)
		_:
			# stand where the pole can reach, and wait for it
			if dist > 84.0:
				_go(g, toward, out)
			elif p.state == "free" and p.facing != toward:
				out["right" if toward > 0 else "left"] = true


func _travel(g: Sim, out: Dictionary) -> void:
	var p := g.iris
	var target := g.width
	if g.axe_x >= 0.0:
		target = g.axe_spot()  # where she will kneel to the axe: stand there until the quiet has passed
		if p.facing != g.axe_dir:
			# come at the spot from beyond it, so that she waits there facing the axe
			target -= g.axe_dir * 2.0 * STEP
	elif g.spark_live:
		target = g.spark_x
	elif g.stage == "gray" and g.village == "race":
		target = g.seat_x()  # up the bell tower, to sit beside Sable
	elif g.stage == "red":
		target = g.exit_x + 4.0
		if g.bearer.state == "dead" and not g.has_red:
			target = g.banner_spot()  # the banner: go and stand beside its pole
	var dir := 0
	if target > p.x + STEP:
		dir = 1
	elif target < p.x - STEP:
		dir = -1
	if dir == 0:
		if g.axe_x >= 0.0 and p.facing != g.axe_dir and p.state == "free":
			# beyond the axe's spot: one step back toward it turns her round
			out["right" if g.axe_dir > 0 else "left"] = true
		# there: wait. Pressing on would only walk her back and forth across the spot.
		return
	# a sealed way across her path: a red cut opens it
	for s: Dictionary in g.seals:
		if not s.open and int(s.block) >= 0 and (float(s.x) - p.x) * dir > -4.0 and (float(s.x) - p.x) * dir < 34.0:
			if g.has_red and p.stance == "red":
				# the slash is the third cut of the chain
				if p.state == "free" and p.facing != dir:
					out["right" if dir > 0 else "left"] = true
				else:
					out["light"] = true
			return
	_go(g, dir, out)
