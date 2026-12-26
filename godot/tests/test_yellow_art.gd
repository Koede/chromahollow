extends SceneTree
## Checks for the Golden Sanctum's looks and sounds (slice 9): that the baked pictures agree with the
## level, that they keep to the yellow ramp, that a hall's light follows its lamps, that the Sanctum has no
## shadows until the Keeper falls, and that its sounds are there.
## Run: godot --headless --path godot -s tests/test_yellow_art.gd

const Sim := preload("res://sim.gd")
const FoeArt := preload("res://foe_art.gd")
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func luma(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114


## Hue in degrees, and the pixel's saturation, for the ramp check.
func hue_of(c: Color) -> float:
	return c.h * 360.0


func run() -> void:
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/atlas.json"))
	check("the atlas has a yellow world", atlas.has("yellow"))
	var art: Dictionary = atlas.yellow
	var g := Sim.new("yellow")
	var tiers: Array = art.tiers
	check("four halls: the Forecourt, the Reflectory, the Works and the Lenswalk", tiers.size() == 4)
	# ---- the pictures agree with the level
	var edge := 0.0
	var contiguous := true
	var floors_agree := true
	for i in tiers.size():
		var h: Dictionary = tiers[i]
		contiguous = contiguous and float(h.x) - edge >= 0.0 and float(h.x) - edge <= 40.0   # a lift shaft stands between two halls
		edge = float(h.x) + float(h.w)
		# each hall's picture stands where the level's floor is, at its start and at its end (the Forecourt ends in a
		# step up to the first lift, so only its start is looked at)
		var here := absf(g.stand_y(float(h.x) + 10.0) - float(h.floor)) < 0.5 \
			and (i == 0 or absf(g.stand_y(float(h.x) + float(h.w) - 10.0) - float(h.floor)) < 0.5)
		if not here:
			print("  hall %s: picture floor %s, level floor %s .. %s" % [h.name, h.floor, g.stand_y(float(h.x) + 10.0), g.stand_y(float(h.x) + float(h.w) - 10.0)])
		floors_agree = floors_agree and here
	check("the halls run in order from the foot of the level to its far wall, with only a lift shaft between them", contiguous and absf(edge - float(g.width)) < 0.5)
	check("every hall stands on the floor the level has there", floors_agree and tiers[0].floor == g.ground)
	check("the hall floors are the ones the lifts climb between: one above the next", tiers[1].floor < tiers[0].floor and tiers[2].floor < tiers[1].floor and tiers[3].floor < tiers[2].floor)
	for h: Dictionary in tiers:
		var ok := true
		for v: String in ["dead", "lit"]:
			ok = ok and FileAccess.file_exists("res://art/" + String(h[v].file)) and int(h[v].w) == int(h.w)
		check("%s: a dead picture and a lit one, as wide as the hall" % h.name, ok)
	var lv: Dictionary = Sim.level("yellow")
	var camera_climb: float = -36.0 - float(lv.top)   # the camera rests 36 above the art's top and climbs to the level's top
	for key: String in ["far", "mid"]:
		var d: Dictionary = art[key]
		check("%s: tall enough for the whole climb at its own speed" % key, float(d.ext) >= camera_climb * float(d.vslide) - 1.0 and int(d.h) >= 216 + int(d.ext))
		check("%s: wide enough for the whole slide at its own speed" % key, int(d.w) >= 384 + int((float(g.width) - 384.0) * float(d.slide)))
	check("the sky is taller than the screen, to be laid over the climb", int(art.sky.tall) > 216 and int(art.sky.h) == int(art.sky.tall))
	check("the stone tile is a square of 64, dead and lit", int(art.mass.dead.w) == 64 and int(art.mass.lit.h) == 64)
	# ---- the ramp: no orange and no green anywhere, near-black to pale cream, lit halls lighter than dead ones
	var files: Array = [art.sky.file, art.far.file, art.mid.file, art.mass.dead.file, art.mass.lit.file]
	for h: Dictionary in tiers:
		files.append(h.dead.file)
		files.append(h.lit.file)
	var off_hue := 0
	var checked := 0
	var darkest := 1.0
	var palest := 0.0
	for f: String in files:
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://art/" + f))
		for y in range(0, img.get_height(), 3):
			for x in range(0, img.get_width(), 3):
				var c := img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				checked += 1
				var l := luma(c)
				darkest = minf(darkest, l)
				palest = maxf(palest, l)
				if c.s > 0.2 and (hue_of(c) < 44.0 or hue_of(c) > 58.0):
					off_hue += 1
	check("every pixel of every picture is a yellow of the ramp (%d looked at, %d off-hue)" % [checked, off_hue], off_hue == 0 and checked > 100000)
	check("the ramp runs from near-black umber to pale cream", darkest < 0.08 and palest > 0.9)
	for h: Dictionary in tiers:
		var means := []
		for v: String in ["dead", "lit"]:
			var img := Image.load_from_file(ProjectSettings.globalize_path("res://art/" + String(h[v].file)))
			var total := 0.0
			var n := 0
			for y in range(0, img.get_height(), 4):
				for x in range(0, img.get_width(), 4):
					var c := img.get_pixel(x, y)
					if c.a > 0.5:
						total += luma(c)
						n += 1
			means.append(total / maxf(1.0, float(n)))
		check("%s: the lit picture is much lighter than the dead one (%.2f against %.2f)" % [h.name, means[1], means[0]], means[1] > means[0] + 0.2)
	# ---- a cue keeps its rimmed core: the umber of its rim is far darker than the pale of its core
	var main_script: GDScript = load("res://main.gd")
	var consts: Dictionary = main_script.get_script_constant_map()
	check("a cue's pale core and its umber rim are far apart in value", luma(consts.PALE_YELLOW) - luma(consts.INK_YELLOW) > 0.8)
	# ---- the front end
	var m: Node2D = load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m._begin("yellow")
	check("the Sanctum is its own world", m.world == "yellow" and m.art.has("tiers"))
	check("in the Sanctum the pale and the dark are yellows", m.bone == consts.PALE_YELLOW and m.ink == consts.INK_YELLOW)
	check("her light there is yellow, and the view shader lays it on her", m._sheened() and m._sheen() == consts.YELLOW_SHEEN)
	check("no shadows until the Keeper falls", m._no_shadows())
	# the Keeper's picture says what the rules say: a raised staff is the slam, open plates can be cut
	var sheet: Dictionary = m.atlas.clips["foe_vigil"]
	var keeper: Sim.Foe = m.game.vigil
	var was: String = keeper.state
	var shows := func(state: String, t: int, anim: String) -> bool:
		keeper.state = state
		keeper.t = t
		var i := FoeArt.frame_of(sheet, keeper, 0, "yellow") - int(sheet.anim[anim][0])
		return i >= 0 and i < int(sheet.anim[anim][1])
	check("the Keeper raises its staff only for a slam", shows.call("slam_windup", 30, "windup") and shows.call("halo_windup", 30, "rest") and shows.call("fire", 10, "rest"))
	check("its plates are open only when it can be cut", shows.call("stagger", 5, "stagger") and shows.call("slam_recover", 1, "stagger")
		and shows.call("slam_recover", int(keeper.spec.open) + 1, "rest") and shows.call("halo_recover", 5, "rest") and shows.call("beam_recover", 5, "rest"))
	keeper.state = was
	keeper.t = 0
	m._update_halls()
	var start_lit: Array = m.hall_lit.duplicate()
	# a hall's light follows its own lamps: light the Reflectory's sockets and only its hall brightens
	var game: Sim = m.game
	for sk: Dictionary in game.light.sockets.values():
		if sk.x >= float(tiers[1].x) and sk.x < float(tiers[1].x) + float(tiers[1].w):
			sk.lit = true
			sk.done = true
	var biggest_step := 0.0
	for i in 200:
		var before: float = m.hall_lit[1]
		m._update_halls()
		biggest_step = maxf(biggest_step, absf(float(m.hall_lit[1]) - before))
	check("the Reflectory brightens when its sockets burn", float(m.hall_lit[1]) > float(start_lit[1]) + 0.5)
	check("the Works (a spark or two lit by the lamps that are on) and the Lenswalk stay dim, the Reflectory full", float(m.hall_lit[2]) < 0.5 and float(m.hall_lit[3]) < 0.2 and float(m.hall_lit[1]) > 0.95)
	check("the Forecourt, with its lift's lamp lit, is a little lit", float(m.hall_lit[0]) > 0.05 and float(m.hall_lit[0]) < 0.8)
	check("a hall changes by a small step each frame (%.4f at most): nothing there flashes" % biggest_step, biggest_step > 0.0 and biggest_step <= 1.0 / float(consts.HALL_EASE) + 0.0001 and biggest_step < 0.02)
	game.vigil.enter("dead")
	for i in 200:
		m._update_halls()
	check("once the Keeper has fallen the whole tower is lit", float(m.hall_lit[0]) > 0.99 and float(m.hall_lit[3]) > 0.99)
	check("... and the shadows come back", not m._no_shadows())
	# the sounds are there, and the loops loop
	for n: String in ["chime", "chime_dull", "hum", "gears", "clink", "hiss", "rise", "flutter", "chimes"]:
		var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
		check("sound %s exists and is not empty" % n, s != null and s.get_length() > 0.2)
	check("the music is fourteen seconds, the hum three, the gears two", absf((load("res://audio/chimes.wav") as AudioStreamWAV).get_length() - 14.0) < 0.05 \
		and absf((load("res://audio/hum.wav") as AudioStreamWAV).get_length() - 3.0) < 0.05 and absf((load("res://audio/gears.wav") as AudioStreamWAV).get_length() - 2.0) < 0.05)
	check("its three loops are playing in the Sanctum and silent in Gray Hollow", m.chimes.playing and m.hum.playing and m.gears.playing)
	m.paused = true
	m._physics_process(0.0)
	check("pausing the game pauses the Sanctum's three loops too", m.hum.stream_paused and m.gears.stream_paused and m.chimes.stream_paused)
	m.paused = false
	m._physics_process(0.0)
	check("... and playing on lets them go on", not m.hum.stream_paused and not m.gears.stream_paused and not m.chimes.stream_paused)
	m._begin("gray")
	check("... and stopped there", not m.chimes.playing and not m.hum.playing and not m.gears.playing)
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)
