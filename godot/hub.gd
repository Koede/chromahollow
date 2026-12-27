extends RefCounted
## Gray Hollow as the hub. There is no world map: after the Red Kingdom she walks home, and from
## then on the village is the way to every other world. Each way out is found in the village itself,
## by a different method, and none of them is written on screen:
##
##   ferry   the ferryman, at the end of the jetty: she stands there and he comes for her. He rows
##           the first world she can reach (blue; the second ride, purple).
##   shine   light that falls on her oddly in the field and, if she stays in it, lays a stair of
##           light across the sky to a door (the Golden Sanctum, yellow).
##   gate    the last keeper's hall (finale.gd): the yard where Sable fell. She stands still there, for a long while, once the
##           primaries are hers, and the yard goes quiet and then the gray opens. Nothing is shown until she has stood a while.
##   reveal  a way that shows itself as she walks toward it, one step ahead of her feet: embers
##           on the court's far side, a vine up the last tree.
##
## Which are open is the color system's own rule: a departure lists the colors she must already own
## (`needs`) and the world it leads to; it is offered only while she does not own that world's
## color, and only if the stage exists (`stages`). The data is the level file's `hub` list, so a
## world that is added later adds a departure there and nothing here.
##
## The way back. A world she has finished is not offered as a new one, but its color wakes the way she first found it by:
## worn in the village, it opens the departure whose `back` lists it, and the world is quiet when she gets there
## (quiet.gd). The color decides, so two worlds can share a spot: in gray, or any other color, the departure is what it
## always was. The Red Kingdom had no way out of the village, only the spark that went ahead of her at the last tree, so
## it has one of its own kind:
##
##   spark   the ground at the last tree: she stands still there in red, and the spark rises and goes ahead of her
##
## Nothing in this file moves her except the last step of a departure, which freezes her (like the
## ends of the other stages) and tells the view where she is going: `game.depart`.
##
## Each departure in `hub.departures`:
##   id, kind, needs                      as above
##   world                                the stage it leads to (ferry: `worlds`, a list of {world, needs})
##   ferry:  x0, x1                       where she stands on the jetty
##   shine:  x, w, steps, door            the shaft's place and width, the stair [x, y, w] and the door's [x, y]
##   spark:  x, w                         where she stands
##   any:    back                         the finished worlds it leads back to, in their colors
##   reveal: stones, door, reach, style   the way's [x, y, w] stones, the door's [x, y], how near she must come, how it looks

const WAIT := 60          # frames she stands at the ferry before the ferryman comes
const BOARD := 45         # ... and then before he rows her off
const SHINE := 40         # frames she stands in the shaft before the stair begins
const SHINE_GAP := 7      # frames between one step of the stair and the next
const SHINE_SEE := 140.0  # how far off the shaft shows itself
const REVEAL_SEE := 260.0 # how far off the first stone's glow shows
const GATE_STAY := 300         # frames she stands in the yard before the gray opens (the hint comes at a third, the opening at two thirds)
const SPARK_RISE := 40          # frames she stands at the last tree in red before the spark rises
const SPARK_STAY := 130         # ... and before it takes her
const DOOR_STAY := 30     # frames she stands in a door before it takes her
const DOOR_X := 12.0      # ... within this far of its middle
const DOOR_Y := 8.0       # ... and this far of its height

var deps: Array = []      # the level's departures with what each has done so far: {..., phase, t, shown}


func _init(data: Dictionary) -> void:
	for d: Dictionary in data.get("departures", []):
		var s: Dictionary = d.duplicate(true)
		s.phase = "idle"
		s.t = 0
		s.shown = 0     # steps or stones laid so far
		s.leads = ""    # the world it leads to for her now
		s.laid = []     # the ledges it has put into the level
		deps.append(s)


func dep(id: String) -> Dictionary:
	for d: Dictionary in deps:
		if d.id == id:
			return d
	return {}


## Whether this departure takes her back to a finished world in the color she wears.
func goes_back(g: Variant, d: Dictionary) -> bool:
	var c: String = g.iris.stance
	return c != "" and d.get("back", []).has(c) and g.owns(c)


