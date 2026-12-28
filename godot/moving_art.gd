class_name MovingArt
extends RefCounted
## The pieces that move or change in play, drawn in code in each world's own colors where main.gd used to lay down flat
## rectangles: the mixed colors' rust walls, honeycomb, curtains, springs, mooring rings, barges and stars (tertiary.gd), the
## Overgrowth's vines and seeds, and the Ember Hearth's gates, drawbridges, heat grates and tinder (hearth_machines.gd).
## Each is a few layers (a dark body, a seam or texture, a lit edge) so it reads against the baked backdrop, and the state it
## is in is plain at a glance: open or shut, dry or lit, flaring or dark. All painted in the stage layer (flat shapes drawn
## in the actors' layer are lifted pale by the sheen shader).

const Colors := preload("res://colors.gd")
const Sim := preload("res://sim.gd")


static func _h(a: int, b: int) -> float:
	return float(absi(hash(Vector2i(a, b))) % 1000) / 1000.0


# ---------------------------------------------------------------- the leaning mixed colors

static func paint_tertiary(m, c: CanvasItem) -> void:
	var t = m.game.tert
	for r: Dictionary in t.rusts:
		_rust(m, c, m.game.blocks[int(r.block)].rect, bool(r.open))
	for cb: Dictionary in t.combs:
		_comb(m, c, m.game.blocks[int(cb.block)].rect, bool(cb.open))
	for cu: Dictionary in t.curtains:
		_curtain(m, c, m.game.blocks[int(cu.block)].rect, bool(cu.open))
	for sp: Dictionary in t.springs:
		_spring(m, c, float(sp.x), float(sp.y), int(sp.t))
	for ring: Dictionary in t.rings:
		_ring(m, c, float(ring.x))
	for b: Dictionary in t.barges:
		_barge(m, c, float(b.x), float(b.y), float(b.w))
	for st: Rect2 in (t.stars if t.stars_seen() else []):
		_star(m, c, st, t.stars_solid())


static func _rust(m, c: CanvasItem, b: Rect2, open: bool) -> void:
	var rust := Colors.rgb("vermilion")
	var dark := rust.darkened(0.78)
	var mid := rust.darkened(0.55)
	var o: Vector2 = m._screen(b.position.x, b.position.y)
	if open:
		# a heap of broken plate where the wall was, and a few flakes still falling
		var w := b.size.x
		var base := o.y + b.size.y
		for k in int(w / 5.0):
			var h := 2.0 + _h(k, int(b.position.x)) * 5.0
			var px := o.x + k * 5.0
			c.draw_rect(Rect2(px, base - h, 5, h), mid if k % 2 == 0 else dark)
			c.draw_rect(Rect2(px, base - h, 5, 1), Color(rust, 0.8))
		for k in 3:
			var ph := fposmod(float(m.tick) * 0.4 + k * 11.0, 30.0)
			c.draw_rect(Rect2(o.x + 3.0 + k * (w - 6.0) / 2.0, base - 8.0 - ph * 0.0 + ph * 0.2, 1, 1), Color(rust.lightened(0.2), 1.0 - ph / 30.0))
		return
	c.draw_rect(Rect2(o, b.size), dark)
	# plates: a seam every 14 px, each plate lighter at its top, its rivets at both ends
	var y := 0.0
	var row := 0
	while y < b.size.y:
		var h := minf(14.0, b.size.y - y)
		c.draw_rect(Rect2(o.x + 1, o.y + y + 1, b.size.x - 2, h - 1), mid if row % 2 == 0 else rust.darkened(0.62))
		c.draw_rect(Rect2(o.x + 1, o.y + y + 1, b.size.x - 2, 1), Color(rust, 0.55))
		c.draw_rect(Rect2(o.x, o.y + y, b.size.x, 1), Color(0, 0, 0, 0.55))
		c.draw_rect(Rect2(o.x + 3, o.y + y + 3, 2, 2), rust.lightened(0.15))
		c.draw_rect(Rect2(o.x + b.size.x - 5, o.y + y + 3, 2, 2), rust.lightened(0.15))
		y += 14.0
		row += 1
	# streaks where the rust has run, and orange bloom at the seams
	for k in int(b.size.x / 4.0):
		var len := 6.0 + _h(k, 7) * b.size.y * 0.5
		var top := _h(k, 3) * (b.size.y - len)
		c.draw_rect(Rect2(o.x + 2 + k * 4, o.y + top, 1, len), Color(rust.lightened(0.1), 0.35))
	c.draw_rect(Rect2(o.x, o.y, b.size.x, 2), Color(rust.lightened(0.3), 0.9))
	c.draw_rect(Rect2(o.x, o.y, 1, b.size.y), Color(rust, 0.7))
	c.draw_rect(Rect2(o.x + b.size.x - 1, o.y, 1, b.size.y), Color(0, 0, 0, 0.5))


