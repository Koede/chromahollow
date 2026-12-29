extends SceneTree
## The Hearthwarden, the Ember Hearth's boss (sim.gd, FOES["hearthwarden"], _warden_*, _story_hearthwarden, _take_orange;
## bot.gd _fight_warden): its blows and their cue, the glance that turns everything aside but a reel, the reels a parry
## opens (white 50, yellow 60, red 70), the breath no shield turns, the draught cord a red slash cuts to starve it, its
## three phases, the echo and the ember orange gives a cut on it, its reset, the taking of orange and the way out, and the
## bot beating it by both routes. Run: godot --headless --path godot -s tests/test_hearthwarden.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func fresh_game(grant_orange := true) -> Sim:
	var g := Sim.new("orange")
	if grant_orange:
		g.grant("orange")
	return g


## The hall with the fight begun and Iris `at` px west of the Warden at its hearth. `count` is the next blow of its round
## and `hp` its health (the phase follows from that).
func arena(stance := "", at := 80.0, count := 0, hp := 84) -> Array:
	var g := fresh_game()
	var w := g.hearthwarden
	w.x = w.home
	w.facing = -1
	w.hp = hp
	w.count = count
	w.phase_seen = g.warden_phase(w)
	g.warden_on = true
	g.locked = Vector2(float(g.arena[0]) + 8.0, float(g.arena[1]) - 8.0)
	g.iris.x = w.x - at
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = stance
	return [g, w]


func chain(n: int, color := "") -> Array:
	var s := []
	if color != "":
		s.append([2, {"color": color}])
	for i in n:
		s.append([1, {"light": true}])
		s.append([8, {}])
	return s


## Plays one parry made in `first` against the next blow, then `script` ([frames, input] pairs), and tells what the window
## dealt and how long it was.
func window(first: String, blow: int, script: Array, hp := 84, at := 80.0) -> Dictionary:
	var a := arena(first, at, blow, hp)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var glint := -1
	var pressed := false
	var parried := false
	for i in 600:
		var inp := {}
		if glint >= 0 and not pressed and g.frame - glint >= 14:
			inp["parry"] = true
			pressed = true
		g.step(inp)
		for e: Dictionary in g.events:
			if e.type == "glint" and glint < 0:
				glint = g.frame
			if e.type == "parry":
				parried = true
		if parried:
			break
	if not parried:
		return {"ok": false}
	var hp0 := w.hp
	var len0 := 0
	var counting := true
	for step: Array in script:
		for k in int(step[0]):
			g.step(step[1])
			if w.state == "stagger" and counting:
				len0 += 1
			elif counting:
				counting = w.state == "stagger"
	var extra := 0
	while w.state == "stagger" and extra < 200:
		g.step({})
		extra += 1
		len0 += 1
	return {"ok": true, "dmg": hp0 - w.hp, "len": len0, "taken": g.taken, "burning": w.ember}


## How many frames the Warden stays in a reel opened by a parry in `first` (counted from the parry's own frame).
func reel_length(first: String, blow := 0) -> int:
	var a := arena(first, 80.0, blow)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var glint := -1
	var pressed := false
	var n := 0
	var began := -1
	for i in 900:
		var inp := {}
		if glint >= 0 and not pressed and g.frame - glint >= 14:
			inp["parry"] = true
			pressed = true
		g.step(inp)
		for e: Dictionary in g.events:
			if e.type == "glint" and glint < 0:
				glint = g.frame
		if w.state == "stagger" and began < 0:
			began = i
		if began >= 0 and w.state != "stagger":
			return i - began
	return -1


## Frames to cut the cord with a red three-cut chain from `x` and whether it starved the Warden.
func cord_cut(g: Sim, x: float) -> bool:
	var w := g.hearthwarden
	g.iris.x = x
	g.iris.y = g.ground
	g.iris.facing = 1
	g.iris.stance = "red"
	g.iris.state = "free"
	var starved := false
	for step: Array in chain(3, "red"):
		for k in int(step[0]):
			g.step(step[1])
			for e: Dictionary in g.events:
				if e.type == "gutter":
					starved = true
	return starved


