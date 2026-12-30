extends RefCounted
## What the last keeper's fight and the endings look and sound like (finale.gd has the rules; finale_art.gd draws the hall,
## the keeper, the hoard and the last pictures; tools/make_sounds_finale.py makes the sounds). The bloom is rings of color
## washing out from where the keeper stood. `paint` draws in the plain top layer (main.gd's
## `_paint_over`), `paint_end` is the card after the stage, `event` the sounds and bursts. Everything is asked of the Main
## node `m` (for `_screen`, `_burst`, `_play`, `_words`, the tick and `end_t`) and of the Sim `g`.

const Colors := preload("res://colors.gd")
const FinaleArt := preload("res://finale_art.gd")

const CARD := 900                 # frames of the end before it can be answered
const FADE_IN := 150              # frames the ending takes to fade the hall away (or to light it)
const BLOOM_SPREAD := 0.9         # px a frame that the bloom spreads outward from the keeper
const GRAY := Color("9a9a9e")
const GOLD := Color("ffe9a8")

## Keeping it: the color leaves the stage layer (the kingdom and the keeper) from the edges inward, toward her.
const DRAIN_SHADER := """
shader_type canvas_item;
uniform vec2 center;
uniform float radius;
varying vec2 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	float gray = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)) * 0.75;
	COLOR.rgb = mix(COLOR.rgb, vec3(gray), smoothstep(radius - 30.0, radius + 30.0, distance(pos, center)));
}
"""
const REACH := 480.0              # the drain's circle starts this far out from her ...
const DRAINED := 0.72             # ... and has closed by this much of the keeping; the last beads are still on their way
const SEEP := 0.06                # a bead swells and drips where it was for this long
const FLIGHT := 0.20              # ... and takes this long to reach her

const LINES := {
	"bloom": ["THE COLOR CAME HOME", "EVERY PLACE SHE HAD BEEN"],
	"dawn": ["SOME OF IT CAME HOME", "THE REST IS STILL OUT THERE"],
	"ash": ["A LITTLE CAME HOME", "GRAY HOLLOW WILL HAVE TO LEARN THE REST"],
	"keeper": ["SHE KEPT IT", "ALONE, AND GLOWING"]}


static func event(m, e: Dictionary) -> void:
	match String(e.type):
		"finale_begin":
			m.shake = maxi(m.shake, 10)
			m._play("k_wake")
		"finale_phase":
			m.shake = maxi(m.shake, 12)
			m._play("k_phase", 0.9 + 0.05 * float(e.n))
			m._burst(e.pos, 14, Color(Colors.rgb(String(e.phase)), 0.9) if Colors.has_color(String(e.phase)) else Color(GRAY, 0.9), 2.2, 0.06, 34)
		"keeper_stands":
			m._play("k_still")
			m.shake = maxi(m.shake, 6)
		"release_hint":
			m._play("tick", 0.6, -8.0)
		"release_begin":
			m._play("swell", 0.8, -2.0)
		"color_leaves":
			m._play("k_leave", 0.7 + 0.07 * float(e.n))
			m._burst(e.pos, 18, Color(Colors.rgb(String(e.color)), 0.95), 2.0, -0.03, 52)
		"keeper_smiles":
			m._play("k_smile")
		"first_color":
			m._play("k_leave", 0.5, -4.0)
		"bloom":
			m.shake = maxi(m.shake, 8)
			m._play("k_bloom", 1.0, 2.0)
			m._burst(e.pos, 36, Color(GOLD, 0.9), 3.2, 0.0, 70)
		"keep":
			m._play("k_take")
			m._play("k_drink", 1.0, 1.0)
			m.shake = maxi(m.shake, 10)
		"keeper_falls":
			m._play("k_fall")
		"ending":
			if m.stage == "final" and m.sfx.has("end_" + String(e.id)):   # walking away has no chord of its own
				m._play("end_" + String(e.id), 1.0, 2.0)
		"gate_hush":
			m._play("tick", 0.5, -8.0)
		"gate_open":
			m._play("rise", 0.6, -6.0)


## A frame of sound that no event carries: the rush of each blow as it is thrown, and how loud the hall is.
static func sound(m) -> void:
	var g = m.game
	var want := -60.0
	var now := ""
	if g.stage == "final" and g.finale != null and g.finale.keeper != null:
		var f = g.finale
		var k = f.keeper
		now = String(k.state)
		if f.mode == "fight":
			want = -11.0
		elif f.mode == "idle":
			want = -20.0
		elif f.mode == "stand":
			want = -22.0
		if now == "strike" and m.finale_was != "strike" and f.mode == "fight":
			var blow := String(k.spec.get("name", "sweep"))
			m._play("k_" + blow, 1.0, 0.0 if blow != "lash" else -3.0)
	m.finale_was = now
	_drain(m)
	m.hall.volume_db = lerpf(m.hall.volume_db, want, 0.04)


