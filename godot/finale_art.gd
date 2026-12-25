class_name FinaleArt
extends RefCounted
## The pictures of the last keeper's stage, drawn in code like the foes of the later worlds (foe_art.gd): the road in from
## the ruin, the hall (arches, pillars, the twelve-petalled window, the cairn and the hoard on it), the keeper itself with a
## pose for each of its four blows, and the small picture under each ending's words. finale_view.gd has the rest of the
## look (the motes, the bloom, the cards) and the sounds. Gray is the hall's own; color only ever means a color that is
## being held or has been let go. Nothing here blinks and every cue is the weapon: lifted, then thrown.

const Colors := preload("res://colors.gd")

const HALL_X := 620.0             # where the road ends and the hall begins (final.json's arena)
const HALL_END := 1700.0
const STONE := Color("2a2a30")
const STONE_LIT := Color("55555e")
const STONE_DARK := Color("17171c")
const EDGE := Color("8c8c94")
const INK := Color("07070a")
const BONE := Color("d9d6cc")


## The colors the keeper's hoard is made of: what she brought to the fight.
static func kit_of(g) -> Array:
	if g.finale != null and not g.finale.kit.is_empty():
		return g.finale.kit
	var out: Array = []
	for id: String in Colors.ids():
		if g.owns(id):
			out.append(id)
	return out


## The color the keeper is wielding now: gray, a phase's color, or all of them in turn.
static func wielded(f, tick: int) -> Color:
	var ph: String = f.phase_name()
	if ph == "prism":
		return Color.from_hsv(fmod(float(tick) / 120.0, 1.0), 0.7, 1.0)
	if Colors.has_color(ph):
		return Colors.rgb(ph)
	return Color("b8b8c0")


# ---------------------------------------------------------------------------------------------------- the hall

static func paint_hall(m, c: CanvasItem, g) -> void:
	var view: Vector2 = m.VIEW
	var sky: Dictionary = m.art.sky
	c.draw_texture(m._texture(sky.file), Vector2(-roundf(m.eye_cam.x * float(sky.slide)), -float(sky.rise) - roundf(m.eye_cam.y * 0.1)), Color(0.55, 0.55, 0.62))
	var ground: float = m._screen(0.0, g.ground).y
	_arcade(m, c, ground, 0.25, 74.0, 118.0, Color("1d1d24"))
	_arcade(m, c, ground, 0.5, 112.0, 86.0, Color("24242b"))
	_road(m, c, g, ground)
	var f = g.finale
	if f != null and f.keeper != null:
		_window(m, c, g, f)
	var x := HALL_X
	while x <= HALL_END:
		_pillar(m, c, x, ground)
		if x + 90.0 < HALL_END and absf(x + 90.0 - 1260.0) > 70.0:
			_banner(m, c, x + 90.0, ground)
		x += 180.0
	if f != null and f.keeper != null:
		_cairn(m, c, g, f)
	_floor(m, c, g, ground)
	# the keeper is drawn with the stage: the actors' layer's shader lifts flat shapes to white (main.gd SHEEN_SHADER)
	if f != null and f.keeper != null:
		keeper(m, c, f.keeper)
	c.draw_rect(Rect2(0, 0, view.x, 14), Color(0, 0, 0, 0.35))


## A far run of pointed arches, some of them broken: the palace behind the hall.
static func _arcade(m, c: CanvasItem, ground: float, slide: float, gap: float, tall: float, col: Color) -> void:
	var off := fposmod(-m.eye_cam.x * slide, gap)
	var first := int(floor(m.eye_cam.x * slide / gap))
	for i in range(-1, int(m.VIEW.x / gap) + 2):
		var x := roundf(off + float(i) * gap)
		var n := first + i
		var h := tall - float(posmod(n * 37, 29))
		var w := gap * 0.18
		var top := ground - h
		c.draw_rect(Rect2(x, top, w, h), col)
		if posmod(n, 4) == 1:
			# a broken one: a stub of the arch and nothing after it
			c.draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + w * 0.5, top - 7.0), Vector2(x + w, top - 2.0)]), col)
			continue
		# a pointed arch to the next pier: two curves that meet at the peak
		var from := x + w
		var span := gap - w
		var rise := span * 0.6
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for k in 7:
			var u := float(k) / 6.0
			var y := top + 3.0 - rise * sin(u * PI * 0.5)
			left.append(Vector2(from + span * 0.5 * u * u, y))
			right.append(Vector2(from + span - span * 0.5 * u * u, y))
		c.draw_polyline(left, col, 5.0)
		c.draw_polyline(right, col, 5.0)


