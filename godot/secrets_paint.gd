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

const TOWER_X := 1240.0   # the bell tower, and the yoke in its belfry
const YOKE_Y := -162.0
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
				"lens":
					_lens(m, c, o, s)
				"moth":
					_moth(m, c, o, s)
				"view":
					_view(m, c, o, s, g)
				"garden":
					_garden(m, c, o, s)
				"choir":
					_choir(m, c, o, s)
				"chapel":
					_chapel(m, c, o, s)
				"gallery":
					_gallery(m, c, o, s, g)
				"rowboat":
					_rowboat(m, c, o, s)
				"nest":
					_nest_ledge(m, c, o, s)
				"can":
					_can_ring(m, c, o, s)
				"hatch":
					_hatch(m, c, o, s)
				"honey":
					_honey(c, o, s)
				"dome":
					_dome(m, c, o, s, g)
				"stage":
					_stage(m, c, o, s)
			if g.secrets.pointed(s):
				var at := o + Vector2(0.0, -52.0 if s.how == "resin" else -18.0)
				if s.has("lens"):
					at = m._screen(float(s.lens[0]), float(s.lens[1]))
				_specks(m, c, at, s.needs[0], absf(g.iris.x - s.x) < NEAR, gray)
				if s.has("mark"):
					_specks(m, c, m._screen(float(s.mark[0]), float(s.mark[1])), s.needs[0], absf(g.iris.x - s.x) < NEAR, gray)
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


## A few specks of the color, drifting in toward the spot; with the shapes on, its shape over them, in the color, once she is near.
static func _specks(m, c: CanvasItem, at: Vector2, color: String, near: bool, gray: bool) -> void:
	var col := Colors.rgb(color)
	for i in 5:
		var u := fposmod(float(m.tick) * 0.5 + float(i) * 23.0, 115.0) / 115.0
		var a := float(i) * 2.4 + u * 1.3
		var r := 26.0 * (1.0 - u) + 2.0
		_px(c, at.x + cos(a) * r, at.y + sin(a) * r * 0.6, 1, 1, Color(col, sin(u * PI)), gray)
	if near and m.shapes:
		m._shape(c, at + Vector2(0.0, -24.0), color, _tone(col, gray))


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


# ---------------------------------------------------------------- the Golden Sanctum

const GILT := Color("ffd84a")
const PLASTER := Color("3a2c12")
const BRONZE := Color("5a4a20")
const LEAF := Color("5fc76a")
const LIME := Color("b8f04a")
const AMBER := Color("e8962a")