## How much of the kingdom she has drunk, 0 to 1: it runs while the keeper comes apart, and stays.
static func drunk(g) -> float:
	if g.stage != "final" or g.finale == null:
		return 0.0
	var f = g.finale
	if f.mode == "keep":
		return clampf(float(f.t) / float(f.KEEP_FRAMES - 10), 0.0, 1.0)
	return 1.0 if f.mode == "ended" and f.ending == "keeper" else 0.0


static func _drain(m) -> void:
	var q := drunk(m.game)
	if q <= 0.0:
		m.back.material = null
		m.drink = []
		return
	var g = m.game
	if m.drink.is_empty():
		_gather(m, g)
	if m.back.material == null:
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = DRAIN_SHADER
		m.back.material = mat
	m.back.material.set_shader_parameter("center", m.drink_at - (m.eye_cam - m.drink_eye))
	m.back.material.set_shader_parameter("radius", lerpf(REACH, -40.0, q / DRAINED))


## As she cuts: every piece of color where it is, when the gray reaches it, and where in her it goes.
static func _gather(m, g) -> void:
	m.drink_eye = m.eye_cam
	m.drink_at = m._screen(g.iris.x, g.iris.y - 34.0)
	var i := 0
	for n: Array in FinaleArt.nodes(m, g):
		var from: Vector2 = n[0]
		var leaves := clampf((REACH - from.distance_to(m.drink_at)) / (REACH + 40.0), 0.0, 1.0) * DRAINED
			# a place inside her for it to sink to
		var spot := Vector2(float((i * 5) % 7 - 3), float(-16 - (i * 11) % 34))
		m.drink.append({"from": from, "col": n[1], "leaves": leaves, "spot": spot})
		i += 1


## Each bead swells where its color was, drips, then draws across to her and is taken in. Her aura is the color of the one
## going into her now, so it turns over fast while they pour in.
static func _drink(m, c: CanvasItem, g) -> void:
	var q := drunk(g)
	var feet: Vector2 = m._screen(g.iris.x, g.iris.y) + Vector2(-3.0 * g.iris.facing, 0.0)   # her coat hangs behind her feet
	var shift: Vector2 = m.eye_cam - m.drink_eye
	var arrived: Array = []      # [how long ago (of q), color] for those just gone in
	for i in m.drink.size():
		var b: Dictionary = m.drink[i]
		var col: Color = b.col
		var age: float = q - float(b.leaves)
		if age <= 0.0:
			continue
		var since := age - SEEP - FLIGHT
		if since >= 0.0:
			if since < 0.05:
				arrived.append([since, col])
			continue
		if q >= 1.0:
			continue
		var from: Vector2 = (b.from as Vector2) - shift
		var to: Vector2 = feet + (b.spot as Vector2)
		if age < SEEP:
			var w := age / SEEP
			c.draw_circle(from, 1.0 + 2.0 * w, col)
			c.draw_line(from, from + Vector2(0, 7.0 * w), Color(col, 0.8), 2.0)
			continue
		var u := (age - SEEP) / FLIGHT
		var bend := from.lerp(to, 0.35) + Vector2(0, 30.0 + float(i % 5) * 8.0)
		var head := Vector2.ZERO
		var tail := PackedVector2Array()
		for k in 5:
			var w := clampf(u * u - 0.12 * float(4 - k) / 4.0, 0.0, 1.0)
			head = from.lerp(bend, w).lerp(bend.lerp(to, w), w)
			tail.append(head)
		c.draw_polyline(tail, Color(col, 0.7), 1.0)
		c.draw_circle(head, lerpf(2.5, 1.0, clampf((u - 0.7) / 0.3, 0.0, 1.0)), col)
	var mid := feet + Vector2(0.0, -30.0)
	if not arrived.is_empty():
		arrived.sort_custom(func(x, y): return x[0] < y[0])
		# among the newest few, a different one every other frame: fast, and always a color that has just gone in
		var now: Color = arrived[(m.tick / 2) % mini(arrived.size(), 5)][1]
		_aura_of(c, mid, now, 1.0)
	elif q >= 1.0 and not m.drink.is_empty():
		# all of it is in her: it still turns over, more softly
		_aura_of(c, mid, m.drink[(m.tick / 4 * 7) % m.drink.size()].col, 0.55)


