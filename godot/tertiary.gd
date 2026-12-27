extends RefCounted
## The six mixed colors that lean (vermilion, amber, lime, teal, indigo, magenta): what each does
## once she wears it, and the few level objects those powers work on.
##
## A tertiary is the first of its two keys held and the second added late (colors.gd). Like every
## mixed color it is offensive: the parry key does nothing in it (a swap back to a primary raises the
## shield), and the Sim's general rule for that is already in place. What it gives instead:
##
##   vermilion  (red, leaning orange)    the third cut is a rust-cut: three damage, a longer reach, and
##                                       it breaks the rusted walls (`rusts`) a plain cut only dents.
##   amber      (yellow, leaning orange) every landed cut leaves the foe in resin: it moves at half
##                                       speed for 4 s (a boss, 1.5 s). A honeycomb wall (`combs`) opens,
##                                       for good, once `need` foes near it are in resin at the same time.
##   lime       (yellow, leaning green)  the third cut plants a spring ahead of her feet. A spring
##                                       throws whoever lands on it far higher than a double jump
##                                       reaches. Two at a time, 7 s each.
##   teal       (blue, leaning green)    every landed cut draws the foe toward her; the third cut is
##                                       the undertow, which also draws a barge to the near bank by its
##                                       ring, to ferry her across (`rings`, `barges`).
##   indigo     (blue, leaning purple)   a landed cut lulls the foe: it does not start to walk or wind
##                                       up for a moment. And the stars (`stars`) are solid only while
##                                       she wears it.
##   magenta    (red, leaning purple)    flourish: landed cuts in a row count, and every fourth is an
##                                       ovation, two extra damage, and one that opens the curtains
##                                       (`curtains`) near her.
##
## This file holds the numbers, the level objects and the once-a-frame rules. The Sim calls into it
## where a blow lands, where a cut begins, where a foe thinks and once a frame (see the `tert` hooks
## in sim.gd). Nothing here reads input.
##
## Level keys (all optional; every one is a list):
##   rusts     {id, x, w, top?}               a wall that only the vermilion rust-cut opens, and for good
##   combs     {id, x, w, need, top?}         a wall that opens for good while `need` foes within COMB_RADIUS are in resin at once
##   curtains  {id, x, w, top?}               a wall that an ovation within OVATION_REACH opens, and for good
##   stars     {x, y, w}                      a ledge that is there only while she wears indigo
##   rings     {id, x, barge}                 an iron ring: the teal undertow within RING_REACH pulls its barge
##   barges    {id, x, y, w, dock}            a ferry ledge on the water, resting at x (the far bank). Pulled by its
##                                            ring it comes to `dock` (the near bank) and waits; when she is
##                                            aboard it carries her back to x. It does not leave without her.
## The ledges they make are added to the Sim's `platforms` each frame (the stage's own stay in
## `base_platforms`).

const OWNERS := ["vermilion", "amber", "lime", "teal", "indigo", "magenta"]

# the third cut, for the stances that change it (the first two are the ordinary ones)
const THIRD := {
	"vermilion": {"startup": 8, "active": 5, "recovery": 22, "reach": 54.0, "damage": 3},
	"teal": {"startup": 7, "active": 5, "recovery": 20, "reach": 56.0, "damage": 2},
}

const RESIN := 240          # frames a foe stays in resin after a landed amber cut
const RESIN_BOSS := 90
const SPRING_LIFE := 420    # frames a lime spring stands
const SPRING_MAX := 2
const SPRING_AHEAD := 30.0  # how far in front of her feet the third cut plants it
const SPRING_VEL := -8.6    # what it throws her up with: about 120 px, against a jump's 58
const SPRING_WIDTH := 14.0  # half
const SPRING_COOL := 20
const PULL := 22.0          # how far a teal cut draws a foe in
const PULL_THIRD := 40.0
const PULL_BOSS := 6.0
const PULL_STOP := 22.0     # ... but never nearer to her than this
const RING_REACH := 56.0    # how near the ring she must stand, and how far the undertow reaches along the ground
const BARGE_SPEED := 1.2
const BOARD := 12            # frames aboard before a barge at its dock sets out
const LULL := 50            # frames a landed indigo cut keeps a foe from walking or winding up
const LULL_BOSS := 20
const STAR_GRACE := 12      # frames the stars stay solid after she takes indigo off
const FLOURISH_EVERY := 4   # landed cuts in a row to an ovation
const FLOURISH_BONUS := 2
const FLOURISH_LAPSE := 150 # frames without a landed cut after which the count is lost
const OVATION_REACH := 90.0
const RUST_REACH := 64.0
const COMB_RADIUS := 150.0