## The world a departure leads to for her now, or "": back to the finished world whose color she wears, if it is one of
## this departure's; else the first new one: every color it needs is hers, she does not yet own the world's own, and the
## stage exists.
func world_of(g: Variant, d: Dictionary) -> String:
	if goes_back(g, d):
		return g.iris.stance
	var options: Array = d.worlds if d.has("worlds") else ([{"world": d.world, "needs": d.get("needs", [])}] if d.has("world") else [])
	for o: Dictionary in options:
		var w := String(o.world)
		if not g.STAGES.has(w) or g.owns(w):
			continue
		var ok := true
		for c: String in o.get("needs", []):
			ok = ok and g.owns(c)
		if ok and g.route_open(w):
			return w
	return ""


## Where she is put when she comes back from a world she left by this departure: the spot she
## left from, so that the ferryman's second ride begins where the first did.
func spawn_x(id: String) -> float:
	var d := dep(id)
	if d.is_empty():
		return -1.0
	match String(d.kind):
		"ferry":
			return float(d.x0) + 6.0
		"shine":
			return float(d.x) - 40.0
		"gate", "spark":
			return float(d.x) - 60.0
		_:
			var s: Array = d.stones[0]
			return float(s[0]) - 50.0


## Where a departure begins, on the ground.
func foot_x(d: Dictionary) -> float:
	match String(d.kind):
		"ferry":
			return (float(d.x0) + float(d.x1)) * 0.5
		"reveal":
			return float(d.stones[0][0]) - 6.0
		_:
			return float(d.x)


## The shaft: is she standing in it?
func in_shaft(g: Variant, d: Dictionary) -> bool:
	return absf(g.iris.x - float(d.x)) <= float(d.w) * 0.5 and g.iris.on_ground


func step(g: Variant) -> void:
	if g.done:
		return
	for d: Dictionary in deps:
		var w := world_of(g, d)
		if int(d.shown) > 0 and g.iris.y < g.ground - 4.0 and String(d.leads) != "":
			w = d.leads   # a path she is up on stays what it was, whatever she wears now
		if w != String(d.leads):
			_turn(g, d, w)
		if w == "":
			continue
		match String(d.kind):
			"ferry":
				_ferry(g, d, w)
			"shine":
				_shine(g, d, w)
			"reveal":
				_reveal(g, d, w)
			"gate":
				_gate(g, d, w)
			"spark":
				_spark(g, d, w)


## It leads somewhere else now (she changed color), or nowhere: a wait begins again, and what was laid of a path stays
## only if there is still somewhere for it to go.
func _turn(g: Variant, d: Dictionary, w: String) -> void:
	d.leads = w
	d.t = 0
	if w == "" or int(d.shown) == 0:
		d.phase = "idle"
		d.shown = 0
		d.seen = 0
		for r: Rect2 in d.laid:
			g.platforms.erase(r)
		d.laid.clear()
	elif String(d.phase) == "here":
		d.phase = "wait"


func _lay(g: Variant, d: Dictionary, s: Array) -> void:
	var r := Rect2(float(s[0]), float(s[1]), float(s[2]), 4.0)
	g.platforms.append(r)
	d.laid.append(r)
	d.shown += 1


func _calm(g: Variant) -> bool:
	return g.iris.on_ground and g.iris.state == "free"


func _ferry(g: Variant, d: Dictionary, w: String) -> void:
	var at: bool = _calm(g) and g.iris.x >= float(d.x0) and g.iris.x <= float(d.x1)
	if String(d.phase) == "idle":
		d.phase = "wait"
	if not at:
		d.t = 0   # the ferryman comes only to someone who stays
		return
	d.t += 1
	if String(d.phase) == "wait" and d.t >= WAIT:
		d.phase = "here"
		d.t = 0
		g.events.append({"type": "ferry_come", "world": w, "pos": Vector2(float(d.x0) - 18.0, g.ground)})
	elif String(d.phase) == "here" and d.t >= BOARD:
		_leave(g, d, w)


## The yard: standing still in it, long enough, opens the way. Moving off, or any blow, starts the count again.
func _gate(g: Variant, d: Dictionary, w: String) -> void:
	if String(d.phase) == "idle":
		d.phase = "dim"
	var at: bool = _calm(g) and absf(g.iris.x - float(d.x)) <= float(d.w) * 0.5 and absf(g.iris.vx) < 0.1
	if not at:
		d.t = 0
		return
	d.t += 1
	if d.t == GATE_STAY / 3:
		g.events.append({"type": "gate_hush", "pos": Vector2(float(d.x), g.ground)})
	elif d.t == GATE_STAY * 2 / 3:
		g.events.append({"type": "gate_open", "pos": Vector2(float(d.x), g.ground)})
	elif d.t >= GATE_STAY:
		_leave(g, d, w)


