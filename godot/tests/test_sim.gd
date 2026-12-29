extends SceneTree
## Run: godot --headless --path godot -s tests/test_sim.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func run(g: Sim, frames: int, input: Dictionary = {}) -> void:
	for i in frames:
		g.step(input)


func saw(g: Sim, kind: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == kind:
			return true
	return false


# The first event of a kind on this step, or {} if there was none.
func event(g: Sim, kind: String) -> Dictionary:
	for e: Dictionary in g.events:
		if e.type == kind:
			return e
	return {}


# Arrange for a foe's blow to land on the step after `steps` more steps (0: on the very next one).
func blow_in(f: Sim.Foe, steps: int) -> void:
	var lands := int(f.spec.get("lands", 0))
	f.hit_done = false
	if steps <= lands - 1:
		f.enter("strike")
		f.t = lands - 1 - steps
	else:
		f.enter("windup")
		f.t = int(f.spec.windup) - 1 + lands - steps
		f.tolled = true


# Training has begun; Sable's blow lands on the step after next. Iris is in range and facing them.
func about_to_be_hit() -> Sim:
	var g := Sim.new()
	g.training = "on"
	g.iris.x = 1710.0
	g.sable.x = 1750.0
	blow_in(g.sable, 1)
	return g


# In the open field, far from anything.
func in_the_open() -> Sim:
	var g := Sim.new()
	g.iris.x = 2020.0
	g.lit = 1
	return g


# The Red Kingdom with one foe of a kind placed `gap` in front of her, on open ground.
func facing(kind: String, gap: float) -> Array:
	var g := Sim.new("red")
	var f: Sim.Foe = null
	for x: Sim.Foe in g.foes:
		if x.kind == kind and f == null:
			f = x
	g.iris.x = f.x - gap
	g.iris.y = f.y
	g.lit = 0
	for h: Dictionary in g.herd:
		h.shown = true
	return [g, f]


func gray_tests() -> void:
	var g := about_to_be_hit()
	g.step({"parry": true})
	g.step()
	check("timed parry deflects, staggers Sable, frees Iris",
		g.parries == 1 and g.taken == 0 and g.sable.state == "stagger" and g.iris.state == "free")

	g = about_to_be_hit()
	blow_in(g.sable, Sim.PARRY.active + 5)
	g.step({"parry": true})
	run(g, 25)
	check("parrying too early gets hit", g.parries == 0 and g.taken == 1)

	# held on past the window the shield is a guard: the blow is blocked, with a shove, no counter
	g = about_to_be_hit()
	blow_in(g.sable, Sim.PARRY.active + 6)
	g.step({"parry": true, "parry_held": true})
	var guarded := false
	var shoved := false
	for i in Sim.PARRY.active + 14:
		g.step({"parry_held": true})
		guarded = guarded or g.iris.state == "guard"
		shoved = shoved or saw(g, "guard_block")
	check("a held shield turns into a guard that blocks an ordinary blow (no hit, no parry, no counter)",
		guarded and shoved and g.taken == 0 and g.parries == 0 and g.iris.state == "guard")
	g.step()
	g.step()
	check("and letting go ends the guard", g.iris.state == "free")
	g = in_the_open()
	g.step({"parry": true, "parry_held": true})
	for i in 30:
		g.step({"parry_held": true, "right": true})
	check("the guard walks, slowly", g.iris.state == "guard" and g.iris.x > 2020.0 and g.iris.x - 2020.0 < 30.0 * Sim.GUARD.speed + 1.0)

	# the shield is up for exactly PARRY.active frames: a blow that lands any later gets through
	var caught := 0
	var last_caught := -1
	for early in range(0, 26):
		# the blow lands `early` frames after the press
		g = about_to_be_hit()
		blow_in(g.sable, early)
		g.step({"parry": true})
		run(g, early + 1)
		caught += g.parries
		if g.parries == 1:
			last_caught = early
	check("the parry holds for %d frames (got %d, the last a blow landing %d frames after the press)" % [Sim.PARRY.active, caught, last_caught],
		caught == Sim.PARRY.active and last_caught == int(Sim.PARRY.active) - 1 and int(Sim.PARRY.active) == 14)

	g = about_to_be_hit()
	g.iris.facing = -1
	g.step({"parry": true})
	run(g, 3)
	check("parrying with your back turned gets hit", g.taken == 1)

	# hop toward the blow: she is inside its reach while it is live, and it passes through her
	g = about_to_be_hit()
	g.iris.x = 1725.0
	blow_in(g.sable, 5)
	g.step({"dodge": true, "right": true})
	var inside := false
	for i in 12:
		g.step({"right": true})
		if g.sable.state == "strike" and absf(g.sable.x - g.iris.x) < float(g.sable.spec.reach):
			inside = true
	check("a hop passes through the strike while she is inside it", g.taken == 0 and inside)

	g = about_to_be_hit()
	run(g, 6)
	check("Sable's blow knocks her down but costs no health", g.taken == 1 and g.iris.hp == Sim.MAX_HP)

	# Sable shows her the parry: cuts between swings are turned aside, and the swings still come
	g = Sim.new()
	g.training = "on"
	g.iris.x = 1710.0
	g.sable.x = 1746.0
	g.sable.enter("approach")
	var turned := 0
	var blows := 0
	for i in 400:
		g.step({"light": i % 5 == 0, "right": g.iris.x < g.sable.x - 30.0})
		turned += 1 if saw(g, "glance") else 0
		blows += 1 if saw(g, "hurt") else 0
	check("Sable turns her cuts aside and still swings on time (%d turned, %d blows)" % [turned, blows],
		turned >= 3 and blows >= 2 and g.iris.hp == Sim.MAX_HP)

	g = in_the_open()
	var seen := {}
	for i in 70:
		g.step({"light": i % 6 == 0})
		if g.iris.state == "light":
			seen[g.iris.combo] = true
	check("light presses chain into three hits", seen.keys() == [0, 1, 2])

	g = in_the_open()
	g.has_axe = true
	g.step({"light": true})
	g.step({"dodge": true})
	var cancelled := g.iris.state == "dodge"
	g = in_the_open()
	g.has_axe = true
	g.step({"heavy": true})
	g.step({"dodge": true})
	check("a hop cancels light, not heavy windup", cancelled and g.iris.state == "heavy")

	# Shift alone is the hop back; with a direction held it is the slide that way (the forward hop
	# on open ground is gone: changed on purpose by the new moves)
	g = in_the_open()
	g.step({"dodge": true})
	run(g, 20)
	var back := 2020.0 - g.iris.x
	g = in_the_open()
	g.step({"dodge": true, "right": true})
	var slid := g.iris.state == "slide" and g.iris.facing == 1
	run(g, 20, {"right": true})
	check("the hop is a short step back (%.0f px), and Shift with right held is the slide (%.0f px in 20 frames)" % [back, g.iris.x - 2020.0],
		back > 30.0 and back < 60.0 and slid and g.iris.x - 2020.0 > 40.0)

	g = in_the_open()
	g.step({"heavy": true})
	check("no axe before Sable falls", g.iris.state == "free")

	g = in_the_open()
	g.has_axe = true
	g.step({"heavy": true})
	check("a cold axe swing reaches back first", g.iris.swap == Sim.HEAVY.swap)

	# a landed cut flows straight into the axe, however early or late K is pressed
	var linked := 0
	for wait in [1, 3, 9, 15, 24]:
		g = Sim.new()
		g.has_axe = true
		g.lit = 1
		g.iris.x = g.foes[0].x - 24.0
		g.foes[0].enter("stagger")  # something to cut that will not cut back
		g.foes[0].t = -500
		g.foes[0].poise = 9999
		g.foes[0].hp = 99
		g.step({"light": true})
		run(g, wait - 1)
		g.step({"heavy": true})
		run(g, 30)
		linked += 1 if (g.iris.state == "heavy" and g.iris.swap == 0) else 0
	check("sword into axe needs no reach after a landed cut, K pressed early or late (%d of 5)" % linked, linked == 5)

	g = in_the_open()
	g.has_axe = true
	g.step({"light": true})
	run(g, 3)
	g.step({"heavy": true})
	run(g, 20)
	check("but a cut that missed still pays the reach", g.iris.state == "heavy" and g.iris.swap == Sim.HEAVY.swap)

	# after a parry K is the crush, the axe from the shield with no reach-back; J then K is the
	# lunge and then the axe, linked (changed on purpose: the riposte replaces the plain window)
	g = about_to_be_hit()
	g.has_axe = true
	g.step({"parry": true})
	g.step()
	g.step({"heavy": true})
	var at_once := g.iris.state == "crush" and g.iris.swap == 0
	g = about_to_be_hit()
	g.has_axe = true
	g.iris.x = 1700.0  # too far for the cut to land
	g.step({"parry": true})
	g.step()
	g.step({"light": true})
	var lunged := g.iris.state == "riposte"
	run(g, 5)
	g.step({"heavy": true})
	run(g, 12)
	check("nor after a parry: K is the crush, and J then K the lunge and the linked axe",
		at_once and lunged and g.iris.state == "heavy" and g.iris.swap == 0)

	g = in_the_open()
	g.step({"jump": true})
	run(g, 8)
	g.step({"jump": true})
	var vy := g.iris.vy
	g.step({"jump": true})
	var no_third := g.iris.vy > vy
	run(g, 120)
	check("exactly two jumps, then lands", no_third and g.iris.y == g.ground)

	# the shield answers out of a cut's recovery, even with another cut already asked for
	g = in_the_open()
	g.step({"light": true})
	run(g, 9)  # into its recovery
	g.step({"parry": true})
	var from_recovery := g.iris.state == "parry"
	g = in_the_open()
	g.step({"light": true})
	run(g, 4)  # the blade is still out
	g.step({"parry": true})
	run(g, 5)
	check("the shield cuts a sword's recovery short, pressed during it or a moment before",
		from_recovery and g.iris.state == "parry")

	g = in_the_open()
	g.step({"jump": true})
	run(g, 36)
	g.step({"jump": true, "light": true})  # pressed a few frames before she lands, mid-cut
	run(g, 3)
	g.step({"parry": true})
	run(g, 2)
	check("a press made a little early is remembered", g.iris.state == "parry" or not g.iris.on_ground)

	# the bell tower's left wall: fall against it holding right, and she holds on
	g = Sim.new()
	var tower := Rect2()
	for b: Dictionary in g.blocks:
		if b.kind == "tower":
			tower = b.rect
	g.iris.x = tower.position.x - Sim.HALF - 1.0
	g.iris.y = 40.0
	g.iris.on_ground = false
	g.iris.vy = 2.0
	run(g, 12, {"right": true})
	var held := g.iris.cling == 1 and g.iris.vy <= Sim.CLING_SLIDE
	var y_held := g.iris.y
	g.step({"right": true, "jump": true})
	run(g, 6, {"right": true})
	check("she clings to a wall and kicks off it",
		held and g.iris.x < tower.position.x - Sim.HALF - 8.0 and g.iris.y < y_held and g.iris.facing == -1)
	run(g, 40)
	check("and falls when she lets go", g.iris.cling == 0 and g.iris.y > y_held)

	# every height near a roof line: she is either stopped by the wall or lands on the roof
	var roof: Rect2 = Sim.new().solids[0]
	var inside_wall := false
	for n in 40:
		g = Sim.new()
		g.iris.x = roof.position.x - Sim.HALF - 2.0
		g.iris.y = roof.position.y - 1.0 + n * 0.05
		g.iris.on_ground = false
		g.iris.vy = 0.0
		for i in 6:
			g.step({"right": true})
			var p := g.iris
			if p.x > roof.position.x - Sim.HALF + 0.5 and p.y > roof.position.y + 0.02:
				inside_wall = true
	check("no gap between a wall and its roof", not inside_wall)

	g = Sim.new()
	g.lit = 1
	var husk: Sim.Foe = g.foes[0]
	g.iris.x = husk.x - 24.0
	husk.enter("stagger")
	husk.t = -500
	husk.poise = 9999
	for i in 60:
		g.step({"light": i % 5 == 0})
	var after_chain := husk.hp
	for i in 90:
		g.step({"light": i % 5 == 0})
	var by_sword := husk.state == "dead"
	# two cuts flow into the axe, and that is enough
	g = Sim.new()
	g.lit = 1
	g.has_axe = true
	husk = g.foes[0]
	g.iris.x = husk.x - 24.0
	husk.enter("stagger")
	husk.t = -500
	husk.poise = 9999
	for i in 30:
		g.step({"light": i % 5 == 0})
	for i in 70:
		g.step({"heavy": i == 0})
	check("a husk takes two chains of the sword (%d left of %d after one), or two cuts and the axe" % [after_chain, int(Sim.FOES.husk.hp)],
		after_chain > 0 and by_sword and husk.state == "dead")

	# a husk flinches at the first cut, then comes on: mashing the sword gets her hit
	g = Sim.new()
	g.lit = 1
	g.iris.x = g.foes[0].x - 60.0
	for i in 240:
		g.step({"light": i % 4 == 0, "right": g.iris.x < g.foes[0].x - 24.0})
	check("mashing the sword at a husk gets her hit", g.taken >= 1)

	g = Sim.new()
	g.lit = 1
	husk = g.foes[0]
	g.iris.x = husk.x - 24.0
	husk.facing = -1
	husk.enter("windup")
	husk.t = 20
	g.step({"light": true})
	run(g, 5)
	check("once a husk's arm is back, a cut no longer stops the blow",
		husk.state == "windup" and husk.hp == int(Sim.FOES.husk.hp) - 1)

	# the taught answer: hop back as the arm goes up, then step in while it recovers
	g = Sim.new()
	g.lit = 1
	husk = g.foes[0]
	g.iris.x = husk.x - 24.0
	husk.facing = -1
	husk.enter("windup")
	husk.t = 8
	g.step({"dodge": true})
	run(g, 40)
	check("hopping back when its arm goes up makes the blow miss", g.taken == 0 and husk.state == "recover")

	g = about_to_be_hit()
	g.iris.hp = 2
	g.training_parries = -10  # keep training going
	for n in 3:
		blow_in(g.sable, 1)
		g.iris.safe = 0
		g.step({"parry": true})
		g.step()
		run(g, 4)
	check("every third clean parry gives one health back", g.parries == 3 and g.iris.hp == 3)

	# the third clean parry in training is when the color comes
	g = about_to_be_hit()
	for n in 3:
		blow_in(g.sable, 1)
		g.iris.safe = 0
		g.step({"parry": true})
		g.step()
	var quiet := g.training == "quiet"
	var silence := false
	var flash := false
	var shield_up := false
	for i in Sim.FLASH_AFTER + 2:
		g.step()
		silence = silence or saw(g, "silence")
		if saw(g, "redflash"):
			flash = true
			shield_up = g.iris.state == "parry"
	check("after the third parry: the music stops, then the red flash takes Sable",
		quiet and silence and flash and g.sable.state == "gone" and g.axe_x >= 0.0 and not g.has_axe)
	check("she throws up her shield at it, and there is nothing to turn aside", shield_up and g.parries == 3)
	# the quiet comes first, and she weeps; then, near the axe, she kneels to it with nothing pressed
	g.iris.x = g.axe_x - 40.0
	run(g, 90)
	var not_yet := g.iris.state == "sob" and not g.led and not g.has_axe
	run(g, Sim.SOB_FRAMES + Sim.LEAD_FRAMES + Sim.PICKUP_FRAMES)  # she weeps, is walked to it, and then it is the whole beat: kneel, hold, sling, composure
	check("when the quiet has passed she kneels to the axe by herself and takes it",
		not_yet and g.has_axe and g.axe_x < 0.0 and g.locked.x < 0.0)

	# a pit costs one hit and returns her to her lantern, and it has sides
	g = Sim.new()
	g.lit = 3
	g.training = "over"
	g.sable.enter("gone")
	g.iris.x = float(g.pits[0][1]) - 12.0
	var popped := false
	var fell := false
	for i in 60:
		g.step({"right": not fell})
		fell = fell or saw(g, "fell")
		if g.iris.y > g.ground + 1.0 and g.iris.x > float(g.pits[0][1]) - Sim.HALF + 0.1:
			popped = true
	check("a pit costs one hit, sends her back to the lantern, and cannot be walked out of",
		not popped and g.iris.hp == Sim.MAX_HP - 1 and absf(g.iris.x - (float(g.lanterns[3]) + 14.0)) < 40.0)

	# a blow taken just past the pit does not throw her into it, though it lifts her off her feet
	var thrown := false
	for off in range(2, 44, 2):
		g = Sim.new()
		g.lit = 3
		g.training = "over"
		g.sable.enter("gone")
		var past: float = float(g.pits[0][1])
		var h3: Sim.Foe = g.foes[2]
		g.iris.x = past + off
		h3.x = minf(g.iris.x + 26.0, h3.hi)
		h3.facing = -1
		blow_in(h3, 0)
		for i in 60:
			g.step()
			thrown = thrown or saw(g, "fell") or g.iris.y > g.ground + 1.0
	check("a blow taken beside the pit never throws her in", not thrown)

	# the keeper's bell tolls a fixed time before the blow
	g = Sim.new()
	g.skip_to("court")
	g.iris.x = g.keeper.x - 150.0
	var toll_at := -1
	var landed_at := -1
	for i in 600:
		g.step({"right": g.iris.x < g.keeper.x - 60.0})
		if saw(g, "toll") and toll_at < 0:
			toll_at = g.frame
		if saw(g, "hurt") and landed_at < 0:
			landed_at = g.frame
		if landed_at >= 0:
			break
	var gap := int(Sim.FOES.keeper.toll) + int(Sim.FOES.keeper.lands)
	check("the bell tolls %d frames before the blow lands (got %d), and the blow costs two" % [gap, landed_at - toll_at],
		toll_at > 0 and gap == Sim.CUE and landed_at - toll_at == gap and g.iris.hp == Sim.MAX_HP - 2)

	# Sable's blade catches the light the same time before the blow: the yard teaches the court
	g = Sim.new()
	g.training = "on"
	g.iris.x = 1710.0
	g.sable.x = 1750.0
	g.sable.enter("approach")
	g.sable.t = 999
	var glint_at := -1
	var down_at := -1
	for i in 200:
		g.step()
		if saw(g, "glint") and glint_at < 0:
			glint_at = g.frame
		if saw(g, "hurt") and down_at < 0:
			down_at = g.frame
	check("Sable's blade glints the same %d frames before it lands (got %d)" % [gap, down_at - glint_at],
		glint_at > 0 and down_at - glint_at == gap)

	# worn down, the bell comes down twice: together they cost three, and she can act between them
	g = Sim.new()
	g.skip_to("court")
	g.court_on = true
	g.keeper.hp = int(Sim.FOES.keeper.hp) / 2
	g.keeper.facing = -1
	g.keeper.enter("approach")
	g.keeper.t = 999
	g.iris.x = g.keeper.x - 30.0
	var blows_at := []
	var free_between := false
	for i in 220:
		g.step()
		if saw(g, "hurt"):
			blows_at.append(g.frame)
		if blows_at.size() == 1 and g.iris.state == "free" and g.iris.safe == 0:
			free_between = true
		if blows_at.size() == 2:
			break
	check("the keeper's two blows cost three together, and she is free before the second (%s)" % str(blows_at),
		blows_at.size() == 2 and g.iris.hp == Sim.MAX_HP - 3 and free_between)

	# the sword only bites the keeper while it reels from a parry
	g = Sim.new()
	g.skip_to("court")
	g.court_on = true
	g.keeper.enter("approach")
	g.iris.x = g.keeper.x - 28.0
	g.keeper.facing = -1
	for i in 40:
		g.step({"light": i % 5 == 0})
	var untouched := g.keeper.hp == int(Sim.FOES.keeper.hp)
	g.keeper.enter("stagger")
	g.iris.safe = 0
	g.iris.enter("free")
	for i in 50:
		g.step({"light": i % 5 == 0})
	check("the sword glances off the bell keeper unless a parry has it reeling",
		untouched and g.keeper.hp < int(Sim.FOES.keeper.hp))

	# death: back to the lantern, whole, the keeper whole too, and the count toward her next mend kept
	g.iris.hp = 1
	g.heal_count = 2
	g.iris.safe = 0
	g.iris.enter("free")
	blow_in(g.keeper, 0)
	g.keeper.facing = -1
	g.iris.x = g.keeper.x - 30.0
	g.step()
	var died := g.iris.state == "dead"
	run(g, Sim.DEAD_FRAMES + 2)
	check("falling in the court: back at the lantern with nothing lost, the keeper whole again",
		died and g.iris.hp == Sim.MAX_HP and g.keeper.hp == int(Sim.FOES.keeper.hp) and g.has_axe
		and absf(g.iris.x - (float(g.lanterns[4]) + 14.0)) < 1.0 and g.locked.x < 0.0)
	check("death loses nothing: two parries counted toward a mend are still counted after it", g.heal_count == 2)


func red_tests() -> void:
	# a war beast: parry the horns, leap it, or be run down
	var pair := facing("beast", 150.0)
	var g: Sim = pair[0]
	var beast: Sim.Foe = pair[1]
	beast.facing = -1
	beast.enter("charge")
	var met := false
	for i in 60:
		var ahead := (g.iris.x - beast.x) * beast.facing
		g.step({"parry": ahead < float(beast.spec.front) + 8.0 + 5.0 * float(beast.spec.charge_speed) and not met})
		met = met or ahead < float(beast.spec.front) + 8.0 + 5.0 * float(beast.spec.charge_speed)
	check("a parry turns a charging beast aside", g.parries == 1 and g.taken == 0 and beast.state == "stagger")

	pair = facing("beast", 150.0)
	g = pair[0]
	beast = pair[1]
	beast.facing = -1
	beast.enter("charge")
	run(g, 60)
	check("standing in its way gets her run down", g.taken == 1 and g.iris.hp == Sim.MAX_HP - 1)

	pair = facing("beast", 150.0)
	g = pair[0]
	beast = pair[1]
	beast.facing = -1
	beast.enter("charge")
	for i in 70:
		var ahead := (g.iris.x - beast.x) * beast.facing
		g.step({"jump": ahead < 96.0 and g.iris.on_ground or (ahead < 70.0 and g.iris.vy > -1.0 and g.iris.jumps > 0)})
	check("two jumps clear it", g.taken == 0)

	pair = facing("beast", 300.0)
	g = pair[0]
	beast = pair[1]
	beast.facing = 1  # away from her, toward the cart
	beast.enter("charge")
	var crashed := false
	for i in 80:
		g.step()
		crashed = crashed or saw(g, "crash")
	check("a charge that finds a wall ends badly for the beast", crashed and beast.state == "stagger")

	# a bolt thrower: the bolt can be turned back
	pair = facing("thrower", 120.0)
	g = pair[0]
	var thrower: Sim.Foe = pair[1]
	thrower.enter("wind")
	thrower.t = int(thrower.spec.wind) - 1
	var hp0 := thrower.hp
	for i in 80:
		var near := false
		for b: Sim.Bolt in g.bolts:
			near = near or (not b.turned and absf(b.x - g.iris.x) < 30.0)
		g.step({"parry": near and g.iris.state == "free"})
	check("a parried bolt flies back into the engine", g.parries == 1 and g.taken == 0 and thrower.hp == hp0 - int(thrower.spec.reflect_damage))

	pair = facing("thrower", 120.0)
	g = pair[0]
	thrower = pair[1]
	thrower.enter("wind")
	thrower.t = int(thrower.spec.wind) - 1
	var struck_by := ""
	for i in 60:
		g.step()
		if saw(g, "hurt"):
			struck_by = str(event(g, "hurt").get("by", ""))
	check("a bolt she does not answer costs a hit, and the blow says it was a bolt",
		g.taken == 1 and g.iris.hp == Sim.MAX_HP - 1 and struck_by == "bolt")

	# the banner bearer: the pole can be turned aside, the cloth cannot
	pair = facing("bearer", 80.0)
	g = pair[0]
	var bearer: Sim.Foe = pair[1]
	g.front_on = true
	bearer.facing = -1
	bearer.enter("thrust_windup")
	bearer.t = int(bearer.spec.thrust_windup) - 2
	g.step({"parry": true})
	run(g, 4)
	check("the bearer's pole can be parried", g.parries == 1 and bearer.state == "stagger")

	pair = facing("bearer", 80.0)
	g = pair[0]
	bearer = pair[1]
	g.front_on = true
	bearer.facing = -1
	bearer.enter("sweep_windup")
	bearer.t = int(bearer.spec.sweep_windup) - 2
	for i in 20:
		g.step({"parry": i % 9 == 0})
	check("the cloth cannot: a shield raised against it does nothing", g.parries == 0 and g.taken == 1)

	pair = facing("bearer", 80.0)
	g = pair[0]
	bearer = pair[1]
	g.front_on = true
	bearer.facing = -1
	bearer.enter("sweep_windup")
	bearer.t = int(bearer.spec.sweep_windup) - 4
	g.step({"jump": true})
	run(g, 30)
	check("but it can be leapt", g.taken == 0)

	# the red: she kneels to the fallen banner and it comes to her
	g = Sim.new("red")
	g.skip_to("front")
	g.bearer.enter("dead")
	g.bearer.t = 100
	check("no red stance before she has taken it", (func() -> bool:
		g.step({"red": true})
		return g.iris.stance == "" and saw(g, "locked")).call())
	g.iris.x = g.bearer.x - 40.0
	g.iris.y = g.stand_y(g.iris.x)
	for i in 400:
		g.step({"right": g.iris.x < g.bearer.x})
	check("she kneels at the banner and takes the red: the first stripe, the red stance",
		g.has_red and g.stripes == 1 and g.iris.stance == "red" and g.iris.state == "free")

	# the slash: the third cut in red opens what is sealed; nothing else does
	var gate := g.seals[1] as Dictionary
	var solid_n := g.solids.size()
	g.iris.x = float(gate.x) - 20.0
	g.iris.y = g.stand_y(g.iris.x)
	g.iris.facing = 1
	g.iris.stance = ""
	for i in 70:
		g.step({"light": i % 6 == 0})
	var shut_in_gray: bool = not gate.open
	run(g, 50)
	g.iris.stance = "red"
	g.step({"light": true})
	run(g, 30)
	var shut_on_first_cut: bool = not gate.open
	for i in 70:
		g.step({"light": i % 6 == 0})
	check("the third cut in red opens a sealed way; a gray chain and a first red cut do not",
		shut_in_gray and shut_on_first_cut and gate.open and g.solids.size() == solid_n - 1)

	# red answers red: the attacker is left bleeding. White only deflects.
	for stance: String in ["red", ""]:
		pair = facing("beast", 150.0)
		g = pair[0]
		beast = pair[1]
		g.has_red = true
		g.iris.stance = stance
		beast.facing = -1
		beast.color = "red"
		beast.enter("charge")
		var met2 := false
		for i in 60:
			var ahead := (g.iris.x - beast.x) * beast.facing
			var now: bool = ahead < float(beast.spec.front) + 8.0 + 5.0 * float(beast.spec.charge_speed)
			g.step({"parry": now and not met2})
			met2 = met2 or now
		var hp1 := beast.hp
		run(g, Sim.BLEED_EVERY * 3)
		if stance == "red":
			check("a red parry leaves the attacker bleeding", g.parries == 1 and beast.hp <= hp1 - 2)
		else:
			check("a white parry only deflects", g.parries == 1 and beast.hp == hp1 and beast.bleed == 0)

	# blue: locked until granted; a blue parry freezes the attacker in place, then it thaws
	pair = facing("beast", 150.0)
	g = pair[0]
	g.step({"blue": true})
	check("blue stays locked until it is granted", g.iris.stance == "" and saw(g, "locked"))
	for stance: String in ["blue", ""]:
		pair = facing("beast", 150.0)
		g = pair[0]
		beast = pair[1]
		g.has_blue = true
		g.step({"blue": stance == "blue"})
		check("the blue key puts blue on", g.iris.stance == stance)
		beast.facing = -1
		beast.enter("charge")
		var met3 := false
		for i in 60:
			var ahead2 := (g.iris.x - beast.x) * beast.facing
			var now2: bool = ahead2 < float(beast.spec.front) + 8.0 + 5.0 * float(beast.spec.charge_speed)
			g.step({"parry": now2 and not met3})
			met3 = met3 or now2
		if stance == "blue":
			check("a blue parry freezes the attacker", g.parries == 1 and beast.frozen > 0)
			var hpf := beast.hp
			g.step({"light": true})
			run(g, 20)
			check("the riposte lands on the frozen attacker and its ice holds", beast.hp < hpf and beast.frozen > 0)
			var x0 := beast.x
			var state0 := beast.state
			run(g, 20)
			check("a frozen attacker neither moves nor changes what it is doing", beast.x == x0 and beast.state == state0)
			var thawed := false
			for i in Sim.FREEZE_TICKS:
				g.step({})
				thawed = thawed or saw(g, "thaw")
			check("it thaws after %d frames" % Sim.FREEZE_TICKS, beast.frozen == 0 and thawed)
		else:
			check("a white parry freezes nothing", g.parries == 1 and beast.frozen == 0)

	# the wrong color: the shield holds, she is thrown back, and nothing mends
	pair = facing("bearer", 80.0)
	g = pair[0]
	bearer = pair[1]
	g.front_on = true
	g.has_red = true
	g.iris.stance = "red"
	g.heal_count = 2
	g.iris.hp = 3
	bearer.color = "blue"  # a color she does not have yet
	bearer.facing = -1
	bearer.enter("thrust_windup")
	bearer.t = int(bearer.spec.thrust_windup) - 2
	g.step({"parry": true})
	run(g, 3)
	check("a parry in the wrong color blocks, throws her back, and does not count toward mending",
		g.parries == 0 and g.taken == 0 and g.iris.hp == 3 and g.heal_count == 2 and g.iris.state == "shove")


# ---------------------------------------------------------------- one gap for every cue

# One of the blows that is announced, about to begin. Returns [game, the foe].
func before_a_blow(which: String) -> Array:
	var g: Sim
	var f: Sim.Foe = null
	match which:
		"sable":
			g = Sim.new()
			g.training = "on"
			g.training_parries = -99  # keep training going
			g.iris.x = 1710.0
			g.sable.x = 1750.0
			f = g.sable
		"husk":
			g = Sim.new()
			g.lit = 1
			f = g.foes[0]
			g.iris.x = f.x - 24.0
			f.awake = true
		"keeper", "keeper2":
			g = Sim.new()
			g.skip_to("court")
			g.court_on = true
			f = g.keeper
			if which == "keeper2":
				f.hp = int(f.spec.hp) / 2  # worn down: the bell comes down twice
			f.facing = -1
			g.iris.x = f.x - 30.0
		"toss":
			var pair := facing("beast", 40.0)
			g = pair[0]
			f = pair[1]
			f.awake = true
		"pole":
			var pair := facing("bearer", 80.0)
			g = pair[0]
			f = pair[1]
			g.front_on = true
	f.enter("approach")
	f.t = 999
	g.iris.facing = 1
	return [g, f]


# Runs one of those set-ups with the shield pressed `press` steps after the cue (-1: never).
#  gap: how many steps after the cue the blow landed (-1: it did not).  parried: it was turned aside.
#  who: the glint named the foe it came from.  by: what the blow said had struck her.
func cued(which: String, press: int) -> Dictionary:
	var pair := before_a_blow(which)
	var g: Sim = pair[0]
	var f: Sim.Foe = pair[1]
	var cue := "toll" if which.begins_with("keeper") else ("couch" if which == "pole" else "glint")
	var nth := 2 if which == "keeper2" else 1  # the second toll, and the blow that follows it
	var out := {"gap": -1, "parried": false, "who": cue != "glint", "by": ""}
	var cue_at := -1
	var cues := 0
	var blows := 0
	for i in 260:
		g.step({"parry": cue_at >= 0 and g.frame + 1 == cue_at + press})
		var e := event(g, cue)
		if not e.is_empty():
			cues += 1
			if cues == nth:
				cue_at = g.frame
				if cue == "glint":
					out.who = e.get("who") == f
		if saw(g, "hurt"):
			blows += 1
			if blows == nth and cue_at >= 0:
				out.gap = g.frame - cue_at
				out.by = str(event(g, "hurt").get("by", ""))
				break
		if cue_at >= 0 and saw(g, "parry"):
			out.parried = true
			break
	return out


# The banner bearer about to sweep the cloth, with her `gap` px in front of it.
func before_the_cloth(state: String, gap: float) -> Sim:
	var pair := facing("bearer", gap)
	var g: Sim = pair[0]
	var b: Sim.Foe = pair[1]
	g.front_on = true
	b.facing = -1
	b.planted = state == "again"
	b.enter(state)
	return g


func cue_tests() -> void:
	var names := {"sable": "Sable's axe", "husk": "a husk's claw", "keeper": "the keeper's bell", "keeper2": "the bell's second toll",
		"toss": "a beast's toss", "pole": "the bearer's pole"}
	var kinds := {"sable": "sable", "husk": "husk", "keeper": "keeper", "keeper2": "keeper", "toss": "beast", "pole": "bearer"}
	for which: String in names:
		var plain := cued(which, -1)
		var good := []
		for n in range(1, 36):
			if cued(which, n).parried:
				good.append(n)
		check("%s lands %d frames after its cue (got %d); the shield turns it pressed 10 to 23 frames after the cue (got %s to %s, %d presses)" %
			[names[which], Sim.CUE, plain.gap, str(good.front()), str(good.back()), good.size()],
			plain.gap == Sim.CUE and good == range(10, 24) and plain.who and plain.by == kinds[which])

	# the cloth cannot be parried: its warning comes the same gap before the cloth can first touch her
	var warned := true
	for state: String in ["sweep_windup", "again"]:
		var g := before_the_cloth(state, 10.0)  # 10 px in front of it is where the cloth starts
		var lash := {}
		var lash_at := -1
		var touch_at := -1
		for i in 80:
			g.step()
			if saw(g, "lash"):
				lash = event(g, "lash")
				lash_at = g.frame
			if saw(g, "hurt") and touch_at < 0:
				touch_at = g.frame
		var b := g.bearer
		warned = warned and lash_at > 0 and touch_at - lash_at == Sim.CUE and lash.get("pos") == Vector2(b.x, b.y) \
			and lash.get("facing") == b.facing and lash.get("reach") == float(b.spec.sweep_reach)
	check("the cloth's warning comes %d frames before the cloth can first touch her, after either wind-up" % Sim.CUE, warned)

	var cleared := 0
	var tried := 0
	for gap: float in [30.0, 60.0, 100.0]:
		for n in range(5, 21):
			var g := before_the_cloth("sweep_windup", gap)
			var lash_at := -1
			for i in 90:
				g.step({"jump": lash_at >= 0 and g.frame + 1 == lash_at + n})
				if saw(g, "lash"):
					lash_at = g.frame
			tried += 1
			cleared += 1 if g.taken == 0 else 0
	check("one jump made 5 to 20 frames after the warning clears the cloth from 30, 60 and 100 px (%d of %d)" % [cleared, tried],
		cleared == tried)


# ---------------------------------------------------------------- each must need what it teaches

# The banner bearer from the front's lantern, by someone who never raises the shield and never
# jumps. key: "light" or "heavy", pressed every 6 frames once she is close.
#  how "plain": walk up and press.  "behind": go round to its back 15 frames into each wind-up.
#  "through": stand on it, and step through to its back in the last 6 frames of each wind-up.
func without_its_lesson(key: String, how: String) -> Dictionary:
	var g := Sim.new("red")
	g.skip_to("front")
	var b := g.bearer
	var died := false
	while g.frame < 3600 and b.state != "dead" and not died:
		var p := g.iris
		var input := {}
		var toward := 1 if b.x >= p.x else -1
		var winding := b.state == "thrust_windup" or b.state == "sweep_windup" or b.state == "again"
		var open := b.state == "thrust_recover" or b.state == "sweep_recover" or b.state == "stagger" or b.state == "plant"
		var to_its_back := how == "behind" and winding and b.t >= 15
		if how == "through":
			to_its_back = (winding and b.t >= int(b.spec[b.state]) - 6) or b.state == "thrust" or b.state == "sweep"
		if to_its_back:
			if (p.x - b.x) * b.facing > -16.0:
				input["right" if b.facing < 0 else "left"] = true
		elif how == "through" and not open:
			var stand := b.x + b.facing * 3.0
			if absf(stand - p.x) > 2.4:
				input["right" if stand > p.x else "left"] = true
		elif absf(b.x - p.x) > 28.0:
			input["right" if toward > 0 else "left"] = true
		else:
			if p.state == "free" and p.facing != toward:
				input["right" if toward > 0 else "left"] = true
			input[key] = g.frame % 6 == 0
		g.step(input)
		died = died or saw(g, "death")
	return {"won": b.state == "dead" and not died, "left": b.hp, "taken": g.taken}


func bearer_tests() -> void:
	# her blade against it in each of its states (held there, and with nothing of its own reaching her)
	var wrong := []
	for state: String in ["approach", "thrust_windup", "sweep_windup", "again", "thrust", "sweep",
			"stagger", "plant", "thrust_recover", "sweep_recover"]:
		var open := state == "stagger" or state == "plant" or state == "thrust_recover" or state == "sweep_recover"
		for key: String in ["light", "heavy"]:
			var pair := facing("bearer", 30.0)
			var g: Sim = pair[0]
			var b: Sim.Foe = pair[1]
			g.front_on = true
			g.iris.safe = 9999
			g.iris.free = 60  # the axe comes out without its reach-back (K in the riposte window: the crush)
			b.facing = -1
			b.enter(state)
			b.t = -300
			g.step({key: true})
			var bit := false
			var glanced := false
			for i in 45:
				g.step()
				bit = bit or saw(g, "hit")
				glanced = glanced or saw(g, "glance")
			if bit != open or glanced == open:
				wrong.append("%s %s" % [key, state])
	check("sword and axe glance off the bearer unless it reels, plants the pole, or draws back from a blow (wrong: %s)" % str(wrong),
		wrong.is_empty())

	var pair := facing("bearer", 60.0)
	var g: Sim = pair[0]
	var b: Sim.Foe = pair[1]
	g.front_on = true
	g.iris.safe = 9999
	b.facing = -1
	b.enter("thrust_windup")
	b.t = 10
	g.iris.x = b.x + 60.0  # she is behind it, early in the wind-up
	g.step()
	var turned := b.facing == 1
	b.t = int(b.spec.thrust_windup) - 6
	g.iris.x = b.x - 60.0  # and behind it again with 6 frames to go
	g.step()
	var too_late := b.facing == 1
	g.iris.x = b.x - 12.0  # but right on top of it there is no stepping through even then
	g.step()
	check("the bearer keeps its front to her through a wind-up until the last 6 frames, and to the end if she stands on it",
		turned and too_late and b.facing == -1)

	var beaten := []
	for how: String in ["plain", "behind", "through"]:
		for key: String in ["light", "heavy"]:
			var r := without_its_lesson(key, how)
			if r.won:
				beaten.append("%s %s (%d blows taken)" % [key, how, r.taken])
	check("the bearer does not fall to J or K alone, nor to stepping behind or through it as it winds up (it fell to: %s)" % str(beaten),
		beaten.is_empty())


# The bell keeper from the court's lantern with the shield never raised: back off when the bell
# goes up, walk in when it has missed, and swing the axe.
func keeper_by_stepping_back(frames: int) -> Dictionary:
	var g := Sim.new()
	g.skip_to("court")
	var k := g.keeper
	var glances := 0
	var hits := 0
	while g.frame < frames and k.state != "dead":
		var p := g.iris
		var input := {}
		var d := absf(k.x - p.x)
		var toward := 1 if k.x >= p.x else -1
		var bell_up := ((k.state == "windup" or k.state == "again") and k.t >= 18) or k.state == "strike"
		var between := k.state == "recover" or k.state == "idle" or (k.state == "approach" and k.t < 4)
		if bell_up:
			if d < 80.0:
				input["left" if toward > 0 else "right"] = true
		elif between and d > 44.0:
			input["right" if toward > 0 else "left"] = true
		elif between:
			if p.state == "free" and p.facing != toward:
				input["right" if toward > 0 else "left"] = true
			else:
				input["heavy"] = p.state == "free"
		g.step(input)
		glances += 1 if saw(g, "glance") else 0
		hits += 1 if saw(g, "hit") else 0
	return {"hp": k.hp, "glances": glances, "hits": hits, "taken": g.taken}


# ... and by its lesson: the shield 14 frames after each toll, then a step in, two cuts and the axe.
func keeper_by_parry() -> Dictionary:
	var g := Sim.new()
	g.skip_to("court")
	var k := g.keeper
	var toll_at := -999
	var parry_at := -999
	while g.frame < 3000 and k.state != "dead":
		var p := g.iris
		var input := {}
		var d := absf(k.x - p.x)
		var toward := 1 if k.x >= p.x else -1
		if k.state == "stagger":
			var since := g.frame + 1 - parry_at
			if d > 30.0:
				input["right" if toward > 0 else "left"] = true
			input["light"] = since == 1 or since == 7
			input["heavy"] = since == 13
		else:
			if d > 40.0:
				input["right" if toward > 0 else "left"] = true
			elif p.state == "free" and p.facing != toward:
				input["right" if toward > 0 else "left"] = true
			input["parry"] = g.frame + 1 == toll_at + 14
		g.step(input)
		if saw(g, "toll"):
			toll_at = g.frame
		if saw(g, "parry"):
			parry_at = g.frame
	return {"dead": k.state == "dead", "parries": g.parries, "taken": g.taken}


func keeper_and_husk_tests() -> void:
	# the axe between its swings is turned aside as the sword is, and does not make it flinch
	var g := Sim.new()
	g.skip_to("court")
	g.court_on = true
	var k := g.keeper
	k.facing = -1
	k.enter("approach")
	k.t = -300
	g.iris.x = k.x - 40.0
	g.iris.free = 60
	g.step({"heavy": true})
	var glanced := false
	for i in 45:
		g.step()
		glanced = glanced or saw(g, "glance")
	var turned_aside := glanced and k.hp == int(k.spec.hp) and k.state == "approach"
	k.enter("stagger")
	g.iris.enter("free")
	g.iris.free = 0  # the plain linked axe, not the crush (K in the riposte window is the crush now)
	g.iris.link = Sim.LINK_WINDOW
	g.iris.x = k.x - 40.0
	g.step({"heavy": true})
	var plain_axe := g.iris.state == "heavy" and g.iris.swap == 0
	run(g, 45)
	check("the bell turns the axe aside too; it bites only while the keeper reels, and then to the full",
		turned_aside and plain_axe and k.hp == int(k.spec.hp) - int(Sim.HEAVY.damage))

	var back := keeper_by_stepping_back(3000)
	check("stepping back from the bell and walking in with the axe never scratches the keeper (%d swings turned aside, %d bit)" % [back.glances, back.hits],
		back.hp == int(Sim.FOES.keeper.hp) and back.hits == 0 and back.glances >= 4)
	var taught := keeper_by_parry()
	check("clean parries, each answered with two cuts and the axe, still bring the keeper down (%d parries)" % taught.parries,
		taught.dead and taught.taken == 0)

	# a live husk at its normal poise: parry its blow, then J J K ends it before it can answer
	g = Sim.new()
	g.lit = 1
	g.has_axe = true
	var husk: Sim.Foe = g.foes[0]
	g.iris.x = husk.x - 24.0
	husk.awake = true
	husk.enter("approach")
	husk.t = 999
	var parry_at := -1
	for i in 220:
		var input := {}
		if parry_at < 0:
			input["parry"] = husk.state == "windup" and husk.t == int(husk.spec.windup) - 4
		else:
			var since := g.frame + 1 - parry_at
			input["light"] = since == 1 or since == 7
			input["heavy"] = since == 13
		g.step(input)
		if saw(g, "parry"):
			parry_at = g.frame
		if husk.state == "dead":
			break
	check("a parried husk falls to J J K before it can answer", parry_at > 0 and husk.state == "dead" and g.taken == 0)

	var held := true
	for state: String in ["stagger", "recover"]:
		g = Sim.new()
		g.lit = 1
		husk = g.foes[0]
		g.iris.x = husk.x - 24.0
		husk.enter(state)
		g.step({"light": true})
		run(g, 6)
		held = held and husk.state == state and husk.hp == int(husk.spec.hp) - 1
	check("a cut does not pull a husk out of its reeling or its recovery", held)

	# the first cut catches a husk still walking up: it flinches, and J J K lands before its answer,
	# from every distance at which both cuts reach it and at a quick or an easy rhythm
	var clean := 0
	var tries := 0
	for every: int in [6, 9]:
		for dist in range(29, 38):
			g = Sim.new()
			g.lit = 1
			g.has_axe = true
			husk = g.foes[0]
			g.iris.x = husk.x - float(dist)
			husk.awake = true
			husk.enter("approach")
			husk.t = 999  # it has been walking a while: it will swing as soon as it can
			var flinched := false
			for i in 90:
				g.step({"light": i == 0 or i == every, "heavy": i == every * 2})
				flinched = flinched or husk.state == "hit"
			tries += 1
			clean += 1 if flinched and husk.state == "dead" and g.taken == 0 else 0
	check("from a first cut on a husk walking up, J J K lands before its answer (%d of %d)" % [clean, tries], clean == tries)


# ---------------------------------------------------------------- the battlefield

# The Red Kingdom's field, held against waves: flat ground, lanterns far apart, never more than three
# of a wave on their feet at once, and the bearer's line shut until the last wave is down.
func field_tests() -> void:
	var g := Sim.new("red")
	var lv := Sim.level("red")
	var f0 := float(lv.field[0])
	var f1 := float(lv.field[1])
	# 1. flat: one floor from end to end, and past it to the way out; no pit
	var bumps := []
	var x := f0 + 4.0
	while x < float(lv.exit):
		# (the field's far palisade and the bearer's gate stand on it, shut)
		var at_wall := absf(x - f1 - 10.0) < 24.0 or absf(x - float(lv.seals[1].x)) < 24.0
		if not at_wall and absf(g.stand_y(x) - g.stand_y(f0 + 4.0)) >= 0.5:
			bumps.append(x)
		x += 20.0
	var pits_on_field := 0
	for p: Array in g.pits:
		if float(p[0]) >= f0:
			pits_on_field += 1
	check("the battlefield is %.0f px of flat ground, flat on to the way out, with no pit (%d; raised at %s)" % [f1 - f0, pits_on_field, str(bumps.slice(0, 6))],
		bumps.is_empty() and f1 - f0 >= 5000.0 and pits_on_field == 0)
	# 2. lanterns far apart: about every 1,500 px across the field
	var on_field := []
	for lx: float in g.lanterns:
		if lx > f0 - 100.0 and lx <= f1 + 60.0:
			on_field.append(lx)
	var spaced := on_field.size() >= 4
	for i in range(1, on_field.size()):
		var gap := float(on_field[i]) - float(on_field[i - 1])
		spaced = spaced and gap >= 1000.0 and gap <= 1600.0
	check("lanterns stand about 1,500 px apart across the field (%s)" % str(on_field), spaced)
	# 3. the waves: nine of them, the Gate Warden and the Standard Guard among them, about 46 foes in all
	var count := {}
	var total := 0
	for wave: Array in lv.waves:
		for d: Dictionary in wave:
			var k: String = d.get("spec", d.kind)
			count[k] = count.get(k, 0) + 1
			total += 1
	check("%d waves of %d foes (%s), and %d on the road and the run out" % [lv.waves.size(), total, str(count), lv.foes.size()],
		lv.waves.size() >= 8 and total + lv.foes.size() >= 44 and count.get("warden", 0) == 1 and count.get("lieutenant", 0) == 2
		and count.get("hound", 0) >= 4 and count.get("repeater", 0) >= 2 and count.get("hookman", 0) >= 2)
	# 4. in the field she is held; the waves come, never more than three on their feet; the far
	# palisade stays shut until the last is down, and then opens
	g = Sim.new("red")
	g.lit = 6
	g.iris.x = f0 + 600.0
	g.iris.y = g.stand_y(g.iris.x)
	g.iris.hp = 9999
	var most := 0
	var held := false
	var shut_while := true
	var seen_waves := 0
	var age := {}
	for i in 60 * 400:
		# she stands and kills whatever has been in the field a second (a stand-in for the fight), so every wave ends
		for f: Sim.Foe in g.wave_live:
			age[f] = int(age.get(f, 0)) + 1
			if int(age[f]) > 60 and f.state != "dead" and f.state != "gone":
				g._kill(f)
		g.step()
		g.iris.hp = 9999
		most = maxi(most, g.wave_live.size())
		held = held or g.locked.x > 0.0
		if saw(g, "wave"):
			seen_waves += 1
		if not g.waves_done:
			shut_while = shut_while and not g.blocks[g.field_gate].open
		else:
			break
	check("the field holds her (%s) through all %d waves (saw %d), never more than %d of a wave at once (most %d), its far end shut until the last is down (%s), then open (%s)" %
		[held, lv.waves.size(), seen_waves, int(lv.cap), most, shut_while, g.blocks[g.field_gate].open],
		held and seen_waves == lv.waves.size() and most <= int(lv.cap) and shut_while and g.waves_done and g.blocks[g.field_gate].open and g.locked.x < 0.0)
	# 5. fallen in a wave, she is back at her lantern and that wave comes again from its start
	g = Sim.new("red")
	g.lit = 5
	g.iris.x = f0 + 600.0
	g.iris.y = g.stand_y(g.iris.x)
	run(g, 200)
	var wave_at := g.wave_i
	g.iris.hp = 0
	g.iris.enter("dead")
	run(g, Sim.DEAD_FRAMES + 2)
	check("fallen in wave %d, she is back at her lantern, out of the field, and the wave waits for her whole (%d to come, %d standing)" %
		[wave_at + 1, g.wave_queue.size(), g.wave_live.size()],
		g.iris.x < f0 and not g.field_on and g.wave_i == wave_at and g.wave_queue.size() == (lv.waves[wave_at] as Array).size() and g.wave_live.is_empty())
	# 6. the boss's line is on the road's height past the field, and everything of the fight is inside the stage
	var arena: Array = lv.arena
	check("the bearer's line lies past the field's far end, on the same ground",
		float(arena[0]) > f1 and absf(g.stand_y(float(arena[0]) + 100.0) - g.stand_y(f0 + 10.0)) < 0.5 and float(lv.top) < g.stand_y(float(arena[0])) - 150.0)


# ---------------------------------------------------------------- war beasts

func beasts_of(g: Sim) -> Array:
	var out := []
	for f: Sim.Foe in g.foes:
		if f.kind == "beast":
			out.append(f)
	return out


# Someone who holds right, but stops `wait` frames when beast `k` (0 to 3) wakes. Was it what struck her?
func stopped_then_walked(k: int, wait: int) -> bool:
	var g := Sim.new("red")
	g.skip_to("after" if k >= pre_beasts() else "")
	var bot := Bot.new()
	var beasts := beasts_of(g)
	var b: Sim.Foe = beasts[k]
	var woke := -1
	while g.frame < 30000 and g.iris.x < b.hi + 80.0 and not g.done:
		if woke < 0 and b.state != "idle":
			woke = g.frame
		var input := {}
		if woke < 0 or g.frame >= woke + wait:
			bot._go(g, 1, input)
		g.step(input)
		if saw(g, "hurt") and event(g, "hurt").get("by", "") == "beast":
			var nearest: Sim.Foe = b
			for o: Sim.Foe in beasts:
				if absf(o.x - g.iris.x) < absf(nearest.x - g.iris.x):
					nearest = o
			if nearest == b:
				return true
	return false


# Someone who only holds right, jumping what is in the way. Returns which beasts caught her (1 to 4).
func walked_past(beat: String, until_x: float) -> Array:
	var g := Sim.new("red")
	g.skip_to(beat)
	var bot := Bot.new()
	var beasts := beasts_of(g)
	var caught := []
	while g.frame < 30000 and g.iris.x < until_x and not g.done:
		var input := {}
		bot._go(g, 1, input)
		g.step(input)
		if saw(g, "hurt") and event(g, "hurt").get("by", "") == "beast":
			var nearest := 0
			for i in beasts.size():
				if absf(beasts[i].x - g.iris.x) < absf(beasts[nearest].x - g.iris.x):
					nearest = i
			if not caught.has(nearest + 1):
				caught.append(nearest + 1)
	return caught


# How many war beasts stand before the boss's arena: the rest (one) wakes with the red, past the gate.
func pre_beasts() -> int:
	var g := Sim.new("red")
	var n := 0
	for b: Sim.Foe in beasts_of(g):
		if b.wakes == "":
			n += 1
	return n


func beast_tests() -> void:
	var n := pre_beasts()
	var lv := Sim.level("red")
	var first_n := walked_past("", float(lv.field[0]))
	var the_last := walked_past("after", float(lv.exit) - 20.0)
	var all: int = beasts_of(Sim.new("red")).size()
	check("someone who only walks right is caught by every beast on the road (caught by %s of %d) and, past the gate, by the run out's hound or the last (%s)" % [str(first_n), n, str(the_last)],
		first_n == range(1, n + 1) and (the_last.has(all) or the_last.has(all - 1)))

	# someone who stops when a beast wakes and then walks on: however long she waits, it catches her
	var missed_by := []
	for k: int in beasts_of(Sim.new("red")).size():
		for wait in range(0, 81, 8):
			if not stopped_then_walked(k, wait):
				missed_by.append("%d after %d" % [k + 1, wait])
	check("someone who stops when a beast wakes, for 0 to 80 frames, and then walks on is still caught by it (missed: %s)" % str(missed_by),
		missed_by.is_empty())

	# slipping past it in the last frames of its rake: it wheels round and rakes again
	var pair := facing("beast", 60.0)
	var w: Sim = pair[0]
	var bst: Sim.Foe = pair[1]
	bst.awake = true
	bst.enter("tell")
	bst.facing = -1
	bst.t = int(bst.spec.tell) - 1
	w.iris.x = bst.x + 12.0  # behind it
	w.step()
	var wheeled := bst.state == "tell" and bst.facing == 1 and bst.t < int(bst.spec.tell) - 6 and saw(w, "rake")
	# 8 frames before it goes it is still turning to her
	bst.facing = -1
	bst.t = int(bst.spec.tell) - 8
	w.step()
	wheeled = wheeled and bst.facing == 1
	# standing under its head when the rake ends: no charge can catch her there, so it tosses
	pair = facing("beast", 60.0)
	w = pair[0]
	bst = pair[1]
	bst.awake = true
	bst.enter("tell")
	bst.facing = -1
	bst.t = int(bst.spec.tell) - 1
	w.iris.x = bst.x - 3.0
	w.step()
	var glint := event(w, "glint")
	check("a beast's head follows her through its rake until its last 6 frames; one she slips past then wheels and rakes again; one she stands under tosses, with its glint",
		wheeled and bst.state == "toss_tell" and not glint.is_empty() and glint.who == bst)
	# and through its toss's tell its head follows her
	pair = facing("beast", 40.0)
	w = pair[0]
	bst = pair[1]
	bst.awake = true
	bst.facing = -1
	bst.enter("toss_tell")
	w.iris.x = bst.x + 30.0
	run(w, 3)
	var turned := bst.facing == 1
	bst.facing = -1
	bst.t = int(bst.spec.toss_tell) - 5
	w.step()
	check("a beast's head follows her through the toss's tell until its last 6 frames", turned and bst.facing == -1)

	# on the bank above the second beast's trench, swinging the axe down at it
	var g := Sim.new("red")
	for h: Dictionary in g.herd:
		h.shown = true
	var beast: Sim.Foe = beasts_of(g)[1]
	beast.awake = true
	var stand := 1390.0
	g.iris.x = stand
	g.iris.y = g.stand_y(stand)
	var crashes := 0
	var hits := 0
	var nearest := 1e9
	for i in 900:
		var p := g.iris
		var toward := 1 if beast.x >= p.x else -1
		var input := {}
		if p.state == "free" and absf(p.x - stand) > 3.0:
			input["right" if stand > p.x else "left"] = true
		elif p.state == "free" and p.facing != toward:
			input["right" if toward > 0 else "left"] = true
		else:
			input["heavy"] = p.state == "free"
		g.step(input)
		crashes += 1 if saw(g, "crash") else 0
		hits += 1 if saw(g, "hit") else 0
		if i > 150:
			nearest = minf(nearest, absf(beast.x - p.x))
	check("a beast she stands above does not charge the wall under her, and keeps out of her reach (%d crashes, %d hits, never nearer than %.0f px)" % [crashes, hits, nearest],
		crashes == 0 and hits == 0 and beast.hp == int(beast.spec.hp) and nearest >= 110.0 and g.taken == 0)
	g.iris.enter("free")
	g.iris.x = 1440.0
	g.iris.y = g.ground  # down into its trench
	var came := false
	for i in 300:
		g.step()
		came = came or beast.state == "tell" or beast.state == "toss_tell"
	check("and it comes for her again when she comes down", came)

	# baiting it from the ground still works: stand in its trench, and get out of the way as it goes
	g = Sim.new("red")
	for h: Dictionary in g.herd:
		h.shown = true
	beast = beasts_of(g)[1]
	g.iris.x = 1432.0
	g.iris.y = g.ground
	var crashed := false
	for i in 300:
		var p := g.iris
		var input := {}
		if beast.state == "charge" or (beast.state == "tell" and beast.t >= int(beast.spec.tell) - 2):
			input["left"] = true
			input["jump"] = (p.on_ground and beast.state == "tell") or (not p.on_ground and p.vy > -0.5 and p.jumps > 0)
		g.step(input)
		crashed = crashed or saw(g, "crash")
	check("a charge baited from the ground still ends in the wall", crashed and g.taken == 0)


# ---------------------------------------------------------------- the ground: lips, lanterns, sealed ways

# Three cuts in red from a standing start: does the sealed way open? which: 0 the kennel, 1 the gate.
func slash_opens(x: float, y: float, face: int, which: int) -> bool:
	var g := Sim.new("red")
	g.skip_to("after")
	g.iris.x = x
	g.iris.y = y
	g.iris.facing = face
	for i in 80:
		g.step({"light": i % 6 == 0})
	return g.seals[which].open


func ground_tests() -> void:
	# a bolt taken beside the Red Kingdom's pit does not throw her in, though it lifts her off her feet
	var thrown := false
	for off in range(2, 18, 2):
		var g := Sim.new("red")
		g.skip_to("siege")
		g.lit = 4
		g.iris.x = float(g.pits[0][1]) + off
		g.iris.y = g.ground
		var bolt := Sim.Bolt.new()
		bolt.x = g.iris.x + 30.0
		bolt.y = g.ground - 26.0
		bolt.vx = -5.2
		bolt.from_x = bolt.x
		g.bolts.append(bolt)
		for i in 80:
			g.step()
			thrown = thrown or saw(g, "fell") or g.iris.y > g.ground + 1.0
		thrown = thrown or g.taken != 1
	check("a bolt taken beside the pit never throws her in", not thrown)

	# but a blow taken in the air over a pit still drops her
	var g := Sim.new()
	g.skip_to("ruins")
	g.iris.x = 2510.0
	g.iris.y = g.ground - 14.0
	g.iris.on_ground = false
	g.iris.jumps = 0
	g._hurt(1, -2.6, Vector2(2510.0, g.ground - 36.0), "husk")
	var fell := false
	for i in 120:
		g.step()
		fell = fell or saw(g, "fell")
	check("a blow taken in mid-air over a pit still drops her", fell)

	# (the hop back begun in the air just past a lip is now the air dash back: see dash_tests)

	# a foe keeps no farther from a lip than its reach less 10: wherever she stands between, it strikes her
	g = Sim.new()
	g.skip_to("ruins")
	var lip := float(g.pits[0][1])
	var husk: Sim.Foe = g.foes[2]
	var short := husk.lo - lip
	var unanswered := []
	var pushed_in := false
	for off in range(1, int(short) + 1, 3):
		g = Sim.new()
		g.skip_to("ruins")
		g.iris.x = lip + off
		for i in 400:
			g.step()
			pushed_in = pushed_in or saw(g, "fell")
		if g.taken == 0:
			unanswered.append(off)
	check("the husk by the ruins pit stops %.0f px from the lip (its reach less 10) and strikes her anywhere between, without throwing her in (unanswered at %s)" % [short, str(unanswered)],
		short == float(husk.spec.reach) - 10.0 and unanswered.is_empty() and not pushed_in)

	# lanterns: leaping off the watch tower she passes over lantern 5, and it lights there, in the air
	g = Sim.new("red")
	g.skip_to("siege")
	g.lit = 4
	for f: Sim.Foe in g.foes:
		f.enter("dead")
		f.t = 999
	g.iris.x = 2350.0
	g.iris.y = 20.0
	var lit_in_air := false
	var jumps := 0
	for i in 70:
		g.step({"right": true, "jump": i == 2 or (jumps == 1 and g.iris.vy > -0.5 and not g.iris.on_ground)})
		jumps += 1 if saw(g, "jump") else 0
		if saw(g, "lantern"):
			lit_in_air = int(event(g, "lantern").index) == 5 and not g.iris.on_ground and absf(g.iris.x - float(g.lanterns[5])) < 7.0
	check("a lantern lights as she passes over it, in the air too", lit_in_air and g.lit == 5)

	g = Sim.new("red")
	g.iris.x = 600.0  # put down beyond lantern 1, at its height: she has not passed it
	run(g, 5)
	var dark := g.lit == 0
	g.iris.x = 530.0
	var times := 0
	for i in 40:
		g.step({"right": i < 10, "left": i >= 10 and i < 20})
		times += 1 if saw(g, "lantern") else 0
	check("a lantern lights once, on the frame she passes it going right, and not for standing beyond it",
		dark and times == 1 and g.lit == 1)

	# the kennel's door is in the trench: only a slash from the trench floor in front of it opens it
	check("the kennel opens to a slash from the trench floor, not from the bank over it",
		slash_opens(1260.0, 150.0, 1, 0) and not slash_opens(1340.0, 124.0, -1, 0) and not slash_opens(1304.0, 124.0, 1, 0))
	var gate_x: float = float(Sim.level("red").seals[1].x)
	var roof_y: float = Sim.new("red").stand_y(gate_x - 20.0)
	check("the gate still opens from either side", slash_opens(gate_x - 20.0, roof_y, 1, 1) and slash_opens(gate_x + 40.0, roof_y, -1, 1))

	# two jumps over the tall palisade come down well short of the pit beyond it
	var nearest := 1e9
	var ways := 0
	for second in range(6, 44):
		g = Sim.new("red")
		g.skip_to("siege")
		for f: Sim.Foe in g.foes:
			f.enter("dead")
			f.t = 999
		var wall := Rect2()
		for block: Dictionary in g.blocks:
			if block.kind == "palisade" and (block.rect as Rect2).size.y > 60.0 and wall.size.x == 0.0:
				wall = block.rect
		g.iris.x = wall.position.x - 40.0
		g.iris.y = g.ground
		var first := -1
		var down := -1.0
		var kicked := false
		for i in 220:
			var p := g.iris
			var input := {"right": true}
			if first < 0:
				input["jump"] = p.on_ground and p.wall == 1
			else:
				input["jump"] = g.frame + 1 - first == second
			g.step(input)
			if saw(g, "jump"):
				if first < 0:
					first = g.frame
				elif event(g, "jump").wall:
					kicked = true
			if first >= 0 and saw(g, "land") and p.y >= g.ground - 0.5:
				down = p.x
				break
		if down > wall.end.x and not kicked:
			ways += 1
			nearest = minf(nearest, float(g.pits[0][0]) - down)
	check("two jumps over the tall palisade come down at least 30 px short of the pit (%d timings, the nearest %.0f px short)" % [ways, nearest],
		ways >= 5 and nearest >= 30.0)


# ---------------------------------------------------------------- her hands: chains, memory, the air

func hand_tests() -> void:
	# an unhurried J is still the next cut of the chain: the gate opens at any rhythm up to 29 frames
	var too_slow := []
	for n in range(1, 30):
		var g := Sim.new("red")
		g.skip_to("after")
		var gx: float = float(g.seals[1].x) - 20.0
		g.iris.x = gx
		g.iris.y = g.stand_y(gx)
		g.iris.facing = 1
		for i in 240:
			g.step({"light": i % n == 0})
		if not g.seals[1].open:
			too_slow.append(n)
	check("J pressed once every 1 to 29 frames still reaches the third cut and opens the gate (not at %s)" % str(too_slow), too_slow.is_empty())

	var g := in_the_open()
	g.step({"light": true})
	run(g, 18)  # the first cut lasts 19 frames: this was its last
	var cut_over := g.iris.state == "free"
	run(g, Sim.CHAIN_WINDOW - 1)
	g.step({"light": true})  # the 12th frame after it
	var still_the_chain := cut_over and g.iris.state == "light" and g.iris.combo == 1
	g = in_the_open()
	g.step({"light": true})
	run(g, 18 + Sim.CHAIN_WINDOW)
	g.step({"light": true})  # the 13th
	check("a J up to %d frames after a cut has ended is the next cut of the chain; a frame later it is the first again" % Sim.CHAIN_WINDOW,
		still_the_chain and g.iris.state == "light" and g.iris.combo == 0)

	# J and K pressed a moment before she is free are kept: through a hop, a missed parry, a knock-down
	var kept := 0
	var cases := 0
	var lengths := {"dodge": int(Sim.DODGE.frames), "parry": int(Sim.PARRY.active) + int(Sim.PARRY.recovery), "hurt": Sim.HURT_FRAMES}
	for state: String in lengths:
		for key: String in ["light", "heavy"]:
			g = in_the_open()
			g.has_axe = true
			if state == "hurt":
				g._hurt(0, 1.0, Vector2(g.iris.x, g.iris.y - 20.0), "husk")
			else:
				g.step({state: true})
			while g.iris.state == state and g.iris.t < int(lengths[state]) - 3:
				g.step()
			g.step({key: true})  # three frames before it ends
			var came := false
			for i in 10:
				g.step()
				came = came or g.iris.state == key
			cases += 1
			kept += 1 if came else 0
	check("J and K pressed three frames before a hop, a missed parry or a knock-down ends still come out (%d of %d)" % [kept, cases],
		kept == cases)

	var whole := true
	for frames: Array in [[0, 4, 8], [0, 3, 6]]:
		g = Sim.new()
		g.lit = 1
		g.has_axe = true
		var husk: Sim.Foe = g.foes[0]
		g.iris.x = husk.x - 24.0
		husk.enter("stagger")  # something to cut that will not cut back
		husk.t = -500
		husk.hp = 99
		var cuts := 0
		var axes := 0
		for i in 80:
			g.step({"light": i == frames[0] or i == frames[1], "heavy": i == frames[2]})
			if saw(g, "hit"):
				if event(g, "hit").heavy:
					axes += 1
				else:
					cuts += 1
		whole = whole and cuts == 2 and axes == 1 and husk.hp == 99 - 2 - int(Sim.HEAVY.damage)
	check("J J K pressed faster than the cuts come out (on frames 0/4/8 and 0/3/6) is still two cuts and then the axe", whole)

	# the shield pressed on the first frame of any cut is kept to the cut's end, as J and K are
	var shielded := []
	for combo in 3:
		g = in_the_open()
		g._start_light(combo)
		g.step({"parry": true})
		for i in 60:
			g.step()
			if g.iris.state == "parry":
				shielded.append(combo + 1)
				break
	check("L pressed on the first frame of the first, second or third cut raises the shield when it ends (%s)" % str(shielded),
		shielded == [1, 2, 3])

	# a second press of the shield before the blow does not raise it again once the parry has landed
	g = about_to_be_hit()
	g.has_axe = true
	blow_in(g.sable, 6)
	var parry_at := -1
	var second_shield := false
	var axe_out := false
	for i in 30:
		g.step({"parry": i == 0 or i == 4, "heavy": parry_at >= 0 and g.frame + 1 == parry_at + 2})
		if saw(g, "parry"):
			parry_at = g.frame
		elif parry_at >= 0 and g.iris.state == "parry":
			second_shield = true
		axe_out = axe_out or (parry_at >= 0 and (g.iris.state == "heavy" or g.iris.state == "crush"))
	var foe_ok := parry_at > 0 and not second_shield and axe_out
	var pair := facing("thrower", 120.0)
	g = pair[0]
	var thrower: Sim.Foe = pair[1]
	thrower.enter("wind")
	thrower.t = int(thrower.spec.wind) - 1
	parry_at = -1
	second_shield = false
	for i in 60:
		var near := false
		for b: Sim.Bolt in g.bolts:
			near = near or (not b.turned and absf(b.x - g.iris.x) < 40.0)
		g.step({"parry": near})  # held down, as a nervous hand would
		if saw(g, "parry"):
			parry_at = g.frame
		elif parry_at >= 0 and g.iris.state == "parry":
			second_shield = true
	check("a second press of the shield before the blow does not raise it again after the parry, for a foe's blow or a bolt",
		foe_ok and parry_at > 0 and not second_shield)

	# a press in the air costs her no speed: no J, K or L on any frame of the one-jump crossing drops her
	var dropped := []
	for key: String in ["light", "heavy", "parry"]:
		for at in range(1, 38):
			g = Sim.new()
			g.skip_to("ruins")
			for f: Sim.Foe in g.foes:
				if f.kind == "husk":
					f.enter("dead")
					f.t = 999
			var lip := float(g.pits[0][0])
			g.iris.x = lip - 30.0
			var took_off := -1
			var fell := false
			for i in 110:
				var input := {"right": true}
				if took_off < 0:
					input["jump"] = g.iris.x >= lip - 2.0
				elif g.frame + 1 - took_off == at:
					input[key] = true
				g.step(input)
				if took_off < 0 and saw(g, "jump"):
					took_off = g.frame
				fell = fell or saw(g, "fell")
			if fell or took_off < 0:
				dropped.append("%s on frame %d" % [key, at])
	check("no J, K or L on any frame of the one-jump crossing of the ruins pit drops her in (dropped by: %s)" % str(dropped), dropped.is_empty())


# ---------------------------------------------------------------- red parries

func red_parry_tests() -> void:
	# a bolt turned back in red leaves the engine it strikes bleeding; in gray it only breaks on it
	for stance: String in ["red", ""]:
		var pair := facing("thrower", 120.0)
		var g: Sim = pair[0]
		var thrower: Sim.Foe = pair[1]
		g.has_red = true
		g.iris.stance = stance
		thrower.enter("wind")
		thrower.t = int(thrower.spec.wind) - 1
		var color := "no parry"
		var pressed := false
		var after_bolt := -1
		var bleeding := false
		var ticks := 0
		for i in 280:
			var near := false
			for b: Sim.Bolt in g.bolts:
				near = near or (not b.turned and absf(b.x - g.iris.x) < 30.0)
			g.step({"parry": near and not pressed})
			pressed = pressed or near
			if saw(g, "parry"):
				color = str(event(g, "parry").get("color", "no color"))
				g.iris.safe = 9999  # what the engine looses from here on is beside the point
			if saw(g, "hit"):
				after_bolt = thrower.hp
				bleeding = thrower.bleed > 0
			ticks += 1 if saw(g, "bleed") else 0
		if stance == "red":
			check("a bolt turned back in red leaves the engine it strikes bleeding, and it bleeds out (%d ticks)" % ticks,
				color == "red" and after_bolt == int(thrower.spec.hp) - int(thrower.spec.reflect_damage) and bleeding
				and ticks == after_bolt and thrower.state == "dead")
		else:
			check("turned back in gray it only strikes", color == "" and after_bolt > 0 and not bleeding and ticks == 0 and thrower.hp == after_bolt)

	# a blow with no color in it, parried in red: the attacker bleeds all the same
	var g := Sim.new()
	g.lit = 1
	var husk: Sim.Foe = g.foes[0]
	g.iris.x = husk.x - 24.0
	g.iris.stance = "red"
	husk.facing = -1
	blow_in(husk, 1)
	g.step({"parry": true})
	g.step()
	var e := event(g, "parry")
	check("any clean parry made in red leaves the attacker bleeding, whatever color its blow was; the parry says she wore red",
		not e.is_empty() and e.get("color") == "red" and husk.bleed == Sim.BLEED_TICKS and husk.state == "stagger")
	g = about_to_be_hit()
	g.step({"parry": true})
	g.step()
	e = event(g, "parry")
	check("a parry made in gray says so", not e.is_empty() and e.get("color") == "" and g.sable.bleed == 0)


# ---------------------------------------------------------------- kneeling

# The yard on the frame of the flash: the axe falls at x 1759 and she stands 43 px to one side
# of it (side -1: to its left). The quiet is still to pass.
func at_the_flash(side: int) -> Sim:
	var g := Sim.new()
	g.skip_to("yard")
	var yard: Array = Sim.level("gray").yard
	g.locked = Vector2(yard[0] + 8.0, yard[1] - 8.0)
	g.training = "quiet"
	g.training_t = Sim.FLASH_AFTER - 1
	g.sable.x = 2259.0
	g.sable.enter("approach")
	g.iris.x = 2259.0 + side * 43.0
	g.iris.facing = -side
	g.step()
	return g


# Steps until she kneels (or `limit` frames pass). Returns [where, facing, the frame], or [] if she never did.
func until_she_kneels(g: Sim, input: Dictionary, limit: int) -> Array:
	for i in limit:
		g.step(input)
		if g.iris.state == "pickup" or g.iris.state == "take":
			return [g.iris.x, g.iris.facing, g.frame]
	return []


# From the flash to the end of her weeping: her shield up at nothing, then SOB_FRAMES on her knees.
const WEPT := 14 + 14 + 348


func kneel_tests() -> void:
	check("WEPT matches the rules", WEPT == int(Sim.PARRY.active) + int(Sim.PARRY.recovery) + Sim.SOB_FRAMES 		and Sim.SOB_FRAMES == int(Sim.SOB.down) + int(Sim.SOB.weep) + int(Sim.SOB.still) + int(Sim.SOB.rise))
	# the flash: her shield meets nothing, then she goes down where she stands and weeps, facing
	# where Sable was. Nothing she presses counts and nothing reaches her; then she is up, and goes
	# to the axe; the axe is in her hands 6 to 8 seconds after the flash
	var wg := at_the_flash(-1)
	var flash_at := wg.frame
	var mashed := {"jump": true, "light": true, "heavy": true, "parry": true, "dodge": true, "right": true, "left": true}
	var sob_from := -1
	var sob_to := -1
	var still := true
	var at := 0.0
	var lifted := -1
	for i in 900:
		wg.step(mashed if i % 2 == 0 else {"left": true})
		if wg.iris.state == "sob":
			if sob_from < 0:
				sob_from = wg.frame
				at = wg.iris.x
			sob_to = wg.frame
			still = still and wg.iris.x == at and wg.iris.facing == 1 and wg.iris.hp == Sim.MAX_HP and wg.iris.on_ground
		if saw(wg, "lift"):
			lifted = wg.frame
			break
	check("after the flash she kneels where she stands and weeps for %d frames, facing where Sable was, whatever is pressed; then goes to the axe (lifted %.1f s after the flash)" % [Sim.SOB_FRAMES, (lifted - flash_at) / 60.0],
		sob_from - flash_at == int(Sim.PARRY.active) + int(Sim.PARRY.recovery) and sob_to - sob_from == Sim.SOB_FRAMES - 1 and still 		and lifted - flash_at >= 360 and lifted - flash_at <= 480 and wg.wept)

	# the axe: touching nothing, she kneels when the quiet ends, at its haft end, facing it
	var by_herself := true
	for side: int in [-1, 1]:
		var g := at_the_flash(side)
		var flash := g.frame
		var states := {}
		var knelt := []
		for i in 700 + Sim.PICKUP_FRAMES:
			g.step()
			if g.led:
				states[g.iris.state] = true
			if g.iris.state == "pickup" and knelt.is_empty():
				knelt = [g.iris.x, g.iris.facing, g.frame]
		by_herself = by_herself and g.has_axe and g.axe_dir == -side and knelt.size() == 3 and absf(knelt[0] - (2259.0 + side * Sim.AXE_STAND)) < 0.1 \
			and knelt[1] == -side and knelt[2] - flash >= WEPT and knelt[2] - flash < WEPT + 30 and states.keys() == ["free"]
	check("touching nothing, once she has wept she is walked to the haft end of the axe and kneels facing it, from either side", by_herself)

	# Sable winds up from 46 px away, so where she took the third parry and stayed is that far
	var g := at_the_flash(-1)
	g.iris.x = 2259.0 - 46.0
	var stayed := until_she_kneels(g, {}, 700)
	check("standing still where she took the third parry, 46 px from the axe, she is still walked to it and kneels",
		stayed.size() == 3 and absf(stayed[0] - 2229.0) < 0.1 and stayed[1] == 1)

	# no room at the haft end before the yard's wall: the axe lies the other way, and she kneels clear of it
	var clear := true
	var yard: Array = Sim.level("gray").yard
	for side: int in [-1, 1]:
		g = at_the_flash(side)
		g.sable.x = (yard[0] + 20.0) if side < 0 else (yard[1] - 20.0)
		g.sable.enter("approach")
		g.training = "quiet"
		g.training_t = Sim.FLASH_AFTER - 1
		g.iris.x = g.sable.x + side * 10.0  # between it and the wall
		g.iris.x = clampf(g.iris.x, g.locked.x, g.locked.y)
		g.step()
		var knelt_at := until_she_kneels(g, {}, 700)
		clear = clear and g.axe_dir == side and knelt_at.size() == 3 and absf(absf(knelt_at[0] - g.axe_x) - Sim.AXE_STAND) < 0.1 \
			and knelt_at[1] == g.axe_dir
	check("by the yard's wall the axe lies with its haft to open ground, and she kneels %.0f px from it" % Sim.AXE_STAND, clear)

	# the bot, close to Sable when the axe falls, presses nothing and never turns while she weeps,
	# and is then taken to the axe
	g = at_the_flash(-1)
	g.iris.x = 2259.0 - 20.0
	var bot := Bot.new()
	var pressed := 0
	var turned := 0
	var was_facing := g.iris.facing
	for i in 700:
		var input := bot.decide(g)
		if g.iris.state == "sob" and not input.is_empty():
			pressed += 1
		g.step(input)
		if g.iris.state == "sob" and g.iris.facing != was_facing:
			turned += 1
		was_facing = g.iris.facing
		if g.iris.state == "pickup":
			break
	check("the bot presses nothing and never turns while she weeps, then kneels at the axe facing it (%d presses, %d turns)" % [pressed, turned],
		pressed == 0 and turned == 0 and g.iris.state == "pickup" and g.iris.facing == g.axe_dir and absf(g.iris.x - g.axe_spot()) < 0.1)

	# she waits the quiet out well away, then runs straight at the axe and never lets go of the key
	g = at_the_flash(-1)
	g.iris.x = 2140.0
	run(g, WEPT + 20)
	var waited := g.iris.state == "free" and not g.led
	var knelt := until_she_kneels(g, {"right": true}, 300)
	var from_left: bool = waited and knelt.size() == 3 and absf(knelt[0] - 2229.0) < 0.1 and knelt[1] == 1
	g = at_the_flash(-1)
	g.iris.x = 2370.0
	run(g, WEPT + 20)
	knelt = until_she_kneels(g, {"left": true}, 300)
	check("running straight through the axe from either end of the yard still ends in the same kneel",
		from_left and knelt.size() == 3 and absf(knelt[0] - 2229.0) < 0.1 and knelt[1] == 1)

	# while she is led nothing she presses counts
	g = at_the_flash(-1)
	g.iris.x = 2259.0 + 44.0  # the far side of the axe from where she will kneel: a long lead
	for i in 600:
		if g.led:
			break
		g.step()
	var obeyed := g.led
	check("the bot presses nothing while she is led", g.led and Bot.new().decide(g).is_empty())
	var everything := {"jump": true, "light": true, "heavy": true, "parry": true, "dodge": true, "right": true, "red": true}
	for i in 200:
		if not g.led:
			break
		g.step(everything)
		obeyed = obeyed and (g.iris.state == "free" or g.iris.state == "pickup") and g.iris.on_ground
	check("while she is led every key is ignored: she walks on, and kneels where she was being taken",
		obeyed and g.iris.state == "pickup" and absf(g.iris.x - 2229.0) < 0.1 and g.iris.facing == 1)

	# a blow ends the lead; when she is up again she is taken there after all
	g = at_the_flash(-1)
	g.iris.x = 2259.0 + 44.0
	for i in 600:
		if g.led:
			break
		g.step()
	g.step()
	g._hurt(0, -1.0, Vector2(g.iris.x, g.iris.y - 20.0), "husk")  # knocked toward the axe
	var ended := not g.led and g.iris.state == "hurt"
	run(g, 220 + Sim.PICKUP_FRAMES)  # up again, walked there, and the whole pickup
	check("a blow ends the lead, and once she is on her feet it takes her there after all", ended and g.has_axe)

	# somewhere she cannot get to: she kneels where she is when the time is up
	g = at_the_flash(-1)
	for i in 600:
		if g.led:
			break
		g.step()
	var began := g.frame
	g.lead_x = 900.0  # outside the closed yard
	knelt = until_she_kneels(g, {}, 200)
	check("if she cannot reach the spot in %d frames she kneels where she is" % Sim.LEAD_FRAMES,
		knelt.size() == 3 and knelt[2] - began == Sim.LEAD_FRAMES + 1 and absf(knelt[0] - g.locked.x) < 0.1 and knelt[1] == 1)

	# the banner: beside the pole, clear of the body, facing the pole, whichever way the bearer fell
	var beside := true
	for fell_facing: int in [-1, 1]:
		for from: float in [-70.0, 70.0]:
			g = Sim.new("red")
			g.skip_to("front")
			var b := g.bearer
			b.x = float(Sim.level("red").arena[0]) + 230.0
			b.facing = fell_facing
			b.enter("dead")
			b.t = 100
			g.iris.x = b.x + from
			g.iris.y = b.y
			var pole := g.pole_x()
			knelt = []
			for i in 400:
				# she walks toward the banner, and lets go of the key when she is close to it
				var to_pole := pole - g.iris.x
				g.step({"right": to_pole > 30.0, "left": to_pole < -30.0})
				if g.iris.state == "take" and knelt.is_empty():
					knelt = [g.iris.x, g.iris.facing, g.frame]
			beside = beside and g.has_red and pole == b.x + fell_facing * Sim.POLE_AHEAD and knelt.size() == 3 \
				and absf(knelt[0] - (pole + fell_facing * Sim.POLE_STAND)) < 0.1 and knelt[1] == -fell_facing
	check("at the banner she kneels beside the pole, clear of the body and facing the pole, from either side", beside)


# ---------------------------------------------------------------- follow-ups, the last beast, the walk home

# A worn-down keeper's first blow, parried or not, and what comes after: the frames of each toll,
# parry and blow, how long it reeled, and her health.
func keeper_pair(worn: bool, parry_first: bool, parry_second: bool) -> Dictionary:
	var g := Sim.new()
	g.skip_to("court")
	g.court_on = true
	var k := g.keeper
	if worn:
		k.hp = int(k.spec.hp) / 2
	k.facing = -1
	k.enter("approach")
	k.t = 999
	g.iris.x = k.x - 30.0
	var tolls := []
	var parries := []
	var hurts := []
	var reeled := 0
	for i in 400:
		var n := tolls.size()
		var press := (n == 1 and parry_first and g.frame + 1 == int(tolls[0]) + 14) \
			or (n == 2 and parry_second and g.frame + 1 == int(tolls[1]) + 14)
		g.step({"parry": press})
		if saw(g, "toll"):
			tolls.append(g.frame)
		if saw(g, "parry"):
			parries.append(g.frame)
		if saw(g, "hurt"):
			hurts.append(g.frame)
		if k.state == "stagger":
			reeled += 1
		if tolls.size() >= 2 and g.frame > int(tolls[1]) + (40 if worn else 6):
			break
	return {"tolls": tolls, "parries": parries, "hurts": hurts, "reeled": reeled, "hp": g.iris.hp}


func follow_up_tests() -> void:
	# the keeper, worn down: a parried first blow is still followed by the second, out of a stagger
	# that is cut short, and its toll still comes CUE frames before it lands
	var r := keeper_pair(true, true, false)
	var tolls: Array = r.tolls
	var ok: bool = tolls.size() == 2 and r.parries.size() == 1 and r.hurts.size() == 1
	var gap: int = int(r.hurts[0]) - int(tolls[1]) if ok else -1
	check("a worn-down keeper whose first blow is parried still swings a second: its toll comes %d frames before it lands, it reeled %d frames, it costs one (%s)" %
		[gap, r.reeled, str(r)], ok and gap == Sim.CUE and r.reeled == int(Sim.FOES.keeper.owed) and r.hp == Sim.MAX_HP - 1)
	r = keeper_pair(true, true, true)
	check("... and the second blow, shield up 14 frames after its toll, is turned aside too; there is no third (%s)" % str(r),
		r.parries.size() == 2 and r.hurts.is_empty() and r.tolls.size() == 2 and r.hp == Sim.MAX_HP)
	r = keeper_pair(true, false, false)
	check("unparried, the worn-down keeper still swings twice, three together (hits %s)" % str(r.hurts), r.hurts.size() == 2 and r.hp == Sim.MAX_HP - 3)
	r = keeper_pair(false, true, false)
	check("a keeper not yet worn down, parried, reels its whole %d frames (%d) and no second blow follows (tolls %d)" %
		[int(Sim.FOES.keeper.stagger), r.reeled, r.tolls.size()],
		r.parries.size() == 1 and r.hurts.is_empty() and r.reeled == int(Sim.FOES.keeper.stagger) and r.tolls.size() == 2)

	# the bearer, once the pole is planted: a parried thrust is still followed by the cloth, its
	# warning line CUE frames before it lands
	var pair := facing("bearer", 80.0)
	var g: Sim = pair[0]
	var b: Sim.Foe = pair[1]
	g.front_on = true
	b.facing = -1
	b.planted = true
	b.count = 0
	b.enter("approach")
	b.t = 999
	var couch_at := -1
	var lash_at := -1
	var hurt_at := -1
	var reel := 0
	for i in 300:
		g.step({"parry": couch_at >= 0 and g.frame + 1 == couch_at + 14 and lash_at < 0})
		if saw(g, "couch") and couch_at < 0:
			couch_at = g.frame
		if saw(g, "lash") and lash_at < 0:
			lash_at = g.frame
		if saw(g, "hurt") and hurt_at < 0:
			hurt_at = g.frame
		if b.state == "stagger":
			reel += 1
		if hurt_at >= 0:
			break
	check("a planted bearer's parried thrust is still followed by the cloth: warned %d frames before it reaches her (23 before it can first touch), after a stagger of %d frames (parries %d)" %
		[hurt_at - lash_at, reel, g.parries],
		g.parries == 1 and lash_at > 0 and hurt_at - lash_at >= Sim.CUE and hurt_at - lash_at <= Sim.CUE + 8 and reel == int(Sim.FOES.bearer.owed))
	# before it is planted, a parried thrust is only a parried thrust
	pair = facing("bearer", 80.0)
	g = pair[0]
	b = pair[1]
	g.front_on = true
	b.facing = -1
	b.count = 0
	b.enter("approach")
	b.t = 999
	couch_at = -1
	var lashed := false
	reel = 0
	for i in 200:
		g.step({"parry": couch_at >= 0 and g.frame + 1 == couch_at + 14})
		if saw(g, "couch") and couch_at < 0:
			couch_at = g.frame
		lashed = lashed or (saw(g, "lash") and couch_at >= 0 and g.frame < couch_at + int(Sim.FOES.bearer.stagger))
		if b.state == "stagger":
			reel += 1
	check("an unplanted bearer parried on its thrust reels the whole %d frames and sends no cloth (reeled %d)" % [int(Sim.FOES.bearer.stagger), reel],
		g.parries == 1 and reel == int(Sim.FOES.bearer.stagger) and not lashed)


func last_beast_tests() -> void:
	# at the gate with the red hers, the way out stays shut while the last beast lives, and opens when it is down
	var g := Sim.new("red")
	g.skip_to("after")
	g.iris.x = g.exit_x + 6.0
	g.iris.y = g.stand_y(g.iris.x)
	var last: Sim.Foe = null
	for f: Sim.Foe in g.foes:
		if f.wakes == "red":
			last = f
	var alive := last != null and last.state != "dead" and not g.last_beast_down()
	last.x = g.exit_x + 400.0  # out of her way
	run(g, 60)
	var fired := g.done or saw(g, "exit")
	var quiet := not g.done and g.iris.state != "end"
	g._kill(last)
	run(g, 5)
	check("with red worn but the last war beast alive the exit does not fire (alive %s, fired %s, still free %s); once it is down it does (%s)" %
		[str(alive), str(fired), str(quiet), str(g.done)], alive and not fired and quiet and g.last_beast_down() and g.done)
	g = Sim.new("red")
	g.skip_to("after")
	var bot := Bot.new()
	var killed_before_exit := false
	for i in 60 * 120:
		g.step(bot.decide(g))
		if g.done:
			killed_before_exit = g.last_beast_down()
			break
	check("the bot leaves the Red Kingdom only after killing the last beast", g.done and killed_before_exit)


func home_tests() -> void:
	var g := Sim.new("home")
	var lv := Sim.level("home")
	var alive := 0
	for f: Sim.Foe in g.foes:
		alive += 0 if f.state == "gone" or f.state == "dead" else 1
	check("the walk home: Gray Hollow's level with nobody in it, one lantern; she comes in on the spark's side, past the yard and the court, with the axe and the red (x %.0f)" % g.iris.x,
		alive == 0 and g.lanterns.size() == 1 and absf(g.iris.x - float(lv.spark)) < 1.0 and g.has_axe and g.has_red and g.stripes == 1 and g.iris.facing == -1)
	check("... and she walks all the way back through the village, to the cloth now tied on the tower she once sat on with Sable (x %.0f)" % g.home_x,
		g.home_x >= float(lv.race.seat[0]) - 1.0 and g.home_x <= float(lv.race.seat[0]) + 1.0 and g.home_x < float(lv.yard[0]))
	seed(77)
	var hurt := false
	for i in 3000:
		g.step({"left": randf() < 0.5, "right": randf() < 0.4, "jump": randf() < 0.05, "light": randf() < 0.05, "heavy": randf() < 0.05, "parry": randf() < 0.05})
		hurt = hurt or saw(g, "hurt")
		if g.done:
			break
	check("... mashing keys on the walk home never hurts her", not hurt)
	check("... and she comes in red-eyed (the red stance), as the Red Kingdom left her", Sim.new("home").iris.stance == "red")
	# a jump that carries her over the whole stop band: she is not left on the far side. Walking back
	# into the band ends the walk beside the cloth. The cloth is on the tower now, past a wall only a
	# wall-cling clears, so the bot's own climb stands in for the press of a plain key.
	g = Sim.new("home")
	g.iris.x = g.home_x - 50.0
	g.iris.y = g.stand_y(g.iris.x)
	g.iris.facing = 1
	var climber := Bot.new()
	run(g, 3, {})
	for i in 400:
		if g.done:
			break
		g.step(climber.decide(g))
	check("... and from beyond the cloth, walking back to it ends the walk too (x %.0f, cloth %.0f)" % [g.iris.x, g.home_x],
		g.done and absf(g.iris.x - g.home_x) <= Sim.HOME_STOP + 1.0)
	g = Sim.new("home")
	var bot := Bot.new()
	var kinds := {}
	for i in 60 * 120:
		g.step(bot.decide(g))
		for e: Dictionary in g.events:
			kinds[e.type] = true
		if g.done:
			break
	var gap := absf(g.iris.x - g.home_x)
	check("the bot walks home to the red cloth in %d frames (%.0f s) and stops %.0f px from it; events: %s" %
		[g.frame, g.frame / 60.0, gap, str(kinds.keys())],
		g.done and gap <= Sim.HOME_STOP + 2.0 and g.iris.hp == Sim.MAX_HP and kinds.has("home") and not kinds.has("hurt") and not kinds.has("fell"))
	var still := g.iris.x
	run(g, 300)
	check("... and there she stays, quiet", absf(g.iris.x - still) < 0.5 and g.iris.state == "end")



# ---------------------------------------------------------------- Sable in the village

# Steps the village with Iris put down wherever Sable is waiting for her, until Sable sits on the
# tower (or `limit` frames pass). Returns the jumps Sable made: [{"air", "wall"}].
func race_to_the_tower(g: Sim, limit: int) -> Array:
	var jumps := []
	run(g, 3, {"right": true})  # she sets off
	for i in limit:
		if g.sable.state == "v_sit":
			break
		var stops: Array = Sim.level("gray").race.stops
		if g.mate.stop >= 0 and g.mate.stop < stops.size() and g.sable.state == "v_stand" \
				and absf(g.sable.x - float(stops[g.mate.stop][0])) < 0.5 and i % 40 == 39:
			g.iris.x = float(stops[g.mate.stop][0]) - 30.0
			g.iris.y = float(stops[g.mate.stop][1])
			g.iris.on_ground = true
		g.step()
		for e: Dictionary in g.events:
			if e.type == "mate_jump":
				jumps.append(e)
	return jumps


func village_tests() -> void:
	var race: Dictionary = Sim.level("gray").race
	# the village opens with the two of them together, Sable looking at her until she sets off
	var g := Sim.new()
	run(g, 200)
	check("the village opens with Sable beside her, waiting, facing her",
		g.village == "race" and g.sable.state == "v_stand" and absf(g.sable.x - g.iris.x) < 40.0 and g.sable.facing == -1)

	# he runs ahead, and waits past each hard spot looking back until Iris is there too
	g = Sim.new()
	run(g, 3, {"right": true})
	var first: Array = race.stops[0]
	var waited := 0
	for i in 600:
		g.step()
		if g.sable.state == "v_stand" and absf(g.sable.x - float(first[0])) < 0.5:
			waited += 1
	var looked_back := g.sable.facing == -1 and absf(g.sable.x - float(first[0])) < 0.5 and absf(g.sable.y - float(first[1])) < 0.5
	g.iris.x = float(first[0]) - 30.0
	g.iris.y = float(first[1])
	run(g, 30)
	check("Sable runs ahead to the far side of the first jumps and waits there looking back until Iris is up too (%d frames)" % waited,
		waited > 400 and looked_back and g.mate.stop == 1 and g.sable.x > float(first[0]) + 2.0)

	# the shore lane: a low wall, then two sheds (the village's new opening). He hops the wall, waits on
	# each shed roof until she is up too, and every stop is really on top of a roof
	g = Sim.new()
	var shed_stops: Array = race.stops.slice(0, 2)
	var seen := []
	var wall_hop := false
	run(g, 3, {"right": true})
	for i in 1500:
		var stops: Array = race.stops
		if g.mate.stop >= 0 and g.mate.stop < 2 and g.sable.state == "v_stand" \
				and absf(g.sable.x - float(stops[g.mate.stop][0])) < 0.5 and not seen.has(g.mate.stop):
			seen.append(g.mate.stop)
		if g.mate.stop >= 0 and g.mate.stop < 2 and g.sable.state == "v_stand" \
				and absf(g.sable.x - float(stops[g.mate.stop][0])) < 0.5 and i % 40 == 39:
			g.iris.x = float(stops[g.mate.stop][0]) - 30.0
			g.iris.y = float(stops[g.mate.stop][1])
			g.iris.on_ground = true
		g.step()
		for e: Dictionary in g.events:
			if e.type == "mate_jump" and float(e.pos.x) < float(shed_stops[0][0]) - 40.0:
				wall_hop = true
		if g.mate.stop >= 2:
			break
	var on_roofs := true
	for s: Array in shed_stops:
		var on_top := false
		for b: Rect2 in g.solids:
			if absf(b.position.y - float(s[1])) < 0.5 and float(s[0]) >= b.position.x and float(s[0]) <= b.end.x:
				on_top = true
		on_roofs = on_roofs and on_top
	check("the shore lane: Sable hops the low wall (%s), waits on the first shed and then the second for her (%s), each stop on a real roof (%s)" % [str(wall_hop), str(seen), str(on_roofs)],
		wall_hop and seen == [0, 1] and on_roofs and g.mate.stop == 2)

	# every move Iris needs, Sable does first: jumps, a second jump in the air, a kick off the tower wall
	g = Sim.new()
	var jumps := race_to_the_tower(g, 3000)
	var kinds := {}
	for e: Dictionary in jumps:
		kinds["wall" if e.wall else ("double" if e.air else "jump")] = true
	check("on the way he jumps, jumps again in the air and kicks off the tower wall, and sits on the tower (%s)" % str(kinds.keys()),
		kinds.has("jump") and kinds.has("double") and kinds.has("wall") and g.sable.state == "v_sit" \
		and absf(g.sable.x - g.mate_seat()) < 0.5 and absf(g.sable.y - g._tower_top()) < 0.5 and g.sable.facing == 1)

	# Iris up on the tower beside him is walked to her seat and sits; nothing she presses counts
	g.iris.x = g.seat_x() - 10.0
	g.iris.y = g._tower_top()
	g.iris.on_ground = true
	var sat_at := -1
	var everything := {"jump": true, "light": true, "parry": true, "dodge": true, "right": true}
	var still := true
	for i in 700:
		g.step(everything if sat_at >= 0 else {})
		if g.iris.state == "sit" and sat_at < 0:
			sat_at = g.frame
		if sat_at >= 0 and g.iris.state == "sit":
			still = still and absf(g.iris.x - g.seat_x()) < 0.01 and g.iris.facing == 1 and g.sable.state.begins_with("v_")
		if sat_at >= 0 and g.iris.state != "sit":
			break
	check("on the tower she is walked to the seat beside Sable and sits, the two facing the moon, every key ignored, for %d frames" % Sim.SIT_FRAMES,
		sat_at > 0 and still and g.frame - sat_at == Sim.SIT_FRAMES - 1 and g.iris.state == "free" and g.village == "field" \
		and absf(g.sable.x - g.iris.x) <= 40.0)

	# in the field Sable turns every husk blow aside and cuts with the axe, but the last of each husk is Iris's
	g = Sim.new()
	g.skip_to("field")
	var husk: Sim.Foe = g.foes[0]
	g.iris.x = husk.x - 100.0  # standing back
	g.sable.x = husk.x - 40.0
	var turned := 0
	var cut := 0
	var lowest := 99
	var drew := false
	var cut_unarmed := false
	for i in 900:
		g.step()
		drew = drew or g.sable.state == "v_draw"
		turned += 1 if saw(g, "mate_parry") else 0
		cut += 1 if saw(g, "mate_hit") else 0
		cut_unarmed = cut_unarmed or (saw(g, "mate_hit") and not (drew and g.mate.armed))
		lowest = mini(lowest, husk.hp)
		if husk.hp == Sim.MATE_FLOOR and g.sable.state == "v_stand":
			break
	check("Sable draws his axe, turns aside the field husk's blows (%d) and cuts it (%d), but leaves it %d for Iris (lowest %d, %s, %d taken)" % [turned, cut, Sim.MATE_FLOOR, lowest, husk.state, g.taken],
		drew and not cut_unarmed and turned >= 2 and cut >= 2 and lowest == Sim.MATE_FLOOR and husk.state != "dead" and g.iris.hp == Sim.MAX_HP and g.taken == 0)
	# ... and with Sable standing off, it comes for Iris, glint and all
	g.iris.x = husk.x - 40.0
	var at_iris := false
	var glinted := false
	for i in 300:
		g.step()
		glinted = glinted or saw(g, "glint")
		if saw(g, "hurt"):
			at_iris = true
			break
	check("the husk he has worn down turns on Iris, with the glint before its blow", at_iris and glinted)

	# with a worn-down husk awake and Iris hanging back on the last roof, he keeps to the field:
	# no hopping at the house wall, no turning back and forth
	g = Sim.new()
	g.skip_to("field")
	husk = g.foes[0]
	husk.hp = Sim.MATE_FLOOR
	husk.awake = true
	g.mate.armed = true
	g.iris.x = 1030.0
	g.iris.y = g.floor_at(1030.0, -INF)
	var flips := 0
	var was := g.sable.facing
	var kept_to_field := true
	for i in 600:
		g.step()
		flips += 1 if g.sable.facing != was else 0
		was = g.sable.facing
		kept_to_field = kept_to_field and g.sable.x >= float(g.lanterns[1]) - 41.0 and g.sable.y == g.ground
	check("with Iris back on the roofs and a worn-down husk awake, Sable keeps to the field and stays steady (%d turns)" % flips,
		kept_to_field and flips <= 6)

	# the lake at the village's left: she can walk out along the jetty to its end, and no farther
	g = Sim.new()
	var lv: Dictionary = Sim.level("gray")
	run(g, 200, {"left": true})
	check("at the village's left a jetty runs out over the lake; she can walk to its end and no farther",
		lv.has("lake") and lv.has("jetty") and absf(g.iris.x - (float(lv.jetty[0]) + Sim.HALF)) < 0.01 		and g.iris.y == g.ground and g.iris.on_ground and float(lv.lake[0]) <= 0.0)

	# Iris's blades pass through Sable while he is beside her, and Sable's never touch Iris
	g = Sim.new()
	g.skip_to("field")
	g.foes[0].enter("dead")
	g.foes[1].enter("dead")
	g.iris.facing = 1
	g.sable.x = g.iris.x + 16.0
	var touched := false
	for i in 200:
		g.step({"light": i % 6 == 0})
		touched = touched or saw(g, "glance") or saw(g, "hit") or saw(g, "hurt")
	check("in the village Iris's cuts pass through Sable and nothing of his touches Iris", not touched and g.landed == 0 and g.taken == 0)

	# with the field cleared they walk on to the yard, where he becomes the teacher again
	g = Sim.new()
	g.skip_to("field")
	g.foes[0].enter("dead")
	g.foes[1].enter("dead")
	var bot := Bot.new()
	var walked := true
	while g.training == "before" and g.frame < 2000:
		g.step(bot.decide(g))
		if g.village == "yard" and g.mate.on_ground and g.sable.state != "v_sling":
			walked = walked and g.sable.state.begins_with("v_") and g.sable.x >= g.iris.x - 1.0
	check("they walk on to the yard together, Sable a step ahead, his axe slung on his back again",
		walked and g.training == "intro" and g.village == "over" and not g.mate.armed)

	# the start of the training: his arm out across her way, a step back, the axe off his back, then the music
	var blocked := 0
	var past := false
	var block_side := 0.0
	var order := []
	var music_at := -1
	var drawn_at := -1
	for i in 400:
		g.step({"right": true})
		if order.is_empty() or order[-1] != g.sable.state:
			order.append(g.sable.state)
		if g.sable.state == "intro_block":
			blocked += 1
			if block_side == 0.0:
				block_side = signf(g.sable.x - g.iris.x)
			past = past or signf(g.sable.x - g.iris.x) != block_side or absf(g.iris.x - g.sable.x) < 17.0
		if g.sable.state == "intro_draw" and drawn_at < 0:
			drawn_at = g.frame
		if saw(g, "music"):
			music_at = g.frame
			break
	check("in the yard Sable holds his arm out across her way (she cannot pass it), steps back, draws the axe, and the training begins (%s)" % " > ".join(order),
		blocked == int(Sim.INTRO.block) and not past and order.slice(0, 4) == ["intro_come", "intro_block", "intro_back", "intro_draw"] 		and music_at - drawn_at == int(Sim.INTRO.draw) and g.training == "on" and g.sable.state == "idle")

	# struck down in the field, she is back at the lantern, and Sable with her
	g = Sim.new()
	g.skip_to("field")
	g.sable.x = 1400.0
	g.iris.hp = 1
	g._hurt(1, 0.0, Vector2(g.iris.x, g.iris.y - 20.0), "husk")
	run(g, Sim.DEAD_FRAMES + 2)
	check("struck down in the field, she comes back to its lantern with Sable beside her",
		g.iris.hp == Sim.MAX_HP and absf(g.iris.x - (float(g.lanterns[1]) + 14.0)) < 1.0 and g.village == "field" \
		and absf(g.sable.x - g.iris.x) < 60.0 and g.sable.state.begins_with("v_"))


# ---------------------------------------------------------------- the bot

# Runs the bot until she is past `x` (or `limit` frames). Returns whether she got there.
func bot_gets_past(g: Sim, x: float, limit: int) -> bool:
	var bot := Bot.new()
	for i in limit:
		g.step(bot.decide(g))
		if g.iris.x > x:
			return true
	return false


# The axe, beat by beat: she kneels, takes it, rises, keeps it a quiet while, slings it on her back,
# regains her composure, and only then is the player's again.
func pickup_tests() -> void:
	var beats := [Sim.PICKUP_LIFT, Sim.PICKUP_RISE, Sim.PICKUP_HOLD, Sim.PICKUP_SLING, Sim.PICKUP_COMPOSE]
	check("the pickup's beats add up: kneel, rise, hold, sling, composure",
		Sim.PICKUP_STOWED == beats[0] + beats[1] + beats[2] + beats[3] and Sim.PICKUP_FRAMES == Sim.PICKUP_STOWED + beats[4])
	check("... the held moment is a pause of two to three seconds, her composure about one second, and nothing is hurried",
		Sim.PICKUP_HOLD >= 120 and Sim.PICKUP_HOLD <= 180 and Sim.PICKUP_COMPOSE >= 50 and Sim.PICKUP_COMPOSE <= 75
		and Sim.PICKUP_RISE >= 30 and Sim.PICKUP_SLING >= 24)

	var g := at_the_flash(-1)
	var knelt := until_she_kneels(g, {}, 300 + Sim.SOB_FRAMES)  # she weeps first
	var began: int = (knelt[2] - g.iris.t) if knelt.size() == 3 else -1  # the frame she went down on one knee (t counts from it)
	var spot: float = g.iris.x
	var everything := {"jump": true, "light": true, "heavy": true, "parry": true, "dodge": true, "left": true, "red": true}
	var held := g.iris.state == "pickup"
	var lifted := -1
	var armed := -1
	var on_ground_before_lift := true
	var gone_after_lift := true
	var steps := 0
	# every key pressed all the way through: none of it counts until she is let go
	while g.iris.state == "pickup" and steps < Sim.PICKUP_FRAMES + 20:
		g.step(everything)
		steps += 1
		if saw(g, "lift"):
			lifted = g.frame - began
		if saw(g, "axe"):
			armed = g.frame - began
		if g.iris.state == "pickup":
			held = held and g.iris.x == spot and g.iris.on_ground and not g.has_axe and g.iris.hp == Sim.MAX_HP
			if lifted < 0:
				on_ground_before_lift = on_ground_before_lift and g.axe_x >= 0.0
			else:
				gone_after_lift = gone_after_lift and g.axe_x < 0.0
	check("she is held in place for the whole pickup, whatever is pressed, and the axe is hers only at the end", held and knelt.size() == 3)
	check("the axe lies where it fell until PICKUP_LIFT frames after she kneels, and is off the ground from then on",
		lifted == Sim.PICKUP_LIFT and on_ground_before_lift and gone_after_lift)
	check("control comes back PICKUP_FRAMES after she knelt, on the frame the axe is hers",
		armed == Sim.PICKUP_FRAMES and g.has_axe and g.iris.state == "free" and g.locked.x < 0.0)
	# and it is really theirs: the next key she is given moves her
	g.step({"right": true})
	g.step({"right": true})
	check("... and she goes forward the moment the player asks", g.iris.x > spot and g.iris.facing == 1)


func bot_tests() -> void:
	# a foe she cannot reach is no reason to turn back: beyond the yard's lock, behind the ruin wall,
	# behind the bank in the Red Kingdom, or a bolt thrower she has got behind
	var g := at_the_flash(-1)  # the axe lies in the closed yard
	g.iris.x = 2110.0
	var outside: Sim.Foe = g.foes[1]  # the second field husk, awake just outside the yard
	outside.enter("approach")
	outside.x = 2030.0
	var yard_ok := bot_gets_past(g, 2510.0, 3000)
	g = Sim.new()
	g.skip_to("ruins")
	var husk: Sim.Foe = null
	for f: Sim.Foe in g.foes:
		if f.kind == "husk" and absf(f.x - 2600.0) < 1.0:
			husk = f
	husk.x = 2640.0
	husk.enter("approach")
	g.iris.x = 2690.0
	var wall_ok := bot_gets_past(g, 2910.0, 3000)
	g = Sim.new("red")
	g.skip_to("trench")
	var beast: Sim.Foe = beasts_of(g)[1]  # left at the end of its ground, below the bank she has crossed
	beast.enter("approach")
	beast.awake = true
	beast.x = beast.hi
	beast.facing = 1
	g.iris.x = 1802.0
	g.iris.y = g.ground
	for f: Sim.Foe in g.foes:
		if f.kind == "thrower" and f.x < 2000.0:
			f.enter("dead")  # nothing else near to fight
	var bank_ok := bot_gets_past(g, 1900.0, 3000)
	g = Sim.new("red")
	g.skip_to("siege")
	g.iris.x = 2009.0
	g.iris.y = g.stand_y(2009.0)
	var behind_ok := bot_gets_past(g, 2180.0, 3000)
	g = Sim.new("red")
	g.skip_to("siege")
	g.iris.x = 2280.0  # just past the second thrower, which looks the other way
	g.iris.facing = 1
	var bot := Bot.new()
	for i in 30:
		var out := bot.decide(g)
		behind_ok = behind_ok and not out.get("left", false) and not out.get("light", false)
		g.step(out)
	check("the bot goes on past a foe it cannot reach (beyond the lock %s, the ruin wall %s, the bank %s, a thrower's back %s)" %
		[str(yard_ok), str(wall_ok), str(bank_ok), str(behind_ok)], yard_ok and wall_ok and bank_ok and behind_ok)

	# standing on a bolt thrower's middle it strikes as it stands, and does not turn back and forth
	var struck := 0
	var tries := 0
	for d: float in [-2.0, 0.0, 2.0]:
		for face: int in [-1, 1]:
			g = Sim.new("red")
			g.skip_to("siege")
			var thrower: Sim.Foe = null
			for f: Sim.Foe in g.foes:
				if f.kind == "thrower" and f.x > 2200.0:
					thrower = f
			g.iris.x = thrower.x + d
			g.iris.y = thrower.y
			g.iris.facing = face
			bot = Bot.new()
			for i in 300:
				var out := {}
				bot._press(g, thrower, out)
				g.step(out)
			tries += 1
			struck += 1 if thrower.hp < int(thrower.spec.hp) else 0
	check("standing on a thrower's middle the bot strikes it (%d of %d)" % [struck, tries], struck == tries)


# moves: the new moves' events it must use at least once ("riposte heavy" for a crush, "swing slide_cut"
# for a swing of that move, "under bolt" for a bolt going over a slide).
func play(stage: String, limit: int, order: Array, moves: Array = [], hits_ok := 0) -> void:
	var g := Sim.new(stage)
	var bot := Bot.new()
	var beats := {}
	var falls := 0
	var deaths := 0
	var lit := []
	var turns := 0
	var pressed_while_led := 0
	var faced := g.iris.facing
	while not g.done and g.frame < limit:
		var input := bot.decide(g)
		# between the flash and the kneel, and between the bearer's fall and the kneel
		var waiting: bool = g.iris.state == "free" and ((stage == "gray" and g.axe_x >= 0.0) \
			or (stage == "red" and g.bearer.state == "dead" and not g.has_red))
		if g.led and not input.is_empty():
			pressed_while_led += 1
		g.step(input)
		if waiting and g.iris.facing != faced:
			turns += 1
		faced = g.iris.facing
		for e: Dictionary in g.events:
			if not beats.has(e.type):
				beats[e.type] = g.frame
			falls += 1 if e.type == "fell" else 0
			deaths += 1 if e.type == "death" else 0
			if e.type == "lantern":
				lit.append([int(e.index), g.iris.x])
			if e.type == "riposte":
				beats["riposte heavy" if e.heavy else "riposte light"] = g.frame
			if e.type == "swing":
				beats["swing " + str(e.get("move", ""))] = g.frame
			if e.type == "under":
				beats["under " + str(e.by)] = g.frame
	print("      the bot, %s: %d frames (%.0f s), %d parries, %d hits taken, %d landed, %d falls, %d deaths" %
		[stage, g.frame, g.frame / 60.0, g.parries, g.taken, g.landed, falls, deaths])
	var in_order := true
	var last := 0
	for name: String in order:
		if not beats.has(name) or beats[name] < last:
			in_order = false
			print("      missing or out of order: ", name)
		else:
			last = beats[name]
	check("the bot finishes the %s stage with every beat in order, without falling or dying" % stage,
		g.done and in_order and falls == 0 and deaths == 0)
	var each_in_turn := lit.size() == g.lanterns.size() - 1
	for i in lit.size():
		each_in_turn = each_in_turn and lit[i][0] == i + 1 and absf(float(lit[i][1]) - float(g.lanterns[i + 1])) < 10.0  # a lunge covers 9 px a frame
	check("... lighting every lantern in turn, each as it passes it (%d of %d)" % [lit.size(), g.lanterns.size() - 1], each_in_turn)
	check("... and standing still while it waits to kneel (%d turns), with nothing pressed while it is led" % turns,
		turns <= 3 and pressed_while_led == 0)
	var unused := []
	for m: String in moves:
		if not beats.has(m):
			unused.append(m)
	check("... taking at most %d hits (%d taken) and using the new moves (never used: %s)" % [hits_ok, g.taken, str(unused)],
		g.taken <= hits_ok and unused.is_empty())


func mash() -> void:
	# mash the keys from every starting point: nothing may break, stick or leave the stage
	var known := ["free", "light", "heavy", "parry", "dodge", "hurt", "shove", "dead", "pickup", "take", "end", "sit", "sob", "guard",
		"slide", "slide_cut", "slide_spin", "airdash", "dash_cut", "dash_spin", "vault", "rising", "plunge", "plunge_end",
		"plunge_land", "riposte", "crush", "chop", "chop_fall", "chop_land"]
	var longest := {"light": 80, "heavy": 90, "parry": 40, "dodge": 30, "hurt": 40, "shove": 30, "dead": Sim.DEAD_FRAMES + 2,
		"pickup": Sim.PICKUP_FRAMES + 2, "take": Sim.TAKE_KNEEL + Sim.ABSORB_FRAMES + Sim.TAKE_RISE + 2,
		"guard": 40, "sit": Sim.SIT_FRAMES + 2, "sob": Sim.SOB_FRAMES + 2,
		"slide": 66, "slide_cut": 24, "slide_spin": 36, "airdash": 12, "dash_cut": 22, "dash_spin": 40, "vault": 12,
		"rising": 30, "plunge": 25, "plunge_end": 12, "plunge_land": 10, "riposte": 26, "crush": 40, "chop": 16,
		"chop_fall": 60, "chop_land": 24}
	var broken := ""
	var runs := 0
	var starts := [["gray", "rooftops"], ["gray", "field"], ["gray", "yard"], ["gray", "ruins"], ["gray", "court"], ["gray", "spark"],
		["red", ""], ["red", "trench"], ["red", "siege"], ["red", "tower"], ["red", "front"], ["red", "after"], ["home", ""], ["home", "court"], ["home", "yard"],
		["blue", ""], ["blue", "font"], ["blue", "twins"], ["blue", "well"], ["blue", "culvert"], ["blue", "step"],
		["blue", "stair"], ["blue", "weep"], ["blue", "cistern"], ["blue", "veil"], ["blue", "bearers"], ["blue", "choir"],
		["blue", "belfry"], ["blue", "undercroft"], ["blue", "altar"], ["purple", ""]]
	for start: Array in starts:
		for n in 5:
			seed(1000 + runs)
			runs += 1
			var g := Sim.new(start[0])
			g.skip_to(start[1])
			var keys_down := {}
			var in_state := 0
			var was := ""
			var led_for := 0
			for i in 4000:
				if i % 20 == 0:
					keys_down = {"left": randf() < 0.3, "right": randf() < 0.6, "up": randf() < 0.2, "down": randf() < 0.2}
				var input := keys_down.duplicate()
				for key: String in ["jump", "light", "heavy", "parry", "dodge", "red", "blue", "gray"]:
					input[key] = randf() < 0.06
				g.step(input)
				var p := g.iris
				in_state = in_state + 1 if p.state == was else 0
				was = p.state
				led_for = led_for + 1 if g.led else 0
				if not known.has(p.state):
					broken = "unknown state " + p.state
				elif led_for > Sim.LEAD_FRAMES + 2 or (g.led and p.state != "free"):
					broken = "led for %d frames, in state %s" % [led_for, p.state]
				elif longest.has(p.state) and in_state > int(longest[p.state]):
					broken = "stuck in " + p.state
				elif is_nan(p.x) or is_nan(p.y) or p.x < 0.0 or p.x > g.width or p.y > g.ground + 80.0 or p.y < float(Sim.level(g.stage).top) - 50.0:
					broken = "left the stage at %.0f, %.0f" % [p.x, p.y]
				elif p.hp < 0 or p.hp > Sim.MAX_HP:
					broken = "health %d" % p.hp
				elif g.locked.x >= 0.0 and (p.x < g.locked.x - 0.01 or p.x > g.locked.y + 0.01):
					broken = "escaped a locked fight"
				for f: Sim.Foe in g.foes:
					if g._beside_her(f) or f.state == "intro_come" or f.state == "intro_sling":
						# Sable in the village goes where Iris goes, roofs and all, but never off the stage
						if is_nan(f.x) or f.x < 0.0 or f.x > g.width or f.y > g.ground + 0.01 or f.y < float(Sim.level(g.stage).top) - 50.0:
							broken = "Sable left the stage at %.0f, %.0f" % [f.x, f.y]
					elif f.state != "dead" and f.state != "gone" and (f.x < f.lo - 0.5 or f.x > f.hi + 0.5 or is_nan(f.x)):
						broken = "%s left its ground at %.0f (%.0f..%.0f)" % [f.kind, f.x, f.lo, f.hi]
				if broken != "":
					broken += " (%s %s, run %d, frame %d)" % [start[0], start[1], n, i]
					break
			if broken != "":
				break
		if broken != "":
			break
	check("%d runs of mashed keys from every part of both stages: %s" % [runs, "nothing breaks" if broken == "" else broken],
		broken == "")


# ---------------------------------------------------------------- the new moves: a clear stretch to try them on

# Gray Hollow with every husk gone, the village over, and every house, wall and ledge taken out of
# the way: flat ground from the lake to the arena, Iris at x (the moves were tried on the old,
# shorter field at 600 to 1080; the village has houses there now).
func flat(x := 640.0) -> Sim:
	var g := Sim.new()
	g.skip_to("yard")
	g.lit = 1
	for f: Sim.Foe in g.foes:
		if f.kind == "husk":
			f.enter("dead")
			f.t = 999
	g.blocks.clear()
	g.solids.clear()
	g.smooth.clear()
	g.hanging.clear()
	g.platforms.clear()
	g.iris.x = x
	g.iris.y = g.ground
	return g


# Iris in the air at (x, y), still, facing right.
func aloft(g: Sim, x: float, y: float) -> void:
	g.iris.x = x
	g.iris.y = y
	g.iris.vy = 0.0
	g.iris.vx = 0.0
	g.iris.on_ground = false
	g.iris.jumps = 1
	g.iris.facing = 1


# Steps until the state is not `state` (or `limit` frames); returns how many steps that took.
func until_not(g: Sim, state: String, input: Dictionary = {}, limit := 200) -> int:
	var n := 0
	while g.iris.state == state and n < limit:
		g.step(input)
		n += 1
	return n


# Steps until an event of a kind is seen (or `limit` frames); returns the step count, or -1.
func until_event(g: Sim, kind: String, input: Dictionary = {}, limit := 200) -> int:
	for i in limit:
		g.step(input)
		if saw(g, kind):
			return i + 1
	return -1


func momentum_tests() -> void:
	# 1. from a stand: 2.3 a frame at first, 2.9 after a second, and full_speed once
	var g := flat(640.0)
	var x0 := g.iris.x
	g.step({"right": true})
	var first := g.iris.x - x0
	var fulls := 1 if saw(g, "full_speed") else 0
	var full_at := -1
	for i in 70:
		g.step({"right": true})
		if saw(g, "full_speed"):
			fulls += 1
			full_at = i + 2
	x0 = g.iris.x
	g.step({"right": true})
	var top := g.iris.x - x0
	check("momentum: running starts at %.2f a frame, is %.2f after a second (full speed on frame %d), and full_speed fires once" % [first, top, full_at],
		absf(first - Sim.RUN_SPEED) < 0.01 and absf(top - Sim.RUN_TOP) < 0.01 and fulls == 1 and absf(full_at - 60) <= 1)

	# 2. lost to standing still more than the grace, to turning, to a wall
	var kept := []
	for still in [5, 7]:
		g = flat(640.0)
		g.iris.momentum = 1.0
		run(g, still)
		g.step({"right": true})
		kept.append(g.iris.momentum > 0.9)
	g = flat(640.0)
	g.iris.momentum = 1.0
	g.step({"left": true})
	var turned := g.iris.momentum
	g = Sim.new()
	g.skip_to("ruins")
	var wall: Rect2 = g.solids[10]
	g.iris.x = wall.position.x - 20.0
	g.iris.momentum = 1.0
	run(g, 12, {"right": true})
	check("momentum is kept over 5 still frames and lost over 7 (%s), lost by turning (%.2f, one frame's running since) and by a wall (%.2f)" % [str(kept), turned, g.iris.momentum],
		kept == [true, false] and turned < 0.02 and g.iris.momentum == 0.0 and g.iris.x < wall.position.x)

	# 3. kept through a jump, and through a wall kick if she holds the way she kicked
	g = flat(640.0)
	g.iris.momentum = 1.0
	g.step({"right": true, "jump": true})
	var landed_at := until_event(g, "land", {"right": true})
	x0 = g.iris.x
	g.step({"right": true})
	var after_jump := g.iris.x - x0
	g = Sim.new()
	var tower: Rect2 = g.solids[6]
	g.iris.x = tower.position.x - Sim.HALF - 1.0
	g.iris.y = 40.0
	g.iris.on_ground = false
	g.iris.vy = 2.0
	g.iris.momentum = 1.0
	run(g, 6, {"right": true})
	g.step({"right": true, "jump": true})
	run(g, 20, {"left": true})
	check("momentum is kept through a jump (she lands running at %.2f) and through a wall kick held the way she kicked (%.2f)" % [after_jump, g.iris.momentum],
		landed_at > 0 and absf(after_jump - Sim.RUN_TOP) < 0.01 and g.iris.momentum == 1.0)


func slide_tests() -> void:
	# 4. Shift on the ground: back with nothing held, the slide with a direction, the hop by a wall
	var what := []
	for keys: Dictionary in [{}, {"up": true}, {"down": true}, {"right": true}, {"left": true}]:
		var g := flat(640.0)
		g.iris.facing = 1
		var input := keys.duplicate()
		input["dodge"] = true
		g.step(input)
		what.append("%s %d %d" % [g.iris.state, g.iris.facing, g.iris.dodge_dir if g.iris.state == "dodge" else 0])
	var g := Sim.new()
	g.skip_to("ruins")
	var wall: Rect2 = g.solids[10]
	g.iris.x = wall.position.x - Sim.HALF - 6.0
	g.step({"dodge": true, "right": true})
	what.append(g.iris.state)
	check("Shift: alone, or with up or down, the hop back; with a direction the slide that way (turning her); beside a wall the hop (%s)" % str(what),
		what == ["dodge 1 -1", "dodge 1 -1", "dodge 1 -1", "slide 1 0", "slide -1 0", "dodge"])

	# 5. how far a slide goes, and that slides never beat running
	var dist := []
	for m: float in [0.0, 1.0]:
		g = flat(640.0)
		g.iris.momentum = m
		var x0 := g.iris.x
		g.step({"dodge": true, "right": true})
		var n := until_not(g, "slide", {"right": true})
		dist.append(g.iris.x - x0)
		dist.append(n + 1)
	var ends_running := g.iris.state == "free" and g.iris.momentum == 1.0 and absf(g.iris.vx - Sim.RUN_TOP) < 0.01
	g = flat(640.0)
	var x1 := g.iris.x
	for i in 3 * (24 + 8):
		g.step({"right": true, "dodge": g.iris.state == "free" and g.iris.dodge_cooldown == 0})
	var by_slides := g.iris.x - x1
	g = flat(640.0)
	run(g, 3 * (24 + 8), {"right": true})
	var by_running := g.iris.x - x1
	check("a slide covers %.1f px from a stand and %.1f at full speed (%d and %d frames), ends running, and slides never beat running (%.1f against %.1f)" % [dist[0], dist[2], dist[1], dist[3], by_slides, by_running],
		dist[0] >= 52.0 and dist[0] <= 56.0 and dist[2] >= 67.0 and dist[2] <= 71.0 and ends_running and by_slides <= by_running)

	# 6. a bolt at a thrower's height goes over her on slide frames 2 to 20, and not standing
	var over := []
	for k in range(2, 21):
		g = flat(640.0)
		g.iris.safe = 0
		g.step({"dodge": true, "right": true})
		while g.iris.t < k:
			g.step()
		var bolt := Sim.Bolt.new()
		bolt.x = g.iris.x + 8.0
		bolt.y = g.ground - 26.0
		bolt.vx = -5.2
		bolt.from_x = bolt.x
		g.bolts.append(bolt)
		g.step()
		if saw(g, "under") and g.taken == 0:
			over.append(k)
	g = flat(640.0)
	var standing := Sim.Bolt.new()
	standing.x = g.iris.x + 3.0
	standing.y = g.ground - 26.0
	standing.vx = -5.2
	standing.from_x = standing.x
	g.bolts.append(standing)
	g.step()
	check("a bolt passes over a slide on frames 2 to 20 (%d of 19), and strikes her standing" % over.size(),
		over == range(2, 21) and g.taken == 1)

	# 7. the bearer's thrust passes over a slide and she cuts it as it draws back; the cloth does not
	var pair := facing("bearer", 80.0)
	g = pair[0]
	var b: Sim.Foe = pair[1]
	g.front_on = true
	b.facing = -1
	b.enter("thrust_windup")
	b.t = int(b.spec.thrust_windup) - 3
	g.iris.facing = 1
	g.step({"dodge": true, "right": true})
	var under := false
	var cut := false
	for i in 60:
		var input := {}
		if b.state == "thrust_recover" and g.iris.state == "free":
			input["light"] = true
		g.step(input)
		under = under or (saw(g, "under") and event(g, "under").by == "thrust")
		cut = cut or (saw(g, "hit") and event(g, "hit").foe == "bearer")
	var thrust_ok := under and cut and g.taken == 0
	pair = facing("bearer", 40.0)
	g = pair[0]
	b = pair[1]
	g.front_on = true
	b.facing = -1
	b.enter("sweep")
	g.iris.enter("slide")
	g.iris.t = 16
	g.iris.facing = 1
	run(g, 12)
	check("the bearer's thrust passes over a slide (under) and she cuts it as it draws back; the cloth still catches a slide",
		thrust_ok and g.taken == 1)

	# 8. a husk's blow on slide frame 6 or 14 misses; on 16 it lands
	var missed := []
	for k: int in [6, 14, 16]:
		g = Sim.new()
		g.lit = 1
		var husk: Sim.Foe = g.foes[0]
		g.iris.x = husk.x - 20.0
		husk.facing = -1
		g.iris.enter("slide")
		g.iris.t = k
		g.iris.facing = 1
		blow_in(husk, 0)
		g.step()
		if g.taken == 0:
			missed.append(k)
	check("a husk's blow on slide frames 6 and 14 misses, and on 16 it lands (missed on %s)" % str(missed), missed == [6, 14])

	# 9. the slide jump: on frame 4 it carries the slide's extra speed; pressed on frame 0 it comes out on 2
	g = flat(640.0)
	g.step({"dodge": true, "right": true})
	run(g, 3, {"right": true})
	g.step({"right": true, "jump": true})
	var jumped: bool = saw(g, "jump") and event(g, "jump").wall == false and event(g, "jump").air == false
	var took_off := g.iris.x
	until_event(g, "land", {"right": true})
	var slide_jump := g.iris.x - took_off
	g = flat(took_off)
	g.step({"right": true, "jump": true})
	until_event(g, "land", {"right": true})
	var run_jump := g.iris.x - took_off
	g = flat(640.0)
	g.step({"dodge": true, "right": true, "jump": true})
	var jump_frame := -1
	for i in 6:
		g.step({"right": true})
		if saw(g, "jump"):
			jump_frame = i + 1
			break
	check("a slide jump on frame 4 goes %.1f px, %.1f more than a run jump from there; pressed on frame 0 it comes out on frame %d" % [slide_jump, slide_jump - run_jump, jump_frame],
		jumped and slide_jump - run_jump >= 10.0 and jump_frame == 2)

	# 10. its endings: off a roof's edge, into a wall, at a pit's lip
	g = Sim.new()
	var roof: Rect2 = g.solids[9]  # the house at 1000, with open ground to its right
	g.iris.x = roof.end.x - 16.0  # she goes off it in the slide's first frames, while it is fastest
	g.iris.y = roof.position.y
	g.iris.momentum = 1.0
	g.step({"dodge": true, "right": true})
	var off := until_event(g, "slide_end", {"right": true})
	var edge: bool = event(g, "slide_end").why == "edge" and not g.iris.on_ground and g.iris.carry > 0.0 and g.iris.coyote > 0
	g.step({"right": true, "jump": true})
	edge = edge and off > 0 and saw(g, "jump") and event(g, "jump").air == false
	g = Sim.new()
	g.skip_to("ruins")
	wall = g.solids[10]
	g.iris.x = wall.position.x - 40.0
	g.iris.momentum = 1.0
	g.step({"dodge": true, "right": true})
	until_event(g, "slide_end", {"right": true})
	var walled: bool = event(g, "slide_end").why == "wall" and g.iris.momentum == 0.0 and g.iris.state == "free"
	g = Sim.new()
	g.skip_to("ruins")
	var lip := float(g.pits[0][0])
	g.iris.x = lip - 40.0
	g.iris.momentum = 1.0
	g.step({"dodge": true, "right": true})
	for i in 40:
		g.step({"right": g.iris.state == "slide"})  # she lets go once it has stopped her
		if saw(g, "slide_end"):
			break
	var at_lip: bool = event(g, "slide_end").why == "lip" and g.iris.on_ground and g.iris.x < lip and g.iris.x > lip - 2.0 \
		and g.iris.momentum == 1.0
	run(g, 30)
	at_lip = at_lip and g.iris.y == g.ground and g.iris.x < lip
	g = Sim.new()
	g.skip_to("ruins")
	for f: Sim.Foe in g.foes:
		if f.kind == "husk":
			f.enter("dead")
			f.t = 999
	g.iris.x = lip - 20.0 - 2.0 * (Sim.RUN_SPEED + Sim.SLIDE.boost)
	g.step({"dodge": true, "right": true})
	g.step({"right": true})
	g.step({"right": true, "jump": true})
	var fell := false
	for i in 80:
		g.step({"right": true})
		fell = fell or saw(g, "fell")
	check("a slide ends: off a roof into the air with the ground jump and its speed (%s), at a wall with the speed lost (%s), at the pit's lip standing (%s), and a slide jump 20 px short clears the pit (%s)" % [str(edge), str(walled), str(at_lip), str(not fell)],
		edge and walled and at_lip and not fell and g.iris.x > float(g.pits[0][1]))

	# 11. a made-up low block, 22 px off the floor: it stops her standing, a slide passes under it
	g = flat(640.0)
	g.add_block(760.0, g.ground - 40.0, 40.0, g.ground - 22.0)
	run(g, 80, {"right": true})
	var stopped := g.iris.x <= 760.0 - Sim.HALF + 0.01
	g = flat(730.0)
	g.add_block(760.0, g.ground - 40.0, 40.0, g.ground - 22.0)
	g.step({"dodge": true, "right": true})
	var never_inside := true
	for i in 60:
		g.step({"right": true})
		never_inside = never_inside and g._fits(g.iris.x, g.iris.y, Sim.height(g.iris))
	var passed := g.iris.x > 800.0 + Sim.HALF
	# a slide that would stand up under it glides on until she fits
	g = flat(700.0)
	g.add_block(760.0, g.ground - 40.0, 40.0, g.ground - 22.0)
	g.iris.x = 775.0
	g.iris.enter("slide")
	g.iris.t = 19
	g.iris.facing = 1
	var glided := true
	while g.iris.state == "slide":
		g.step()
		glided = glided and g._fits(g.iris.x, g.iris.y, Sim.height(g.iris))
		if g.iris.t > int(Sim.SLIDE.low_to) and g.iris.state == "slide":
			glided = glided and g.iris.x >= 800.0 + Sim.HALF
	glided = glided and g.iris.x >= 800.0 + Sim.HALF
	# J under it waits until she can stand
	g = flat(700.0)
	g.add_block(760.0, g.ground - 40.0, 40.0, g.ground - 22.0)
	g.iris.x = 770.0
	g.iris.enter("slide")
	g.iris.t = 10
	g.iris.facing = 1
	g.step({"light": true})
	var cut_x := -1.0
	for i in 40:
		g.step()
		if g.iris.state == "slide_cut" and cut_x < 0.0:
			cut_x = g.iris.x
	var waited := cut_x >= 800.0 + Sim.HALF - 3.5
	# a higher one (60 px up): jumping into its underside stops her head there, and does not push her aside
	g = flat(700.0)
	g.add_block(690.0, g.ground - 80.0, 40.0, g.ground - 60.0)
	g.step({"jump": true})
	var bumped := false
	for i in 10:
		g.step()
		if g.iris.vy == 0.0 and not g.iris.on_ground and absf(g.iris.y - (g.ground - 60.0 + Sim.TALL)) < 0.01:
			bumped = true
	check("a low block stops her standing (%s), a slide passes under it (%s), a slide ending under it glides on until she fits (%s), J under it waits (%s), a jump into a block's underside stops her head (%s) and not her x (%.1f)" % [str(stopped), str(passed and never_inside), str(glided), str(waited), str(bumped), g.iris.x],
		stopped and passed and never_inside and glided and waited and bumped and g.iris.x == 700.0)


func dash_tests() -> void:
	# 12. the eight ways, by the table, with gravity off; and the pad's sectors
	var wrong := []
	var ways := {Vector2i(1, 0): Vector2(50, 0), Vector2i(-1, 0): Vector2(-50, 0), Vector2i(0, -1): Vector2(0, -40),
		Vector2i(0, 1): Vector2(0, 50), Vector2i(1, -1): Vector2(35, -28), Vector2i(-1, -1): Vector2(-35, -28),
		Vector2i(1, 1): Vector2(35, 35), Vector2i(-1, 1): Vector2(-35, 35)}
	for d: Vector2i in ways:
		var g := flat(800.0)
		aloft(g, 800.0, 40.0)
		var input := {"dodge": true, "right": d.x > 0, "left": d.x < 0, "up": d.y < 0, "down": d.y > 0}
		g.step(input)
		run(g, 9)
		var moved := Vector2(g.iris.x - 800.0, g.iris.y - 40.0)
		if g.iris.state != "free" or moved.distance_to(ways[d]) > 1.0:
			wrong.append("%s went %s" % [str(d), str(moved)])
	var flat22 := Sim.aim_of(Vector2.from_angle(deg_to_rad(-22.0)))
	var diag23 := Sim.aim_of(Vector2.from_angle(deg_to_rad(-23.0)))
	var g := flat(800.0)
	aloft(g, 800.0, 40.0)
	g.step({"dodge": true, "aim": diag23})
	run(g, 9)
	var aimed := Vector2(g.iris.x - 800.0, g.iris.y - 40.0)
	check("the air dash goes the table's way in each of the eight directions (wrong: %s); a stick 22 degrees up is sideways %s, 23 a diagonal %s (went %s)" % [str(wrong), str(flat22), str(diag23), str(aimed)],
		wrong.is_empty() and flat22 == Vector2i(1, 0) and diag23 == Vector2i(1, -1) and aimed.distance_to(Vector2(35, -28)) <= 1.0)

	# 13. one dash a time off the ground, given back by landing, a wall or a parry in the air
	g = flat(800.0)
	aloft(g, 800.0, 40.0)
	g.step({"dodge": true, "right": true})
	run(g, 10)
	g.step({"dodge": true, "right": true})
	var second := g.iris.state == "airdash"
	until_event(g, "land")
	var back_on_land := g.iris.dash_ready
	g = Sim.new()
	var tower: Rect2 = g.solids[6]
	aloft(g, tower.position.x - Sim.HALF - 1.0, 40.0)
	g.iris.dash_ready = false
	g.iris.vy = 2.0
	g.step({"right": true})
	var by_wall: bool = g.iris.dash_ready and saw(g, "dash_refresh") and event(g, "dash_refresh").by == "wall"
	g = about_to_be_hit()
	g.iris.y = g.ground - 20.0
	g.iris.on_ground = false
	g.iris.dash_ready = false
	g.sable.y = g.ground
	g.step({"parry": true})
	var by_parry := false
	for i in 3:
		g.step()
		by_parry = by_parry or (saw(g, "dash_refresh") and event(g, "dash_refresh").by == "parry")
	by_parry = by_parry and g.parries == 1
	g = Sim.new()
	g.lit = 1
	var husk: Sim.Foe = g.foes[0]
	husk.enter("stagger")
	husk.t = -500
	aloft(g, husk.x, husk.y - 60.0)
	g.iris.dash_ready = false
	g.step({"down": true, "light": true})
	var bounced := until_event(g, "bounce", {"down": true}) > 0
	var not_by_bounce := bounced and not g.iris.dash_ready
	g = flat(800.0)
	g.step({"dodge": true})  # a hop: its cooldown is left over in the air
	until_not(g, "dodge")
	g.step({"jump": true})
	g.step({"dodge": true, "right": true})
	var despite_cooldown := g.iris.state == "airdash"
	check("one air dash a time off the ground (a second: %s); back on landing %s, on a wall %s, on a parry in the air %s, not on a bounce %s; a hop's cooldown does not stop it %s" % [str(second), str(back_on_land), str(by_wall), str(by_parry), str(not_by_bounce), str(despite_cooldown)],
		not second and back_on_land and by_wall and by_parry and not_by_bounce and despite_cooldown)

	# 14. with nothing held, or back held, it goes back and keeps her facing; just past a pit's lip it never carries her in
	var kept_facing := []
	for keys: Dictionary in [{}, {"left": true}]:
		g = flat(800.0)
		aloft(g, 800.0, 40.0)
		var input := keys.duplicate()
		input["dodge"] = true
		g.step(input)
		run(g, 9)
		kept_facing.append(g.iris.facing == 1 and g.iris.x < 760.0)
	var back_in := []
	for up: float in [6.0, 26.0, 40.0]:
		for keys: Dictionary in [{}, {"left": true}]:
			g = Sim.new()
			g.skip_to("ruins")
			for f: Sim.Foe in g.foes:
				if f.kind == "husk":
					f.enter("dead")
					f.t = 999
			aloft(g, float(g.pits[0][1]) + 3.0, g.ground - up)
			var input := keys.duplicate()
			input["dodge"] = true
			g.step(input)
			var dashed := g.iris.state == "airdash" and g.iris.dash_dir.x == -1
			var fell := false
			for i in 80:
				g.step()
				fell = fell or saw(g, "fell")
			if fell or not dashed:
				back_in.append("%.0f up %s" % [up, str(keys)])
	check("a dash with nothing held or back held goes back and keeps her facing (%s); begun just past a pit's lip it never carries her in (in at: %s)" % [str(kept_facing), str(back_in)],
		kept_facing == [true, true] and back_in.is_empty())

	# 15. a husk's blow on dash frame 3 misses, on frame 8 it lands
	var missed := []
	for k: int in [3, 8]:
		g = Sim.new()
		g.lit = 1
		husk = g.foes[0]
		husk.facing = -1
		aloft(g, husk.x - 20.0, husk.y - 4.0)
		g.iris.enter("airdash")
		g.iris.dash_v = Vector2.ZERO
		g.iris.t = k
		blow_in(husk, 0)
		g.step()
		if g.taken == 0:
			missed.append(k)
	check("a husk's blow on dash frame 3 misses, on frame 8 it lands (missed on %s)" % str(missed), missed == [3])


func vault_tests() -> void:
	# 16. a made-up wall 60 px tall: one running jump at it vaults; 75 px is a cling
	var results := []
	for tall: float in [60.0, 75.0]:
		var g := flat(640.0)
		g.add_block(760.0, g.ground - tall, 60.0, g.ground, "wall")
		g.iris.x = 700.0
		g.iris.momentum = 1.0
		var vaulted := -1
		var clung := false
		var stood := -1
		for i in 90:
			g.step({"right": true, "jump": g.iris.x > 740.0 and g.iris.on_ground and vaulted < 0})
			if saw(g, "vault"):
				vaulted = g.frame
			clung = clung or g.iris.cling != 0
			if vaulted > 0 and stood < 0 and g.iris.state == "free":
				stood = g.frame
				break
		var x0 := g.iris.x
		g.step({"right": true})
		results.append([vaulted > 0, clung, stood - vaulted + 1, g.iris.y == g.ground - tall, snappedf(g.iris.x - x0, 0.01)])
	check("one running jump at a 60 px wall vaults it and she stands on top in 10 frames running on at full speed; at 75 px she clings (%s)" % str(results),
		results[0][0] and not results[0][1] and results[0][2] == 10 and results[0][3] and absf(results[0][4] - Sim.RUN_TOP) < 0.01
		and not results[1][0] and results[1][1])

	# 17. not on the gate, and not while still rising fast
	var g := flat(640.0)
	g.add_block(760.0, g.ground - 60.0, 60.0, g.ground, "gate")
	g.iris.x = 700.0
	var on_gate := false
	for i in 90:
		g.step({"right": true, "jump": g.iris.x > 740.0 and g.iris.on_ground})
		on_gate = on_gate or saw(g, "vault")
	g = flat(640.0)
	g.add_block(760.0, g.ground - 40.0, 60.0, g.ground, "wall")
	g.iris.x = 760.0 - Sim.HALF
	var rising_fast := false
	var landed_on := false
	g.step({"right": true, "jump": true})
	for i in 60:
		g.step({"right": true})
		rising_fast = rising_fast or saw(g, "vault")
		landed_on = landed_on or (g.iris.on_ground and g.iris.y == g.ground - 40.0)
	check("no vault on the gate (%s), nor while she is still rising fast: she rises past the top and lands on it (%s)" % [str(on_gate), str(landed_on)],
		not on_gate and not rising_fast and landed_on)

	# 18. under a ledge, a jump that comes up 10 px short vaults onto it with a direction or up held
	var onto := []
	for keys: Dictionary in [{"up": true}, {"right": true}, {}, {"up": true, "lifted": true}]:
		g = Sim.new()
		g.skip_to("ruins")
		for f: Sim.Foe in g.foes:
			if f.kind == "husk":
				f.enter("dead")
				f.t = 999
		var ledge: Rect2 = g.platforms[2]
		g.iris.x = ledge.position.x + 2.0
		if keys.has("lifted"):
			var h: Sim.Foe = g.foes[4]
			h.enter("launched")
			h.x = g.iris.x + 40.0
			h.vy = -3.0
			h.y = g.ground - 20.0
		var input := keys.duplicate()
		input.erase("lifted")
		var held := input.duplicate()
		input["jump"] = true
		g.step(input)
		var vaulted := false
		for i in 60:
			g.step(held if not vaulted else {})
			vaulted = vaulted or saw(g, "vault")
		onto.append(vaulted and g.iris.y == ledge.position.y and g.iris.on_ground)
	check("under a ledge a jump 10 px short vaults onto it holding up or a direction, not with nothing held, nor with a lifted husk near (%s)" % str(onto),
		onto == [true, true, false, false])

	# 19. the real walls: the bell tower from the 760 roof, and the Red Kingdom's tall palisade
	g = Sim.new()
	var tower: Rect2 = g.solids[6]
	var house: Rect2 = g.solids[7]
	g.iris.x = tower.end.x + Sim.HALF + 4.0
	g.iris.y = house.position.y
	g.iris.facing = -1
	var first := -1
	var tower_vault := false
	for i in 80:
		# the second jump at the top of the first: together they rise 98 px, and the tower is 100
		g.step({"left": not tower_vault, "jump": i == 0 or (g.iris.jumps == 1 and g.iris.vy > -0.5 and not g.iris.on_ground)})
		tower_vault = tower_vault or saw(g, "vault")
	tower_vault = tower_vault and g.iris.y == tower.position.y
	g = Sim.new("red")
	g.skip_to("siege")
	for f: Sim.Foe in g.foes:
		f.enter("dead")
		f.t = 999
	var pal := Rect2()
	for block: Dictionary in g.blocks:
		if block.kind == "palisade" and (block.rect as Rect2).size.y > 60.0 and pal.size.x == 0.0:
			pal = block.rect
	g.iris.x = pal.position.x - Sim.HALF
	g.iris.y = g.ground
	first = -1
	var pal_vault := false
	for i in 80:
		var input := {"right": true}
		if first < 0:
			input["jump"] = true
			first = g.frame + 1
		elif g.frame + 1 - first == 9:
			input["jump"] = true
		g.step(input)
		pal_vault = pal_vault or saw(g, "vault")
	check("two jumps from the 336 roof at the bell tower end in a vault onto it (%s), and the early second jump at the palisade vaults (%s)" % [str(tower_vault), str(pal_vault)],
		tower_vault and pal_vault)


# A field husk walking up to her, poise spent, `gap` px in front of her.
func husk_near(gap := 24.0) -> Array:
	var g := Sim.new()
	g.lit = 1
	var husk: Sim.Foe = g.foes[0]
	g.iris.x = husk.x - gap
	g.iris.facing = 1
	husk.awake = true
	husk.facing = -1
	husk.enter("approach")
	husk.t = 0
	husk.poise = 0
	return [g, husk]


# A husk that will not cut back: reeling for ever, with health to spare.
func husk_post(gap := 24.0) -> Array:
	var pair := husk_near(gap)
	var husk: Sim.Foe = pair[1]
	husk.enter("stagger")
	husk.t = -9999
	husk.hp = 99
	return pair


func rising_tests() -> void:
	# 20. up + J lifts a husk walking up; it lies downed when it comes down, then gets up and rests
	var pair := husk_near(24.0)
	var g: Sim = pair[0]
	var husk: Sim.Foe = pair[1]
	g.step({"up": true, "light": true})
	var launched := -1
	var top := husk.y
	var struck_back := false
	var downed_for := 0
	var got_up := -1
	var wound := -1
	for i in 200:
		g.step()
		if saw(g, "launch"):
			launched = g.frame
		top = minf(top, husk.y)
		if husk.state == "launched":
			struck_back = struck_back or husk.state == "windup" or husk.state == "strike"
		if husk.state == "downed":
			downed_for += 1
		if got_up < 0 and launched > 0 and husk.state == "approach":
			got_up = g.frame
		if got_up > 0 and husk.state == "windup" and wound < 0:
			wound = g.frame
			break
	var rise := g.ground - top
	var rested := wound - got_up
	# a second up + J right after it is up only damages it
	pair = husk_near(24.0)
	g = pair[0]
	husk = pair[1]
	husk.poise = int(husk.spec.poise)
	var hp0 := husk.hp
	g.step({"up": true, "light": true})
	run(g, 12)
	check("up + J lifts a husk walking up %.0f px; it never winds up in the air, lies downed %d frames, then rests %d frames before it winds up; with its poise back it only takes the cut" % [rise, downed_for, rested],
		launched > 0 and rise >= 40.0 and not struck_back and downed_for == Sim.DOWNED and rested > int(Sim.FOES.husk.rest)
		and husk.state == "approach" and husk.hp == hp0 - 1)

	# 21. it does not lift a husk winding up, and the blow lands CUE frames after its glint
	pair = husk_near(24.0)
	g = pair[0]
	husk = pair[1]
	husk.enter("approach")
	husk.t = 999
	var glint_at := -1
	var blow_at := -1
	var lifted := false
	for i in 120:
		var input := {}
		if husk.state == "windup" and husk.t == 20:
			input = {"up": true, "light": true}
		g.step(input)
		lifted = lifted or saw(g, "launch")
		if saw(g, "glint") and glint_at < 0:
			glint_at = g.frame
		if saw(g, "hurt") and blow_at < 0:
			blow_at = g.frame
	check("up + J does not lift a husk winding up, and its blow lands %d frames after its glint (got %d)" % [Sim.CUE, blow_at - glint_at],
		not lifted and blow_at - glint_at == Sim.CUE)

	# 22. nothing else is lifted; the keeper and the bearer glance unless they reel
	var stayed := []
	for kind: String in ["sable", "keeper", "beast", "thrower", "bearer"]:
		for reeling: bool in [false, true]:
			var f: Sim.Foe
			if kind == "sable":
				g = Sim.new()
				g.training = "on"
				g.training_parries = -99
				f = g.sable
				g.iris.x = f.x - 24.0
			elif kind == "keeper":
				g = Sim.new()
				g.skip_to("court")
				g.court_on = true
				f = g.keeper
				g.iris.x = f.x - 24.0
			else:
				var p2 := facing(kind, 24.0 + float(Sim.FOES[kind].get("girth", 0.0)))
				g = p2[0]
				f = p2[1]
				g.front_on = true
			f.facing = -1
			f.enter("stagger" if reeling else "approach")
			f.t = -9999
			g.iris.safe = 9999
			g.iris.facing = 1
			g.step({"up": true, "light": true})
			var hit := false
			var glanced := false
			for i in 40:
				g.step()
				hit = hit or saw(g, "hit")
				glanced = glanced or saw(g, "glance")
			var ok: bool = f.y == g.stand_y(f.x) and f.state != "launched" and (hit or glanced)
			if kind == "keeper" or kind == "bearer":
				ok = ok and hit == reeling and glanced != reeling
			if ok:
				stayed.append("%s%s" % [kind, " reeling" if reeling else ""])
	check("up + J lifts nothing but husks, and the keeper and the bearer glance unless they reel (%d of 10 right)" % stayed.size(), stayed.size() == 10)

	# 23. a husk killed in the air falls to its floor; one in the air when she dies stands idle after
	pair = husk_near(24.0)
	g = pair[0]
	husk = pair[1]
	husk.hp = 1
	husk.enter("launched")
	husk.vy = -2.0
	husk.y = g.ground - 30.0
	g.iris.y = g.ground - 30.0
	g.iris.on_ground = false
	g.iris.x = husk.x - 20.0
	g.step({"light": true})
	run(g, 60)
	var fell := husk.state == "dead" and husk.y == g.ground
	pair = husk_near(24.0)
	g = pair[0]
	husk = pair[1]
	husk.enter("launched")
	husk.vy = -5.0
	husk.y = g.ground - 30.0
	g.iris.hp = 1
	g._hurt(1, 0.0, Vector2(g.iris.x, g.iris.y), "husk")
	for i in Sim.DEAD_FRAMES + 2:
		g.step()
		if saw(g, "respawn"):
			break
	check("a husk killed in the air falls to its floor (%s); one up when she dies stands idle on its floor after (%s %.0f)" % [str(fell), husk.state, husk.y],
		fell and husk.state == "idle" and husk.y == g.ground and husk.vy == 0.0)


func air_tests() -> void:
	# 24. three air cuts that land each hold her; ones that miss do not; a fourth waits for the ground
	var pair := husk_post(20.0)
	var g: Sim = pair[0]
	var husk: Sim.Foe = pair[1]
	aloft(g, husk.x - 20.0, g.ground - 24.0)
	var holds := []
	var still_frames := 0
	var moved_held := 0
	var last_y := g.iris.y
	for i in 70:
		var held_before := g.iris.hang > 0
		g.step({"light": i % 4 == 0 and g.iris.air_cuts < 3})
		if saw(g, "hang"):
			holds.append(g.iris.hang)
		if held_before:
			if absf(g.iris.y - last_y) < 0.001 and g.iris.vy == 0.0:
				still_frames += 1
			else:
				moved_held += 1
		last_y = g.iris.y
	g = flat(800.0)
	aloft(g, 800.0, -60.0)
	var miss_held := false
	var cuts_before_ground := 0
	for i in 80:
		g.step({"light": i % 4 == 0})
		miss_held = miss_held or saw(g, "hang")
		if g.iris.state == "light" and g.iris.t == 1 and not g.iris.on_ground:
			cuts_before_ground += 1
		if g.iris.on_ground:
			break
	var fourth := cuts_before_ground > 3
	pair = husk_post(20.0)
	g = pair[0]
	husk = pair[1]
	aloft(g, husk.x - 20.0, g.ground - 24.0)
	g.step({"light": true})
	for i in 8:
		if g.iris.hang > 0:
			break
		g.step()
	var other: Sim.Foe = g.foes[1]
	other.x = g.iris.x + 20.0
	other.y = husk.y
	other.facing = -1
	blow_in(other, 0)
	g.step()
	check("three landed air cuts hold her %d times (%s frames each, %d still frames, %d moved while held); misses never hold; a fourth J waits (%d cuts); a blow ends a hold (%s, hang %d)" % [holds.size(), str(holds), still_frames, moved_held, cuts_before_ground, g.iris.state, g.iris.hang],
		holds == [Sim.AIR_HANG, Sim.AIR_HANG, Sim.AIR_HANG] and still_frames >= 20 and moved_held == 0 and not miss_held and not fourth and cuts_before_ground == 3
		and g.iris.state == "hurt" and g.iris.hang == 0)

	# 25. landing in an air cut's recovery ends it; a dash cut landing in startup goes on, in recovery ends
	g = flat(800.0)
	aloft(g, 800.0, g.ground - 0.5)
	g.iris.vy = 0.5
	g._start_light(0)
	g.iris.t = 8  # recovery
	g.step()
	var ended := g.iris.state == "free" and g.iris.on_ground
	g = flat(800.0)
	aloft(g, 800.0, g.ground - 1.0)
	g.iris.vy = 1.0
	g.iris.vx = 4.0
	g._start_dash_cut()
	g.step()
	var on_ground_cut := g.iris.state == "dash_cut" and g.iris.on_ground
	g = flat(800.0)
	aloft(g, 800.0, g.ground - 1.0)
	g.iris.vy = 1.0
	g._start_dash_cut()
	g.iris.t = 9
	g.step()
	check("landing in an air cut's recovery ends it (%s); a dash cut landing in its startup goes on along the ground (%s) and in its recovery ends (%s)" % [str(ended), str(on_ground_cut), g.iris.state],
		ended and on_ground_cut and g.iris.state == "free")

	# 26. no press on any frame of a one-jump crossing of a pit drops her in
	var dropped := []
	# A forward dash is hers to make (only a dash away from what she faces keeps to the lip). Taken
	# on the first frames of a jump from the very lip it holds her about 6 px up and she comes down
	# short of the far side, so the dashes are checked from the jump's fifth frame on.
	var presses := {"J": [{"light": true}], "K": [{"heavy": true}], "L": [{"parry": true}], "down J": [{"down": true, "light": true}],
		"Shift": [{"dodge": true}], "Shift J": [{"dodge": true}, {"light": true}], "Shift K": [{"dodge": true}, {"heavy": true}],
		"Shift down J": [{"dodge": true}, {"down": true, "light": true}]}
	var early_dash := []
	for name: String in presses:
		var seq: Array = presses[name]
		for at in range(1, 38):
			g = Sim.new()
			g.skip_to("ruins")
			for f: Sim.Foe in g.foes:
				if f.kind == "husk":
					f.enter("dead")
					f.t = 999
			var lip := float(g.pits[0][0])
			g.iris.x = lip - 30.0
			var took_off := -1
			var fell := false
			for i in 120:
				var input := {"right": true}
				if took_off < 0:
					input["jump"] = g.iris.x >= lip - 2.0
				else:
					var k := g.frame + 1 - took_off - at
					if k >= 0 and k < seq.size():
						input.merge(seq[k], true)
						if input.get("down", false):
							input["down"] = true
				g.step(input)
				if took_off < 0 and saw(g, "jump"):
					took_off = g.frame
				fell = fell or saw(g, "fell")
			if (fell or took_off < 0) and name.begins_with("Shift") and at <= 4:
				early_dash.append("%s %d" % [name, at])
			elif fell or took_off < 0:
				dropped.append("%s on frame %d" % [name, at])
	# and a jump with a forward dash at its top, then J, over both stages' pits
	for st: String in ["gray", "red"]:
		g = Sim.new(st)
		g.skip_to("ruins" if st == "gray" else "siege")
		for f: Sim.Foe in g.foes:
			f.enter("dead")
			f.t = 999
		var lip := float(g.pits[0][0])
		g.iris.x = lip - 30.0
		g.iris.y = g.ground
		var dashed := -1
		var fell := false
		for i in 120:
			var input := {"right": true}
			if g.iris.on_ground and dashed < 0:
				input["jump"] = g.iris.x >= lip - 2.0
			elif dashed < 0 and g.iris.vy > -0.5:
				input["dodge"] = true
				dashed = g.frame + 1
			elif dashed > 0 and g.frame + 1 == dashed + 2:
				input["light"] = true
			g.step(input)
			fell = fell or saw(g, "fell")
		if fell:
			dropped.append("dash then J over the %s pit" % st)
	check("no J, K, L or down + J on any frame of a one-jump pit crossing drops her in, nor Shift, or Shift then J, K or down + J, from its fifth frame (dropped by: %s; a forward dash in the first four frames from the lip falls short: %s)" % [str(dropped), str(early_dash)],
		dropped.is_empty())

	# 27. K in the air: the raise, the drive, the landing's reach, the recovery, the slam
	g = flat(800.0)
	g.has_axe = true
	aloft(g, 800.0, 60.0)
	g.step({"heavy": true})
	var cold := 1 + until_not(g, "chop")
	var y0 := g.iris.y
	g.step()
	var drive := g.iris.y - y0
	until_not(g, "chop_fall")
	var land_frames := until_not(g, "chop_land") + 1
	pair = husk_post(20.0)
	g = pair[0]
	husk = pair[1]
	g.has_axe = true
	aloft(g, husk.x - 20.0, g.ground - 24.0)
	g.step({"light": true})
	while g.iris.state == "light" and g.iris.hang == 0:
		g.step()
	g.step({"heavy": true})
	var linked_raise := 0
	while g.iris.state != "chop" and linked_raise < 30:
		g.step()
		linked_raise += 1
	var linked := 1 + until_not(g, "chop")
	pair = husk_post(40.0)
	g = pair[0]
	husk = pair[1]
	g.has_axe = true
	aloft(g, husk.x - 40.0, g.ground - 60.0)
	g.step({"heavy": true})
	var struck_ahead := -1
	for i in 40:
		g.step()
		if saw(g, "chop_land"):
			struck_ahead = int(event(g, "chop_land").struck)
	pair = husk_near(24.0)
	g = pair[0]
	husk = pair[1]
	g.has_axe = true
	husk.enter("launched")
	husk.vy = -1.0
	husk.y = g.ground - 40.0
	husk.drift = 0
	aloft(g, husk.x - 10.0, g.ground - 70.0)
	g.step({"heavy": true})
	var slammed := false
	for i in 40:
		g.step()
		slammed = slammed or (husk.state == "launched" and husk.vy >= 6.9)
		if husk.state == "downed":
			break
	check("K in the air: a cold raise of %d frames, %d linked; the drive falls %.1f a frame; landing strikes a husk 40 px ahead (%d); %d frames on the ground; a husk in the air is slammed down (%s, %s)" % [cold, linked, drive, struck_ahead, land_frames, str(slammed), husk.state],
		cold == 14 and linked == 6 and absf(drive - Sim.CHOP.fall) < 0.01 and struck_ahead == 1 and land_frames == 21 and slammed and husk.state == "downed")

	# 28. J J K in the air is two air cuts and the linked chop; J J and down + J during the second is the plunge after it
	pair = husk_post(20.0)
	g = pair[0]
	husk = pair[1]
	g.has_axe = true
	aloft(g, husk.x - 20.0, g.ground - 24.0)
	var states := []
	for i in 40:
		g.step({"light": i == 0 or i == 3, "heavy": i == 6})
		if states.is_empty() or states.back() != "%s%d" % [g.iris.state, g.iris.combo if g.iris.state == "light" else 0]:
			states.append("%s%d" % [g.iris.state, g.iris.combo if g.iris.state == "light" else 0])
	var jjk: bool = states.slice(0, 3) == ["light0", "light1", "chop0"] and g.iris.swap == 0
	pair = husk_post(20.0)
	g = pair[0]
	husk = pair[1]
	aloft(g, husk.x - 20.0, g.ground - 50.0)
	var plunged_after := false
	for i in 40:
		var second := g.iris.state == "light" and g.iris.combo == 1
		g.step({"light": i == 0 or i == 3 or (second and g.iris.t == 1), "down": second or g.iris.state != "light"})
		if g.iris.state == "plunge" and not plunged_after:
			plunged_after = true
	check("J J K in the air is two air cuts and the linked chop (%s); J J then down + J during the second is the plunge when it ends (%s)" % [str(states.slice(0, 4)), str(plunged_after)],
		jjk and plunged_after)


func plunge_tests() -> void:
	# 29. down + J onto a husk: the bounce, the jump given back, the dash left as it was; and the misses
	var pair := husk_post(0.0)
	var g: Sim = pair[0]
	var husk: Sim.Foe = pair[1]
	aloft(g, husk.x, husk.y - 70.0)
	g.iris.jumps = 0
	g.iris.dash_ready = false
	g.step({"down": true, "light": true})
	until_event(g, "bounce")
	var from_y := g.iris.y
	var top := from_y
	for i in 40:
		g.step()
		top = minf(top, g.iris.y)
		if g.iris.vy > 0.0:
			break
	var bounce_ok := absf((from_y - top) - 48.0) < 4.0 and g.iris.jumps == 1 and not g.iris.dash_ready and husk.hp == 98
	g = flat(800.0)
	aloft(g, 800.0, -150.0)
	g.step({"down": true, "light": true})
	var states := []
	for i in 60:
		g.step()
		if states.is_empty() or states.back() != g.iris.state:
			states.append(g.iris.state)
	var in_air: bool = states.slice(0, 3) == ["plunge", "plunge_end", "free"]
	g = flat(800.0)
	aloft(g, 800.0, g.ground - 40.0)
	g.step({"down": true, "light": true})
	var land_at := until_event(g, "plunge_land")
	var held := until_not(g, "plunge_land") + 1
	check("down + J onto a husk bounces her %.0f px with her jump back and the dash left spent (%s); a miss in the air ends in plunge_end (%s); onto the floor, plunge_land for %d frames" % [from_y - top, str(bounce_ok), str(states.slice(0, 3)), held],
		bounce_ok and in_air and land_at > 0 and held == int(Sim.PLUNGE.land))

	# 30. off a charging beast's back: damage, a bounce, the charge goes on; once only each time off the ground
	pair = facing("beast", 200.0)
	g = pair[0]
	var beast: Sim.Foe = pair[1]
	beast.facing = -1
	beast.enter("charge")
	beast.run = 0.0
	g.iris.safe = 9999
	aloft(g, beast.x - 40.0, beast.y - 80.0)
	var bounces := []
	var charging := true
	for i in 120:
		var input := {"down": true, "light": not g.iris.on_ground and g.iris.state == "free" and absf(beast.x - g.iris.x) < 40.0}
		g.step(input)
		if saw(g, "bounce"):
			bounces.append([event(g, "bounce").harmless, beast.hp])
			charging = charging and beast.state == "charge"
		if bounces.size() >= 2:
			break
	var once: bool = bounces.size() == 2 and bounces[0] == [false, 11] and bounces[1] == [true, 11] and charging
	g.iris.on_ground = true
	g.iris.y = g.ground
	g.iris.pogoed.clear()
	aloft(g, beast.x, beast.y - 60.0)
	g.step({"down": true, "light": true})
	var again := false
	for i in 30:
		g.step()
		if saw(g, "bounce"):
			again = not event(g, "bounce").harmless and beast.hp == 10
			break
	check("a plunge off a charging beast's back costs it one and the charge goes on; a second bounce in the same leap is harmless (%s); after landing it bites again (%s)" % [str(bounces), str(again)],
		once and again)

	# 31. off the keeper's bell and the bearer: a bounce, and no harm unless it reels (the bearer: or is open)
	var right := []
	for kind: String in ["keeper", "bearer"]:
		for state: String in ["approach", "stagger", "thrust_recover", "plant"]:
			if kind == "keeper" and (state == "thrust_recover" or state == "plant"):
				continue
			var f: Sim.Foe
			if kind == "keeper":
				g = Sim.new()
				g.skip_to("court")
				g.court_on = true
				f = g.keeper
			else:
				var p2 := facing("bearer", 60.0)
				g = p2[0]
				f = p2[1]
				g.front_on = true
			f.enter(state)
			f.t = -9999
			g.iris.safe = 9999
			aloft(g, f.x, f.y - f.spec.tall - 30.0)
			g.step({"down": true, "light": true})
			var b := {}
			for i in 30:
				g.step()
				if saw(g, "bounce"):
					b = event(g, "bounce")
					break
			var open := state != "approach"
			if not b.is_empty() and b.glance != open and (f.hp < int(f.spec.hp)) == open:
				right.append("%s %s" % [kind, state])
	check("a plunge bounces off the keeper and the bearer, harming them only when they reel or are open (right: %s)" % str(right), right.size() == 6)

	# 32. a down dash, then down + J onto a husk, is the plunge and bounces her
	pair = husk_post(0.0)
	g = pair[0]
	husk = pair[1]
	aloft(g, husk.x, husk.y - 90.0)
	g.step({"dodge": true, "down": true})
	g.step({"down": true, "light": true})
	var was_plunge := g.iris.state == "plunge"
	var bounced := until_event(g, "bounce") > 0
	check("a down dash then down + J is the plunge (%s), and it bounces her off the husk (%s)" % [str(was_plunge), str(bounced)], was_plunge and bounced)


# The parry of a foe's blow made at `dist` px. Returns [game, foe] on the frame after the parry, or [].
func parried_at(kind: String, dist: float) -> Array:
	var g: Sim
	var f: Sim.Foe
	match kind:
		"sable":
			g = Sim.new()
			g.training = "on"
			g.training_parries = -99
			f = g.sable
			g.iris.x = f.x - dist
		"husk":
			g = Sim.new()
			g.lit = 1
			f = g.foes[0]
			g.iris.x = f.x - dist
		"keeper":
			g = Sim.new()
			g.skip_to("court")
			g.court_on = true
			f = g.keeper
			g.iris.x = f.x - dist
		_:
			var pair := facing(kind, dist)
			g = pair[0]
			f = pair[1]
			g.front_on = true
	g.iris.facing = 1
	f.facing = -1
	match kind:
		"beast":
			f.enter("toss_tell")
			f.t = int(f.spec.toss_tell) - 1
		"bearer":
			f.enter("thrust_windup")
			f.t = int(f.spec.thrust_windup) - 2
		_:
			blow_in(f, 1)
	g.step({"parry": true})
	for i in 4:
		if g.parries > 0:
			return [g, f]
		g.step()
	return [] if g.parries == 0 else [g, f]


func riposte_tests() -> void:
	# 33. J in the window is the lunge: from 90 px it lands on the parried husk and ends beyond it, facing it
	var pr := parried_at("husk", 24.0)
	var g: Sim = pr[0]
	var husk: Sim.Foe = pr[1]
	g.iris.x = husk.x - 90.0
	g.step({"light": true})
	var lunge := g.iris.state == "riposte"
	var hit_it := false
	var through := {}
	for i in 12:
		g.step()
		hit_it = hit_it or (saw(g, "hit") and husk.hp < int(husk.spec.hp))
		if saw(g, "through"):
			through = event(g, "through")
	var beyond: bool = g.iris.x > husk.x and g.iris.facing == -1 and not through.is_empty()
	pr = parried_at("husk", 24.0)
	g = pr[0]
	g.step({"light": true})
	var second_at := -1
	for i in 30:
		g.step({"light": i == 2})
		if g.iris.state == "light" and second_at < 0:
			second_at = g.iris.combo
			break
	pr = parried_at("husk", 24.0)
	g = pr[0]
	var since := 1
	while since < 31:
		g.step()
		since += 1
	g.step({"light": true})
	check("J after a parry is the lunge (%s): from 90 px it lands (%s) and ends beyond the husk facing it (%s); J during it is cut 2 (%d); 31 frames after the parry J is cut 1 (%s %d)" % [str(lunge), str(hit_it), str(beyond), second_at, g.iris.state, g.iris.combo],
		lunge and hit_it and beyond and second_at == 1 and g.iris.state == "light" and g.iris.combo == 0)

	# 34. K in the window is the crush: it closes to 24 px and lands for 8; a parry and a crush end a husk
	pr = parried_at("husk", 30.0)
	g = pr[0]
	husk = pr[1]
	g.has_axe = true
	g.iris.x = husk.x - 80.0
	g.step({"heavy": true})
	var crush := g.iris.state == "crush" and g.iris.swap == 0
	var at := 999.0
	for i in 20:
		g.step()
		if saw(g, "hit"):
			at = husk.x - g.iris.x
			break
	check("K after a parry is the crush: it steps in to %.0f px and the parry and crush end a husk (%s)" % [at, husk.state],
		crush and absf(at - Sim.CRUSH.close) < 0.5 and husk.state == "dead")

	# 35. at each foe's longest parry distance, pressed on the window's last frame, both land while it reels
	var missed := []
	var dists := {"sable": 53.0, "husk": 31.0, "keeper": 61.0, "beast": 61.0, "bearer": 106.0}
	for kind: String in dists:
		for key: String in ["light", "heavy"]:
			pr = parried_at(kind, dists[kind])
			if pr.is_empty():
				missed.append("%s: no parry" % kind)
				continue
			g = pr[0]
			var f: Sim.Foe = pr[1]
			g.has_axe = true
			while g.iris.free > 2:
				g.step()
			g.step({key: true})  # free counts down to 1 as this step begins: the window's last frame
			if g.iris.state != ("riposte" if key == "light" else "crush"):
				missed.append("%s %s: not the answer (%s)" % [kind, key, g.iris.state])
			var landed_on := false
			var reeling := true
			for i in 20:
				g.step()
				if saw(g, "hit") and event(g, "hit").foe == kind:
					landed_on = true
					reeling = f.state == "stagger" or f.state == "dead"
					break
			if not landed_on or not reeling:
				missed.append("%s %s" % [kind, key])
	check("the lunge and the crush pressed on the riposte window's last frame land on every foe that can be parried, at its longest reach, while it still reels (missed: %s)" % str(missed),
		missed.is_empty())

	# 36. after a bolt, the lunge goes 36 px forward with nothing to go through
	var pair := facing("thrower", 120.0)
	g = pair[0]
	var thrower: Sim.Foe = pair[1]
	thrower.enter("wind")
	thrower.t = int(thrower.spec.wind) - 1
	for i in 60:
		var near := false
		for b: Sim.Bolt in g.bolts:
			near = near or (not b.turned and absf(b.x - g.iris.x) < 30.0)
		g.step({"parry": near and g.iris.state == "free"})
		if g.parries > 0:
			break
	var x0 := g.iris.x
	g.step({"light": true})
	var target_none := g.iris.target == null
	until_event(g, "through")
	check("after a bolt the lunge goes %.0f px forward with nothing to go through" % (g.iris.x - x0),
		target_none and absf(g.iris.x - x0 - Sim.RIPOSTE.plain) < 0.5)

	# 37. against Sable the lunge lands and costs nothing; training ends after the third parry all the same
	g = about_to_be_hit()
	var lunges := 0
	var flash := false
	for n in 3:
		g.iris.x = 1200.0
		g.iris.facing = 1
		g.sable.x = 1240.0
		g.sable.facing = -1
		blow_in(g.sable, 1)
		g.iris.safe = 0
		g.step({"parry": true})
		g.step()
		g.step({"light": true})
		for i in 20:
			g.step()
			lunges += 1 if saw(g, "hit") and event(g, "hit").foe == "sable" else 0
	for i in Sim.FLASH_AFTER + 10:
		g.step()
		flash = flash or saw(g, "redflash")
	check("the lunge lands on Sable (%d times) and costs nothing; training still ends after the third parry, and the flash comes" % lunges,
		lunges == 3 and g.parries == 3 and flash and g.sable.state == "gone" and g.iris.hp == Sim.MAX_HP)

	# 38. never over a pit's lip, out of a locked fight, or through a wall, at 22 px a frame
	var broke := []
	for key: String in ["light", "heavy"]:
		for high: bool in [false, true]:
			g = Sim.new()
			g.skip_to("ruins")
			g.has_axe = true
			husk = null
			for f: Sim.Foe in g.foes:
				if f.kind == "husk" and husk == null and f.x > 1540.0:
					husk = f
			husk.x = 1555.0
			husk.enter("stagger")
			husk.t = -9999
			var lip := float(g.pits[0][0])
			g.iris.x = lip - 2.0
			if high:
				aloft(g, lip - 2.0, g.ground - 20.0)
			g.iris.free = 20
			g.iris.riposte_foe = husk
			g.step({key: true})
			var fell := false
			for i in 60:
				g.step()
				fell = fell or saw(g, "fell") or g.iris.x > lip
			if fell:
				broke.append("%s over the lip%s" % [key, " in the air" if high else ""])
		g = Sim.new()
		g.has_axe = true
		g.training = "on"
		var yard: Array = Sim.level("gray").yard
		g.locked = Vector2(yard[0] + 8.0, yard[1] - 8.0)
		g.iris.x = g.locked.x + 10.0
		g.iris.facing = -1
		var out: Sim.Foe = g.foes[1]
		out.x = g.locked.x - 80.0
		out.enter("stagger")
		out.t = -9999
		g.iris.free = 20
		g.iris.riposte_foe = out
		g.step({key: true})
		for i in 40:
			g.step()
			if g.iris.x < g.locked.x - 0.01:
				broke.append("%s out of the lock" % key)
				break
		g = flat(640.0)
		g.has_axe = true
		g.add_block(700.0, g.ground - 60.0, 12.0, g.ground, "wall")
		var far: Sim.Foe = g.foes[0]
		far.enter("stagger")
		far.t = -9999
		far.x = 730.0
		far.y = g.ground
		g.iris.x = 700.0 - 100.0 + 30.0
		g.iris.free = 20
		g.iris.riposte_foe = far
		g.step({key: true})
		var fastest := 0.0
		var x1 := g.iris.x
		for i in 40:
			g.step()
			fastest = maxf(fastest, absf(g.iris.x - x1))
			x1 = g.iris.x
			if g.iris.x > 700.0 - Sim.HALF + 0.01:
				broke.append("%s through the wall" % key)
				break
		if far.hp < int(far.spec.hp):
			broke.append("%s struck through the wall" % key)
	check("the lunge and the crush never carry her over a pit's lip, on the ground or in the air, out of a locked fight, or through a wall (broke: %s)" % str(broke),
		broke.is_empty())

	# 39. the budget per opening: the best strings in one reel still need 3 parries for the keeper, 5 for the bearer
	var needs := {}
	for kind: String in ["keeper", "bearer"]:
		for script: String in ["crush", "lunge"]:
			needs["%s %s" % [kind, script]] = openings_to_kill(kind, script)
	check("the strongest strings in one reel still need %s parries to bring the keeper down (at least 3) and the bearer (at least 5)" % str(needs),
		needs["keeper crush"] >= 3 and needs["keeper lunge"] >= 3 and needs["bearer crush"] >= 5 and needs["bearer lunge"] >= 5)


# Counts the parry openings a string needs to kill the keeper or the bearer (in red). Each opening
# starts as the parry lands: the foe reeling, her free with the riposte window open, 40 px from it.
#  crush: the crush, a jump, three air cuts and the linked chop.  lunge: the lunge, two more cuts, the axe.
func openings_to_kill(kind: String, script: String) -> int:
	var g: Sim
	var f: Sim.Foe
	if kind == "keeper":
		g = Sim.new()
		g.skip_to("court")
		g.court_on = true
		f = g.keeper
	else:
		var pair := facing("bearer", 40.0)
		g = pair[0]
		f = pair[1]
		g.front_on = true
		g.has_red = true
		g.iris.stance = "red"
	g.has_axe = true
	var openings := 0
	while f.state != "dead" and openings < 20:
		openings += 1
		g.iris.enter("free")
		g.iris.on_ground = true
		g.iris.y = f.y
		g.iris.x = f.x - 40.0
		g.iris.facing = 1
		g.iris.vx = 0.0
		g.iris.vy = 0.0
		g.iris.safe = 9999
		g.iris.free = Sim.FREE_WINDOW
		g.iris.riposte_foe = f
		g.iris.air_cuts = 0
		g.iris.buf_light = 0
		g.iris.buf_heavy = 0
		g.iris.buf_jump = 0
		f.facing = -1
		f.enter("stagger")
		var stage := 0
		for i in int(f.spec.stagger):
			var p := g.iris
			var input := {}
			if script == "crush":
				if stage == 0:
					input["heavy"] = true
					stage = 1
				elif stage == 1 and p.state == "free" and p.on_ground:
					input["jump"] = true
					stage = 2
				elif stage == 2 and not p.on_ground:
					input["light"] = p.air_cuts < 3 or (p.state == "light" and p.combo < 2)
					input["heavy"] = p.state == "light" and p.combo == 2
			else:
				input["light"] = i == 0 or i == 6 or i == 12
				input["heavy"] = i == 18
			g.step(input)
			if f.state == "dead":
				break
	return openings


func slide_dash_attack_tests() -> void:
	# 40. J in a slide is the slide cut, carrying her forward and slowing; K the spin, which reaches behind too
	var pair := husk_post(60.0)
	var g: Sim = pair[0]
	var husk: Sim.Foe = pair[1]
	g.iris.momentum = 1.0
	g.step({"dodge": true, "right": true})
	g.step({"right": true})
	g.step({"right": true, "light": true})
	var cut := g.iris.state == "slide_cut"
	var speeds := []
	var hit := false
	for i in 8:
		var x0 := g.iris.x
		g.step()
		speeds.append(g.iris.x - x0)
		hit = hit or (saw(g, "hit") and event(g, "hit").foe == "husk")
	var slowing: bool = speeds[0] > 2.5 and speeds[7] < speeds[0] and speeds[7] > 0.0
	pair = husk_post(-20.0)  # the husk 20 px behind her
	g = pair[0]
	husk = pair[1]
	g.has_axe = true
	g.iris.facing = 1
	g.iris.enter("slide")
	g.iris.t = 2
	g.step({"heavy": true})
	var spin := g.iris.state == "slide_spin"
	var behind := false
	for i in 20:
		g.step()
		behind = behind or (saw(g, "hit") and event(g, "hit").heavy)
	g = flat(640.0)
	g.step({"dodge": true, "right": true})
	g.step({"right": true})
	g.step({"right": true, "heavy": true})
	var no_axe := g.iris.state == "slide"
	check("J in a slide is the slide cut (%s), slowing from %.1f to %.1f a frame and landing (%s); K with the axe is the spin and strikes behind her (%s, %s); without the axe K does nothing (%s)" % [str(cut), speeds[0], speeds[7], str(hit), str(spin), str(behind), str(no_axe)],
		cut and slowing and hit and spin and behind and no_axe)

	# 41. J and K in an air dash keep its speed at first; over a pit neither slows sideways
	var kept := []
	for key: String in ["light", "heavy"]:
		g = flat(800.0)
		g.has_axe = true
		aloft(g, 800.0, 40.0)
		g.step({"dodge": true, "right": true})
		var x0 := g.iris.x
		g.step({key: true})  # its first frame: the dash's speed, less one frame's drag
		kept.append([g.iris.state, snappedf(g.iris.x - x0, 0.01)])
	var over := []
	for key: String in ["light", "heavy"]:
		g = Sim.new()
		g.skip_to("ruins")
		g.has_axe = true
		for f: Sim.Foe in g.foes:
			if f.kind == "husk":
				f.enter("dead")
				f.t = 999
		aloft(g, float(g.pits[0][0]) + 4.0, g.ground - 40.0)
		g.step({"dodge": true, "right": true})
		g.step({key: true})
		var x0 := g.iris.x
		run(g, 6)
		over.append(snappedf((g.iris.x - x0) / 6.0, 0.01))
	check("J in an air dash is the dash cut, K the spin, both at the dash's speed at first (%s); over a pit neither slows (%s a frame)" % [str(kept), str(over)],
		kept[0][0] == "dash_cut" and kept[1][0] == "dash_spin" and kept[0][1] >= 4.2 and kept[1][1] >= 4.4
		and over[0] == 5.0 and over[1] == 5.0)

	# 42. the slide cut trips a husk that could flinch; never one winding up or with its poise left
	var tripped := []
	for which: String in ["walking", "winding", "poised"]:
		pair = husk_near(60.0)
		g = pair[0]
		husk = pair[1]
		if which == "winding":
			husk.enter("windup")
			husk.t = 2
		elif which == "poised":
			husk.poise = 999
		g.iris.momentum = 1.0
		g.iris.safe = 9999
		g.step({"dodge": true, "right": true})
		g.step({"right": true})
		g.step({"right": true, "light": true})
		var down := false
		for i in 20:
			g.step()
			down = down or saw(g, "downed")
		tripped.append(down and husk.state == "downed" if which == "walking" else not down and husk.state != "downed")
	check("the slide cut trips a husk walking up, and not one winding up or with its poise left (%s)" % str(tripped), tripped == [true, true, true])


func cancel_tests() -> void:
	# 43. the hop cuts any ground sword cut short at once, landed or not; in the air the dash does;
	#     the jump comes out of a cut only from its recovery, and only if it landed
	var hopped := []
	for move: String in ["light", "rising", "riposte", "slide_cut"]:
		for landed: bool in [false, true]:
			for at in [1, 4, 9]:
				var pair := husk_post(24.0 if landed else 200.0)
				var g: Sim = pair[0]
				match move:
					"light":
						g._start_light(0)
					"rising":
						g._start_rising()
					"riposte":
						g.iris.riposte_foe = pair[1] if landed else null
						g._start_riposte()
					"slide_cut":
						g._start_slide_cut()
						g.iris.dodge_cooldown = 0
				run(g, at - 1)
				g.step({"dodge": true})
				if g.iris.state == "dodge":
					hopped.append(1)
	var dashed := []
	for move: String in ["light", "riposte"]:
		var g := flat(800.0)
		aloft(g, 800.0, 40.0)
		if move == "light":
			g._start_light(0)
		else:
			g._start_riposte()
		g.step()
		g.step({"dodge": true, "right": true})
		dashed.append(g.iris.state == "airdash")
	var jumps := []
	for landed: bool in [false, true]:
		var pair := husk_post(24.0 if landed else 200.0)
		var g: Sim = pair[0]
		g.step({"light": true})
		var first_jump := -1
		for i in 30:
			g.step({"jump": i == 2})
			if saw(g, "jump"):
				first_jump = i + 1
				break
		jumps.append(first_jump)
	check("the hop cuts every ground sword cut short at once, landed or not (%d of 24); in the air the dash (%s); a jump pressed early comes out at the first recovery frame of a landed cut and not before (%d), and after a missed one only once it has ended (%d)" % [hopped.size(), str(dashed), jumps[1], jumps[0]],
		hopped.size() == 24 and dashed == [true, true] and jumps[1] == 8 and jumps[0] == -1)

	# 44. L on the first frame of any sword cut raises the shield on its first recovery frame
	var shielded := []
	for move: String in ["light", "air", "rising", "riposte", "slide_cut", "dash_cut"]:
		var g := flat(800.0)
		if move == "air" or move == "dash_cut":
			aloft(g, 800.0, 20.0)
		match move:
			"light", "air":
				g._start_light(0)
			"rising":
				g._start_rising()
			"riposte":
				g._start_riposte()
			"slide_cut":
				g._start_slide_cut()
			"dash_cut":
				g._start_dash_cut()
		var spec := g.attack_spec()
		var r1 := g._lead(spec) + int(spec.active)
		g.step({"parry": true})
		var at := -1
		for i in 40:
			g.step()
			if g.iris.state == "parry":
				at = i + 1
				break
		if at == r1:
			shielded.append(move)
	check("L on the first frame of any sword cut raises the shield on its first recovery frame (%s)" % str(shielded), shielded.size() == 6)

	# 45. K during any sword cut is the axe (the chop in the air) at its first recovery frame: linked if it landed
	var axes := []
	for move: String in ["light", "air", "rising", "riposte", "slide_cut", "dash_cut"]:
		for landed: bool in [false, true]:
			var pair := husk_post(20.0 if landed else 200.0)
			var g: Sim = pair[0]
			g.has_axe = true
			var husk: Sim.Foe = pair[1]
			if move == "air" or move == "dash_cut":
				aloft(g, g.iris.x, husk.y - 20.0)
			match move:
				"light", "air":
					g._start_light(0)
				"rising":
					g._start_rising()
				"riposte":
					g.iris.riposte_foe = husk if landed else null
					g._start_riposte()
				"slide_cut":
					g._start_slide_cut()
				"dash_cut":
					g._start_dash_cut()
			var spec := g.attack_spec()
			var r1 := g._lead(spec) + int(spec.active)
			g.step({"heavy": true})
			var at := -1
			for i in 40:
				g.step()
				if g.iris.state == "heavy" or g.iris.state == "chop":
					at = i + 1
					break
			var want := "chop" if not g.iris.on_ground or move == "air" or move == "dash_cut" else "heavy"
			var linked := landed or move == "riposte"
			if at == r1 and g.iris.state == want and (g.iris.swap == 0) == linked:
				axes.append("%s%s" % [move, " landed" if landed else ""])
	check("K during any sword cut comes out on its first recovery frame, the axe or the chop, linked only if the cut landed (or was the lunge) (%d of 12: %s)" % [axes.size(), str(axes)],
		axes.size() == 12)

	# 46. what is pressed during a slide, a dash, a vault, a plunge or a chop is only remembered: 6 frames for J
	var kept := []
	for state: String in ["vault", "slide", "airdash", "plunge", "chop", "dodge", "parry"]:
		for early: int in [5, 7]:
			var g := flat(800.0)
			g.has_axe = true
			var length := 0
			match state:
				"vault":
					aloft(g, 800.0, g.ground - 10.0)
					g._begin_vault(g.ground - 20.0, 0.0, Vector2(800.0, g.ground - 20.0))
					length = int(Sim.VAULT.frames)
				"slide":
					g.iris.enter("slide")
					g.iris.t = 2
					g.iris.buf_jump = 0
					length = int(Sim.SLIDE.frames)
				"airdash":
					aloft(g, 800.0, 20.0)
					g.step({"dodge": true, "right": true})
					length = int(Sim.AIRDASH.frames)
				"plunge":
					aloft(g, 800.0, -400.0)
					g._start_plunge()
					length = int(Sim.PLUNGE.startup) + int(Sim.PLUNGE.active)
				"chop":
					aloft(g, 800.0, 20.0)
					g._start_chop(false)
					length = 14
				"dodge":
					g._start_hop(0)
					length = int(Sim.DODGE.frames)
				"parry":
					g.iris.enter("parry")
					length = int(Sim.PARRY.active) + int(Sim.PARRY.recovery)
			# step until `early` frames before it ends, then J
			while g.iris.state == state and g.iris.t < length - early:
				g.step()
			var press := {"light": true}
			if state == "slide" or state == "airdash":
				press = {"parry": true}  # J there is the slide or dash cut: try the shield, kept 8
			g.step(press)
			var came := false
			for i in 40:
				g.step()
				came = came or g.iris.state == ("parry" if press.has("parry") else "light")
				if g.iris.state == "chop_fall" or g.iris.state == "chop_land":
					pass
			kept.append([state, early, came])
	var wrong := []
	for k: Array in kept:
		var limit := 8 if k[0] == "slide" or k[0] == "airdash" else 6
		var should: bool = k[1] < limit
		if k[0] == "chop" or k[0] == "plunge":
			should = false  # the chop and the plunge go on into their fall: a J 5 frames before the raise ends is long gone
		if k[2] != should:
			wrong.append("%s %d" % [k[0], k[1]])
	check("presses made during a slide, a dash, a vault, a plunge, a chop, the hop or the shield are remembered for their buffer and no longer (wrong: %s)" % str(wrong),
		wrong.is_empty())

	# 47. up + J during cut 2 is the rising cut when it ends; J during the rising cut is cut 1 when it ends
	var g := flat(800.0)
	g.step({"light": true})
	var order := []
	for i in 60:
		var second := g.iris.state == "light" and g.iris.combo == 1
		g.step({"light": i == 4 or (second and g.iris.t == 2), "up": second or g.iris.state != "light"})
		var now := "%s%d" % [g.iris.state, g.iris.combo]
		if order.is_empty() or order.back() != now:
			order.append(now)
	g = flat(800.0)
	g.step({"up": true, "light": true})
	g.step({"light": true})
	var after_rising := ""
	for i in 40:
		g.step()
		if g.iris.state == "light":
			after_rising = "light%d" % g.iris.combo
			break
	check("up + J during cut 2 comes out as the rising cut when it ends (%s); J during the rising cut is cut 1 after it (%s)" % [str(order), after_rising],
		order.slice(0, 4) == ["light0", "light1", "free1", "rising0"] and after_rising == "light0")

	# the cancels that are refused: everything outside the table is committed
	var refused := []
	var allowed := []
	var cases := {
		"hop out of the axe's wind-up": ["heavy", 5, {"dodge": true}, "heavy"],
		"hop out of the crush's swing": ["crush", 11, {"dodge": true}, "crush"],
		"hop out of the slide spin's swing": ["slide_spin", 6, {"dodge": true}, "slide_spin"],
		"hop out of the chop's landing blow": ["chop_land", 1, {"dodge": true}, "chop_land"],
		"hop out of the dash spin in the air": ["dash_spin", 20, {"dodge": true}, "dash_spin"],
		"shield out of the axe": ["heavy", 40, {"parry": true}, "heavy"],
		"shield out of the crush": ["crush", 20, {"parry": true}, "crush"],
		"shield before a cut's recovery": ["light", 2, {"parry": true}, "light"],
		"jump out of a cut that missed": ["light", 10, {"jump": true}, "light"],
		"jump out of a slide's first frames": ["slide", 0, {"jump": true}, "slide"],
		"J out of the hop": ["dodge", 4, {"light": true}, "dodge"],
		"K out of the shield": ["parry", 4, {"heavy": true}, "parry"],
		"J out of a vault": ["vault", 3, {"light": true}, "vault"],
		"Shift out of the plunge": ["plunge", 4, {"dodge": true}, "plunge"],
		"J out of the chop": ["chop", 4, {"light": true}, "chop"],
		"dash out of the dash cut": ["dash_cut", 4, {"dodge": true, "right": true}, "dash_cut"],
		"dash out of a dash": ["airdash", 4, {"dodge": true, "up": true}, "airdash"],
		"a fourth air cut": ["air3", 0, {"light": true}, "free"],
		"turning in a cut": ["light", 2, {"left": true}, "light"],
	}
	for name: String in cases:
		var c: Array = cases[name]
		g = flat(800.0)
		g.has_axe = true
		g.iris.facing = 1
		match c[0]:
			"heavy":
				g._start_heavy(false)
			"crush":
				g._start_crush()
			"slide_spin":
				g._start_slide_spin()
			"chop_land":
				g._begin_attack("chop_land", "axe")
			"dash_spin":
				aloft(g, 800.0, -100.0)
				g._start_dash_spin()
			"light":
				g._start_light(0)
			"slide":
				g.iris.enter("slide")
			"dodge":
				g._start_hop(0)
			"parry":
				g.iris.enter("parry")
			"vault":
				aloft(g, 800.0, g.ground - 10.0)
				g._begin_vault(g.ground - 20.0, 0.0, Vector2(800.0, g.ground - 20.0))
			"plunge":
				aloft(g, 800.0, -300.0)
				g._start_plunge()
			"chop":
				aloft(g, 800.0, -300.0)
				g._start_chop(false)
			"dash_cut":
				aloft(g, 800.0, -300.0)
				g.iris.dash_ready = false
				g._start_dash_cut()
			"airdash":
				aloft(g, 800.0, -300.0)
				g.step({"dodge": true, "right": true})
			"air3":
				aloft(g, 800.0, -300.0)
				g.iris.air_cuts = 3
		while g.iris.t < int(c[1]):
			g.step()
		g.step(c[2])
		var face_ok: bool = not (c[2] as Dictionary).has("left") or g.iris.facing == 1
		if g.iris.state == c[3] and face_ok:
			refused.append(name)
		else:
			allowed.append("%s (%s)" % [name, g.iris.state])
	check("every cancel outside the table is refused (%d of %d; let through: %s)" % [refused.size(), cases.size(), str(allowed)],
		allowed.is_empty())


# A string of presses meant to bring out one of the new moves, given what she is doing now.
func new_move_input(g: Sim, move: String, toward: int) -> Dictionary:
	var p := g.iris
	var dir := "right" if toward > 0 else "left"
	var input := {}
	match move:
		"rising":
			input = {"up": true, "light": true}
		"air":
			input = {"jump": p.on_ground, "light": not p.on_ground}
		"plunge":
			input = {"jump": p.on_ground, "down": true, "light": not p.on_ground and p.vy > -1.0}
		"chop":
			input = {"jump": p.on_ground, "heavy": not p.on_ground and p.vy > -2.0}
		"slide_cut":
			input = {dir: true, "dodge": p.state == "free", "light": p.state == "slide"}
		"slide_spin":
			input = {dir: true, "dodge": p.state == "free", "heavy": p.state == "slide"}
		"dash_cut":
			input = {dir: true, "jump": p.on_ground, "dodge": not p.on_ground and p.state == "free", "light": p.state == "airdash"}
		"dash_spin":
			input = {dir: true, "jump": p.on_ground, "dodge": not p.on_ground and p.state == "free", "heavy": p.state == "airdash"}
	return input


const NEW_MOVES := ["rising", "air", "plunge", "chop", "slide_cut", "slide_spin", "dash_cut", "dash_spin"]


# The bearer from the front's lantern with only one of the new moves, never the shield: walk up and
# use it every 12 frames.
func bearer_by_move(move: String) -> Dictionary:
	var g := Sim.new("red")
	g.skip_to("front")
	var b := g.bearer
	var died := false
	while g.frame < 3600 and b.state != "dead" and not died:
		var p := g.iris
		var toward := 1 if b.x >= p.x else -1
		var input := {}
		if absf(b.x - p.x) > 40.0 and p.state == "free" and p.on_ground:
			input["right" if toward > 0 else "left"] = true
		elif g.frame % 12 < 6 or not p.on_ground or p.state != "free":
			input = new_move_input(g, move, toward)
		g.step(input)
		died = died or saw(g, "death")
	return {"won": b.state == "dead" and not died, "left": b.hp}


# The keeper as keeper_by_stepping_back, but answering each miss with one of the new moves.
func keeper_by_move(move: String, frames: int) -> Dictionary:
	var g := Sim.new()
	g.skip_to("court")
	g.has_axe = true
	var k := g.keeper
	var hits := 0
	while g.frame < frames and k.state != "dead":
		var p := g.iris
		var input := {}
		var d := absf(k.x - p.x)
		var toward := 1 if k.x >= p.x else -1
		var bell_up := ((k.state == "windup" or k.state == "again") and k.t >= 18) or k.state == "strike"
		var between := k.state == "recover" or k.state == "idle" or (k.state == "approach" and k.t < 4)
		if bell_up and p.on_ground and p.state == "free":
			if d < 80.0:
				input["left" if toward > 0 else "right"] = true
		elif between and d > 44.0 and p.on_ground and p.state == "free":
			input["right" if toward > 0 else "left"] = true
		else:
			input = new_move_input(g, move, toward)
		g.step(input)
		hits += 1 if saw(g, "hit") and event(g, "hit").foe == "keeper" else 0
	return {"hp": k.hp, "hits": hits}


func lesson_tests() -> void:
	# 48. none of the new moves brings the keeper or the bearer down without a parry, and every one
	#     glances off them unless they reel (the bearer: or plants, or draws back)
	var fell_to := []
	for move: String in NEW_MOVES:
		if bearer_by_move(move).won:
			fell_to.append("bearer to " + move)
		var k := keeper_by_move(move, 3000)
		if k.hp < int(Sim.FOES.keeper.hp):
			fell_to.append("keeper hurt by %s (%d)" % [move, k.hits])
	var wrong := []
	for move: String in NEW_MOVES:
		for kind: String in ["keeper", "bearer"]:
			for open: bool in [false, true]:
				var g: Sim
				var f: Sim.Foe
				if kind == "keeper":
					g = Sim.new()
					g.skip_to("court")
					g.court_on = true
					g.has_axe = true
					f = g.keeper
					g.iris.x = f.x - 60.0
				else:
					var pair := facing("bearer", 60.0)
					g = pair[0]
					f = pair[1]
					g.front_on = true
				f.facing = -1
				f.enter("stagger" if open else "approach")
				f.t = -9999
				g.iris.safe = 9999
				var bit := false
				var glanced := false
				for i in 80:
					var input := new_move_input(g, move, 1)
					var close := 4.0 if move == "plunge" else 20.0
					if absf(f.x - g.iris.x) > close and g.iris.state == "free" and g.iris.on_ground and not move.begins_with("slide") and not move.begins_with("dash"):
						input = {"right": true}
					g.step(input)
					for e: Dictionary in g.events:
						if e.type == "hit" and e.foe == kind:
							bit = true
						if (e.type == "glance" or (e.type == "bounce" and e.glance)) and e.foe == kind:
							glanced = true
				if bit != open or (not open and not glanced):
					wrong.append("%s on the %s %s" % [move, kind, "reeling" if open else "unopened"])
	check("none of the new moves brings the keeper or the bearer down without a parry (%s), and each glances unless they reel (wrong: %s)" % [str(fell_to), str(wrong)],
		fell_to.is_empty() and wrong.is_empty())

	# 49. only clean parries mend: none of the new moves does
	var pair := husk_post(30.0)
	var g: Sim = pair[0]
	g.has_axe = true
	g.iris.hp = 3
	g.heal_count = 2
	for move: String in NEW_MOVES:
		for i in 60:
			g.step(new_move_input(g, move, 1))
		g.iris.x = pair[1].x - 30.0
	check("none of the new moves mends her (health %d, %d toward the next mend)" % [g.iris.hp, g.heal_count],
		g.iris.hp == 3 and g.heal_count == 2 and g.landed > 0)


func hazard_tests() -> void:
	# 50. off the Red Kingdom's tall palisade at full speed, two jumps, with or without a forward
	#     dash: where she comes down against the red pit (a record, and a fail only if there is no way
	#     to stay out of it)
	var nearest := 1e9
	var in_pit := []
	var unsaved := []
	for dash: bool in [false, true]:
		for second in range(6, 44, 2):
			for let_go: bool in [false, true]:
				var g := Sim.new("red")
				g.skip_to("siege")
				for f: Sim.Foe in g.foes:
					f.enter("dead")
					f.t = 999
				var wall := Rect2()
				for block: Dictionary in g.blocks:
					if block.kind == "palisade" and (block.rect as Rect2).size.y > 60.0:
						wall = block.rect
				g.iris.x = wall.position.x - 100.0
				g.iris.y = g.ground
				g.iris.momentum = 1.0
				var first := -1
				var down := -1.0
				var dashed := false
				for i in 260:
					var p := g.iris
					var input := {"right": not (let_go and first >= 0 and g.frame + 1 - first > second)}
					if first < 0:
						input["jump"] = p.on_ground and p.x > wall.position.x - 40.0
					elif g.frame + 1 - first == second:
						input["jump"] = true
					elif dash and not dashed and g.frame + 1 - first > second and p.vy > -0.5 and p.x > wall.end.x:
						input["dodge"] = true
						input["right"] = true
						dashed = true
					g.step(input)
					if saw(g, "jump") and first < 0:
						first = g.frame
					if first >= 0 and (saw(g, "land") or saw(g, "fell")) and p.x > wall.end.x:
						down = p.x if not saw(g, "fell") else float(g.pits[0][0]) + 1.0
						break
				if down < 0.0:
					continue
				var pit_lo := float(g.pits[0][0])
				var pit_hi := float(g.pits[0][1])
				if down > pit_lo and down < pit_hi:
					if not let_go:
						in_pit.append("%s%d" % ["dash " if dash else "", second])
					else:
						unsaved.append("%s%d" % ["dash " if dash else "", second])
				elif not let_go and down <= pit_lo:
					nearest = minf(nearest, pit_lo - down)
	check("off the tall palisade at full speed: the nearest landing short of the red pit is %.0f px; held right these timings land in it: %s; letting go after the second jump saves every one (not saved: %s)" % [nearest, str(in_pit), str(unsaved)],
		unsaved.is_empty())


# A jump pressed on frame `k` of something started by `start`; returns the frame of that thing the
# jump came out on (counted from 0), or -1 if it never did.
func jump_out_on(g: Sim, start: Dictionary, k: int) -> int:
	g.step(start)
	for i in 40:
		g.step({"jump": i == k})
		if saw(g, "jump"):
			return i
	return -1


# Checks added after the review of the new moves: each pins a rule no other check would miss.
func repair_tests() -> void:
	# a jump pressed on any frame of an air dash, in any of the eight ways, is the double jump at its end
	var dropped := []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1),
			Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		for k in int(Sim.AIRDASH.frames):
			var g := flat(640.0)
			aloft(g, 640.0, g.ground - 80.0)
			g.iris.dash_ready = true
			var at := jump_out_on(g, {"dodge": true, "aim": d}, k)
			if at != int(Sim.AIRDASH.frames) - 1:
				dropped.append("%s on %d: %d" % [str(d), k, at])
	check("a jump pressed on any frame of an air dash, in all eight ways, comes out as the double jump on its last frame (wrong: %s)" % str(dropped),
		dropped.is_empty())

	# a jump pressed in a cut before it strikes is kept, and taken on the first frame of its
	# recovery if the cut landed; a cut that missed still never lets it out
	var rising_at := []
	var cut_at := []
	var missed := []
	for k in 10:
		var pair := husk_near(20.0)
		rising_at.append(jump_out_on(pair[0], {"up": true, "light": true}, k))
	for k in 8:
		var pair := husk_post(20.0)
		cut_at.append(jump_out_on(pair[0], {"light": true}, k))
		missed.append(jump_out_on(flat(640.0), {"light": true}, k))
	var rise_r1 := int(Sim.RISING.startup) + int(Sim.RISING.active) - 1
	var cut_r1 := int(Sim.LIGHT[0].startup) + int(Sim.LIGHT[0].active) - 1
	check("a jump pressed on any frame of a rising cut that lifts a husk comes out at its first recovery frame (%s), and so on any frame of a landed ground cut (%s); never out of one that missed (%s)" % [str(rising_at), str(cut_at), str(missed)],
		rising_at.count(rise_r1) == rising_at.size() and cut_at.count(cut_r1) == cut_at.size() and missed.count(-1) == missed.size())

	# down + J held over the keeper, the bearer or Sable: she bounces off each at most twice in one
	# time off the ground and then comes down, so hovering there is no place to wait out the fight
	var hovers := []
	for kind: String in ["keeper", "bearer", "sable"]:
		var g: Sim
		var f: Sim.Foe
		if kind == "keeper":
			g = Sim.new()
			g.skip_to("court")
			g.court_on = true
			f = g.keeper
		elif kind == "sable":
			g = Sim.new()
			g.skip_to("yard")
			g.training = "on"
			f = g.sable
			f.enter("idle")
		else:
			var p2 := facing("bearer", 60.0)
			g = p2[0]
			f = p2[1]
			g.front_on = true
		g.iris.safe = 9999
		aloft(g, f.x, f.y - f.spec.tall - 30.0)
		var bounces := 0
		var down_at := -1
		for i in 300:
			g.step({"down": true, "light": true})
			if saw(g, "bounce"):
				bounces += 1
			if g.iris.on_ground:
				down_at = i
				break
		hovers.append([kind, bounces, down_at])
	var came_down := true
	for h: Array in hovers:
		came_down = came_down and h[1] == 2 and h[2] >= 0 and h[2] < 200
	check("down + J held over the keeper, the bearer or Sable bounces her twice and then she comes down ([foe, bounces, frame down]: %s)" % str(hovers),
		came_down)

	# a jump pressed in the plunge is forgotten at the bounce, so the bounce is never spent on it
	var pair := husk_post(0.0)
	var g: Sim = pair[0]
	var husk: Sim.Foe = pair[1]
	aloft(g, husk.x, husk.y - 24.0)
	g.step({"down": true, "light": true})
	var bounced_at := -1
	var jumped_after := false
	for i in 30:
		g.step({"jump": i == 1})
		if bounced_at >= 0 and saw(g, "jump"):
			jumped_after = true
		if saw(g, "bounce"):
			bounced_at = i
	check("a jump pressed in the plunge, just before it bounces (bounce on frame %d), is not taken after the bounce (%s)" % [bounced_at + 1, str(jumped_after)],
		bounced_at >= 1 and bounced_at <= 5 and not jumped_after)

	# the vault is a landing of its own: it gives the air dash back
	g = flat(640.0)
	g.add_block(760.0, g.ground - 60.0, 60.0, g.ground, "wall")
	aloft(g, 760.0 - Sim.HALF, g.ground - 52.0)
	g.iris.dash_ready = false
	var vaulted := false
	var ready_on := []
	for i in 20:
		g.step({"right": true})
		vaulted = vaulted or saw(g, "vault")
		if g.iris.state == "vault":
			ready_on.append(g.iris.dash_ready)
	var given := ready_on.size() >= 6 and ready_on.find(true) >= 0 and ready_on.find(true) <= int(Sim.VAULT.rise) \
			and not ready_on.slice(ready_on.find(true)).has(false)
	check("a vault from 8 px under a wall's top gives back a spent air dash once she stands (%s, ready on her vault frames: %s)" % [str(vaulted), str(ready_on)],
		vaulted and given)

	# a slide jump's carried speed is lost against a wall, as running speed is
	g = flat(640.0)
	g.add_block(900.0, 0.0, 30.0, g.ground, "wall")
	g.iris.x = 840.0
	g.step({"dodge": true, "right": true})
	var carried := 0.0
	var kept_at_wall := false
	var met_wall := false
	for i in 40:
		g.step({"right": true, "jump": i == 3})
		carried = maxf(carried, g.iris.carry)
		if g.iris.wall != 0:
			met_wall = true
			kept_at_wall = kept_at_wall or g.iris.carry > 0.0
	check("a slide jump carries speed (%.2f) and loses it at a wall (met it: %s, kept there: %s)" % [carried, str(met_wall), str(kept_at_wall)],
		carried > 0.0 and met_wall and not kept_at_wall)

	# no wall vault where there is no room to stand on top: a beam hangs 10 px over this one
	g = flat(640.0)
	g.add_block(900.0, 110.0, 30.0, g.ground, "wall")
	g.add_block(905.0, 60.0, 50.0, 100.0, "beam")
	aloft(g, 900.0 - Sim.HALF - 0.05, 118.0)
	var vault_under := false
	var inside := false
	for i in 40:
		g.step({"right": true})
		vault_under = vault_under or saw(g, "vault")
		inside = inside or not g._fits(g.iris.x, g.iris.y, Sim.TALL)
	check("no vault onto a wall top with a beam 10 px over it (vaulted: %s, ever inside: %s)" % [str(vault_under), str(inside)],
		not vault_under and not inside)

	# no ledge vault onto the ledge she has just walked off: she walks off its end and turns
	# straight back under it, with or without a jump (without the rule she pulled up onto it again
	# and again, as the bot once did at the 1560 ledge)
	var onto_own := []
	for jump: bool in [false, true]:
		for k in 6:
			g = flat(640.0)
			g.platforms.append(Rect2(700.0, g.ground - 50.0, 80.0, 4.0))
			g.iris.x = 776.0
			g.iris.y = g.ground - 50.0
			g.step()
			var off := 0
			while g.iris.on_ground and off < 30:
				g.step({"right": true})
				off += 1
			for i in k:
				g.step({"right": true})
			for i in 40:
				g.step({"left": true, "jump": jump and i == 0})
				if saw(g, "vault"):
					onto_own.append("%s after %d" % ["jump" if jump else "turn", k])
					break
	check("no ledge vault onto the ledge she has just walked off when she turns back under it (vaulted: %s)" % str(onto_own),
		onto_own.is_empty())

	# a landed air cut holds her in the air, but never over a pit: there she falls on
	var held := []
	for over_pit: bool in [false, true]:
		g = Sim.new()
		g.lit = 1
		for f: Sim.Foe in g.foes:
			if f.kind == "husk":
				f.enter("dead")
				f.t = 999
		var h: Sim.Foe = g.foes[0]
		h.enter("stagger")
		h.t = -9999
		h.hp = 99
		h.x = 2462.0 if over_pit else 2020.0
		h.lo = h.x - 100.0
		h.hi = h.x
		aloft(g, h.x + 20.0, g.ground - 10.0)
		g.iris.facing = -1
		g.step({"light": true})
		var hung := false
		var lowest := g.iris.y
		for i in 12:
			g.step()
			hung = hung or saw(g, "hang") or g.iris.hang > 0
			lowest = maxf(lowest, g.iris.y)
		held.append([hung, h.hp < 99, snappedf(lowest - (g.ground - 10.0), 0.1)])
	check("a landed air cut holds her over ground but never over a pit, where she falls on ([held, landed, fell px]: %s)" % str(held),
		held[0][0] and held[0][1] and not held[1][0] and held[1][1] and held[1][2] > 10.0)

	# a lifted husk drifts the way she faced, but never past its own range
	pair = husk_near(24.0)
	g = pair[0]
	husk = pair[1]
	husk.x = husk.hi - 1.0
	husk.enter("launched")
	husk.vy = Sim.LAUNCH_VEL
	husk.drift = 1
	g.iris.x = husk.x - 200.0
	var furthest := husk.x
	for i in 60:
		g.step()
		furthest = maxf(furthest, husk.x)
	check("a lifted husk drifting toward the end of its range stops there (furthest %.1f, end %.1f)" % [furthest, husk.hi],
		furthest <= husk.hi + 0.001)

	# a husk that gets up after lying downed has its whole poise again
	pair = husk_near(80.0)
	g = pair[0]
	husk = pair[1]
	husk.enter("downed")
	husk.poise = 0
	var poise_up := -1
	for i in int(Sim.DOWNED) + 5:
		g.step()
		if husk.state == "approach":
			poise_up = husk.poise
			break
	check("a husk that gets up from lying downed has its poise again (%d on its first frame up)" % poise_up,
		poise_up >= int(Sim.FOES.husk.poise) - 1)


