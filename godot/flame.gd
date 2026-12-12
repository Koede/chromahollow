extends RefCounted
## The Amber Hearth's flame: fire that travels along wicks. Rules only (no nodes, no drawing), so
## the bot and the tests can run it with the rest of sim.gd. Design: the orange world document,
## section 5. Every number is a first guess from there.
##
## A level's wicks are a small graph. A node is a wick end ("end"), a place wicks meet
## ("junction") or a brazier ("bowl", "stone", "beacon", "double_bowl", "double_stone"). An edge is
## a wick between two nodes, drawn through optional `via` points. A front (the bright head of a
## burning wick) runs along an edge at FRONT_SPEED, burns what it passes to ash, and at the end of
## the edge either goes on down every other wick at a junction, lights a brazier, or dies. It also
## dies at a cut and at ash. Positions along an edge are whole tenths of a px, so every step is an
## integer and a run is the same every time.
##
## Level file shape (all optional, an empty road has none):
##   "wicks": {"nodes": [{"id": "a", "x": 40, "y": 150, "kind": "end"}, ...],
##             "edges": [{"id": "e1", "a": "a", "b": "j", "via": [[x, y], ...]}, ...]}

const SCALE := 10                 # tenths of a px
const FRONT_SPEED := 15           # 1.5 px a frame: slower than her walk of 2.3, so a front can be outwalked
const FRONT_LENGTH := 240         # the bright head is 24 px long (it hurts what stands in it, slice 2)
const CUT_SPAN := 240             # the red slash takes 24 px out of a wick
const PRE_GLOW := 40              # frames before a front reaches a junction, a brazier or a gap that the point glows
const BOWL_FRAMES := 360          # a bowl brazier burns this long
const DOUBLE_WINDOW := 30         # the two fronts of a double brazier must arrive this close together
const RUNNER_SPEED := 32          # a wickrunner, a small flame that rides a wick, runs 3.2 px a frame: faster than her top 2.9
const RUNNER_LENGTH := 100        # and hurts what it touches within 10 px
const SOOT_SPAN := 320            # a soot patch is 32 px of a wick: the only place a foe's fire can light it
const LANTERN_CLEAR := 24.0       # no wick comes this near a lantern, in px

const KINDS := ["end", "junction", "bowl", "stone", "beacon", "double_bowl", "double_stone"]
const BRAZIERS := ["bowl", "stone", "beacon", "double_bowl", "double_stone"]


class WNode:
	var id := ""
	var pos := Vector2.ZERO
	var kind := "end"
	var edges: Array = []          # the Edges that end here
	var lit := false
	var timer := 0                 # frames a bowl has left to burn
	var arrivals := {}             # double braziers: edge id -> the frame its latest front arrived


class Front:
	var s := 0                     # where its head is along the edge, in tenths of a px
	var dir := 1                   # +1 toward b, -1 toward a
	var speed := 15                # tenths of a px a frame (FRONT_SPEED; a wickrunner's is RUNNER_SPEED)
	var length := 240              # how far behind the head it hurts (FRONT_LENGTH; a runner's is RUNNER_LENGTH)
	var runner := false

	func _init(at := 0, going := 1, is_runner := false) -> void:
		s = at
		dir = going
		runner = is_runner
		if is_runner:
			speed = 32
			length = 100


class Edge:
	var id := ""
	var a: WNode
	var b: WNode
	var pts: Array[Vector2] = []   # a to b, through the via points
	var len := 0                   # tenths of a px
	var gaps: Array = []           # cut spans [lo, hi], sorted and apart
	var ash: Array = []            # burned spans [lo, hi], sorted and merged
	var fronts: Array = []         # the Fronts burning along it
	var soot: Array = []           # soot patches: where along the wick (tenths) a foe's fire can light it
	var relay := false             # fed by the brazier at `a` for good: it lights the wick again until the brazier at `b` burns

	## Where along the edge (tenths) a place is, as a point in px.
	func pos_at(s: int) -> Vector2:
		var want := float(clampi(s, 0, len)) / float(SCALE)
		var walked := 0.0
		for i in pts.size() - 1:
			var seg := pts[i].distance_to(pts[i + 1])
			if want <= walked + seg or i == pts.size() - 2:
				return pts[i].lerp(pts[i + 1], 0.0 if seg == 0.0 else clampf((want - walked) / seg, 0.0, 1.0))
			walked += seg
		return pts[0]


