extends RefCounted
## Iris's scarf. It is simulated as she moves, one step to a tick, and painted behind her body
## sprite (her baked pictures have no scarf: see `runScarf` in docs/studio/tools/bake-lib.js, which
## also bakes where the neck is and how her back leans on every frame).
##
## It is the art guide's scarf (docs/studio/js/23-cloth.js, 21-character.js) made to answer any
## motion: a chain of equal lengths, each held to the space behind her back, so it can neither
## stretch nor cut through her. Each length feels the air a moment later than the one before it,
## and the push of her own accelerations: a jump kicks it down and then up, the top of the arc
## lifts it into an arch, a fast fall pulls it up over her head, a landing whips it down.
## It is drawn as a strip of knitting laid along the chain, in shade where the cloth turns over, with a
## band of color for every boss she has beaten.

const Colors := preload("res://colors.gd")

const SEGS := 11
const SUB := 6               # steps of the drawn curve to each length
const SEG_LEN := 6.2          # the longest scarf of the build, 1.55 times its hanging length
const SLEW := 0.16            # the most a length may turn in one tick
const GRAVITY := 0.31         # what a body in free fall does not feel
const HALF := 4.6             # half the height of the knitted sheet's strip, with the soft edge it is drawn with
const REPEAT := 32.0          # how far the knitting runs before its picture begins again
const FRINGE := 8.0
const WOOL := Color("f4f2ed")

var ang := PackedFloat64Array()
var spin := PackedFloat64Array()
var wave := PackedFloat64Array()
var pts := PackedVector2Array()      # where each length ends, in the world (pts[0] is the neck)
var air: Array[Vector2] = []
var sv := Vector2.ZERO               # her smoothed velocity
var psv := Vector2.ZERO
var last := Vector2.ZERO
var face := 1
var turning := 0
var tm := 0
var ready := false
var apex := 0.0                      # how much of the top of an arc she is in, 0 to 1


func _init() -> void:
	ang.resize(SEGS)
	spin.resize(SEGS)
	wave.resize(SEGS)
	pts.resize(SEGS + 1)


func reset(neck: Vector2, f: int, back: float) -> void:
	face = f
	ang.fill(back + 1.0)
	spin.fill(0.0)
	sv = Vector2.ZERO
	psv = Vector2.ZERO
	air.clear()
	last = neck
	turning = 0
	ready = true
	for k in 24:
		air.append(Vector2(-0.42, 0.0))
	_lay(neck, 1.0e9)


