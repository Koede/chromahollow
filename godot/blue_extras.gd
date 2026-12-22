extends RefCounted
## The blue world's smaller drawings, as placeholder shapes in the cathedral's ramp: the sea things in the shallows (crab, eel,
## jellyfish, angler) and the bell-ringer's lesson (his bell, the puddle that falls and freezes over). `m` is main.gd: it
## lends its `_screen`, its `tick` and its `game`. Nothing here decides anything; the rules are in sim.gd.

const Sim := preload("res://sim.gd")
const SEA := ["crab", "eel", "jellyfish", "angler"]
const INK := Color("0b1220")
const BODY := Color("3b5b92")
const SHELL := Color("24385c")
const RIM := Color(0.55, 0.7, 1.0)
const FOAM := Color(0.85, 0.94, 1.0)
const ICE := Color(0.75, 0.9, 1.0)


static func is_sea(kind: String) -> bool:
	return SEA.has(kind)


## Whether this foe is showing its cue (the glint that says the blow lands CUE frames from now).
static func cueing(f: Sim.Foe) -> bool:
	return (f.state == "windup" or f.state == "again") and f.t >= int(f.spec.windup) - 23


static func paint_sea(m, c: CanvasItem, f: Sim.Foe) -> void:
	if f.state == "gone":
		return
	var at: Vector2 = m._screen(f.x, f.y)
	var tick: int = m.tick
	var dir := float(f.facing)
	var rim := RIM
	var body := BODY
	if f.frozen > 0:
		body = Color(0.45, 0.62, 0.85)
		rim = ICE
	if f.flash > 6:
		rim = Color.WHITE
	if f.state == "dead":
		var k := clampf(float(f.t) / float(f.spec.die), 0.0, 1.0)
		c.draw_rect(Rect2(at.x - 9, at.y - 4.0 + 3.0 * k, 18, 3), Color(body, 1.0 - 0.6 * k))
		c.draw_rect(Rect2(at.x - 9, at.y - 4.0 + 3.0 * k, 18, 1), Color(rim, 0.7 * (1.0 - k)))
		return
	var cue := cueing(f)
	var striking := f.state == "strike" or f.state == "again"
	match f.kind:
		"crab":
			var raise := 5.0 if cue else (1.0 if striking else 0.0)
			var step := (1.0 if tick % 16 < 8 else 0.0) if f.moving else 0.0
			c.draw_rect(Rect2(at.x - 8, at.y - 9, 16, 7), body)
			c.draw_rect(Rect2(at.x - 8, at.y - 9, 16, 1), rim)
			for i in 3:   # legs
				c.draw_rect(Rect2(at.x - 8 + i * 5.0 + step, at.y - 2, 1, 2), INK)
			for side: float in [-1.0, 1.0]:   # claws, lifted to pinch
				var cx := at.x + side * 10.0
				c.draw_rect(Rect2(cx - 2, at.y - 9 - raise, 4, 4), body)
				c.draw_rect(Rect2(cx - 2, at.y - 9 - raise, 4, 1), rim)
			c.draw_rect(Rect2(at.x + dir * 3.0 - 1, at.y - 11, 1, 2), FOAM)
			c.draw_rect(Rect2(at.x + dir * 3.0 + 2, at.y - 11, 1, 2), FOAM)
			if cue:
				c.draw_rect(Rect2(at.x + dir * 12.0 - 2, at.y - 15 - raise, 4, 1), Color(FOAM, 0.9))
		"eel":
			var lunge := 0.0
			if cue:
				lunge = -6.0
			elif striking:
				lunge = 8.0
			for i in 9:   # a ribbon of a body, wriggling
				var u := float(i) / 8.0
				var x := at.x - dir * (u * 18.0 - lunge)
				var y := at.y - 7.0 + sin(float(tick) / 5.0 - float(i) * 0.9) * (1.0 + u * 2.0)
				c.draw_rect(Rect2(x - 2, y, 4, 3), body)
				c.draw_rect(Rect2(x - 2, y, 4, 1), rim)
			var hx := at.x + dir * (4.0 + lunge)
			c.draw_rect(Rect2(hx - 3, at.y - 9, 6, 5), body)
			c.draw_rect(Rect2(hx + dir * 1.0, at.y - 8, 1, 1), FOAM)
			if cue:
				c.draw_rect(Rect2(hx + dir * 4.0, at.y - 12, 2, 1), Color(FOAM, 0.9))
				c.draw_rect(Rect2(hx + dir * 4.0, at.y - 5, 2, 1), Color(FOAM, 0.9))
		"jellyfish":
			var bob := sin(float(tick) / 18.0) * 2.0
			var mid := Vector2(at.x, at.y - 22.0 + bob)
			var pulse := 1.0 + (0.25 if cue else 0.0)
			c.draw_circle(mid, 9.0 * pulse, Color(body, 0.9))
			c.draw_rect(Rect2(mid.x - 9 * pulse, mid.y, 18 * pulse, 3), Color(body, 0.9))
			c.draw_arc(mid, 9.0 * pulse, PI, TAU, 14, rim, 1.0)
			for i in 5:
				var tx := mid.x - 7.0 + i * 3.5
				var len := 10 + (i % 2) * 4 + (6 if striking else 0)
				for r in len:
					var wob := sin(float(tick) / 7.0 + float(i) * 1.3 - float(r) * 0.4) * 1.2
					c.draw_rect(Rect2(roundf(tx + wob), mid.y + 3.0 + r, 1, 1), Color(rim, 0.55))
			if cue:
				c.draw_rect(Rect2(mid.x - 4, mid.y + 12, 8, 1), Color(FOAM, 0.9))
		"angler":
			var gape := 7.0 if striking else (3.0 if cue else 0.0)
			c.draw_rect(Rect2(at.x - 16, at.y - 20, 32, 18), body)
			c.draw_rect(Rect2(at.x - 16, at.y - 20, 32, 1), rim)
			c.draw_rect(Rect2(at.x + dir * 12.0 - 2, at.y - 16 - gape * 0.5, 6, 2), INK)       # the mouth
			for i in 4:
				c.draw_rect(Rect2(at.x + dir * (8.0 + i * 3.0) - 1, at.y - 16 - gape * 0.5, 1, 3), FOAM)
			c.draw_rect(Rect2(at.x + dir * 8.0 - 1, at.y - 15, 2, 2), FOAM)                    # its eye
			# the stalk, bending over its head, and the lure: it glints for the whole of the cue
			var lure := Vector2(at.x + dir * 14.0, at.y - 36.0 + sin(float(tick) / 12.0) * 2.0)
			c.draw_line(Vector2(at.x - dir * 2.0, at.y - 20), lure, rim, 1.0)
			var glow := 0.35 + 0.15 * sin(float(tick) / 6.0)
			if cue:
				glow = 1.0
			c.draw_circle(lure, 4.5, Color(FOAM, 0.18 * glow))
			c.draw_circle(lure, 2.0, Color(FOAM, glow))
			c.draw_rect(Rect2(at.x - dir * 18.0 - 2, at.y - 14, 4, 6), body)                   # the tail