## The road in: stumps of columns and fallen stone.
static func _road(m, c: CanvasItem, _g, ground: float) -> void:
	for i in 9:
		var wx := 40.0 + float(i) * 68.0
		var x: float = m._screen(wx, 0.0).x
		if x < -30.0 or x > m.VIEW.x + 30.0:
			continue
		var h := 12.0 + float(posmod(i * 53, 47))
		c.draw_rect(Rect2(x, ground - h, 12, h), STONE)
		c.draw_rect(Rect2(x, ground - h, 2, h), STONE_LIT)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, ground - h), Vector2(x + 4, ground - h - 5), Vector2(x + 7, ground - h - 1), Vector2(x + 12, ground - h - 4), Vector2(x + 12, ground - h)]), STONE)
		c.draw_rect(Rect2(x - 2, ground - 4, 16, 4), STONE_LIT)
		c.draw_rect(Rect2(x + 22 + (i % 3) * 7, ground - 5, 9, 5), STONE_DARK)
		c.draw_rect(Rect2(x + 22 + (i % 3) * 7, ground - 5, 9, 1), STONE_LIT)


static func _pillar(m, c: CanvasItem, wx: float, ground: float) -> void:
	var x: float = m._screen(wx, 0.0).x
	if x < -30.0 or x > m.VIEW.x + 30.0:
		return
	c.draw_rect(Rect2(x - 11, 0, 22, ground), STONE)
	c.draw_rect(Rect2(x - 11, 0, 3, ground), STONE_LIT)
	c.draw_rect(Rect2(x + 6, 0, 5, ground), STONE_DARK)
	c.draw_line(Vector2(x - 2, 0), Vector2(x - 2, ground), STONE_DARK, 1.0)
	for y: float in [ground - 96.0, ground - 8.0]:
		c.draw_rect(Rect2(x - 15, y, 30, 5), STONE_LIT)
		c.draw_rect(Rect2(x - 13, y + 5, 26, 3), STONE_DARK)
		c.draw_rect(Rect2(x - 15, y, 30, 1), EDGE)


## A long torn cloth between the pillars, stirring a little.
static func _banner(m, c: CanvasItem, wx: float, ground: float) -> void:
	var x: float = m._screen(wx, 0.0).x
	if x < -30.0 or x > m.VIEW.x + 30.0:
		return
	var sway := sin(float(m.tick) / 70.0 + wx) * 2.0
	var top := ground - 150.0
	var pts := PackedVector2Array([Vector2(x - 9, top), Vector2(x + 9, top), Vector2(x + 9 + sway, ground - 62.0), Vector2(x + 3 + sway, ground - 72.0),
		Vector2(x - 2 + sway, ground - 56.0), Vector2(x - 9 + sway, ground - 66.0)])
	c.draw_colored_polygon(pts, Color("34343b"))
	c.draw_line(Vector2(x - 9, top), Vector2(x - 9 + sway, ground - 66.0), Color("4a4a52"), 1.0)
	c.draw_arc(Vector2(x + sway * 0.5, ground - 104.0), 4.0, 0.0, TAU, 10, Color("5c5c66"), 1.0)
	c.draw_rect(Rect2(x - 12, top - 2, 24, 3), EDGE)


