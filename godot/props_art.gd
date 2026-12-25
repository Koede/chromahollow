class_name PropsArt
extends RefCounted
## The people and fixtures main.gd used to lay down as plain rectangles: the survivors, the ferryman and the
## orderlies (small pixel figures), lanterns and ways out in the mixed colors' worlds, the hub's doors and
## stepping stones, the Hearthwarden's hearth, and the Long Ward's troughs, linen, bed, shelves and dock.
## Drawn in code, a few layers each. `m` is the Main node (for `_screen`, `ink`, `bone` and `tick`).

# ---------------------------------------------------------------- people

## A standing figure about 34 px tall (Iris is near 46), facing right, built once per cut from the half width of
## each row: a hood with a dark face and one pale eye, a long coat lit from behind the shoulder, boots; an
## apron cut adds the apron and a cap in the trim color.
## Keys: # outline, c cloth, s cloth in shade, r light on the cloth, f the dark of the hood, e the eye, a trim.
const HALVES := [2, 3, 4, 4, 5, 5, 5, 4, 3, 3, 5, 6, 6, 6, 6, 6, 5, 5, 5, 6, 6, 6, 7, 7, 7, 7, 8, 8, 8, 8, 6]
const BOOTS := 3
static var _maps := {}


static func _map(apron: bool) -> Array:
	if _maps.has(apron):
		return _maps[apron]
	var rows: Array = []
	var mid := 9
	for row in HALVES.size() + BOOTS:
		var line := ""
		for col in 19:
			var dx := col - mid
			var k := "."
			if row >= HALVES.size():
				if dx == -3 or dx == -2 or dx == 2 or dx == 3 or (row == HALVES.size() + BOOTS - 1 and dx == 4):
					k = "#"
			else:
				var half: int = HALVES[row]
				# the hood leans forward a little
				var x := dx - (1 if row < 9 else 0)
				if absi(x) <= half:
					k = "c"
					var above: int = HALVES[row - 1] if row > 0 else -1
					if absi(x) == half or absi(x) > above + (1 if row >= 10 else 0) or row == HALVES.size() - 1:
						k = "#"
					elif x <= -half + 2:
						k = "r"
					elif x >= half - 2 or (row > 17 and (x == 1 or (x == -3 and row > 22))):
						k = "s"
					if k != "#" and row >= 4 and row <= 8 and x >= -1 and x <= half - 1:
						k = "f"
						if row == 6 and x == half - 2:
							k = "e"
					if k != "#" and apron:
						if row >= 1 and row <= 3:
							k = "a"
						elif row >= 13 and row <= 28 and x >= -2 and x <= 4:
							k = "a"
					if k != "#" and row == 17:
						k = "a" if apron else "s"   # a belt
			line += k
		rows.append(line)
	_maps[apron] = rows
	return rows


static func _figure(m, c: CanvasItem, feet: Vector2, facing: int, cloth: Color, trim: Color, apron: bool, breathe := 0.0) -> void:
	var pal := {
		"#": m.ink, "c": cloth, "s": cloth.darkened(0.35), "r": cloth.lightened(0.28),
		"f": m.ink.lightened(0.06), "e": Color(m.bone), "a": trim,
	}
	var map := _map(apron)
	var h := map.size()
	for row in h:
		var line: String = map[row]
		var up := breathe if row < 12 else 0.0   # the head and shoulders rise as they breathe
		for col in line.length():
			var k := line[col]
			if k == ".":
				continue
			var x := col - 9 if facing >= 0 else 9 - col
			c.draw_rect(Rect2(feet.x + x, feet.y - h + row + up, 1, 1 - minf(up, 0.0)), pal[k])


## A lantern's small light: a warm core in a soft square of its tint.
static func _glow(c: CanvasItem, at: Vector2, tint: Color, pulse: float) -> void:
	c.draw_rect(Rect2(at.x - 4, at.y - 3, 9, 8), Color(tint, 0.08 + 0.05 * pulse))
	c.draw_rect(Rect2(at.x - 2, at.y - 2, 5, 6), Color(tint, 0.18 + 0.08 * pulse))
	c.draw_rect(Rect2(at.x - 1, at.y - 1, 3, 4), tint)
	c.draw_rect(Rect2(at.x, at.y, 1, 2), tint.lightened(0.6))


