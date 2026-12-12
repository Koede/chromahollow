extends RefCounted
## The Violet Hospice's veins: red blood and blue water that run through its walls. Rules only, like
## sim.gd and machines.gd. The sim owns one of these in the Hospice and calls step() once a frame.
##
## A vein is a path of points. A flow runs along it at FLOW_SPEED px a frame from its source until
## something stops it. Level keys (every id is a string; see the purple design doc, section 11):
##
##   veins     {id, color: red|blue, points: [[x, y], ...], end?: {kind: gate|basin|vessel|drain, id}}
##   sluices   {id, vein, x, y}              a closed seam in a red vein; the red slash opens it
##   valves    {id, vein, x, y, branch_a, branch_b, start?: "a"|"b"}   a red fork at the END of `vein`;
##                                           each slash flips it
##   forks     {id, vein, branch_a, branch_b, default}   a blue split at the END of `vein`: it takes the
##                                           branch whose throat is not plugged, else `default`
##   channels  {id, vein, x0, x1, y, depth}  a stretch of blue vein with a surface the ice lies on
##   throats   {id, channel, x, y, drain}    a one-slab gap: a slab there plugs the flow (a dam)
##   gates     {id, vein?, basin?, when?, solid?}   a door that opens when a flow reaches the end of `vein`, or
##                                           when `basin` hardens, or when every condition of `when` holds
##                                           (a comma list, as `solved_when`), and stays open; `solid` is the index in
##                                           `solids` it removes
##   basins    {id, x, y, red_vein, blue_vein, stir?, platform?, vessel?, second_slab?}
##                                           where a red and a blue vein end (each with end.kind "basin").
##                                           Both flows present for `stir` frames (30; a cistern 300) in a
##                                           row harden it for good: `platform` [[x, y, w], ...] are the
##                                           dusk-glass ledges it leaves; `vessel` is a vessel it fills as
##                                           it sets (a gate names its `basin`). `second_slab` says the
##                                           room makes a second slab possible (the design lint wants it
##                                           for a stir the one slab cannot cover)
##   vessels   {id, color, need?, x?, y?, mirror?}    a bowl a vein ending in it (end.kind "vessel") fills while a
##                                           flow stands there, and a basin that feeds it fills it at once.
##                                           A full vessel stays full, and a room resetting does not empty it.
##                                           A `mirror` vessel is fed by nothing: it shows another vessel's fill
##
## A vein that is not named as some valve's or fork's branch is a source: it starts running at once.
## A room she leaves unsolved resets (its sluices shut, its valves back, its gates closed, its flows
## empty); a solved room stays as she left it.
##
## A room's `solved_when` is a list (joined by commas) of: "always", "never", "gate:<id>", "basin:<id>",
## "vessel:<id>", "sluice:<id>", "seam:<id>", "valve:<id>=a|b", "plug:<throat id>", "glass:<id>". The same words are the `until` of a bot plan step.

const FLOW_SPEED := 2.0          # px a frame, slower than her 2.3 run
const VALVE_WAIT := 20           # frames before a valve can be flipped again
const SLUICE_REACH_BEHIND := 12.0  # a slash lands this far behind her as well, as it does on a sealed way
const SLUICE_REACH_UP := 56.0    # how far above or below her the seam may be and still be cut
const STIR := 30                 # frames a red and a blue flow stand together before a basin hardens
const CISTERN_STIR := 300        # ... in the Dispensary's cistern
const VESSEL_NEED := 60          # frames of a flow standing at a vessel to fill it
const SLACK_MIN := 60            # the design lint: frames of a slab to spare after the flow's travel and the stir
const MAX_SLABS := 4             # slabs standing at once; a new one past this melts the oldest
const MAX_ROUTE := 16            # veins in one route: a guard against a level that loops