## One tick. neck: where the scarf starts (world); v: how far she moved this tick; back: the lean
## of her back; floor_y: the ground line under her feet; aloft: she is in the air and free.
func step(neck: Vector2, v: Vector2, f: int, back: float, floor_y: float, aloft: bool) -> void:
	if not ready or v.length() > 40.0 or neck.distance_to(last) > 60.0:
		reset(neck, f, back)
	tm += 1
	last = neck
	if f != face:
		# a turn: the chain is mirrored about her body in one step, so the cloth keeps its place
		# behind her instead of swinging round the front; the tick cap then eases it into the new air
		face = f
		turning = 0
	sv += (v - sv) * 0.5
	var breeze := 0.42 + 0.22 * sin(tm / 41.0) + 0.12 * sin(tm / 13.7)
	air.append(Vector2(-breeze - sv.x * face, -sv.y))
	if air.size() > 24:
		air.pop_front()
	var acc := sv - psv
	acc.y -= GRAVITY
	psv = sv
	var speed := minf(1.0, sv.length() * 0.9)
	var rise := clampf(absf(sv.y) / 4.0, 0.0, 1.0)
	# the top of an arc: in the air, and neither rising nor falling fast
	var want_apex := (1.0 - clampf(absf(sv.y) / 2.4, 0.0, 1.0)) if aloft else 0.0
	apex += (want_apex - apex) * 0.12
	var lo0 := back + 0.22 - 3.4 * clampf(turning / 14.0, 0.0, 1.0)
	if turning > 0:
		turning -= 1
	var floor_at := floor_y - 5.0
	var p := neck
	var lying := 0.0
	pts[0] = neck
	for i in SEGS:
		var u := i / float(SEGS - 1)
		var a: Vector2 = air[maxi(0, air.size() - 1 - int(roundf(i * 1.6)))]
		# the air she feels: rising she is hardly pushed down, falling she is pushed all the way up
		var down := a.y * (0.3 if a.y > 0.0 else 1.0)
		var level := atan2(-a.x, 0.62)
		var lift := 1.05 + 0.35 * minf(1.0, -a.x * 0.9) - u * 0.32
		# streaming behind her by her speed; her climbing or falling then turns it down or up
		var target := lift + 0.35 * level + (atan2(-a.x, down + 0.62) - level) * (0.3 + 0.5 * rise)
		# the arch: lifted at the neck, bending back down toward the tip
		target += apex * (0.85 - 1.7 * u)
		var w := sin(tm / (5.2 - 1.6 * speed) - i * 0.78)
		wave[i] = w
		target += 0.06 + w * (0.1 + 0.62 * pow(u, 1.25)) * (1.0 + 0.35 * speed)
		var lo := lo0
		var hi := back + (2.1 if i < 3 else 2.35)
		target = back + wrapf(target - back, -PI, PI)
		target = clampf(target, lo, hi)
		# what her own acceleration does to a length that is not part of her: it stays behind
		var tang := Vector2(-cos(ang[i]) * face, -sin(ang[i]))
		var kick := (-acc).dot(tang) * 0.05 * (i + 1.0) / SEGS
		spin[i] = (spin[i] + wrapf(target - ang[i], -PI, PI) * 0.16 + kick) * 0.8
		# no length turns more than SLEW in one tick, whatever kicked it: the cloth has weight
		var was := ang[i]
		var goes := clampf(back + wrapf(was + spin[i] - back, -PI, PI), lo, hi)
		ang[i] = was + clampf(wrapf(goes - was, -PI, PI), -SLEW, SLEW)
		spin[i] = clampf(spin[i], -SLEW, SLEW)
		if p.y + cos(ang[i]) * SEG_LEN > floor_at:
			var need := acos(clampf((floor_at - p.y) / SEG_LEN, -1.0, 1.0))
			# cloth on the floor never lies as a ruler: each length on it lifts a little more, the
			# more so when she is still, so it rests in a droop or an S
			var curl := 0.4 + 0.6 * (1.0 - clampf(sv.length() / 1.2, 0.0, 1.0))
			if i > 0:
				need += curl * (0.34 + 0.07 * minf(lying, 4.0))
				lying += 1.0
			ang[i] = minf(hi, maxf(ang[i], need))
			spin[i] = 0.0
		var q := Vector2(p.x - sin(ang[i]) * face * SEG_LEN, minf(floor_at, p.y + cos(ang[i]) * SEG_LEN))
		pts[i + 1] = q
		p = q
	# the cloth bends smoothly: each length is drawn a little toward the mean of its neighbours
	for i in range(1, SEGS - 1):
		ang[i] += 0.3 * ((ang[i - 1] + ang[i + 1]) * 0.5 - ang[i])
	p = neck
	for i in SEGS:
		p = Vector2(p.x - sin(ang[i]) * face * SEG_LEN, minf(floor_at, p.y + cos(ang[i]) * SEG_LEN))
		pts[i + 1] = p


func _lay(neck: Vector2, _unused: float) -> void:
	var p := neck
	pts[0] = neck
	for i in SEGS:
		p = Vector2(p.x - sin(ang[i]) * face * SEG_LEN, p.y + cos(ang[i]) * SEG_LEN)
		pts[i + 1] = p