var g: Variant
var springs: Array = []     # {x, y, t, cool}
var rusts: Array = []       # {id, x, w, open, block}
var curtains: Array = []    # {id, x, w, open, block}
var combs: Array = []       # {id, x, w, need, open, block}
var stars: Array = []       # Rect2
var rings: Array = []       # {id, x, barge}
var barges: Array = []      # {id, x, y, w, from, to, pulled, t}
var star_on := 0            # frames the stars are still solid
var flourish := 0           # landed cuts in a row
var flourish_t := 0         # ... and frames since the last landed
var active := false         # the level has dynamic ledges (stars or barges)


func _init(game: Variant) -> void:
	g = game


func load_level(lv: Dictionary) -> void:
	for d: Dictionary in lv.get("rusts", []):
		var top := float(d.get("top", g.ground - 90.0))
		g.blocks.append({"rect": Rect2(float(d.x), top, float(d.w), g.ground - top), "kind": "rust", "open": false, "hanging": false})
		rusts.append({"id": String(d.id), "x": float(d.x), "w": float(d.w), "open": false, "block": g.blocks.size() - 1})
	for d: Dictionary in lv.get("combs", []):
		var top := float(d.get("top", g.ground - 90.0))
		g.blocks.append({"rect": Rect2(float(d.x), top, float(d.w), g.ground - top), "kind": "comb", "open": false, "hanging": false})
		combs.append({"id": String(d.id), "x": float(d.x), "w": float(d.w), "need": int(d.get("need", 2)), "open": false, "block": g.blocks.size() - 1})
	for d: Dictionary in lv.get("curtains", []):
		var top := float(d.get("top", g.ground - 90.0))
		g.blocks.append({"rect": Rect2(float(d.x), top, float(d.w), g.ground - top), "kind": "curtain", "open": false, "hanging": false})
		curtains.append({"id": String(d.id), "x": float(d.x), "w": float(d.w), "open": false, "block": g.blocks.size() - 1})
	for d: Array in lv.get("stars", []):
		stars.append(Rect2(float(d[0]), float(d[1]), float(d[2]), 4.0))
	for d: Dictionary in lv.get("rings", []):
		rings.append({"id": String(d.id), "x": float(d.x), "barge": String(d.barge)})
	for d: Dictionary in lv.get("barges", []):
		barges.append({"id": String(d.id), "x": float(d.x), "y": float(d.y), "w": float(d.w), "home": float(d.x),
			"dock": float(d.dock), "pulled": false, "state": "far", "t": 0})
	g._stand_blocks()
	active = not stars.is_empty() or not barges.is_empty()


## The third cut she is making, if it is one of the changed ones; empty otherwise.
func third_cut(stance: String) -> Dictionary:
	return THIRD.get(stance, {})


## The third cut of the chain, on the ground.
func is_third(stance: String) -> bool:
	var p: Variant = g.iris
	return p.state == "light" and p.combo == 2 and p.stance == stance and not p.aloft


func rust(id: String) -> Dictionary:
	for r: Dictionary in rusts:
		if r.id == id:
			return r
	return {}


func comb(id: String) -> Dictionary:
	for c: Dictionary in combs:
		if c.id == id:
			return c
	return {}


func curtain(id: String) -> Dictionary:
	for c: Dictionary in curtains:
		if c.id == id:
			return c
	return {}


func barge(id: String) -> Dictionary:
	for b: Dictionary in barges:
		if b.id == id:
			return b
	return {}