## The window over the keeper's seat, a petal to each of the twelve colors. It is dark glass until she lets a color go: that
## petal lights and stays lit.
static func _window(m, c: CanvasItem, g, f) -> void:
	var mid: Vector2 = m._screen(f.keeper.home, g.ground - 128.0)
	if mid.x < -60.0 or mid.x > m.VIEW.x + 60.0:
		return
	c.draw_circle(mid, 42.0, STONE)
	c.draw_circle(mid, 37.0, INK)
	var ids := Colors.ids()
	for i in ids.size():
		var id: String = ids[i]
		var a := float(i) / ids.size() * TAU - PI / 2.0
		var lit: bool = f.released.has(id) or (f.mode == "ended" and f.ending != "keeper" and f.kit.has(id))
		var glass := Color(Colors.rgb(id), 0.95) if lit else Color("22222a")
		var pts := PackedVector2Array([mid + Vector2.from_angle(a) * 8.0, mid + Vector2.from_angle(a - 0.21) * 29.0,
			mid + Vector2.from_angle(a) * 36.0, mid + Vector2.from_angle(a + 0.21) * 29.0])
		c.draw_colored_polygon(pts, glass)
		pts.append(pts[0])
		c.draw_polyline(pts, STONE_LIT, 1.0)
		if lit:
			c.draw_circle(mid + Vector2.from_angle(a) * 25.0, 9.0, Color(Colors.rgb(id), 0.16))
	c.draw_circle(mid, 7.0, STONE_LIT)
	c.draw_circle(mid, 4.0, BONE if f.released.size() >= ids.size() else INK)
	c.draw_arc(mid, 39.0, 0.0, TAU, 40, EDGE, 1.0)


## The seat of stacked stones and the hoard on it, one shard to a color she brought. It thins as her colors leave her, and when
## she keeps them it burns on.
static func _cairn(m, c: CanvasItem, g, f) -> void:
	var seat: Vector2 = m._screen(f.keeper.home + 46.0, g.ground)
	if seat.x < -60.0 or seat.x > m.VIEW.x + 60.0:
		return
	for row: Array in [[64.0, 0.0, 9.0], [48.0, 9.0, 9.0], [32.0, 18.0, 8.0]]:
		var w: float = row[0]
		var top: float = seat.y - float(row[1]) - float(row[2])
		c.draw_rect(Rect2(seat.x - w / 2.0, top, w, row[2]), STONE)
		c.draw_rect(Rect2(seat.x - w / 2.0, top, w, 1), EDGE)
		for j in int(w / 16.0):
			c.draw_line(Vector2(seat.x - w / 2.0 + 8.0 + j * 16.0, top + 1.0), Vector2(seat.x - w / 2.0 + 8.0 + j * 16.0, top + float(row[2])), STONE_DARK, 1.0)
	var kit := kit_of(g)
	for i in kit.size():
		var id: String = kit[i]
		if f.released.has(id):
			continue
		var col := Colors.rgb(id)
		var h := 9.0 + float((i * 7) % 11)
		var lean := float((i * 5) % 7) - 3.0
		var x := roundf(seat.x + float(i) * 4.0 - float(kit.size()) * 2.0)
		var base := seat.y - 26.0
		var pulse := 0.75 + 0.25 * sin(float(m.tick) / 18.0 + float(i))
		c.draw_circle(Vector2(x + 2.0, base - h * 0.5), 6.0, Color(col, 0.07 * pulse))
		c.draw_colored_polygon(PackedVector2Array([Vector2(x - 1, base), Vector2(x + lean, base - h), Vector2(x + 4, base - h * 0.55), Vector2(x + 4, base)]), Color(col, pulse))
		c.draw_line(Vector2(x - 1, base), Vector2(x + lean, base - h), Color(col.lightened(0.6), pulse), 1.0)


