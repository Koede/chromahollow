extends RefCounted
## Plays the game by a few plain rules. The tests use it to prove each stage can be finished from
## its first step to its last, and `--bot` lets the game play itself. It uses the new moves where
## they belong in real play: slides on open ground and under bolts, the dash over pits, the vault at
## walls two jumps nearly clear, the rising cut and the juggle on husks, and the answers to a parry.

const Sim := preload("res://sim.gd")
const HearthMachines := preload("res://hearth_machines.gd")
const Colors := preload("res://colors.gd")
const KEEPERS := ["foreman", "curator", "groundskeeper", "harbormaster", "astronomer", "impresario"]   # the leaning mixed colors' keepers (tertiary.gd)

const SIGHT := {"husk": 110.0, "sable": 110.0, "keeper": 110.0, "beast": 240.0, "thrower": 250.0, "bearer": 220.0, "pike": 180.0, "bulwark": 160.0,
	"hookman": 260.0, "dropper": 140.0, "scrambler": 140.0, "warden": 200.0, "lieutenant": 200.0,
	"acolyte": 110.0, "tender": 110.0, "hearth_hound": 130.0, "bellows": 110.0, "cog": 110.0, "moth": 70.0, "lenseye": 0.0, "vigil": 220.0,
	"stitcher": 130.0, "bandager": 150.0, "gurney": 190.0, "drop": 150.0, "clot": 140.0, "matron": 300.0,
	"thorn": 130.0, "creeper": 150.0, "sporecap": 120.0, "gardener": 300.0,
	"foreman": 200.0, "curator": 200.0, "groundskeeper": 200.0, "harbormaster": 200.0, "astronomer": 200.0, "impresario": 200.0,
	"mourner": 130.0, "pallbearer": 150.0, "crab": 110.0, "eel": 150.0, "jellyfish": 140.0, "angler": 160.0, "weeper": 300.0, "hearthwarden": 300.0}
const STEP := Sim.RUN_TOP + 0.1  # anything nearer than one stride at full speed counts as there

var slid := false        # it has slid on this stretch: not again until it has stopped or jumped
var dashed := false      # it has dashed on this jump over a pit
var wear := "red"        # the color it puts on as soon as it owns it ("" keeps gray); it must be a primary to parry
var juggled := 0         # air cuts made on a lifted husk this time off the ground
## The Matron: `false` plays the doc's best route (blue for her sweeps, then red inside the freeze); `true` parries in white and
## cuts in white, the plain route that takes about twice as long.
var quiet := false       # it also does the optional Quiet Ward after purple is hers (the Rotunda's seam, then the Ledger)
var matron_plain := false
## The Hearthwarden: `false` parries in red (the longest reel) and cuts in orange inside it (the echo and the ember); `true`
## parries and cuts in white all through, the plain route.
var warden_plain := false
## Reels the bot has opened on it (a clean parry), and the frames of its breath it jumped.
var warden_windows := 0
## Cut the Hearthwarden's draught cord with the red slash (the second way to open it) whenever the cord is whole: the
## fight tests turn this on, the rest of the time it parries only.
var warden_cord := false
## Windows the bot has opened on her (a clean parry), for the test that counts them.
var matron_windows := 0
## The Gardener's windows the bot has opened on her (a clean parry), for the test that counts them.
var gardener_windows := 0
var in_window := false
## The Weeping Keeper: the frames the bot spent jumping its waves and stepping out of its tears (for the test that counts them).
var waves_jumped := 0
var tears_dodged := 0

var vein_beat := 0       # counts the frames she stands at a seam, so that her cuts come every sixth
var spot := ""           # the mirror she stands at the spot for (within a few px is near enough, once there)
var waited := 0          # frames she has stood off a cog that does not come on (it is held at the edge of its ground)
var seen_fire := {}      # the frame the Ember Hearth's bot first saw each wick burning
var plan_color := ""     # the color the Ember Hearth's plan wants her in just now ("" for her own)
var vigil_mode := "timing"   # the Vigil Keeper: "timing" parries its blows and counters; "mirrors" never swings at it,
						# turns the left pair of mirrors and lets its own beam find its crown (and parries the halo)


func decide(g: Sim) -> Dictionary:
	var p := g.iris
	# nothing to press while she is down, kneeling, or being walked to where she kneels
	if g.done or g.led or p.state == "dead" or p.state == "pickup" or p.state == "take" or p.state == "sit" or p.state == "sob":
		return {}
	if p.on_ground:
		dashed = false
		juggled = 0
	if not p.on_ground or (absf(p.vx) < 0.01 and p.state == "free"):
		slid = false
	var out := {}
	# once she has the color it wears, she wears it (by a pick, not a toggle: the bot sends what it wants)
	if g.stage == "green" and wear == "red":
		wear = "yellow"   # the Overgrowth is met in her two parent colors; yellow is the one a seed wants last
	var want_color := "yellow" if g.stage == "yellow" and g.owns("yellow") else wear
	if g.stage == "orange" and plan_color != "" and g.owns(plan_color):
		want_color = plan_color
	if want_color != "" and g.owns(want_color) and p.stance != want_color and p.state != "parry":
		out["color"] = want_color

	# a clean parry has just landed: answer it, the lunge before the axe and the crush after
	# (a bolt turned back leaves nobody to answer, and a second bolt may be on its way)
	# (and not when another blow will land before the crush is done)
	var first := _first_blow(g)
	var soon := _blow_eta(g, first) if first != null else 999.0
	if p.state == "free" and p.free > 0 and (p.riposte_foe != null or g.bolts.is_empty()) and (soon > 40.0 or first == p.riposte_foe) \
			and _bolt_eta(g) > 40.0 and not (p.riposte_foe != null and p.riposte_foe.kind == "matron"):
		out["heavy" if g.has_axe and p.on_ground else "light"] = true
		return out

	# a bolt about to reach her: slide under it running at the first engine, else face it and turn it back
	for b: Sim.Bolt in g.bolts:
		if b.turned or (p.x - b.x) * b.vx <= 0.0 or b.y < p.y - 42.0 or b.y > p.y - 2.0:
			continue
		var toward := -int(signf(b.vx))
		var eta := absf(b.x - p.x) / absf(b.vx)
		if b.from_x < _first_engine(g) and p.on_ground and p.state == "free" and p.want == toward and p.dodge_cooldown == 0 \
				and eta <= 12.0 and eta >= 3.0:
			out["right" if toward > 0 else "left"] = true
			out["dodge"] = true
			return out
		if p.state == "slide" and p.t < 14:
			return out  # it is going over her
		if eta <= 7.0:
			if p.state == "free":
				if p.facing != toward:
					out["right" if toward > 0 else "left"] = true
				else:
					out["parry"] = true
			return out

	# a lens-eye's flare: its line is locked, and the beam comes down it CUE frames later
	if _eye_threat(g, out):
		return out
	# the Vigil Keeper's halo, and its beam when it is aimed at her
	if g.vigil != null and g.vigil_on and _vigil_threat(g, out):
		return out
	# the Weeping Keeper's wave along the floor, and its tears: jump the first, step into the gap beside the second
	if g.stage == "blue" and p.state == "free" and not g.arena.is_empty() and _weeper_hazard(g, out):
		return out
	# two at once: whichever blow lands first is the one to turn, whoever she meant to fight
	# (no cut is begun that would still be swinging when it lands)
	if soon <= 28.0:
		_answer(g, first, soon, out)
		return out

	var foe := _nearest(g, 1e9, true)
	if foe != null:
		plan_color = ""
	if foe == null:
		if g.quiet != null and g.stage != "yellow":   # (the Sanctum's plan is mostly waiting for its lifts, which still go up and down)
			# a world come back to: nothing is left to solve, only the way through it
			if not _heat_hold(g, 1) and not _green_plan(g, out) and not _ice_steps(g, out):
				_travel(g, out)
		elif not _plan(g, out) and not _hearth_plan(g, out) and not _heat_hold(g, 1) and not _green_plan(g, out):
			_travel(g, out)
	elif foe.kind == "beast" or foe.kind == "gurney":
		_fight_beast(g, foe, out)
	elif foe.kind == "bearer":
		_fight_bearer(g, foe, out)
	elif foe.kind == "husk":
		_fight_husk(g, foe, out)
	elif foe.kind == "cog":
		_fight_cog(g, foe, out)
	elif foe.kind == "vigil":
		_fight_vigil(g, foe, out)
	elif foe.kind == "matron":
		_fight_matron(g, foe, out)
	elif foe.kind == "gardener":
		_fight_gardener(g, foe, out)
	elif foe.kind == "sporecap":
		_fight_sporecap(g, foe, out)
	elif foe.kind == "weeper":
		_fight_weeper(g, foe, out)
	elif foe.kind == "hearthwarden":
		_fight_warden(g, foe, out)
	elif foe.kind in ["pike", "bulwark", "warden", "lieutenant"] or foe.kind in KEEPERS:
		_fight_guarded(g, foe, out)
	else:
		_fight(g, foe, out)
	return out


