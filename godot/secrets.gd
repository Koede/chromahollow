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
##               shine   her own shine crossing the lens at `lens` [x, y], going one of the ways in `aims` (light.gd's
##                       directions). No socket stands there, so no lamp's beam is stopped by it or lights it
##               gate    both lenses of the Golden Sanctum's half-gate burning (Sim.green_open)
##               resin   `need` foes within RESIN_X of it in amber's resin at the same time
##               stand   standing on it: it is a ledge that only its color's power reaches
##               applause  an ovation (magenta's fourth landed cut in a row) on a foe within APPLAUSE_X of it
##   behind    the id of a sealed way (`seals`) it is behind, which has to be cut open first; a found one's is open
##   mends     true: it mends her fully as it opens, and once on every later visit when she stands at it
##   x         where it is; `floor`  the height she must stand at to reach it (the ground if left out)
##   perch     [x, y] where the raven lands to show it (beside it on the floor if left out)
##   mark      [x, y] where a second lot of specks gathers, for one that is out of sight from the ground
##   art       how it is drawn
##
## It opens once and for good: opening it is finding it.
##
## When all COUNT are found the bell is whole and hangs in its tower again: it is heard wherever she is, she can take a
## sixth hit from then on (Sim.max_hp), and it tolls now and then in the village.
##
## In Gray Hollow `calls` lists the ways back (hub.gd) to a finished world that has one she could open now, so that the
## raven and a few specks can say which trip is worth making.

const COUNT := 23
const CUT_REACH := 40.0
const THIRD_REACH := 64.0
const BEHIND := 12.0      # how far past it she may stand and still reach it
const FLOOR_NEAR := 20.0
const FLAME_NEAR := 6.0
const LENS_HALF := 7.0
const RESIN_X := 150.0
const APPLAUSE_X := 170.0
const STAND_X := 34.0
const STRAW_SWAY := 24    # frames the dummy rocks after a cut
const BEAT_GAP := 96      # Gray Hollow: frames between the drummer's soft beats ...
const HUM_GAP := 540      # ... and between the chorister's hums
const TOLL_FIRST := 110   # frames after she comes home before the whole bell tolls ...
const TOLL_GAP := 1500    # ... and between one toll and the next
const TOLL_SWING := 260   # how long it swings after one
const HEAR_X := 170.0     # ... and how near she hears it
const LONG_AGO := 100000  # the age of one that was open before she came in

var g: Variant
var here: Array = []      # this level's: {id, needs, how, x, floor, art, open, t (frames since it opened)}
var calls: Array = []     # {id, world, x, floor}: the ways back to a world with something new for her
var toll_t := LONG_AGO    # frames since the bell last tolled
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
		if s.open and s.how == "gate":
			for id: String in ["s_gy", "s_gb"]:
				g.light.sockets[id].done = true
				g.light.sockets[id].lit = true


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


## Does it still have what it takes to open it? One that is opened on foes wants enough of them on their feet. The raven and
## the specks point only to one that has.
func pointed(s: Dictionary) -> bool:
	if not openable(s):
		return false
	return _foes_at(s).filter(func(f: Variant) -> bool: return f.state != "dead" and f.state != "gone").size() >= _wants(s)


## How many foes it is opened on.
func _wants(s: Dictionary) -> int:
	match String(s.how):
		"resin":
			return int(s.need)
		"applause":
			return 1
	return 0


## The foes that live near enough to it to open it.
func _foes_at(s: Dictionary) -> Array:
	var near := RESIN_X if s.how == "resin" else APPLAUSE_X
	return g.foes.filter(func(f: Variant) -> bool: return int(f.spec.hp) > 0 and absf(f.home - s.x) <= near and absf(g._rest_y(f) - s.floor) < 60.0)


## She has fallen: the foes a shut secret is opened on are up again, or killing them would shut it for the whole visit.
func wake_foes() -> void:
	for s: Dictionary in here:
		if _wants(s) == 0 or not openable(s):
			continue
		for f: Variant in _foes_at(s):
			if f.state == "dead" or f.state == "gone":
				f.hp = int(f.spec.hp)
				f.resin = 0
				f.lull = 0
				f.enter(f.rest_state)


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
	if whole():
		if not g.hollow:   # there nothing mends, and there is no sixth
			g.iris.hp = mini(g.iris.hp + 1, g.max_hp())
		toll_t = 0
		g.events.append({"type": "bell_home", "first": true})


## Every one of them found.
func whole() -> bool:
	return found.size() >= COUNT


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


## An ovation has landed on a foe.
func ovation(f: Variant) -> void:
	for s: Dictionary in here:
		if s.how == "applause" and openable(s) and reachable(s) and absf(f.x - s.x) <= APPLAUSE_X and absf(f.y - s.floor) < 60.0:
			open(s)


## Once a frame.
func step() -> void:
	var p: Variant = g.iris
	for s: Dictionary in here:
		if s.open:
			s.t += 1
			if s.get("mends", false) and not s.mended and p.on_ground and p.hp < g.max_hp() and absf(p.x - s.x) < 24.0 and absf(p.y - s.floor) < FLOOR_NEAR:
				_mend(s)
		elif openable(s) and reachable(s) and _met(s):
			open(s)
		s.straw = maxi(0, s.straw - 1)
	if g.hub != null:
		_at_home()


## The ones no cut opens by itself: is what it waits for so, this frame?
func _met(s: Dictionary) -> bool:
	var p: Variant = g.iris
	match String(s.how):
		"flame":
			for t: Dictionary in g.trails:
				if s.x >= t.x0 - FLAME_NEAR and s.x <= t.x1 + FLAME_NEAR and absf(s.floor - t.y) < 10.0:
					return true
		"shine":
			if g.light == null or not p.shining:
				return false
			var lens := Rect2(float(s.lens[0]) - LENS_HALF, float(s.lens[1]) - LENS_HALF, LENS_HALF * 2.0, LENS_HALF * 2.0)
			for b: Variant in g.light.beams:
				if b.owner_id != "iris" or b.hostile:
					continue
				for i in b.points.size() - 1:
					var way: Vector2 = b.points[i + 1] - b.points[i]
					if way.length() > 1.0 and s.aims.has(float(g._dir_of(way.normalized()))) and g.light.segment_enters(b.points[i], b.points[i + 1], lens) >= 0.0:
						return true
		"gate":
			return g.green_open()
		"resin":
			var stuck := 0
			for f: Variant in g.foes:
				if f.resin > 0 and f.state != "dead" and f.state != "gone" and absf(f.x - s.x) <= RESIN_X and absf(f.y - s.floor) < 60.0:
					stuck += 1
			return stuck >= int(s.need)
		"stand":
			return p.on_ground and absf(p.x - s.x) <= STAND_X and absf(p.y - s.floor) < 2.0
	return false


## The small sounds of what has gone home, for when she is near them.
func _at_home() -> void:
	toll_t += 1
	if whole() and toll_t > TOLL_SWING and g.frame % TOLL_GAP == TOLL_FIRST:
		toll_t = 0
		g.events.append({"type": "bell_home", "first": false})
	if found.has("red_brazier") and g.frame % BEAT_GAP == 0:
		_hear("beat", "drummer")
	if found.has("blue_songbook") and g.frame % HUM_GAP == HUM_GAP / 2:
		_hear("hum", "chorister")


func _hear(what: String, who: String) -> void:
	for s: Dictionary in g.survivors.in_hub():
		if s.id == who and absf(g.iris.x - float(s.x)) < HEAR_X:
			g.events.append({"type": "home_sound", "what": what, "pos": Vector2(float(s.x), g.ground - 20.0)})
