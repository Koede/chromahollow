extends RefCounted
## Plays the game by a few plain rules. The tests use it to prove each stage can be finished from
## its first step to its last, and `--bot` lets the game play itself. It uses the new moves where
## they belong in real play: slides on open ground and under bolts, the dash over pits, the vault at
## walls two jumps nearly clear, the rising cut and the juggle on husks, and the answers to a parry.

const Sim := preload("res://sim.gd")

const SIGHT := {"husk": 110.0, "sable": 110.0, "keeper": 110.0, "beast": 240.0, "thrower": 250.0, "bearer": 220.0, "pike": 180.0, "bulwark": 160.0,
	"hookman": 260.0, "dropper": 140.0, "scrambler": 140.0, "warden": 200.0, "lieutenant": 200.0}
const STEP := Sim.RUN_TOP + 0.1  # anything nearer than one stride at full speed counts as there

var slid := false        # it has slid on this stretch: not again until it has stopped or jumped
var dashed := false      # it has dashed on this jump over a pit
var wear := "red"        # the color it puts on as soon as it owns it ("" keeps gray); it must be a primary to parry
var juggled := 0         # air cuts made on a lifted husk this time off the ground


func decide(g: Sim) -> Dictionary:
	var p := g.iris
	# nothing to press while she is down, kneeling, or being walked to where she kneels
	if g.done or g.led or p.state == "dead" or p.state == "pickup" or p.state == "take" or p.state == "sit" or p.state == "sob":
		return {}
	if p.on_ground:
		dashed = false
		juggled = 0
	if not p.on_ground or (absf(p.vx) < 0.01 and p.state == "free"):
		slid = false
	var out := {}
	# once she has the color it wears, she wears it (by a pick, not a toggle: the bot sends what it wants)
	if wear != "" and g.owns(wear) and p.stance != wear:
		out["color"] = wear

	# a clean parry has just landed: answer it, the lunge before the axe and the crush after
	# (a bolt turned back leaves nobody to answer, and a second bolt may be on its way)
	# (and not when another blow will land before the crush is done)
	var first := _first_blow(g)
	var soon := _blow_eta(g, first) if first != null else 999.0
	if p.state == "free" and p.free > 0 and (p.riposte_foe != null or g.bolts.is_empty()) and (soon > 40.0 or first == p.riposte_foe) \
			and _bolt_eta(g) > 40.0:
		out["heavy" if g.has_axe and p.on_ground else "light"] = true
		return out

	# a bolt about to reach her: slide under it running at the first engine, else face it and turn it back
	for b: Sim.Bolt in g.bolts:
		if b.turned or (p.x - b.x) * b.vx <= 0.0 or b.y < p.y - 42.0 or b.y > p.y - 2.0:
			continue
		var toward := -int(signf(b.vx))
		var eta := absf(b.x - p.x) / absf(b.vx)
		if b.from_x < _first_engine(g) and p.on_ground and p.state == "free" and p.want == toward and p.dodge_cooldown == 0 \
				and eta <= 12.0 and eta >= 3.0:
			out["right" if toward > 0 else "left"] = true
			out["dodge"] = true
			return out
		if p.state == "slide" and p.t < 14:
			return out  # it is going over her
		if eta <= 7.0:
			if p.state == "free":
				if p.facing != toward:
					out["right" if toward > 0 else "left"] = true
				else:
					out["parry"] = true
			return out

	# two at once: whichever blow lands first is the one to turn, whoever she meant to fight
	# (no cut is begun that would still be swinging when it lands)
	if soon <= 28.0:
		_answer(g, first, soon, out)
		return out

	var foe := _nearest(g, 1e9, true)
	if foe == null:
		_travel(g, out)
	elif foe.kind == "beast":
		_fight_beast(g, foe, out)
	elif foe.kind == "bearer":
		_fight_bearer(g, foe, out)
	elif foe.kind == "husk":
		_fight_husk(g, foe, out)
	elif foe.kind in ["pike", "bulwark", "warden", "lieutenant"]:
		_fight_guarded(g, foe, out)
	else:
		_fight(g, foe, out)
	return out


