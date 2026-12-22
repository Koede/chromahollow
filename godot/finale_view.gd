extends RefCounted
## What the last keeper's hall and the endings look and sound like (finale.gd has the rules, companion.gd the creature).
## Placeholder pixels, like the other worlds': the keeper borrows the Matron's clip, the hoard is a heap of colored shards,
## the bloom is bands of color washing out from where the keeper stood. `paint` draws in the plain top layer (main.gd's
## `_paint_over`), `paint_end` is the card after the stage, `event` the sounds and bursts. Everything is asked of the Main
## node `m` (for `_screen`, `_burst`, `_play`, `_words`, the tick and `end_t`) and of the Sim `g`.

const Colors := preload("res://colors.gd")

const CARD := 900                 # frames of the end before it can be answered
const FADE_IN := 150              # frames the ending takes to fade the hall away (or to light it)
const BLOOM_SPREAD := 0.9         # px a frame that the bloom spreads outward from the keeper
const GRAY := Color("9a9a9e")
const GOLD := Color("ffe9a8")

const LINES := {
	"bloom": ["THE COLOR CAME HOME", "EVERY PLACE SHE HAD BEEN"],
	"true": ["THE COLOR CAME HOME", "ALL OF IT. AND ONE MORE"],
	"dawn": ["SOME OF IT CAME HOME", "THE REST IS STILL OUT THERE"],
	"ash": ["A LITTLE CAME HOME", "GRAY HOLLOW WILL HAVE TO LEARN THE REST"],
	"keeper": ["SHE KEPT IT", "ALONE, AND GLOWING"]}


static func event(m, e: Dictionary) -> void:
	match String(e.type):
		"finale_begin":
			m.shake = maxi(m.shake, 10)
			m._play("thud", 0.55)
		"finale_phase":
			m.shake = maxi(m.shake, 12)
			m._play("bell", 0.55 + 0.06 * float(e.n), -2.0)
			m._burst(e.pos, 14, Color(Colors.rgb(String(e.phase)), 0.9) if Colors.has_color(String(e.phase)) else Color(GRAY, 0.9), 2.2, 0.06, 34)
		"keeper_stands":
			m._play("swell", 0.5, -2.0)
			m.shake = maxi(m.shake, 6)
		"hidden_eye":
			m._play("chime", 1.6, -2.0)
			m._burst(e.pos, 12, Color(GOLD, 0.9), 1.4, -0.02, 40)
		"release_hint":
			m._play("tick", 0.6, -8.0)
		"release_begin":
			m._play("swell", 0.8, -2.0)
		"color_leaves":
			m._play("chime", 0.6 + 0.09 * float(e.n), -3.0)
			m._burst(e.pos, 18, Color(Colors.rgb(String(e.color)), 0.95), 2.0, -0.03, 52)
		"keeper_smiles":
			m._play("swell", 1.2, -4.0)
		"bloom":
			m.shake = maxi(m.shake, 8)
			m._play("swell", 1.5)
			m._burst(e.pos, 36, Color(GOLD, 0.9), 3.2, 0.0, 70)
		"keep":
			m._play("glance", 0.6)
			m.shake = maxi(m.shake, 10)
		"keeper_falls":
			m._play("crash", 0.6)
		"keeper_ending":
			m._play("swell", 0.5)
		"companion_found":
			m._play("chime", 1.8, -3.0)
			m._burst(e.pos, 8, Color(GRAY, 0.9), 1.0, -0.02, 30)
		"companion_hum":
			m._play("tick", 1.9, -10.0)
			m._burst(e.pos, 3, Color(GOLD, 0.7), 0.6, -0.02, 24)
		"gate_hush":
			m._play("tick", 0.5, -8.0)
		"gate_open":
			m._play("rise", 0.6, -6.0)


## The creature, wherever it is, and in the hall everything the fight and the choice put on screen.
static func paint(m, c: CanvasItem, g) -> void:
	_companion(m, c, g)
	if g.stage != "final" or g.finale == null or g.finale.keeper == null:
		return
	var f = g.finale
	var k = f.keeper
	_hoard(m, c, g, f, k)
	if f.mode == "fight" and k.state != "gone":
		_aura(m, c, f, k)
	if f.mode == "stand" or f.mode == "release":
		_stand_light(m, c, g, f, k)
	if f.mode == "ended" and f.ending != "keeper":
		_bloom(m, c, g, f, k)
	if f.mode == "ended" and f.ending != "keeper":
		_ground_black(m, c, g, f)