## The survivor of a color's people, each with what they kept: the chorister a hand bell, the lamplighter a
## lamp on a long pole, the baker an apron and a peel, the nurse a white cap and a lamp, the seedkeeper a
## satchel with a sprout in it.
static func survivor(m, c: CanvasItem, o: Vector2, id: String, facing: int, tint: Color) -> void:
	var breathe := roundf(sin(float(m.tick) / 40.0))
	var pulse := sin(float(m.tick) / 15.0)
	var ink: Color = m.ink
	var cloth := tint.darkened(0.62).lerp(Color(0.32, 0.31, 0.36), 0.45)
	var d := float(facing)
	var trim := tint.darkened(0.15)
	if id == "nurse":
		trim = Color(0.9, 0.88, 0.94)
	elif id == "baker":
		trim = Color(0.82, 0.74, 0.62)
	_figure(m, c, o, facing, cloth, trim, id == "baker" or id == "nurse", breathe)
	var hand := Vector2(o.x + d * 10.0, o.y - 16.0)
	c.draw_rect(Rect2(hand.x - 1 - d * 2.0, hand.y - 1, 3, 3), ink)
	match id:
		"chorister":
			c.draw_rect(Rect2(hand.x, hand.y - 4, 1, 4), ink)
			c.draw_rect(Rect2(hand.x - 1, hand.y, 3, 3), tint)
			c.draw_rect(Rect2(hand.x - 2, hand.y + 3, 5, 2), tint)
			c.draw_rect(Rect2(hand.x - 3, hand.y + 5, 7, 2), tint.darkened(0.2))
			c.draw_rect(Rect2(hand.x, hand.y + 7, 1, 2), tint.lightened(0.5))
		"lamplighter":
			c.draw_rect(Rect2(hand.x, o.y - 45, 1, 45), ink)
			c.draw_rect(Rect2(hand.x - 3, o.y - 47, 7, 1), ink)
			_glow(c, Vector2(hand.x, o.y - 44), tint, pulse)
		"baker":
			c.draw_rect(Rect2(hand.x, o.y - 34, 2, 34), Color(0.3, 0.2, 0.14))
			c.draw_rect(Rect2(hand.x - 3, o.y - 43, 8, 10), Color(0.45, 0.3, 0.2))
			c.draw_rect(Rect2(hand.x - 1, o.y - 45, 4, 3), tint)
		"seedkeeper":
			var bag := o.x + d * 4.0
			c.draw_line(o + Vector2(-d * 3.0, -23), Vector2(bag, o.y - 13), ink, 1.0)
			c.draw_rect(Rect2(bag - 4, o.y - 14, 9, 8), ink)
			c.draw_rect(Rect2(bag - 3, o.y - 13, 7, 6), Color(0.34, 0.26, 0.16))
			c.draw_rect(Rect2(bag, o.y - 20, 1, 6), tint)
			c.draw_rect(Rect2(bag - 3, o.y - 20, 3, 2), tint.lightened(0.3))
			c.draw_rect(Rect2(bag + 1, o.y - 19, 3, 2), tint.lightened(0.3))
		_:
			c.draw_rect(Rect2(hand.x, hand.y, 1, 4), ink)
			_glow(c, Vector2(hand.x, hand.y + 6), tint, pulse)


## The ferryman at his boat: hooded, leaning on an oar taller than he is.
static func ferryman(m, c: CanvasItem, o: Vector2) -> void:
	_figure(m, c, o, 1, Color(0.2, 0.2, 0.25), Color(0.4, 0.4, 0.45), false, roundf(sin(float(m.tick) / 55.0)))
	var wood := Color(0.34, 0.31, 0.3)
	c.draw_line(o + Vector2(11, -46), o + Vector2(15, -4), m.ink, 3.0)
	c.draw_line(o + Vector2(11, -46), o + Vector2(15, -4), wood, 1.0)
	c.draw_rect(Rect2(o.x + 13, o.y - 5, 6, 12), m.ink)
	c.draw_rect(Rect2(o.x + 14, o.y - 4, 4, 10), wood)
	c.draw_rect(Rect2(o.x + 8, o.y - 23, 5, 2), Color(m.bone, 0.8))   # his hand on it