## A soft glow standing off her shape: layers that thin outward, leaving her to be seen.
static func _aura_of(c: CanvasItem, mid: Vector2, col: Color, strength: float) -> void:
	for layer: Array in [[30.0, 52.0, 0.10], [24.0, 45.0, 0.13], [19.0, 39.0, 0.15], [14.0, 34.0, 0.16]]:
		var pts := PackedVector2Array()
		for k in 32:
			var a := float(k) / 32.0 * TAU
			pts.append(mid + Vector2(cos(a) * float(layer[0]), sin(a) * float(layer[1])))
		c.draw_colored_polygon(pts, Color(col, float(layer[2]) * strength))


## Everything the fight and the choice put on screen in the hall.
static func paint(m, c: CanvasItem, g) -> void:
	if g.stage != "final" or g.finale == null or g.finale.keeper == null:
		return
	var f = g.finale
	var k = f.keeper
	if f.mode == "fight" and k.state != "gone":
		_aura(m, c, f, k)
	if f.mode == "stand" or f.mode == "release":
		_stand_light(m, c, g, f, k)
	if drunk(g) > 0.0:
		_drink(m, c, g)
	if f.mode == "ended" and f.ending != "keeper":
		_bloom(m, c, g, f, k)
		_ground_black(m, c, g, f)


## While it fights, a ring of motes in the color it wields, turning round it.
static func _aura(m, c: CanvasItem, f, k) -> void:
	var col := FinaleArt.wielded(f, m.tick)
	var mid: Vector2 = m._screen(k.x, k.y - 46.0)
	for i in 14:
		var a := float(i) / 14.0 * TAU + float(m.tick) / 50.0
		var r := 34.0 + 3.0 * sin(float(m.tick) / 11.0 + float(i))
		c.draw_rect(Rect2(roundf(mid.x + cos(a) * r), roundf(mid.y + sin(a) * r * 1.4), 2, 2), Color(col, 0.75))


## Standing, it is waiting: a still warm light over it. Releasing, the colors she has let go rise as motes from her.
static func _stand_light(m, c: CanvasItem, g, f, k) -> void:
	var mid: Vector2 = m._screen(k.x, k.y - 50.0)
	var a: float = (0.10 + 0.04 * sin(float(m.tick) / 30.0)) * (1.0 - float(f.going()[0]))   # it gives way to the first color
	var floor_y: float = m._screen(0.0, g.ground).y
	for r in range(3):
		var half := 34.0 - r * 9.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(mid.x - half * 0.35, 0), Vector2(mid.x + half * 0.35, 0), Vector2(mid.x + half, floor_y), Vector2(mid.x - half, floor_y)]), Color(GOLD, a * 0.45))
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