static func _comb(m, c: CanvasItem, b: Rect2, open: bool) -> void:
	var amber := Colors.rgb("amber")
	var wax := amber.darkened(0.7)
	var o: Vector2 = m._screen(b.position.x, b.position.y)
	if open:
		# the comb has run: a slick of honey on the floor and a stub of cells at each side
		var base := o.y + b.size.y
		c.draw_rect(Rect2(o.x - 3, base - 3, b.size.x + 6, 3), Color(amber, 0.55))
		c.draw_rect(Rect2(o.x - 3, base - 3, b.size.x + 6, 1), Color(amber.lightened(0.4), 0.8))
		for side: float in [0.0, 1.0]:
			var px := o.x + side * (b.size.x - 4.0)
			c.draw_rect(Rect2(px, o.y + b.size.y * 0.6, 4, b.size.y * 0.4), wax)
			c.draw_rect(Rect2(px + 1, o.y + b.size.y * 0.6 + 2, 2, 2), Color(amber, 0.8))
		var drip := fposmod(float(m.tick) * 0.5, 24.0)
		c.draw_rect(Rect2(o.x + b.size.x * 0.5, o.y + b.size.y - 12.0 + drip * 0.4, 1, 3), Color(amber.lightened(0.3), 1.0 - drip / 24.0))
		return
	c.draw_rect(Rect2(o, b.size), wax)
	# hexagonal cells in offset rows, each with a lit rim and a dark mouth
	var row := 0
	var y := 2.0
	while y < b.size.y - 5.0:
		var x := 2.0 + (4.0 if row % 2 == 1 else 0.0)
		while x < b.size.x - 5.0:
			c.draw_rect(Rect2(o.x + x, o.y + y, 7, 6), Color(amber.darkened(0.25), 0.95))
			c.draw_rect(Rect2(o.x + x + 1, o.y + y + 1, 5, 4), wax.darkened(0.3))
			c.draw_rect(Rect2(o.x + x + 1, o.y + y + 1, 5, 1), Color(amber.lightened(0.15), 0.75))
			c.draw_rect(Rect2(o.x + x + 2, o.y + y + 2, 2, 2), Color(amber, 0.55))
			x += 8.0
		y += 5.0
		row += 1
	c.draw_rect(Rect2(o.x, o.y, b.size.x, 1), Color(amber.lightened(0.35), 0.9))
	c.draw_rect(Rect2(o.x, o.y, 1, b.size.y), Color(amber, 0.6))
	c.draw_rect(Rect2(o.x + b.size.x - 1, o.y, 1, b.size.y), Color(0, 0, 0, 0.45))
	# a slow bead of honey at the foot
	var bead := fposmod(float(m.tick) * 0.15 + b.position.x, 40.0)
	c.draw_rect(Rect2(o.x + 6.0 + _h(int(b.position.x), 5) * (b.size.x - 12.0), o.y + b.size.y * 0.3 + bead, 1, 2), Color(amber.lightened(0.25), 0.8))


