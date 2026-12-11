extends RefCounted
## The light of the Golden Sanctum: lamps, mirrors, sockets, shutters and the beams between them.
## Rules only, like sim.gd: no nodes, no drawing, deterministic, counted in frames. The sim owns one
## of these in the yellow stage and calls step() once a frame; a test can build one from a level
## dictionary (or by hand) and trace a beam without a sim at all.
##
## Directions run 0 to 7 clockwise from east (0 east, 2 south, 4 west, 6 north), y pointing down.
## A mirror's `step` is 0 to 3: its line lies along direction `step`, so it is the same line as
## direction `step + 4`.

const _D := 0.7071067811865476   # a diagonal's share of each axis, so every direction has length 1
const DIRS := [Vector2(1, 0), Vector2(_D, _D), Vector2(0, 1), Vector2(-_D, _D),
		Vector2(-1, 0), Vector2(-_D, -_D), Vector2(0, -1), Vector2(_D, -_D)]
const BEAM_LEN := 960.0          # how far a beam runs, bounces included
const MAX_BOUNCES := 8           # a beam turns this many times at most; the next mirror ends it
const TURN_FRAMES := 12          # a cut turns a mirror over this many frames
const MIRROR_REACH := 28.0       # a swing turns a mirror whose pivot is this near its tip
const MIRROR_HALF := 12.0        # a mirror is about 24 px long
const SOCKET_HALF := 6.0         # a socket's glass is about 12 px across
const SOCKET_HOLD := {"spark": 360, "slow": 1200, "main": 0}   # frames a socket stays lit; a main lamp: for good
const EPS := 0.01


class Beam:
	var points: Array = []       # the polyline, for drawing and for hurting
	var hostile := false
	var owner_id := ""
	var hurts_foes := 0          # damage to a foe it touches: a turned beam
	var bounces := 0
	var end_kind := ""           # what stopped it: solid, shutter, socket, range, bounces or edge
	var end_id := ""             # ... the socket or shutter, when it was one
	var end_dir := 0             # ... and the way the beam was traveling then

	func last_dir() -> int:
		return end_dir


var solids: Array[Rect2] = []    # the sim's standing walls (the same array: it is rebuilt in place)
var ground := 150.0              # a beam stops at the floor
var width := 2560.0              # ... and at either edge of the world
var lamps: Array = []            # {id, x, y, dir, on, power}
var mirrors := {}                # id -> {id, x, y, step, start, turning, cool, pending, seized}
var sockets := {}                # id -> {id, x, y, face, kind, tier, lit, timer, done, hit_now}
var shutters: Array = []         # {id, x, y, w, h, socket}: shut while its socket is dark
var blockers: Array = []         # {id, rect, kind?}: what the sim says stops a beam this frame (a moth feeding on it; kind "crown": the Vigil Keeper's lens)
var beams: Array = []            # this frame's beams
var free_beams: Array = []       # ... and the puzzle beams as they would run with no moth in the way (what a moth feeds on)
var events: Array = []           # what happened since the sim last took them (it empties this each frame)
var owns := Callable()           # color id -> bool, from the sim: a socket with a `needs` burns only for a color she owns


## Read the level's light objects. Missing keys mean none of that object.
func load_level(lv: Dictionary) -> void:
	ground = float(lv.get("ground", 150.0))
	width = float(lv.get("width", 2560.0))
	lamps.clear()
	mirrors.clear()
	sockets.clear()
	shutters.clear()
	for d: Dictionary in lv.get("lamps", []):
		add_lamp(String(d.id), Vector2(d.x, d.y), int(d.dir), bool(d.get("on", false)), String(d.get("power", "")))
		if d.has("wake"):
			lamps[-1].wake = float(d.wake)         # the lamplighter's: it comes on as she passes this x
	for d: Dictionary in lv.get("mirrors", []):
		add_mirror(String(d.id), Vector2(d.x, d.y), int(d.step), String(d.get("seized", "")))
	for d: Dictionary in lv.get("sockets", []):
		add_socket(String(d.id), Vector2(d.x, d.y), int(d.face), String(d.get("kind", "spark")), int(d.get("tier", 0)))
		if d.has("needs"):
			sockets[String(d.id)].needs = String(d.needs)   # it burns only once she owns this color (green's blue lens)
		if d.has("half"):
			sockets[String(d.id)].half = float(d.half)      # a wide lens: a longer plate, so an aimed beam need not be exact
		if bool(d.get("lit", false)):
			sockets[String(d.id)].done = true       # one the tower has lit from the start (a lift that always runs)
			sockets[String(d.id)].lit = true
	for d: Dictionary in lv.get("shutters", []):
		shutters.append({"id": String(d.id), "x": float(d.x), "y": float(d.y), "w": float(d.w), "h": float(d.h),
			"socket": String(d.get("socket", ""))})