var nodes := {}                    # id -> WNode
var edges := {}                    # id -> Edge
var events: Array = []             # what happened this frame: {type: "lit" | "out" | "cut" | "light", ...}
var clock := 0                     # frames run
var _data := {}


func _init(data: Dictionary = {}) -> void:
	_data = data
	_build()


func _build() -> void:
	nodes.clear()
	edges.clear()
	for d: Dictionary in _data.get("nodes", []):
		var n := WNode.new()
		n.id = String(d.id)
		n.pos = Vector2(float(d.x), float(d.y))
		n.kind = String(d.get("kind", "end"))
		assert(KINDS.has(n.kind), "unknown wick node kind: " + n.kind)
		nodes[n.id] = n
	for d: Dictionary in _data.get("edges", []):
		var e := Edge.new()
		e.id = String(d.id)
		e.a = nodes[String(d.a)]
		e.b = nodes[String(d.b)]
		e.pts.append(e.a.pos)
		for v: Array in d.get("via", []):
			e.pts.append(Vector2(float(v[0]), float(v[1])))
		e.pts.append(e.b.pos)
		var total := 0.0
		for i in e.pts.size() - 1:
			total += e.pts[i].distance_to(e.pts[i + 1])
		e.len = roundi(total * SCALE)
		for c: float in d.get("soot", []):
			e.soot.append(roundi(c * SCALE))
		e.relay = bool(d.get("relay", false))
		assert(not e.relay or (["stone", "double_stone", "beacon"].has(e.a.kind) and ["stone", "double_stone", "beacon"].has(e.b.kind)), "a relay wick runs from one latched brazier to another: " + e.id)
		e.a.edges.append(e)
		e.b.edges.append(e)
		edges[e.id] = e


## Back to how the level began, as a room does when she dies in it or leaves and comes back:
## wicks whole and unlit, bowls out. What was latched (a hearthstone, a main beacon) stays lit.
func reset() -> void:
	var latched := []
	for n: WNode in nodes.values():
		if n.lit and (n.kind == "stone" or n.kind == "beacon" or n.kind == "double_stone"):
			latched.append(n.id)
	_build()
	for id: String in latched:
		(nodes[id] as WNode).lit = true
	events = []


func is_empty() -> bool:
	return edges.is_empty()


# ---------------------------------------------------------------- one frame

func step() -> void:
	events = []
	clock += 1
	# every front that was burning at the start of the frame moves; one that a junction starts this
	# frame waits for the next, so the order edges are visited in never shows
	for n: WNode in nodes.values():
		if (n.kind == "bowl" or n.kind == "double_bowl") and n.lit:
			n.timer -= 1
			if n.timer <= 0:
				n.lit = false
				events.append({"type": "out", "node": n.id})
	# a hearthstone feeds its own wick for good (the main beacon's, in the Amber Hearth): a cut, or a room put back, only delays it
	for e: Edge in edges.values():
		if e.relay and e.a.lit and not e.b.lit and e.fronts.is_empty():
			e.ash.clear()
			e.gaps.clear()
			_start_from(e, e.a)
	var moving := []
	for e: Edge in edges.values():
		for f: Front in e.fronts:
			moving.append([e, f])
	for pair: Array in moving:
		if not _advance(pair[0], pair[1]):
			(pair[0] as Edge).fronts.erase(pair[1])


## Moves one front a step. Returns whether it is still burning.
func _advance(e: Edge, f: Front) -> bool:
	var s := f.s
	var dir := f.dir
	var limit := _limit(e, s, dir)
	var to := s + dir * f.speed
	var arrived := (dir > 0 and to >= limit) or (dir < 0 and to <= limit)
	if arrived:
		to = limit
	if not f.runner:
		_burn(e, mini(s, to), maxi(s, to))   # (a wickrunner rides the wick; it does not eat it)
	f.s = to
	if not arrived:
		return true
	if limit == (e.len if dir > 0 else 0):
		_arrive(e, e.b if dir > 0 else e.a, f.runner)
	return false  # a cut, ash or the end of the wick: this front is spent


