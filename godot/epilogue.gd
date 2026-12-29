extends RefCounted
## What is left after the ending (GAME_DESIGN "Final Boss and Endings"; docs/plan.md "After the ending"): Gray Hollow as
## the ending left it, the card for the ending where she stays, and the record of which endings have been seen.
##
##   bloom, dawn, ash   the colors she let go are in the village: every dome of light at full (bloom_paint.gd), a wash on the
##                      sky, grass and flowers along the ground, petals, and the black back under everything. The fuller the
##                      ending the more of it.
##   keeper             the village stays gray; the only color is around her.
##   stay               the village stays as it was, and the survivors she has met sit with her round a fire (survivors.gd).
##
## Placeholder pixels, like the rest of the hub. `m` is the Main node, `c` the canvas, `g` the Sim.

const Colors := preload("res://colors.gd")

const ENDINGS := ["bloom", "dawn", "ash", "keeper", "stay"]
const RECORD_PATH := "user://endings.json"
const FIRE_X := 2180.0          # the fire she stays by, in Gray Hollow
const MARK_X := 2444.0          # where a candle stands for each ending seen
const MARK_NEAR := 40.0
const STRENGTH := {"bloom": 1.0, "dawn": 0.6, "ash": 0.3}


## The endings seen, as saved: only known ids, each once. A missing or broken file is an empty record.
static func load_record(path := RECORD_PATH) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		return out
	var json := JSON.new()   # (parse_string would shout about a broken file; it is only an empty record)
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Array:
		for id: Variant in json.data:
			if id is String and ENDINGS.has(id) and not out.has(id):
				out.append(id)
	return out


## Add an ending to the record and save it. Returns the record.
static func remember(record: Array, id: String, path := RECORD_PATH) -> Array:
	if not ENDINGS.has(id) or record.has(id):
		return record
	record.append(id)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(record))
	return record


## The colors in `colors`, in the order she took them (`order`), any not in it after. This is how they lie on her scarf.
static func in_order(order: Array, colors: Array) -> Array:
	var out: Array = []
	for id: String in order:
		if colors.has(id) and not out.has(id):
			out.append(id)
	for id: String in colors:
		if not out.has(id):
			out.append(id)
	return out


## The colors on the ending card, as a short ribbon under her eye: what her scarf carries.
static func paint_ribbon(m, c: CanvasItem, colors: Array, a: float) -> void:
	var w := 8.0
	var x0: float = roundf(m.VIEW.x * 0.5 - w * colors.size() * 0.5)
	c.draw_rect(Rect2(x0 - 1, 133, w * colors.size() + 2, 5), Color(0.05, 0.05, 0.07, a))
	for i in colors.size():
		c.draw_rect(Rect2(x0 + w * i, 134, w, 3), Color(Colors.rgb(String(colors[i])), a))


## Does the village show its colors after this ending? Not when she kept them.
static func shows_color(ending: String) -> bool:
	return ending != "keeper"


## Under the actors, over the village. `colors` is every color she has taken.
static func paint_hub(m, c: CanvasItem, g, ending: String, colors: Array, record: Array) -> void:
	if STRENGTH.has(ending):
		_restored(m, c, g, float(STRENGTH[ending]), colors)
	elif ending == "keeper":
		_glow(m, c, g, colors)
	elif ending == "stay":
		_fire(m, c, g)
	_candles(m, c, g, record)


static func _restored(m, c: CanvasItem, g, s: float, colors: Array) -> void:
	if colors.is_empty():
		return
	var t: int = m.tick
	var view: Vector2 = m.VIEW
	var gy: float = m._screen(0.0, g.ground).y
	# the sky: soft bands, one to a color
	for i in colors.size():
		var y := 8.0 + float(i) * 72.0 / float(colors.size())
		c.draw_rect(Rect2(0, y, view.x, 72.0 / float(colors.size()) + 1.0), Color(Colors.rgb(String(colors[i])), 0.09 * s))
	# grass and flowers, fixed to the ground so they stay where they grew
	var step := 6.0 / s
	var left: float = m.eye_cam.x
	var n := int(floor(left / step))
	while float(n) * step < left + view.x:
		var x := float(n) * step + float((n * 37) % 5)
		var p: Vector2 = m._screen(x, g.stand_y(x))
		var col := Colors.rgb(String(colors[posmod(n * 7, colors.size())]))
		var h := 2 + posmod(n * 13, 4)
		c.draw_rect(Rect2(p.x, p.y - h, 1, h), Color(Colors.rgb("green") if colors.has("green") else col, 0.7))
		if posmod(n, 3) == 0:
			c.draw_rect(Rect2(p.x - 1, p.y - h - 2, 3, 2), Color(col, 0.95))
		n += 1
	# petals on the wind
	for i in int(40.0 * s):
		var col := Colors.rgb(String(colors[i % colors.size()]))
		var u := fposmod(float(t) * (0.12 + float(i % 5) * 0.02) + float(i) * 47.0, 170.0) / 170.0
		var px := fposmod(float(i) * 61.0 + float(t) * 0.3 - left * 0.7, view.x)
		c.draw_rect(Rect2(roundf(px + sin(u * 9.0 + float(i)) * 5.0), roundf(u * gy), 2, 1), Color(col, 0.85))
	# the black comes back as depth under everything; nothing says whose it is
	c.draw_rect(Rect2(0, gy, view.x, 2), Color(0.02, 0.02, 0.03, s))