## Frames until the nearest bolt flying at her reaches her, or 999.
func _bolt_eta(g: Sim) -> float:
	var p := g.iris
	var soon := 999.0
	for b: Sim.Bolt in g.bolts:
		if b.turned or (p.x - b.x) * b.vx <= 0.0 or b.y < p.y - 42.0 or b.y > p.y - 2.0:
			continue
		soon = minf(soon, absf(b.x - p.x) / absf(b.vx))
	return soon


## Frames until this foe's blow lands on her where she stands, or 999 if none is coming.
func _blow_eta(g: Sim, f: Sim.Foe) -> float:
	var p := g.iris
	var s := f.spec
	if absf(f.y - p.y) > 34.0 and f.kind != "hookman":
		return 999.0
	var dist := absf(f.x - p.x)
	match f.kind:
		"beast":
			return _beast_eta(g, f)
		"thrower":
			# the next bolt it looses, if she stands in its line
			var ahead := (p.x - f.x) * f.facing
			if ahead <= 12.0 or ahead >= float(s.sight) or absf(f.y - p.y) > 44.0:
				return 999.0
			var flight := maxf(0.0, ahead - 28.0) / float(s.bolt_speed)
			if f.state == "wind":
				return float(s.wind) - f.t + flight
			if f.state == "loose" and f.count < int(s.get("volley", 1)):
				return float(s.volley_gap) * f.count - f.t + flight
			return 999.0
		"hookman":
			# it throws from its ledge, above her: whatever the height, if it has a line to her
			if g._hook_line(f):
				var eta := _eta(f)
				return eta + float(s.get("lands", 0)) if eta < 999.0 else 999.0
			return 999.0
		"pike", "bulwark", "warden", "lieutenant", "scrambler":
			if dist < float(s.reach) + 16.0:
				var eta := _eta(f)
				return eta + float(s.get("lands", 0)) if eta < 999.0 else 999.0
	return 999.0


## The foe whose blow will land on her soonest.
func _first_blow(g: Sim) -> Sim.Foe:
	var best: Sim.Foe = null
	var soon := 999.0
	for f: Sim.Foe in g.foes:
		if f.state == "dead" or f.state == "gone":
			continue
		var eta := _blow_eta(g, f)
		if eta < soon:
			soon = eta
			best = f
	return best


## Where the first bolt thrower stands: the bot slides under bolts only from the engines before the
## tower, and takes the later ones head on.
func _first_engine(g: Sim) -> float:
	var at := 1e9
	for f: Sim.Foe in g.foes:
		if f.kind == "thrower":
			at = minf(at, f.home)
	return at + 200.0


## The nearest thing that can hurt her, if it is close and on her level (a lifted husk up to 60 px
## above her counts: she means to follow it up). sight: only as near as it would fight it.
func _nearest(g: Sim, within: float, sight: bool) -> Sim.Foe:
	var p := g.iris
	var foe: Sim.Foe = null
	var best := within
	for f: Sim.Foe in g.foes:
		if f.state == "dead" or f.state == "gone":
			continue
		if f.wakes == "red" and not g.has_red:
			continue
		if f.kind == "sable" and g.training != "on" and g.training != "quiet":
			continue
		if f.kind == "dropper" and f.state in ["hang", "drop_tell", "fall", "crush"]:
			continue  # walk on: out from under it is the answer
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
		# a husk she has thrown up, or that lies where it fell under her, is still hers to follow
		var level := absf(f.y - p.y) < 34.0 or ((f.state == "launched" or f.state == "downed") and absf(f.y - p.y) < 70.0)
		if (not sight or d < float(SIGHT[f.kind])) and d < best and level:
			best = d
			foe = f
	return foe


## Whether something solid stands between two places whose top is more than 12 px above `top`
## (the higher of the two): the same test as a blade's in Sim._wall_between.
func _wall_between(g: Sim, a: float, b: float, top: float) -> bool:
	for i in g.solids.size():
		var s: Rect2 = g.solids[i]
		if not g.hanging[i] and s.position.x >= minf(a, b) and s.end.x <= maxf(a, b) and s.position.y < top - 12.0:
			return true
	return false