## Outside its own world a star is not to be seen before she has its color: it is the way up to a secret there (secrets.gd).
func stars_seen() -> bool:
	return g.stage == "indigo" or g.stage == "tertiary_room" or g.owns("indigo")


## Is this ledge of the level there right now? (For the view: it draws stars only when they are.)
func stars_solid() -> bool:
	return star_on > 0


## A cut begins (its first active frame): lime plants its spring.
func cut_begins() -> void:
	var p: Variant = g.iris
	if is_third("lime") and p.on_ground:
		var x: float = p.x + p.facing * SPRING_AHEAD
		for s: Dictionary in springs:
			if absf(float(s.x) - x) < SPRING_WIDTH:
				s.t = 0   # planting where one stands only renews it
				return
		if springs.size() >= SPRING_MAX:
			springs.pop_front()
		springs.append({"x": x, "y": p.y, "t": 0, "cool": 0})
		g.events.append({"type": "spring_plant", "pos": Vector2(x, p.y)})


## While a cut is active: what it breaks, pulls or opens beyond foes.
func cut_active() -> void:
	var p: Variant = g.iris
	if is_third("vermilion"):
		for r: Dictionary in rusts:
			var ahead: float = (float(r.x) - p.x) * p.facing if p.facing > 0 else (p.x - (float(r.x) + float(r.w)))
			var fl: float = g.stand_y(float(r.x) - 1.0)
			if not r.open and ahead > -12.0 and ahead < RUST_REACH and absf(fl - p.y) < 20.0:
				r.open = true
				g.blocks[int(r.block)].open = true
				g._stand_blocks()
				g.events.append({"type": "rust_break", "id": r.id, "pos": Vector2(float(r.x) + float(r.w) * 0.5, p.y - 30.0)})
	if is_third("teal"):
		for ring: Dictionary in rings:
			if absf(float(ring.x) - p.x) <= RING_REACH:
				var b := barge(String(ring.barge))
				if not b.is_empty() and b.state == "far":
					b.pulled = true
					b.state = "coming"
					b.t = 0
					g.events.append({"type": "barge_pull", "id": b.id, "pos": Vector2(float(ring.x), p.y - 30.0)})


## A cut has landed on a foe (damage dealt `amount`, a sword cut when `heavy` is false).
func landed(f: Variant, amount: int, heavy: bool, move: String, at: Vector2) -> void:
	var p: Variant = g.iris
	var boss: bool = f.spec.get("boss", false)
	match p.stance:
		"amber":
			if not f.spec.get("no_resin", false) and int(f.spec.hp) > 0:
				f.resin = maxi(f.resin, RESIN_BOSS if boss else RESIN)
				g.events.append({"type": "resin", "pos": at, "foe": f.kind})
		"teal":
			if int(f.spec.hp) > 0 and f.state != "dead" and f.state != "gone":
				var way: float = signf(p.x - f.x)
				var gap := absf(p.x - f.x)
				var by := PULL_BOSS if boss else (PULL_THIRD if is_third("teal") else PULL)
				var pull := minf(by, maxf(0.0, gap - PULL_STOP))
				f.x = clampf(f.x + way * pull, f.lo, f.hi)
				if pull > 0.0:
					g.events.append({"type": "pull", "pos": at, "foe": f.kind})
		"indigo":
			if int(f.spec.hp) > 0:
				f.lull = maxi(f.lull, LULL_BOSS if boss else LULL)
				g.events.append({"type": "lull", "pos": at, "foe": f.kind})
		"magenta":
			if not heavy and (move == "cut" or move == "air"):
				if flourish_on(at):
					_ovation(f)


## One more landed cut in a row, on a foe or on a dummy of straw (secrets.gd). Returns whether it is an ovation.
func flourish_on(at: Vector2) -> bool:
	flourish += 1
	flourish_t = 0
	if flourish % FLOURISH_EVERY != 0:
		return false
	g.events.append({"type": "ovation", "n": flourish, "pos": at})
	return true