# One of the field's kinds alone on the battlefield (the waves held off), with her `gap` px to its
# left and it facing her. spec: a kind run to that spec ("hound", "repeater"); "" for the plain kind.
func alone(kind: String, gap: float, spec := "") -> Array:
	var g := Sim.new("red")
	for x: Sim.Foe in g.foes:
		x.enter("dead")
		x.t = 999
	g.waves_done = true
	var d := {"kind": kind}
	if spec != "":
		d["spec"] = spec
	var f: Sim.Foe = g._place_foe(d, float(g.field.x) + 1200.0)
	if kind == "lieutenant":
		g._place_foe(d, f.x + 60.0)
	var at := 0
	for i in g.lanterns.size():
		if float(g.lanterns[i]) < f.x:
			at = i
	g.lit = at
	g.iris.x = f.x - gap
	g.iris.y = g.stand_y(g.iris.x)
	g.iris.facing = 1
	f.facing = -1
	return [g, f]


const GAPS := {"pike": 30.0, "bulwark": 24.0, "hookman": 120.0, "dropper": 0.0, "scrambler": 20.0, "warden": 40.0, "lieutenant": 70.0}


# Frames at which the foe's blows came out (it entered `strike`), her hurts, and the cue, over
# `frames` frames; parry_at: the frames after the first cue at which she raises the shield.
func blows(kind: String, frames: int, parry_at: Array = []) -> Dictionary:
	var pair := alone(kind, float(GAPS[kind]))
	var g: Sim = pair[0]
	var f: Sim.Foe = pair[1]
	var out := {"strikes": [], "hurts": [], "cue": -1, "parries": 0, "reeled": false}
	var was := f.state
	for i in frames:
		var press: bool = out.cue >= 0 and parry_at.has(g.frame + 1 - int(out.cue))
		g.step({"parry": press})
		if out.cue < 0 and (saw(g, "glint") or saw(g, "tell")):
			out.cue = g.frame
		if f.state == "strike" and was != "strike":
			out.strikes.append(g.frame)
		if f.state == "stagger":
			out.reeled = true
		if saw(g, "hurt"):
			out.hurts.append(g.frame)
		was = f.state
	out.parries = g.parries
	return out