func add_lamp(id: String, at: Vector2, dir: int, on := false, power := "") -> void:
	lamps.append({"id": id, "x": at.x, "y": at.y, "dir": dir, "on": on, "power": power})


func add_mirror(id: String, at: Vector2, step: int, seized := "") -> void:
	mirrors[id] = {"id": id, "x": at.x, "y": at.y, "step": step, "start": step, "turning": 0, "cool": 0,
		"pending": step, "seized": seized}


func add_socket(id: String, at: Vector2, face: int, kind := "spark", tier := 0) -> void:
	sockets[id] = {"id": id, "x": at.x, "y": at.y, "face": face, "kind": kind, "tier": tier, "lit": false,
		"timer": 0, "done": false, "hit_now": false}


func add_shutter(id: String, rect: Rect2, socket: String) -> void:
	shutters.append({"id": id, "x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y,
		"socket": socket})


## The direction a beam takes off a mirror whose line lies along direction `step`.
static func reflect(d: int, step: int) -> int:
	return posmod(2 * step - d, 8)


func is_lit(socket_id: String) -> bool:
	return sockets.has(socket_id) and bool(sockets[socket_id].lit)


## A shutter is open while the socket that works it is lit.
func shutter_open(s: Dictionary) -> bool:
	return String(s.socket) != "" and is_lit(String(s.socket))


# ---------------------------------------------------------------- the trace

## One function traces every beam, puzzle or hostile; they differ only in who owns them and in what
## a hit does, which the caller decides. Puzzle beams pass through Iris and foes without effect.
func trace(origin: Vector2, dir: int, hostile: bool, owner_id: String) -> Beam:
	var b := Beam.new()
	b.hostile = hostile
	b.owner_id = owner_id
	var pos := origin
	var d := dir
	var left := BEAM_LEN
	var from_mirror := ""        # the mirror it has just left, which it cannot meet again at once
	b.points.append(pos)
	while true:
		var hit := _first_hit(pos, d, left, from_mirror)
		pos += DIRS[d] * float(hit.dist)
		left -= float(hit.dist)
		b.points.append(pos)
		if hit.kind == "mirror":
			if b.bounces >= MAX_BOUNCES:
				b.end_kind = "bounces"
				break
			b.bounces += 1
			from_mirror = String(hit.id)
			d = reflect(d, int(mirrors[hit.id].step))
			continue
		b.end_kind = String(hit.kind)
		b.end_id = String(hit.get("id", ""))
		b.end_dir = d
		break
	if b.end_kind == "bounces":
		b.end_dir = d
	return b