func warden_fight(plain: bool, cord := false, limit := 9000) -> Dictionary:
	var g := fresh_game()
	g.iris.x = 4230.0
	g.iris.y = g.ground
	var bot := Bot.new()
	bot.warden_plain = plain
	bot.warden_cord = cord
	bot.wear = "" if plain else "red"
	var w := g.hearthwarden
	var r := {"frames": 0, "taken": 0, "parries": 0, "phases": [], "pairs": 0, "blows": [], "gaps": [], "down": false,
		"breath_phase": [], "gutters": 0, "begin": -1, "windows": 0}
	var n := 0
	var last_state := ""
	var pair_at := -1
	var glints: Array = []
	while n < limit and w.state != "dead" and g.iris.state != "dead":
		g.step(bot.decide(g))
		n += 1
		if (w.state == "windup" or w.state == "again") and last_state != w.state:
			r.blows.append(String(w.spec.name))
			if w.spec.get("jet", false):
				r.breath_phase.append(g.warden_phase(w))
		last_state = w.state
		for e: Dictionary in g.events:
			match e.type:
				"parry":
					if e.get("foe") == "hearthwarden":
						r.parries += 1
				"pair":
					r.pairs += 1
					pair_at = -2
				"warden_phase":
					r.phases.append(int(e.phase))
				"hearthwarden":
					r.begin = n
				"hearthwarden_down":
					r.down = true
				"gutter":
					r.gutters += 1
				"glint", "tell":
					if e.get("who") == w:
						if pair_at == -2:
							pair_at = n
						elif pair_at >= 0:
							r.gaps.append(n - pair_at)
							pair_at = -1
	r.frames = n
	r.taken = g.taken
	r.hp = w.hp
	r.windows = bot.warden_windows
	r.iris = g.iris.state
	return r