func garrison_tests() -> void:
	var lv := Sim.level("red")
	var count := {}
	var all: Array = (lv.foes as Array).duplicate()
	for wave: Array in lv.waves:
		all.append_array(wave)
	for d: Dictionary in all:
		var k: String = d.get("spec", d.kind)
		count[k] = count.get(k, 0) + 1
	check("the red's host, road and waves: %s (about 46 foes in all, with the new kinds)" % str(count),
		all.size() >= 44 and all.size() <= 52 and count.get("hound", 0) >= 5 and count.get("hookman", 0) >= 3
		and count.get("dropper", 0) >= 2 and count.get("scrambler", 0) >= 2 and count.get("warden", 0) == 1 and count.get("lieutenant", 0) == 2 and count.get("repeater", 0) >= 3 and count.get("pike", 0) >= 5 and count.get("bulwark", 0) >= 4)

	# 1. the pike and the bulwark: the blow lands CUE frames after the glint, and the shield turns it
	# pressed 10 to 23 frames after the glint, as every blade's
	for kind: String in ["pike", "hookman", "dropper", "scrambler", "warden", "lieutenant"]:
		var plain := blows(kind, 160)
		var gap: int = int(plain.hurts[0]) - int(plain.cue) if plain.hurts.size() > 0 and plain.cue >= 0 else -1
		var good := []
		for n in range(1, 36):
			var r := blows(kind, 160, [n])
			if r.parries >= 1 and (r.hurts.is_empty() or int(r.hurts[0]) > int(r.cue) + Sim.CUE + 4):
				good.append(n)
		check("a %s's blow lands %d frames after its glint (got %d); the shield turns it pressed 10 to 23 frames after the glint (got %s)" %
			[kind, Sim.CUE, gap, str(good)], gap == Sim.CUE and good == range(10, 24))

	# 1b. the bulwark's bash is a strong one: no shield turns it, and a hop through it opens the bulwark
	var bash := blows("bulwark", 160)
	check("a bulwark's bash lands %d frames after it rears back" % (Sim.CUE + Sim.STRONG_HOLD),
		bash.hurts.size() > 0 and int(bash.hurts[0]) - int(bash.cue) == Sim.CUE + Sim.STRONG_HOLD)
	var shut := blows("bulwark", 160, [Sim.STRONG_HOLD + 16])
	check("... and a shield does not stop it (%d parries)" % shut.parries, shut.parries == 0 and shut.hurts.size() > 0)

	# 2. the pike's two thrusts: 28 frames apart if the first lands, 31 if the first is turned
	var open := blows("pike", 200)
	var gap_open: int = int(open.strikes[1]) - int(open.strikes[0]) if open.strikes.size() >= 2 else -1
	var turned := blows("pike", 200, [16])
	var gap_turned: int = int(turned.strikes[1]) - int(turned.strikes[0]) if turned.strikes.size() >= 2 else -1
	check("a pike's second thrust comes 28 frames after the first when it lands (got %d), 31 when it is turned (got %d), and it reels between" %
		[gap_open, gap_turned], gap_open == 28 and gap_turned == 31 and turned.reeled)
	# and the second is fair: turn the first, then the second, and she is not touched
	var both := blows("pike", 200, [16, 16 + 31])
	check("both thrusts of a pike can be turned, one after the other (%d parries, hurt %d times)" % [both.parries, both.hurts.size()],
		both.parries == 2 and both.hurts.is_empty())

	# 3. the bulwark's shield: a cut at its front glances off; from behind it bites, and so it does
	# from the front while it reels
	var pair := alone("bulwark", 30.0)
	var g: Sim = pair[0]
	var b: Sim.Foe = pair[1]
	var hp := b.hp
	g.step({"light": true})
	run(g, 20)
	var front_glanced := b.hp == hp
	# (it turns to face her as it walks, so the rule itself is asked: behind it, and above it)
	g.iris.x = b.x + 30.0
	b.facing = -1
	var behind_bit := not g._turned_aside(b, false)
	g.iris.x = b.x - 10.0
	b.facing = -1
	g.iris.y = b.y - 40.0
	var above_bit := not g._turned_aside(b, false)
	pair = alone("bulwark", 30.0)
	g = pair[0]
	b = pair[1]
	b.enter("stagger")
	g.step({"light": true})
	run(g, 20)
	var reeling_bit := b.hp < hp
	check("a bulwark's front turns a cut aside (%s); a cut from behind (%s), from above (%s), or at its front while it reels (%s) bites" %
		[front_glanced, behind_bit, above_bit, reeling_bit], front_glanced and behind_bit and above_bit and reeling_bit)

	# 4. the repeater looses two bolts, 20 frames apart; a clean parry frees her at once, so both can
	# be sent back
	pair = alone("thrower", 140.0, "repeater")
	g = pair[0]
	var r: Sim.Foe = pair[1]
	var looses := []
	var turned_back := 0
	for i in 400:
		var input := {}
		for bolt: Sim.Bolt in g.bolts:
			if not bolt.turned and bolt.vx < 0.0 and (bolt.x - g.iris.x) / absf(bolt.vx) <= 6.0 and g.iris.state == "free":
				input["parry"] = true
		g.step(input)
		if saw(g, "loose"):
			looses.append(g.frame)
		if looses.size() >= 2 and g.bolts.is_empty():
			break
	turned_back = g.parries
	var volley_gap: int = int(looses[1]) - int(looses[0]) if looses.size() >= 2 else -1
	check("a repeater looses two bolts %d frames apart (got %d), and both can be sent back (%d parried, %d hits)" %
		[int(r.spec.volley_gap), volley_gap, turned_back, g.taken],
		volley_gap == int(r.spec.volley_gap) and turned_back == 2 and g.taken == 0)

	# 6. the hookman's line drags her toward it, up the slope
	pair = alone("hookman", 120.0)
	g = pair[0]
	var h: Sim.Foe = pair[1]
	var from_x := g.iris.x
	var dragged := 0.0
	for i in 200:
		g.step()
		if saw(g, "hurt"):
			run(g, 18)
			dragged = g.iris.x - from_x
			break
	check("a landed hook drags her toward the hookman (%.0f px) and costs one (health %d)" % [dragged, g.iris.hp],
		dragged > 30.0 and g.iris.hp == Sim.MAX_HP - 1)

	# 7. a dropper lets go only over her; walking on at a run takes her out from under it
	pair = alone("dropper", 120.0)
	g = pair[0]
	var d: Sim.Foe = pair[1]
	run(g, 60)
	var waited := d.state == "hang"
	for i in 120:
		g.step({"right": true})
	check("a dropper hangs while she is not under it (%s), and someone who walks on under it is not crushed (hurt %d)" % [waited, g.taken],
		waited and g.taken == 0 and d.state != "hang")

	# 8. a scrambler runs her down: fast across open ground, and it strikes
	pair = alone("scrambler", 200.0)
	g = pair[0]
	var sc: Sim.Foe = pair[1]
	var from := sc.x
	run(g, 240)
	check("a scrambler runs her down (from %.0f to %.0f, she stands at %.0f) and strikes (%d hurts)" % [from, sc.x, g.iris.x, g.taken],
		sc.x < from - 100.0 and g.taken >= 1)

	# 9. the Gate Warden: worn down, it swings twice, 30 frames apart, the second costing one
	pair = alone("warden", 40.0)
	var gw: Sim = pair[0]
	var w: Sim.Foe = pair[1]
	w.hp = int(w.spec.hp) / 2
	w.awake = true
	var strikes := []
	for i in 300:
		gw.step()
		if w.state == "strike" and w.t == 1:
			strikes.append(gw.frame)
		if strikes.size() >= 2:
			break
	var pair_gap: int = int(strikes[1]) - int(strikes[0]) if strikes.size() >= 2 else -1
	check("the Gate Warden worn down swings twice, 30 frames apart (got %d)" % pair_gap, pair_gap == 30)

	# 10. the Standard Guard: the two lieutenants' thrusts land 28 frames apart, and 18 once one is hurt
	for hurt: bool in [false, true]:
		pair = alone("lieutenant", 70.0)
		var gs: Sim = pair[0]
		var l1: Sim.Foe = pair[1]
		var l2: Sim.Foe = l1.partner
		gs.iris.x = (l1.x + l2.x) / 2.0
		gs.iris.y = gs.stand_y(gs.iris.x)
		gs.iris.hp = 99
		if hurt:
			l2.hp -= 1
		var lands := []
		for i in 400:
			gs.step()
			for f: Sim.Foe in [l1, l2]:
				if f.state == "strike" and f.t == 1:
					lands.append(gs.frame)
			if lands.size() >= 2:
				break
		var gap: int = int(lands[1]) - int(lands[0]) if lands.size() >= 2 else -1
		check("the Standard Guard's two thrusts land %d frames apart%s (got %d)" % [18 if hurt else 28, " once one is hurt" if hurt else "", gap],
			gap == (18 if hurt else 28))

	# 5. a hound is a beast run harder: faster to charge, quicker to come again
	check("a hound charges faster (%.1f) and rests less (%d) than a beast (%.1f, %d)" %
		[float(Sim.FOES.hound.charge_speed), int(Sim.FOES.hound.rest), float(Sim.FOES.beast.charge_speed), int(Sim.FOES.beast.rest)],
		float(Sim.FOES.hound.charge_speed) > float(Sim.FOES.beast.charge_speed) and int(Sim.FOES.hound.rest) < int(Sim.FOES.beast.rest))


