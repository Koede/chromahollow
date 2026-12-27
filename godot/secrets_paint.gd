extends RefCounted
## How the reopening secrets look (secrets.gd): each before and after it opens, the few specks of its color that gather at
## one she could open now, and the things that have gone home to Gray Hollow. Drawn in code over the level's picture and
## under the actors. `m` is the Main node (`_screen`, the tick, the shapes setting); `gray` is true when the village has lost
## its colors (the ending in which she kept them), and then these are gray as well.

const Colors := preload("res://colors.gd")

const DARK := Color("0e0e10")
const LINE := Color("2a2626")
const PALE := Color("c9c6bf")
const DOOR := Color("e5453a")
const DOOR_DARK := Color("6e1712")
const WATER := Color("4a8fe0")
const ICE := Color("bfe0ff")
const WARM := Color("ffc15a")
const FLAME := Color("ffe9a8")
const WOOD := Color("4a3326")

const HOLE := Color("020203")
const EMBER := Color("ff8a2a")
const IRON := Color("8f8f98")
const VIOLET := Color("b06be0")
const INK := Color("1c0a0c")

const RISE := 110         # frames what she found stays in sight before it goes home
const PLAY := 380         # frames the shadow play runs
const NEAR := 130.0       # how near she is before the mark of its color shows


static func paint(m, c: CanvasItem, g, gray: bool) -> void:
	for s: Dictionary in g.secrets.here:
		var o: Vector2 = m._screen(s.x, s.floor)
		if o.x > -120.0 and o.x < m.VIEW.x + 120.0:
			match String(s.art):
				"door":
					_door(m, c, o, s, gray)
				"ice":
					_ice(m, c, o, s, gray)
				"window":
					_window(m, c, o, s, gray)
				"brazier":
					_brazier(m, c, o, s, g)
				"cairn":
					_cairn(c, o, s)
				"playbill":
					_playbill(m, c, o, s, g)
				"infirmary":
					_infirmary(m, c, o, s)
			if g.secrets.openable(s):
				_specks(m, c, o + Vector2(0.0, -18.0), s.needs[0], absf(g.iris.x - s.x) < NEAR, gray)
	if g.hub != null:
		for s: Dictionary in g.secrets.calls:   # the color to wear, at the way back to a world with something new in it
			_specks(m, c, m._screen(s.x, s.floor - 20.0), s.world, absf(g.iris.x - s.x) < NEAR, gray)
		_home(m, c, g, gray)


static func _tone(col: Color, gray: bool) -> Color:
	if not gray:
		return col
	var l := col.get_luminance()
	return Color(l, l, l, col.a)


static func _px(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color, gray: bool) -> void:
	c.draw_rect(Rect2(roundf(x), roundf(y), w, h), _tone(col, gray))


## A few specks of the color, drifting in toward the spot; with the shapes on, its shape over them once she is near.
static func _specks(m, c: CanvasItem, at: Vector2, color: String, near: bool, gray: bool) -> void:
	var col := Colors.rgb(color)
	for i in 5:
		var u := fposmod(float(m.tick) * 0.5 + float(i) * 23.0, 115.0) / 115.0
		var a := float(i) * 2.4 + u * 1.3
		var r := 26.0 * (1.0 - u) + 2.0
		_px(c, at.x + cos(a) * r, at.y + sin(a) * r * 0.6, 1, 1, Color(col, sin(u * PI)), gray)
	if near and m.shapes:
		m._shape(c, at + Vector2(0.0, -24.0), color)


## What she found lifts out of its place and is gone: how high it is by now, and how much of it is still there.
static func _lift(s: Dictionary) -> float:
	return clampf(float(s.t) / RISE, 0.0, 1.0) * 22.0


static func _fade(s: Dictionary) -> float:
	return clampf((1.0 - float(s.t) / RISE) / 0.4, 0.0, 1.0)


static func _glow(m, c: CanvasItem, at: Vector2, col: Color, strength: float, gray: bool, size := 5) -> void:
	var a := strength * (0.9 + 0.1 * sin(float(m.tick) / 9.0) * sin(float(m.tick) / 23.0))
	for r in 3:
		var w := float(size + r * 7)
		_px(c, at.x - w, at.y - w * 0.8, w * 2.0, w * 1.6, Color(col, a / 3.0), gray)