## An orderly of the Hospice: the same coat on every one, a low lamp by the feet until it is put out.
static func orderly(m, c: CanvasItem, o: Vector2, lit: bool) -> void:
	_figure(m, c, o, 1, Color(0.3, 0.22, 0.46), Color(0.82, 0.78, 0.9), true, roundf(sin(float(m.tick) / 48.0 + o.x)))
	c.draw_rect(Rect2(o.x + 12, o.y - 8, 5, 8), m.ink)
	c.draw_rect(Rect2(o.x + 13, o.y - 10, 3, 2), m.ink)
	if lit:
		_glow(c, Vector2(o.x + 14, o.y - 6), Color(1.0, 0.8, 0.4), sin(float(m.tick) / 11.0))
	else:
		c.draw_rect(Rect2(o.x + 13, o.y - 7, 3, 4), Color(0.2, 0.16, 0.28))


# ---------------------------------------------------------------- lanterns, doors, stones

## A post with a lit glass at its top, for the worlds whose lanterns are not baked.
static func lantern(c: CanvasItem, foot: Vector2, col: Color, tick: int) -> void:
	var dark := col.darkened(0.82)
	c.draw_rect(Rect2(foot.x - 4, foot.y - 2, 9, 2), dark)
	c.draw_rect(Rect2(foot.x - 1, foot.y - 23, 2, 23), dark)
	c.draw_rect(Rect2(foot.x - 1, foot.y - 23, 1, 23), col.darkened(0.55))
	c.draw_rect(Rect2(foot.x - 4, foot.y - 31, 9, 9), dark)
	c.draw_rect(Rect2(foot.x - 3, foot.y - 33, 7, 2), dark)
	c.draw_rect(Rect2(foot.x - 1, foot.y - 34, 3, 1), col.darkened(0.3))
	_glow(c, Vector2(foot.x - 1, foot.y - 28), col.lightened(0.35), sin(float(tick) / 13.0 + foot.x))


## A pointed stone doorway with light in it. `fill` runs 0 to 1 as she stands in it.
static func door(m, c: CanvasItem, foot: Vector2, tint: Color, fill: float) -> void:
	var stone := tint.darkened(0.75).lerp(Color(0.2, 0.2, 0.24), 0.5)
	var lit := tint.darkened(0.25)
	for row in 40:
		# the arch: straight sides, then two curves meeting in a point
		var up := float(row)
		var half := 10.0 if up < 26.0 else maxf(0.0, 10.0 * cos((up - 26.0) / 14.0 * PI * 0.5))
		if half < 0.5:
			continue
		var y := foot.y - up - 1.0
		c.draw_rect(Rect2(foot.x - half, y, half * 2.0, 1), stone)
		var inner := half - 3.0
		if inner > 0.5 and up < 34.0:
			c.draw_rect(Rect2(foot.x - inner, y, inner * 2.0, 1), Color(lit, 0.45 + 0.55 * fill * (1.0 - up / 60.0)))
		if row % 7 == 3:
			c.draw_rect(Rect2(foot.x - half, y, 3, 1), m.ink)
			c.draw_rect(Rect2(foot.x + half - 3.0, y, 3, 1), m.ink)
	c.draw_rect(Rect2(foot.x - 11, foot.y - 2, 22, 2), stone.lightened(0.15))
	for i in 6:
		var p := fposmod(float(m.tick) * 0.35 + float(i) * 17.0, 30.0)
		c.draw_rect(Rect2(foot.x - 5.0 + float((i * 7) % 11), foot.y - 3.0 - p, 1, 1), Color(tint.lightened(0.5), 1.0 - p / 30.0))