static func _curtain(m, c: CanvasItem, b: Rect2, open: bool) -> void:
	var mag := Colors.rgb("magenta")
	var o: Vector2 = m._screen(b.position.x, b.position.y)
	var sway := sin(float(m.tick) / 30.0 + b.position.x) * 1.0
	if open:
		# drawn back and tied: a heavy bunch at each side with a tassel
		for side: float in [0.0, 1.0]:
			var px := o.x - 4.0 + side * (b.size.x + 1.0)
			c.draw_rect(Rect2(px, o.y, 6, b.size.y), mag.darkened(0.6))
			for k in 3:
				c.draw_rect(Rect2(px + 1 + k * 2, o.y, 1, b.size.y), Color(mag, 0.65 if k % 2 == 0 else 0.35))
			c.draw_rect(Rect2(px - 1, o.y + b.size.y * 0.55, 8, 2), Color(mag.lightened(0.5), 0.9))
			c.draw_rect(Rect2(px + 2, o.y + b.size.y * 0.55 + 2, 2, 5 + sway), Color(mag.lightened(0.3), 0.9))
		c.draw_rect(Rect2(o.x - 4, o.y - 2, b.size.x + 8, 2), Color(mag.lightened(0.45), 0.9))
		return
	c.draw_rect(Rect2(o, b.size), mag.darkened(0.7))
	# deep folds: vertical bands that swell and narrow, lit on the ridges and sliding gently with the draught
	var k := 0
	var x := 0.0
	while x < b.size.x:
		var w := 3.0
		var ridge := sin(float(k) * 1.1) * 0.5 + 0.5
		var col := mag.darkened(0.5 - 0.3 * ridge)
		c.draw_rect(Rect2(o.x + x, o.y, w, b.size.y - 2.0 + sway * 0.0), col)
		c.draw_rect(Rect2(o.x + x + 1, o.y, 1, b.size.y), Color(mag.lightened(0.15), 0.25 + 0.4 * ridge))
		x += w
		k += 1
	# the hem scalloped and a fringe of gold at its edge; the rod and its rings above
	for i in int(b.size.x / 6.0):
		c.draw_rect(Rect2(o.x + i * 6.0 + sway * 0.5, o.y + b.size.y - 3.0, 4, 3), mag.darkened(0.4))
		c.draw_rect(Rect2(o.x + i * 6.0 + sway * 0.5, o.y + b.size.y - 1.0, 4, 1), Color(mag.lightened(0.5), 0.8))
	c.draw_rect(Rect2(o.x - 2, o.y - 2, b.size.x + 4, 2), Color(mag.lightened(0.45), 0.9))
	for i in int(b.size.x / 8.0) + 1:
		c.draw_rect(Rect2(o.x + 1 + i * 8, o.y, 2, 3), Color(mag.lightened(0.6), 0.9))


static func _spring(m, c: CanvasItem, x: float, y: float, t: int) -> void:
	var lime := Colors.rgb("lime")
	var o: Vector2 = m._screen(x, y)
	var fade := clampf(float(420 - t) / 60.0, 0.25, 1.0)
	# a pulse for the first frames after it is set: the coil rests squashed, then stands
	var rise := clampf(float(t) / 8.0, 0.0, 1.0)
	var top := 12.0 * rise + 4.0
	var ink := lime.darkened(0.8)
	c.draw_rect(Rect2(o.x - 8, o.y - 2, 16, 2), Color(lime.darkened(0.3), fade))
	c.draw_rect(Rect2(o.x - 8, o.y - 2, 16, 1), Color(lime.lightened(0.4), fade))
	var pts := PackedVector2Array()
	for k in 9:
		var f := float(k) / 8.0
		pts.append(Vector2(o.x + (6.0 if k % 2 == 0 else -6.0) * (1.0 - 0.15 * f), o.y - 2.0 - f * top))
	c.draw_polyline(pts, Color(ink, fade), 3.0)
	c.draw_polyline(pts, Color(lime, fade), 1.0)
	c.draw_rect(Rect2(o.x - 7, o.y - 2.0 - top - 2.0, 14, 2), Color(lime.lightened(0.25), fade))
	c.draw_rect(Rect2(o.x - 7, o.y - 2.0 - top - 2.0, 14, 1), Color(1, 1, 1, 0.5 * fade))
	if t < 10:
		c.draw_arc(Vector2(o.x, o.y), 8.0 + float(t), PI, TAU, 10, Color(lime.lightened(0.5), 1.0 - float(t) / 10.0), 1.0)