## The creature: a small gray body with two ears and one pale eye, a hop behind her.
static func _companion(m, c: CanvasItem, g) -> void:
	var co = g.companion
	if co == null or co.spot.is_empty() and not co.found:
		return
	var waiting: bool = co.waiting()
	if not waiting and not co.found:
		return
	var at: Vector2 = m._screen(co.x, co.y)
	if at.x < -12.0 or at.x > m.VIEW.x + 12.0:
		return
	var bob := 0.0 if waiting else roundf(absf(sin(float(m.tick) / 9.0)) * 1.5)
	var body := Color("8d8d93") if not waiting else Color("66666c")
	var dark := Color("3b3b40")
	var x := roundf(at.x)
	var y := roundf(at.y - bob)
	c.draw_rect(Rect2(x - 4, y - 5, 8, 5), body)
	c.draw_rect(Rect2(x - 3, y - 6, 6, 1), body)
	c.draw_rect(Rect2(x - 4, y - 8, 2, 2), body)
	c.draw_rect(Rect2(x + 2, y - 8, 2, 2), body)
	c.draw_rect(Rect2(x - 4, y - 1, 2, 1), dark)
	c.draw_rect(Rect2(x + 2, y - 1, 2, 1), dark)
	var look := 1 if co.facing > 0 else -1
	var blink: bool = int(m.tick) % 150 < 6
	if not blink:
		c.draw_rect(Rect2(x + look * 2 - 1, y - 4, 2, 2), Color("e8e8ee"))
	if not waiting:
		c.draw_rect(Rect2(x - look * 5, y - 3, 2, 1), body)   # a tail


## The heap of color she brought, one shard to a color, at the keeper's seat. It thins as the colors leave her.
static func _hoard(m, c: CanvasItem, g, f, k) -> void:
	var seat: Vector2 = m._screen(k.home + 46.0, g.ground)
	var kit: Array = f.kit if not f.kit.is_empty() else []
	if kit.is_empty():
		for id: String in Colors.ids():
			if g.owns(id):
				kit.append(id)
	for i in kit.size():
		var id: String = kit[i]
		if f.released.has(id):
			continue
		var col := Colors.rgb(id)
		var h := 5 + (i * 7) % 9
		var x := roundf(seat.x + float(i - kit.size() / 2) * 4.0)
		var pulse := 0.75 + 0.25 * sin(float(m.tick) / 18.0 + float(i))
		c.draw_rect(Rect2(x, seat.y - h, 3, h), Color(col, pulse))
		c.draw_rect(Rect2(x, seat.y - h, 3, 1), Color(col.lightened(0.5), pulse))


## While it fights, a ring of motes in the color it wields, turning round it.
static func _aura(m, c: CanvasItem, f, k) -> void:
	var ph: String = f.phase_name()
	var col := GRAY
	if f.phase_name() == "prism":
		col = Color.from_hsv(fmod(float(m.tick) / 120.0, 1.0), 0.7, 1.0)
	elif Colors.has_color(ph):
		col = Colors.rgb(ph)
	var mid: Vector2 = m._screen(k.x, k.y - 46.0)
	for i in 14:
		var a := float(i) / 14.0 * TAU + float(m.tick) / 50.0
		var r := 30.0 + 3.0 * sin(float(m.tick) / 11.0 + float(i))
		c.draw_rect(Rect2(roundf(mid.x + cos(a) * r), roundf(mid.y + sin(a) * r * 1.5), 2, 2), Color(col, 0.75))


## Standing, it is waiting: a still warm light over it. Releasing, the colors she has let go rise as motes from her.
static func _stand_light(m, c: CanvasItem, g, f, k) -> void:
	var mid: Vector2 = m._screen(k.x, k.y - 50.0)
	var a := 0.10 + 0.04 * sin(float(m.tick) / 30.0)
	for r in range(3):
		c.draw_rect(Rect2(mid.x - 24 + r * 6, mid.y - 44 + r * 6, 48 - r * 12, 88 - r * 12), Color(GOLD, a * 0.6))
	if f.mode == "stand" and f.hold > 0:
		# the stillness: a small ring that closes as she stays
		var frac := float(f.hold) / float(f.RELEASE_HOLD)
		var p: Vector2 = m._screen(g.iris.x, g.iris.y - 50.0)
		for i in 12:
			if float(i) / 12.0 <= frac:
				var an := float(i) / 12.0 * TAU - PI / 2.0
				c.draw_rect(Rect2(roundf(p.x + cos(an) * 7.0), roundf(p.y + sin(an) * 7.0), 1, 1), Color(GOLD, 0.8))
	for i in f.released.size():
		var id: String = f.released[i]
		var col := Colors.rgb(id)
		for j in 3:
			var ph := fmod(float(m.tick) * 0.012 + float(i) * 0.37 + float(j) * 0.31, 1.0)
			var from: Vector2 = m._screen(g.iris.x, g.iris.y - 30.0)
			c.draw_rect(Rect2(roundf(from.x + (float(i) - float(f.released.size()) / 2.0) * 9.0 * ph), roundf(from.y - ph * 90.0), 2, 2), Color(col, 1.0 - ph))