## A stepping stone: a slab with a lit lip, a ragged underside and a few cracks.
static func stone(c: CanvasItem, o: Vector2, w: float, tint: Color) -> void:
	var body := tint.darkened(0.55)
	c.draw_rect(Rect2(o.x, o.y, w, 4), body)
	c.draw_rect(Rect2(o.x, o.y, w, 1), tint)
	c.draw_rect(Rect2(o.x + 1, o.y + 1, w - 2.0, 1), tint.darkened(0.25))
	var i := 1
	while i < int(w) - 2:
		var drop := 1 + (i * 7 + int(w)) % 3
		c.draw_rect(Rect2(o.x + i, o.y + 4, 2, drop), body.darkened(0.3))
		if i % 9 == 1:
			c.draw_rect(Rect2(o.x + i + 1, o.y + 2, 1, 2), body.darkened(0.5))
		i += 3
	c.draw_rect(Rect2(o.x - 1, o.y + 4, w + 2.0, 3), Color(tint, 0.12))


# ---------------------------------------------------------------- the Hearthwarden's hall

## The great hearth: a brick chimney hood over an arched firebox with logs; banked and dull once `out`.
static func hearth(m, c: CanvasItem, foot: Vector2, out: bool) -> void:
	var dark := Color(0.12, 0.05, 0.02)
	var brick := Color(0.3, 0.13, 0.06)
	var lip := Color(0.62, 0.32, 0.12)
	# the hood, narrowing up into the roof
	for row in 56:
		var half := 38.0 - float(row) * 0.3
		var y := foot.y - 46.0 - row
		c.draw_rect(Rect2(foot.x - half, y, half * 2.0, 1), brick if row % 6 != 0 else dark)
		if row % 6 != 0:
			var x := -half + float((int(row / 6) % 2) * 7)
			while x < half:
				c.draw_rect(Rect2(foot.x + x, y, 1, 1), dark)
				x += 14.0
	# the mantel and the jambs
	c.draw_rect(Rect2(foot.x - 42, foot.y - 48, 84, 5), lip.darkened(0.25))
	c.draw_rect(Rect2(foot.x - 42, foot.y - 48, 84, 1), lip)
	c.draw_rect(Rect2(foot.x - 37, foot.y - 43, 74, 43), brick)
	for row in 6:
		var y := foot.y - 43.0 + row * 7.0
		c.draw_rect(Rect2(foot.x - 37, y, 74, 1), dark)
		var x := -37 + (row % 2) * 6
		while x < 37:
			c.draw_rect(Rect2(foot.x + x, y, 1, 7), dark)
			x += 12
	# the firebox, arched
	for row in 34:
		var half := 26.0 if row < 20 else 26.0 * sqrt(maxf(0.0, 1.0 - pow(float(row - 20) / 14.0, 2.0)))
		c.draw_rect(Rect2(foot.x - half, foot.y - 1.0 - row, half * 2.0, 1), dark)
	# logs, and the fire on them
	c.draw_rect(Rect2(foot.x - 20, foot.y - 5, 40, 4), Color(0.2, 0.1, 0.05))
	c.draw_rect(Rect2(foot.x - 16, foot.y - 8, 30, 3), Color(0.26, 0.13, 0.06))
	var t := float(m.tick)
	if out:
		for i in 9:
			c.draw_rect(Rect2(foot.x - 16 + i * 4, foot.y - 9 + (i % 2), 2, 1), Color(1.0, 0.4, 0.1, 0.25 + 0.2 * sin(t / 30.0 + i)))
		return
	for i in 13:
		var x := foot.x - 19.0 + i * 3.0
		var tall := 9.0 + 9.0 * sin(t / 9.0 + i * 1.7) * sin(t / 23.0 + i) + 10.0 * sin(PI * float(i) / 12.0)
		tall = maxf(4.0, tall)
		c.draw_rect(Rect2(x, foot.y - 6.0 - tall, 3, tall), Color(0.85, 0.3, 0.05, 0.9))
		c.draw_rect(Rect2(x, foot.y - 6.0 - tall * 0.65, 2, tall * 0.65), Color(1.0, 0.55, 0.1))
		c.draw_rect(Rect2(x + 1, foot.y - 6.0 - tall * 0.3, 1, tall * 0.3), Color(1.0, 0.86, 0.45))
	for i in 7:
		var p := fposmod(t * 0.45 + i * 11.0, 34.0)
		c.draw_rect(Rect2(foot.x - 15.0 + i * 5.0 + sin(t / 12.0 + i) * 2.0, foot.y - 16.0 - p, 1, 1), Color(1.0, 0.7, 0.3, 1.0 - p / 34.0))