static func _floor(m, c: CanvasItem, g, ground: float) -> void:
	var view: Vector2 = m.VIEW
	c.draw_rect(Rect2(0, ground, view.x, view.y - ground + 40.0), STONE_DARK)
	c.draw_rect(Rect2(0, ground, view.x, 1), EDGE)
	c.draw_rect(Rect2(0, ground + 1, view.x, 7), STONE)
	var off: float = fposmod(-m.eye_cam.x, 32.0)
	for i in range(-1, int(view.x / 32.0) + 2):
		var x := roundf(off + float(i) * 32.0)
		c.draw_line(Vector2(x, ground + 1), Vector2(x, ground + 8), STONE_DARK, 1.0)
		c.draw_line(Vector2(x + 16, ground + 9), Vector2(x + 16, ground + 18), INK, 1.0)
	c.draw_line(Vector2(0, ground + 8), Vector2(view.x, ground + 8), INK, 1.0)
	c.draw_line(Vector2(0, ground + 19), Vector2(view.x, ground + 19), INK, 1.0)
	for p: Rect2 in g.platforms:
		var at: Vector2 = m._screen(p.position.x, p.position.y)
		var w := p.size.x
		c.draw_rect(Rect2(at.x, at.y, w, 6), STONE_LIT)
		c.draw_rect(Rect2(at.x, at.y, w, 1), BONE)
		for s: float in [6.0, w - 14.0]:
			c.draw_colored_polygon(PackedVector2Array([Vector2(at.x + s, at.y + 6), Vector2(at.x + s + 8, at.y + 6), Vector2(at.x + s + 4, at.y + 15)]), STONE)


# ---------------------------------------------------------------------------------------------------- the keeper

## Where the glaive's butt and blade are (from the feet, facing right), for the pose it is in.
static func _glaive(f) -> Array:
	var blow := String(f.spec.get("name", "sweep"))
	var w := clampf(float(f.t) / maxf(float(f.spec.get("windup", 46)) * 0.6, 1.0), 0.0, 1.0)
	var rest := [Vector2(14, -4), Vector2(24, -96)]
	match f.state:
		"windup", "again":
			var held: Array
			match blow:
				"slam": held = [Vector2(6, -46), Vector2(-4, -126)]
				"lash": held = [Vector2(16, -30), Vector2(-20, -80)]
				"sunder": held = [Vector2(4, -62), Vector2(-46, -112)]
				_: held = [Vector2(20, -40), Vector2(-50, -52)]
			return [(rest[0] as Vector2).lerp(held[0], w), (rest[1] as Vector2).lerp(held[1], w)]
		"strike":
			var r := float(f.spec.get("reach", 72.0))
			match blow:
				"slam": return [Vector2(4, -50), Vector2(52, -2)]
				"lash": return [Vector2(-10, -44), Vector2(r, -40)]
				"sunder": return [Vector2(2, -60), Vector2(r, -8)]
				_: return [Vector2(-6, -40), Vector2(r, -34)]
		"recover":
			return [Vector2(2, -40), Vector2(58, -6)]
		"stagger":
			return [Vector2(-16, -10), Vector2(46, -3)]
		"stand":
			return [Vector2(-10, -3), Vector2(58, -3)]
	return rest