## Frames until the nearest bolt flying at her reaches her, or 999.
func _bolt_eta(g: Sim) -> float:
	var p := g.iris
	var soon := 999.0
	for b: Sim.Bolt in g.bolts:
		if b.turned or (p.x - b.x) * b.vx <= 0.0 or b.y < p.y - 42.0 or b.y > p.y - 2.0:
			continue
		soon = minf(soon, absf(b.x - p.x) / absf(b.vx))
	return soon


## Frames until this foe's blow lands on her where she stands, or 999 if none is coming.
func _blow_eta(g: Sim, f: Sim.Foe) -> float:
	var p := g.iris
	var s := f.spec
	if absf(f.y - p.y) > 34.0 and f.kind != "hookman":
		return 999.0
	var dist := absf(f.x - p.x)
	match f.kind:
		"beast", "gurney":
			return _beast_eta(g, f)
		"thrower":
			# the next bolt it looses, if she stands in its line
			var ahead := (p.x - f.x) * f.facing
			if ahead <= 12.0 or ahead >= float(s.sight) or absf(f.y - p.y) > 44.0:
				return 999.0
			var flight := maxf(0.0, ahead - 28.0) / float(s.bolt_speed)
			if f.state == "wind":
				return float(s.wind) - f.t + flight
			if f.state == "loose" and f.count < int(s.get("volley", 1)):
				return float(s.volley_gap) * f.count - f.t + flight
			return 999.0
		"hookman":
			# it throws from its ledge, above her: whatever the height, if it has a line to her
			if g._hook_line(f):
				var eta := _eta(f)
				return eta + float(s.get("lands", 0)) if eta < 999.0 else 999.0
			return 999.0
		"hearthwarden":
			if s.get("jet", false):
				return 999.0      # its breath is not a blow to turn: it is jumped (see _fight_warden)
			if dist < float(s.reach) + 16.0:
				var eta := _eta(f)
				return eta + float(s.get("lands", 0)) if eta < 999.0 else 999.0
		"pike", "bulwark", "warden", "lieutenant", "scrambler", "stitcher", "bandager", "drop", "clot", "matron", "mourner", "pallbearer", "crab", "eel", "jellyfish", "angler", "weeper", \
		"thorn", "creeper", "gardener", "foreman", "curator", "groundskeeper", "harbormaster", "astronomer", "impresario":
			if dist < float(s.reach) + 16.0:
				var eta := _eta(f)
				return eta + float(s.get("lands", 0)) if eta < 999.0 else 999.0
	return 999.0


## The foe whose blow will land on her soonest.
func _first_blow(g: Sim) -> Sim.Foe:
	var best: Sim.Foe = null
	var soon := 999.0
	for f: Sim.Foe in g.foes:
		if f.state == "dead" or f.state == "gone":
			continue
		var eta := _blow_eta(g, f)
		if eta < soon:
			soon = eta
			best = f
	return best


## Where the first bolt thrower stands: the bot slides under bolts only from the engines before the
## tower, and takes the later ones head on.
func _first_engine(g: Sim) -> float:
	var at := 1e9
	for f: Sim.Foe in g.foes:
		if f.kind == "thrower":
			at = minf(at, f.home)
	return at + 200.0


## The nearest thing that can hurt her, if it is close and on her level (a lifted husk up to 60 px
## above her counts: she means to follow it up). sight: only as near as it would fight it.
func _nearest(g: Sim, within: float, sight: bool) -> Sim.Foe:
	var p := g.iris
	var foe: Sim.Foe = null
	var best := within
	for f: Sim.Foe in g.foes:
		if f.state == "dead" or f.state == "gone":
			continue
		if f.wakes == "red" and not g.has_red:
			continue
		if f.kind == "sable" and g.training != "on" and g.training != "quiet":
			continue
		if f.kind == "lenseye" or (f.kind == "cog" and not f.awake):
			continue      # an eye is met by its flare, a sleeping cog is left to sleep
		if f.kind == "dropper" and f.state in ["hang", "drop_tell", "fall", "crush"]:
			continue  # walk on: out from under it is the answer
		if (f.kind == "keeper" and not g.court_on) or (f.kind == "bearer" and not g.front_on) or ((f.kind == "matron" or f.kind == "gardener" or f.kind == "weeper" or f.kind in KEEPERS) and not f.awake) \
				or (f.kind == "vigil" and not g.vigil_on) or (f.kind == "hearthwarden" and not g.warden_on):
			continue
		# nothing to be done about one she cannot get at: past the edge of a fight she is held in, or
		# over a wall or bank from her. Going back for it only walks her up and down that wall.
		if g.locked.x >= 0.0 and (f.x < g.locked.x - 4.0 or f.x > g.locked.y + 4.0):
			continue
		if _wall_between(g, p.x, f.x, minf(p.y, f.y)):
			continue
		# a bolt thrower she is behind can do her no harm: leave it
		if f.kind == "thrower" and (p.x - f.x) * f.facing < 0.0:
			continue
		var d := absf(f.x - p.x)
		# a husk she has thrown up, or that lies where it fell under her, is still hers to follow
		var level := absf(f.y - p.y) < 34.0 or ((f.state == "launched" or f.state == "downed") and absf(f.y - p.y) < 70.0)
		if (not sight or d < float(SIGHT.get(f.kind, 200.0))) and d < best and level:
			best = d
			foe = f
	return foe


## Whether something solid stands between two places whose top is more than 12 px above `top`
## (the higher of the two): the same test as a blade's in Sim._wall_between.
func _wall_between(g: Sim, a: float, b: float, top: float) -> bool:
	for i in g.solids.size():
		var s: Rect2 = g.solids[i]
		if not g.hanging[i] and s.position.x >= minf(a, b) and s.end.x <= maxf(a, b) and s.position.y < top - 12.0:
			return true
	return false


## Walk one way, getting over whatever is in it: jump at walls and pit edges, take the second jump
## early at a wall one jump does not clear (two quick jumps come up just short of the tall walls,
## and the vault takes her the rest of the way), kick up walls she catches, dash at the top of the
## jump over a pit, and keep the second jump for a fall short.
func _go(g: Sim, dir: int, out: Dictionary) -> void:
	var p := g.iris
	out["right" if dir > 0 else "left"] = true
	if p.cling != 0:
		out["jump"] = true
	elif p.on_ground:
		if p.wall == dir:
			out["jump"] = true
		for pit: Array in g.pits:
			if g.quiet != null and g.stage == "blue":
				break   # come back to, the cathedral's basins are frozen over
			var edge: float = pit[0] if dir > 0 else pit[1]
			if (edge - p.x) * dir > 0.0 and (edge - p.x) * dir < 4.0:
				out["jump"] = true
		# the edge of a table over the coals: a gap in the floor ahead, from a place raised above the ground
		if g.stage == "orange" and p.y < g.ground - 1.0 and g.floor_at(p.x + dir * 8.0, p.y) > g.ground + 40.0:
			out["jump"] = true
	elif p.wall == dir and p.jumps == 1 and p.vy < 0.0 and p.vy >= -3.25 and p.state == "free":
		out["jump"] = true  # nine frames into the first jump, still rising
	else:
		var over_pit := false
		for pit: Array in g.pits:
			if p.x > pit[0] - 4.0 and p.x < pit[1] + 4.0:
				over_pit = g.quiet == null or not g.stage in ["blue", "orange"]   # (run at, the hearth's tables are a plain jump apart)
		if over_pit and not dashed and p.dash_ready and p.state == "free" and p.vy > -0.5 and p.y < g.ground - 20.0 \
				and (g.stage != "orange" or g.floor_at(p.x + dir * 40.0, p.y) > g.ground + 40.0):
			out["dodge"] = true  # forward, the way it holds: it never dashes back
			dashed = true
		elif over_pit and p.vy > 1.0 and p.jumps > 0 and p.y > g.ground - 30.0:
			out["jump"] = true
	if g.stage == "gray" and g.village != "over":
		# on the village roofs she goes as Sable showed her: a leap from each roof's edge, and the
		# second jump when a wall stops her in the air
		if p.on_ground and p.y < g.ground - 1.0 and g.floor_at(p.x + dir * 6.0, p.y) > p.y + 4.0:
			out["jump"] = true
		elif not p.on_ground and p.cling == 0 and p.wall == dir and p.jumps > 0 and p.kick == 0:
			out["jump"] = true