## The first thing a ray meets: {kind, dist, id}. kind is solid, shutter, moth, mirror, socket, edge or
## range (nothing, within what the beam has left). Done by intersecting, not marching, so a beam
## costs a handful of tests however long it is.
func _first_hit(pos: Vector2, d: int, left: float, skip_mirror := "") -> Dictionary:
	var v: Vector2 = DIRS[d]
	var best := {"kind": "range", "dist": left, "id": ""}
	for r: Rect2 in solids:
		_try_rect(best, pos, v, r, "solid", "")
	for s: Dictionary in shutters:
		if not shutter_open(s):
			_try_rect(best, pos, v, Rect2(s.x, s.y, s.w, s.h), "shutter", String(s.id))
	for bl: Dictionary in blockers:
		_try_rect(best, pos, v, bl.rect, String(bl.get("kind", "moth")), String(bl.id))
	# the floor and the two edges of the world
	if v.y > EPS and pos.y < ground:
		_try_t(best, (ground - pos.y) / v.y, "solid", "")
	if v.x > EPS:
		_try_t(best, (width - pos.x) / v.x, "edge", "")
	elif v.x < -EPS:
		_try_t(best, (0.0 - pos.x) / v.x, "edge", "")
	for id: String in mirrors:
		var m: Dictionary = mirrors[id]
		if id == skip_mirror or d % 4 == int(m.step):
			continue      # a beam running along a mirror's line passes through it
		var line: Vector2 = DIRS[int(m.step)] * MIRROR_HALF
		var c := Vector2(m.x, m.y)
		_try_segment(best, pos, v, c - line, c + line, "mirror", id)
	for id: String in sockets:
		var sk: Dictionary = sockets[id]
		var face: Vector2 = DIRS[int(sk.face)]
		var plate := Vector2(-face.y, face.x) * float(sk.get("half", SOCKET_HALF))
		var c := Vector2(sk.x, sk.y)
		_try_segment(best, pos, v, c - plate, c + plate, "socket", id)
	return best


func _try_t(best: Dictionary, t: float, kind: String, id: String) -> void:
	if t > EPS and t < float(best.dist):
		best.kind = kind
		best.dist = t
		best.id = id


func _try_rect(best: Dictionary, pos: Vector2, v: Vector2, r: Rect2, kind: String, id: String) -> void:
	if r.grow(-EPS).has_point(pos):
		return            # a beam that starts inside a wall (a lamp set into it) ignores that wall
	var t0 := -INF
	var t1 := INF
	for axis in 2:
		var o: float = pos[axis]
		var dv: float = v[axis]
		var lo: float = r.position[axis]
		var hi: float = r.position[axis] + r.size[axis]
		if absf(dv) < 1e-6:
			if o < lo or o > hi:
				return
		else:
			var a := (lo - o) / dv
			var c := (hi - o) / dv
			t0 = maxf(t0, minf(a, c))
			t1 = minf(t1, maxf(a, c))
	if t0 <= t1:
		_try_t(best, t0, kind, id)


func _try_segment(best: Dictionary, pos: Vector2, v: Vector2, a: Vector2, b: Vector2, kind: String, id: String) -> void:
	var e := b - a
	var denom := v.cross(e)
	if absf(denom) < 1e-6:
		return            # running along it
	var ap := a - pos
	var t := ap.cross(e) / denom
	var u := ap.cross(v) / denom
	if u >= 0.0 and u <= 1.0:
		_try_t(best, t, kind, id)


## Where the segment a to b first enters the rectangle, as a share of its length from a (0 to 1), or
## -1 if it never does. A segment that starts inside it enters at 0.
static func segment_enters(a: Vector2, b: Vector2, r: Rect2) -> float:
	var v := b - a
	var t0 := 0.0
	var t1 := 1.0
	for axis in 2:
		var o: float = a[axis]
		var dv: float = v[axis]
		var lo: float = r.position[axis]
		var hi: float = r.position[axis] + r.size[axis]
		if absf(dv) < 1e-9:
			if o < lo or o > hi:
				return -1.0
		else:
			var u := (lo - o) / dv
			var w := (hi - o) / dv
			t0 = maxf(t0, minf(u, w))
			t1 = minf(t1, maxf(u, w))
	return t0 if t0 <= t1 else -1.0


# ---------------------------------------------------------------- the frame