static func keeper(m, c: CanvasItem, f) -> void:
	var g = m.game
	var fin = g.finale
	if fin == null or f.state == "gone":
		return
	var at: Vector2 = m._screen(f.x, f.y)
	if at.x < -140.0 or at.x > m.VIEW.x + 140.0:
		return
	var d := float(f.facing)
	var t: int = m.tick
	# the releasing: once the last color has gone it shuts its eyes, smiles and fades
	var smiling: bool = fin.mode == "release" and fin.queue.is_empty()
	var a := 1.0
	if smiling:
		a = clampf(1.0 - float(fin.leave_t - fin.SMILE) / float(fin.FADE), 0.0, 1.0)
	var col := wielded(fin, t)
	if smiling:
		col = Color("ffe9a8")
	var rim := Color(EDGE.lerp(col, 0.35), a)
	if f.flash > 6:
		rim = Color(1, 1, 1, a)
	var ink := Color(INK, a)
	# kept: it comes apart from the cut (the Sim counts it dead only as the ending is named)
	if fin.mode == "keep" or f.state == "dead":
		_crumble(c, at, float(fin.t) if fin.mode == "keep" else 999.0, kit_of(g), ink, rim)
		return
	var bow := 0.0
	if f.state == "stagger":
		bow = 12.0 + sin(float(f.t) * 0.5) * 1.5
	elif f.state == "stand":
		bow = 5.0
	elif f.state == "strike" or f.state == "recover":
		bow = 7.0
	var breath := roundf(sin(float(t) / 24.0))
	var sh := Vector2(at.x + d * bow, at.y - 66.0 + bow * 0.6 + breath)
	# a soft halo of what it holds
	if f.state != "stand":
		c.draw_circle(Vector2(at.x, at.y - 50.0), 40.0, Color(col, 0.05 * a))
	# the mantle, trailing behind
	var back := PackedVector2Array([sh + Vector2(-d * 14, -2), Vector2(at.x - d * 36 + sin(float(t) / 30.0) * 2.0, at.y - 2.0), Vector2(at.x - d * 6, at.y), sh + Vector2(d * 4, 0)])
	c.draw_colored_polygon(back, Color(STONE_DARK, a))
	c.draw_line(back[0], back[1], Color(rim, rim.a * 0.6), 1.0)
	# the robe
	var robe := PackedVector2Array([sh + Vector2(-15, 0), sh + Vector2(15, 0), Vector2(at.x + 21, at.y), Vector2(at.x + 8, at.y - 5), Vector2(at.x, at.y),
		Vector2(at.x - 9, at.y - 5), Vector2(at.x - 21, at.y)])
	c.draw_colored_polygon(robe, ink)
	robe.append(robe[0])
	c.draw_polyline(robe, rim, 1.0)
	# stripes of the hoarded colors down its front
	var kit := kit_of(g)
	for i in kit.size():
		var x := (float(i) - float(kit.size() - 1) / 2.0) * 2.0
		var gone: bool = fin.released.has(kit[i])
		c.draw_line(Vector2(sh.x + x, sh.y + 16.0), Vector2(at.x + x * 1.7, at.y - 8.0), Color(Colors.rgb(String(kit[i])), (0.2 if gone else 0.6) * a), 1.0)
	# shoulders and the heart
	c.draw_colored_polygon(PackedVector2Array([sh + Vector2(-22, 6), sh + Vector2(-16, -8), sh + Vector2(0, -3), sh + Vector2(16, -8), sh + Vector2(22, 6), sh + Vector2(0, 12)]), Color(STONE, a))
	c.draw_polyline(PackedVector2Array([sh + Vector2(-22, 6), sh + Vector2(-16, -8), sh + Vector2(0, -3), sh + Vector2(16, -8), sh + Vector2(22, 6)]), rim, 1.0)
	var heart := sh + Vector2(d * 2, 8)
	c.draw_circle(heart, 7.0, Color(col, 0.18 * a))
	c.draw_colored_polygon(PackedVector2Array([heart + Vector2(0, -5), heart + Vector2(4, 0), heart + Vector2(0, 5), heart + Vector2(-4, 0)]), Color(col, a))
	# the head: a pale mask under a crown of shards
	var head := sh + Vector2(d * (2.0 + bow * 0.5), -16.0 + bow * 0.7)
	c.draw_circle(head, 9.0, ink)
	c.draw_colored_polygon(PackedVector2Array([head + Vector2(-5 + d * 2, -5), head + Vector2(5 + d * 2, -5), head + Vector2(4 + d * 2, 3), head + Vector2(d * 2, 8), head + Vector2(-4 + d * 2, 3)]), Color(BONE, a))
	var face := head + Vector2(d * 2, 0)
	if smiling or f.state == "stand" and fin.mode == "release":
		for s: float in [-2.5, 2.5]:
			c.draw_polyline(PackedVector2Array([face + Vector2(s - 1.5, -1), face + Vector2(s, -2), face + Vector2(s + 1.5, -1)]), ink, 1.0)
		c.draw_polyline(PackedVector2Array([face + Vector2(-2.5, 2), face + Vector2(0, 3.5), face + Vector2(2.5, 2)]), ink, 1.0)
	else:
		for s: float in [-2.5, 2.5]:
			c.draw_rect(Rect2(face.x + s - 1.0, face.y - 2.0, 2, 2), ink)
		c.draw_line(face + Vector2(-2, 3), face + Vector2(2, 3), ink, 1.0)
	for i in 5:
		var x := -8.0 + i * 4.0
		var h := 7.0 + (4.0 if i == 2 else (2.0 if i % 2 == 0 else 0.0))
		var shard := col
		if fin.phase_name() == "gray" and not kit.is_empty():
			shard = Color("8a8a94")
		c.draw_colored_polygon(PackedVector2Array([head + Vector2(x - 2, -7), head + Vector2(x, -7 - h), head + Vector2(x + 2, -7)]), Color(shard, a))
	# the glaive and the two hands on it
	var pose := _glaive(f)
	var butt := at + Vector2((pose[0] as Vector2).x * d, (pose[0] as Vector2).y)
	var tip := at + Vector2((pose[1] as Vector2).x * d, (pose[1] as Vector2).y)
	var along := (tip - butt).normalized()
	var side := Vector2(-along.y, along.x) * d
	var neck := tip - along * 16.0
	c.draw_line(butt, neck, ink, 4.0)
	c.draw_line(butt, neck, rim, 1.0)
	var blade := PackedVector2Array([neck - side * 2.0, neck - side * 9.0 + along * 6.0, tip, neck + side * 4.0 + along * 7.0])
	c.draw_colored_polygon(blade, ink)
	blade.append(blade[0])
	c.draw_polyline(blade, rim, 1.0)
	c.draw_line(neck, tip, Color(col, a), 1.0)
	if f.state == "windup" or f.state == "again":
		var ready := clampf(float(f.t) / maxf(float(f.spec.get("windup", 46)), 1.0), 0.0, 1.0)
		c.draw_circle(neck + along * 6.0, 5.0 + 6.0 * ready, Color(col, 0.22 * ready))
	if f.state != "stand":
		for k: float in [0.3, 0.55]:
			var hand := butt.lerp(neck, k)
			c.draw_line(sh + Vector2(-d * 6.0 if k < 0.4 else d * 10.0, 3.0), hand, ink, 5.0)
			c.draw_line(sh + Vector2(-d * 6.0 if k < 0.4 else d * 10.0, 3.0), hand, Color(rim, rim.a * 0.7), 1.0)
			c.draw_circle(hand, 2.5, Color(BONE, a))
	else:
		# its arms down at its sides
		for s: float in [-1.0, 1.0]:
			var hand := Vector2(sh.x + s * 17.0, sh.y + 34.0)
			c.draw_line(sh + Vector2(s * 15.0, 4.0), hand, rim, 1.0)
			c.draw_circle(hand, 2.5, Color(BONE, a))
	if f.state == "strike":
		_swing(c, at, f, col, d)
	if f.frozen > 0:
		var ice: float = 0.4 if f.frozen > 30 else 0.4 * f.frozen / 30.0
		c.draw_rect(Rect2(at.x - 22.0, at.y - 92.0, 44.0, 92.0), Color(0.3, 0.55, 1.0, ice))
		c.draw_rect(Rect2(at.x - 22.0, at.y - 92.0, 44.0, 1.0), Color(0.85, 0.95, 1.0, ice + 0.3))


