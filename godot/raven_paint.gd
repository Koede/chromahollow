extends RefCounted
## The raven (raven.gd) drawn as a small ink bird, in code like the foes: folded on a perch, a head tilt toward what it is
## showing, four wing beats in the air. A fleck of every color she has taken (and let come back) shows along its wing, so the
## bird itself is a small record of how much color is back. `m` is the Main node (for `_screen`, the tick and the ink),
## `bloom` is main.gd's color-return dictionary (bloom.gd).

const Colors := preload("res://colors.gd")
const BEAK := Color("8a8580")
const UNDER := Color("6a6464")
const RIM := Color("8f8a86")   # a pale edge on the back: it is dark and the places it flies are dark too
const EYE := Color("e8e4dc")


const PERCH := [
	".......###......",
	"......#####.....",
	"......##e##bbb..",
	"......######bb..",
	".......#####b...",
	"......#######...",
	".....#########..",
	"....###########.",
	"...############.",
	"..#############.",
	".r#########uu#..",
	"##.########uu#..",
	"#...####........",
	"#....l.l........",
]
const FLY := [
	".........##e#bb.",
	"......#########b",
	"....###########.",
	"##.############.",
	"#....#######....",
]
## wing frames over FLY: [rows of the wing, as {dx, dy, w, h}] (origin = map's top left)
const WINGS := [
	[[3, -6, 3, 6], [6, -5, 3, 5]],
	[[0, 0, 11, 2]],
	[[3, 4, 3, 6], [6, 4, 3, 5]],
	[[0, 0, 11, 2]],
]


static func _map(c: CanvasItem, at: Vector2, face: int, map: Array, ox: int, oy: int, ink: Color, flecks: Array, fleck_row: int) -> void:
	for y in map.size():
		var row: String = map[y]
		for x in row.length():
			var ch := row[x]
			var col: Color
			match ch:
				"#": col = ink
				"u": col = UNDER
				"b", "l": col = BEAK
				"e": col = EYE
				"r": col = RIM
				_: continue
			c.draw_rect(Rect2(at.x + (float(ox + x) if face > 0 else -float(ox + x) - 1.0), at.y + oy + y, 1, 1), col)
	if fleck_row >= 0:
		for i in flecks.size():
			c.draw_rect(Rect2(at.x + (float(ox + 3 + i) if face > 0 else -float(ox + 3 + i) - 1.0), at.y + oy + fleck_row, 1, 1), flecks[i])


static func paint(m, c: CanvasItem, g, bloom: Dictionary) -> void:
	var rv = g.raven
	if rv == null or g.done:
		return
	var at: Vector2 = m._screen(rv.x, rv.y)
	if at.x < -20.0 or at.x > 400.0 or at.y < -30.0 or at.y > 230.0:
		return
	var face: int = rv.face
	var ink: Color = m.ink
	var flecks: Array = []
	for k: String in Colors.ids():
		if float(bloom.get(k, 0.0)) > 0.35 and flecks.size() < 3:
			flecks.append(Colors.rgb(k))
	if rv.on_perch:
		var up := 2 if rv.tilt > 0 else 0
		var preen: bool = rv.mode == "rest" and (rv.perch_t / 50) % 3 == 2
		# the head's rows move for a tilt (up and forward a little) or a preen (down into the breast)
		var map: Array = PERCH.duplicate()
		var oy := -10
		if preen:
			oy = -8
		_map(c, at, face, map, -7, oy, ink, flecks, -1)
		for i in flecks.size():
			# the colors she has brought back, as three flecks along the folded wing
			var fx := -4 + i
			c.draw_rect(Rect2(at.x + (float(fx) if face > 0 else -float(fx) - 1.0), at.y + oy + 10.0, 1, 1), flecks[i])
		if up > 0:
			c.draw_rect(Rect2(at.x + (float(-1) if face > 0 else 0.0), at.y + oy - 1.0, 1, 1), ink)
	else:
		var f: int = (rv.flap / 3) % 4
		_map(c, at, face, FLY, -7, -2, ink, flecks, -1)
		for w: Array in WINGS[f]:
			var px: float = at.x + (float(-7 + int(w[0])) if face > 0 else -float(-7 + int(w[0]) + int(w[2])))
			c.draw_rect(Rect2(px, at.y - 2.0 + float(w[1]), float(w[2]), float(w[3])), ink)
		for i in flecks.size():
			var wy := -8 if f == 0 else (-2 if f != 2 else 8)
			var fx := -3 + i
			c.draw_rect(Rect2(at.x + (float(fx) if face > 0 else -float(fx) - 1.0), at.y + wy, 1, 1), flecks[i])