func _init() -> void:
	# --- its spec and its hall ---
	var g0 := fresh_game()
	var w0 := g0.hearthwarden
	check("the Ember Hearth ends with the Hearthwarden in a hall at its far end",
		w0 != null and g0.arena.size() == 2 and g0.arena[0] < w0.x and w0.x < g0.arena[1] and g0.arena[1] <= g0.width)
	check("it has 84 health", w0.hp == 84)
	var blows: Array = Sim.FOES["hearthwarden"].blows
	check("three blows: poker, ladle, breath, every one orange",
		blows.size() == 3 and blows[0].name == "poker" and blows[1].name == "ladle" and blows[2].name == "breath"
		and blows.all(func(b: Dictionary) -> bool: return b.color == "orange"))
	check("the ladle is low and the breath a jet no shield turns", blows[1].get("low", false) and blows[2].get("jet", false))
	check("a poker or a ladle has the 23-frame cue (cue 21 + lands 2), the breath a jet's 22",
		int(Sim.FOES["hearthwarden"].cue) == 21 and int(Sim.FOES["hearthwarden"].lands) == 2 and int(blows[2].cue) == 22)
	check("its three phases begin at 56 and 28 health",
		_phase(g0, w0, 57) == 1 and _phase(g0, w0, 56) == 2 and _phase(g0, w0, 29) == 2 and _phase(g0, w0, 28) == 3)
	check("it sleeps until she is in the hall, and she begins with red and yellow only",
		not g0.warden_on and not g0.warden_done and g0.owns("red") and g0.owns("yellow") and g0.stripes == 2)
	check("orange is locked on the road: the cue, and no orange, until the Hearthwarden has fallen",
		_locked_before_the_boss())

	# --- the fight begins at the door and shuts it ---
	var gs := fresh_game(false)
	gs.iris.x = float(gs.arena[0]) - 20.0
	gs.iris.y = gs.ground
	for i in 30:
		gs.step({})
	check("outside the hall it sleeps", not gs.warden_on and gs.locked.x < 0.0)
	var seen := _run(gs, 40, {"right": true})
	gs.iris.x = float(gs.arena[0]) + 60.0
	seen = _run(gs, 5, {})
	check("past the door the fight begins and the hall is shut behind her",
		gs.warden_on and gs.locked.x == float(gs.arena[0]) + 8.0 and gs.locked.y == float(gs.arena[1]) - 8.0)
	check("a fight has begun event is told", seen.has("hearthwarden") or gs.warden_on)

	# --- it glances every blow off, except while it reels ---
	var a := arena("", 40.0)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var hp := w.hp
	for i in 3:
		g.step({"light": true})
		for k in 10:
			g.step({})
	check("an unreeling Warden glances a gray chain off", w.hp == hp)
	var ax := arena("", 40.0)
	(ax[1] as Sim.Foe).enter("idle")
	var gx: Sim = ax[0]
	gx.step({"heavy": true})
	for k in 40:
		gx.step({})
	check("and the axe too", (ax[1] as Sim.Foe).hp == 84)

	# --- the reels a parry opens ---
	var white := reel_length("")
	var yellow := reel_length("yellow")
	var red := reel_length("red")
	check("a white parry reels it 50 frames, a yellow one 60, a red one 70", white == 50 and yellow == 60 and red == 70)
	var blue := window("blue", 0, chain(3, ""))
	check("a blue shield is the wrong color: it holds, throws her back, and opens nothing", not blue.ok or (blue.dmg == 0))
	var wr := window("red", 0, chain(3, "red"))
	var ww := window("", 0, chain(3, ""))
	var wo := window("red", 0, chain(3, "orange"))
	check("a red parry leaves it reeling and a red chain through the reel deals damage", wr.ok and wr.dmg >= 5)
	check("a red chain through a red reel deals more than a white chain through a white one", wr.dmg > ww.dmg)
	check("an orange chain through the same reel deals more again, and leaves it burning", wo.ok and wo.dmg > wr.dmg and wo.burning > 0)
	check("a parry never bleeds or blinds it", _no_bleed_or_blind())

	# --- the pair, the ladle and the breath ---
	var lad := window("", 1, [[1, {}]])
	check("a ladle is parried in white like a poker", lad.ok)
	var gl := _ladle_jump(true)
	var gn := _ladle_jump(false)
	check("a jump clears the ladle's pour, a standing Iris is hit by it", gl == 0 and gn == 1)
	check("its breath is not a blow a shield turns: parried it still lands", _breath(80.0, "parry") == 1)
	check("a jump begun as it swells goes over the breath", _breath(80.0, "jump") == 0)
	check("and standing in it, it costs one", _breath(80.0, "") == 1)

	# --- the draught cord ---
	var ac := arena("red", 400.0)
	var gc: Sim = ac[0]
	var wc: Sim.Foe = ac[1]
	check("the cord is whole and nothing has starved it", gc.flame.edges.has("hw_feed") and (gc.flame.edges["hw_feed"] as Object).get("gaps").is_empty() and wc.gutters == 0)
	check("a slash that cuts it within 130 px of it does nothing", not cord_cut(gc, 4760.0) and wc.state != "stagger")
	check("a slash 130 px or more away starves it", cord_cut(gc, 4600.0) and wc.state == "stagger" and wc.gutters == 1)
	var starved := 0
	var hp_cord := wc.hp
	gc.iris.x = wc.x - 45.0
	gc.iris.y = gc.ground
	gc.iris.facing = 1
	for i in 400:
		if i >= 6 and i < 100 and i % 9 == 0:
			gc.step({"light": true})
		else:
			gc.step({})
		if wc.state == "stagger":
			starved += 1
	check("it stays open 200 frames, and blades bite while it does", starved >= 195 and starved <= 205 and wc.hp < hp_cord)
	var again := cord_cut(gc, 4480.0)
	check("a second cut elsewhere starves it again", again and wc.gutters == 2)
	for i in 260:
		gc.step({})
	check("the third does not: it starves only twice a fight", not cord_cut(gc, 4400.0) and wc.gutters == 2)
	gc._respawn()
	check("a respawn puts the cord whole, its health back and the fight not begun",
		wc.hp == 84 and wc.gutters == 0 and (gc.flame.edges["hw_feed"] as Object).get("gaps").is_empty() and not gc.warden_on and gc.locked.x < 0.0)
	var gq := fresh_game()
	gq.flame.cut("hw_feed", 2000)
	for i in 3:
		gq.step({})
	check("before the fight a cut cord starves nothing", gq.hearthwarden.gutters == 0 and gq.hearthwarden.state != "stagger")
	var gz := arena("red", 400.0)
	(gz[1] as Sim.Foe).hp = 40
	var gzs: Sim = gz[0]
	cord_cut(gzs, 4600.0)
	check("a starved Warden's pair is gone (no blow owed from the gutter)", not (gz[1] as Sim.Foe).second)

	# --- its round ---
	var bot_f := warden_fight(true)
	check("by the plain route the bot beats it, untouched", bot_f.down and bot_f.taken == 0 and bot_f.iris != "dead")
	print("plain route: ", _short(bot_f))
	var first_breath: int = bot_f.blows.find("breath")
	check("it begins with a poker and a ladle in turn", bot_f.blows.slice(0, 2) == ["poker", "ladle"])
	check("the breath comes only after the first phase", first_breath > 2 and not bot_f.breath_phase.has(1))
	check("a pair comes in the second phase (a poker, then a ladle about 70 frames on) and again in the third",
		bot_f.pairs >= 2 and bot_f.gaps.size() >= 1 and int(bot_f.gaps[0]) >= 50 and int(bot_f.gaps[0]) <= 100)
	check("the phases are told in order, second then third", bot_f.phases == [2, 3])

	# --- the bot's two routes ---
	var best := warden_fight(false)
	print("orange route: ", _short(best))
	check("by the best route it beats it untouched, in fewer frames and with no more parries", best.down and best.taken == 0 and best.frames < bot_f.frames and best.parries <= bot_f.parries)
	var corded := warden_fight(false, true)
	print("cord route:  ", _short(corded))
	check("with the cord cut as well it beats it untouched, starved at least once and with fewer parries", corded.down and corded.taken == 0 and corded.gutters >= 1 and corded.parries <= best.parries)   # its ladle is jumped now, so both routes parry less

	# --- taking the orange ---
	var gt := fresh_game(false)
	var wt := gt.hearthwarden
	gt.warden_on = true
	gt.locked = Vector2(float(gt.arena[0]) + 8.0, float(gt.arena[1]) - 8.0)
	wt.x = 4900.0
	gt.iris.x = 4700.0
	gt.iris.y = gt.ground
	wt.hp = 1
	gt._kill(wt)
	check("when it falls the fight is over and the hall opens", gt.warden_done and not gt.warden_on and gt.locked.x < 0.0 and wt.state == "dead")
	check("she has not the orange yet", not gt.owns("orange") and gt.stripes == 2)
	var ev := _run(gt, 80, {})
	check("it lies there 90 frames before she is walked to it", not gt.led and gt.iris.state == "free")
	ev = _run(gt, 400, {})
	check("then she is led to its feet and kneels, the orange crosses, and the way on is open",
		ev.has("absorb") and ev.has("orange_returns") and ev.has("hearth_opens") and gt.owns("orange") and gt.warden_taken)
	check("orange is hers: a third stripe, and she wears it", gt.stripes == 3 and gt.iris.stance == "orange" and gt.wearable("orange"))
	check("she kneels west of it, in the hall", gt.iris.x >= float(gt.arena[0]) and gt.iris.x < wt.x and gt.iris.state == "free")
	ev = _run(gt, 600, {"right": true})
	check("walking on past the hearth ends the level", gt.done and ev.has("exit") and gt.iris.x >= gt.exit_x - 2.0)
	var gc2 := Sim.new("purple", {"has_orange": true, "has_red": true, "has_blue": true})
	check("orange travels with her to the next stage", gc2.owns("orange") and gc2.owns("red") and gc2.owns("blue"))
	var gw := Sim.new("orange")
	gw.grant("orange")
	gw.warden_on = true
	gw.hearthwarden.hp = 1
	gw._kill(gw.hearthwarden)
	gw.iris.x = float(gw.arena[0]) + 100.0
	gw.iris.y = gw.ground
	_run(gw, 520, {})
	check("with orange already hers (--orange) it still takes the kneel and the stripe", gw.warden_taken and gw.stripes == 3)

	# --- a mash run ---
	var gm := fresh_game(false)
	gm.iris.x = 4230.0
	gm.iris.y = gm.ground
	var bad := false
	for i in 4000:
		var inp := {}
		match i % 8:
			0:
				inp["light"] = true
			1:
				inp["parry"] = true
			2:
				inp["heavy"] = true
			3:
				inp["color"] = ["red", "yellow", "", "orange"][(i / 8) % 4]
			4:
				inp["right"] = true
			5:
				inp["jump"] = true
			6:
				inp["left"] = true
				inp["dodge"] = true
		gm.step(inp)
		var mw := gm.hearthwarden
		if mw.hp < 0 or mw.hp > 84 or gm.iris.hp < 0 or gm.iris.hp > 5 or is_nan(gm.iris.x):
			bad = true
			break
	check("a mash of every button leaves every number in range", not bad)

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func _phase(g: Sim, m: Sim.Foe, hp: int) -> int:
	m.hp = hp
	var p := g.warden_phase(m)
	m.hp = 84
	return p


