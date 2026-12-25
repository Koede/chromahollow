class_name FoeArt
extends RefCounted
## The foes of the worlds after the red husks, drawn in code in their own shapes. Until now each borrowed a husk's or the bell
## keeper's pictures; here each has its own silhouette in its world's ink with a rim of the world's color, so a pike, a
## bandager, a thorn or a mourner reads at once and no two worlds' foes look alike. Poses follow the foe's state (rest, walk, a
## windup that lifts the weapon back, a strike that throws it out, a stagger that rocks the body, a collapse). Nothing here
## blinks and the cue is always the weapon: lifted, then thrown.

const Colors := preload("res://colors.gd")
const Sim := preload("res://sim.gd")

const KINDS := ["pike", "bulwark", "hookman", "dropper", "scrambler", "warden", "lieutenant",
	"stitcher", "bandager", "gurney", "drop", "clot", "matron",
	"thorn", "creeper", "sporecap", "gardener",
	"mourner", "pallbearer", "weeper", "hearthwarden",
	"foreman", "curator", "groundskeeper", "harbormaster", "astronomer", "impresario"]   # the leaning worlds' keepers

const WORLD := {"pike": "red", "bulwark": "red", "hookman": "red", "dropper": "red", "scrambler": "red", "warden": "red", "lieutenant": "red",
	"stitcher": "purple", "bandager": "purple", "gurney": "purple", "drop": "purple", "clot": "purple", "matron": "purple",
	"thorn": "green", "creeper": "green", "sporecap": "green", "gardener": "green",
	"mourner": "blue", "pallbearer": "blue", "weeper": "blue", "hearthwarden": "orange",
	"foreman": "vermilion", "curator": "amber", "groundskeeper": "lime", "harbormaster": "teal", "astronomer": "indigo", "impresario": "magenta"}


static func handles(kind: String) -> bool:
	return KINDS.has(kind)


static func _ink(world: String) -> Color:
	var c := Colors.rgb(world)
	return Color(c.r * 0.12, c.g * 0.12, c.b * 0.12)


static func _poly(c: CanvasItem, pts: PackedVector2Array, ink: Color, rim: Color) -> void:
	c.draw_colored_polygon(pts, ink)
	var closed := pts.duplicate()
	closed.append(pts[0])
	c.draw_polyline(closed, rim, 1.0)


static func _box(c: CanvasItem, r: Rect2, ink: Color, rim: Color) -> void:
	c.draw_rect(r, ink)
	c.draw_rect(r, rim, false, 1.0)


## A leaning body: feet at `at`, a torso that tapers up to the shoulders, a head, its lean in pixels at the head.
static func _body(c: CanvasItem, at: Vector2, tall: float, half: float, lean: float, ink: Color, rim: Color, f: int) -> Vector2:
	var sh := Vector2(at.x + lean * 0.7, at.y - tall * 0.72)
	var torso := PackedVector2Array([Vector2(at.x - half * 0.7, at.y - tall * 0.3), Vector2(sh.x - half * 0.8, sh.y),
		Vector2(sh.x + half * 0.8, sh.y), Vector2(at.x + half * 0.7, at.y - tall * 0.3)])
	_poly(c, torso, ink, rim)
	# legs: two, apart a little more while it walks
	var spread := half * 0.5
	for s: float in [-1.0, 1.0]:
		var foot := at.x + s * spread
		c.draw_rect(Rect2(foot - 2.0, at.y - tall * 0.32, 4.0, tall * 0.32), ink)
		c.draw_line(Vector2(foot - 2.0, at.y - tall * 0.32), Vector2(foot - 2.0, at.y), rim, 1.0)
		c.draw_line(Vector2(foot + 2.0, at.y - tall * 0.32), Vector2(foot + 2.0, at.y), Color(rim, 0.5), 1.0)
	var head := Vector2(at.x + lean, at.y - tall * 0.88)
	return head