static func _fire(m, c: CanvasItem, at: Vector2, u: float) -> void:
	for i in 5:
		var h := roundf((3.0 + 5.0 * absf(sin(float(m.tick) / 7.0 + float(i) * 1.9))) * u * (1.0 if i == 2 else 0.7))
		_px(c, at.x - 3 + i, at.y - h, 1, h, EMBER if i % 2 == 0 else WARM, false)
	_px(c, at.x - 1, at.y - 2, 2, 2, FLAME, false)


# ---------------------------------------------------------------- Gray Hollow

## The first cottage's red door (its shut door is in the baked accents): it stands open on the dark, and what hung
## behind it is gone home.
static func _door(m, c: CanvasItem, o: Vector2, s: Dictionary, gray: bool) -> void:
	if not s.open:
		if gray:
			_px(c, o.x - 5, o.y - 16, 10, 16, DARK, gray)
			_px(c, o.x - 4, o.y - 15, 8, 15, DOOR, gray)
		return
	var u := clampf(float(s.t) / 16.0, 0.0, 1.0)
	_px(c, o.x - 5, o.y - 16, 10, 16, DARK, gray)
	var leaf := roundf(lerpf(8.0, 2.0, u))   # the leaf swings in, and is seen edge on
	_px(c, o.x - 4, o.y - 15, leaf, 15, DOOR.lerp(DOOR_DARK, u), gray)
	_px(c, o.x + 1, o.y - 13, 1, 2, PALE.darkened(0.4), gray)   # an empty hook
	if s.t < RISE:
		# the piece of the bell, lifting out of the dark before it goes
		_shard(c, Vector2(o.x + 1.0, o.y - 6.0 - _lift(s)), _fade(s), gray)


static func _shard(c: CanvasItem, at: Vector2, a: float, gray: bool) -> void:
	var widths := [2, 3, 5, 6, 8, 9]
	for r in widths.size():
		_px(c, at.x - 3, at.y - 6 + r, widths[r], 1, Color(PALE if r < 4 else PALE.darkened(0.35), a), gray)
	_px(c, at.x - 3, at.y - 6, 1, 6, Color(Color.WHITE, a), gray)


## A thread of water down the tower's wall. Frozen, it runs out over the lane's stones, and the ice shows the belfry as it
## was, with its bell.
static func _ice(m, c: CanvasItem, o: Vector2, s: Dictionary, gray: bool) -> void:
	var tall := 84
	if not s.open:
		for r in tall:
			if posmod(r - int(m.tick) / 2, 7) < 5:
				_px(c, o.x + 1, o.y - tall + r, 1, 1, Color(WATER, 0.55 + 0.35 * float(r) / tall), gray)
		_px(c, o.x - 5, o.y - 1, 8, 1, Color(WATER, 0.7), gray)
		return
	var u := clampf(float(s.t) / 40.0, 0.0, 1.0)
	for r in int(tall * u):
		var y := o.y - float(r)
		var w := 5.0 if r < 6 else 3.0 if r < 26 else 2.0
		_px(c, o.x + 3 - w, y - 1, w, 1, ICE if (r * 7) % 11 > 2 else ICE.darkened(0.25), gray)
	var wide := roundf(34.0 * u)
	var left := o.x + 2.0 - wide
	_px(c, left, o.y, wide, 1, Color.WHITE, gray)
	_px(c, left, o.y + 1, wide, 21, ICE.darkened(0.55), gray)
	if s.t < 40:
		return
	# the belfry upside down in the ice: its posts and its peak, and between them the bell, mouth up, on its yoke
	var mid := left + 17.0
	var stone := ICE.darkened(0.8)
	_px(c, mid - 12, o.y + 2, 24, 2, stone, gray)
	_px(c, mid - 11, o.y + 4, 22, 11, ICE.darkened(0.4), gray)
	_px(c, mid - 12, o.y + 4, 3, 11, stone, gray)
	_px(c, mid + 9, o.y + 4, 3, 11, stone, gray)
	for r in 6:
		_px(c, mid - 13 + r * 2, o.y + 15 + r, 26 - r * 4, 1, stone, gray)
	var sway := roundf(sin(float(m.tick) / 34.0))
	_px(c, mid - 1 + sway, o.y + 4, 2, 1, stone, gray)      # the clapper
	for r in 8:
		var w: int = [13, 11, 8, 7, 7, 6, 4, 2][r]
		_px(c, mid - floorf(w / 2.0) + (sway if r < 5 else 0.0), o.y + 5 + r, w, 1, Color.WHITE if r == 0 else ICE.lightened(0.3), gray)
	_px(c, mid - 5, o.y + 13, 10, 1, stone, gray)
	for i in 3:   # a glint going over it
		var gx := fposmod(float(m.tick) * 0.12 + float(i) * 3.0, 60.0)
		if gx < wide:
			_px(c, left + gx, o.y + 3 + i * 6, 1, 3, Color(1, 1, 1, 0.35), gray)