## Close with it and cut it down; a landed cut flows straight into the axe.
func _press(g: Sim, foe: Sim.Foe, out: Dictionary, axe := true) -> void:
	var p := g.iris
	var toward := 1 if foe.x >= p.x else -1
	var gap: float = absf(foe.x - p.x) - float(foe.spec.get("girth", 0.0))
	if gap > 24.0:
		_go(g, toward, out)
	elif p.state == "free" and p.facing != toward and absf(foe.x - p.x) >= 6.0:
		# turn to it; but not when she stands on its middle, where every step would carry her across
		# it and turn her again: there she strikes as she stands, and a blade reaches a little behind her
		out["right" if toward > 0 else "left"] = true
	elif axe and g.has_axe and p.state == "light" and p.landed_hit and foe.state == "stagger":
		out["heavy"] = true
	else:
		out["light"] = true


## Face it, and raise the shield when its blow is `eta` frames away.
func _answer(g: Sim, foe: Sim.Foe, eta: float, out: Dictionary) -> void:
	var p := g.iris
	_wear_against(g, foe, out)
	var ans := g.answer_of(foe)
	if ans == "jump":
		if p.state == "free" and p.on_ground and eta <= 10.0:
			out["jump"] = true
		return
	if ans == "dodge":
		if p.state == "free" and p.on_ground and eta <= 6.0 and p.dodge_cooldown == 0:
			out["dodge"] = true
		return
	var toward := 1 if foe.x >= p.x else -1
	if absf(foe.x - p.x) < 6.0 and foe.kind != "thrower":
		toward = -foe.facing  # standing on it: face the way it faces her, not the way the pixel tips
	if p.state != "free":
		return
	if p.facing != toward:
		out["right" if toward > 0 else "left"] = true
	elif eta <= 6.0 and eta + 2.0 >= float(p.safe):
		# (in the safe frames a clean parry gives her, the blow cannot touch her: keep the shield
		# for whatever comes after)
		out["parry"] = true