## How far a front at `s` going `dir` can get along the edge: the nearest cut or ash, or the end.
func _limit(e: Edge, s: int, dir: int) -> int:
	var limit := e.len if dir > 0 else 0
	for iv: Array in e.gaps + e.ash:
		if dir > 0 and int(iv[0]) >= s:
			limit = mini(limit, int(iv[0]))
		elif dir < 0 and int(iv[1]) <= s:
			limit = maxi(limit, int(iv[1]))
	return limit


func _burn(e: Edge, lo: int, hi: int) -> void:
	if hi > lo:
		_add_span(e.ash, lo, hi)


## Adds [lo, hi] to a sorted list of spans, joining those it touches.
func _add_span(spans: Array, lo: int, hi: int) -> void:
	var out := []
	var placed := false
	for iv: Array in spans:
		if int(iv[1]) < lo:
			out.append(iv)
		elif int(iv[0]) > hi:
			if not placed:
				out.append([lo, hi])
				placed = true
			out.append(iv)
		else:
			lo = mini(lo, int(iv[0]))
			hi = maxi(hi, int(iv[1]))
	if not placed:
		out.append([lo, hi])
	spans.clear()
	spans.append_array(out)


## A front gets to the end of a wick, at `node`.
func _arrive(e: Edge, node: WNode, runner := false) -> void:
	match node.kind:
		"junction":
			for other: Edge in node.edges:
				if other != e:
					_start_from(other, node, runner)
		"bowl", "stone", "beacon":
			_light_brazier(node)
		"double_bowl", "double_stone":
			node.arrivals[e.id] = clock
			for k: String in node.arrivals:
				if k != e.id and clock - int(node.arrivals[k]) <= DOUBLE_WINDOW:
					_light_brazier(node)


func _light_brazier(n: WNode) -> void:
	var was := n.lit
	n.lit = true
	if n.kind == "bowl" or n.kind == "double_bowl":
		n.timer = BOWL_FRAMES
	if not was:
		events.append({"type": "lit", "node": n.id, "kind": n.kind})


## Starts a front on `e` at the end that meets `node`, going away from it, unless that end is
## already burned or cut.
func _start_from(e: Edge, node: WNode, runner := false) -> bool:
	var s := 0 if e.a == node else e.len
	return _start_at(e, s, 1 if e.a == node else -1, runner)


func _start_at(e: Edge, s: int, dir: int, runner := false) -> bool:
	if _blocked(e, s, dir):
		return false
	for f: Front in e.fronts:
		if f.s == s and f.dir == dir and f.runner == runner:
			return false
	e.fronts.append(Front.new(s, dir, runner))
	return true


## Whether there is nothing to burn from `s` going `dir`: ash or a cut right there.
func _blocked(e: Edge, s: int, dir: int) -> bool:
	for iv: Array in e.ash:
		if s > int(iv[0]) and s < int(iv[1]):
			return true
	return _limit(e, s, dir) == s


# ---------------------------------------------------------------- what she does to it

## The slash: takes CUT_SPAN out of the wick from `s` (tenths) on. A front in the span goes out,
## and no front crosses the gap afterwards.
func cut(edge_id: String, s: int) -> void:
	var e: Edge = edges[edge_id]
	var lo := clampi(s, 0, maxi(0, e.len - CUT_SPAN))
	var hi := mini(e.len, lo + CUT_SPAN)
	_add_span(e.gaps, lo, hi)
	e.fronts = e.fronts.filter(func(f: Front) -> bool: return f.s < lo or f.s > hi)
	events.append({"type": "cut", "edge": edge_id, "s": lo})


## Lights a free end of a wick (the shine, a taper, a foe's fire): the front runs from there.
func light_node(id: String) -> bool:
	var n: WNode = nodes[id]
	if n.kind != "end":
		return false
	var any := false
	for e: Edge in n.edges:
		any = _start_from(e, n) or any
	if any:
		events.append({"type": "light", "node": id})
	return any


## Whether a room's wicks and bowls are anything but as they began.
func room_dirty(edge_ids: Array, node_ids: Array) -> bool:
	for id: String in edge_ids:
		if touched(id):
			return true
	for id: String in node_ids:
		var n: WNode = nodes[id]
		if n.lit and (n.kind == "bowl" or n.kind == "double_bowl"):
			return true
	return false


