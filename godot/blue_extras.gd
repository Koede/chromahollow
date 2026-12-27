extends RefCounted
## The blue world's pictures: the cathedral's stone, its water, ice and falls, the bells, the boat and ferryman, the
## bell-ringer and the four sea things, all from the sheets painted by docs/studio/tools/bake-blue-things.js (atlas entry
## "blue_art"). `m` is main.gd: it lends its `_screen`, `_texture`, `atlas`, `tick` and `game`. Nothing here decides
## anything; the rules are in sim.gd. Everything is drawn in the stage's layer, under the figures.

const Sim := preload("res://sim.gd")
const SEA := ["crab", "eel", "jellyfish", "angler"]
const WELL := Color("0a1222")
const INK := Color("0b1220")
const ROPE := Color("4a5c80")
const FOAM := Color(0.85, 0.94, 1.0)
const DEEP := Color("071226")
const WATER := Color(0.16, 0.36, 0.7, 0.72)


static func is_sea(kind: String) -> bool:
	return SEA.has(kind)


## Whether this foe is showing its cue (the glint that says the blow lands CUE frames from now).
static func cueing(f: Sim.Foe) -> bool:
	return (f.state == "windup" or f.state == "again") and f.t >= int(f.spec.windup) - 23


## One frame of a strip, its point at `at`; facing < 0 turns it round.
static func _frame(m, c: CanvasItem, name: String, frame: int, at: Vector2, facing := 1, mod := Color.WHITE) -> void:
	var d: Dictionary = m.atlas.blue_art[name]
	var fw := float(d.fw)
	var fh := float(d.fh)
	var src := Rect2(clampi(frame, 0, int(d.n) - 1) * fw, 0, fw, fh)
	var y := roundf(at.y) - float(d.oy)
	if facing >= 0:
		c.draw_texture_rect_region(m._texture(d.file), Rect2(roundf(at.x) - float(d.ox), y, fw, fh), src, mod)
	else:
		c.draw_texture_rect_region(m._texture(d.file), Rect2(roundf(at.x) - (fw - float(d.ox)), y, -fw, fh), src, mod)


## A frame repeated to fill `area`, cut off at its right and bottom edges; `shift` slides it sideways.
static func _fill(m, c: CanvasItem, name: String, frame: int, area: Rect2, shift := 0.0, mod := Color.WHITE) -> void:
	var d: Dictionary = m.atlas.blue_art[name]
	var tex: Texture2D = m._texture(d.file)
	var fw := float(d.fw)
	var fh := float(d.fh)
	var x0 := area.position.x - fposmod(roundf(shift), fw)
	var y := area.position.y
	while y < area.end.y:
		var x := x0
		while x < area.end.x:
			var left := maxf(x, area.position.x)
			var w := minf(x + fw, area.end.x) - left
			var h := minf(fh, area.end.y - y)
			if w > 0.0 and h > 0.0:
				c.draw_texture_rect_region(tex, Rect2(left, y, w, h), Rect2(frame * fw + left - x, 0, w, h), mod)
			x += fw
		y += fh