## The last tree, in red: standing still, the spark rises out of the ground, and then goes ahead and takes her with it.
func _spark(g: Variant, d: Dictionary, w: String) -> void:
	if String(d.phase) == "idle":
		d.phase = "dim"
	var at: bool = _calm(g) and absf(g.iris.x - float(d.x)) <= float(d.w) * 0.5 and absf(g.iris.vx) < 0.1 \
			and absf(g.iris.y - g.ground) < 4.0
	if not at:
		d.t = 0
		return
	d.t += 1
	if d.t == SPARK_RISE:
		g.events.append({"type": "spark_rise", "pos": Vector2(float(d.x), g.ground - 14.0)})
	elif d.t >= SPARK_STAY:
		_leave(g, d, w)


func _shine(g: Variant, d: Dictionary, w: String) -> void:
	var steps: Array = d.steps
	if String(d.phase) == "idle":
		d.phase = "dim"
	if String(d.phase) == "dim":
		# the shaft opens where she is going to stand, as she comes near it
		if absf(g.iris.x - float(d.x)) <= SHINE_SEE and int(d.get("seen", 0)) == 0:
			d.seen = 1
			g.events.append({"type": "shine_open", "pos": Vector2(float(d.x), g.ground)})
		if in_shaft(g, d):
			d.t += 1
			if d.t >= SHINE:
				d.phase = "laying"
				d.t = 0
				g.events.append({"type": "shine_on", "pos": Vector2(float(d.x), g.ground)})
		else:
			d.t = maxi(0, int(d.t) - 2)
	elif String(d.phase) == "laying":
		d.t += 1
		if d.t % SHINE_GAP == 0 and int(d.shown) < steps.size():
			var s: Array = steps[int(d.shown)]
			_lay(g, d, s)
			g.events.append({"type": "shine_step", "pos": Vector2(float(s[0]) + float(s[2]) * 0.5, float(s[1])), "n": int(d.shown)})
		if int(d.shown) >= steps.size():
			d.phase = "open"
			d.t = 0
	elif String(d.phase) == "open":
		_door(g, d, w)


func _reveal(g: Variant, d: Dictionary, w: String) -> void:
	var stones: Array = d.stones
	var reach := float(d.get("reach", 70.0))
	if String(d.phase) == "idle":
		d.phase = "dim"
	if String(d.phase) == "dim":
		if int(d.shown) == 0 and absf(g.iris.x - float(stones[0][0])) <= REVEAL_SEE and int(d.get("seen", 0)) == 0:
			d.seen = 1
			g.events.append({"type": "reveal_hint", "pos": Vector2(float(stones[0][0]), float(stones[0][1]))})
		# the next stone shows itself when she has come near it, never before the one under it
		var n := int(d.shown)
		if n < stones.size():
			var s: Array = stones[n]
			var near := absf(g.iris.x - float(s[0])) <= reach
			var standing_ok: bool = n == 0 or g.iris.y <= float(stones[n - 1][1]) + 6.0
			if near and standing_ok:
				_lay(g, d, s)
				g.events.append({"type": "reveal_step", "pos": Vector2(float(s[0]) + float(s[2]) * 0.5, float(s[1])), "n": int(d.shown), "style": String(d.get("style", ""))})
				if int(d.shown) >= stones.size():
					d.phase = "open"
					d.t = 0
	elif String(d.phase) == "open":
		_door(g, d, w)


## The door at the top: standing in it for a moment takes her.
func _door(g: Variant, d: Dictionary, w: String) -> void:
	var door: Array = d.door
	var in_door: bool = _calm(g) and absf(g.iris.x - float(door[0])) <= DOOR_X and absf(g.iris.y - float(door[1])) <= DOOR_Y
	d.t = int(d.t) + 1 if in_door else 0
	if d.t >= DOOR_STAY:
		_leave(g, d, w)


func _leave(g: Variant, d: Dictionary, w: String) -> void:
	d.phase = "gone"
	g.visiting = g.owns(w)   # back to a world she has finished
	g.depart = w
	g.depart_from = String(d.id)
	g.done = true
	g.iris.vx = 0.0
	g.iris.enter("end")
	g.events.append({"type": "depart", "world": w, "from": String(d.id)})