## A dark lens over the floor that no lamp of the tower reaches. Lit, it shows the painting on the wall under it. The one
## in the Lenswalk has a hood beneath, so light from straight below does not reach its glass.
static func _lens(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	var at: Vector2 = m._screen(float(s.lens[0]), float(s.lens[1]))
	if s.open:
		var u := clampf(float(s.t) / 50.0, 0.0, 1.0)
		_panel(c, at + Vector2(0, 26), String(s.panel), u, int(m.tick))
		_glow(m, c, at, GILT, 0.35 * u, false, 5)
	_px(c, at.x - 1, at.y - 14, 2, 8, BRONZE, false)
	_px(c, at.x - 4, at.y - 6, 8, 12, BRONZE, false)
	_px(c, at.x - 6, at.y - 4, 12, 8, BRONZE, false)
	var glass := FLAME if s.open else Color("2a2210")
	_px(c, at.x - 3, at.y - 4, 6, 8, glass, false)
	_px(c, at.x - 4, at.y - 3, 8, 6, glass, false)
	_px(c, at.x - 2, at.y - 3, 2, 1, Color.WHITE if s.open else BRONZE.lightened(0.3), false)
	if not s.aims.has(6.0):
		_px(c, at.x - 7, at.y + 7, 14, 2, BRONZE.darkened(0.35), false)
		_px(c, at.x - 7, at.y + 5, 1, 2, BRONZE.darkened(0.35), false)
		_px(c, at.x + 6, at.y + 5, 1, 2, BRONZE.darkened(0.35), false)


static func _panel(c: CanvasItem, at: Vector2, what: String, u: float, tick: int) -> void:
	var x := at.x - 24.0
	var y := at.y - 13.0
	_px(c, x - 1, y - 1, 50, 28, Color(GILT.darkened(0.35), u), false)
	_px(c, x, y, 48, 26, Color(PLASTER, u), false)
	_px(c, x, y + 21, 48, 5, Color(BRONZE, u), false)
	var lit := func(px: float, py: float) -> void:
		_px(c, px - 2, py - 2, 5, 5, Color(GILT, 0.25 * u), false)
		_px(c, px, py, 1, 1, Color(FLAME if (tick / 9 + int(px)) % 5 > 0 else GILT, u), false)
	match what:
		"lamps":   # hands lifted to a row of lamps
			for i in 4:
				var px := x + 7.0 + i * 11.0
				_px(c, px, y + 4, 1, 17, Color(BRONZE, u), false)
				_painted(c, Vector2(px + 4, y + 21), 9 + i % 2, u)
				_px(c, px + 1, y + 11 - i % 2, 2, 1, Color(PALE, u), false)
				lit.call(px, y + 3.0)
		"road":   # a long file of people on a road that climbs
			for i in 48:
				_px(c, x + i, y + 21 - i / 6, 1, 1 + i / 6, Color(BRONZE, u), false)
			for i in 6:
				var px := x + 5.0 + i * 7.0
				_painted(c, Vector2(px, y + 21 - floorf((px - x) / 6.0)), 6 + (i * 5) % 4, u)
				if i % 2 == 1:
					lit.call(px + 2.0, y + 12.0 - floorf((px - x) / 6.0))
		"alone":   # the same road with no one on it, and one lamp still carried
			for i in 48:
				_px(c, x + i, y + 21 - i / 6, 1, 1 + i / 6, Color(BRONZE, u), false)
			_painted(c, Vector2(x + 30, y + 16), 9, u)
			lit.call(x + 33.0, y + 7.0)


static func _painted(c: CanvasItem, foot: Vector2, tall: int, u: float) -> void:
	_px(c, foot.x - 1, foot.y - tall + 3, 3, tall - 3, Color(PALE.darkened(0.15), u), false)
	_px(c, foot.x, foot.y - tall, 1, 3, Color(PALE, u), false)


## A plain wall. When two are held in amber before it a stone draws back, on a lump of amber with a moth in it.
static func _moth(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	if not s.open:
		return
	var u := clampf(float(s.t) / 30.0, 0.0, 1.0)
	var h := roundf(18.0 * u)
	_px(c, o.x - 10, o.y - 61, 20, h + 2, BRONZE, false)
	_px(c, o.x - 9, o.y - 60, 18, h, Color("1c1406"), false)
	_px(c, o.x - 9, o.y - 60, 18, 1, Color.BLACK, false)
	if u >= 1.0:
		_px(c, o.x - 6, o.y - 43, 3, 1, AMBER, false)
		_px(c, o.x + 2, o.y - 43, 5, 1, AMBER.darkened(0.2), false)
		_px(c, o.x + 4, o.y - 44, 2, 1, AMBER, false)
		if s.t < RISE:
			_amber_moth(m, c, Vector2(o.x, o.y - 42.0 - _lift(s)), _fade(s), false)


static func _amber_moth(m, c: CanvasItem, foot: Vector2, a: float, gray: bool) -> void:
	for r: Array in [[-3, 6], [-5, 10], [-5, 11], [-6, 12], [-6, 12], [-6, 12], [-5, 11], [-5, 10], [-3, 7]]:
		_px(c, foot.x + r[0], foot.y - 9, r[1], 1, Color(AMBER, a), gray)
		foot.y += 1.0
	_px(c, foot.x - 4, foot.y - 16, 2, 2, Color(Color("ffd9a0"), a), gray)
	_px(c, foot.x, foot.y - 15, 1, 5, Color(INK, a), gray)           # the moth, its wings spread
	_px(c, foot.x - 3, foot.y - 15, 3, 2, Color(INK, a), gray)
	_px(c, foot.x + 1, foot.y - 15, 3, 2, Color(INK, a), gray)
	_px(c, foot.x - 2, foot.y - 13, 2, 1, Color(INK, a), gray)
	_px(c, foot.x + 1, foot.y - 13, 2, 1, Color(INK, a), gray)
	if posmod(int(m.tick), 160) < 10:
		_px(c, foot.x + 3, foot.y - 17, 1, 1, Color(Color.WHITE, a), gray)


## A slab high over the last road, with a flower in its crack. From up there, once, the whole tower is seen, and its lamps
## come on from the bottom to the top.
static func _view(m, c: CanvasItem, o: Vector2, s: Dictionary, g) -> void:
	_px(c, o.x - 34, o.y, 68, 5, Color("b7a25a"), false)
	_px(c, o.x - 34, o.y, 68, 1, Color("f2e6b0"), false)
	_px(c, o.x - 32, o.y + 5, 64, 2, BRONZE, false)
	for side: float in [-1.0, 1.0]:
		for i in 6:
			_px(c, o.x + side * (24.0 - i) - 1.0, o.y + 7 + i, 3, 1, BRONZE, false)
	if not s.open:
		return
	if s.t < RISE:
		_flower(m, c, o + Vector2(20, -_lift(s)), _fade(s), false)
	_px(c, o.x + 19, o.y, 3, 1, BRONZE, false)
	if s.t >= 460:
		return
	var a := minf(clampf(float(s.t) / 40.0, 0.0, 1.0), clampf(float(460 - s.t) / 50.0, 0.0, 1.0))
	var per := 22.0
	var left := 24.0
	var base := 160.0
	_px(c, 0, 108, m.VIEW.x, 58, Color(0.08, 0.055, 0.02, 0.85 * a), false)
	_px(c, 0, 107, m.VIEW.x, 1, Color(GILT, 0.6 * a), false)
	_px(c, 0, 166, m.VIEW.x, 1, Color(GILT, 0.6 * a), false)
	var spot := func(x: float, y: float) -> Vector2:
		return Vector2(roundf(left + x / per), roundf(base + (y - g.ground) / per))
	for b: Dictionary in g.blocks:
		if b.kind == "plateau":
			var from: Vector2 = spot.call(b.rect.position.x, b.rect.position.y)
			_px(c, from.x, from.y, ceilf(b.rect.size.x / per), base - from.y, Color(Color("8a7434"), a), false)
			_px(c, from.x, from.y, ceilf(b.rect.size.x / per), 1, Color(Color("f2e6b0"), a), false)
	_px(c, left, base, float(g.width) / per, 2, Color(Color("8a7434"), a), false)
	var reached := float(s.t - 40) / 260.0 * float(g.width)
	for l: Dictionary in g.light.lamps + g.light.sockets.values():
		if float(l.x) < reached:
			var at: Vector2 = spot.call(float(l.x), float(l.y))
			_px(c, at.x - 1, at.y - 1, 3, 3, Color(GILT, 0.35 * a), false)
			_px(c, at.x, at.y, 1, 1, Color(FLAME, a), false)
	var her: Vector2 = spot.call(g.iris.x, g.iris.y)
	if posmod(int(m.tick), 40) < 28:
		_px(c, her.x, her.y - 2, 1, 2, Color(Color.WHITE, a), false)


static func _flower(m, c: CanvasItem, foot: Vector2, a: float, gray: bool) -> void:
	var sway := roundf(sin(float(m.tick) / 40.0))
	_px(c, foot.x, foot.y - 9, 1, 9, Color(LEAF.darkened(0.2), a), gray)
	_px(c, foot.x - 3, foot.y - 4, 3, 1, Color(LEAF, a), gray)
	_px(c, foot.x + 1, foot.y - 6, 3, 1, Color(LEAF, a), gray)
	_px(c, foot.x - 3 + sway, foot.y - 12, 7, 3, Color(LIME, a), gray)
	_px(c, foot.x - 1 + sway, foot.y - 14, 3, 7, Color(LIME, a), gray)
	_px(c, foot.x + sway, foot.y - 11, 1, 1, Color(Color("fffbe0"), a), gray)


## Behind the half-gate (main.gd draws its frame and its two lenses): a walled garden the tower forgot.
static func _garden(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	if not s.open:
		return
	var u := clampf(float(s.t) / 50.0, 0.0, 1.0)
	var w := roundf(22.0 * u)
	_px(c, o.x - floorf(w / 2.0), o.y - 83, w, 83, Color("dff0c8"), false)
	if u < 1.0:
		return
	_px(c, o.x - 11, o.y - 46, 22, 46, Color("8f9a6a"), false)
	for r in 6:
		for i in 3:
			_px(c, o.x - 11 + i * 8 + (r % 2) * 4 - 1, o.y - 45 + r * 6, 1, 5, Color("7a8458"), false)
		_px(c, o.x - 11, o.y - 40 + r * 6, 22, 1, Color("7a8458"), false)
	_px(c, o.x - 11, o.y - 9, 22, 9, WOOD.darkened(0.25), false)
	_px(c, o.x - 11, o.y - 9, 22, 1, WOOD.lightened(0.2), false)
	_sprout(m, c, o + Vector2(-5, -9), 0.5, 1.0, false)      # one stays, and will be as tall
	if s.t < RISE:
		_sprout(m, c, o + Vector2(2, -9.0 - _lift(s)), 1.0, _fade(s), false)


static func _sprout(m, c: CanvasItem, foot: Vector2, size: float, a: float, gray: bool) -> void:
	var tall := roundf(12.0 * size)
	var sway := roundf(sin(float(m.tick) / 36.0) * size)
	_px(c, foot.x, foot.y - tall, 1, tall, Color(LEAF, a), gray)
	_px(c, foot.x - 4 * size + sway, foot.y - tall - 1, 4 * size, 2, Color(LEAF.lightened(0.2), a), gray)
	_px(c, foot.x + 1 + sway, foot.y - tall - 2, 4 * size, 2, Color(LEAF, a), gray)
	if size >= 1.0:
		_px(c, foot.x + 1, foot.y - 6, 3, 1, Color(LEAF.darkened(0.15), a), gray)


# ---------------------------------------------------------------- the Drowned Cathedral

const DEEP := Color("0a1230")
const SLATE := Color("24407e")
const FOAM := Color("9fc4f5")
const TEAL := Color("3fc9b8")
const NIGHT := Color("6a5ce8")

## Bare stone with a crack at its foot. The vine she grows there lifts the stone, on a small choir.
static func _choir(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	if not s.open:
		for i in 9:
			_px(c, o.x - 4 + i, o.y - 1 - [0, 1, 3, 2, 4, 6, 5, 7, 6][i], 1, 2, SLATE, false)
		return
	var u := smoothstep(0.0, 70.0, float(s.t))
	_px(c, o.x - 23, o.y - 51, 46, 51, SLATE.darkened(0.35), false)
	_px(c, o.x - 20, o.y - 48, 40, 48, DEEP, false)
	_glow(m, c, o + Vector2(0, -26), FOAM, 0.16, false, 6)
	for i in 3:   # the choir's stalls, one behind the other
		_px(c, o.x - 18 + i * 2, o.y - 8 - i * 7, 36 - i * 4, 2, SLATE, false)
		_px(c, o.x - 18 + i * 2, o.y - 6 - i * 7, 36 - i * 4, 5, SLATE.darkened(0.45 + 0.1 * i), false)
	_px(c, o.x, o.y - 14, 1, 14, FOAM.darkened(0.35), false)      # the lectern
	_px(c, o.x - 4, o.y - 15, 9, 2, FOAM.darkened(0.2), false)
	_px(c, o.x - 3, o.y - 1, 7, 1, FOAM.darkened(0.35), false)
	if s.t < RISE + 50:
		var v := {"t": maxi(0, int(s.t) - 50)}
		_book(c, o + Vector2(0, -16.0 - _lift(v)), _fade(v), false)
	# the stone, on its way up, and the vine that has it
	var gone := roundf(44.0 * u)
	_px(c, o.x - 20, o.y - 48, 40, 48 - gone, SLATE.darkened(0.2), false)
	_px(c, o.x - 20, o.y - 1 - gone, 40, 1, FOAM.darkened(0.3), false)
	for i in int(gone):
		var x := o.x - 19 + roundf(sin(float(i) / 5.0) * 2.0)
		_px(c, x, o.y - i, 2, 1, LEAF.darkened(0.25), false)
		if i % 7 == 3:
			_px(c, x + (2 if i % 2 == 0 else -3), o.y - i, 3, 2, LEAF, false)
	for i in int(34.0 * u):
		_px(c, o.x - 18 + i, o.y - 46 + roundf(sin(float(i) / 4.0)), 1, 2, LEAF.darkened(0.15), false)


static func _book(c: CanvasItem, foot: Vector2, a: float, gray: bool) -> void:
	_px(c, foot.x - 6, foot.y - 4, 13, 5, Color(WATER.darkened(0.45), a), gray)
	_px(c, foot.x - 5, foot.y - 5, 5, 5, Color(PALE, a), gray)
	_px(c, foot.x + 1, foot.y - 5, 5, 5, Color(PALE, a), gray)
	for i in 2:
		_px(c, foot.x - 4, foot.y - 4 + i * 2, 3, 1, Color(INK, a * 0.8), gray)
		_px(c, foot.x + 2, foot.y - 4 + i * 2, 3, 1, Color(INK, a * 0.8), gray)


## A seam in the wall past the second well: a chapel with the one window the water left whole. One pane of it goes home.
static func _chapel(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	if not s.open:
		return
	var u := clampf(float(s.t) / 30.0, 0.0, 1.0)
	var w := roundf(44.0 * u)
	_px(c, o.x - floorf(w / 2.0) - 1, o.y - 63, w + 2, 63, Color(VIOLET, 0.6 if s.t < 70 else 0.3), false)
	_px(c, o.x - floorf(w / 2.0), o.y - 62, w, 62, DEEP.darkened(0.3), false)
	if u < 1.0:
		return
	var top := o.y - 57.0
	for r in 12:   # its light on the floor
		_px(c, o.x - 10 - r, o.y - 12 + r, 20 + r, 1, Color(VIOLET, 0.24 * (0.8 + 0.2 * sin(float(m.tick) / 30.0))), false)
	for r in 40:   # a pointed window
		var half := 12.0 if r >= 12 else 1.0 + float(r)
		_px(c, o.x - half - 1, top + r, half * 2 + 2, 1, SLATE, false)
		_px(c, o.x - half, top + r, half * 2, 1, VIOLET.lightened(0.15 + 0.25 * float((r / 8) % 2)), false)
	for i in 4:
		_px(c, o.x - 12, top + 11 + i * 8, 24, 1, INK, false)
	_px(c, o.x - 4, top + 8, 1, 32, INK, false)
	_px(c, o.x + 4, top + 8, 1, 32, INK, false)
	_px(c, o.x - 3, top + 20, 7, 7, Color("f3e8ff"), false)      # where the pane was: the bare light
	_px(c, o.x - 13, o.y - 10, 26, 3, SLATE, false)               # the altar step
	_px(c, o.x - 11, o.y - 7, 22, 7, SLATE.darkened(0.5), false)
	if s.t < RISE + 40:
		var v := {"t": maxi(0, int(s.t) - 40)}
		_pane(c, Vector2(o.x + 0.5, top + 23.5 - _lift(v)), _fade(v), false)


static func _pane(c: CanvasItem, at: Vector2, a: float, gray: bool) -> void:
	_px(c, at.x - 4, at.y - 4, 8, 8, Color(VIOLET, a), gray)
	_px(c, at.x - 4, at.y - 4, 8, 1, Color(VIOLET.lightened(0.5), a), gray)
	_px(c, at.x - 3, at.y - 2, 3, 1, Color(VIOLET.lightened(0.6), a), gray)
	_px(c, at.x - 2, at.y - 1, 1, 2, Color(VIOLET.lightened(0.6), a), gray)


## High over the bell-ringer: a gallery whose roof has fallen in, and on its stand the chart of what is seen through it.
static func _gallery(m, c: CanvasItem, o: Vector2, s: Dictionary, g) -> void:
	if not s.open and not g.owns(s.needs[0]):
		return
	_px(c, o.x - 32, o.y, 64, 5, SLATE, false)
	_px(c, o.x - 32, o.y, 64, 1, FOAM, false)
	_px(c, o.x - 28, o.y + 5, 56, 2, SLATE.darkened(0.45), false)
	for i in 4:
		_px(c, o.x - 30 + i * 19, o.y - 13, 2, 13, SLATE.darkened(0.2), false)   # a balustrade with gaps in it
	_px(c, o.x - 30, o.y - 14, 21, 2, SLATE, false)
	_px(c, o.x + 8, o.y - 14, 21, 2, SLATE, false)
	if not s.open:
		return
	var u := clampf(float(s.t) / 60.0, 0.0, 1.0)
	for r in 14:   # the broken roof's edge, and the night in the hole
		var l := 40 - r * 2 + (r * 5) % 7
		var q := 44 - r * 3 + (r * 3) % 8
		_px(c, o.x - 58, o.y - 96 + r, l, 1, SLATE.darkened(0.45), false)
		_px(c, o.x + 58 - q, o.y - 96 + r, q, 1, SLATE.darkened(0.45), false)
		_px(c, o.x - 58 + l - 1, o.y - 96 + r, 1, 1, SLATE.lightened(0.15), false)
	for i in 11:
		var tw := 0.5 + 0.5 * sin(float(m.tick) / 15.0 + float(i) * 2.1)
		_px(c, o.x - 20 + (i * 17) % 41, o.y - 94 + (i * 11) % 34, 1, 1, Color(Color.WHITE, u * tw), false)
	_px(c, o.x + 12, o.y - 16, 1, 16, WOOD.lightened(0.1), false)
	_px(c, o.x + 8, o.y - 1, 9, 1, WOOD.lightened(0.1), false)
	_px(c, o.x + 5, o.y - 17, 15, 2, WOOD.lightened(0.2), false)
	if s.t < RISE:
		_chart(m, c, o + Vector2(12, -26.0 - _lift(s)), _fade(s), false)


static func _chart(m, c: CanvasItem, at: Vector2, a: float, gray: bool) -> void:
	_px(c, at.x - 9, at.y - 7, 18, 14, Color(PALE.darkened(0.2), a), gray)
	_px(c, at.x - 8, at.y - 6, 16, 12, Color(Color("1a1b48"), a), gray)
	var last := Vector2.ZERO
	for i in 6:
		var p := at + Vector2([-6, -3, 0, 2, 5, 3][i], [2, -3, -1, 3, -2, -5][i])
		if i > 0:
			c.draw_line(last + Vector2(0.5, 0.5), p + Vector2(0.5, 0.5), _tone(Color(NIGHT, a * 0.8), gray), 1.0)
		last = p
	for i in 6:
		var p := at + Vector2([-6, -3, 0, 2, 5, 3][i], [2, -3, -1, 3, -2, -5][i])
		_px(c, p.x, p.y, 1, 1, Color(Color.WHITE if (int(m.tick) / 20 + i) % 6 > 0 else NIGHT, a), gray)


## An iron ring on the first pool's bank. The undertow draws up what is tied to it: a rowboat, through the ice.
static func _rowboat(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	_ring(c, o, SLATE)
	if not s.open:
		return
	var at := o + Vector2(60, 3)
	_px(c, at.x - 25, o.y, 50, 5, DEEP, false)      # open water where the ice was
	for i in 6:
		_px(c, at.x - 24 + i * 9, o.y + 1 + (i + int(m.tick) / 30) % 3, 5, 1, SLATE.lightened(0.2), false)
	_px(c, at.x - 27, o.y, 3, 3, FOAM, false)
	_px(c, at.x + 25, o.y, 3, 3, FOAM, false)
	var up := smoothstep(0.0, 60.0, float(s.t)) * 12.0 - 10.0
	var a := clampf(1.0 - float(s.t - RISE - 60) / 40.0, 0.0, 1.0)
	if a > 0.0:
		_hull(m, c, at - Vector2(0, up), a, false)
		for i in 14:   # the line, taut
			var f := float(i) / 13.0
			_px(c, lerpf(o.x + 3, at.x - 16, f), lerpf(o.y - 4, at.y - up - 4, f) + sin(f * PI) * 3.0, 1, 1, Color(PALE, a), false)


## An iron ring on a short post.
static func _ring(c: CanvasItem, o: Vector2, post: Color) -> void:
	_px(c, o.x - 1, o.y - 9, 3, 9, post.darkened(0.3), false)
	_px(c, o.x - 1, o.y - 9, 1, 9, post.lightened(0.2), false)
	for q: Array in [[0, -6, 1, 4], [5, -6, 1, 4], [1, -7, 4, 1], [1, -2, 4, 1]]:
		_px(c, o.x + q[0], o.y + q[1], q[2], q[3], IRON, false)


static func _hull(m, c: CanvasItem, at: Vector2, a: float, gray: bool) -> void:
	var y := at.y + roundf(sin(float(m.tick) / 27.0))
	for r in 7:
		_px(c, at.x - 16 + r, y - 4 + r, 32 - r * 2, 1, Color(WOOD.lightened(0.12 if r % 3 > 0 else 0.0), a), gray)
	_px(c, at.x - 17, y - 5, 34, 1, Color(TEAL, a), gray)
	_px(c, at.x - 18, y - 6, 3, 2, Color(TEAL.darkened(0.2), a), gray)
	_px(c, at.x + 15, y - 6, 3, 2, Color(TEAL.darkened(0.2), a), gray)
	_px(c, at.x - 7, y - 6, 16, 1, Color(PALE.darkened(0.25), a), gray)      # an oar laid across


# ---------------------------------------------------------------- the Verdant Overgrowth

const MOSS := Color("2c5a34")

## A bough past the swing, too high for any jump. On it a nest, with one gray feather left in it.
static func _nest_ledge(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	for r in 5:
		_px(c, o.x - 34 + r, o.y + r, 74 - r * 3, 1, MOSS if r < 2 else WOOD.darkened(0.1 * r), false)
	_px(c, o.x - 34, o.y, 74, 1, LEAF, false)
	for i in 9:   # what hangs from it
		_px(c, o.x - 31 + i * 8, o.y + 4, 1, 3 + (i * 5) % 7, LEAF.darkened(0.3), false)
	for i in 5:   # the trunk it grows from goes up out of sight
		_px(c, o.x + 34 + i, o.y - 200, 1, 204, WOOD.darkened(0.45 - 0.05 * i), false)
	_nest(c, o + Vector2(10, 0), 1.0 if not s.open else _fade(s), false)
	if s.open and s.t < RISE:
		_feather(c, o + Vector2(10, -8.0 - _lift(s)), _fade(s), false)
	elif not s.open:
		_px(c, o.x + 12, o.y - 8, 1, 3, PALE.darkened(0.3), false)


static func _nest(c: CanvasItem, foot: Vector2, a: float, gray: bool) -> void:
	for r: Array in [[-9, 18], [-8, 16], [-6, 12]]:
		_px(c, foot.x + r[0], foot.y - 4, r[1], 1, Color(WOOD.lightened(0.15), a), gray)
		foot.y += 1.0
	for i in 7:
		_px(c, foot.x - 9 + i * 3, foot.y - 7 + (i * 2) % 3, 4, 1, Color(WOOD.lightened(0.05 + 0.05 * (i % 3)), a), gray)


static func _feather(c: CanvasItem, at: Vector2, a: float, gray: bool) -> void:
	for i in 8:
		_px(c, at.x - 3 + i, at.y + 3 - i, 1, 1, Color(PALE, a), gray)
		if i > 1:
			_px(c, at.x - 4 + i, at.y + 2 - i, 1, 2, Color(PALE.darkened(0.35), a), gray)


## A ring on the pit's far lip, and what hangs from it down in the dark: a gardener's watering can.
static func _can_ring(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	_ring(c, o, MOSS)
	var u := smoothstep(0.0, 60.0, float(s.t)) if s.open else 0.0
	var a := clampf(1.0 - float(s.t - RISE - 40) / 40.0, 0.0, 1.0) if s.open else 1.0
	_px(c, o.x - 24, o.y - 1, 24, 1, IRON.darkened(0.3), false)          # the chain runs over the lip
	var drop := roundf(lerpf(60.0, 6.0, u))
	for i in int(drop / 2.0):
		_px(c, o.x - 25, o.y + i * 2, 1, 1, IRON.darkened(0.2), false)
	if s.open and a > 0.0:
		_can(c, o + Vector2(-25, drop + 12.0 - (maxf(0.0, float(s.t) - 60.0) / 60.0) * 22.0), a, false)


static func _can(c: CanvasItem, foot: Vector2, a: float, gray: bool) -> void:
	var tin := Color("7fa89a")
	_px(c, foot.x - 5, foot.y - 9, 10, 9, Color(tin, a), gray)
	_px(c, foot.x - 5, foot.y - 9, 2, 9, Color(tin.lightened(0.35), a), gray)
	_px(c, foot.x - 5, foot.y - 1, 10, 1, Color(tin.darkened(0.4), a), gray)
	_px(c, foot.x - 4, foot.y - 12, 8, 1, Color(tin.darkened(0.2), a), gray)
	_px(c, foot.x - 5, foot.y - 11, 1, 2, Color(tin.darkened(0.2), a), gray)
	_px(c, foot.x + 4, foot.y - 11, 1, 2, Color(tin.darkened(0.2), a), gray)
	for i in 6:   # the spout and its rose
		_px(c, foot.x + 5 + i, foot.y - 4 - i, 2, 2, Color(tin.darkened(0.15), a), gray)
	_px(c, foot.x + 10, foot.y - 12, 3, 4, Color(tin.lightened(0.2), a), gray)


# ---------------------------------------------------------------- the Ember Hearth

const RUST := Color("8a4a2a")
const CRUST := Color("c98a45")

## A rusted hatch before the Hearthwarden's hall. Broken: a pantry nobody emptied, with the baker's oven peel.
static func _hatch(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	_px(c, o.x - 16, o.y - 44, 32, 44, Color("1d1412"), false)
	if not s.open:
		_px(c, o.x - 14, o.y - 42, 28, 42, RUST.darkened(0.35), false)
		for i in 3:
			_px(c, o.x - 14, o.y - 34 + i * 14, 28, 2, RUST.darkened(0.6), false)
		for i in 14:
			_px(c, o.x - 13 + (i * 11) % 26, o.y - 41 + (i * 17) % 40, 2, 1, RUST.lightened(0.15), false)
		_px(c, o.x + 8, o.y - 22, 3, 5, IRON.darkened(0.5), false)
		return
	_px(c, o.x - 14, o.y - 42, 28, 42, Color("2a1a12"), false)
	_glow(m, c, o + Vector2(0, -30), WARM, 0.22, false, 4)
	for y: float in [28.0, 14.0]:
		_px(c, o.x - 14, o.y - y, 20, 2, WOOD, false)
	for i in 3:
		_loaf(c, o + Vector2(-9 + i * 6, -28), 0.75, 1.0, false)
	_px(c, o.x - 12, o.y - 20, 5, 6, PALE.darkened(0.35), false)
	_px(c, o.x - 5, o.y - 19, 4, 5, RUST.lightened(0.1), false)
	_px(c, o.x - 13, o.y - 7, 9, 7, PALE.darkened(0.2), false)      # a sack of flour
	for k: Array in [[-19, 6, 3], [12, 5, 2], [17, 4, 3], [-24, 4, 2]]:   # what is left of the hatch
		_px(c, o.x + k[0], o.y - k[2], k[1], k[2], RUST.darkened(0.3), false)
	if s.t < RISE:
		_peel(c, o + Vector2(10, -_lift(s)), _fade(s), false)


static func _peel(c: CanvasItem, foot: Vector2, a: float, gray: bool) -> void:
	_px(c, foot.x, foot.y - 26, 2, 26, Color(WOOD.lightened(0.25), a), gray)
	_px(c, foot.x - 4, foot.y - 38, 10, 12, Color(WOOD.lightened(0.35), a), gray)
	_px(c, foot.x - 3, foot.y - 39, 8, 1, Color(WOOD.lightened(0.45), a), gray)


static func _loaf(c: CanvasItem, foot: Vector2, size: float, a: float, gray: bool) -> void:
	var w := roundf(7.0 * size)
	_px(c, foot.x - floorf(w / 2.0), foot.y - 3, w, 3, Color(CRUST, a), gray)
	_px(c, foot.x - floorf(w / 2.0) + 1, foot.y - 4, w - 2, 1, Color(CRUST.lightened(0.3), a), gray)
	_px(c, foot.x, foot.y - 3, 1, 1, Color(CRUST.darkened(0.35), a), gray)


## The market room's plain wall: a brick slides out when two are held in amber, on a jar somebody hid.
static func _honey(c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	if not s.open:
		return
	var u := clampf(float(s.t) / 30.0, 0.0, 1.0)
	var w := roundf(18.0 * u)
	_px(c, o.x - 10, o.y - 61, w + 2, 18, RUST.darkened(0.45), false)
	_px(c, o.x - 9, o.y - 60, w, 16, Color("140c08"), false)
	if u >= 1.0 and s.t < RISE:
		_jar(c, o + Vector2(0, -44.0 - _lift(s)), _fade(s), false)


static func _jar(c: CanvasItem, foot: Vector2, a: float, gray: bool) -> void:
	_px(c, foot.x - 4, foot.y - 9, 9, 9, Color(Color("f0a828"), a), gray)
	_px(c, foot.x - 4, foot.y - 9, 9, 2, Color(Color("ffe2a0"), a), gray)
	_px(c, foot.x - 3, foot.y - 7, 1, 6, Color(Color.WHITE, a * 0.8), gray)
	_px(c, foot.x - 3, foot.y - 12, 7, 3, Color(PALE, a), gray)
	_px(c, foot.x - 3, foot.y - 10, 7, 1, Color(DOOR, a), gray)


# ---------------------------------------------------------------- the Violet Hospice

## Over the Rotunda: a painter's gallery under a dome of night sky, which somebody painted for those who could not go out.
static func _dome(m, c: CanvasItem, o: Vector2, s: Dictionary, g) -> void:
	if not s.open and not g.owns(s.needs[0]):
		return
	var u := smoothstep(0.0, 70.0, float(s.t)) if s.open else 0.0
	if u > 0.0:
		for r in 58:
			var half := roundf(sqrt(maxf(0.0, 58.0 * 58.0 - float((57 - r) * (57 - r)))))
			_px(c, o.x - half, o.y - 72 + r, half * 2, 1, Color(Color("14123c").lerp(Color("3a2a6e"), float(r) / 58.0), u), false)
			_px(c, o.x - half, o.y - 72 + r, 2, 1, Color(PALE.darkened(0.45), u), false)
			_px(c, o.x + half - 2, o.y - 72 + r, 2, 1, Color(PALE.darkened(0.45), u), false)
		for i in 26:
			var a := float(i) * 2.399
			var d := 9.0 + float(i) * 1.7
			var at := Vector2(o.x + cos(a) * d, o.y - 16.0 - absf(sin(a)) * d * 0.95)
			var tw := 0.55 + 0.45 * sin(float(m.tick) / 17.0 + float(i) * 1.7)
			_px(c, at.x, at.y, 2 if i % 6 == 0 else 1, 2 if i % 6 == 0 else 1, Color(Color("fff3c8"), u * tw), false)
		_px(c, o.x + 20, o.y - 56, 7, 7, Color(Color("f4ecd0"), u), false)      # its moon
		_px(c, o.x + 19, o.y - 55, 9, 5, Color(Color("f4ecd0"), u), false)
	_px(c, o.x - 32, o.y, 64, 5, WOOD.lightened(0.05), false)     # the painter's scaffold
	_px(c, o.x - 32, o.y, 64, 1, PALE.darkened(0.2), false)
	for i in 3:
		_px(c, o.x - 30 + i * 29, o.y + 5, 1, 7, WOOD, false)
	_px(c, o.x + 20, o.y - 4, 5, 4, IRON.darkened(0.2), false)     # and a pot, its brush still in it
	_px(c, o.x + 23, o.y - 9, 1, 5, WOOD.lightened(0.3), false)
	_px(c, o.x + 20, o.y - 4, 5, 1, NIGHT, false)


static func _sky_board(m, c: CanvasItem, at: Vector2, gray: bool) -> void:
	_px(c, at.x - 15, at.y - 11, 30, 22, WOOD.lightened(0.15), gray)
	_px(c, at.x - 13, at.y - 9, 26, 18, Color("1c1850"), gray)
	_px(c, at.x - 13, at.y + 3, 26, 6, Color("3a2a6e"), gray)
	_px(c, at.x + 5, at.y - 7, 4, 4, Color("f4ecd0"), gray)
	for i in 12:
		if (int(m.tick) / 24 + i * 5) % 9 > 1:
			_px(c, at.x - 12 + (i * 11) % 24, at.y - 8 + (i * 7) % 15, 1, 1, Color("fff3c8"), gray)


## A ward curtain on its rail. An ovation draws it, on the puppet stage of the children's ward.
static func _stage(m, c: CanvasItem, o: Vector2, s: Dictionary) -> void:
	var u := smoothstep(0.0, 50.0, float(s.t)) if s.open else 0.0
	_px(c, o.x - 27, o.y - 57, 54, 2, IRON.darkened(0.25), false)
	if s.open:
		_px(c, o.x - 24, o.y - 55, 48, 55, Color("180f22"), false)
		_px(c, o.x - 18, o.y - 46, 36, 26, DOOR_DARK, false)        # the little stage: its arch, its painted hill
		_px(c, o.x - 15, o.y - 42, 30, 20, Color("e9c9a0"), false)
		_px(c, o.x - 15, o.y - 28, 30, 6, LEAF.darkened(0.25), false)
		for i in 5:
			_px(c, o.x - 18 + i * 8, o.y - 46, 4, 2, GILT, false)
		_px(c, o.x - 18, o.y - 20, 36, 20, DOOR_DARK.darkened(0.35), false)
		var nod := roundf(sin(float(m.tick) / 11.0))
		var hop := absf(sin(float(m.tick) / 14.0)) * 3.0
		_px(c, o.x - 9, o.y - 33 + nod, 5, 11 - nod, VIOLET, false)     # two puppets
		_px(c, o.x - 9, o.y - 37 + nod, 5, 4, PALE, false)
		_px(c, o.x - 10, o.y - 38 + nod, 7, 1, INK, false)
		_px(c, o.x + 4, o.y - 31 - hop, 5, 9, DOOR, false)
		_px(c, o.x + 4, o.y - 35 - hop, 5, 4, PALE, false)
		_px(c, o.x + 3, o.y - 29 - hop, 7, 1, DOOR, false)
		for i in 3:   # small stools, and one of them goes
			if i < 2 or s.t < RISE:
				var up := _lift(s) if i == 2 else 0.0
				_seat(c, o + Vector2(-14 + i * 14, -up), _fade(s) if i == 2 else 1.0, false)
	var w := roundf(lerpf(24.0, 5.0, u))   # the two halves of the curtain
	for side in 2:
		var x := o.x - 24.0 if side == 0 else o.x + 24.0 - w
		_px(c, x, o.y - 55, w, 52, PALE.darkened(0.3), false)
		for i in int(w / 4.0) + 1:
			_px(c, x + i * 4, o.y - 55, 1, 52, PALE.darkened(0.5), false)
		_px(c, x, o.y - 4, w, 1, VIOLET.darkened(0.2), false)


static func _seat(c: CanvasItem, foot: Vector2, a: float, gray: bool) -> void:
	_px(c, foot.x - 5, foot.y - 8, 10, 2, Color(WOOD.lightened(0.25), a), gray)
	_px(c, foot.x - 4, foot.y - 6, 1, 6, Color(WOOD, a), gray)
	_px(c, foot.x + 3, foot.y - 6, 1, 6, Color(WOOD, a), gray)


# ---------------------------------------------------------------- what has gone home

static func _home(m, c: CanvasItem, g, gray: bool) -> void:
	var f: Dictionary = g.secrets.found
	if g.secrets.whole():
		_bell(m, c, m._screen(TOWER_X, YOKE_Y), int(g.secrets.toll_t), gray)
	elif f.has("gray_door"):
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
	# the lamps of the village that burn gold, one for each painting
	for k: Array in [["yellow_lamps", 1610.0], ["yellow_road", 2080.0], ["yellow_lamplighter", 2420.0]]:
		if f.has(k[0]):
			var h: Vector2 = m._screen(float(k[1]) + 5.0, g.stand_y(float(k[1])) - 27.0)
			_glow(m, c, h, GILT, 0.5, gray, 6)
			_px(c, h.x - 2, h.y - 3, 5, 6, GILT, gray)
			_px(c, h.x - 1, h.y - 2 + (int(m.tick) / 10) % 2, 3, 4, FLAME, gray)
	if f.has("yellow_moth") or f.has("orange_honey"):
		var b: Vector2 = m._screen(1676.0, g.ground)
		_shelf(c, b, gray)
		if f.has("yellow_moth"):
			_amber_moth(m, c, b + Vector2(-7, -19), 1.0, gray)
		if f.has("orange_honey"):
			_jar(c, b + Vector2(8, -19), 1.0, gray)
	if f.has("yellow_view"):
		var b: Vector2 = m._screen(2612.0, g.ground)
		_px(c, b.x - 9, b.y - 3, 18, 3, WOOD.darkened(0.3), gray)
		_px(c, b.x - 9, b.y - 4, 18, 1, WOOD.lightened(0.15), gray)
		_flower(m, c, b + Vector2(0, -4), 1.0, gray)
	if f.has("yellow_garden"):
		var b: Vector2 = m._screen(3144.0, g.ground)
		_px(c, b.x - 5, b.y - 8, 10, 2, Color("a5583a"), gray)
		_px(c, b.x - 4, b.y - 6, 8, 6, Color("8a4630"), gray)
		_px(c, b.x - 4, b.y - 8, 8, 1, WOOD.darkened(0.4), gray)
		_sprout(m, c, b + Vector2(0, -8), 1.0, 1.0, gray)
	if f.has("blue_songbook"):
		var b: Vector2 = m._screen(284.0, g.ground)
		_px(c, b.x, b.y - 15, 1, 15, WOOD.lightened(0.1), gray)
		_px(c, b.x - 3, b.y - 1, 7, 1, WOOD.lightened(0.1), gray)
		_px(c, b.x - 5, b.y - 16, 11, 2, WOOD.lightened(0.2), gray)
		_book(c, b + Vector2(0, -17), 1.0, gray)
	if f.has("blue_window"):
		var b: Vector2 = m._screen(917.0, g.ground - 30.0)
		_glow(m, c, b, VIOLET, 0.3, gray, 5)
		_px(c, b.x - 5, b.y - 6, 10, 12, INK, gray)
		_pane(c, b + Vector2(0, -1), 1.0, gray)
		_px(c, b.x - 6, b.y + 6, 12, 1, PALE.darkened(0.45), gray)
	if f.has("blue_chart"):
		var b: Vector2 = m._screen(402.0, g.ground)
		_px(c, b.x - 7, b.y - 20, 1, 20, WOOD, gray)
		_px(c, b.x + 6, b.y - 20, 1, 20, WOOD, gray)
		_px(c, b.x - 9, b.y - 18, 18, 2, WOOD.lightened(0.2), gray)
		_chart(m, c, b + Vector2(0, -26), 1.0, gray)
	if f.has("blue_rowboat"):
		_hull(m, c, m._screen(64.0, g.ground + 12.0), 1.0, gray)
	if f.has("green_nest"):
		var b: Vector2 = m._screen(3488.0, g.ground - 52.0)
		_nest(c, b, 1.0, gray)
		_feather(c, b + Vector2(1, -8), 1.0, gray)
	if f.has("green_can"):
		_can(c, m._screen(3162.0, g.ground), 1.0, gray)
	if f.has("orange_pantry"):
		var b: Vector2 = m._screen(2927.0, g.ground - 11.0)
		_glow(m, c, b + Vector2(0, -3), WARM, 0.4, gray, 5)
		_px(c, b.x - 5, b.y - 8, 11, 9, WOOD, gray)
		_px(c, b.x - 4, b.y - 7, 9, 7, WARM, gray)
		_loaf(c, b + Vector2(0, 0), 1.0, 1.0, gray)
		_peel(c, m._screen(2912.0, g.ground), 1.0, gray)
	if f.has("purple_sky"):
		var b: Vector2 = m._screen(500.0, g.ground)
		_px(c, b.x - 11, b.y - 14, 1, 14, WOOD, gray)
		_px(c, b.x + 10, b.y - 14, 1, 14, WOOD, gray)
		_sky_board(m, c, b + Vector2(0, -22), gray)
	if f.has("purple_stage"):
		_seat(c, m._screen(932.0, g.ground), 1.0, gray)
		_seat(c, m._screen(918.0, g.ground), 1.0, gray)


## The bell, whole and home. Where it was cracked the seam is gold. It swings for a while after each toll.
static func _bell(m, c: CanvasItem, yoke: Vector2, t: int, gray: bool) -> void:
	var swing := 0.0
	if t < 260:
		swing = sin(float(t) / 9.0) * 4.0 * (1.0 - float(t) / 260.0)
	var rows := [3, 5, 7, 8, 8, 9, 9, 10, 10, 11, 12, 14, 15]
	for r in rows.size():
		var w: int = rows[r]
		var x := yoke.x - floorf(w / 2.0) + roundf(swing * float(r + 2) / 14.0)
		_px(c, x, yoke.y + 2 + r, w, 1, PALE if r < 11 else PALE.lightened(0.3), gray)
		_px(c, x, yoke.y + 2 + r, 1 + w / 5, 1, Color.WHITE, gray)
		_px(c, x + w - 1 - w / 4, yoke.y + 2 + r, 1 + w / 4, 1, PALE.darkened(0.4), gray)
		if r > 4:
			_px(c, x + w / 2 + [0, 1, 1, 0, 1, 2, 1, 2][r - 5], yoke.y + 2 + r, 1, 1, GILT, gray)
	_px(c, yoke.x - 1 + roundf(swing * 1.4), yoke.y + 15, 3, 2, INK, gray)     # the clapper
	_px(c, yoke.x - 2, yoke.y, 4, 3, INK, gray)
	if t < 90:   # its ring, going out over the roofs
		for k in 2:
			var q := float(t - k * 16)
			if q > 0.0:
				c.draw_arc(yoke + Vector2(0, 9), 12.0 + q * 1.6, 0.0, TAU, 40, _tone(Color(GILT, 0.35 * (1.0 - q / 90.0)), gray), 1.0)


## The archivist's shelf: two boards, open to anyone.
static func _shelf(c: CanvasItem, foot: Vector2, gray: bool) -> void:
	_px(c, foot.x - 16, foot.y - 36, 32, 36, WOOD.darkened(0.45), gray)
	_px(c, foot.x - 16, foot.y - 37, 32, 2, WOOD.lightened(0.2), gray)
	_px(c, foot.x - 16, foot.y - 19, 32, 2, WOOD.lightened(0.1), gray)
	_px(c, foot.x - 16, foot.y - 2, 32, 2, WOOD, gray)
	_px(c, foot.x - 17, foot.y - 37, 2, 37, WOOD, gray)
	_px(c, foot.x + 15, foot.y - 37, 2, 37, WOOD, gray)
	for i in 9:   # books, one lying down
		var tall := 9 + (i * 7) % 5
		_px(c, foot.x - 14 + i * 2, foot.y - 2 - tall, 1 + i % 2, tall, [PALE.darkened(0.35), DOOR_DARK, BRONZE][i % 3], gray)
	_px(c, foot.x + 5, foot.y - 5, 9, 3, PALE.darkened(0.45), gray)