static func _ring(m, c: CanvasItem, x: float) -> void:
	var teal := Colors.rgb("teal")
	var o: Vector2 = m._screen(x, m.game.ground)
	# a post set in the bank with a ring hanging from an iron staple, a ripple of the water's own light round its foot
	c.draw_rect(Rect2(o.x - 2, o.y - 34, 4, 34), teal.darkened(0.75))
	c.draw_rect(Rect2(o.x - 2, o.y - 34, 1, 34), Color(teal, 0.6))
	c.draw_rect(Rect2(o.x - 3, o.y - 36, 6, 2), teal.darkened(0.2))
	var swing := sin(float(m.tick) / 40.0) * 1.0
	var rc := Vector2(o.x + swing, o.y - 26.0)
	c.draw_arc(rc, 5.0, 0.0, TAU, 14, teal.darkened(0.5), 3.0)
	c.draw_arc(rc, 5.0, 0.0, TAU, 14, Color(teal.lightened(0.3), 0.95), 1.0)
	c.draw_rect(Rect2(rc.x - 1, rc.y - 6, 2, 2), Color(1, 1, 1, 0.6 + 0.3 * sin(float(m.tick) / 12.0)))
	c.draw_line(Vector2(o.x - 6, o.y - 1), Vector2(o.x + 6, o.y - 1), Color(teal.lightened(0.4), 0.5), 1.0)


static func _barge(m, c: CanvasItem, x: float, y: float, w: float) -> void:
	var teal := Colors.rgb("teal")
	var o: Vector2 = m._screen(x, y)
	var bob := roundf(sin(float(m.tick) / 25.0 + x * 0.01))
	o.y += bob
	var hull := PackedVector2Array([Vector2(o.x - 4, o.y), Vector2(o.x + w + 4, o.y), Vector2(o.x + w - 3, o.y + 8), Vector2(o.x + 3, o.y + 8)])
	c.draw_colored_polygon(hull, teal.darkened(0.8))
	# planking along the deck and the hull, each board its own tone
	c.draw_rect(Rect2(o.x - 4, o.y, w + 8, 2), Color(teal.lightened(0.2), 0.95))
	for k in range(0, int(w), 8):
		c.draw_rect(Rect2(o.x + k, o.y + 2, 1, 6), Color(0, 0, 0, 0.5))
		c.draw_rect(Rect2(o.x + k + 1, o.y + 3, 6, 1), Color(teal, 0.35))
	c.draw_polyline(PackedVector2Array([hull[0], hull[3], hull[2], hull[1]]), Color(teal, 0.8), 1.0)
	# a lantern post at each end, swaying a little
	for end: float in [0.0, 1.0]:
		var px := o.x + end * (w - 2.0)
		c.draw_rect(Rect2(px, o.y - 8, 2, 8), teal.darkened(0.6))
		c.draw_rect(Rect2(px - 1, o.y - 11, 4, 3), Color(teal.lightened(0.6), 0.9))
	c.draw_rect(Rect2(o.x - 6, o.y + 8, w + 12, 1), Color(teal.lightened(0.3), 0.35))