## The scarf as it is drawn: a knitted strip (art/felt_scarf.webp, docs/studio/figures/thread.py) laid along the chain, cut
## into short lengths so that each can take its own color. shift: the move from world to screen that keeps the neck on her
## neck. colors: the color ids on it, neck to tip, one band for each boss she has beaten (GAME_DESIGN "the scarf as a trophy
## record"). alpha: below 1 it thins out (she is dying). flat: one color for all of it.
## Returns {points, colors, uvs, indices}, for RenderingServer.canvas_item_add_triangle_array.
func ribbon(shift: Vector2, colors: Array, alpha: float, flat: Color) -> Dictionary:
	# up to four are separate stripes; more move up toward the neck and close ranks, until past eight they touch
	var count := colors.size()
	var start := 0.28 if count <= 4 else 0.14
	var pitch := 0.165 if count <= 4 else (0.94 - start) / count
	var wide := 0.095 if count <= 4 else (pitch * 0.65 if count <= 8 else pitch)
	# the centerline is a smooth curve through the points
	var sp := PackedVector2Array()
	for i in SEGS:
		var p0 := pts[maxi(0, i - 1)] + shift
		var p1 := pts[i] + shift
		var p2 := pts[i + 1] + shift
		var p3 := pts[mini(SEGS, i + 2)] + shift
		for k in SUB:
			sp.append(p1.cubic_interpolate(p2, p0, p3, k / float(SUB)))
	sp.append(pts[SEGS] + shift)
	var n := sp.size()
	# its two edges; it is narrow where it twists
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	up.resize(n)
	dn.resize(n)
	for i in n:
		var d := (sp[mini(n - 1, i + 1)] - sp[maxi(0, i - 1)]).normalized()
		var t := i / float(n - 1)
		var half := HALF * (0.86 + 0.14 * sin(t * 3.1)) * (0.62 + 0.38 * absf(cos(t * 5.2 - tm / 11.0)))
		up[i] = sp[i] + Vector2(-d.y, d.x) * half
		dn[i] = sp[i] + Vector2(d.y, -d.x) * half
	var points := PackedVector2Array()
	var tints := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var along := 0.0
	for i in n:                              # the last length is the fringe
		var last := i == n - 1
		var out := (sp[n - 1] - sp[n - 2]).normalized() * FRINGE
		var a0 := up[i]
		var b0 := dn[i]
		var a1 := a0 + out if last else up[i + 1]
		var b1 := b0 + out if last else dn[i + 1]
		var gs := (minf(i + 0.5, n - 1.0)) / float(n - 1)
		var tint := WOOL
		for k in count:
			if gs >= start + k * pitch and gs <= start + k * pitch + wide:
				tint = Colors.rgb(colors[k])
		# the side turned to the sky is lit; where the cloth turns over it is in shade
		var wv: float = wave[mini(SEGS - 1, i / SUB)]
		tint = tint.darkened(clampf(-wv * 0.34, 0.0, 0.34)) if wv < 0.0 else tint.lightened(wv * 0.12)
		if flat.a > 0.0:
			tint = flat
		tint.a = alpha
		var long := sp[i].distance_to(sp[mini(n - 1, i + 1)])
		var u0 := 0.0 if last else along / REPEAT
		var u1 := FRINGE / REPEAT if last else (along + long) / REPEAT
		var v0 := 0.5 if last else 0.0
		var flip := a0.y > b0.y              # the sheet is lit from its upper edge
		var at := points.size()
		points.append_array([a0, a1, b1, b0])
		tints.append_array([tint, tint, tint, tint])
		var va := v0 + (0.5 if flip else 0.0)
		var vb := v0 + (0.0 if flip else 0.5)
		uvs.append_array([Vector2(u0, va), Vector2(u1, va), Vector2(u1, vb), Vector2(u0, vb)])
		indices.append_array([at, at + 1, at + 2, at, at + 2, at + 3])
		along += long
	return {"points": points, "colors": tints, "uvs": uvs, "indices": indices}