## Whether a room has a latched brazier lit (a hearthstone or a beacon): it is solved and stays so.
func room_solved(node_ids: Array) -> bool:
	for id: String in node_ids:
		var n: WNode = nodes[id]
		if n.lit and (n.kind == "stone" or n.kind == "beacon" or n.kind == "double_stone"):
			return true
	return false


## A room put back as it began: its wicks whole and unlit, its bowls out. What is latched stays lit.
func reset_room(edge_ids: Array, node_ids: Array) -> void:
	for id: String in edge_ids:
		var e: Edge = edges[id]
		e.fronts.clear()
		e.ash.clear()
		e.gaps.clear()
	for id: String in node_ids:
		var n: WNode = nodes[id]
		if n.kind == "bowl" or n.kind == "double_bowl":
			n.lit = false
			n.timer = 0
			n.arrivals = {}


## Whether fire has been on this wick (burning now, burned or cut): a wick that was lit and is out has ash.
func touched(edge_id: String) -> bool:
	var e: Edge = edges[edge_id]
	return not (e.fronts.is_empty() and e.ash.is_empty() and e.gaps.is_empty())


## Whether this wick is burning or has burned (a cut alone does not count).
func burnt(edge_id: String) -> bool:
	var e: Edge = edges[edge_id]
	return not (e.fronts.is_empty() and e.ash.is_empty())


## Whether the part of this wick past its last cut (all of it if uncut) is burning or has burned: a stub that was lit.
func burnt_beyond_cut(edge_id: String) -> bool:
	var e: Edge = edges[edge_id]
	var from := 0
	if not e.gaps.is_empty():
		from = int((e.gaps.back() as Array)[1])
	for f: Front in e.fronts:
		if f.s >= from:
			return true
	for iv: Array in e.ash:
		if int(iv[1]) > from and int(iv[0]) >= from - 1:
			return true
	return false


## Whether fire has been on any wick that ends at this node.
func node_touched(id: String) -> bool:
	for e: Edge in nodes[id].edges:
		if touched(e.id):
			return true
	return false


## The place on a wick nearest `at`: {edge, s (tenths), dist (px), pos}, or {} with none.
func closest(at: Vector2) -> Dictionary:
	var best := {}
	var bd := INF
	for e: Edge in edges.values():
		var walked := 0.0
		for i in e.pts.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(at, e.pts[i], e.pts[i + 1])
			var d := q.distance_to(at)
			if d < bd:
				bd = d
				best = {"edge": e.id, "s": roundi((walked + e.pts[i].distance_to(q)) * SCALE), "dist": d, "pos": q}
			walked += e.pts[i].distance_to(e.pts[i + 1])
	return best


## The slash cuts the wick nearest `at` if it is within `reach` px: CUT_SPAN comes out around that place.
func cut_near(at: Vector2, reach: float) -> bool:
	var c := closest(at)
	if c.is_empty() or float(c.dist) > reach:
		return false
	cut(String(c.edge), int(c.s) - CUT_SPAN / 2)
	return true


## Every place a wick can be lit now, for a beam to be tested against: [{pos, key}].
func light_points() -> Array:
	var out := []
	for e: Edge in edges.values():
		for c: Dictionary in _ends(e):
			var q := e.pos_at(int(c.s))
			out.append({"pos": q, "key": "%s:%d:%d" % [e.id, int(c.s), int(c.dir)]})
	return out


## A wickrunner is let loose on a wick at `s` px going `dir` (+1 toward the edge's b).
func spawn_runner(edge_id: String, s: float, dir: int) -> bool:
	var e: Edge = edges[edge_id]
	return _start_at(e, roundi(s * SCALE), dir, true)


## A blow at `at` puts out every wickrunner within `rx` px across and `ry` px up or down. Returns how many.
func kill_runners(at: Vector2, rx: float, ry: float) -> int:
	var n := 0
	for e: Edge in edges.values():
		var keep := []
		for f: Front in e.fronts:
			var q := e.pos_at(f.s)
			if f.runner and absf(q.x - at.x) <= rx and absf(q.y - at.y) <= ry:
				n += 1
			else:
				keep.append(f)
		e.fronts = keep
	if n > 0:
		events.append({"type": "runner_down", "n": n})
	return n


