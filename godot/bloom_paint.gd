extends RefCounted
## What color coming back looks like (bloom.gd holds how far). Placeholder pixels like the hub's own paint, drawn in the back
## layer over the level's picture and under the actors:
##
##   Gray Hollow (the hub)  each color's colored light spreads out from where its world is entered (the survivor's spot, or the
##                          way out to it), a soft dome that widens as it blooms, and the two colors the hub did not have
##                          accents for are given them: yellow, gold along every roof and a lit lamp glass; purple, dusk
##                          mist low along the lanes and violet panes (red, blue, green and orange already have theirs).
##   every other stage      she has been through before: a faint drifting glow of each color she has taken, on the far horizon,
##                          and motes of it rising, so the places that were once only their own color are not only that.
##                          (Not in a color's own world: that is its own look.)
##
## `m` is the Main node (`_screen`, the tick), `c` the canvas, `g` the Sim, `bloom` {color: 0..1}.

const Colors := preload("res://colors.gd")
const HomeAccents := preload("res://home_accents.gd")


static func paint(m, c: CanvasItem, g, bloom: Dictionary) -> void:
	if g.done and g.stage != "home":
		return
	if g.stage == "home" and g.hub != null:
		_hub(m, c, g, bloom)
	elif g.stage != "gray":
		_stage(m, c, g, bloom)


## Where a color's light starts in Gray Hollow, in world x.
static func anchor(g, color: String) -> float:
	for s: Dictionary in g.survivors.settled:
		if String(s.world) == color:
			return float(s.x)
	for d: Dictionary in g.hub.deps:
		var worlds: Array = d.worlds if d.has("worlds") else [{"world": d.get("world", "")}]
		for w: Dictionary in worlds:
			if String(w.world) == color:
				if d.has("door"):
					return float(d.door[0])
				if d.has("x0"):
					return (float(d.x0) + float(d.x1)) * 0.5
	return float(g.width) * (0.1 + 0.8 * float(Colors.slot_of(color)) / 12.0)


## A soft half-dome, nested rings of one color, standing on the ground line.
static func _dome(c: CanvasItem, at: Vector2, rx: float, ry: float, col: Color, a: float) -> void:
	for ring in 4:
		var f := 1.0 - float(ring) * 0.22
		var pts := PackedVector2Array()
		for i in 21:
			var t := PI * float(i) / 20.0
			pts.append(Vector2(at.x - cos(t) * rx * f, at.y - sin(t) * ry * f))
		c.draw_colored_polygon(pts, Color(col, a))


static func _hub(m, c: CanvasItem, g, bloom: Dictionary) -> void:
	var t: int = m.tick
	for k: String in bloom:
		var b := float(bloom[k])
		if b <= 0.0 or not g.owns(k):
			continue
		var col := Colors.rgb(k)
		var ax := anchor(g, k)
		var base: Vector2 = m._screen(ax, g.ground)
		var rx := 60.0 + 220.0 * b
		if base.x + rx < 0.0 or base.x - rx > 384.0:
			continue
		_dome(c, base, rx, 30.0 + 70.0 * b, col, 0.035 + 0.02 * b)
		# a few motes of it lifting off the ground
		for i in int(2.0 + 5.0 * b):
			var u := fposmod(float(t) * 0.25 + float(i) * 23.0, 90.0) / 90.0
			var p: Vector2 = m._screen(ax + sin(float(i) * 3.1 + u * 4.0) * rx * 0.7, g.ground - 6.0 - u * 70.0)
			c.draw_rect(Rect2(p.x, p.y, 1, 1), Color(col, (1.0 - u) * 0.8 * b))
	var by := float(bloom.get("yellow", 0.0))
	if by > 0.0 and g.owns("yellow"):
		_yellow(m, c, g, by)
	var bp := float(bloom.get("purple", 0.0))
	if bp > 0.0 and g.owns("purple"):
		_purple(m, c, g, bp)


static func _yellow(m, c: CanvasItem, g, b: float) -> void:
	var gold := Colors.rgb("yellow")
	for s: Array in HomeAccents._houses(g):
		var o: Vector2 = m._screen(float(s[0]), float(s[1]))
		if o.x > 400.0 or o.x + float(s[2]) < -20.0:
			continue
		var w := float(s[2]) * minf(1.0, b * 1.4)       # the gold runs along the roof as it comes
		c.draw_rect(Rect2(o.x, o.y - 1.0, w, 1), Color(gold, 0.95))
		c.draw_rect(Rect2(o.x, o.y, w, 1), Color(gold, 0.35))
	for lx: float in g.lanterns:
		var o: Vector2 = m._screen(lx, g.ground - 30.0)
		if o.x < -10.0 or o.x > 400.0:
			continue
		c.draw_rect(Rect2(o.x - 1.0, o.y - 1.0, 3, 3), Color(gold, 0.9 * b))


static func _purple(m, c: CanvasItem, g, b: float) -> void:
	var t: int = m.tick
	var vio := Colors.rgb("purple")
	for i in 7:
		var x: float = fposmod(float(i) * 530.0 + float(t) * 0.12, float(g.width))
		var o: Vector2 = m._screen(x, g.ground - 7.0 - float(i % 3) * 3.0)
		if o.x < -60.0 or o.x > 380.0:
			continue
		c.draw_rect(Rect2(o.x, o.y, 54, 2), Color(vio, 0.10 * b))
		c.draw_rect(Rect2(o.x + 8.0, o.y + 2.0, 38, 1), Color(vio, 0.07 * b))
	for s: Array in HomeAccents._houses(g):
		var o: Vector2 = m._screen(float(s[0]) + float(s[2]) * 0.2, float(s[1]) + 22.0)
		if o.x < -10.0 or o.x > 400.0 or float(s[1]) + 22.0 > g.ground - 12.0:
			continue
		c.draw_rect(Rect2(o.x, o.y, 4, 6), Color(vio, 0.8 * b))


## An earlier stage: faint glows on the far horizon and motes, one set per color she has taken that is not this stage's own.
static func _stage(m, c: CanvasItem, g, bloom: Dictionary) -> void:
	var t: int = m.tick
	var cam: Vector2 = m.eye_cam
	for k: String in bloom:
		var b := float(bloom[k])
		if b <= 0.0 or k == g.stage or not g.owns(k):
			continue
		var col := Colors.rgb(k)
		var slot := Colors.slot_of(k)
		# a patch of the far sky, parallaxed at a fifth of her speed, wrapping
		var wx := fposmod(float(slot) * 311.0 - cam.x * 0.2, 700.0) - 160.0
		var hy := 126.0 + float(slot % 3) * 6.0
		_dome(c, Vector2(wx, hy), 130.0, 34.0 * b, col, 0.03 * b)
		for i in 4:
			var u := fposmod(float(t) * 0.22 + float(i) * 29.0 + float(slot) * 7.0, 110.0) / 110.0
			var px := fposmod(float(slot) * 53.0 + float(i) * 83.0 - cam.x * 0.35, 400.0)
			c.draw_rect(Rect2(px, hy - u * 90.0, 1, 1), Color(col, (1.0 - u) * 0.5 * b))