## The ringer's lesson: his bell on its bracket and a puddle on the floor beside a low step. The puddle falls when he rings
## and freezes over when he touches it. The ringer himself is drawn here too, so the whole lesson is one picture.
static func paint_lesson(m, c: CanvasItem) -> void:
	var game = m.game
	if game.lesson.is_empty():
		return
	var ls: Dictionary = game.lesson
	var g: float = game.ground
	var tick: int = m.tick
	var t := int(ls.t)
	var bell: Vector2 = m._screen(float(ls.bell), g)
	var swing := 0.0
	if t >= game.LESSON_RING and t < game.LESSON_RING + 90:
		swing = sin(float(t - game.LESSON_RING) * 0.5) * 3.0 * (1.0 - float(t - game.LESSON_RING) / 90.0)
	# the bell, hung from a bracket over the walk
	c.draw_rect(Rect2(bell.x - 1, bell.y - 62, 2, 12), INK)
	c.draw_rect(Rect2(bell.x - 8, bell.y - 62, 16, 2), INK)
	c.draw_colored_polygon(PackedVector2Array([bell + Vector2(-4 + swing, -50), bell + Vector2(4 + swing, -50), bell + Vector2(8 + swing, -38), bell + Vector2(-8 + swing, -38)]), Color("3a4f72"))
	c.draw_rect(Rect2(bell.x - 8 + swing, bell.y - 38, 16, 1), RIM)
	# the step, and the puddle in front of it
	var p0: Vector2 = m._screen(float(ls.puddle[0]), g)
	var wide: float = float(ls.puddle[1]) - float(ls.puddle[0])
	c.draw_rect(Rect2(p0.x + wide + 2, p0.y - 6, 18, 6), Color("1b2c4a"))
	c.draw_rect(Rect2(p0.x + wide + 2, p0.y - 6, 18, 1), Color("6f93c9"))
	var water := float(ls.water)
	var ice := float(ls.ice)
	if ice < 1.0:
		var h := maxf(1.0, 6.0 * water)
		c.draw_rect(Rect2(p0.x, p0.y - h, wide, h), Color(0.16, 0.36, 0.7, 0.8))
		for i in int(wide / 6.0):
			var sx := p0.x + fposmod(float(tick) * 0.3 + i * 6.0, wide)
			c.draw_rect(Rect2(roundf(sx), p0.y - h, 2, 1), Color(0.7, 0.85, 1.0, 0.7))
	if ice > 0.0:
		var w := wide * ice
		c.draw_rect(Rect2(p0.x, p0.y - 2, w, 2), Color(ICE, 0.9))
		c.draw_rect(Rect2(p0.x, p0.y - 2, w, 1), Color(1, 1, 1, 0.9))
		c.draw_rect(Rect2(p0.x + 3, p0.y - 4, maxf(0.0, w - 6.0), 2), Color(ICE, 0.6))
	# the ringer: a hooded figure; he reaches for the bell's rope, then points at the water, then touches it
	var o: Vector2 = m._screen(float(ls.rx), g)
	c.draw_rect(Rect2(o.x - 3, o.y - 22, 7, 22), Color("0d1424"))
	c.draw_circle(Vector2(o.x + 0.5, o.y - 25), 3.2, Color("0d1424"))
	c.draw_rect(Rect2(o.x - 3, o.y - 22, 1, 22), RIM)
	var arm := Vector2(10, -40)
	if t >= 0 and t < game.LESSON_RING and t >= game.LESSON_WALK:
		arm = Vector2(7, -34)
	elif t >= game.LESSON_RING + game.LESSON_FALL + 20 and t < game.LESSON_END:
		arm = Vector2(14, -2)
	c.draw_line(Vector2(o.x + 2, o.y - 17), Vector2(o.x + arm.x * 0.6 + 2, o.y + arm.y * 0.6 - 4 + 20), Color("4a3a2c"), 1.0)
	if t >= game.LESSON_WALK and t < game.LESSON_RING + 20:
		c.draw_line(Vector2(bell.x + 5, bell.y - 38), Vector2(bell.x + 5 + swing * 0.5, bell.y - 18), Color("4a3a2c"), 1.0)   # the rope