## The stage itself: the wells' dark, the stone, the water, the falls, the bells, the boat and the slab of ice.
static func paint_stage(m, c: CanvasItem) -> void:
	var game = m.game
	var g: float = game.ground
	var tick: int = m.tick
	var view: Vector2 = m.VIEW
	for w: Dictionary in game.basins:
		c.draw_rect(Rect2(m._screen(float(w.x0), g), Vector2(float(w.x1) - float(w.x0), float(w.bed) - g)), WELL)
	var stone: Dictionary = m.atlas.blue_art.stone
	for piece: Dictionary in stone.pieces:
		var o: Vector2 = m._screen(float(piece.x), float(stone.top))
		if o.x < view.x and o.x + float(piece.w) > 0.0:
			c.draw_texture(m._texture(piece.file), o)
	# the water: a flat tint (darker over a bottomless pool), the net of light in it, the surface and a current's run
	for w: Dictionary in game.waters:
		if w.get("dry", false):
			continue
		var a: Vector2 = m._screen(float(w.x0), float(w.top))
		var wid := float(w.x1) - float(w.x0)
		var bed := float(w.bed)
		var depth := view.y if bed == INF else bed - float(w.top)
		if not w.deep and bed == INF:
			depth = g - float(w.top)
		var left := maxf(a.x, -64.0)
		var right := minf(a.x + wid, view.x + 64.0)
		if right <= left:
			continue
		if w.deep:
			c.draw_rect(Rect2(a.x, a.y, wid, depth), DEEP)
		c.draw_rect(Rect2(a.x, a.y, wid, depth), WATER)
		var run: float = game._current(w) if w.has("flow") else 0.0
		var seen := Rect2(left, a.y, right - left, minf(depth, 48.0))
		_fill(m, c, "ripple", (tick / 10) % 8, seen, left - a.x - tick * run, Color(1, 1, 1, 0.3))
		_fill(m, c, "surface", (tick / 8) % 8, Rect2(left, a.y - 3.0, right - left, 8.0), left - a.x - tick * run * 1.2, Color(1, 1, 1, 0.85))
	# the falls: running water from the spout, or a column of ice
	for i in game.falls.size():
		var fa: Dictionary = game.falls[i]
		var bot: float = game._fall_bottom(fa)
		var o: Vector2 = m._screen(float(fa.x), float(fa.top))
		var wide := float(fa.w)
		var h := bot - float(fa.top)
		if o.x + wide < -8.0 or o.x > view.x + 8.0:
			continue
		if game.ice.get("kind", "") == "fall" and int(game.ice.i) == i:
			var left := int(Sim.ICE.life) - int(game.ice.t)
			var al := 1.0 if left > int(Sim.ICE.crack) else 0.5 + 0.5 * float(left) / float(Sim.ICE.crack)
			_fill(m, c, "icefall", 0, Rect2(o.x, o.y, wide, h), 0.0, Color(1, 1, 1, 0.92 * al))
		elif game._flowing(i):
			_fill(m, c, "fall", (tick / 3) % 4, Rect2(o.x, o.y, wide, h), 0.0, Color(1, 1, 1, 0.75))
			var foot: Vector2 = m._screen(float(fa.x), bot)
			_fill(m, c, "surface", (tick / 3) % 8, Rect2(foot.x - 4.0, foot.y - 3.0, wide + 8.0, 6.0))
		else:
			var drop := fposmod(float(tick), 70.0)
			if drop < 24.0:
				c.draw_rect(Rect2(o.x + wide * 0.5, o.y + 2.0 + drop * drop * 0.12, 1, 2), Color(FOAM, 0.7))
	# the bells: each hangs from a bracket; an open gate's bell is lit, and swings after a blow
	for b: Dictionary in game.bells:
		var o: Vector2 = m._screen(float(b.x), float(b.y))
		var open: bool = game.gates.get(b.gate, false)
		var sw := sin(tick * 0.5) * 2.0 * float(b.rest) / float(Sim.BELL_REST)
		c.draw_rect(Rect2(o.x - 7, o.y - 14, 14, 2), INK)
		c.draw_rect(Rect2(o.x - 1, o.y - 14, 2, 4), INK)
		if open:
			c.draw_circle(o + Vector2(sw, 0), 11.0, Color(0.5, 0.75, 1.0, 0.14))
		_frame(m, c, "bell", clampi(roundi(sw), -2, 2) + 2 + (5 if open else 0), o)
	# the ferryman's boat, and the ferryman at its stern with his oar
	if not game.boat.is_empty():
		var bx := float(game.boat.x)
		var rowing: bool = game.boat.on and game.boat.x < game.boat.to
		_ferry(m, c, m._screen(bx + float(game.boat.w) * 0.5, g), m._screen(bx + 8.0, g), rowing, tick)
	# come back to: the ice she laid here once has held, over the basins and up the high walls
	if game.quiet != null:
		for r: Rect2 in game.quiet.ledges:
			var o: Vector2 = m._screen(r.position.x, r.position.y)
			if o.x > view.x or o.x + r.size.x < 0.0:
				continue
			c.draw_rect(Rect2(o.x, o.y, r.size.x, 5), Color(0.62, 0.8, 0.96, 0.85))
			c.draw_rect(Rect2(o.x, o.y, r.size.x, 1), Color(0.95, 0.98, 1.0))
			c.draw_rect(Rect2(o.x, o.y + 5.0, r.size.x, 1), Color(0.3, 0.5, 0.75, 0.8))
			for i in int(r.size.x / 9.0):
				var ix := float((i * 9 + int(r.position.x) * 3 + i * i) % maxi(1, int(r.size.x) - 2))
				c.draw_rect(Rect2(o.x + ix, o.y + 6.0, 1, 1 + (i * 5) % 4), Color(0.8, 0.92, 1.0, 0.8))
				c.draw_rect(Rect2(o.x + ix, o.y + 2.0, 3, 1), Color(0.9, 0.96, 1.0, 0.6))
	# the slab of ice: pale, rimmed, and cracking at the end
	if game.ice.get("kind", "") == "slab":
		var o: Vector2 = m._screen(float(game.ice.x) - float(Sim.ICE.w) * 0.5, float(game.ice.y))
		var left := int(Sim.ICE.life) - int(game.ice.t)
		var crack := int(Sim.ICE.crack)
		var frame := 0 if left > crack else (1 if left > crack / 2 else 2)
		var a := 1.0 if left > crack else 0.5 + 0.5 * float(left) / float(crack)
		_frame(m, c, "slab", frame, o, 1, Color(1, 1, 1, a))