## Walk one way, getting over whatever is in it: jump at walls and pit edges, take the second jump
## early at a wall one jump does not clear (two quick jumps come up just short of the tall walls,
## and the vault takes her the rest of the way), kick up walls she catches, dash at the top of the
## jump over a pit, and keep the second jump for a fall short.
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
	elif p.wall == dir and p.jumps == 1 and p.vy < 0.0 and p.vy >= -3.25 and p.state == "free":
		out["jump"] = true  # nine frames into the first jump, still rising
	else:
		var over_pit := false
		for pit: Array in g.pits:
			if p.x > pit[0] - 4.0 and p.x < pit[1] + 4.0:
				over_pit = true
		if over_pit and not dashed and p.dash_ready and p.state == "free" and p.vy > -0.5 and p.y < g.ground - 20.0:
			out["dodge"] = true  # forward, the way it holds: it never dashes back
			dashed = true
		elif over_pit and p.vy > 1.0 and p.jumps > 0 and p.y > g.ground - 30.0:
			out["jump"] = true
	if g.stage == "gray" and g.village != "over":
		# on the village roofs she goes as Sable showed her: a leap from each roof's edge, and the
		# second jump when a wall stops her in the air
		if p.on_ground and p.y < g.ground - 1.0 and g.floor_at(p.x + dir * 6.0, p.y) > p.y + 4.0:
			out["jump"] = true
		elif not p.on_ground and p.cling == 0 and p.wall == dir and p.jumps > 0 and p.kick == 0:
			out["jump"] = true


## Close with it and cut it down; a landed cut flows straight into the axe.
func _press(g: Sim, foe: Sim.Foe, out: Dictionary, axe := true) -> void:
	var p := g.iris
	var toward := 1 if foe.x >= p.x else -1
	var gap: float = absf(foe.x - p.x) - float(foe.spec.get("girth", 0.0))
	if gap > 24.0:
		_go(g, toward, out)
	elif p.state == "free" and p.facing != toward and absf(foe.x - p.x) >= 6.0:
		# turn to it; but not when she stands on its middle, where every step would carry her across
		# it and turn her again: there she strikes as she stands, and a blade reaches a little behind her
		out["right" if toward > 0 else "left"] = true
	elif axe and g.has_axe and p.state == "light" and p.landed_hit and foe.state == "stagger":
		out["heavy"] = true
	else:
		out["light"] = true


## Face it, and raise the shield when its blow is `eta` frames away.
func _answer(g: Sim, foe: Sim.Foe, eta: float, out: Dictionary) -> void:
	var p := g.iris
	var toward := 1 if foe.x >= p.x else -1
	if absf(foe.x - p.x) < 6.0 and foe.kind != "thrower":
		toward = -foe.facing  # standing on it: face the way it faces her, not the way the pixel tips
	if p.state != "free":
		return
	if p.facing != toward:
		out["right" if toward > 0 else "left"] = true
	elif eta <= 6.0 and eta + 2.0 >= float(p.safe):
		# (in the safe frames a clean parry gives her, the blow cannot touch her: keep the shield
		# for whatever comes after)
		out["parry"] = true


func _eta(foe: Sim.Foe) -> float:
	var s := foe.spec
	if foe.state == "windup":
		return float(s.windup) - foe.t
	if foe.state == "again":
		return float(s.again) - foe.t
	if foe.state == "strike":
		return 0.0
	return 999.0