## What the blow leaves in the air, out to its reach.
static func _swing(c: CanvasItem, at: Vector2, f, col: Color, d: float) -> void:
	var blow := String(f.spec.get("name", "sweep"))
	var r := float(f.spec.get("reach", 72.0))
	var fade := clampf(1.0 - float(f.t) / maxf(float(f.spec.get("active", 6)) + 2.0, 1.0), 0.25, 1.0)
	var lit := Color(col.lightened(0.35), fade)
	var from := 0.0 if d > 0.0 else PI
	match blow:
		"slam":
			# a wave along the floor
			for i in int(r / 13.0):
				var x := at.x + d * (20.0 + i * 13.0)
				var h := 14.0 - i * 1.1
				c.draw_colored_polygon(PackedVector2Array([Vector2(x - 5, at.y), Vector2(x, at.y - h), Vector2(x + 5, at.y)]), Color(lit, fade * 0.85))
		"lash":
			var prev := Vector2(at.x + d * 8.0, at.y - 46.0)
			for k in 8:
				var p := Vector2(at.x + d * (8.0 + (r - 8.0) * float(k + 1) / 8.0), at.y - 40.0 + sin(float(k) * 1.4 + float(f.t)) * 5.0)
				c.draw_line(prev, p, lit, 2.0)
				prev = p
		"sunder":
			c.draw_arc(at + Vector2(0, -44.0), r - 8.0, from - d * 1.5, from + d * 0.6, 20, lit, 5.0)
			c.draw_arc(at + Vector2(0, -44.0), r - 16.0, from - d * 1.2, from + d * 0.5, 16, Color(lit, fade * 0.5), 2.0)
		_:
			c.draw_arc(at + Vector2(0, -38.0), r - 6.0, from - d * 0.7, from + d * 0.35, 16, lit, 3.0)


