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
## The picture is drawn here in the same few grays as the baked art: an outline, a lit edge, a
## shaded fold where the cloth turns over, and a band of color for every boss she has beaten.

const Colors := preload("res://colors.gd")

const SEGS := 11
const SUB := 3               # steps of the drawn curve to each length
const SEG_LEN := 6.2          # the longest scarf of the build, 1.55 times its hanging length
const WIDTH0 := 3.29
const FORK := 2.96
const SLEW := 0.16            # the most a length may turn in one tick
const GRAVITY := 0.31         # what a body in free fall does not feel
const OUTLINE := Color("0c0c0c")
const FILL := Color("bababa")
const LIGHT := Color("f0f0f0")
const LINE := Color("a8a8a8")
const SHADE := Color("696969")
const SHADE_LIGHT := Color("8a8a8a")
const BAYER := [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]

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


## The picture: an Image holding the scarf and where its top-left corner goes on screen.
## shift: the move from world to screen that keeps the neck on her neck. stripes: how many bands.
## colors: the color ids on it, neck to tip, one band for each boss she has beaten (GAME_DESIGN "the scarf as a trophy
## record"). alpha: below 1 thins it out in a dither (she is dying). flat: one color for all of it.
func image(shift: Vector2, colors: Array, alpha: float, flat: Color) -> Dictionary:
	var tints: Array = []        # [plain, lit, shaded] for each color
	for id: String in colors:
		var rgb := Colors.rgb(id)
		tints.append([rgb, rgb.lightened(0.4), rgb.darkened(0.45)])
	# up to four are separate stripes; more move up toward the neck and close ranks, until past eight they touch
	var count := tints.size()
	var start := 0.28 if count <= 4 else 0.14
	var pitch := 0.165 if count <= 4 else (0.94 - start) / count
	var wide := 0.095 if count <= 4 else (pitch * 0.65 if count <= 8 else pitch)
	var raw := PackedVector2Array()
	raw.resize(SEGS + 1)
	for i in SEGS + 1:
		raw[i] = pts[i] + shift
	# the centerline is a smooth curve through the points, three steps to a length
	var sp := PackedVector2Array()
	for i in SEGS:
		var p0 := raw[maxi(0, i - 1)]
		var p1 := raw[i]
		var p2 := raw[i + 1]
		var p3 := raw[mini(SEGS, i + 2)]
		for k in SUB:
			sp.append(p1.cubic_interpolate(p2, p0, p3, k / float(SUB)))
	sp.append(raw[SEGS])
	var n := sp.size()
	var lo := Vector2(1.0e9, 1.0e9)
	var hi := Vector2(-1.0e9, -1.0e9)
	for i in n:
		lo = lo.min(sp[i])
		hi = hi.max(sp[i])
	lo -= Vector2(10, 10)
	hi += Vector2(10, 10)
	var ox := int(floorf(lo.x))
	var oy := int(floorf(lo.y))
	var W := int(ceilf(hi.x)) - ox
	var H := int(ceilf(hi.y)) - oy
	var cell := PackedByteArray()
	cell.resize(W * H)
	# the two edges of the ribbon, which is narrow where it twists
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	up.resize(n)
	dn.resize(n)
	for i in n:
		var a := sp[maxi(0, i - 1)]
		var b := sp[mini(n - 1, i + 1)]
		var d := (b - a).normalized()
		var t := i / float(n - 1)
		var half := WIDTH0 * (1.2 + 0.25 * sin(t * 3.1)) * (0.5 + 0.5 * absf(cos(t * 5.2 - tm / 11.0)))
		up[i] = sp[i] + Vector2(-d.y, d.x) * half
		dn[i] = sp[i] + Vector2(d.y, -d.x) * half
	for i in n - 1:
		# which edge faces the light, the sky: the lit one is the higher on the screen
		var flip := (up[i].y + up[i + 1].y) > (dn[i].y + dn[i + 1].y)
		var wv: float = wave[mini(SEGS - 1, i / SUB)]
		var turned := wv < -0.35 and i >= SUB
		var glint := wv > 0.15
		var rows := int(ceilf(maxf(up[i].distance_to(dn[i]), up[i + 1].distance_to(dn[i + 1])) * 2.0)) + 1
		var cols := int(ceilf(SEG_LEN / SUB * 2.4)) + 2
		for sj in cols:
			var s := sj / float(cols - 1)
			var e0 := up[i].lerp(up[i + 1], s)
			var e1 := dn[i].lerp(dn[i + 1], s)
			var gs := (i + s) / float(n - 1)
			var band := -1
			for k in count:
				var u0 := start + k * pitch
				if gs >= u0 and gs <= u0 + wide:
					band = k
			for vj in rows:
				var v := vj / float(rows - 1)
				var vv := 1.0 - v if flip else v
				var px := int(floorf(e0.x + (e1.x - e0.x) * v)) - ox
				var py := int(floorf(e0.y + (e1.y - e0.y) * v)) - oy
				if px < 0 or py < 0 or px >= W or py >= H:
					continue
				var code := 1
				if turned:
					code = 4 if vv < 0.22 else 3
				elif glint and vv < 0.3:
					code = 2
				elif vv > 0.78:
					code = 5
				if band >= 0:
					code = 10 + band * 3 + (1 if code == 2 else (2 if code == 3 or code == 4 else 0))
				cell[py * W + px] = code
	# the notch in the end
	var tip := n - 1
	var dir := (sp[tip] - sp[tip - 1]).normalized()
	var notch := sp[tip] - dir * FORK
	var tmin := Vector2(minf(minf(up[tip].x, dn[tip].x), notch.x), minf(minf(up[tip].y, dn[tip].y), notch.y))
	var tmax := Vector2(maxf(maxf(up[tip].x, dn[tip].x), notch.x), maxf(maxf(up[tip].y, dn[tip].y), notch.y))
	for y in range(int(floorf(tmin.y)) - oy, int(ceilf(tmax.y)) - oy + 1):
		for x in range(int(floorf(tmin.x)) - ox, int(ceilf(tmax.x)) - ox + 1):
			if x < 0 or y < 0 or x >= W or y >= H:
				continue
			if _in_tri(Vector2(x + ox + 0.5, y + oy + 0.5), up[tip], dn[tip], notch):
				cell[y * W + x] = 0
	# the picture, with an outline on the pixels at the edge
	var data := PackedByteArray()
	data.resize(W * H * 4)
	for y in H:
		for x in W:
			var c := int(cell[y * W + x])
			if c == 0:
				continue
			if alpha < 1.0 and (BAYER[(y + oy) & 3][(x + ox) & 3] + 0.5) / 16.0 >= alpha:
				continue
			var color: Color
			var edge := x == 0 or y == 0 or x == W - 1 or y == H - 1 \
				or cell[y * W + x - 1] == 0 or cell[y * W + x + 1] == 0 \
				or cell[(y - 1) * W + x] == 0 or cell[(y + 1) * W + x] == 0
			if edge:
				color = OUTLINE
			elif c >= 10:
				var band := (c - 10) / 3
				var kind := (c - 10) % 3
				color = tints[band][kind]
			else:
				match c:
					2: color = LIGHT
					3: color = SHADE
					4: color = SHADE_LIGHT
					5: color = LINE
					_: color = FILL
			if flat.a > 0.0:
				color = flat
			var o := (y * W + x) * 4
			data[o] = int(color.r * 255.0)
			data[o + 1] = int(color.g * 255.0)
			data[o + 2] = int(color.b * 255.0)
			data[o + 3] = 255
	return {"image": Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, data), "at": Vector2(ox, oy)}


static func _in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2 := (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3 := (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))