var sim = null                   # the Sim that owns this (untyped: sim.gd preloads this file)
var veins := {}                  # id -> {id, color, pts, cum (px at the end of each segment), len, end, junction}
var sluices: Array = []
var valves: Array = []
var forks: Array = []
var channels: Array = []
var throats: Array = []
var gates: Array = []
var slabs: Array = []            # {kind "vslab", x, y, t, throat}: every slab of ice standing (sim.ice is the newest)
var basins: Array = []           # {id, x, y, red, blue, vessel, stir, platform, second_slab, count, hard, rects}
var vessels: Array = []          # {id, color, need, x, y, fill, full}
var flows := {}                  # source vein id -> {front: px along its route, route: [vein ids], len: px, blocked: bool}
var present_at := {}             # "<vein id>" -> true while a flow stands at that vein's end
var _branch_of := {}             # vein id -> true when a valve or fork feeds it
var _room := ""                  # the room she was in last frame


func _init(owner_sim) -> void:
	sim = owner_sim


## Read the level's keys. Call after the sim has its walls (blocks) and its rooms.
func load_level(lv: Dictionary) -> void:
	for d: Dictionary in lv.get("veins", []):
		var pts: Array = []
		var cum: Array = []
		var total := 0.0
		for p: Array in d.points:
			var v := Vector2(float(p[0]), float(p[1]))
			if not pts.is_empty():
				total += (v - (pts[-1] as Vector2)).length()
			pts.append(v)
			cum.append(total)
		var end: Dictionary = d.get("end", {})
		veins[String(d.id)] = {"id": String(d.id), "color": String(d.color), "pts": pts, "cum": cum, "len": total,
			"end": {"kind": String(end.get("kind", "drain")), "id": String(end.get("id", ""))}, "junction": ""}
	for d: Dictionary in lv.get("sluices", []):
		sluices.append({"id": String(d.id), "vein": String(d.vein), "x": float(d.x), "y": float(d.y), "open": false,
			"d": _along(String(d.vein), float(d.x), float(d.y))})
	for d: Dictionary in lv.get("valves", []):
		var v := {"id": String(d.id), "vein": String(d.vein), "x": float(d.x), "y": float(d.y),
			"a": String(d.branch_a), "b": String(d.branch_b), "start": String(d.get("start", "a")), "branch": "",
			"wait": 0, "swing": -1}
		v.branch = v.start
		valves.append(v)
		veins[v.vein].junction = "valve:" + v.id
		_branch_of[v.a] = true
		_branch_of[v.b] = true
	for d: Dictionary in lv.get("forks", []):
		var f := {"id": String(d.id), "vein": String(d.vein), "a": String(d.branch_a), "b": String(d.branch_b),
			"default": String(d.default)}
		forks.append(f)
		veins[f.vein].junction = "fork:" + f.id
		_branch_of[f.a] = true
		_branch_of[f.b] = true
	for d: Dictionary in lv.get("channels", []):
		channels.append({"id": String(d.id), "vein": String(d.vein), "x0": float(d.x0), "x1": float(d.x1),
			"y": float(d.y), "depth": float(d.get("depth", 12.0))})
	for d: Dictionary in lv.get("throats", []):
		var ch := _channel(String(d.channel))
		throats.append({"id": String(d.id), "channel": String(d.channel), "x": float(d.x), "y": float(d.y),
			"drain": String(d.get("drain", "")), "vein": String(ch.vein), "plugged": false,
			"d": _along(String(ch.vein), float(d.x), float(d.y))})
	for d: Dictionary in lv.get("gates", []):
		gates.append({"id": String(d.id), "vein": String(d.get("vein", "")), "basin": String(d.get("basin", "")),
			"solid": int(d.get("solid", -1)), "open": false, "when": String(d.get("when", ""))})
	for d: Dictionary in lv.get("basins", []):
		basins.append({"id": String(d.id), "x": float(d.x), "y": float(d.y), "red": String(d.red_vein),
			"blue": String(d.blue_vein), "vessel": String(d.get("vessel", "")), "stir": int(d.get("stir", STIR)),
			"platform": d.get("platform", []), "second_slab": bool(d.get("second_slab", false)), "count": 0,
			"hard": false, "rects": []})
	for d: Dictionary in lv.get("vessels", []):
		vessels.append({"id": String(d.id), "color": String(d.color), "need": int(d.get("need", VESSEL_NEED)),
			"x": float(d.get("x", 0.0)), "y": float(d.get("y", 0.0)), "fill": 0, "full": false,
			"mirror": String(d.get("mirror", ""))})
	for id: String in veins:
		if not _branch_of.has(id):
			flows[id] = {"front": 0.0, "route": [], "len": 0.0, "blocked": false}