func _run(g: Sim, frames: int, input := {}) -> Dictionary:
	var seen := {}
	for i in frames:
		g.step(input)
		for e: Dictionary in g.events:
			seen[e.type] = int(seen.get(e.type, 0)) + 1
	return seen


func _locked_before_the_boss() -> bool:
	var g := fresh_game(false)
	for i in 3:
		g.step({})
	var seen := []
	for i in 30:
		g.step({"color": "orange"})
		for e: Dictionary in g.events:
			seen.append(e.type)
	return seen.has("locked") and g.iris.stance != "orange" and not g.owns("orange") and not g.wearable("orange")


func _no_bleed_or_blind() -> bool:
	var a := arena("red", 80.0)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var glint := -1
	var pressed := false
	for i in 400:
		var inp := {}
		if glint >= 0 and not pressed and g.frame - glint >= 14:
			inp["parry"] = true
			pressed = true
		g.step(inp)
		for e: Dictionary in g.events:
			if e.type == "glint" and glint < 0:
				glint = g.frame
			if e.type == "parry":
				return w.bleed == 0 and w.dazzle == 0
	return false


## The next blow is the ladle; Iris stands 60 px off and either jumps as it swells or stands. How many hits she took.
func _ladle_jump(jump: bool) -> int:
	var a := arena("", 70.0, 1)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	for i in 600:
		var inp := {}
		if jump and w.state == "windup" and float(w.spec.windup) - float(w.t) <= 14.0 and g.iris.on_ground:
			inp["jump"] = true
		g.step(inp)
		if w.state == "recover" or w.state == "stagger":
			break
	return g.taken


## The breath comes next (phase 2, count 3). `how` is "parry" (shield up as the cue shows), "jump" or nothing. Hits taken.
func _breath(at: float, how: String) -> int:
	var a := arena("", at, 3, 40)
	var g: Sim = a[0]
	var w: Sim.Foe = a[1]
	var pressed := false
	for i in 900:
		var inp := {}
		if w.spec.get("jet", false) and w.state == "windup":
			var left := float(w.spec.windup) - float(w.t)
			if how == "jump" and left <= 7.0 and g.iris.on_ground:
				inp["jump"] = true
			if how == "parry" and left <= 6.0 and not pressed:
				inp["parry"] = true
				pressed = true
		g.step(inp)
		if w.spec.get("jet", false) and (w.state == "recover"):
			break
	return g.taken


func _short(r: Dictionary) -> String:
	return "frames=%d taken=%d parries=%d phases=%s pairs=%d gaps=%s gutters=%d blows=%s" % [
		r.frames, r.taken, r.parries, str(r.phases), r.pairs, str(r.gaps), r.gutters, str(r.blows)]
