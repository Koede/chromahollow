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
	if s.t < 110:
		# the piece of the bell, lifting out of the dark before it goes
		var v := clampf(float(s.t) / 110.0, 0.0, 1.0)
		_shard(c, Vector2(o.x + 1.0, o.y - 6.0 - v * 22.0), 1.0 - maxf(0.0, v - 0.6) / 0.4, gray)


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


# ---------------------------------------------------------------- what has gone home

static func _home(m, c: CanvasItem, g, gray: bool) -> void:
	var f: Dictionary = g.secrets.found
	if f.has("gray_door"):
		# the missing piece of the bell, leaning at the foot of the tower it fell from
		var at: Vector2 = m._screen(1246.0, g.ground)
		_shard(c, at, 1.0, gray)