## The wall of heat that shuts the way back while the Warden stands: tongues of flame on an iron sill.
static func heat_wall(m, c: CanvasItem, top: Vector2) -> void:
	var t := float(m.tick)
	c.draw_rect(Rect2(top.x - 2, top.y, 10, 120), Color(1.0, 0.45, 0.1, 0.16))
	for i in 30:
		var p := fposmod(t * 1.3 + i * 29.0, 120.0)
		var y := top.y + 120.0 - p
		var x := top.x + float((i * 5) % 7) + sin(t / 7.0 + i) * 1.5
		var h := 4.0 + 7.0 * (1.0 - p / 120.0)
		c.draw_rect(Rect2(x, y - h, 2, h), Color(1.0, 0.5, 0.1, 0.35 + 0.55 * (1.0 - p / 120.0)))
		c.draw_rect(Rect2(x, y - 2, 1, 2), Color(1.0, 0.85, 0.45, 0.9 * (1.0 - p / 120.0)))
	c.draw_rect(Rect2(top.x - 3, top.y + 117, 12, 3), Color(0.15, 0.07, 0.03))


# ---------------------------------------------------------------- the Violet Hospice

## A stone trough of light at an end of the Long Ward, dim once the ward has drained.
static func trough(m, c: CanvasItem, foot: Vector2, col: Color, drained: bool) -> void:
	var stone_dark := Color(0.1, 0.05, 0.16)
	var stone_lit := Color(0.36, 0.26, 0.5)
	c.draw_rect(Rect2(foot.x - 7, foot.y - 2, 3, 2), stone_dark)
	c.draw_rect(Rect2(foot.x + 4, foot.y - 2, 3, 2), stone_dark)
	c.draw_rect(Rect2(foot.x - 10, foot.y - 10, 20, 8), stone_dark)
	c.draw_rect(Rect2(foot.x - 11, foot.y - 12, 22, 3), stone_lit)
	c.draw_rect(Rect2(foot.x - 8, foot.y - 11, 16, 2), Color(col, 0.2 if drained else 1.0))
	c.draw_rect(Rect2(foot.x - 7, foot.y - 6, 14, 1), Color(col, 0.2 if drained else 0.6))
	if drained:
		return
	c.draw_rect(Rect2(foot.x - 9, foot.y - 18, 18, 7), Color(col, 0.1))
	for i in 5:
		var p := fposmod(float(m.tick) * 0.3 + i * 9.0, 20.0)
		c.draw_rect(Rect2(foot.x - 7.0 + i * 3.0, foot.y - 12.0 - p, 1, 1), Color(col.lightened(0.45), 1.0 - p / 20.0))


## A column of linen falling in the Long Ward: folds down its length and a torn lower edge.
static func linen(c: CanvasItem, top: Vector2, w: float, h: float) -> void:
	var pale := Color(0.93, 0.9, 0.84, 0.92)
	c.draw_rect(Rect2(top, Vector2(w, h - 4.0)), pale)
	var x := 2.0
	var i := 0
	while x < w - 1.0:
		c.draw_rect(Rect2(top.x + x, top.y, 2 if i % 2 == 0 else 1, h - 5.0 - float(i % 3) * 3.0), Color(0.62, 0.56, 0.7, 0.85))
		c.draw_rect(Rect2(top.x + x + 2.0, top.y, 1, h - 6.0), Color(1.0, 0.98, 0.94, 0.9))
		x += 5.0
		i += 1
	c.draw_rect(Rect2(top, Vector2(1, h - 4.0)), Color(0.45, 0.38, 0.55))
	c.draw_rect(Rect2(top.x + w - 1.0, top.y, 1, h - 4.0), Color(0.45, 0.38, 0.55))
	var k := 0.0
	while k < w:
		c.draw_rect(Rect2(top.x + k, top.y + h - 4.0, minf(3.0, w - k), 1.0 + fposmod(k * 7.0, 4.0)), pale)
		k += 3.0