static func _ferry(m, c: CanvasItem, hull: Vector2, feet: Vector2, rowing: bool, t: int) -> void:
	_frame(m, c, "ferryman", 1 + (t / 9) % 6 if rowing else 0, feet)
	_frame(m, c, "boat", 0, hull)


## The belfry's columns of tears, the last bell-ringer, the Keeper's veil, her wave and tears, and the ferry at the dock.
static func paint_story(m, c: CanvasItem) -> void:
	var game = m.game
	var g: float = game.ground
	var tick: int = m.tick
	paint_lesson(m, c)
	for f: Sim.Foe in game.foes:
		if is_sea(f.kind):
			paint_sea(m, c, f)
	for d: Dictionary in game.drips:
		var o: Vector2 = m._screen(float(d.x), g)
		var ph: int = game.drip_phase(d)
		if game.drip_marked(d):
			var k := float(ph - (int(d.period) - int(d.mark))) / float(d.mark)
			c.draw_rect(Rect2(o.x - Sim.TEARS_HALF, o.y - 2, Sim.TEARS_HALF * 2.0, 2), Color(FOAM, 0.2 + 0.6 * k))
			c.draw_rect(Rect2(o.x - 1, o.y - 196.0 + 190.0 * k * k, 2, 4), Color(FOAM, 0.8))
		elif ph < 8:
			_column(m, c, o, 196.0, 0.9)
	if game.ringer_x >= 0.0:
		var o: Vector2 = m._screen(game.ringer_x, g)
		var at: int = game.frame % Sim.RINGER_EVERY
		var hauling: bool = at > Sim.RINGER_EVERY / 2 - 40 and at < Sim.RINGER_EVERY / 2 + 80
		var swing := sin(tick * 0.2) * 2.0 * (1.0 if hauling else 0.2)
		var bell := o + Vector2(11, -46)
		c.draw_rect(Rect2(bell.x - 8, bell.y - 14, 16, 2), INK)
		c.draw_rect(Rect2(bell.x - 1, bell.y - 14, 2, 4), INK)
		_frame(m, c, "bell", clampi(roundi(swing), -2, 2) + 2, bell)
		c.draw_line(bell + Vector2(-2 + swing, 6), o + Vector2(9, -26 if hauling else -28), ROPE, 1.0)
		_frame(m, c, "ringer", (3 if (tick / 20) % 2 == 0 else 2) if hauling else 0, o)
	if game.altar_x > 0.0 and (not game.weeper_done or not game.drained):
		var o: Vector2 = m._screen(game.altar_x + 14.0, g - 36.0)
		if game.weeper_done:
			c.draw_circle(o + Vector2(1, -5), 9.0 + sin(tick / 14.0), Color(0.3, 0.6, 1.0, 0.22))
		_frame(m, c, "veil", 1 if game.weeper_done else 0, o)
	for wv: Dictionary in game.tide_waves:
		var o: Vector2 = m._screen(float(wv.x), g)
		if wv.frozen > 0:
			var a := 1.0 if int(wv.frozen) > 30 else float(wv.frozen) / 30.0
			_frame(m, c, "wave", 4, o, int(wv.dir), Color(1, 1, 1, a))
		else:
			_frame(m, c, "wave", (tick / 5) % 4, o, int(wv.dir), Color(1, 1, 1, 0.92))
	for t: Dictionary in game.tears:
		var o: Vector2 = m._screen(float(t.x), g)
		if int(t.t) < int(t.fall):
			var k := float(t.t) / float(t.fall)
			c.draw_rect(Rect2(o.x - Sim.TEARS_HALF, o.y - 2, Sim.TEARS_HALF * 2.0, 2), Color(FOAM, 0.2 + 0.7 * k))
		else:
			_column(m, c, o, 200.0, 1.0)
	if game.ferryman_x > 0.0:
		var o: Vector2 = m._screen(game.ferryman_x, g)
		_ferry(m, c, o, o + Vector2(-16, 0), game.rowing, int(game.row_t))


static func _column(m, c: CanvasItem, foot: Vector2, tall: float, alpha: float) -> void:
	_fill(m, c, "tears", (int(m.tick) / 2) % 4, Rect2(foot.x - Sim.TEARS_HALF, foot.y - tall, Sim.TEARS_HALF * 2.0, tall), 0.0, Color(1, 1, 1, alpha))
	_fill(m, c, "surface", (int(m.tick) / 2) % 8, Rect2(foot.x - Sim.TEARS_HALF - 3.0, foot.y - 4.0, Sim.TEARS_HALF * 2.0 + 6.0, 6.0))


