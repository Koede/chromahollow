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
##               flame   the axe's line of flame (orange), laid across it
##               ovation the fourth landed cut in a row (magenta), on the straw dummy that stands at `dummy`
##   behind    the id of a sealed way (`seals`) it is behind, which has to be cut open first; a found one's is open
##   mends     true: it mends her fully as it opens, and once on every later visit when she stands at it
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
const FLAME_NEAR := 6.0
const STRAW_SWAY := 24    # frames the dummy rocks after a cut
const BEAT_GAP := 96      # Gray Hollow: frames between the drummer's soft beats ...
const HEAR_X := 170.0     # ... and how near she hears it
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
		s.mended = false
		s.straw = 0        # frames the dummy still rocks, and the swing that last met it
		s.swing = -1
		here.append(s)
		if s.open and s.has("behind"):
			for w: Dictionary in g.seals:
				if w.id == s.behind:
					w.open = true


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


## Is the sealed way it is behind open, if it is behind one?
func reachable(s: Dictionary) -> bool:
	if not s.has("behind"):
		return true
	return g.seals.any(func(w: Dictionary) -> bool: return w.id == s.behind and w.open)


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
	if s.get("mends", false):
		_mend(s)


func _mend(s: Dictionary) -> void:
	s.mended = true
	if g.iris.hp < g.max_hp() and not g.hollow:
		g.iris.hp = g.max_hp()
		g.events.append({"type": "heal"})


## While a cut of hers is active: what it reaches.
func cut_active() -> void:
	var p: Variant = g.iris
	if p.state != "light" or p.aloft:
		return
	for s: Dictionary in here:
		if not openable(s) or p.stance != s.needs[0] or absf(p.y - s.floor) >= FLOOR_NEAR or not reachable(s):
			continue
		if s.how == "ovation":
			_straw(s)
			continue
		var ahead: float = (s.x - p.x) * p.facing
		var reach := THIRD_REACH if s.how == "third" else CUT_REACH
		if ahead <= -BEHIND or ahead >= reach:
			continue
		if s.how == "cut" or (s.how == "third" and p.combo == 2):
			open(s)


## A cut that reaches the dummy lands on it, once a swing, and counts toward the ovation as one on a foe does.
func _straw(s: Dictionary) -> void:
	var p: Variant = g.iris
	var ahead: float = (float(s.dummy) - p.x) * p.facing
	if s.swing == g.swing_n or ahead <= -BEHIND or ahead >= float(g.attack_spec().reach):
		return
	s.swing = g.swing_n
	s.straw = STRAW_SWAY
	var at := Vector2(float(s.dummy), s.floor - 26.0)
	g.events.append({"type": "straw", "pos": at})
	if g.tert.flourish_on(at):
		open(s)


## Once a frame.
func step() -> void:
	var p: Variant = g.iris
	for s: Dictionary in here:
		if s.open:
			s.t += 1
			if s.get("mends", false) and not s.mended and p.on_ground and p.hp < g.max_hp() and absf(p.x - s.x) < 24.0 and absf(p.y - s.floor) < FLOOR_NEAR:
				_mend(s)
		elif s.how == "flame" and openable(s) and reachable(s):
			for t: Dictionary in g.trails:
				if s.x >= t.x0 - FLAME_NEAR and s.x <= t.x1 + FLAME_NEAR and absf(s.floor - t.y) < 10.0:
					open(s)
					break
		s.straw = maxi(0, s.straw - 1)
	if g.hub != null:
		_at_home()


## The small sounds of what has gone home, for when she is near them.
func _at_home() -> void:
	if found.has("red_brazier") and g.frame % BEAT_GAP == 0:
		_hear("beat", "drummer")


func _hear(what: String, who: String) -> void:
	for s: Dictionary in g.survivors.in_hub():
		if s.id == who and absf(g.iris.x - float(s.x)) < HEAR_X:
			g.events.append({"type": "home_sound", "what": what, "pos": Vector2(float(s.x), g.ground - 20.0)})