static func _star(m, c: CanvasItem, st: Rect2, solid: bool) -> void:
	var ind := Colors.rgb("indigo")
	var o: Vector2 = m._screen(st.position.x, st.position.y)
	var mid := o.x + st.size.x * 0.5
	var tw := 0.6 + 0.3 * sin(float(m.tick) / 20.0 + st.position.x)
	if solid:
		c.draw_rect(Rect2(o.x, o.y, st.size.x, 4), Color(ind.darkened(0.6), 0.98))
		c.draw_rect(Rect2(o.x, o.y, st.size.x, 1), Color(ind.lightened(0.5), 1.0))
		for k in range(4, int(st.size.x) - 3, 6):
			c.draw_rect(Rect2(o.x + k, o.y + 2, 2, 1), Color(ind.lightened(0.3), 0.8))
		# the star itself: a four-point glint standing on the bar
		for pt: Vector2 in [Vector2(0, -2), Vector2(0, -6), Vector2(-3, -3), Vector2(3, -3)]:
			c.draw_rect(Rect2(mid + pt.x - 1, o.y + pt.y - 1, 2, 2), Color(1, 1, 1, 0.9))
		c.draw_rect(Rect2(mid - 1, o.y - 5, 2, 5), Color(ind.lightened(0.7), 0.95))
	else:
		# only the faint star: a glint of the same four points, no bar, and a trace of where the bar would be
		c.draw_rect(Rect2(mid - 1, o.y - 1, 2, 2), Color(ind.lightened(0.6), tw))
		c.draw_rect(Rect2(mid - 3, o.y, 1, 1), Color(ind.lightened(0.5), tw * 0.6))
		c.draw_rect(Rect2(mid + 3, o.y, 1, 1), Color(ind.lightened(0.5), tw * 0.6))
		c.draw_rect(Rect2(mid, o.y - 3, 1, 1), Color(ind.lightened(0.5), tw * 0.6))
		for k in range(0, int(st.size.x), 4):
			c.draw_rect(Rect2(o.x + k, o.y + 3, 1, 1), Color(ind, 0.18))


# ---------------------------------------------------------------- the Verdant Overgrowth

static func paint_vine(m, c: CanvasItem, v: Dictionary, moss: Color, leaf: Color) -> void:
	var life := int(v.t)
	var dying := life >= Sim.VINE_LIFE - Sim.VINE_WITHER
	var fade := 1.0 if not dying else 0.45 + 0.4 * sin(life * 0.5)
	var o: Vector2 = m._screen(float(v.x), float(v.top))
	var h := float(v.base) - float(v.top)
	var grown := clampf(float(life) / 30.0, 0.15, 1.0)     # it climbs the face in the first half second
	var seg := 6.0
	var pts := PackedVector2Array()
	var n := int(h * grown / seg)
	for k in n + 1:
		var y := o.y + h - k * seg
		pts.append(Vector2(o.x + sin(float(k) * 0.9 + float(m.tick) / 50.0) * 1.5, y))
	if pts.size() > 1:
		c.draw_polyline(pts, Color(moss.darkened(0.6), fade), 4.0)
		c.draw_polyline(pts, Color(leaf, 0.95 * fade), 2.0)
		c.draw_polyline(pts, Color(leaf.lightened(0.4), 0.7 * fade), 1.0)
	for k in range(1, pts.size()):
		var p := pts[k]
		var side := -1.0 if k % 2 == 0 else 1.0
		# a leaf at each node: a pointed oval to one side, and a thorn between
		var tip := p + Vector2(side * 6.0, -3.0 - (k % 3))
		c.draw_colored_polygon(PackedVector2Array([p, p + Vector2(side * 3.0, -3.0), tip, p + Vector2(side * 3.0, 0.5)]), Color(moss, fade))
		c.draw_line(p, tip, Color(leaf.lightened(0.3), 0.8 * fade), 1.0)
		if k % 3 == 0:
			c.draw_rect(Rect2(p.x - side * 2.0, p.y - 2.0, 1, 2), Color(leaf.lightened(0.6), fade))
	if pts.size() > 0:
		var tip := pts[pts.size() - 1]
		c.draw_arc(tip + Vector2(2, -2), 2.5, 0.0, PI * 1.5, 8, Color(leaf, fade), 1.0)