## Kept: it comes apart into shards of what it held.
static func _crumble(c: CanvasItem, at: Vector2, t: float, kit: Array, ink: Color, rim: Color) -> void:
	var fall := clampf(t / 90.0, 0.0, 1.0)
	var h := lerpf(64.0, 8.0, fall)
	var pile := PackedVector2Array([Vector2(at.x - 22 - 10 * fall, at.y), Vector2(at.x - 12, at.y - h), Vector2(at.x + 3, at.y - h * 0.8), Vector2(at.x + 13, at.y - h), Vector2(at.x + 22 + 10 * fall, at.y)])
	c.draw_colored_polygon(pile, ink)
	pile.append(pile[0])
	c.draw_polyline(pile, rim, 1.0)
	for i in 24:
		var col: Color = BONE if kit.is_empty() else Colors.rgb(String(kit[i % kit.size()]))
		var sx := at.x + (float((i * 37) % 48) - 24.0) * (0.5 + fall)
		var start := at.y - 20.0 - float((i * 23) % 70)
		var y := minf(start + t * t * (0.006 + 0.001 * (i % 5)), at.y - 1.0 - (i % 3))
		c.draw_rect(Rect2(roundf(sx), roundf(y), 2, 3), col)


# ---------------------------------------------------------------------------------------------------- the last picture