## The last house's low window. Dark; then lit, with a table behind it set for one.
static func _window(m, c: CanvasItem, o: Vector2, s: Dictionary, gray: bool) -> void:
	var x := o.x - 9.0
	var y := o.y - 19.0
	_px(c, x - 1, y - 1, 15, 12, LINE, gray)
	_px(c, x - 2, y + 11, 17, 1, PALE.darkened(0.45), gray)
	if not s.open:
		_px(c, x, y, 13, 10, DARK, gray)
		_px(c, x + 6, y, 1, 10, LINE, gray)
		return
	var u := clampf(float(s.t) / 50.0, 0.0, 1.0)
	var flick := 0.92 + 0.08 * sin(float(m.tick) / 9.0) * sin(float(m.tick) / 23.0)
	for r in 3:
		_px(c, x - 3 - r * 3, y - 3 - r * 3, 19 + r * 6, 16 + r * 6, Color(WARM, 0.07 * u * flick), gray)
	_px(c, x, y, 13, 10, DARK.lerp(Color("a8662c"), u * flick), gray)
	_px(c, x + 6, y, 6, 6, Color(WARM, 0.55 * u * flick), gray)
	_px(c, x + 1, y + 7, 11, 1, WOOD.darkened(0.3), gray)      # the table, one bowl on it, the candle
	_px(c, x + 2, y + 8, 1, 2, WOOD.darkened(0.3), gray)
	_px(c, x + 10, y + 8, 1, 2, WOOD.darkened(0.3), gray)
	_px(c, x + 3, y + 5, 4, 1, PALE, gray)
	_px(c, x + 4, y + 6, 2, 1, PALE.darkened(0.3), gray)
	_px(c, x + 9, y + 4, 1, 3, PALE, gray)
	if u > 0.1:
		_px(c, x + 9, y + 2 + (int(m.tick) / 11) % 2, 1, 2, FLAME, gray)


# ---------------------------------------------------------------- the Red Kingdom

## The shed's cold brazier (its picture is the open door's). Burning, it shows a pair of drumsticks hung on the back wall.
static func _brazier(m, c: CanvasItem, o: Vector2, s: Dictionary, g) -> void:
	if not s.open or not g.secrets.reachable(s):
		return
	var u := clampf(float(s.t) / 30.0, 0.0, 1.0)
	_glow(m, c, o + Vector2(2, -16), EMBER, 0.3 * u, false)
	_fire(m, c, o + Vector2(0, -11), u)
	if s.t < RISE:
		_sticks(c, o + Vector2(9, -26.0 - _lift(s) * 0.6), _fade(s) * u, false)
	else:
		_px(c, o.x + 6, o.y - 30, 1, 1, IRON, false)   # the two nails they hung from
		_px(c, o.x + 12, o.y - 30, 1, 1, IRON, false)


static func _sticks(c: CanvasItem, at: Vector2, a: float, gray: bool) -> void:
	for i in 8:
		_px(c, at.x - 4 + i, at.y - 4 + i, 1, 1, Color(PALE, a), gray)
		_px(c, at.x + 3 - i, at.y - 4 + i, 1, 1, Color(PALE.darkened(0.25), a), gray)
	_px(c, at.x - 5, at.y - 5, 2, 2, Color(Color.WHITE, a), gray)
	_px(c, at.x + 3, at.y - 5, 2, 2, Color(Color.WHITE, a), gray)