# ---------------------------------------------------------------- geometry

## How far along a vein, in px from its start, the point nearest (x, y) lies.
func _along(vein_id: String, x: float, y: float) -> float:
	var v: Dictionary = veins[vein_id]
	var pts: Array = v.pts
	var best := INF
	var at := 0.0
	var q := Vector2(x, y)
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var seg := b - a
		var t := 0.0 if seg.length_squared() == 0.0 else clampf((q - a).dot(seg) / seg.length_squared(), 0.0, 1.0)
		var d := (a + seg * t).distance_to(q)
		if d < best:
			best = d
			at = float(v.cum[i - 1]) + t * seg.length()
	return at


func _channel(id: String) -> Dictionary:
	for c: Dictionary in channels:
		if c.id == id:
			return c
	return {}


func _gate_of(vein_id: String) -> Dictionary:
	for g: Dictionary in gates:
		if g.vein == vein_id:
			return g
	return {}


## The gate a basin feeds, or {}.
func _gate_of_basin(basin_id: String) -> Dictionary:
	for g: Dictionary in gates:
		if g.basin == basin_id:
			return g
	return {}


func throat_by_id(id: String) -> Dictionary:
	for t: Dictionary in throats:
		if t.id == id:
			return t
	return {}


func sluice_by_id(id: String) -> Dictionary:
	for s: Dictionary in sluices:
		if s.id == id:
			return s
	return {}


func valve_by_id(id: String) -> Dictionary:
	for v: Dictionary in valves:
		if v.id == id:
			return v
	return {}


func gate_by_id(id: String) -> Dictionary:
	for g: Dictionary in gates:
		if g.id == id:
			return g
	return {}


func basin_by_id(id: String) -> Dictionary:
	for b: Dictionary in basins:
		if b.id == id:
			return b
	return {}


func vessel_by_id(id: String) -> Dictionary:
	for v: Dictionary in vessels:
		if v.id == id:
			return v
	return {}


## Where a gate stands, for the room it belongs to: the end of its vein, or its basin.
func _gate_x(g: Dictionary) -> float:
	if String(g.vein) != "":
		return (veins[g.vein].pts[-1] as Vector2).x
	if String(g.basin) != "":
		return float(basin_by_id(String(g.basin)).get("x", 0.0))
	if int(g.solid) >= 0:
		return sim.blocks[int(g.solid)].rect.position.x
	return 0.0


## The point `d` px along a vein: for drawing the flow's front.
func point_at(vein_id: String, d: float) -> Vector2:
	var v: Dictionary = veins[vein_id]
	var pts: Array = v.pts
	d = clampf(d, 0.0, float(v.len))
	for i in range(1, pts.size()):
		if d <= float(v.cum[i]) + 0.0001:
			var seg: float = float(v.cum[i]) - float(v.cum[i - 1])
			var t := 0.0 if seg == 0.0 else (d - float(v.cum[i - 1])) / seg
			return (pts[i - 1] as Vector2).lerp(pts[i], t)
	return pts[-1]


# ---------------------------------------------------------------- the flow

## Where a junction at the end of a vein sends the flow: a branch vein id, or "" if the vein just ends.
func _branch(v: Dictionary) -> String:
	var j := String(v.junction)
	if j == "":
		return ""
	if j.begins_with("valve:"):
		var valve := valve_by_id(j.substr(6))
		return valve.a if valve.branch == "a" else valve.b
	var fork: Dictionary = {}
	for f: Dictionary in forks:
		if f.id == j.substr(5):
			fork = f
	var a_plugged := _branch_plugged(fork.a)
	var b_plugged := _branch_plugged(fork.b)
	if a_plugged and not b_plugged:
		return fork.b
	if b_plugged and not a_plugged:
		return fork.a
	return fork.default


## Whether a slab plugs a throat that stands on this branch, or on the veins after it.
func _branch_plugged(vein_id: String) -> bool:
	for t: Dictionary in throats:
		if t.plugged and (t.vein == vein_id or t.drain == vein_id):
			return true
	return false