## The color to turn this blow with: the blow's own if it is red or blue, blue for a purple one (it freezes the
## attacker: the cleanest shatter), and what she wears for a plain one. She puts it on as the cue shows.
func _wear_against(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var want := foe.color
	if want == "purple" or want == "green":
		want = "blue"   # (a green blow is turned by either half of green: blue freezes the attacker, the cleanest)
	if foe.kind == "hearthwarden":
		want = "" if warden_plain else "red"
		if g.iris.state == "free":
			out["color"] = want
		return
	if foe.kind == "matron" and matron_plain:
		want = ""
		if g.iris.state == "free":
			out["color"] = ""
		return
	if Colors.tier(want) == "tertiary":
		want = String(Colors.row(want).parents[0])   # the primary it leans toward turns it, and so does the other parent
	if (want == "red" or want == "blue" or want == "yellow") and g.owns(want) and g.iris.state == "free":
		out["color"] = want   # (every frame: the bot's default color is pressed first, and must not win back)


func _eta(foe: Sim.Foe) -> float:
	var s := foe.spec
	if foe.state == "windup" or foe.state == "flare":
		var hold := Sim.STRONG_HOLD if bool(s.get("strong", false)) else 0
		return float(s.windup) + hold - foe.t
	if foe.state == "again":
		return float(s.again) - foe.t
	if foe.state == "strike":
		return 0.0
	return 999.0


## A pike or a bulwark: neither flinches, and a bulwark's shield turns a blade from the front, so
## cutting at one only gives it time to strike. Wait just outside its reach, parry the blow, and
## answer the parry; cut at it only while it reels.
func _fight_guarded(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	var eta := _eta(foe)
	if eta < 999.0 and dist < float(foe.spec.reach) + 16.0:
		_answer(g, foe, eta + float(foe.spec.get("lands", 0)), out)
	elif foe.state == "stagger" and float(foe.spec.stagger) - foe.t > 16.0:
		# the sword only: an axe begun late in the reel is still rising when the shield comes back
		_press(g, foe, out, false)
	elif foe.state == "stagger" or foe.state == "recover":
		pass
	elif dist > float(foe.spec.range) - 4.0:
		# walk in until it raises its weapon: it will not come out past its post
		_go(g, toward, out)
	elif p.state == "free" and p.facing != toward:
		out["right" if toward > 0 else "left"] = true


## Sable, the bell keeper, and the bolt throwers (whose bolts are dealt with above).
func _fight(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(foe.x - p.x)
	var eta := _eta(foe)
	if eta < 999.0 and dist < float(foe.spec.reach) + 10.0:
		_answer(g, foe, eta, out)
	else:
		_press(g, foe, out)


## A husk. Before the axe it is lifted with the rising cut, cut three times in the air, and bounced
## on; in the ruins the first is met with a slide and a cut at its feet, and one with no ledge over
## it is lifted, cut and chopped down.
func _fight_husk(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	if foe.state == "launched" or (not p.on_ground and p.air_cuts > 0) or (p.state == "rising" and p.landed_hit and foe.state == "launched"):
		_juggle(g, foe, out)
		return
	var in_ruins: bool = g.has_axe and g.stage == "gray"
	# In the ruins a husk with no ledge over it is lifted and chopped down. A parry there would be
	# answered with the crush, which ends a husk outright, so it is met as the field teaches: hop
	# back as its arm goes up, and step in while it recovers.
	var to_lift: bool = in_ruins and not _ledge_over(g, foe.x)
	var eta := _eta(foe)
	if to_lift and foe.state == "windup" and dist < float(foe.spec.reach) + 16.0:
		if p.state == "free" and p.on_ground and foe.t >= 8 and p.dodge_cooldown == 0:
			out["dodge"] = true
		elif p.state == "free" and foe.t < 8 and p.facing != toward:
			out["right" if toward > 0 else "left"] = true
		return
	if eta < 999.0 and dist < float(foe.spec.reach) + 10.0:
		_answer(g, foe, eta, out)
		return
	if not p.on_ground or foe.state == "downed":
		_press(g, foe, out)
		return
	if p.state == "riposte" or p.state == "rising":
		return  # the lunge or the rising cut runs out: a J now would only chain more cuts on
	var ahead := (foe.x - p.x) * p.facing
	var arm_back := foe.state == "windup" or foe.state == "strike"
	if in_ruins and p.state == "free" and p.facing == toward and ahead > 50.0 and ahead < 120.0 and not arm_back \
			and p.dodge_cooldown == 0 and _open_floor(g, p.x, foe.x):
		out["right" if toward > 0 else "left"] = true
		out["dodge"] = true
		return
	if p.state == "slide":
		if in_ruins:
			out["light"] = true  # the cut at its feet
		return
	# it can be lifted only if its arm will not go back before the cut lands
	var startup := int(Sim.RISING.startup)
	var calm: bool = foe.state == "idle" or foe.state == "stagger" \
		or (foe.state == "approach" and foe.t + startup < int(foe.spec.rest)) \
		or (foe.state == "recover" and foe.t + startup < int(foe.spec.recovery)) \
		or (foe.state == "hit" and foe.t + startup < int(foe.spec.hit_stun))
	var liftable: bool = foe.poise == 0 and calm
	if liftable and p.state == "free" and p.facing == toward and ahead > -4.0 and ahead < 30.0 \
			and (not g.has_axe or to_lift):
		out["up"] = true
		out["light"] = true
		return
	_press(g, foe, out)


## A husk thrown up: jump after it (straight out of the rising cut that landed), cut it three times
## as it hangs there, then come down on it with the plunge (or, with the axe, the chop). Before the
## axe, when one more cut would end it, the plunge ends it instead.
func _juggle(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var toward := 1 if foe.x >= p.x else -1
	if p.on_ground:
		if p.state == "rising" and p.landed_hit:
			out["jump"] = true  # it comes out on the cut's first recovery frame
		elif p.state == "free":
			if absf(foe.x - p.x) > 40.0:
				out["right" if toward > 0 else "left"] = true
			else:
				if p.facing != toward and absf(foe.x - p.x) > 4.0:
					out["right" if toward > 0 else "left"] = true
				out["jump"] = true
		return
	var reach := (foe.x - p.x) * p.facing
	# the cut to come, and whether it would leave the husk standing for the plunge
	var next := p.combo + 1 if (p.state == "light" or p.chain > 0) else 0
	var next_damage: int = Sim.AIR_LIGHT[mini(next, 2)].damage
	var finish: bool = not g.has_axe and foe.hp <= next_damage
	if p.state == "light" and p.aloft:
		# the next cut of the chain once this one has landed, or after the third the chop
		if p.air_cuts < 3 and not finish:
			out["light"] = p.landed_hit and reach > -6.0 and reach < 28.0 and absf(foe.y - p.y) < 30.0
		elif g.has_axe:
			out["heavy"] = true
		return
	if p.state != "free":
		return
	if p.air_cuts < 3 and not finish:
		if reach > -6.0 and reach < 28.0 and absf(foe.y - p.y) < 30.0:
			out["light"] = true
		elif absf(foe.x - p.x) > 4.0:
			out["right" if toward > 0 else "left"] = true
		return
	if g.has_axe:
		out["heavy"] = true  # the chop slams it down and ends the string
		return
	# over it, and down on it: the second jump first if the cuts have brought her down low
	if absf(foe.x - p.x) > 6.0:
		out["right" if toward > 0 else "left"] = true
	if p.jumps > 0 and foe.y - p.y < 30.0:
		out["jump"] = true
	elif absf(foe.x - p.x) <= 8.0 and foe.y > p.y + 4.0:
		out["down"] = true
		out["light"] = true


## Whether there is plain ground between two places: no pit, no wall, no change of floor.
func _open_floor(g: Sim, a: float, b: float) -> bool:
	var lo := minf(a, b)
	var hi := maxf(a, b)
	for pit: Array in g.pits:
		if pit[1] > lo and pit[0] < hi:
			return false
	var y := g.iris.y
	var x := lo
	while x <= hi:
		if absf(g.floor_at(x, y) - y) > 0.5:
			return false
		x += 4.0
	return not _wall_between(g, a, b, y + 13.0)


## Whether a ledge hangs 56 to 71 px over the floor near x: one she would vault onto, chasing a
## husk she had lifted.
func _ledge_over(g: Sim, x: float) -> bool:
	var fl := g.stand_y(x)
	for f: Rect2 in g.platforms:
		var up := fl - f.position.y
		if x > f.position.x - 40.0 and x < f.end.x + 40.0 and up >= 56.0 and up <= 71.0:
			return true
	return false


## A cog: wait where its hammer cannot reach for the steam, turn the blow aside, and cut it while it
## reels (its front plates glance everything else).
func _fight_cog(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	var eta := _eta(foe)
	var standing := false
	if eta < 999.0 and dist < float(foe.spec.reach) + 10.0:
		_answer(g, foe, eta, out)
	elif foe.state == "stagger":
		_press(g, foe, out)
	elif dist > float(foe.spec.range) + 24.0:
		_go(g, toward, out)
	elif p.state == "free" and p.facing != toward:
		out["right" if toward > 0 else "left"] = true
	else:
		# where its steam cannot reach: wait for it. One that is held back by the end of its ground
		# never comes, so after a while she goes in to where it will strike.
		standing = true
		waited += 1
		if waited > 40 and dist > float(foe.spec.range) - 8.0:
			_go(g, toward, out)
	if not standing:
		waited = 0


## A lens-eye that has flared and whose line runs through her: a line that is mostly level is met with
## the shield (white ends it; yellow throws it back at the eye), one that comes down or up is stepped out of.
func _eye_threat(g: Sim, out: Dictionary) -> bool:
	var p := g.iris
	var chest := Vector2(p.x, p.y - 20.0)
	for f: Sim.Foe in g.foes:
		if f.kind != "lenseye" or f.state != "flare":
			continue
		var at := g.eye_pos(f)
		var v: Vector2 = Sim.Light.DIRS[f.locked_dir]
		var rel := chest - at
		if rel.dot(v) <= 0.0 or absf(rel.cross(v)) > 14.0:
			continue          # it does not point at her
		var toward := 1 if at.x >= p.x else -1
		if absf(v.x) >= 0.7:
			var aim: Variant = _turn_aim(g)
			if aim != null and p.stance == "yellow":
				out["aim"] = aim
			_answer(g, f, float(Sim.CUE) - f.t, out)
			return true
		_go(g, -toward if absf(at.x - p.x) < 2.0 else (1 if p.x >= at.x else -1), out)
		return true
	return false


## Frames until a beast's horns reach her, or 999.
func _beast_eta(g: Sim, foe: Sim.Foe) -> float:
	var p := g.iris
	var s := foe.spec
	var ahead := (p.x - foe.x) * foe.facing  # how far in front of its horns she stands
	match foe.state:
		"tell":
			if ahead < float(s.get("under", 10.0)):
				return float(s.tell) - foe.t + float(s.toss_tell)  # too close to charge: it will toss
			return float(s.tell) - foe.t + maxf(0.0, (ahead - float(s.front) - 8.0) / float(s.charge_speed))
		"charge":
			if ahead > 0.0:
				return maxf(0.0, (ahead - float(s.front) - 8.0) / float(s.charge_speed))
		"toss_tell":
			if absf(foe.x - p.x) < float(s.toss_reach) + 10.0:
				return float(s.toss_tell) - foe.t
		"toss":
			return 0.0
	return 999.0


func _fight_beast(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var s := foe.spec
	var eta := _beast_eta(g, foe)
	if eta < 999.0:
		_answer(g, foe, eta, out)
	elif foe.state == "charge":
		pass  # it has gone by: let it run itself out
	else:
		_press(g, foe, out)


func _fight_bearer(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var s := foe.spec
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	match foe.state:
		"thrust_windup":
			if dist < float(s.thrust_reach) + 12.0:
				_answer(g, foe, float(s.thrust_windup) - foe.t, out)
		"thrust":
			_answer(g, foe, 0.0, out)
		"sweep_windup", "again":
			# the cloth cannot be turned aside: be in the air when it comes
			if float(s[foe.state]) - foe.t <= 3.0 and p.on_ground and p.state == "free" and dist < float(s.sweep_reach) + 16.0:
				out["jump"] = true
		"sweep":
			if p.on_ground and p.state == "free" and foe.t < 4:
				out["jump"] = true
		"stagger", "thrust_recover", "sweep_recover", "plant":
			_press(g, foe, out)
		_:
			# stand where the pole can reach, and wait for it
			if dist > 84.0:
				_go(g, toward, out)
			elif p.state == "free" and p.facing != toward:
				out["right" if toward > 0 else "left"] = true


## The Vigil Keeper's halo, and its beam when it is aimed at her. The halo is faced a few frames before it
## arrives and turned back; a beam is met with the shield (white ends it), unless the mirrors are to have it.
func _vigil_threat(g: Sim, out: Dictionary) -> bool:
	var p := g.iris
	var v := g.vigil
	if not g.halo.is_empty() and not bool(g.halo.turned):
		var vx := float(g.halo.vx)
		if (p.x - float(g.halo.x)) * vx > 0.0 and p.y > v.y - 16.0:
			var eta := absf(float(g.halo.x) - p.x) / absf(vx)
			if eta <= 12.0:
				var toward := -int(signf(vx))
				if p.state == "free":
					if p.facing != toward:
						out["right" if toward > 0 else "left"] = true
					elif eta <= 6.0:
						out["parry"] = true
				return true
	if vigil_mode == "timing":
		var shot := g.vigil_shot(v)
		if not shot.is_empty():
			var side := 1 if int(shot.dir) == 0 else -1
			if (p.x - v.x) * side > 0.0:
				_answer(g, v, float(shot.eta), out)
				return true
	return false


## The Vigil Keeper by timing: parry the slam and counter in the reel (and in the moments its plates stand open
## after a slam), wait within its reach otherwise. By the mirrors: see _mirror_duty.
func _fight_vigil(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var s := foe.spec
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	if vigil_mode == "mirrors":
		_mirror_duty(g, out)
		return
	match foe.state:
		"slam_windup":
			if dist < float(s.slam_reach) + 10.0:
				_answer(g, foe, float(g._vigil_len(foe, "slam_windup")) - foe.t, out)
		"slam":
			_answer(g, foe, 0.0, out)
		"halo_windup":
			# at arm's length the halo is on her the moment it is thrown: the shield goes up for its cue
			if dist < 24.0 + Sim.HALO_R + Sim.HALF + 12.0:
				_answer(g, foe, float(s.halo_windup) - foe.t, out)
		"stagger", "reel":
			# she is not to be caught in a swing when it recovers: nothing new starts in its last 18 frames
			var length := int(s.stagger) if foe.state == "stagger" else foe.reel_len
			if foe.t + 18 < length:
				_press(g, foe, out)
		"slam_recover":
			if foe.t <= int(s.open):
				_press(g, foe, out)
		_:
			# where its staff reaches and her blade does too
			if dist > 50.0:
				_go(g, toward, out)
			elif p.state == "free" and p.facing != toward:
				out["right" if toward > 0 else "left"] = true


## By the mirrors alone: stand behind the left pair (where its beam, fired at her side, cannot reach her),
## turn the chest mirror and the head mirror to where they send the beam up and back along the crown's row,
## and wait there. She never swings at the Keeper. The halo is parried (it comes along the floor), the slam
## falls short of her.
func _mirror_duty(g: Sim, out: Dictionary) -> void:
	var chest: Dictionary = g.light.mirrors["v1c"]
	var head: Dictionary = g.light.mirrors["v1h"]
	var at := float(chest.x) - 16.0       # clear of the row the beam runs along (it ends at the mirror)
	if int(chest.pending) != 1:
		_cut(g, chest, {"cut": "v1c", "at": at, "face": 1}, out)
	elif int(head.pending) != 3:
		_cut(g, head, {"cut": "v1h", "at": at, "face": 1, "rise": true}, out)
	else:
		var dx := at - g.iris.x
		if absf(dx) > 8.0:
			_go(g, 1 if dx > 0.0 else -1, out)
		elif g.iris.state == "free" and g.iris.facing != 1:
			out["right"] = true


## The Golden Sanctum's puzzles, by the level's `plan`. An entry runs while she is between its `at` and its
## `past`: its actions in order, the first one not yet done. A cut walks to its spot, faces the mirror and
## swings (once the last turn is over) until the mirror is going to the step asked; a wait stands where she is
## until the socket burns. Returns whether it took the frame (so she does not walk on).
func _plan(g: Sim, out: Dictionary) -> bool:
	if g.veins != null:
		return _vein_plan(g, out)
	if g.light == null:
		return false
	var p := g.iris
	for e: Dictionary in _rooms(g):
		if p.x < float(e.at) or p.x > float(e.past):
			continue
		for a: Dictionary in e.do:
			if a.has("wait"):
				if g.light.is_lit(String(a.wait)):
					continue
				return true
			if a.has("shine") or a.has("turn"):
				if g.light.is_lit(String(a.get("shine", a.get("turn", "")))):
					continue
				_stand_at(g, a, out)
				# her own lamp is held on the lens until it burns: always for a `shine`, and for a `turn` once there is
				# no eye left to give her a beam to turn (she has had to put it out)
				if (a.has("shine") or not _eye_alive(g, float(a.at))) and p.state == "free" and p.facing == int(a.face) \
						and p.stance == "yellow":
					out["shine"] = true
					if a.has("aim"):
						out["aim"] = Vector2i(int(a.aim[0]), int(a.aim[1]))
				return true
			var m: Dictionary = g.light.mirrors[String(a.cut)]
			if int(m.pending) == int(a.to):
				continue
			_cut(g, m, a, out)
			return true
	return false


## The Ember Hearth's rooms, by the level's `hearth_plan`. An entry runs while she is between its `at` and its
## `past`: its actions in order, the first one not yet done. A `shine` stands at `stand`, faces the way it
## says in yellow and holds her beam until its wick has had fire on it (`edge`); a `wait` stands where it
## says until the brazier `wait` burns (and the gate `gate`, if it names one, lets her through). Returns
## whether it took the frame.
func _hearth_plan(g: Sim, out: Dictionary) -> bool:
	plan_color = ""
	if g.flame == null:
		return false
	var p := g.iris
	for id: String in g.flame.edges:
		if not g.flame.burnt(id):
			seen_fire.erase(id)
		elif not seen_fire.has(id):
			seen_fire[id] = g.frame
	for e: Dictionary in g.level(g.stage).get("hearth_plan", []):
		if p.x < float(e.at) or p.x > float(e.past):
			continue
		for a: Dictionary in e.do:
			if a.has("shine"):
				if a.has("fire"):
					if g.flame.burnt_beyond_cut(String(a.fire)):
						continue
				elif g.flame.touched(String(a.edge)) or (a.has("until") and g.flame.is_lit(String(a.until))):
					continue
				if _walk_to(g, a, out):
					return true
				if a.has("sync") and p.shine_t == 0 and _heat_hold(g, 1, 26):
					return true   # (the walk across the grates after this shine is the delay before the next: start it when the wave allows)
				if a.has("after") and g.frame - int(seen_fire.get(String(a.after), g.frame)) < int(a.get("delay", 0)) and p.shine_t == 0:
					return true   # (a wick is relit a set time after another began: wait that long first)
				plan_color = "yellow"
				if p.state == "free" and p.on_ground and p.facing == int(a.face) and p.stance == "yellow":
					out["shine"] = true
				return true
			if a.has("cut"):
				if not g.flame.edges[String(a.cut)].gaps.is_empty():
					continue
				if _walk_to(g, a, out):
					return true
				if p.state == "free" and p.facing == int(a.face) and p.stance == "red" and g.frame % 14 == 0:
					out["light"] = true
				elif p.state == "light" and g.frame % 14 == 0:
					out["light"] = true
				return true
			if a.has("clear"):
				if not g.runners_coming(String(a.clear)):
					continue
				if a.has("stand"):
					_walk_to(g, {"stand": a.stand, "face": 1}, out)
				return true   # (wickrunners are still to come or on their way down the wick: stand where she is safe)
			if a.has("wait"):
				var lit: bool = g.flame.is_lit(String(a.wait))
				if lit and (not a.has("gate") or g.hearth.passable(String(a.gate))):
					continue
				if a.has("stand"):
					_walk_to(g, {"stand": a.stand, "face": 1}, out)
				return true
	return false


## Goes to where an action is done from (`stand`) and faces the way it asks, not into a flaring grate. True while on the way.
func _walk_to(g: Sim, a: Dictionary, out: Dictionary) -> bool:
	var p := g.iris
	var dx := float(a.stand) - p.x
	if absf(dx) > (14.0 if spot == "s%d" % int(a.stand) else 8.0):
		spot = ""
		if not _heat_hold(g, 1 if dx > 0.0 else -1):
			_go(g, 1 if dx > 0.0 else -1, out)
		return true
	spot = "s%d" % int(a.stand)
	if p.state == "free" and p.facing != int(a.face):
		out["right" if int(a.face) > 0 else "left"] = true
		return true
	return false


## Whether she should hold where she is for a grate ahead (going `dir`) to go dark: walking on now would bring her
## onto a flaring grate, by her slowest stride or her fastest.
func _heat_hold(g: Sim, dir: int, delay := 0) -> bool:
	if g.hearth == null or g.hearth.heats.is_empty():
		return false
	var p := g.iris
	for h: HearthMachines.Heat in g.hearth.heats:
		if not h.on or (h.y >= 0.0 and absf(p.y - h.y) > 40.0):
			continue   # (a grate in another floor, the counter over the road, is not hers to wait for)
		var near: float = (h.x - p.x) if dir > 0 else (p.x - (h.x + h.w))
		var far: float = (h.x + h.w - p.x) if dir > 0 else (p.x - h.x)
		if far < -4.0 or near > 200.0:
			continue
		if near < 0.0 and far >= 0.0:
			continue   # already on it: keep going
		var t0 := maxi(0, int(near / 2.9) - 6) + delay
		var t1 := int(far / 2.2) + 8 + delay
		if g.hearth.flares_between(h.x, h.x + h.w, t0, t1, p.y):
			return true
	return false


## The Violet Hospice's puzzles, by the room's plan (the level's `plans`): steps [kind, id, until] in order, the
## first one whose `until` does not hold yet being the one she does. A slash or a flip walks to the seam or
## the valve in red and swings until the third cut lands; a plug walks to the throat in blue and lays a slab
## whenever there is none there (a slab thaws), until the thing it was for is done. Returns whether it took the frame.
func _vein_plan(g: Sim, out: Dictionary) -> bool:
	var room := g.room_at(g.iris.x)
	if room.is_empty():
		return false
	var plan: Array = g.level(g.stage).get("plans", {}).get(String(room.id), [])
	for st: Array in plan:
		if st.size() > 2 and g.veins.all_cond(String(st[2])):
			continue
		# a step marked "quiet" is the optional wing's: only when asked for, and once purple is hers
		if st.size() > 3 and String(st[3]) == "quiet" and not (quiet and g.owns("purple")):
			continue
		_vein_step(g, st, out)
		return true
	return false


func _vein_step(g: Sim, st: Array, out: Dictionary) -> void:
	var p := g.iris
	var vs = g.veins
	var kind := String(st[0])
	var id := String(st[1])
	var at := 0.0
	var color := "red"
	var plugged := false
	match kind:
		"rend":
			for z: Dictionary in g.seams:
				if z.id == id:
					at = float(z.x) - 30.0
			color = "purple"
		"slash":
			at = float(vs.sluice_by_id(id).x) - 30.0
		"flip":
			at = float(vs.valve_by_id(id).x) - 30.0
		"plug":
			at = float(vs.throat_by_id(id).x) - 20.0
			color = "blue"
			plugged = bool(vs.throat_by_id(id).plugged)
			if plugged:
				# a dam held for a stir longer than a slab lives is held by pressing again as it cracks
				for sl: Dictionary in vs.slabs:
					if String(sl.throat) == id and int(sl.t) >= int(g.ICE.life) - int(g.ICE.crack) - 30:
						plugged = false
		"shatter":
			for gl: Dictionary in g.glass:
				if gl.id == id:
					at = float(gl.x) - 40.0
	wear = color
	if g.owns(color) and p.stance != color:
		out["color"] = color
	var ty := g.ground
	match kind:
		"rend":
			for z: Dictionary in g.seams:
				if z.id == id and float(z.floor) >= 0.0:
					ty = float(z.floor)
		"slash":
			ty = float(vs.sluice_by_id(id).y)
		"flip":
			ty = float(vs.valve_by_id(id).y)
		"plug":
			ty = float(vs.throat_by_id(id).y)
	var up_x := at if kind == "rend" else at + 30.0     # (a seam is climbed to from beside it, not from under it)
	var ledge := _ledge_for(g, up_x, ty, 6.0 if kind == "plug" else 50.0)
	if ledge.size.x > 0.0 and _climb(g, ledge, up_x, out):
		return
	var key := "vein%s%s" % [kind, id]
	var dx := at - p.x
	if absf(dx) > (14.0 if spot == key else 8.0):
		spot = ""
		_go(g, 1 if dx > 0.0 else -1, out)
		return
	spot = key
	if p.state != "free":
		return
	if p.facing != 1:
		out["right"] = true
		return
	if p.stance != color:
		return
	vein_beat += 1
	if vein_beat % 6 == 0 and not plugged and (kind != "plug" or g.ice_cool == 0):
		out["light"] = true


## A seam or valve too high to reach from the floor is cut from a ledge: the ledge under (x, y), or an empty rect.
func _ledge_for(g: Sim, x: float, y: float, reach := 50.0) -> Rect2:
	if g.ground - y <= reach:
		return Rect2()
	for r: Rect2 in g.platforms:
		if x >= r.position.x - 40.0 and x <= r.end.x + 40.0 and r.position.y >= y - 2.0 and r.position.y <= y + 56.0:
			return r
	return Rect2()


## Get up onto a ledge: stand under it, jump, and jump again at the top of the first if it was not enough.
## True while she is still getting there.
func _climb(g: Sim, r: Rect2, x: float, out: Dictionary) -> bool:
	var p := g.iris
	if p.on_ground and absf(p.y - r.position.y) < 3.0 and p.x > r.position.x - 4.0 and p.x < r.end.x + 4.0:
		return false
	var under := clampf(x, r.position.x + 10.0, r.end.x - 10.0)
	var dx := under - p.x
	if p.on_ground:
		if absf(dx) > 6.0:
			_go(g, 1 if dx > 0.0 else -1, out)
		else:
			out["jump"] = true
	else:
		if absf(dx) > 3.0:
			out["right" if dx > 0.0 else "left"] = true
		if p.vy > -0.4 and p.jumps > 0 and p.y > r.position.y + 2.0:
			out["jump"] = true
	return true


## The Matron: parry what she throws (the blow's own color, or blue for her lamp), swap to red inside a freeze and cut
## three times; step out of a column before it drops; hold still outside her reach and let her come.
func _fight_matron(g: Sim, m: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	for h: Dictionary in g.hazards:
		if absf(p.x - float(h.x)) < g.LINEN_HALF + 14.0 and int(h.t) < g.LINEN_DROP - 1:
			var away := -1 if p.x <= float(h.x) else 1
			if p.x < float(g.arena[0]) + 30.0:
				away = 1
			elif p.x > float(g.arena[1]) - 30.0:
				away = -1
			_go(g, away, out)
			return
	var dist := absf(m.x - p.x)
	var toward := 1 if m.x >= p.x else -1
	if m.state == "stagger":
		if m.t <= 1:
			matron_windows += 1
		if not matron_plain and g.owns("red") and p.state == "free":
			out["color"] = "red"
		elif matron_plain and p.state == "free":
			out["color"] = ""
		# (a sweep she jumped leaves her in the air with the answer still hers: the lunge takes her to it)
		if p.state == "free" and p.free > 0 and not p.on_ground:
			out["light"] = true
		else:
			_press(g, m, out, false)
		return
	if p.state == "free" and p.facing != toward:
		out["right" if toward > 0 else "left"] = true
	elif dist < 36.0 and p.state == "free":
		_go(g, -toward, out)
	elif dist > 110.0:
		_go(g, toward, out)


## The Gardener: parry what she throws (the blow's own color, or blue for a green one), cut inside the reel, step out of
## a bramble before it rises, and otherwise hold still outside her reach and let her come.
func _fight_gardener(g: Sim, m: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	for h: Dictionary in g.hazards:
		if absf(p.x - float(h.x)) < g.LINEN_HALF + 14.0 and int(h.t) < g.LINEN_DROP - 1:
			var away := -1 if p.x <= float(h.x) else 1
			if p.x < float(g.arena[0]) + 30.0:
				away = 1
			elif p.x > float(g.arena[1]) - 30.0:
				away = -1
			_go(g, away, out)
			return
	var dist := absf(m.x - p.x)
	var toward := 1 if m.x >= p.x else -1
	if m.state != "stagger":
		in_window = false
	if m.state == "stagger":
		if not in_window:
			gardener_windows += 1
			in_window = true
		if p.state == "free" and g.owns("green") and p.stance != "green":
			out["color"] = "green"   # the poison keeps working after the reel
		_press(g, m, out, false)
		return
	if p.state == "free" and p.facing != toward:
		out["right" if toward > 0 else "left"] = true
	elif dist < 36.0 and p.state == "free":
		_go(g, -toward, out)
	elif dist > 110.0:
		_go(g, toward, out)


## A sporecap's cloud cannot be parried, only jumped or stood outside of: she goes in just after it vents, jumps as
## the next one swells, and cuts it down in between.
func _fight_sporecap(g: Sim, foe: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(foe.x - p.x)
	var toward := 1 if foe.x >= p.x else -1
	if foe.state == "windup" or foe.state == "strike":
		if dist < float(foe.spec.reach) + 10.0:
			if foe.state == "windup" and float(foe.spec.windup) - foe.t <= 10.0 and p.on_ground:
				out["jump"] = true
				out["right" if toward > 0 else "left"] = true
			elif foe.state == "windup" and p.on_ground and float(foe.spec.windup) - foe.t > 10.0:
				_press(g, foe, out)
		return
	_press(g, foe, out)


## The Overgrowth's cliffs. At the foot of each one ahead of her the seed wants water and light: a blue cut, then a
## yellow one within SEED_HOLD frames; then the vine is climbed (toward the wall, up) and the ledge vault takes her
## over the top. Once the green is hers one third cut does both.
func _green_plan(g: Sim, out: Dictionary) -> bool:
	if g.stage != "green" or g.done:
		return false
	var p := g.iris
	for sd: Dictionary in g.seeds:
		if float(sd.top) >= float(sd.base):
			continue   # a rope's seed: nothing to climb, and the bot crosses the gap its own way
		var fx := float(sd.x)
		if p.x > fx + 4.0:
			continue
		if fx - p.x > 220.0:
			return false
		var v := g.vine_of(String(sd.id))
		if p.state != "free" and p.state != "light" and p.state != "heavy":
			return true
		if not v.is_empty():
			out["right"] = true
			out["up"] = true
			return true
		var at := fx - 34.0
		var dx := at - p.x
		if absf(dx) > 6.0:
			_go(g, 1 if dx > 0.0 else -1, out)
			return true
		if p.facing != 1:
			out["right"] = true
			return true
		var color := "blue" if int(sd.wet) == 0 and int(sd.lit) == 0 else ("yellow" if int(sd.lit) == 0 else "blue")
		if g.owns("green") and g.iris.stance == "green":
			color = "green"
		elif g.owns("green"):
			color = "green"
		wear = color
		if p.stance != color:
			out["color"] = color
			return true
		vein_beat += 1
		if vein_beat % 6 == 0:
			out["light"] = true
		return true
	return false


## The Drowned Cathedral, come back to: up the steps of ice that have held in front of a high wall, one at a time.
func _ice_steps(g: Sim, out: Dictionary) -> bool:
	if g.stage != "blue":
		return false
	var p := g.iris
	if p.y > g.ground + 1.0:   # the culvert's ice lies a step below the floor
		out["right"] = true
		if p.on_ground and p.state == "free" and p.x > 3345.0:
			out["jump"] = true
		return true
	var wall := Rect2()
	for s: Rect2 in g.solids:
		if s.end.y >= g.ground and s.position.x > p.x and s.position.x - p.x < 150.0 and p.y > s.position.y:
			wall = s
	if wall.size.x == 0.0:
		return false
	var feet := p.y if p.on_ground else p.stood
	var next := wall
	for r: Rect2 in g.base_platforms:
		if r.end.x > wall.position.x + 1.0 or r.position.x < wall.position.x - 150.0 or r.position.y > feet - 10.0 or r.position.y < feet - 70.0:
			continue
		if next == wall or r.position.y > next.position.y:
			next = r
	var mid := next.position.x + (14.0 if next == wall else next.size.x * 0.5)
	if absf(mid - p.x) > 5.0:
		out["right" if mid > p.x else "left"] = true
	if p.on_ground and p.state == "free" and absf(mid - p.x) < 52.0 or not p.on_ground and p.vy > 0.0 and p.jumps > 0 and p.y > next.position.y - 6.0:
		out["jump"] = true
	return true


## A wave running at her: a jump when it is a few frames away. A line of tears: a step to the nearest gap that is clear of every
## column. Says whether it did something about either.
func _weeper_hazard(g: Sim, out: Dictionary) -> bool:
	var p := g.iris
	var eta := INF
	for wv: Dictionary in g.tide_waves:
		if wv.frozen > 0 or (p.x - wv.x) * wv.dir <= 0.0:
			continue
		eta = minf(eta, absf(p.x - float(wv.x)) / Sim.WAVE_SPEED)
	for f: Sim.Foe in g.foes:
		# the wave not yet loosed: it leaves the Keeper at the end of its wind-up, 28 px ahead of it
		if f.kind == "weeper" and f.state == "windup" and String(f.spec.get("release", "")) == "wave":
			var spawn: float = f.x + f.facing * 28.0
			if (p.x - spawn) * f.facing > 0.0:
				eta = minf(eta, float(int(f.spec.windup) - f.t) + absf(p.x - spawn) / Sim.WAVE_SPEED)
	if eta <= 21.0 and eta >= 14.0 and p.on_ground:
		out["jump"] = true
		waves_jumped += 1
		return true
	if eta < INF and p.on_ground:
		return true       # hold still for it: nothing to walk into
	var best := INF
	var goal := p.x
	var danger := false
	for t: Dictionary in g.tears:
		if int(t.t) <= int(t.fall) and absf(p.x - float(t.x)) < Sim.TEARS_HALF + Sim.HALF + 10.0:
			danger = true
	if not danger:
		return false
	for t: Dictionary in g.tears:
		for side: float in [-1.0, 1.0]:
			var c: float = float(t.x) + side * Sim.TEARS_STEP * 0.5
			var clear: bool = c > float(g.arena[0]) + 20.0 and c < float(g.arena[1]) - 20.0
			for o: Dictionary in g.tears:
				if absf(c - float(o.x)) < Sim.TEARS_HALF + Sim.HALF + 10.0:
					clear = false
			if clear and absf(c - p.x) < best:
				best = absf(c - p.x)
				goal = c
	if absf(goal - p.x) > 3.0:
		out["right" if goal > p.x else "left"] = true
		tears_dodged += 1
	return true


## The Weeping Keeper: parry its slam (in blue: it freezes), cut and swap to red while it reels, give the wave and the tears
## their answers (see _weeper_hazard), and keep to a slam's distance without standing in it.
func _fight_weeper(g: Sim, w: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(w.x - p.x)
	var toward := 1 if w.x >= p.x else -1
	if w.state == "stagger":
		if g.owns("red") and p.state == "free":
			out["color"] = "red"
		_press(g, w, out, false)
		return
	if dist < 56.0 and p.state == "free":
		_go(g, -toward, out)
	elif p.state == "free" and p.facing != toward:
		out["right" if toward > 0 else "left"] = true
	elif dist < 56.0 and p.state == "free":
		_go(g, -toward, out)
	elif dist > 100.0:
		_go(g, toward, out)


## The Hearthwarden: parry what it throws (its breath is jumped, not turned), cut it only while it reels, keep outside its
## reach otherwise. In its reel the bot swaps to orange, whose echo and ember make each cut worth more; the next blow's
## cue sends it back to red for the shield.
func _fight_warden(g: Sim, w: Sim.Foe, out: Dictionary) -> void:
	var p := g.iris
	var dist := absf(w.x - p.x)
	var toward := 1 if w.x >= p.x else -1
	if w.spec.get("jet", false) and (w.state == "windup" or w.state == "strike") and dist < float(w.spec.reach) + 40.0:
		# the breath goes under a jump begun as it swells
		if w.state == "windup" and float(w.spec.windup) - float(w.t) <= 7.0 and p.on_ground and p.state == "free":
			out["jump"] = true
		elif p.state == "free" and p.facing != toward and p.on_ground:
			out["right" if toward > 0 else "left"] = true
		return
	if w.state == "stagger":
		if w.t <= 1:
			warden_windows += 1
		if p.state == "free":
			out["color"] = "" if warden_plain else ("orange" if g.owns("orange") else "red")
		_press(g, w, out, false)
		return
	if warden_cord and g.owns("red") and _cord_whole(g) and p.state == "free":
		if _cut_cord(g, w, out):
			return
	if p.state == "free" and p.facing != toward:
		out["right" if toward > 0 else "left"] = true
	elif dist < 40.0 and p.state == "free":
		_go(g, -toward, out)
	elif dist > 110.0:
		_go(g, toward, out)


## Whether the Hearthwarden's draught cord can still starve it this fight.
func _cord_whole(g: Sim) -> bool:
	var w := g.hearthwarden
	return w != null and w.gutters < int(w.spec.gutters) and not w.fed_cut and w.state != "stagger"


## Walk to a place on the cord well clear of the Warden's hearth (190 px west of it for the first starving, 260 for the
## second) and cut it there with a red three-cut chain. False when she is mid-blow and has nothing to press.
func _cut_cord(g: Sim, w: Sim.Foe, out: Dictionary) -> bool:
	var p := g.iris
	var spot := w.home - 190.0 - 70.0 * float(w.gutters)
	if p.state == "free" and absf(p.x - spot) > 6.0:
		_go(g, 1 if spot > p.x else -1, out)
		return true
	if p.state != "free" and p.state != "light":
		return false
	out["color"] = "red"
	if p.state == "free" and p.facing != 1:
		out["right"] = true
		return true
	out["light"] = true
	return true


## Whether a lens-eye that can see the spot x is still alive.
func _eye_alive(g: Sim, x: float) -> bool:
	for f: Sim.Foe in g.foes:
		if f.kind == "lenseye" and f.state != "dead" and f.state != "gone" and absf(f.x - x) <= 250.0:
			return true
	return false


## The level's rooms: the tower's `plan`, then the road's after the Keeper.
func _rooms(g: Sim) -> Array:
	var lv := g.level(g.stage)
	return lv.get("plan", []) + lv.get("road", [])


## Walk to where an action is done from (within 8 px, 14 once there), and face the way it asks.
func _stand_at(g: Sim, a: Dictionary, out: Dictionary) -> void:
	var p := g.iris
	var key := "at%d" % int(a.at)
	var dx := float(a.at) - p.x
	if absf(dx) > (14.0 if spot == key else 8.0):
		spot = ""
		_go(g, 1 if dx > 0.0 else -1, out)
		return
	spot = key
	if p.state == "free" and p.facing != int(a.face):
		out["right" if int(a.face) > 0 else "left"] = true


## Where the level wants a turned beam aimed: the `turn` action of the plan she is in (null if none).
func _turn_aim(g: Sim) -> Variant:
	var p := g.iris
	for e: Dictionary in _rooms(g):
		if p.x < float(e.at) or p.x > float(e.past):
			continue
		for a: Dictionary in e.do:
			if a.has("turn") and not g.light.is_lit(String(a.turn)):
				return Vector2i(int(a.aim[0]), int(a.aim[1]))
	return null


func _cut(g: Sim, m: Dictionary, a: Dictionary, out: Dictionary) -> void:
	var p := g.iris
	var dx := float(a.at) - p.x
	# a spot is within 8 px, but turning round to the mirror moves her a little: once there, 14 will do
	if absf(dx) > (14.0 if spot == String(a.cut) else 8.0):
		spot = ""
		_go(g, 1 if dx > 0.0 else -1, out)
		return
	spot = String(a.cut)
	if p.state != "free":
		return
	var face := int(a.face)
	if p.facing != face:
		out["right" if face > 0 else "left"] = true
	elif int(m.turning) == 0 and int(m.cool) == 0:
		if bool(a.get("rise", false)):
			out["up"] = true      # a mirror above her head is cut with the rising cut
		out["light"] = true


## Whether a lift she is about to step onto is not at her feet and resting: she waits at the edge
## (a cycling lift is met, not caught).
func _lift_not_ready(g: Sim, dir: int) -> bool:
	if g.machines == null:
		return false
	var p := g.iris
	for m: Dictionary in g.machines.list:
		if String(m.kind) != "lift" or absf(p.y - float(m.y0)) > 4.0:
			continue
		var edge := float(m.x) if dir > 0 else float(m.x) + float(m.w)
		var d := (edge - p.x) * dir
		if d < -2.0 or d > 40.0:
			continue
		var ready: bool = bool(m.on) and absf(float(m.y) - float(m.y0)) < 0.5 and int(m.rest) >= 50
		if not ready:
			return true
	return false


## A piston ahead (within 50 px, and she is at its height): she goes only while it is safely far from its
## strike, and not at all once it is warning.
func _piston_not_safe(g: Sim, dir: int) -> bool:
	if g.machines == null:
		return false
	var p := g.iris
	for m: Dictionary in g.machines.list:
		if String(m.kind) != "piston" or int(m.phase) < 0 or absf(p.y - (float(m.y) + float(m.h))) > 4.0:
			continue
		var head_lo := float(m.x) if int(m.dir) > 0 else float(m.x) - float(m.reach)
		var d := head_lo - p.x if dir > 0 else p.x - (head_lo + float(m.reach))
		if d < 0.0 or d > 50.0:
			continue          # in it already (keep going) or still far off
		var phase := int(m.phase)
		if phase < 12 or phase > 76:
			return true
	return false


func _travel(g: Sim, out: Dictionary) -> void:
	var p := g.iris
	var target := g.width
	if g.axe_x >= 0.0:
		target = g.axe_spot()  # where she will kneel to the axe: stand there until the quiet has passed
		if p.facing != g.axe_dir:
			# come at the spot from beyond it, so that she waits there facing the axe
			target -= g.axe_dir * 2.0 * STEP
	elif g.spark_live:
		target = g.spark_x
	elif g.stage == "gray" and g.village == "race":
		target = g.seat_x()  # up the bell tower, to sit beside Sable
	elif g.stage == "home":
		target = g.home_x  # the red cloth, now tied on the tower; she stops a little short of it
	elif g.stage == "purple" or g.stage == "purple_room":
		target = g.exit_x  # the Matron's hall; after her, the dock
		if g.stage == "purple" and quiet and g.owns("purple") and not g.ledger_done:
			# the optional wing: the Ledger ends it. From the main wards, back through the shortcut to the Rotunda first
			var wing := 1e9
			var shortcut := 0.0
			for w: Dictionary in g.warps:
				if w.id == "to_quiet":
					wing = float(w.to) - 40.0
				elif w.id == "shortcut":
					shortcut = float(w.at)
			target = g.ledger_x + 4.0
			for w: Dictionary in g.warps:
				# come back to, the Rotunda's seam stands open: only the ledge it is on is left to climb
				if g.quiet != null and w.id == "to_quiet" and absf(p.x - float(w.at)) < 160.0:
					if _climb(g, _ledge_for(g, float(w.at) - 60.0, float(w.y)), float(w.at) - 60.0, out) and p.y > float(w.y) + 1.0:
						return
			if p.x > 2600.0 and p.x < wing:
				target = shortcut - 4.0
	elif g.stage == "yellow" or g.stage == "yellow_room" or g.stage == "green":
		target = g.exit_x + 4.0
	elif g.stage == "red":
		target = g.exit_x + 4.0
		if g.bearer.state == "dead" and not g.has_red:
			target = g.banner_spot()  # the banner: go and stand beside its pole
	var dir := 0
	if target > p.x + STEP:
		dir = 1
	elif target < p.x - STEP:
		dir = -1
	if dir == 0:
		if g.axe_x >= 0.0 and p.facing != g.axe_dir and p.state == "free":
			# beyond the axe's spot: one step back toward it turns her round
			out["right" if g.axe_dir > 0 else "left"] = true
		# there: wait. Pressing on would only walk her back and forth across the spot.
		return
	# a sealed way across her path: a red cut opens it
	for s: Dictionary in g.seals:
		if not s.open and int(s.block) >= 0 and (float(s.x) - p.x) * dir > -4.0 and (float(s.x) - p.x) * dir < 34.0:
			if g.has_red and p.stance == "red":
				# the slash is the third cut of the chain
				if p.state == "free" and p.facing != dir:
					out["right" if dir > 0 else "left"] = true
				else:
					out["light"] = true
			return
	if _lift_not_ready(g, dir) or _piston_not_safe(g, dir):
		return
	_go(g, dir, out)
	# a slide on a clear run: once a stretch, at speed, with nothing near to fight and nothing ahead
	if not slid and p.state == "free" and p.on_ground and p.facing == dir and p.momentum >= 0.5 \
			and p.dodge_cooldown == 0 and not out.has("jump") and absf(target - p.x) > 100.0 \
			and _nearest(g, 160.0, false) == null and _clear_ahead(g, dir, 100.0):
		out["dodge"] = true
		slid = true


## Whether the next `span` px her way are plain running: no pit's lip, wall, edge, locked edge or end
## of the stage.
func _clear_ahead(g: Sim, dir: int, span: float) -> bool:
	var p := g.iris
	var to := p.x + dir * span
	if to < Sim.HALF + 2.0 or to > g.width - Sim.HALF - 2.0:
		return false
	if g.locked.x >= 0.0 and (to < g.locked.x or to > g.locked.y):
		return false
	var d := 0.0
	while d <= span:
		if absf(g.floor_at(p.x + dir * d, p.y) - p.y) > 0.5:
			return false
		d += 4.0
	for s: Rect2 in g.solids:
		var lo := minf(p.x, to) - Sim.HALF
		var hi := maxf(p.x, to) + Sim.HALF
		if s.end.x > lo and s.position.x < hi and p.y > s.position.y + 0.01 and p.y - Sim.TALL < s.end.y:
			return false
	return true
