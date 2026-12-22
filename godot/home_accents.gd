extends RefCounted
## The colors she has taken, coming back to Gray Hollow (the hub). Red's accents are baked (see the walk home in
## main.gd); these are drawn from the level's own geometry, the roofs, the lanterns and the last tree, and appear
## only once their world's color is hers (`owns`):
##
##   green   ivy along each roof's edge and down its gable, sprigs at the foot of the lantern posts, and the last
##           tree (where the way to the Overgrowth begins) leafed again, the vines on it moving in the wind
##   orange  a lit window in each house, a warm halo round the lanterns, embers drifting up from the chimney
##           and a little way above the court where the way to the Amber Hearth begins
##
## Everything here is placeholder pixels like the hub's own paint; `paint` takes the Main node (for `_screen` and
## the tick), the canvas and the Sim.

const IVY := Color("3f9c4e")
const IVY_DARK := Color("1f5a2b")
const LEAF := Color("5fd36f")
const WARM := Color("ff8a2b")
const WINDOW := Color("ffc15a")


static func paint(m, c: CanvasItem, g) -> void:
	if g.stage != "home" or g.hub == null:
		return
	if g.owns("green"):
		_green(m, c, g)
	if g.owns("orange"):
		_orange(m, c, g)


## The houses as [x, top, width] of the level's blocks.
static func _houses(g) -> Array:
	var out: Array = []
	for b: Dictionary in g.blocks:
		if String(b.kind) == "house":
			var r: Rect2 = b.rect
			out.append([r.position.x, r.position.y, r.size.x])
	return out


static func _green(m, c: CanvasItem, g) -> void:
	var t: int = m.tick
	for s: Array in _houses(g):
		var x0 := float(s[0])
		var w := float(s[2])
		var top: Vector2 = m._screen(x0, float(s[1]))
		if top.x > 340.0 or top.x + w < -20.0:
			continue
		# ivy along the roof's edge, in tufts, and one long strand down the wall's corner
		var n := int(w / 5.0)
		for i in n:
			var up := 1.0 + float(int(x0 + i * 7.0) % 3)
			c.draw_rect(Rect2(top.x + i * 5.0, top.y - up, 4, up + 1.0), IVY if i % 2 == 0 else IVY_DARK)
		var strand := 8 + int(x0) % 14
		for r in strand:
			var sway := roundf(sin(t / 40.0 + x0 + r * 0.3) * 0.8)
			c.draw_rect(Rect2(top.x + w - 2.0 + sway, top.y + r, 2, 1), IVY if r % 3 else LEAF)
	for lx: float in g.lanterns:
		var o: Vector2 = m._screen(lx, g.ground)
		if o.x < -10.0 or o.x > 330.0:
			continue
		for i in 5:
			c.draw_rect(Rect2(o.x - 4.0 + i * 2.0, o.y - 2.0 - (i % 2), 1, 2 + (i % 2)), LEAF if i != 2 else IVY)
	# the last tree
	var tr: Vector2 = m._screen(float(g.spark_x), g.ground)
	for i in 14:
		var h := 6.0 + float((i * 5) % 9)
		var sway := roundf(sin(t / 33.0 + i) * 1.2)
		c.draw_rect(Rect2(tr.x - 14.0 + i * 2.0 + sway, tr.y - 44.0 - h, 2, h + 14.0), Color(IVY, 0.75))
		c.draw_rect(Rect2(tr.x - 14.0 + i * 2.0 + sway, tr.y - 44.0 - h, 2, 2), LEAF)


static func _orange(m, c: CanvasItem, g) -> void:
	var t: int = m.tick
	for s: Array in _houses(g):
		var x0 := float(s[0])
		var w := float(s[2])
		var wy := float(s[1]) + 14.0
		if wy > g.ground - 12.0:
			continue
		var o: Vector2 = m._screen(x0 + w * 0.5 - 3.0, wy)
		if o.x < -10.0 or o.x > 330.0:
			continue
		var flick := 0.8 + 0.2 * sin(t / 11.0 + x0)
		c.draw_rect(Rect2(o.x - 1.0, o.y - 1.0, 8, 9), Color(WARM, 0.18 * flick))
		c.draw_rect(Rect2(o.x, o.y, 6, 7), Color(WINDOW, 0.9 * flick))
		c.draw_rect(Rect2(o.x + 2.0, o.y, 1, 7), Color("2a2626"))
	for lx: float in g.lanterns:
		var o: Vector2 = m._screen(lx, g.ground - 26.0)
		if o.x < -20.0 or o.x > 340.0:
			continue
		var flick := 0.75 + 0.25 * sin(t / 7.0 + lx)
		c.draw_rect(Rect2(o.x - 5.0, o.y - 5.0, 11, 11), Color(WARM, 0.12 * flick))
		c.draw_rect(Rect2(o.x - 2.0, o.y - 2.0, 5, 5), Color(WARM, 0.28 * flick))
	# embers climbing from the court's first house and from the far side of the court
	for src: float in [float(g.spark_x) - 120.0, float(g.spark_x)]:
		for i in 6:
			var u := fposmod(float(t) * 0.35 + i * 17.0, 100.0) / 100.0
			var e: Vector2 = m._screen(src + sin(u * 6.0 + i) * 8.0 + i * 3.0, g.ground - 30.0 - u * 60.0)
			c.draw_rect(Rect2(e.x, e.y, 1, 1), Color(WARM, 1.0 - u))