## The route a flow from a source takes right now: the veins in order, how long it is up to the
## first thing that stops it, and whether something does.
func _route(source: String) -> Dictionary:
	var ids: Array = []
	var offset := 0.0
	var id := source
	while id != "" and ids.size() < MAX_ROUTE:
		var v: Dictionary = veins[id]
		ids.append(id)
		var stop := INF
		for s: Dictionary in sluices:
			if s.vein == id and not s.open:
				stop = minf(stop, float(s.d))
		for t: Dictionary in throats:
			if t.vein == id and t.plugged:
				stop = minf(stop, float(t.d))
		if stop < INF:
			return {"ids": ids, "len": offset + stop, "blocked": true}
		offset += float(v.len)
		id = _branch(v)
	return {"ids": ids, "len": offset, "blocked": false}


func _route_end(ids: Array) -> float:
	var total := 0.0
	for id: String in ids:
		total += float(veins[id].len)
	return total


## How far along the shared start of two routes goes, in px: up to the end of the last vein they have
## in common.
func _common(a: Array, b: Array) -> float:
	var total := 0.0
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			break
		total += float(veins[a[i]].len)
	return total


func step() -> void:
	var p = sim.iris
	_slab_ages()
	_throats()
	_leave_room()
	var now := {}
	for src: String in flows:
		var fl: Dictionary = flows[src]
		var r := _route(src)
		# where the new route leaves the old one, the flow beyond is gone and runs again down the new
		var keep := _common(fl.route, r.ids)
		if fl.route != r.ids:
			fl.front = minf(float(fl.front), keep)
		fl.route = r.ids
		fl.len = r.len
		fl.blocked = r.blocked
		fl.front = minf(float(fl.front) + FLOW_SPEED, float(fl.len))
		# every vein of the route that the front has passed the end of has a flow standing at its end
		var at := 0.0
		for id: String in r.ids:
			at += float(veins[id].len)
			if float(fl.front) >= at - 0.0001 and not (r.blocked and at > float(fl.len) + 0.0001):
				now[id] = true
	for id: String in now:
		if not present_at.has(id):
			sim.events.append({"type": "flow", "vein": id, "color": veins[id].color, "end": veins[id].end.kind,
				"pos": veins[id].pts[-1]})
	present_at = now
	for g: Dictionary in gates:
		if not g.open and String(g.vein) != "" and present_at.has(g.vein):
			_open_gate(g)
	for g: Dictionary in gates:
		if not g.open and String(g.when) != "" and all_cond(String(g.when)):
			_open_gate(g)
	_vessels()
	_basins()
	_rooms_solved()


## A vessel fills while a flow stands at the end of a vein that runs into it, and stays full.
func _vessels() -> void:
	for v: Dictionary in vessels:
		if String(v.get("mirror", "")) != "":
			# a bowl in another room that only shows another's level (the Rotunda's, for the Fever Ward's)
			var src := vessel_by_id(String(v.mirror))
			v.fill = int(float(src.fill) * float(v.need) / maxf(1.0, float(src.need)))
			if bool(src.full) and not v.full:
				_fill(v)
			continue
		if v.full:
			continue
		var fed := false
		for id: String in present_at:
			var e: Dictionary = veins[id].end
			if e.kind == "vessel" and e.id == v.id:
				fed = true
		if fed:
			v.fill = int(v.fill) + 1
			if int(v.fill) >= int(v.need):
				_fill(v)


func _fill(v: Dictionary) -> void:
	v.fill = int(v.need)
	v.full = true
	sim.events.append({"type": "vessel_full", "id": v.id, "color": v.color, "pos": Vector2(v.x, v.y)})


## A basin stirs while the red and the blue both stand at its mouth, and hardens when it has stirred long
## enough. If either goes it begins again.
func _basins() -> void:
	for b: Dictionary in basins:
		if b.hard:
			continue
		if present_at.has(b.red) and present_at.has(b.blue):
			if int(b.count) == 0:
				sim.events.append({"type": "stir", "id": b.id, "pos": Vector2(b.x, b.y)})
			b.count = int(b.count) + 1
			if int(b.count) >= int(b.stir):
				_harden(b)
		else:
			b.count = 0


