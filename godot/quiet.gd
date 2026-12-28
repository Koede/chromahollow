extends RefCounted
## A world she comes back to. Its color is hers, so it is quiet: whoever kept it is gone, what she solved stays solved,
## and only the ordinary foes are back. The three primaries' worlds and the three secondaries' (WORLDS) can be
## come back to; hub.gd holds the ways.
##
## The Sim calls `settle` once the stage is set up, and again after a fall (which puts a stage back as it began).
## `watch`, once a frame, is the way home from where she came in: she has gone off, come back and stands still there.
## Walking out at the far end works as it always did.
##
## A level may say what a settled world needs under `quiet`: `start` (where she comes in, if not at the first lantern)
## and `ledges` ([x, y, w], ice she once laid that has held: the Drowned Cathedral's).

const WORLDS := ["red", "blue", "yellow", "orange", "green", "purple"]
const STAY := 180         # frames she stands still where she came in before she is taken home
const STAY_X := 30.0      # how near it she must stand
const STRAY := 90.0       # how far she must have gone first

var g: Variant
var from := ""            # the hub's way she came by: the way she goes home to
var start := Vector2.ZERO
var strayed := false
var ledges: Array[Rect2] = []
var still := 0


func _init(game: Variant, way: String) -> void:
	g = game
	from = way


func begin(lv: Dictionary) -> void:
	var q: Dictionary = lv.get("quiet", {})
	for r: Array in q.get("ledges", []):
		var ledge := Rect2(float(r[0]), float(r[1]), float(r[2]), 4.0)
		ledges.append(ledge)
		g.platforms.append(ledge)
		g.base_platforms.append(ledge)
	settle()
	if q.has("start"):
		g.iris.x = float(q.start)
		g.iris.y = g.stand_y(g.iris.x)
		for i in g.lanterns.size():
			if float(g.lanterns[i]) <= g.iris.x:
				g.lit = i
	g.raven.x = g.iris.x - 24.0
	g.raven.y = g.iris.y - 30.0
	g.raven.best_x = g.iris.x
	start = Vector2(g.iris.x, g.iris.y)
	g.events.clear()


func settle() -> void:
	strayed = false   # after a fall too: getting up again by the way in is not asking to go home
	still = 0
	match String(g.stage):
		"red":
			_red()
		"blue":
			_keeper_gone("weeper")
			g.tide = {}   # the water stands still, up to the lips
			for w: Dictionary in g.basins:
				w.top = g.ground + 6.0
				g._basin_flags(w)
		"yellow":
			_yellow()
		"orange":
			_orange()
		"green":
			_keeper_gone("gardener")
			for sd: Dictionary in g.seeds:   # the vines she grew have held
				if g.vine_of(String(sd.id)).is_empty():
					g.vines.append({"id": sd.id, "x": float(sd.x), "base": float(sd.base), "top": float(sd.top), "t": 0})
		"purple":
			_purple()


func _keeper_gone(kind: String) -> void:
	for f: Variant in g.foes:
		if f.kind == kind:
			f.enter("gone")


## The bearer lies where it fell. The field was won, and its far palisade and the gate stand open.
func _red() -> void:
	g.bearer.enter("dead")
	g.bearer.t = 999
	g.wave_i = g.waves.size()
	g.waves_done = true
	g.field_on = false
	if g.field_gate >= 0:
		g.blocks[g.field_gate].open = true
	for s: Dictionary in g.seals:
		if s.id == "gate" or s.id == "kennel":
			s.open = true
			if s.block >= 0:
				g.blocks[s.block].open = true
	g._stand_blocks()
	for h: Dictionary in g.herd:
		h.shown = true


## Every lens that opened a way burns, the road's too. Green's half-gate is no part of it, and the pistons and the
## conveyor, which only ever stood in her way, rest.
func _yellow() -> void:
	if g.vigil != null:
		g.vigil.enter("gone")
	var ways := {}
	for m: Dictionary in g.machines.list:
		if m.kind == "gate" or m.kind == "lift":
			ways[String(m.socket)] = true
	for s: Dictionary in g.light.sockets.values():
		if int(s.tier) > 0 or ways.has(String(s.id)):
			s.done = true
			s.lit = true


## The hearths she lit burn on, so every gate is up and the bridge is down, and no wickrunner comes.
func _orange() -> void:
	_keeper_gone("hearthwarden")
	g.warden_done = true
	g.warden_taken = true
	for n: Variant in g.flame.nodes.values():
		if n.kind == "stone" or n.kind == "beacon" or n.kind == "double_stone":
			n.lit = true
	for m: Variant in g.hearth.gates:
		m.t = m.open_frames
	g._sync_hearth(g.hearth.all_solids())
	g.drops = []
	g.bakers = []


## The Matron's ward is empty, every room is solved, every basin set and every gate open.
func _purple() -> void:
	_keeper_gone("matron")
	g.matron_done = true
	g.ending_t = 100000   # long over: the troughs are dry and the skylight is open
	g.exit_x = g.dock_x
	for r: Dictionary in g.rooms:
		r.solved = true
	for w: Dictionary in g.glass:
		w.open = true
		g.blocks[int(w.block)].open = true
	for s: Dictionary in g.seams:
		s.open = true
		g.blocks[int(s.block)].open = true
	for v: Dictionary in g.veins.vessels:
		v.fill = int(v.need)
		v.full = true
	for b: Dictionary in g.veins.basins:
		if not b.hard:
			g.veins._harden(b)
	for d: Dictionary in g.veins.gates:
		if not d.open:
			g.veins._open_gate(d)
	g._stand_blocks()


## The way home from where she came in. Returns whether it has taken her.
func watch() -> bool:
	var p: Variant = g.iris
	var off := absf(p.x - start.x)
	if off > STRAY:
		strayed = true
	var here: bool = strayed and off <= STAY_X and absf(p.y - start.y) < 20.0 and p.on_ground and p.state == "free" and absf(p.vx) < 0.1
	still = still + 1 if here else 0
	if still == STAY / 3:
		g.events.append({"type": "home_hush", "pos": start})
	return still >= STAY