## The bloom: bands of color washing out from the keeper's place, one for each color that was hers (more of them for a fuller
## ending), and gold over everything for the full one.
static func _bloom(m, c: CanvasItem, g, f, k) -> void:
	var t: float = float(f.t) + float(maxi(0, m.end_t))
	var kit: Array = f.kit
	var centre: Vector2 = m._screen(k.x, g.ground)
	var cols := kit.size()
	if cols == 0:
		return
	var width: float = m.VIEW.x
	var full: bool = f.ending == "bloom" or f.ending == "true"
	for i in cols:
		var col := Colors.rgb(String(kit[i]))
		var x0 := width * float(i) / float(cols)
		var wdt := width / float(cols)
		var dist := absf(x0 + wdt * 0.5 - centre.x)
		var reach := clampf((t * BLOOM_SPREAD * 2.0 - dist) / 90.0, 0.0, 1.0)
		if reach <= 0.0:
			continue
		var strength := (0.28 if full else 0.16) * reach
		c.draw_rect(Rect2(x0, 0, wdt, m.VIEW.y), Color(col, strength))
		# a few of its motes in the air
		for j in 2:
			var ph := fmod(float(m.tick) * 0.01 + float(i) * 0.21 + float(j) * 0.5, 1.0)
			c.draw_rect(Rect2(roundf(x0 + wdt * (0.2 + 0.6 * fmod(float(i * 7 + j * 3), 5.0) / 5.0)), roundf(m.VIEW.y * (1.0 - ph)), 2, 2), Color(col.lightened(0.4), reach * (1.0 - ph)))


## The black comes back with the bloom: a dark line under her feet and along the hall's floor, and the shapes taking their
## outlines. Nothing says whose it is.
static func _ground_black(m, c: CanvasItem, g, f) -> void:
	var t: float = float(f.t) + float(maxi(0, m.end_t))
	var a := clampf(t / 180.0, 0.0, 1.0)
	var y: Vector2 = m._screen(0.0, g.ground)
	c.draw_rect(Rect2(0, y.y, m.VIEW.x, 2), Color(0.02, 0.02, 0.03, a))
	c.draw_rect(Rect2(0, y.y + 2, m.VIEW.x, 6), Color(0.02, 0.02, 0.03, a * 0.25))
	var p: Vector2 = m._screen(g.iris.x, g.iris.y)
	c.draw_rect(Rect2(p.x - 6, p.y - 1, 12, 2), Color(0.02, 0.02, 0.03, a * 0.7))   # her own shadow


## The card after the stage.
static func paint_end(m, c: CanvasItem, g) -> void:
	if g.finale == null:
		return
	var id: String = g.finale.ending
	if id == "":
		return
	var t: int = m.end_t
	var light: bool = id != "keeper" and id != "ash"
	if t > 20:
		var wash := Color(0.97, 0.94, 0.85) if id == "true" else (Color(0.9, 0.88, 0.8) if light else Color(0.015, 0.015, 0.02))
		c.draw_rect(Rect2(Vector2.ZERO, m.VIEW), Color(wash, clampf(float(t - 20) / FADE_IN, 0.0, 1.0) * (0.85 if light else 1.0)))
	var ink: Color = Color(0.08, 0.07, 0.09) if light else m.bone
	var lines: Array = LINES.get(id, ["", ""])
	var a := clampf(float(t - FADE_IN) / 60.0, 0.0, 1.0)
	_eye(m, c, g, id, t)
	if t > FADE_IN:
		var title_col: Color = ink
		if id == "true":
			title_col = Color.from_hsv(fmod(float(t) / 240.0, 1.0), 0.55, 0.85)
		elif id == "keeper":
			title_col = GOLD
		m._words_at(c, String(lines[0]), int(m.VIEW.x / 2.0), 58, title_col, 2, a, Color(0, 0, 0, 0))
		m._words_at(c, String(lines[1]), int(m.VIEW.x / 2.0), 84, ink, 1, a * 0.8, Color(0, 0, 0, 0))
	if t > CARD:
		m._words(c, "%s  GO ON" % ("START" if m.on_pad else "R"), 156, ink, 1, 0.8 * clampf(float(t - CARD) / 60.0, 0.0, 1.0))


## Her eye in the last frame. The true ending is the only place it shows a color nobody has seen: it turns through all of them.
static func _eye(m, c: CanvasItem, g, id: String, t: int) -> void:
	var at := Vector2(m.VIEW.x * 0.5, 126.0)
	var col: Color = GOLD
	match id:
		"true":
			col = Color.from_hsv(fmod(float(t) / 90.0, 1.0), 0.45, 1.0)
		"keeper":
			col = Color.from_hsv(fmod(float(t) / 400.0, 1.0), 0.8, 1.0)
		"ash":
			col = Color("c4c4c8")
	var a := clampf(float(t - FADE_IN) / 80.0, 0.0, 1.0)
	var size := 3 if id == "true" else 2
	c.draw_rect(Rect2(at.x - size * 2, at.y - 1, size * 4, 2), Color(col, a * 0.25))
	c.draw_rect(Rect2(at.x - size, at.y - size, size * 2, size * 2), Color(col, a))
	if id == "true":
		# the hidden eye beside the other, open for once
		c.draw_rect(Rect2(at.x - size * 5, at.y - size, size * 2, size * 2), Color(col, a * clampf(float(t - FADE_IN - 120) / 80.0, 0.0, 1.0)))