static func _glow(m, c: CanvasItem, g, colors: Array) -> void:
	if colors.is_empty():
		return
	var at: Vector2 = m._screen(g.iris.x, g.iris.y - 16.0)
	var col := Colors.rgb(String(colors[(int(m.tick) / 90) % colors.size()]))
	for r in 3:
		c.draw_circle(at, 26.0 - float(r) * 7.0, Color(col, 0.05 + 0.03 * float(r)))


static func _fire(m, c: CanvasItem, g) -> void:
	var t: int = m.tick
	var at: Vector2 = m._screen(FIRE_X, g.stand_y(FIRE_X))
	var warm := Color("ffb257")
	for r in 4:
		c.draw_circle(at + Vector2(0, -6), 62.0 - float(r) * 13.0, Color(warm, 0.035 + 0.008 * sin(float(t) / 9.0 + float(r))))
	c.draw_rect(Rect2(at.x - 7, at.y - 2, 15, 2), Color("3a2b22"))
	for i in 5:
		var h := 4.0 + 5.0 * absf(sin(float(t) / (7.0 + float(i)) + float(i) * 1.7))
		c.draw_rect(Rect2(at.x - 5 + i * 2, at.y - 2 - h, 2, h), warm if i % 2 == 0 else Color("ffe9a8"))
	for i in 4:
		var u := fposmod(float(t) * 0.4 + float(i) * 17.0, 40.0) / 40.0
		c.draw_rect(Rect2(roundf(at.x + sin(float(i) * 2.0 + u * 5.0) * 5.0), at.y - 10 - u * 30.0, 1, 1), Color(warm, 1.0 - u))


## One candle for each ending seen, unlit wicks for the rest, and the count when she stands by them. Nothing at all until
## she has seen one.
static func _candles(m, c: CanvasItem, g, record: Array) -> void:
	if record.is_empty():
		return
	var flames := {"bloom": Color("ff8ad8"), "dawn": Color("ffd27a"), "ash": Color("c4c4c8"), "keeper": Color("8fd0ff"), "stay": Color("ffb257")}
	for i in ENDINGS.size():
		var x := MARK_X + float(i - 2) * 9.0
		var p: Vector2 = m._screen(x, g.stand_y(x))
		c.draw_rect(Rect2(p.x - 1, p.y - 5, 3, 5), Color("8a857c"))
		c.draw_rect(Rect2(p.x, p.y - 6, 1, 1), Color("15121a"))
		if record.has(ENDINGS[i]):
			var col: Color = flames[ENDINGS[i]]
			var h := 3.0 if (int(m.tick) / 8 + i) % 3 else 2.0
			c.draw_rect(Rect2(p.x - 2, p.y - 12, 5, 7), Color(col, 0.18))
			c.draw_rect(Rect2(p.x, p.y - 6 - h, 1, h), col)
	if absf(g.iris.x - MARK_X) <= MARK_NEAR:
		var at: Vector2 = m._screen(MARK_X, g.ground - 76.0)
		m._words_at(c, count_line(record), int(at.x), int(at.y), m.bone, 1, 0.9)


static func count_line(record: Array) -> String:
	return "%d OF %d ENDINGS SEEN" % [record.size(), ENDINGS.size()]


## The card for the ending where she stays (the other four are finale_view.gd's).
static func paint_stay_card(m, c: CanvasItem, card: int, fade_in: int) -> void:
	var t: int = m.end_t
	if t > 20:
		c.draw_rect(Rect2(Vector2.ZERO, m.VIEW), Color(Color("1b1410"), clampf(float(t - 20) / fade_in, 0.0, 1.0)))
	var a := clampf(float(t - fade_in) / 60.0, 0.0, 1.0)
	if t > fade_in:
		m._words_at(c, "SHE COULD NOT DO IT", int(m.VIEW.x / 2.0), 58, Color("ffd27a"), 2, a, Color(0, 0, 0, 0))
		m._words_at(c, "THE GRAY WAS WARM ENOUGH", int(m.VIEW.x / 2.0), 84, m.bone, 1, a * 0.8, Color(0, 0, 0, 0))
		c.draw_rect(Rect2(m.VIEW.x * 0.5 - 2, 124, 4, 4), Color("c4c4c8", a))
	if t > card:
		m._words(c, "%s  GO ON" % (m._pad_word("START") if m.on_pad else "R"), 156, m.bone, 1, 0.8 * clampf(float(t - card) / 60.0, 0.0, 1.0))