## Where the pose puts the weapon: [windup lift 0..1, thrust out 0..1, lean px, stagger rock]
static func _pose(f: Sim.Foe) -> Array:
	var cue := float(f.spec.get("cue", 21))
	match f.state:
		"windup", "drop_tell", "tell", "toss_tell":
			var w := clampf(float(f.t) / maxf(cue, 1.0), 0.0, 1.0)
			return [w, 0.0, -2.0 * w, 0.0]
		"again":
			return [0.7, 0.0, -2.0, 0.0]
		"strike", "charge", "toss":
			return [0.0, 1.0, 3.0, 0.0]
		"recover", "skid", "toss_recover":
			return [0.0, 0.5, 1.0, 0.0]
		"stagger", "launched", "fall":
			return [0.0, 0.0, -4.0, sin(float(f.t) * 0.7) * 1.5]
		"guard":
			return [0.0, 0.0, 0.0, 0.0]
	return [0.0, 0.0, 0.0, 0.0]


static func paint(m, c: CanvasItem, f: Sim.Foe) -> void:
	if f.state == "gone":
		return
	var world: String = WORLD.get(f.kind, "red")
	var col := Colors.rgb(world)
	var ink := _ink(world)
	var rim := Color(col.lightened(0.35), 0.8)
	var eye := col.lightened(0.7)
	if f.flash > 6:
		rim = Color.WHITE
		eye = Color.WHITE
	var at: Vector2 = m._screen(f.x, f.y)
	var tall := float(f.spec.tall) if f.spec.has("tall") else 44.0
	var half := maxf(float(f.spec.get("girth", 9.0)), 6.0)
	var d := float(f.facing)
	var tk: int = m.tick
	if f.state == "dead":
		_corpse(c, at, f, ink, rim, tall, half, d)
		return
	var p := _pose(f)
	var lift: float = p[0]
	var out: float = p[1]
	var lean: float = (p[2] as float) * d + (p[3] as float)
	var bob := 0.0
	if f.moving:
		bob = -1.0 if (tk / 8) % 2 == 0 else 0.0
	at.y += bob
	match f.kind:
		"pike":
			var head := _body(c, at, tall, half, lean, ink, rim, f.facing)
			_helm(c, head, 4.0, ink, rim, eye, d)
			# a long pike, drawn back over the shoulder in the windup and thrown level at the strike
			var grip := Vector2(at.x + d * 4.0, at.y - tall * 0.5)
			var tip := grip + Vector2(d * (14.0 + 36.0 * out - 8.0 * lift), -4.0 - 14.0 * lift + (-8.0 if f.spec.get("high_thrust", false) else 0.0) * out)
			c.draw_line(grip - Vector2(d * 14.0, 0.0), tip, ink, 3.0)
			c.draw_line(grip - Vector2(d * 14.0, 0.0), tip, rim, 1.0)
			_tip(c, tip, tip - grip, ink, rim, 5.0)
		"bulwark":
			var head := _body(c, at, tall, half + 4.0, lean, ink, rim, f.facing)
			_helm(c, head, 4.0, ink, rim, eye, d)
			var sx := at.x + d * (8.0 + 6.0 * out)
			_box(c, Rect2(sx - 4.0, at.y - tall * 0.9, 8.0, tall * 0.85), ink, rim)
			c.draw_line(Vector2(sx, at.y - tall * 0.88), Vector2(sx, at.y - tall * 0.1), Color(rim, 0.5), 1.0)
			if lift > 0.0 or out > 0.0:
				# a bell-less shoulder charge: the shield's edge lights
				c.draw_rect(Rect2(sx + d * 3.0, at.y - tall * 0.9, 1.0, tall * 0.85), eye)
		"hookman":
			var head := _body(c, at, tall, half, lean, ink, rim, f.facing)
			_helm(c, head, 4.0, ink, rim, eye, d)
			# a chain from the fist to a hook: held coiled, then thrown across the gap
			var fist := Vector2(at.x + d * 5.0, at.y - tall * 0.55)
			var reach := 10.0 + 70.0 * out - 6.0 * lift
			var hk := fist + Vector2(d * reach, -reach * 0.35 + 8.0 * lift)
			c.draw_line(fist, hk, Color(rim, 0.7), 1.0)
			c.draw_arc(hk, 4.0, -PI * 0.2, PI * 1.2, 8, rim, 2.0)
		"dropper":
			# crouched on the ceiling's drop: a squat body with its legs bowed out
			var cy := at.y - tall * 0.4
			c.draw_circle(Vector2(at.x, cy), half + 3.0, ink)
			c.draw_arc(Vector2(at.x, cy), half + 3.0, 0.0, TAU, 16, rim, 1.0)
			for s: float in [-1.0, 1.0]:
				c.draw_polyline(PackedVector2Array([Vector2(at.x + s * 6.0, cy + 2.0), Vector2(at.x + s * (12.0 + 3.0 * out), cy + 6.0), Vector2(at.x + s * 10.0, at.y)]), rim, 2.0)
				c.draw_polyline(PackedVector2Array([Vector2(at.x + s * 6.0, cy + 2.0), Vector2(at.x + s * (12.0 + 3.0 * out), cy + 6.0), Vector2(at.x + s * 10.0, at.y)]), ink, 1.0)
			c.draw_rect(Rect2(at.x + d * 2.0 - 1.0, cy - 3.0, 3.0, 2.0), eye)
		"scrambler":
			# low and four-legged, hunched, all quick
			var cy := at.y - tall * 0.5
			var body := PackedVector2Array([Vector2(at.x - 12.0, at.y - 4.0), Vector2(at.x - 8.0, cy - 4.0), Vector2(at.x + 8.0, cy - 4.0 + d * 0.0), Vector2(at.x + 12.0, at.y - 4.0)])
			_poly(c, body, ink, rim)
			var kick := (tk / 4) % 2 if f.moving else 0
			for k in 4:
				var lx := at.x - 9.0 + k * 6.0
				c.draw_line(Vector2(lx, at.y - 5.0), Vector2(lx + (3.0 if (k + kick) % 2 == 0 else -3.0), at.y), rim, 1.0)
			var hx := at.x + d * (11.0 + 5.0 * out)
			c.draw_circle(Vector2(hx, cy - 2.0), 4.0, ink)
			c.draw_arc(Vector2(hx, cy - 2.0), 4.0, 0.0, TAU, 10, rim, 1.0)
			c.draw_rect(Rect2(hx + d * 1.5 - 1.0, cy - 3.0, 2.0, 1.0), eye)
		"warden", "lieutenant":
			var big := f.kind == "warden"
			var head := _body(c, at, tall, half + (6.0 if big else 3.0), lean, ink, rim, f.facing)
			_helm(c, head, 5.0, ink, rim, eye, d)
			# horns on the warden's helm; a plume on the lieutenant's
			if big:
				for s: float in [-1.0, 1.0]:
					c.draw_line(head + Vector2(s * 4.0, -3.0), head + Vector2(s * 8.0, -10.0), rim, 2.0)
				var grip := Vector2(at.x + d * 6.0, at.y - tall * 0.5)
				var top := grip + Vector2(d * (6.0 + 22.0 * out), -26.0 + 40.0 * out + (-14.0 * lift))
				c.draw_line(grip, top, ink, 4.0)
				c.draw_line(grip, top, rim, 1.0)
				c.draw_rect(Rect2(top.x - 5.0, top.y - 3.0, 10.0, 6.0), ink)
				c.draw_rect(Rect2(top.x - 5.0, top.y - 3.0, 10.0, 6.0), rim, false, 1.0)
			else:
				c.draw_line(head + Vector2(-d * 3.0, -4.0), head + Vector2(-d * 11.0, -2.0 + 2.0 * sin(float(tk) / 7.0)), rim, 2.0)
				var grip := Vector2(at.x + d * 4.0, at.y - tall * 0.5)
				var tip := grip + Vector2(d * (20.0 + 64.0 * out - 14.0 * lift), -4.0 - 10.0 * lift)
				c.draw_line(grip - Vector2(d * 18.0, 0.0), tip, ink, 3.0)
				c.draw_line(grip - Vector2(d * 18.0, 0.0), tip, rim, 1.0)
				_tip(c, tip, tip - grip, ink, rim, 5.0)
		"foreman", "curator", "groundskeeper", "harbormaster", "astronomer", "impresario":
			# the keeper of a leaning color's world: a boss's height, one hat and one tool each, lifted and then thrown
			var head := _body(c, at, tall, half + 4.0, lean, ink, rim, f.facing)
			_helm(c, head, 5.0, ink, rim, eye, d)
			var grip := Vector2(at.x + d * 7.0, at.y - tall * 0.5)
			var tip := grip + Vector2(d * (8.0 + 34.0 * out - 4.0 * lift), -24.0 + 26.0 * out - 14.0 * lift)
			c.draw_line(grip - (tip - grip) * 0.3, tip, ink, 3.0)
			c.draw_line(grip - (tip - grip) * 0.3, tip, rim, 1.0)
			match f.kind:
				"foreman":   # a flat cap and a sledge
					_box(c, Rect2(head.x - 7.0, head.y - 7.0, 14.0, 3.0), ink, rim)
					_box(c, Rect2(tip.x - 7.0, tip.y - 5.0, 14.0, 9.0), ink, rim)
				"curator":   # a tall collar and an empty picture frame on a stick
					for s: float in [-1.0, 1.0]:
						c.draw_line(head + Vector2(s * 4.0, 3.0), head + Vector2(s * 10.0, -5.0), rim, 2.0)
					c.draw_rect(Rect2(tip.x - 6.0, tip.y - 8.0, 12.0, 15.0), rim, false, 2.0)
				"groundskeeper":   # a wide straw brim and open shears
					_box(c, Rect2(head.x - 12.0, head.y - 5.0, 24.0, 2.0), ink, rim)
					_box(c, Rect2(head.x - 5.0, head.y - 10.0, 10.0, 5.0), ink, rim)
					for s: float in [-1.0, 1.0]:
						c.draw_line(tip, tip + Vector2(d * 9.0, s * (2.0 + 5.0 * lift)), rim, 2.0)
				"harbormaster":   # a peaked cap and a boat hook
					_box(c, Rect2(head.x - 6.0, head.y - 10.0, 12.0, 5.0), ink, rim)
					c.draw_line(head + Vector2(0.0, -5.0), head + Vector2(d * 10.0, -5.0), rim, 2.0)
					c.draw_arc(tip + Vector2(d * 4.0, 1.0), 4.0, -PI, PI * 0.5, 8, rim, 2.0)
				"astronomer":   # a pointed hat and a lit sphere
					_poly(c, PackedVector2Array([head + Vector2(-8.0, -4.0), head + Vector2(8.0, -4.0), head + Vector2(-d * 3.0, -20.0)]), ink, rim)
					c.draw_circle(tip, 5.0, ink)
					c.draw_arc(tip, 5.0, 0.0, TAU, 12, rim, 1.0)
					c.draw_rect(Rect2(tip.x - 1.0, tip.y - 1.0, 2.0, 2.0), eye)
				"impresario":   # a top hat and a knobbed cane
					_box(c, Rect2(head.x - 5.0, head.y - 17.0, 10.0, 12.0), ink, rim)
					c.draw_line(head + Vector2(-9.0, -5.0), head + Vector2(9.0, -5.0), rim, 2.0)
					c.draw_circle(tip, 3.0, rim)
		"stitcher":
			var head := _body(c, at, tall, half - 1.0, lean, ink, rim, f.facing)
			_hood(c, head, 4.0, ink, rim, eye, d)
			# a long needle that draws a thread, lifted then run through
			var grip := Vector2(at.x + d * 4.0, at.y - tall * 0.52)
			var tip := grip + Vector2(d * (12.0 + 40.0 * out - 6.0 * lift), -6.0 * lift)
			c.draw_line(grip - Vector2(d * 6.0, 0.0), tip, rim, 1.0)
			c.draw_circle(grip - Vector2(d * 6.0, 0.0), 2.0, Color(rim, 0.0))
			var th := Colors.rgb("purple").lightened(0.2)
			c.draw_polyline(PackedVector2Array([grip - Vector2(d * 6.0, 0.0), grip - Vector2(d * 12.0, 8.0), grip - Vector2(d * 10.0, 16.0)]), Color(th, 0.8), 1.0)
		"bandager":
			var head := _body(c, at, tall, half + 1.0, lean, ink, rim, f.facing)
			_hood(c, head, 4.0, ink, rim, eye, d)
			# strips of cloth wound round the body; one is let go and runs out to wrap
			for k in 4:
				var y := at.y - tall * 0.3 - k * 6.0
				c.draw_line(Vector2(at.x - half * 0.7, y), Vector2(at.x + half * 0.7, y - 3.0), Color(rim, 0.55), 1.0)
			var from := Vector2(at.x + d * 5.0, at.y - tall * 0.55)
			var len := 8.0 + 110.0 * out - 6.0 * lift
			var prev := from
			for k in 1 + int(len / 8.0):
				var pt := from + Vector2(d * minf(float(k) * 8.0, len), sin(float(k) * 0.9 + float(tk) / 6.0) * 3.0)
				c.draw_line(prev, pt, Color(0.92, 0.88, 0.95, 0.85) if out > 0.0 else rim, 2.0)
				prev = pt
		"gurney":
			# a wheeled stretcher with a shape under a sheet: low and long, then it runs
			var top := at.y - tall
			_box(c, Rect2(at.x - half, top, half * 2.0, tall - 8.0), ink, rim)
			c.draw_line(Vector2(at.x - half + 2.0, top + 5.0), Vector2(at.x + half - 2.0, top + 5.0), Color(rim, 0.5), 1.0)
			var roll := float(tk) * 0.4 * d
			for s: float in [-1.0, 1.0]:
				var wx := at.x + s * (half - 5.0)
				c.draw_circle(Vector2(wx, at.y - 4.0), 4.0, ink)
				c.draw_arc(Vector2(wx, at.y - 4.0), 4.0, 0.0, TAU, 10, rim, 1.0)
				c.draw_line(Vector2(wx, at.y - 4.0), Vector2(wx + cos(roll) * 3.0, at.y - 4.0 + sin(roll) * 3.0), rim, 1.0)
			c.draw_rect(Rect2(at.x + d * (half - 8.0) - 1.0, top + 1.0, 3.0, 2.0), eye)
		"drop":
			# a bead of the purple run thick: a teardrop with a bright core, pulled long when it leaps
			var h := tall * (1.0 + 0.3 * out - 0.2 * lift)
			var w := half * (1.0 - 0.2 * out + 0.25 * lift)
			var tip := Vector2(at.x - d * 2.0 * out, at.y - h)
			var pts := PackedVector2Array([Vector2(at.x - w, at.y - 2.0), Vector2(at.x - w * 0.8, at.y - h * 0.4), tip, Vector2(at.x + w * 0.8, at.y - h * 0.4), Vector2(at.x + w, at.y - 2.0)])
			_poly(c, pts, ink, rim)
			c.draw_circle(Vector2(at.x + d * 1.0, at.y - h * 0.35), 2.0, eye)
		"clot":
			# a heavy knot of the stuff: lumps and a single dull eye, swelling before its blow
			var sw := 1.0 + 0.15 * lift
			var lumps := [Vector2(-5.0, -0.25), Vector2(5.0, -0.3), Vector2(0.0, -0.55), Vector2(-3.0, -0.8), Vector2(4.0, -0.8)]
			for l: Vector2 in lumps:
				var cc := Vector2(at.x + l.x * sw, at.y + l.y * tall)
				c.draw_circle(cc, (half * 0.7) * sw, ink)
			for l: Vector2 in lumps:
				var cc := Vector2(at.x + l.x * sw, at.y + l.y * tall)
				c.draw_arc(cc, (half * 0.7) * sw, PI * 1.1, PI * 1.9, 8, rim, 1.0)
			c.draw_circle(Vector2(at.x + d * 3.0, at.y - tall * 0.55), 2.0, eye)
			if out > 0.0:
				var fx := at.x + d * (half + 2.0)
				c.draw_rect(Rect2(minf(fx, fx + d * 22.0), at.y - tall * 0.5, 22.0, 8.0), ink)
		"matron":
			var head := _body(c, at, tall, half + 6.0, lean, ink, rim, f.facing)
			_hood(c, head, 6.0, ink, rim, eye, d)
			# a gown to the floor, a ring of keys at her belt and one long hand
			c.draw_polyline(PackedVector2Array([Vector2(at.x - half - 6.0, at.y), Vector2(at.x, at.y - tall * 0.32), Vector2(at.x + half + 6.0, at.y)]), rim, 1.0)
			for k in 3:
				c.draw_circle(Vector2(at.x - d * 8.0 + k * 2.0 * d, at.y - tall * 0.42 + sin(float(tk) / 9.0 + k) * 1.0), 1.5, eye)
			var hand := Vector2(at.x + d * (8.0 + 50.0 * out), at.y - tall * 0.55 - 14.0 * lift)
			c.draw_line(Vector2(at.x + d * 4.0, at.y - tall * 0.6), hand, ink, 4.0)
			c.draw_line(Vector2(at.x + d * 4.0, at.y - tall * 0.6), hand, rim, 1.0)
		"thorn":
			var head := _body(c, at, tall, half + 1.0, lean, ink, rim, f.facing)
			_hood(c, head, 4.0, ink, rim, eye, d)
			# thorns standing from the shoulders and back; the right arm a single long barb
			for k in 5:
				var bx := at.x - half * 0.7 + k * (half * 1.4 / 4.0)
				var by := at.y - tall * 0.72 + (k % 2) * 4.0
				c.draw_line(Vector2(bx, by), Vector2(bx - d * 2.0 + (k - 2) * 1.5, by - 7.0 - (k % 2) * 3.0), rim, 1.0)
			var grip := Vector2(at.x + d * 4.0, at.y - tall * 0.52)
			var tip := grip + Vector2(d * (8.0 + 38.0 * out - 5.0 * lift), -3.0 * lift)
			c.draw_line(grip, tip, ink, 3.0)
			c.draw_line(grip, tip, rim, 1.0)
			_tip(c, tip, tip - grip, ink, rim, 4.0)
		"creeper":
			# a low vine-snake, lifting its head to strike and throwing a tendril across
			var pts := PackedVector2Array()
			for k in 8:
				pts.append(Vector2(at.x - d * 22.0 + d * k * 5.0, at.y - 5.0 - sin(float(k) * 0.9 + float(tk) / 12.0) * 2.5 - (k * 0.6 if k > 4 else 0.0) * (1.0 + lift * 2.0)))
			c.draw_polyline(pts, ink, 6.0)
			c.draw_polyline(pts, rim, 1.0)
			var hd := pts[pts.size() - 1]
			c.draw_circle(hd, 4.0, ink)
			c.draw_arc(hd, 4.0, 0.0, TAU, 10, rim, 1.0)
			c.draw_rect(Rect2(hd.x + d * 1.0 - 1.0, hd.y - 1.0, 2.0, 1.0), eye)
			if out > 0.0:
				var end := hd + Vector2(d * 100.0 * out, 2.0)
				c.draw_line(hd, end, ink, 3.0)
				c.draw_line(hd, end, rim, 1.0)
		"sporecap":
			# a cap on a stalk that does not move; the gills glow and the cap swells before the jet
			var sw := 1.0 + 0.2 * lift
			c.draw_rect(Rect2(at.x - 3.0, at.y - tall * 0.6, 6.0, tall * 0.6), ink)
			c.draw_line(Vector2(at.x - 3.0, at.y - tall * 0.6), Vector2(at.x - 3.0, at.y), rim, 1.0)
			var cap := PackedVector2Array()
			for k in 9:
				var a := PI + PI * float(k) / 8.0
				cap.append(Vector2(at.x + cos(a) * half * 1.3 * sw, at.y - tall * 0.6 + sin(a) * tall * 0.38 * sw + 3.0))
			_poly(c, cap, ink, rim)
			for k in 3:
				c.draw_circle(Vector2(at.x - 5.0 + k * 5.0, at.y - tall * 0.78), 1.0, eye)
			if out > 0.0 or f.state == "strike":
				for k in 6:
					var jx := at.x + d * (8.0 + k * 16.0)
					c.draw_circle(Vector2(jx, at.y - tall * 0.6 + sin(float(k) + float(tk) / 3.0) * 3.0), 3.0 - k * 0.3, Color(eye, 0.7))
		"gardener":
			var head := _body(c, at, tall, half + 8.0, lean, ink, rim, f.facing)
			_hood(c, head, 6.0, ink, rim, eye, d)
			# a wide hat, leaves in it, and a pair of great shears
			c.draw_line(head + Vector2(-9.0, -4.0), head + Vector2(9.0, -4.0), rim, 2.0)
			for s: float in [-1.0, 1.0]:
				c.draw_line(head + Vector2(s * 5.0, -5.0), head + Vector2(s * 9.0, -9.0), eye, 1.0)
			var hand := Vector2(at.x + d * 6.0, at.y - tall * 0.5)
			var open := 0.9 - 0.8 * out
			var base := hand + Vector2(d * (6.0 + 16.0 * out), -18.0 * lift)
			for s: float in [-1.0, 1.0]:
				var tip := base + Vector2(d * 26.0, s * 26.0 * open * 0.4)
				c.draw_line(base, tip, ink, 3.0)
				c.draw_line(base, tip, rim, 1.0)
		"mourner":
			var head := _body(c, at, tall, half, lean, ink, rim, f.facing)
			_hood(c, head, 5.0, ink, rim, eye, d)
			# a veil that hangs from the hood and a long sleeve that reaches
			c.draw_line(head + Vector2(-4.0, 4.0), head + Vector2(-5.0, 18.0), Color(rim, 0.4), 1.0)
			c.draw_line(head + Vector2(4.0, 4.0), head + Vector2(5.0, 18.0), Color(rim, 0.4), 1.0)
			var shoulder := Vector2(at.x + d * 3.0, at.y - tall * 0.66)
			var hand := shoulder + Vector2(d * (6.0 + 70.0 * out - 4.0 * lift), 4.0 + 6.0 * (1.0 - out) - 14.0 * lift)
			c.draw_line(shoulder, hand, ink, 4.0)
			c.draw_line(shoulder, hand, rim, 1.0)
			c.draw_circle(hand, 2.5, ink)
		"pallbearer":
			var head := _body(c, at, tall, half + 2.0, lean, ink, rim, f.facing)
			_hood(c, head, 4.0, ink, rim, eye, d)
			# a coffin lid held in front like a door, tilting to bring its edge down
			var bx := at.x + d * (10.0 + 6.0 * out)
			var tilt := (lift * -5.0 + out * 8.0) * d
			var lid := PackedVector2Array([Vector2(bx - 5.0 + tilt, at.y - tall * 0.95), Vector2(bx + 5.0 + tilt, at.y - tall * 0.95),
				Vector2(bx + 6.0, at.y - tall * 0.1), Vector2(bx - 6.0, at.y - tall * 0.1)])
			_poly(c, lid, ink, rim)
			c.draw_line(Vector2(bx + tilt, at.y - tall * 0.9), Vector2(bx, at.y - tall * 0.15), Color(rim, 0.5), 1.0)
			c.draw_line(Vector2(bx - 3.0, at.y - tall * 0.6), Vector2(bx + 3.0, at.y - tall * 0.6), Color(rim, 0.5), 1.0)
		"weeper":
			var head := _body(c, at, tall, half + 8.0, lean, ink, rim, f.facing)
			_hood(c, head, 8.0, ink, rim, eye, d)
			# tears falling from the hood, a great arm brought down on the slam
			for k in 3:
				var ty := fmod(float(tk) * 0.8 + k * 9.0, 28.0)
				c.draw_rect(Rect2(head.x - 4.0 + k * 4.0, head.y + 6.0 + ty, 1.0, 3.0), Color(eye, 1.0 - ty / 28.0))
			var sh := Vector2(at.x + d * 4.0, at.y - tall * 0.7)
			var fist := sh + Vector2(d * (10.0 + 36.0 * out), -22.0 * lift + 24.0 * out)
			c.draw_line(sh, fist, ink, 7.0)
			c.draw_line(sh, fist, rim, 1.0)
			c.draw_circle(fist, 6.0, ink)
			c.draw_arc(fist, 6.0, 0.0, TAU, 12, rim, 1.0)
		"hearthwarden":
			var head := _body(c, at, tall, half + 8.0, lean, ink, rim, f.facing)
			_helm(c, head, 7.0, ink, rim, eye, d)
			# a brazier where the chest should be: a bed of coals that flares with the cue; and a long poker
			var core := Vector2(at.x, at.y - tall * 0.55)
			var heat := 0.45 + 0.25 * sin(float(tk) / 10.0) + 0.3 * lift + 0.3 * out
			if f.fed_cut:
				heat *= 0.4
			c.draw_circle(core, 8.0, Color(ink, 1.0))
			c.draw_circle(core, 6.0, Color(col, clampf(heat, 0.0, 1.0)))
			c.draw_circle(core, 3.0, Color(eye, clampf(heat, 0.0, 1.0)))
			for k in 3:
				c.draw_line(core + Vector2(-4.0 + k * 4.0, -6.0), core + Vector2(-4.0 + k * 4.0 + sin(float(tk) / 5.0 + k) * 2.0, -12.0 - k % 2 * 3.0), Color(col.lightened(0.3), 0.7 * clampf(heat, 0.0, 1.0)), 1.0)
			var grip := Vector2(at.x + d * 6.0, at.y - tall * 0.5)
			var tip := grip + Vector2(d * (10.0 + 50.0 * out - 8.0 * lift), -22.0 * lift + 10.0 * out)
			c.draw_line(grip - Vector2(d * 10.0, 0.0), tip, ink, 4.0)
			c.draw_line(grip - Vector2(d * 10.0, 0.0), tip, rim, 1.0)
			c.draw_rect(Rect2(tip.x - 2.0, tip.y - 2.0, 4.0, 4.0), Color(eye, clampf(heat, 0.2, 1.0)))