static func paint_seed(m, c: CanvasItem, sd: Dictionary, soil: Color, drop_blue: Color, drop_gold: Color) -> void:
	var o: Vector2 = m._screen(float(sd.x) - 10.0, float(sd.base))
	# a mound, the dry pod in it, and a bead of water or of light hanging above once each has come
	c.draw_rect(Rect2(o.x - 3, o.y - 3, 10, 3), soil)
	c.draw_rect(Rect2(o.x - 1, o.y - 4, 6, 1), soil)
	c.draw_rect(Rect2(o.x - 3, o.y - 3, 10, 1), Color(soil.lightened(0.4), 0.8))
	c.draw_colored_polygon(PackedVector2Array([Vector2(o.x + 2, o.y - 4), Vector2(o.x + 4, o.y - 7), Vector2(o.x + 5, o.y - 4)]), Color("3a2a14"))
	c.draw_line(Vector2(o.x + 3, o.y - 7), Vector2(o.x + 4, o.y - 4), Color("a07c3c"), 1.0)
	var bob := roundf(sin(float(m.tick) / 14.0))
	if int(sd.wet) > 0:
		c.draw_rect(Rect2(o.x - 4, o.y - 10 + bob, 3, 4), drop_blue)
		c.draw_rect(Rect2(o.x - 3, o.y - 11 + bob, 1, 1), Color(1, 1, 1, 0.9))
	if int(sd.lit) > 0:
		c.draw_circle(Vector2(o.x + 7, o.y - 8 - bob), 2.5, Color(drop_gold, 0.3))
		c.draw_rect(Rect2(o.x + 6, o.y - 9 - bob, 3, 3), drop_gold)


# ---------------------------------------------------------------- the Ember Hearth

static func paint_hearth(m, c: CanvasItem) -> void:
	var hm = m.game.hearth
	if hm == null:
		return
	var orange := Colors.rgb("orange")
	for g in hm.gates:
		var blk: Rect2 = m.game.blocks[g.solid].rect
		if g.bridge:
			_bridge(m, c, blk, float(g.t) / float(g.open_frames), orange)
		else:
			_gate(m, c, blk, float(g.t) / float(g.open_frames), orange)
	for h in hm.heats:
		_grate(m, c, h, hm.heat_phase(h), orange)
	for t in hm.tinders:
		if not t.gone:
			_tinder(m, c, m.game.blocks[t.solid].rect, t.t, orange)


static func _gate(m, c: CanvasItem, b: Rect2, f: float, orange: Color) -> void:
	var o: Vector2 = m._screen(b.position.x, b.position.y)
	var iron := orange.darkened(0.85)
	var lift := b.size.y * f
	# the arch's two posts stay; the portcullis goes up into the lintel as it opens
	c.draw_rect(Rect2(o.x - 2, o.y - 3, b.size.x + 4, 3), iron.lightened(0.15))
	c.draw_rect(Rect2(o.x - 2, o.y - 3, b.size.x + 4, 1), Color(orange.lightened(0.3), 0.8))
	if f >= 1.0:
		return
	var h := b.size.y - lift
	var top := o.y
	for k in range(0, int(b.size.x), 4):
		c.draw_rect(Rect2(o.x + k, top, 2, h), iron)
		c.draw_rect(Rect2(o.x + k, top, 1, h), Color(orange, 0.5))
	for yy in range(6, int(h), 12):
		c.draw_rect(Rect2(o.x, top + yy, b.size.x, 2), iron.lightened(0.1))
		c.draw_rect(Rect2(o.x, top + yy, b.size.x, 1), Color(orange.lightened(0.2), 0.45))
	# spikes at the foot of the grid
	for k in range(0, int(b.size.x), 4):
		c.draw_rect(Rect2(o.x + k, top + h, 1, 3), Color(orange.lightened(0.3), 0.9))
	if f > 0.0:
		c.draw_rect(Rect2(o.x, top + h + 3, b.size.x, 1), Color(orange, 0.3))


static func _bridge(m, c: CanvasItem, b: Rect2, f: float, orange: Color) -> void:
	# a drawbridge: its near end is the hinge and the deck swings from standing up (shut: a wall) to flat (lowered)
	var o: Vector2 = m._screen(b.position.x, b.position.y)
	var w := b.size.x
	var ang := (1.0 - f) * deg_to_rad(80.0)
	var hinge := Vector2(o.x, o.y + 3.0)
	var far := hinge + Vector2(cos(ang) * w, -sin(ang) * w)
	var iron := orange.darkened(0.8)
	var n := Vector2(sin(ang), cos(ang)) * 3.0
	c.draw_colored_polygon(PackedVector2Array([hinge, far, far + n, hinge + n]), iron)
	c.draw_line(hinge, far, Color(orange.lightened(0.25), 0.95), 1.0)
	for k in range(1, int(w / 14.0)):
		var p := hinge.lerp(far, float(k) * 14.0 / w)
		c.draw_line(p, p + n, Color(0, 0, 0, 0.6), 1.0)
	# its two chains from the far end up to the lintel
	var anchor := Vector2(o.x + w * 0.6, o.y - 40.0)
	for k in 6:
		var p := far.lerp(anchor, float(k) / 5.0)
		c.draw_rect(Rect2(p.x, p.y, 2, 2), Color(orange.lightened(0.1), 0.8))
	c.draw_rect(Rect2(hinge.x - 2, hinge.y - 3, 4, 6), iron.lightened(0.2))