## The cairn in the same shed: broken, its stones lie about, and what was laid under it is free.
static func _cairn(c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	if not s.open:
		return
	_px(c, o.x - 3, o.y - 15, 9, 15, HOLE, false)
	for k: Array in [[-4, 2, 3], [0, 3, 4], [5, 2, 2]]:
		_px(c, o.x + k[0], o.y - k[1], k[2], k[1], Color("6a6a70"), false)
		_px(c, o.x + k[0], o.y - k[1], k[2], 1, IRON, false)
	if s.t < RISE:
		_spear(c, o + Vector2(1, -6.0 - _lift(s)), _fade(s), false)


## A spearhead whose point has been hammered flat.
static func _spear(c: CanvasItem, at: Vector2, a: float, gray: bool) -> void:
	for r: Array in [[-2, 4], [-3, 6], [-3, 6], [-3, 6], [-2, 5], [-2, 4], [-1, 3], [-1, 2]]:
		_px(c, at.x + r[0], at.y - 8, r[1], 1, Color(IRON, a), gray)
		_px(c, at.x + r[0], at.y - 8, 1, 1, Color(Color.WHITE, a), gray)
		at.y += 1.0
	_px(c, at.x - 1, at.y - 8, 2, 5, Color(WOOD.lightened(0.15), a), gray)


## The torn bill behind the field's door, and the straw dummy by it, there for one who has the color of shows. Once she has
## played to it the bill is whole, and a show in shadows runs, once, on a cloth over the door.
static func _playbill(m, c: CanvasItem, o: Vector2, s: Dictionary, g) -> void:
	if g.owns(s.needs[0]) or s.open:
		_dummy(m, c, m._screen(s.dummy, s.floor), s)
	if not s.open or not g.secrets.reachable(s):
		return
	_bill(c, o + Vector2(0, -24), false)
	if s.t < PLAY:
		_shadows(m, c, o + Vector2(0, -58), int(s.t))


static func _bill(c: CanvasItem, at: Vector2, gray: bool) -> void:
	_px(c, at.x - 7, at.y - 9, 14, 19, PALE, gray)
	_px(c, at.x - 5, at.y - 7, 10, 1, INK, gray)
	_px(c, at.x - 4, at.y - 5, 8, 8, DOOR_DARK, gray)      # two figures hand in hand
	_px(c, at.x - 3, at.y - 2, 2, 5, INK, gray)
	_px(c, at.x + 1, at.y - 4, 2, 7, INK, gray)
	_px(c, at.x - 1, at.y, 2, 1, INK, gray)
	_px(c, at.x - 5, at.y + 5, 10, 1, INK, gray)
	_px(c, at.x - 3, at.y + 7, 6, 1, INK, gray)


static func _dummy(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	var straw := Color("c79a4e")
	var lean := roundf(sin(float(s.straw) / 3.0) * float(s.straw) / 6.0)
	_px(c, o.x - 1, o.y - 14, 2, 14, WOOD, false)
	_px(c, o.x - 4, o.y - 1, 8, 1, WOOD.darkened(0.3), false)
	_px(c, o.x - 11 + lean, o.y - 29, 22, 2, WOOD, false)
	for i in 3:   # the ends of its sleeves
		_px(c, o.x - 12 + lean, o.y - 31 + i * 2, 2, 1, straw, false)
		_px(c, o.x + 10 + lean, o.y - 31 + i * 2, 2, 1, straw, false)
	for r in 18:
		var w := 9 if r < 14 else 7
		_px(c, o.x - floorf(w / 2.0) + lean * (1.0 - float(r) / 26.0), o.y - 31 + r, w, 1, straw if r % 5 != 4 else straw.darkened(0.45), false)
	_px(c, o.x - 3 + lean, o.y - 24, 6, 1, DOOR_DARK, false)
	_px(c, o.x - 4 + lean, o.y - 40, 8, 8, straw.lightened(0.2), false)
	_px(c, o.x - 4 + lean, o.y - 40, 8, 1, straw.darkened(0.35), false)
	_px(c, o.x - 2 + lean, o.y - 37, 1, 1, INK, false)
	_px(c, o.x + 1 + lean, o.y - 37, 1, 1, INK, false)
	_px(c, o.x - 2 + lean, o.y - 34, 4, 1, INK, false)


## The show: a tall one with a crown and a small one with a scarf. The crown comes off, and they take their bow together.
static func _shadows(m, c: CanvasItem, at: Vector2, t: int) -> void:
	var u := minf(clampf(float(t) / 24.0, 0.0, 1.0), clampf(float(PLAY - t) / 24.0, 0.0, 1.0))
	var h := roundf(38.0 * u)
	var top := at.y - 24.0
	_px(c, at.x - 38, top - 2, 76, 2, WOOD, false)
	_px(c, at.x - 36, top, 72, h, Color("e9c9a0"), false)
	_px(c, at.x - 24, top, 48, h, Color("f6dfb8"), false)
	_px(c, at.x - 36, top + h, 72, 1, DOOR_DARK, false)
	if u < 1.0:
		return
	var foot := top + 36.0
	var step := (t / 8) % 2
	var girl := at.x - 32.0 + clampf(float(t - 40) / 90.0, 0.0, 1.0) * 28.0
	var bow := 5.0 if t > 290 and t < 340 else 0.0
	# the tall one kneels as she comes, and the crown is down
	var down := clampf(float(t - 150) / 50.0, 0.0, 1.0)
	var tall := 24.0 - 7.0 * down + (7.0 if t > 250 else 0.0) - bow
	var kx := at.x + 13.0
	_px(c, kx - 4, foot - tall, 9, tall, INK, false)
	_px(c, kx - 6, foot - tall * 0.45, 13, tall * 0.45, INK, false)
	_px(c, kx - 3 - bow * 0.6, foot - tall - 5, 6, 5, INK, false)
	var cy := lerpf(foot - tall - 8.0, foot - 3.0, down)
	var cx := kx + 11.0 * down
	_px(c, cx - 3, cy + 1, 7, 2, INK, false)
	for i in 3:
		_px(c, cx - 3 + i * 3, cy - 1, 1, 2, INK, false)
	_px(c, girl - 2, foot - 13 + bow, 5, 13 - bow, INK, false)
	_px(c, girl - 3, foot - 6, 7, 6, INK, false)
	_px(c, girl - 2 + bow * 0.6, foot - 18 + bow, 5, 5, INK, false)
	if t < 130:
		_px(c, girl - 2 + step * 3, foot - 1, 2, 1, Color("f6dfb8"), false)
	for i in 8:   # her scarf
		_px(c, girl - 3 - i, foot - 12 + bow + roundf(sin(float(m.tick) / 8.0 + float(i) * 0.7)), 1, 2, DOOR_DARK, false)
	if t > 250:   # hand in hand
		_px(c, girl + 3, foot - 9 + bow, kx - girl - 6, 1, INK, false)


## Bare planks at the watch tower's foot. Open: a cot, a rolled bandage and a lamp, where someone was once made well.
static func _infirmary(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	if not s.open:
		return
	var u := clampf(float(s.t) / 24.0, 0.0, 1.0)
	var w := roundf(38.0 * u)
	var x := o.x + 21.0 - floorf(w / 2.0)
	_px(c, x - 1, o.y - 41, w + 2, 41, Color(VIOLET, 0.7 if s.t < 60 else 0.25), false)
	_px(c, x, o.y - 40, w, 40, Color("150a10"), false)
	if u < 1.0:
		return
	var l := o.x + 2.0
	_glow(m, c, Vector2(l + 28, o.y - 28), VIOLET, 0.3, false, 4)
	_px(c, l + 3, o.y - 9, 22, 2, PALE.darkened(0.5), false)      # the cot, its blanket turned down
	_px(c, l + 3, o.y - 12, 6, 3, PALE, false)
	_px(c, l + 9, o.y - 11, 16, 3, PALE.darkened(0.2), false)
	_px(c, l + 12, o.y - 11, 2, 3, DOOR, false)
	_px(c, l + 4, o.y - 7, 1, 7, WOOD, false)
	_px(c, l + 23, o.y - 7, 1, 7, WOOD, false)
	_px(c, l + 4, o.y - 27, 14, 1, WOOD, false)                    # a shelf: two jars and a roll
	_px(c, l + 5, o.y - 31, 3, 4, IRON.darkened(0.2), false)
	_px(c, l + 10, o.y - 30, 3, 3, VIOLET.darkened(0.3), false)
	_px(c, l + 14, o.y - 29, 4, 2, PALE, false)
	_px(c, l + 28, o.y - 40, 1, 8, IRON.darkened(0.4), false)
	if s.t < RISE:
		_ward_lamp(m, c, Vector2(l + 28, o.y - 32.0 - _lift(s) * 0.3), _fade(s), false)


static func _ward_lamp(m, c: CanvasItem, at: Vector2, a: float, gray: bool) -> void:
	_px(c, at.x - 1, at.y, 3, 1, Color(IRON, a), gray)
	_px(c, at.x - 2, at.y + 1, 5, 6, Color(VIOLET.darkened(0.25), a), gray)
	_px(c, at.x - 1, at.y + 2 + (int(m.tick) / 13) % 2, 3, 4, Color(Color("f0d8ff"), a), gray)
	_px(c, at.x - 2, at.y + 7, 5, 1, Color(IRON.darkened(0.3), a), gray)


# ---------------------------------------------------------------- what has gone home

static func _home(m, c: CanvasItem, g, gray: bool) -> void:
	var f: Dictionary = g.secrets.found
	if f.has("gray_door"):
		# the missing piece of the bell, leaning at the foot of the tower it fell from
		var at: Vector2 = m._screen(1246.0, g.ground)
		_shard(c, at, 1.0, gray)
	if f.has("red_brazier"):
		# a drum by the drummer's place, turned up to sit on, with the sticks across it
		var d: Vector2 = m._screen(1044.0, g.ground)
		_px(c, d.x - 7, d.y - 10, 14, 10, DOOR_DARK, gray)
		_px(c, d.x - 7, d.y - 11, 14, 2, PALE, gray)
		_px(c, d.x - 7, d.y - 2, 14, 1, PALE.darkened(0.4), gray)
		for i in 7:
			_px(c, d.x - 7 + i * 2, d.y - 9 + (i % 2) * 6, 1, 2, PALE.darkened(0.3), gray)
		var tap := 1.0 if g.frame % g.secrets.BEAT_GAP < 6 else 0.0
		for i in 9:
			_px(c, d.x - 4 + i, d.y - 12 - floorf(i / 3.0) - (tap if i > 3 else 0.0), 1, 1, Color.WHITE if i == 0 else PALE.darkened(0.15), gray)
			_px(c, d.x + 3 - i, d.y - 12 - floorf(i / 3.0), 1, 1, Color.WHITE if i == 0 else PALE.darkened(0.3), gray)
	if f.has("red_cairn"):
		# the smith's wall: two posts, a plank, and the one blade there that will not cut
		var w: Vector2 = m._screen(3022.0, g.ground)
		_px(c, w.x - 11, w.y - 28, 2, 28, WOOD.darkened(0.2), gray)
		_px(c, w.x + 9, w.y - 28, 2, 28, WOOD.darkened(0.2), gray)
		_px(c, w.x - 12, w.y - 27, 24, 15, WOOD, gray)
		_px(c, w.x - 12, w.y - 27, 24, 1, WOOD.lightened(0.25), gray)
		_px(c, w.x - 12, w.y - 20, 24, 1, WOOD.darkened(0.35), gray)
		_spear(c, w + Vector2(0, -17), 1.0, gray)
	if f.has("red_playbill"):
		_bill(c, m._screen(988.0, g.ground - 26.0), gray)
	if f.has("red_infirmary"):
		var l: Vector2 = m._screen(712.0, g.ground - 30.0)
		_glow(m, c, l + Vector2(0, 5), VIOLET, 0.35, gray, 4)
		_px(c, l.x - 6, l.y - 1, 7, 1, IRON.darkened(0.3), gray)
		_ward_lamp(m, c, l, 1.0, gray)