## The mix sets: dusk-glass ledges stand (for as long as the room is left as it is), and what the basin
## feeds is fed.
func _harden(b: Dictionary) -> void:
	b.hard = true
	for r: Array in b.platform:
		var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), 4.0)
		b.rects.append(rect)
		sim.base_platforms.append(rect)
	sim._set_platforms()
	sim.events.append({"type": "mix", "id": b.id, "pos": Vector2(b.x, b.y)})
	var g := _gate_of_basin(String(b.id))
	if not g.is_empty() and not g.open:
		_open_gate(g)
	var v := vessel_by_id(String(b.vessel))
	if not v.is_empty() and not v.full:
		_fill(v)


func _open_gate(g: Dictionary) -> void:
	g.open = true
	if int(g.solid) >= 0:
		sim.blocks[int(g.solid)].open = true
		sim._stand_blocks()
	var at := Vector2(_gate_x(g), sim.ground - 20.0)
	if String(g.vein) != "":
		at = veins[g.vein].pts[-1]
	sim.events.append({"type": "gate_open", "id": g.id, "pos": at})


## Is a flow standing at the end of this vein.
func present(vein_id: String) -> bool:
	return present_at.has(vein_id)


# ---------------------------------------------------------------- what she does

## The red slash is landing (called each active frame of it): it opens a sluice and flips a valve,
## from SEAL_REACH ahead, and a valve once a swing and not again for VALVE_WAIT frames.
func slash(swing: int) -> void:
	var p = sim.iris
	for s: Dictionary in sluices:
		if not s.open and _in_reach(float(s.x), float(s.y)):
			s.open = true
			sim.events.append({"type": "sluice_open", "id": s.id, "pos": Vector2(s.x, s.y)})
	for v: Dictionary in valves:
		if _in_reach(float(v.x), float(v.y)) and int(v.swing) != swing:
			v.swing = swing
			if int(v.wait) == 0:
				v.branch = "b" if v.branch == "a" else "a"
				v.wait = VALVE_WAIT
				sim.events.append({"type": "valve", "id": v.id, "branch": v.branch, "pos": Vector2(v.x, v.y)})


func _in_reach(x: float, y: float) -> bool:
	var p = sim.iris
	var ahead: float = (x - p.x) * p.facing
	return ahead > -SLUICE_REACH_BEHIND and ahead < sim.SEAL_REACH and absf(y - p.y) <= SLUICE_REACH_UP


## A blue cut near a channel's surface lays a slab on it. Over a throat it plugs the flow (a dam); across
## the rest it is a stepping stone. The Hospice may have several slabs at once (one to a spot: a second cut at
## a spot that already holds one only restarts its 240 frames, which is how she holds a dam longer), up to
## MAX_SLABS; a new one past that melts the oldest. Returns whether it made ice.
func freeze(x: float, y: float) -> bool:
	for ch: Dictionary in channels:
		if x < float(ch.x0) - 8.0 or x > float(ch.x1) + 8.0 or y > float(ch.y) + 4.0 \
				or float(ch.y) - y > float(sim.ICE.reach_y):
			continue
		var half: float = float(sim.ICE.w) * 0.5
		var cx := clampf(x, float(ch.x0) + half, float(ch.x1) - half)
		var snap: Dictionary = {}
		var best: float = float(sim.ICE.w) + 0.5
		for t: Dictionary in throats:
			if t.channel == ch.id and absf(float(t.x) - cx) < best:
				best = absf(float(t.x) - cx)
				snap = t
		if not snap.is_empty():
			cx = float(snap.x)
		sim.ice_cool = int(sim.ICE.cooldown)
		for s: Dictionary in slabs:
			if absf(float(s.x) - cx) < half and absf(float(s.y) - float(ch.y)) < 1.0:
				s.t = 0
				sim.events.append({"type": "ice", "pos": Vector2(cx, float(ch.y))})
				_sync_ice()
				return true
		while slabs.size() >= MAX_SLABS:
			melt(slabs[0])
		slabs.append({"kind": "vslab", "x": cx, "y": float(ch.y), "t": 0, "throat": String(snap.get("id", ""))})
		sim.events.append({"type": "ice", "pos": Vector2(cx, float(ch.y))})
		_sync_ice()
		sim._set_platforms()
		_throats()
		return true
	return false


