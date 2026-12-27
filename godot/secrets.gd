extends RefCounted
## The reopening secrets: small places in worlds she already knows that open only to a color she took elsewhere, with a
## move she already has. Each holds one small thing, which goes home to Gray Hollow (secrets_paint.gd draws both). What
## she has found is a list of ids that travels in the carry as `found` and is kept in the save.
##
## A level lists its own under `secrets` (Gray Hollow under `hub.secrets`, since they are there only once it is the hub):
##   id        its name in the found list
##   needs     the colors she must own before it can open; until then nothing shows it is there
##   how       what opens it:
##               cut     any cut of the chain on the ground, wearing `needs[0]`, within CUT_REACH
##               third   the third cut of that chain, within THIRD_REACH, as at a sealed door
##   x         where it is; `floor`  the height she must stand at to reach it (the ground if left out)
##   perch     [x, y] where the raven lands to show it (beside it on the floor if left out)
##   art       how it is drawn
##
## It opens once and for good: opening it is finding it.
##
## In Gray Hollow `calls` lists the ways back (hub.gd) to a finished world that has one she could open now, so that the
## raven and a few specks can say which trip is worth making.

const CUT_REACH := 40.0
const THIRD_REACH := 64.0
const BEHIND := 12.0      # how far past it she may stand and still reach it
const FLOOR_NEAR := 20.0
const LONG_AGO := 100000  # the age of one that was open before she came in

var g: Variant
var here: Array = []      # this level's: {id, needs, how, x, floor, art, open, t (frames since it opened)}
var calls: Array = []     # {id, world, x, floor}: the ways back to a world with something new for her
var found := {}           # id -> true for every secret she has found, in every world


func _init(game: Variant) -> void:
	g = game


func load_level(entries: Array, carry: Dictionary) -> void:
	for id: String in carry.get("found", []):
		found[id] = true
	for d: Dictionary in entries:
		var s := d.duplicate(true)
		s.x = float(s.x)
		s.floor = float(s.get("floor", g.ground))
		s.open = found.has(s.id)
		s.t = LONG_AGO
		here.append(s)


## In the hub: which finished worlds have a secret she could open now, and where the way back to each begins. The places
## are read from the worlds' own level files.
func call_home(hub: Variant) -> void:
	calls.clear()
	for d: Dictionary in hub.deps:
		for w: String in d.get("back", []):
			if not g.owns(w):
				continue
			for s: Dictionary in g.level(w).get("secrets", []):
				if not found.has(s.id) and s.needs.all(func(c: String) -> bool: return g.owns(c)):
					calls.append({"id": "back_" + w, "world": w, "x": hub.foot_x(d), "floor": g.ground})
					break


## Can she open it now? Only then does anything point to it.
func openable(s: Dictionary) -> bool:
	if s.open:
		return false
	for c: String in s.needs:
		if not g.owns(c):
			return false
	return true


func get_secret(id: String) -> Dictionary:
	for s: Dictionary in here:
		if s.id == id:
			return s
	return {}


func open(s: Dictionary) -> void:
	if s.open:
		return
	s.open = true
	s.t = 0
	found[s.id] = true
	g.events.append({"type": "secret", "id": s.id, "color": s.needs[0], "art": s.art, "pos": Vector2(s.x, s.floor - 18.0)})


## While a cut of hers is active: what it reaches.
func cut_active() -> void:
	var p: Variant = g.iris
	if p.state != "light" or p.aloft:
		return
	for s: Dictionary in here:
		if not openable(s) or p.stance != s.needs[0] or absf(p.y - s.floor) >= FLOOR_NEAR:
			continue
		var ahead: float = (s.x - p.x) * p.facing
		var reach := THIRD_REACH if s.how == "third" else CUT_REACH
		if ahead <= -BEHIND or ahead >= reach:
			continue
		if s.how == "cut" or (s.how == "third" and p.combo == 2):
			open(s)


## Once a frame.
func step() -> void:
	for s: Dictionary in here:
		if s.open:
			s.t += 1