# The run out past the bearer's gate, and the return rooms.
func drop_tests() -> void:
	var lv := Sim.level("red")
	var g := Sim.new("red")
	var drop: Array = lv.drop
	# 1. past the gate, a foe every few strides, the last beast past them, all asleep until the red
	# is hers; the way out beyond, on the same ground
	var on_run := 0
	var last_x := -1.0
	for f: Sim.Foe in g.foes:
		if f.x > float(drop[0]) and f.x < float(drop[1]) and f.wakes == "red":
			on_run += 1
		if f.kind == "beast" and f.wakes == "red" and f.spec == Sim.FOES.beast:
			last_x = f.x
	check("the run out: %d foes past the gate asleep until the red, the last beast past them (%.0f), the way out beyond (%.0f)" % [on_run, last_x, float(lv.exit)],
		on_run == 3 and last_x > float(drop[1]) and float(lv.exit) > last_x and absf(g.stand_y(float(lv.exit)) - g.stand_y(float(drop[0]))) < 0.5)
	# 1b. their blows carry the red once it is hers (the shield must be red to turn them); a wave's stay plain
	var rg := Sim.new("red")
	rg.grant("red")
	var plain: Sim.Foe = rg._place_foe({"kind": "pike"}, float(rg.field.x) + 900.0)
	run(rg, 2)
	var run_out_red := true
	for f: Sim.Foe in rg.foes:
		if f.wakes == "red":
			run_out_red = run_out_red and f.color == "red"
	check("once the red is hers the run out's foes strike in red (%s), and a wave's pike stays plain (%s)" % [run_out_red, plain.color],
		run_out_red and plain.color == "")
	# 2. the return rooms: shut until the slash, and each opened by it from in front of its door
	var rooms := {"shed": 2, "playbill": 3}
	for id: String in rooms:
		var i: int = rooms[id]
		var sx := float(lv.seals[i].x)
		var shut: bool = not Sim.new("red").seals[i].open
		check("the %s is shut, and a slash in front of it opens it" % id,
			lv.seals[i].id == id and shut and slash_opens(sx - 30.0, g.stand_y(sx - 30.0), 1, i))