## A slab goes: its platform, and the dam it made.
func melt(s: Dictionary) -> void:
	if not slabs.has(s):
		return
	sim.events.append({"type": "ice_melt", "pos": Vector2(s.x, s.y), "kind": "vslab"})
	slabs.erase(s)
	_sync_ice()
	sim._set_platforms()
	_throats()


func melt_all() -> void:
	for s: Dictionary in slabs.duplicate():
		melt(s)


## `sim.ice` is the newest slab (or {}), so what reads the one slab of blue's world still reads one here.
func _sync_ice() -> void:
	sim.ice = slabs[-1] if not slabs.is_empty() else {}


## The slabs age and crack and thaw, as a slab of blue's does.
func _slab_ages() -> void:
	if sim.ice_cool > 0:
		sim.ice_cool -= 1
	for s: Dictionary in slabs.duplicate():
		s.t += 1
		if s.t == int(sim.ICE.life) - int(sim.ICE.crack):
			sim.events.append({"type": "ice_crack", "pos": Vector2(s.x, s.y)})
		if s.t >= int(sim.ICE.life):
			melt(s)


## Which throat the slab plugs, if any: a dam and a thaw are the changes.
func _throats() -> void:
	for t: Dictionary in throats:
		var plugged := false
		for s: Dictionary in slabs:
			plugged = plugged or String(s.throat) == String(t.id)
		if plugged and not t.plugged:
			sim.events.append({"type": "dam", "id": t.id, "pos": Vector2(t.x, t.y)})
		elif t.plugged and not plugged:
			sim.events.append({"type": "thaw", "id": t.id, "pos": Vector2(t.x, t.y)})
		t.plugged = plugged
	for v: Dictionary in valves:
		if int(v.wait) > 0:
			v.wait -= 1


# ---------------------------------------------------------------- rooms

func _room_of(x: float) -> Dictionary:
	return sim.room_at(x)


## Leaving a room that is not solved puts it back as it was.
func _leave_room() -> void:
	var here := String(_room_of(sim.iris.x).get("id", ""))
	if _room != "" and here != _room:
		sim.clear_bruises()
		var gone := _room_named(_room)
		if not gone.is_empty() and not gone.solved:
			reset_room(_room)
	_room = here


func _room_named(id: String) -> Dictionary:
	for r: Dictionary in sim.rooms:
		if r.id == id:
			return r
	return {}


func _in_room(room: Dictionary, x: float) -> bool:
	return x >= float(room.x0) and x < float(room.x1)


func reset_room(id: String) -> void:
	var room := _room_named(id)
	if room.is_empty():
		return
	for s: Dictionary in sluices:
		if _in_room(room, float(s.x)):
			s.open = false
	for v: Dictionary in valves:
		if _in_room(room, float(v.x)):
			v.branch = v.start
			v.wait = 0
			v.swing = -1
	for g: Dictionary in gates:
		if _in_room(room, _gate_x(g)):
			if g.open and int(g.solid) >= 0:
				sim.blocks[int(g.solid)].open = false
				sim._stand_blocks()
			g.open = false
	for b: Dictionary in basins:
		if _in_room(room, float(b.x)):
			b.count = 0
			if b.hard:
				b.hard = false
				for rect: Rect2 in b.rects:
					sim.base_platforms.erase(rect)
				b.rects = []
				sim._set_platforms()
	for src: String in flows:
		if _in_room(room, (veins[src].pts[0] as Vector2).x):
			flows[src] = {"front": 0.0, "route": [], "len": 0.0, "blocked": false}
	for s: Dictionary in slabs.duplicate():
		if _in_room(room, float(s.x)):
			melt(s)
	present_at.clear()
	sim.events.append({"type": "room_reset", "id": id})


## She has died and comes back to a lantern: every room she has not solved is as it was.
func respawn() -> void:
	for r: Dictionary in sim.rooms:
		if not r.solved:
			reset_room(r.id)