static func _helm(c: CanvasItem, head: Vector2, r: float, ink: Color, rim: Color, eye: Color, d: float) -> void:
	c.draw_circle(head, r, ink)
	c.draw_arc(head, r, 0.0, TAU, 12, rim, 1.0)
	c.draw_rect(Rect2(head.x + d * r * 0.3 - 1.0, head.y - 1.0, 3.0, 1.0), eye)


static func _hood(c: CanvasItem, head: Vector2, r: float, ink: Color, rim: Color, eye: Color, d: float) -> void:
	var pts := PackedVector2Array([Vector2(head.x - r, head.y + r), Vector2(head.x - r * 0.7, head.y - r * 0.6), Vector2(head.x, head.y - r * 1.3),
		Vector2(head.x + r * 0.7, head.y - r * 0.6), Vector2(head.x + r, head.y + r)])
	_poly(c, pts, ink, rim)
	c.draw_circle(Vector2(head.x + d * r * 0.3, head.y), 1.5, eye)


static func _tip(c: CanvasItem, tip: Vector2, dir: Vector2, ink: Color, rim: Color, size: float) -> void:
	var n := dir.normalized()
	var side := Vector2(-n.y, n.x)
	var pts := PackedVector2Array([tip + n * size, tip + side * size * 0.45, tip - side * size * 0.45])
	_poly(c, pts, ink, rim)


static func _corpse(c: CanvasItem, at: Vector2, f: Sim.Foe, ink: Color, rim: Color, tall: float, half: float, d: float) -> void:
	var fall := clampf(float(f.t) / maxf(float(f.spec.get("die", 40)) * 0.5, 1.0), 0.0, 1.0)
	var w := maxf(half, 10.0) + tall * 0.4 * fall
	var h := maxf(tall * (1.0 - fall), 5.0)
	var r := Rect2(at.x - w * 0.5, at.y - h, w, h)
	if f.kind in ["drop", "sporecap", "clot", "creeper"]:
		r = Rect2(at.x - half - 4.0, at.y - 4.0, (half + 4.0) * 2.0, 4.0)   # what is left on the ground
	c.draw_rect(r, ink)
	c.draw_rect(r, rim, false, 1.0)