func _init() -> void:
	gray_tests()
	red_tests()
	field_tests()
	garrison_tests()
	drop_tests()
	cue_tests()
	bearer_tests()
	keeper_and_husk_tests()
	beast_tests()
	ground_tests()
	hand_tests()
	red_parry_tests()
	kneel_tests()
	village_tests()
	follow_up_tests()
	last_beast_tests()
	home_tests()
	pickup_tests()
	bot_tests()
	slide_dash_attack_tests()
	cancel_tests()
	lesson_tests()
	hazard_tests()
	rising_tests()
	air_tests()
	plunge_tests()
	riposte_tests()
	momentum_tests()
	slide_tests()
	dash_tests()
	vault_tests()
	repair_tests()
	play("gray", 60 * 300, ["mate_jump", "sit", "lantern", "mate_hit", "music", "silence", "redflash", "axe", "court", "keeper_down", "spark"],
		["vault", "slide", "full_speed", "airdash", "launch", "hang", "bounce", "chop_land", "riposte light", "riposte heavy", "swing slide_cut"])
	# the field is long and busy, so the bot is given 1,100 s and a few hits
	play("red", 60 * 1100, ["herd_show", "lantern", "front", "bearer_down", "absorb", "red_returns", "seal_open", "herd_last", "exit"],
		["vault", "slide", "under bolt", "airdash", "riposte heavy", "full_speed"], 10)   # the bulwarks are hopped through now, and the bot minds no bolts while it does
	play("home", 60 * 120, ["home"])
	mash()
	# back at the lantern, nothing she was in the middle of comes with her
	var r := Sim.new()
	r.tow = 20
	r.iris.guard_bar = 0.0
	r.iris.queued = true
	r.iris.buf_jump = 5
	r._respawn()
	check("she comes back with no hook on her, her guard whole and no press waiting",
		r.tow == 0 and r.iris.guard_bar == float(Sim.GUARD_BAR.max) and not r.iris.queued and r.iris.buf_jump == 0)
	print("%d failed" % failures)
	quit(1 if failures else 0)