## Whether a condition holds: one word of a room's `solved_when`, or of a bot plan's `until`.
func cond(word: String) -> bool:
	word = word.strip_edges()
	match word:
		"always":
			return true
		"never", "":
			return false
	var at := word.find(":")
	if at < 0:
		return false
	var kind := word.substr(0, at)
	var id := word.substr(at + 1)
	match kind:
		"gate":
			return bool(gate_by_id(id).get("open", false))
		"basin":
			return bool(basin_by_id(id).get("hard", false))
		"vessel":
			return bool(vessel_by_id(id).get("full", false))
		"sluice":
			return bool(sluice_by_id(id).get("open", false))
		"seam":
			for z: Dictionary in sim.seams:
				if z.id == id:
					return bool(z.open)
			return false
		"plug":
			return bool(throat_by_id(id).get("plugged", false))
		"glass":
			for gl: Dictionary in sim.glass:
				if gl.id == id:
					return bool(gl.open)
			return false
		"valve":
			var parts := id.split("=")
			return parts.size() == 2 and String(valve_by_id(parts[0]).get("branch", "")) == parts[1]
	return false


## Whether every condition in a comma-joined list holds.
func all_cond(words: String) -> bool:
	for w: String in words.split(","):
		if not cond(w):
			return false
	return true


## A room's `solved_when` (see cond). A solved room stays solved.
func _rooms_solved() -> void:
	for r: Dictionary in sim.rooms:
		if r.solved:
			continue
		if all_cond(String(r.solved_when)):
			r.solved = true
			sim.events.append({"type": "room_solved", "id": r.id})


# ---------------------------------------------------------------- the design lint

## Frames of one slab to spare in a basin's room: what its life leaves after the blue flow has run from the
## fork the slab turns it at to the basin's mouth, and the stir. A basin with no fork before it takes no
## slab, so it has none to spare (INF). The design wants SLACK_MIN of them, or `second_slab`.
func slab_slack(basin_id: String) -> float:
	var b := basin_by_id(basin_id)
	for f: Dictionary in forks:
		for branch: String in [f.a, f.b]:
			var travel := _travel_to(branch, String(b.blue))
			if travel >= 0.0:
				return float(sim.ICE.life) - travel / FLOW_SPEED - float(b.stir)
	return INF


## px of vein from the start of `from` to the end of `to`, following the junctions, or -1.
func _travel_to(from: String, to: String) -> float:
	var total := 0.0
	var id := from
	for i in MAX_ROUTE:
		total += float(veins[id].len)
		if id == to:
			return total
		if String(veins[id].junction) == "":
			return -1.0
		id = _branch_toward(veins[id], to)
		if id == "":
			return -1.0
	return -1.0


## The branch of a vein's junction from which `to` can be reached, or "".
func _branch_toward(v: Dictionary, to: String) -> String:
	var j := String(v.junction)
	var pair: Array = []
	if j.begins_with("valve:"):
		var valve := valve_by_id(j.substr(6))
		pair = [valve.a, valve.b]
	else:
		for f: Dictionary in forks:
			if f.id == j.substr(5):
				pair = [f.a, f.b]
	for id: String in pair:
		if _travel_to(id, to) >= 0.0:
			return id
	return ""


## Every basin whose slab leaves less than SLACK_MIN and has no second slab: a list of messages, empty when
## the level is fair.
func lint() -> Array:
	var out: Array = []
	for b: Dictionary in basins:
		var slack := slab_slack(String(b.id))
		if slack < float(SLACK_MIN) and not bool(b.second_slab):
			out.append("basin %s: one slab leaves %d frames (wants %d) and the room has no second slab" % [b.id, int(slack), SLACK_MIN])
	out.append_array(lint_foes())
	return out


## The encounter rules of the design: no room holds more than two foes, and never two Pairs (a Pair is two drops).
func lint_foes() -> Array:
	var out: Array = []
	for r: Dictionary in sim.rooms:
		var n := 0
		var drops := 0
		for f in sim.foes:
			if f.kind in ["stitcher", "bandager", "gurney", "drop", "clot"] and f.x >= float(r.x0) and f.x < float(r.x1):
				# a Pair is two drops that merge into one Clot: it counts once (the Quiet Ward's Bruise Hall has a Stitcher and a Pair)
				if f.kind != "drop":
					n += 1
				drops += 1 if f.kind == "drop" else 0
		if drops > 0:
			n += 1
		if n > 2:
			out.append("room %s holds %d foes (the most is 2)" % [r.id, n])
		if drops > 2:
			out.append("room %s holds more than one Pair" % r.id)
	return out
