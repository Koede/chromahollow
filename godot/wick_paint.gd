extends RefCounted
## Drawing the Amber Hearth's wicks (flame.gd keeps the rules; this only reads them): every cord from end to end
## in tan with its cut gaps left bare, burnt spans as dark ash, soot patches as black smudges, a front as a bright
## head with a glowing tail and sparks, the warning glow that comes before a front reaches a junction, a brazier
## or a gap, wick ends as small knots, junctions as dots and braziers as bowls that blaze while they are lit.
##
## `paint(m, c, g)`: `m` is the Main node (its `_screen` and `tick`), `c` the canvas, `g` the Sim.

const CORD := Color(0.78, 0.6, 0.34)
const ASH := Color(0.2, 0.17, 0.15)
const SOOT := Color(0.06, 0.05, 0.05)
const HEAD := Color(1.0, 0.86, 0.4)
const FLAME := Color(1.0, 0.5, 0.12)
const BOWL := Color(0.3, 0.17, 0.09)


static func paint(m, c: CanvasItem, g) -> void:
	var fl = g.flame
	if fl == null or fl.is_empty():
		return
	var t: int = m.tick
	for e in fl.edges.values():
		_edge(m, c, e, t)
	for n in fl.nodes.values():
		_node(m, c, n, t)
	for gl: Dictionary in fl.glows():
		var o: Vector2 = m._screen(gl.pos.x, gl.pos.y)
		var k := 1.0 - float(gl.frames) / 40.0
		var r := 3.0 + 4.0 * k
		c.draw_rect(Rect2(o.x - r, o.y - r, r * 2.0, r * 2.0), Color(FLAME, 0.12 + 0.25 * k * (0.6 + 0.4 * sin(t * 0.7))))
	for h: Dictionary in fl.heads():
		var o: Vector2 = m._screen(h.pos.x, h.pos.y)
		var runner: bool = h.runner
		c.draw_rect(Rect2(o.x - 3.0, o.y - 3.0, 7, 7), Color(FLAME, 0.3))
		c.draw_rect(Rect2(o.x - 1.0, o.y - 2.0 - (t / 3 % 2), 3, 3), HEAD if not runner else Color(1.0, 0.7, 0.3))
		for k in 3:
			c.draw_rect(Rect2(o.x + sin(t * 0.5 + k * 2.0) * 3.0, o.y - 4.0 - fposmod(t * 0.6 + k * 5.0, 9.0), 1, 1), Color(FLAME, 0.8))


static func _spans(e) -> Array:
	# the edge cut into spans in tenths [lo, hi, kind]: whole, gap or ash, in order
	var cuts: Array = []
	for gp: Array in e.gaps:
		cuts.append([int(gp[0]), int(gp[1]), "gap"])
	for a: Array in e.ash:
		cuts.append([int(a[0]), int(a[1]), "ash"])
	cuts.sort_custom(func(x, y): return x[0] < y[0])
	var out: Array = []
	var at := 0
	for s: Array in cuts:
		if int(s[0]) > at:
			out.append([at, int(s[0]), "cord"])
		out.append(s)
		at = maxi(at, int(s[1]))
	if at < e.len:
		out.append([at, e.len, "cord"])
	return out


static func _edge(m, c: CanvasItem, e, t: int) -> void:
	for s: Array in _spans(e):
		if String(s[2]) == "gap":
			continue
		var col: Color = CORD if String(s[2]) == "cord" else ASH
		var lo := int(s[0])
		var hi := int(s[1])
		var step := 40   # 4 px chords
		var k := lo
		while k < hi:
			var k2 := mini(k + step, hi)
			var a: Vector2 = m._screen(e.pos_at(k).x, e.pos_at(k).y)
			var b: Vector2 = m._screen(e.pos_at(k2).x, e.pos_at(k2).y)
			c.draw_line(a, b, col, 1.0)
			k = k2
	for sp: int in e.soot:
		var p: Vector2 = e.pos_at(sp)
		var o: Vector2 = m._screen(p.x, p.y)
		c.draw_rect(Rect2(o.x - 4.0, o.y - 1.0, 9, 3), SOOT)
		c.draw_rect(Rect2(o.x - 2.0, o.y - 2.0, 5, 1), Color(SOOT, 0.6))


static func _node(m, c: CanvasItem, n, t: int) -> void:
	var o: Vector2 = m._screen(n.pos.x, n.pos.y)
	match String(n.kind):
		"end":
			c.draw_rect(Rect2(o.x - 1.0, o.y - 1.0, 3, 3), CORD if not n.lit else HEAD)
		"junction":
			c.draw_rect(Rect2(o.x - 1.0, o.y - 1.0, 3, 3), Color(CORD, 0.8))
		_:
			var wide := 14.0 if String(n.kind).begins_with("double") else 9.0
			c.draw_rect(Rect2(o.x - wide * 0.5, o.y - 1.0, wide, 5), BOWL)
			c.draw_rect(Rect2(o.x - wide * 0.5, o.y - 1.0, wide, 1), Color(0.6, 0.38, 0.2))
			if n.lit:
				for k in 5:
					var h := 5.0 + 4.0 * absf(sin(t * 0.3 + k * 1.7))
					c.draw_rect(Rect2(o.x - wide * 0.5 + 1.0 + k * (wide - 3.0) / 4.0, o.y - h, 2, h), Color(FLAME, 0.9) if k % 2 == 0 else Color(HEAD, 0.9))
				c.draw_rect(Rect2(o.x - 12.0, o.y - 12.0, 24, 18), Color(FLAME, 0.1))