## A foe's fire landed at `at`: if it is on a soot patch (within `reach` px of the middle of one),
## the wick lights there and burns both ways. Nothing else a foe does lights a wick.
func light_soot(at: Vector2, reach := 20.0) -> bool:
	var lit := false
	for e: Edge in edges.values():
		for c: int in e.soot:
			if e.pos_at(c).distance_to(at) > reach:
				continue
			var a := _start_at(e, c, -1)
			var b := _start_at(e, c, 1)
			lit = lit or a or b
	if lit:
		events.append({"type": "soot_lit", "x": at.x})
	return lit


## Lights the wick end nearest `at` within `reach` px: a free end, or either side of a cut (the
## part beyond a cut is a stub, and a stub can be lit again at its start). Returns whether it lit.
func light_near(at: Vector2, reach: float) -> bool:
	var best := reach + 0.001
	var pick := {}
	for e: Edge in edges.values():
		for c: Dictionary in _ends(e):
			var d: float = e.pos_at(int(c.s)).distance_to(at)
			if d < best:
				best = d
				pick = {"e": e, "s": c.s, "dir": c.dir, "node": c.get("node", "")}
	if pick.is_empty():
		return false
	var e2: Edge = pick.e
	if not _start_at(e2, int(pick.s), int(pick.dir)):
		return false
	events.append({"type": "light", "edge": e2.id, "s": int(pick.s)})
	return true


## The places a wick can be lit: a free end of the wick, and either side of each cut.
func _ends(e: Edge) -> Array:
	var out := []
	if e.a.kind == "end":
		out.append({"s": 0, "dir": 1, "node": e.a.id})
	if e.b.kind == "end":
		out.append({"s": e.len, "dir": -1, "node": e.b.id})
	for g: Array in e.gaps:
		out.append({"s": int(g[0]), "dir": -1})
		out.append({"s": int(g[1]), "dir": 1})
	return out.filter(func(c: Dictionary) -> bool:
		return not _blocked(e, int(c.s), int(c.dir)))


# ---------------------------------------------------------------- what can be read from it

func is_lit(id: String) -> bool:
	return (nodes[id] as WNode).lit


## Frames until a front at `s` going `dir` reaches whatever stops it: a junction, a brazier, a cut,
## or ash. The wick's length in px over 1.5 is the whole of it, so a 180 px wick takes 120.
func frames_to_stop(e: Edge, s: int, dir: int, speed := FRONT_SPEED) -> int:
	var d := absi(_limit(e, s, dir) - s)
	return ceili(float(d) / float(speed))


## Every point that glows to warn of a front: within PRE_GLOW frames of a junction, a brazier or a
## gap. [{pos, frames, edge}]
func glows() -> Array:
	var out := []
	for e: Edge in edges.values():
		for f: Front in e.fronts:
			var n := frames_to_stop(e, f.s, f.dir, f.speed)
			if n <= PRE_GLOW:
				out.append({"pos": e.pos_at(_limit(e, f.s, f.dir)), "frames": n, "edge": e.id})
	return out


## Every front's head, for drawing and for the hurt it does: [{pos, edge}]
func heads() -> Array:
	var out := []
	for e: Edge in edges.values():
		for f: Front in e.fronts:
			out.append({"pos": e.pos_at(f.s), "edge": e.id, "dir": f.dir, "runner": f.runner})
	return out


## Whether the 24 px head of any front covers the point `at` (within `slack` px): standing on a
## wick as it passes.
func hot(at: Vector2, slack := 4.0) -> bool:
	for e: Edge in edges.values():
		for f: Front in e.fronts:
			var s := f.s
			var back := s - f.dir * f.length
			for k in 7:
				var q := e.pos_at(roundi(lerpf(float(back), float(s), float(k) / 6.0)))
				if q.distance_to(at) <= slack:
					return true
	return false


## The nearest a wick comes to a point, in px (INF with none). The level rule is that this is at
## least LANTERN_CLEAR from every lantern.
func nearest_to(at: Vector2) -> float:
	var best := INF
	for e: Edge in edges.values():
		for i in e.pts.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(at, e.pts[i], e.pts[i + 1])
			best = minf(best, q.distance_to(at))
	return best


## The level rule: no wick comes within LANTERN_CLEAR of a lantern (x, and the ground it stands on).
func clear_of_lanterns(lanterns: Array, ground: float) -> bool:
	for lx: float in lanterns:
		if nearest_to(Vector2(lx, ground)) < LANTERN_CLEAR:
			return false
	return true