## The bloom: rings of color washing out from the keeper's place, one for each color that was hers (more of them for a fuller
## ending), then flowers along the floor where they have passed.
static func _bloom(m, c: CanvasItem, g, f, k) -> void:
	var t: float = float(f.t) + float(maxi(0, m.end_t))
	var kit: Array = f.kit
	if kit.is_empty():
		return
	var centre: Vector2 = m._screen(k.x, g.ground - 50.0)
	var floor_y: float = m._screen(0.0, g.ground).y
	var full: bool = f.ending == "bloom"
	var lead := t * BLOOM_SPREAD * 2.0
	for i in kit.size():
		var col := Colors.rgb(String(kit[i]))
		var r := lead - float(i) * 26.0
		if i == 0 and f.first != "":
			# the first band is the light the keeper went into: it goes out from the rim it had, and its glow thins behind it
			var rim: float = FinaleArt.LIGHT[f.ending]
			r += rim
			c.draw_circle(centre, rim + lead * 0.5, Color(col.lightened(0.1), 0.6 * clampf(1.0 - t / 70.0, 0.0, 1.0)))
		if r <= 6.0:
			continue
		var settle := clampf((r - 200.0) / 200.0, 0.0, 1.0)
		c.draw_arc(centre, r, 0.0, TAU, 64, Color(col, lerpf(0.24, 0.0, settle)), 9.0)
		c.draw_arc(centre, r + 7.0, 0.0, TAU, 64, Color(col.lightened(0.4), lerpf(0.75, 0.0, settle)), 1.0)
		for j in 2:
			var ph := fmod(float(m.tick) * 0.01 + float(i) * 0.21 + float(j) * 0.5, 1.0)
			var x: float = m.VIEW.x * fposmod(float(i) * 0.618 + float(j) * 0.37, 1.0)
			c.draw_rect(Rect2(roundf(x), roundf(m.VIEW.y * (1.0 - ph)), 2, 2), Color(col.lightened(0.4), 1.0 - ph))
	c.draw_rect(Rect2(Vector2.ZERO, m.VIEW), Color(GOLD, (0.10 if full else 0.04) * clampf(t / 240.0, 0.0, 1.0)))
	var n := 90 if full else 34
	for i in n:
		var x := roundf(fposmod(float(i) * 47.0 - m.eye_cam.x, m.VIEW.x + 8.0))
		var grow := clampf((lead - absf(x - centre.x)) / 80.0, 0.0, 1.0)
		if grow <= 0.0:
			continue
		var h := roundf((3.0 + float((i * 11) % 7)) * grow)
		var col := Colors.rgb(String(kit[i % kit.size()]))
		c.draw_line(Vector2(x, floor_y), Vector2(x, floor_y - h), Color(0.25, 0.3, 0.22), 1.0)
		c.draw_rect(Rect2(x - 1, floor_y - h - 2, 3, 2), col)
		c.draw_rect(Rect2(x, floor_y - h - 2, 1, 1), col.lightened(0.6))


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
		var wash := Color(0.9, 0.88, 0.8) if light else Color(0.015, 0.015, 0.02)
		c.draw_rect(Rect2(Vector2.ZERO, m.VIEW), Color(wash, clampf(float(t - 20) / FADE_IN, 0.0, 1.0) * (0.85 if light else 1.0)))
	var ink: Color = Color(0.08, 0.07, 0.09) if light else m.bone
	var lines: Array = LINES.get(id, ["", ""])
	var a := clampf(float(t - FADE_IN) / 60.0, 0.0, 1.0)
	FinaleArt.vignette(m, c, id, g.finale.kit, t, clampf(float(t - FADE_IN) / 120.0, 0.0, 1.0))
	_eye(m, c, g, id, t)
	if t > FADE_IN:
		var title_col: Color = ink
		if id == "bloom":
			title_col = Color.from_hsv(fmod(float(t) / 240.0, 1.0), 0.55, 0.85)
		elif id == "keeper":
			title_col = GOLD
		m._words_at(c, String(lines[0]), int(m.VIEW.x / 2.0), 58, title_col, 2, a, Color(0, 0, 0, 0))
		m._words_at(c, String(lines[1]), int(m.VIEW.x / 2.0), 84, ink, 1, a * 0.8, Color(0, 0, 0, 0))
	if t > CARD:
		m._words(c, "%s  GO ON" % (m._pad_word("START") if m.on_pad else "R"), 156, ink, 1, 0.8 * clampf(float(t - CARD) / 60.0, 0.0, 1.0))


## Her eye in the last frame. The full bloom, the true ending, is the only place it shows a color nobody has seen: it turns through all of them.
static func _eye(m, c: CanvasItem, g, id: String, t: int) -> void:
	var at := Vector2(m.VIEW.x * 0.5, 126.0)
	var col: Color = GOLD
	match id:
		"bloom":
			col = Color.from_hsv(fmod(float(t) / 90.0, 1.0), 0.45, 1.0)
		"keeper":
			col = Color.from_hsv(fmod(float(t) / 400.0, 1.0), 0.8, 1.0)
		"ash":
			col = Color("c4c4c8")
	var a := clampf(float(t - FADE_IN) / 80.0, 0.0, 1.0)
	var size := 3.0 if id == "bloom" else 2.0
	var lid := Color(0.08, 0.07, 0.09, a) if id != "keeper" and id != "ash" else Color(m.bone, a)
	_one_eye(c, at, size, col, lid, a)
	if id == "bloom":
		# a second eye beside the other, open for once
		_one_eye(c, at + Vector2(-26, 0), size, col, lid, a * clampf(float(t - FADE_IN - 120) / 80.0, 0.0, 1.0))


static func _one_eye(c: CanvasItem, at: Vector2, size: float, col: Color, lid: Color, a: float) -> void:
	var w := size * 3.5
	var white := PackedVector2Array([at + Vector2(-w, 0), at + Vector2(-w * 0.4, -size * 1.5), at + Vector2(w * 0.4, -size * 1.5),
		at + Vector2(w, 0), at + Vector2(w * 0.4, size * 1.5), at + Vector2(-w * 0.4, size * 1.5)])
	c.draw_colored_polygon(white, Color(0.93, 0.92, 0.88, a))
	c.draw_circle(at, size * 1.3, Color(col, a))
	c.draw_circle(at, size * 0.55, Color(0.05, 0.04, 0.07, a))
	white.append(white[0])
	c.draw_polyline(white, Color(lid, lid.a * a), 1.0)