static func _grate(m, c: CanvasItem, h, phase: String, orange: Color) -> void:
	if not h.on:
		return
	var gy: float = float(h.y) if h.y >= 0.0 else float(m.game.ground)
	var o: Vector2 = m._screen(float(h.x), gy)
	var w: float = h.w
	var iron := orange.darkened(0.88)
	c.draw_rect(Rect2(o.x, o.y - 2, w, 2), iron)
	for k in range(0, int(w), 4):
		c.draw_rect(Rect2(o.x + k, o.y - 2, 1, 2), Color(0, 0, 0, 0.8))
	match phase:
		"dark":
			c.draw_rect(Rect2(o.x, o.y - 3, w, 1), Color(orange, 0.25))
		"glow":
			var p := 0.6 + 0.3 * sin(float(m.tick) / 5.0)
			for k in range(1, int(w), 4):
				c.draw_rect(Rect2(o.x + k, o.y - 2, 2, 1), Color(orange.lightened(0.3), p))
			c.draw_rect(Rect2(o.x, o.y - 4, w, 2), Color(orange, 0.35 * p))
			c.draw_rect(Rect2(o.x, o.y - 3, w, 1), Color(orange.lightened(0.5), 0.9))
		_:
			# a flare: tongues of fire standing up over the whole grate, white at the heart
			for k in range(0, int(w), 4):
				var hh := 14.0 + 8.0 * absf(sin(float(m.tick) * 0.5 + float(k))) + _h(k, 9) * 6.0
				c.draw_rect(Rect2(o.x + k, o.y - 2 - hh, 3, hh), Color(orange, 0.85))
				c.draw_rect(Rect2(o.x + k + 1, o.y - 2 - hh * 0.7, 1, hh * 0.7), Color(1.0, 0.92, 0.7, 0.95))
			c.draw_rect(Rect2(o.x - 2, o.y - 4, w + 4, 3), Color(orange.lightened(0.4), 0.9))


static func _tinder(m, c: CanvasItem, b: Rect2, burned: int, orange: Color) -> void:
	# a stack of dry brush and straw filling the doorway; lit, it burns down from the foot
	var o: Vector2 = m._screen(b.position.x, b.position.y)
	var straw := Color("6b4a1e")
	var sink := 0.0 if burned < 0 else clampf(float(burned) / 60.0, 0.0, 0.7)
	var h := b.size.y * (1.0 - sink)
	var top := o.y + b.size.y - h
	for k in int(b.size.x / 3.0) + 1:
		var len := h * (0.55 + _h(k, int(b.position.x)) * 0.45)
		c.draw_line(Vector2(o.x + k * 3.0, o.y + b.size.y), Vector2(o.x + k * 3.0 + (1.0 if k % 2 == 0 else -1.0) * 2.0, o.y + b.size.y - len), straw if k % 3 else straw.lightened(0.3), 2.0)
	c.draw_rect(Rect2(o.x - 1, top + 6, b.size.x + 2, 1), Color(0, 0, 0, 0.5))
	if burned >= 0:
		for k in int(b.size.x / 3.0):
			var fh := 8.0 + 6.0 * absf(sin(float(m.tick) * 0.5 + k))
			c.draw_rect(Rect2(o.x + k * 3.0, o.y + b.size.y - fh - h * 0.3, 3, fh), Color(orange, 0.8))
			c.draw_rect(Rect2(o.x + k * 3.0 + 1, o.y + b.size.y - fh * 0.6 - h * 0.3, 1, fh * 0.6), Color(1.0, 0.9, 0.6, 0.9))