## Under the words: the land as this ending leaves it. `a` fades it in.
static func vignette(m, c: CanvasItem, id: String, kit: Array, t: int, a: float) -> void:
	if a <= 0.0:
		return
	var w: float = m.VIEW.x
	var h: float = m.VIEW.y
	var dark: bool = id == "keeper" or id == "ash"
	var cols: Array = []
	for k in kit:
		cols.append(Colors.rgb(String(k)))
	for layer in 2:
		var pts := PackedVector2Array([Vector2(0, h)])
		var ys: Array = []
		for i in 25:
			var y := h - (44.0 if layer == 0 else 24.0) - 9.0 * sin(float(i) * (0.55 + layer * 0.35) + layer * 2.0)
			ys.append(y)
			pts.append(Vector2(w * i / 24.0, y))
		pts.append(Vector2(w, h))
		var base := (Color("24242a") if layer == 0 else Color("141418")) if dark else (Color("b4b0a4") if layer == 0 else Color("8a877e"))
		c.draw_colored_polygon(pts, Color(base, a))
		if id == "keeper" or cols.is_empty():
			continue
		# the colors that are home lie on the land: all of it in the full bloom, patches otherwise
		for i in 24:
			if id != "bloom" and (i + layer * 5) % (3 if id == "dawn" else 8) != 0:
				continue
			var col: Color = cols[(i / 2 + layer * 4) % cols.size()]
			c.draw_colored_polygon(PackedVector2Array([Vector2(w * i / 24.0, ys[i]), Vector2(w * (i + 1) / 24.0, ys[i + 1]),
				Vector2(w * (i + 1) / 24.0, ys[i + 1] + 7.0), Vector2(w * i / 24.0, ys[i] + 7.0)]), Color(col, a * 0.75))
	if id == "keeper":
		_throne(c, Vector2(w * 0.5, h - 6.0), cols, t, a)
		return
	# flowers in the near ground
	var n: int = {"bloom": 70, "dawn": 26, "ash": 3}.get(id, 0)
	for i in n:
		if cols.is_empty():
			break
		var x := roundf(fposmod(float(i) * 61.0 + 17.0, w))
		var y := h - 3.0 - float((i * 13) % 17)
		var col: Color = cols[i % cols.size()]
		var sway := roundf(sin(float(t) / 40.0 + i))
		c.draw_line(Vector2(x, y), Vector2(x + sway, y - 4), Color(0.2, 0.22, 0.18, a), 1.0)
		c.draw_rect(Rect2(x + sway - 1, y - 6, 3, 2), Color(col, a))
	# her, on the rise, her back to the hall
	var p := Vector2(w * 0.2, h - 28.0)
	var ink := Color(0.07, 0.06, 0.08, a)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 8), p + Vector2(-2, -8), p + Vector2(2, -8), p + Vector2(5, 8)]), ink)
	c.draw_circle(p + Vector2(0, -11), 3.0, ink)
	var scarf := PackedVector2Array()
	for i in 8:
		scarf.append(p + Vector2(-1.0 - i * 3.0, -7.0 + sin(float(t) / 14.0 - i * 0.8) * 1.5))
	c.draw_polyline(scarf, Color(BONE, a), 2.0)
	if id == "ash":
		for i in 40:
			var x := fposmod(float(i) * 97.0 + sin(float(t) / 60.0 + i) * 6.0, w)
			var y := fposmod(float(i) * 41.0 + float(t) * 0.3, h)
			c.draw_rect(Rect2(roundf(x), roundf(y), 1, 1), Color(0.7, 0.7, 0.74, a * 0.6))


## Kept: she sits where it sat, every color heaped round her.
static func _throne(c: CanvasItem, at: Vector2, cols: Array, t: int, a: float) -> void:
	for i in cols.size():
		var x := at.x + (float(i) - float(cols.size() - 1) / 2.0) * 7.0
		var hh := 26.0 - absf(float(i) - float(cols.size() - 1) / 2.0) * 3.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(x - 4, at.y), Vector2(x, at.y - maxf(hh, 6.0)), Vector2(x + 4, at.y)]),
			Color(cols[i] as Color, a * (0.7 + 0.3 * sin(float(t) / 30.0 + i))))
	var p := at + Vector2(0, -22)
	var ink := Color(0.02, 0.02, 0.03, a)
	c.draw_circle(p + Vector2(0, -8), 22.0, Color(1.0, 0.91, 0.66, a * 0.08))
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 4), p + Vector2(-3, -12), p + Vector2(3, -12), p + Vector2(9, 4)]), ink)
	c.draw_circle(p + Vector2(0, -15), 4.0, ink)
	for i in 5:
		var col: Color = Color("ffe9a8") if cols.is_empty() else cols[i % cols.size()]
		c.draw_rect(Rect2(p.x - 5 + i * 2.5, p.y - 22 - (2 if i == 2 else 0), 2, 3), Color(col, a))