func _ovation(f: Variant) -> void:
	var p: Variant = g.iris
	g.secrets.ovation(f)
	if f.state != "dead" and f.state != "gone":
		g._damage(f, FLOURISH_BONUS, false, "flourish")
	for c: Dictionary in curtains:
		var mid := float(c.x) + float(c.w) * 0.5
		if not c.open and absf(mid - p.x) <= OVATION_REACH:
			c.open = true
			g.blocks[int(c.block)].open = true
			g._stand_blocks()
			g.events.append({"type": "curtain_open", "id": c.id, "pos": Vector2(mid, p.y - 30.0)})


## She was hit: the run of landed cuts is over.
func hurt() -> void:
	flourish = 0


## Once a frame, before she moves.
func step() -> void:
	var p: Variant = g.iris
	# a flourish lapses if nothing lands for a while
	if flourish > 0:
		flourish_t += 1
		if flourish_t > FLOURISH_LAPSE:
			flourish = 0
	if p.stance != "magenta":
		flourish = 0
	# honeycomb walls: open for good when enough foes beside them are stuck in resin together
	for c: Dictionary in combs:
		if c.open:
			continue
		var mid := float(c.x) + float(c.w) * 0.5
		var stuck := 0
		for f: Variant in g.foes:
			if f.resin > 0 and f.state != "dead" and f.state != "gone" and absf(f.x - mid) <= COMB_RADIUS:
				stuck += 1
		if stuck >= int(c.need):
			c.open = true
			g.blocks[int(c.block)].open = true
			g._stand_blocks()
			g.events.append({"type": "comb_open", "id": c.id, "pos": Vector2(mid, g.ground - 40.0)})
	# springs: stood on or landed on, they throw her
	for s: Dictionary in springs:
		s.t += 1
		if int(s.cool) > 0:
			s.cool -= 1
	springs = springs.filter(func(s: Dictionary) -> bool: return int(s.t) < SPRING_LIFE)
	for s: Dictionary in springs:
		if int(s.cool) == 0 and absf(p.x - float(s.x)) <= SPRING_WIDTH and p.vy >= 0.0 \
				and p.y >= float(s.y) - 3.0 and p.y <= float(s.y) + 8.0 and p.state != "dead":
			s.cool = SPRING_COOL
			p.vy = SPRING_VEL
			p.y = float(s.y) - 1.0
			p.on_ground = false
			p.jumps = 1       # the spring is her first jump; the double jump stays
			p.coyote = 0
			g.events.append({"type": "spring", "pos": Vector2(float(s.x), float(s.y))})
	# the stars are solid while she wears indigo, and a moment after
	if p.stance == "indigo":
		star_on = STAR_GRACE + 1
	elif star_on > 0:
		star_on -= 1
	# barges: pulled in to the near dock, they wait there for her and then carry her to the far bank
	for b: Dictionary in barges:
		var target := float(b.x)
		match String(b.state):
			"coming":
				target = float(b.dock)
				if absf(float(b.x) - target) < 0.01:
					b.state = "dock"
					b.t = 0
			"dock":
				b.t = int(b.t) + 1 if _on_barge(b) else 0
				if int(b.t) >= BOARD:
					b.state = "going"
			"going":
				target = float(b.home)
				if absf(float(b.x) - target) < 0.01:
					b.state = "far"
					b.pulled = false
		var move := clampf(target - float(b.x), -BARGE_SPEED, BARGE_SPEED)
		if absf(move) > 0.0:
			if _on_barge(b):
				p.x += move   # she rides it
			b.x = float(b.x) + move
	if active:
		# where ice and boats hold her too (the Cathedral, the Hospice) those come first: the stars are laid on top of them
		if g.stage == "blue" or g.veins != null:
			g._set_platforms()
		else:
			g.platforms = g.base_platforms.duplicate()
		var plat: Array[Rect2] = g.platforms
		if star_on > 0:
			plat.append_array(stars)
		for b: Dictionary in barges:
			plat.append(Rect2(float(b.x), float(b.y), float(b.w), 4.0))


func _on_barge(b: Dictionary) -> bool:
	var p: Variant = g.iris
	return p.on_ground and absf(p.y - float(b.y)) < 3.0 and p.x >= float(b.x) and p.x <= float(b.x) + float(b.w)