static func paint_sea(m, c: CanvasItem, f: Sim.Foe) -> void:
	if f.state == "gone":
		return
	var at: Vector2 = m._screen(f.x, f.y)
	var tick: int = m.tick
	var frame := (tick / 14) % 4
	var mod := Color.WHITE
	var cue := cueing(f)
	if f.state == "dead":
		var k := clampf(float(f.t) / float(f.spec.die), 0.0, 1.0)
		frame = 13 + mini(3, int(k * 4.0))
		mod.a = 1.0 - 0.6 * k
	elif f.state == "stagger" or f.frozen > 0:
		frame = 12
	elif cue:
		frame = 8 + (f.t / 4) % 2
	elif f.state == "strike" or f.state == "again":
		frame = 10 + mini(1, f.t / 4)
	elif f.moving:
		frame = 4 + (tick / 8) % 4
	if f.frozen > 0 and f.state != "dead":
		mod = Color(1.25, 1.5, 1.7)
	if f.flash > 6 and f.state != "dead":
		mod = Color(2.4, 2.4, 2.4)
	if f.kind == "angler" and f.state != "dead":
		var glow := 1.0 if cue else 0.35 + 0.15 * sin(tick / 6.0)
		c.draw_circle(at + Vector2(f.facing * (17.0 if not cue else 15.0), -34.0), 7.0, Color(FOAM, 0.22 * glow))
	_frame(m, c, f.kind, frame, at, f.facing, mod)


## The ringer's lesson: his bell on its bracket and a puddle on the floor beside a low step. The puddle falls when he rings
## and freezes over when he touches it. The ringer himself is drawn here too, so the whole lesson is one picture.
static func paint_lesson(m, c: CanvasItem) -> void:
	var game = m.game
	if game.lesson.is_empty():
		return
	var ls: Dictionary = game.lesson
	var g: float = game.ground
	var tick: int = m.tick
	var t := int(ls.t)
	var bell: Vector2 = m._screen(float(ls.bell), g) + Vector2(0, -44)
	var swing := 0.0
	if t >= game.LESSON_RING and t < game.LESSON_RING + 90:
		swing = sin(float(t - game.LESSON_RING) * 0.5) * 3.0 * (1.0 - float(t - game.LESSON_RING) / 90.0)
	# the bell, hung from a bracket over the walk
	c.draw_rect(Rect2(bell.x - 1, bell.y - 18, 2, 8), INK)
	c.draw_rect(Rect2(bell.x - 8, bell.y - 18, 16, 2), INK)
	_frame(m, c, "bell", clampi(roundi(swing), -2, 2) + 2, bell)
	# the step, and the puddle in front of it
	var p0: Vector2 = m._screen(float(ls.puddle[0]), g)
	var wide: float = float(ls.puddle[1]) - float(ls.puddle[0])
	c.draw_rect(Rect2(p0.x + wide + 2, p0.y - 6, 18, 6), Color("24385c"))
	c.draw_rect(Rect2(p0.x + wide + 2, p0.y - 6, 18, 1), Color("6f93c9"))
	c.draw_rect(Rect2(p0.x + wide + 2, p0.y - 3, 18, 1), Color("1b2c4a"))
	var water := float(ls.water)
	var ice := float(ls.ice)
	if ice < 1.0:
		var h := maxf(1.0, 6.0 * water)
		c.draw_rect(Rect2(p0.x, p0.y - h, wide, h), WATER)
		_fill(m, c, "surface", (tick / 8) % 8, Rect2(p0.x, p0.y - h - 2.0, wide, minf(5.0, h + 2.0)))
	if ice > 0.0:
		_fill(m, c, "icefall", 0, Rect2(p0.x, p0.y - 4, wide * ice, 4))
		c.draw_rect(Rect2(p0.x, p0.y - 4, wide * ice, 1), Color.WHITE)
	# the ringer: he reaches for the bell's rope and hauls it, then points at the water, then stoops to touch it
	var rx := float(ls.rx)
	var o: Vector2 = m._screen(rx, g)
	var frame := (tick / 40) % 2
	var toward := float(ls.puddle[0])
	if t >= game.LESSON_WALK and t < game.LESSON_RING + 20:
		frame = 2 if t < game.LESSON_RING else 3
		toward = float(ls.bell)
	elif t >= game.LESSON_RING + 20 and t < game.LESSON_RING + game.LESSON_FALL + 20:
		frame = 4
	elif t >= game.LESSON_RING + game.LESSON_FALL + 20 and t < game.LESSON_END:
		frame = 5
	var facing := 1 if toward >= rx else -1
	if t >= game.LESSON_WALK and t < game.LESSON_RING + 20:
		c.draw_line(bell + Vector2(swing, 6), o + Vector2(facing * 9.0, -27.0), ROPE, 1.0)
	_frame(m, c, "ringer", frame, o, facing)