## The Matron's iron bed: rails, mattress, pillow and a turned-down sheet.
static func bed(c: CanvasItem, foot: Vector2) -> void:
	var iron := Color(0.14, 0.08, 0.22)
	var iron_lit := Color(0.42, 0.32, 0.6)
	var sheet := Color(0.72, 0.64, 0.86)
	for x: float in [-30.0, 28.0]:
		var tall := 30.0 if x < 0.0 else 22.0
		c.draw_rect(Rect2(foot.x + x, foot.y - tall, 3, tall), iron)
		c.draw_rect(Rect2(foot.x + x, foot.y - tall, 3, 1), iron_lit)
	for x in [-25.0, -21.0, -17.0]:
		c.draw_rect(Rect2(foot.x + x, foot.y - 26, 1, 14), iron_lit)
	c.draw_rect(Rect2(foot.x - 27, foot.y - 26, 14, 1), iron_lit)
	c.draw_rect(Rect2(foot.x - 27, foot.y - 9, 55, 3), iron)
	c.draw_rect(Rect2(foot.x - 27, foot.y - 14, 55, 5), sheet.darkened(0.25))
	c.draw_rect(Rect2(foot.x - 27, foot.y - 15, 55, 1), sheet)
	c.draw_rect(Rect2(foot.x - 26, foot.y - 19, 12, 5), sheet.lightened(0.25))
	c.draw_rect(Rect2(foot.x - 2, foot.y - 16, 30, 7), Color(0.5, 0.38, 0.72))
	c.draw_rect(Rect2(foot.x - 2, foot.y - 16, 30, 1), sheet)


## The dock at the Hospice's start: planks on posts over the edge, a mooring post and its rope.
static func dock(c: CanvasItem, foot: Vector2) -> void:
	var dark := Color(0.12, 0.07, 0.2)
	var wood := Color(0.34, 0.22, 0.46)
	for x in [-22, -2, 18]:
		c.draw_rect(Rect2(foot.x + x, foot.y - 4, 3, 16), dark)
	c.draw_rect(Rect2(foot.x - 24, foot.y - 6, 48, 4), wood)
	c.draw_rect(Rect2(foot.x - 24, foot.y - 6, 48, 1), wood.lightened(0.3))
	for x in range(-18, 24, 8):
		c.draw_rect(Rect2(foot.x + x, foot.y - 5, 1, 3), dark)
	c.draw_rect(Rect2(foot.x + 4, foot.y - 18, 4, 12), dark)
	c.draw_rect(Rect2(foot.x + 3, foot.y - 19, 6, 2), wood.lightened(0.3))
	c.draw_polyline(PackedVector2Array([foot + Vector2(6, -14), foot + Vector2(-2, -8), foot + Vector2(-14, -7)]), Color(0.6, 0.5, 0.75), 1.0)


## The ledger's shelves: two boards on brackets, the books standing and leaning on them.
static func shelves(c: CanvasItem, o: Vector2) -> void:
	var dark := Color(0.12, 0.07, 0.2)
	var wood := Color(0.4, 0.28, 0.54)
	c.draw_rect(Rect2(o.x - 2, o.y - 66, 64, 66), Color(dark, 0.75))
	c.draw_rect(Rect2(o.x - 3, o.y - 68, 66, 3), wood)
	for shelf in [50.0, 30.0, 10.0]:
		c.draw_rect(Rect2(o.x, o.y - shelf, 60, 3), wood)
		c.draw_rect(Rect2(o.x, o.y - shelf, 60, 1), wood.lightened(0.3))
		var x := 2.0
		var i := int(shelf)
		while x < 55.0:
			var bw := 3.0 + float(i % 3)
			var bh := 9.0 + float((i * 5) % 7)
			if i % 11 != 0:
				var col := Color(0.78, 0.64, 0.91) if i % 4 == 0 else Color(0.5, 0.36, 0.7).darkened(float(i % 3) * 0.18)
				c.draw_rect(Rect2(o.x + x, o.y - shelf - bh, bw, bh), col)
				c.draw_rect(Rect2(o.x + x, o.y - shelf - bh + 2.0, bw, 1), dark)
			x += bw + 1.0
			i += 1