## A pike or a bulwark: neither flinches, and a bulwark's shield turns a blade from the front, so
## cutting at one only gives it time to strike. Wait just outside its reach, parry the blow, and
## answer the parry; cut at it only while it reels.
func _fight_guarded(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	var eta := _eta(foe)
	if eta < 999.0 and dist < float(foe.spec.reach) + 16.0:
		_answer(g, foe, eta + float(foe.spec.get("lands", 0)), out)
	elif foe.state == "stagger" and float(foe.spec.stagger) - foe.t > 16.0:
		# the sword only: an axe begun late in the reel is still rising when the shield comes back
		_press(g, foe, out, false)
	elif foe.state == "stagger" or foe.state == "recover":
		pass
	elif dist > float(foe.spec.range) - 4.0:
		# walk in until it raises its weapon: it will not come out past its post
		_go(g, toward, out)
	elif p.state == "free" and p.facing != toward:
		out["right" if toward > 0 else "left"] = true


## Sable, the bell keeper, and the bolt throwers (whose bolts are dealt with above).
func _fight(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(foe.x - p.x)
	var eta := _eta(foe)
	if eta < 999.0 and dist < float(foe.spec.reach) + 10.0:
		_answer(g, foe, eta, out)
	else:
		_press(g, foe, out)


## A husk. Before the axe it is lifted with the rising cut, cut three times in the air, and bounced
## on; in the ruins the first is met with a slide and a cut at its feet, and one with no ledge over
## it is lifted, cut and chopped down.
func _fight_husk(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	if foe.state == "launched" or (not p.on_ground and p.air_cuts > 0) or (p.state == "rising" and p.landed_hit and foe.state == "launched"):
		_juggle(g, foe, out)
		return
	var in_ruins: bool = g.has_axe and g.stage == "gray"
	# In the ruins a husk with no ledge over it is lifted and chopped down. A parry there would be
	# answered with the crush, which ends a husk outright, so it is met as the field teaches: hop
	# back as its arm goes up, and step in while it recovers.
	var to_lift: bool = in_ruins and not _ledge_over(g, foe.x)
	var eta := _eta(foe)
	if to_lift and foe.state == "windup" and dist < float(foe.spec.reach) + 16.0:
		if p.state == "free" and p.on_ground and foe.t >= 8 and p.dodge_cooldown == 0:
			out["dodge"] = true
		elif p.state == "free" and foe.t < 8 and p.facing != toward:
			out["right" if toward > 0 else "left"] = true
		return
	if eta < 999.0 and dist < float(foe.spec.reach) + 10.0:
		_answer(g, foe, eta, out)
		return
	if not p.on_ground or foe.state == "downed":
		_press(g, foe, out)
		return
	if p.state == "riposte" or p.state == "rising":
		return  # the lunge or the rising cut runs out: a J now would only chain more cuts on
	var ahead := (foe.x - p.x) * p.facing
	var arm_back := foe.state == "windup" or foe.state == "strike"
	if in_ruins and p.state == "free" and p.facing == toward and ahead > 50.0 and ahead < 120.0 and not arm_back \
			and p.dodge_cooldown == 0 and _open_floor(g, p.x, foe.x):
		out["right" if toward > 0 else "left"] = true
		out["dodge"] = true
		return
	if p.state == "slide":
		if in_ruins:
			out["light"] = true  # the cut at its feet
		return
	# it can be lifted only if its arm will not go back before the cut lands
	var startup := int(Sim.RISING.startup)
	var calm: bool = foe.state == "idle" or foe.state == "stagger" \
		or (foe.state == "approach" and foe.t + startup < int(foe.spec.rest)) \
		or (foe.state == "recover" and foe.t + startup < int(foe.spec.recovery)) \
		or (foe.state == "hit" and foe.t + startup < int(foe.spec.hit_stun))
	var liftable: bool = foe.poise == 0 and calm
	if liftable and p.state == "free" and p.facing == toward and ahead > -4.0 and ahead < 30.0 \
			and (not g.has_axe or to_lift):
		out["up"] = true
		out["light"] = true
		return
	_press(g, foe, out)


## A husk thrown up: jump after it (straight out of the rising cut that landed), cut it three times
## as it hangs there, then come down on it with the plunge (or, with the axe, the chop). Before the
## axe, when one more cut would end it, the plunge ends it instead.
func _juggle(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var toward := 1 if foe.x >= p.x else -1
	if p.on_ground:
		if p.state == "rising" and p.landed_hit:
			out["jump"] = true  # it comes out on the cut's first recovery frame
		elif p.state == "free":
			if absf(foe.x - p.x) > 40.0:
				out["right" if toward > 0 else "left"] = true
			else:
				if p.facing != toward and absf(foe.x - p.x) > 4.0:
					out["right" if toward > 0 else "left"] = true
				out["jump"] = true
		return
	var reach := (foe.x - p.x) * p.facing
	# the cut to come, and whether it would leave the husk standing for the plunge
	var next := p.combo + 1 if (p.state == "light" or p.chain > 0) else 0
	var next_damage: int = Sim.AIR_LIGHT[mini(next, 2)].damage
	var finish: bool = not g.has_axe and foe.hp <= next_damage
	if p.state == "light" and p.aloft:
		# the next cut of the chain once this one has landed, or after the third the chop
		if p.air_cuts < 3 and not finish:
			out["light"] = p.landed_hit and reach > -6.0 and reach < 28.0 and absf(foe.y - p.y) < 30.0
		elif g.has_axe:
			out["heavy"] = true
		return
	if p.state != "free":
		return
	if p.air_cuts < 3 and not finish:
		if reach > -6.0 and reach < 28.0 and absf(foe.y - p.y) < 30.0:
			out["light"] = true
		elif absf(foe.x - p.x) > 4.0:
			out["right" if toward > 0 else "left"] = true
		return
	if g.has_axe:
		out["heavy"] = true  # the chop slams it down and ends the string
		return
	# over it, and down on it: the second jump first if the cuts have brought her down low
	if absf(foe.x - p.x) > 6.0:
		out["right" if toward > 0 else "left"] = true
	if p.jumps > 0 and foe.y - p.y < 30.0:
		out["jump"] = true
	elif absf(foe.x - p.x) <= 8.0 and foe.y > p.y + 4.0:
		out["down"] = true
		out["light"] = true


## Whether there is plain ground between two places: no pit, no wall, no change of floor.
func _open_floor(g: Sim, a: float, b: float) -> bool:
	var lo := minf(a, b)
	var hi := maxf(a, b)
	for pit: Array in g.pits:
		if pit[1] > lo and pit[0] < hi:
			return false
	var y := g.iris.y
	var x := lo
	while x <= hi:
		if absf(g.floor_at(x, y) - y) > 0.5:
			return false
		x += 4.0
	return not _wall_between(g, a, b, y + 13.0)


## Whether a ledge hangs 56 to 71 px over the floor near x: one she would vault onto, chasing a
## husk she had lifted.
func _ledge_over(g: Sim, x: float) -> bool:
	var fl := g.stand_y(x)
	for f: Rect2 in g.platforms:
		var up := fl - f.position.y
		if x > f.position.x - 40.0 and x < f.end.x + 40.0 and up >= 56.0 and up <= 71.0:
			return true
	return false


## Frames until a beast's horns reach her, or 999.
func _beast_eta(g: Sim, foe: Sim.Foe) -> float:
	var p := g.iris
	var s := foe.spec
	var ahead := (p.x - foe.x) * foe.facing  # how far in front of its horns she stands
	match foe.state:
		"tell":
			if ahead < float(s.get("under", 10.0)):
				return float(s.tell) - foe.t + float(s.toss_tell)  # too close to charge: it will toss
			return float(s.tell) - foe.t + maxf(0.0, (ahead - float(s.front) - 8.0) / float(s.charge_speed))
		"charge":
			if ahead > 0.0:
				return maxf(0.0, (ahead - float(s.front) - 8.0) / float(s.charge_speed))
		"toss_tell":
			if absf(foe.x - p.x) < float(s.toss_reach) + 10.0:
				return float(s.toss_tell) - foe.t
		"toss":
			return 0.0
	return 999.0


func _fight_beast(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var s := foe.spec
	var eta := _beast_eta(g, foe)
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
	elif g.stage == "home":
		target = g.home_x  # the red cloth, now tied on the tower; she stops a little short of it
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
	# a slide on a clear run: once a stretch, at speed, with nothing near to fight and nothing ahead
	if not slid and p.state == "free" and p.on_ground and p.facing == dir and p.momentum >= 0.5 \
			and p.dodge_cooldown == 0 and not out.has("jump") and absf(target - p.x) > 100.0 \
			and _nearest(g, 160.0, false) == null and _clear_ahead(g, dir, 100.0):
		out["dodge"] = true
		slid = true


## Whether the next `span` px her way are plain running: no pit's lip, wall, edge, locked edge or end
## of the stage.
func _clear_ahead(g: Sim, dir: int, span: float) -> bool:
	var p := g.iris
	var to := p.x + dir * span
	if to < Sim.HALF + 2.0 or to > g.width - Sim.HALF - 2.0:
		return false
	if g.locked.x >= 0.0 and (to < g.locked.x or to > g.locked.y):
		return false
	var d := 0.0
	while d <= span:
		if absf(g.floor_at(p.x + dir * d, p.y) - p.y) > 0.5:
			return false
		d += 4.0
	for s: Rect2 in g.solids:
		var lo := minf(p.x, to) - Sim.HALF
		var hi := maxf(p.x, to) + Sim.HALF
		if s.end.x > lo and s.position.x < hi and p.y > s.position.y + 0.01 and p.y - Sim.TALL < s.end.y:
			return false
	return true