## Once a frame, after Iris and the foes have moved. `extra` is any beams that are not lamps':
## {origin: Vector2, dir: int, hostile: bool, owner: String}. Lamps, shutters and machines read last
## frame's sockets, which costs a frame of delay and means no loop can ever fail to settle.
func step(extra: Array = []) -> void:
	_finish_mirror_turns()
	beams.clear()
	for l: Dictionary in lamps:
		if bool(l.on) or (String(l.power) != "" and is_lit(String(l.power))):
			beams.append(trace(Vector2(l.x, l.y), int(l.dir), false, String(l.id)))
	for x: Dictionary in extra:
		var b := trace(x.origin, int(x.dir), bool(x.get("hostile", false)), String(x.get("owner", "")))
		b.hurts_foes = int(x.get("hurts_foes", 0))
		beams.append(b)
	free_beams = beams
	if not blockers.is_empty():
		# the beams again with nothing sitting on them: a moth stays on the beam it eats, wherever it has stopped it
		free_beams = []
		var saved := blockers
		blockers = []
		for l: Dictionary in lamps:
			if bool(l.on) or (String(l.power) != "" and is_lit(String(l.power))):
				free_beams.append(trace(Vector2(l.x, l.y), int(l.dir), false, String(l.id)))
		for x: Dictionary in extra:
			if not bool(x.get("hostile", false)):
				free_beams.append(trace(x.origin, int(x.dir), false, String(x.get("owner", ""))))
		blockers = saved
	for s: Dictionary in sockets.values():
		s.hit_now = false
	for b: Beam in beams:
		_apply_beam(b)
	for s: Dictionary in sockets.values():
		var was := bool(s.lit)
		if s.hit_now:
			s.timer = int(SOCKET_HOLD[s.kind])
			if s.kind == "main":
				s.done = true
			s.lit = true
		else:
			# lit for exactly `hold` frames after the beam leaves
			s.lit = bool(s.done) or int(s.timer) > 0
			if int(s.timer) > 0:
				s.timer -= 1
		if s.lit and not was:
			events.append({"type": "socket_lit", "id": s.id})
		elif was and not s.lit:
			events.append({"type": "socket_fade", "id": s.id})


## A beam lights the socket it ends on, if it arrives traveling against the socket's face (within one
## step of it). A hostile beam is a beam: bent into a socket by a mirror, it lights it like any other.
func _apply_beam(b: Beam) -> void:
	if b.end_kind != "socket":
		return
	var s: Dictionary = sockets[b.end_id]
	if s.has("needs") and not (owns.is_valid() and bool(owns.call(String(s.needs)))):
		return        # a lens that belongs to another color's world: the beam ends on it and it stays dark
	var diff := absi(posmod(b.end_dir - (int(s.face) + 4) + 4, 8) - 4)
	if diff <= 1:
		s.hit_now = true


# ---------------------------------------------------------------- turning a mirror

## A swing whose tip is at `center` turns the nearest mirror within reach by `steps`
## angles of 45 degrees (1 for a sword cut, 2 for an axe swing). One swing turns at most one
## mirror. A mirror already turning, or still deaf to cuts, or seized with rust, is skipped.
func cut_turns_mirror(center: Vector2, steps: int) -> bool:
	var best := ""
	var nearest := MIRROR_REACH
	for id: String in mirrors:
		var m: Dictionary = mirrors[id]
		if int(m.turning) > 0 or int(m.cool) > 0:
			continue
		if String(m.seized) != "" and not is_lit(String(m.seized)):
			continue
		var d := center.distance_to(Vector2(m.x, m.y))
		if d <= nearest:
			best = id
			nearest = d
	if best == "":
		return false
	var m: Dictionary = mirrors[best]
	m.turning = TURN_FRAMES
	m.cool = TURN_FRAMES * 2
	m.pending = posmod(int(m.step) + steps, 4)
	events.append({"type": "mirror_turn", "id": best, "to": m.pending})
	return true


## The beam jumps to the new angle on the frame the turn ends.
func _finish_mirror_turns() -> void:
	for m: Dictionary in mirrors.values():
		if int(m.cool) > 0:
			m.cool -= 1
		if int(m.turning) > 0:
			m.turning -= 1
			if int(m.turning) == 0:
				m.step = m.pending


## A lantern lit after a death: the small sockets go dark and the mirrors go back to where they
## began. A main lamp never goes back.
func reset_small() -> void:
	for s: Dictionary in sockets.values():
		if s.kind != "main":
			s.timer = 0
			s.lit = false
			s.hit_now = false
	for m: Dictionary in mirrors.values():
		m.step = m.start
		m.pending = m.start
		m.turning = 0
		m.cool = 0
