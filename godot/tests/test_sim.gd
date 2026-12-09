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
	g.iris.x = 1520.0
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

	g = in_the_open()
	g.step({"dodge": true})
	run(g, 20)
	var back := 1520.0 - g.iris.x
	g = in_the_open()
	g.step({"dodge": true, "right": true})
	run(g, 20, {"right": true})
	check("the hop is a short step back (%.0f px) and a longer one forward" % back,
		back > 30.0 and back < 60.0 and g.iris.x - 1520.0 > 70.0)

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

	g = about_to_be_hit()
	g.has_axe = true
	g.step({"parry": true})
	g.step()
	g.step({"heavy": true})
	var at_once := g.iris.state == "heavy" and g.iris.swap == 0
	g = about_to_be_hit()
	g.has_axe = true
	g.iris.x = 1700.0  # too far for the cut to land
	g.step({"parry": true})
	g.step()
	g.step({"light": true})
	run(g, 5)
	g.step({"heavy": true})
	run(g, 12)
	check("nor after a parry, at once or through a cut that missed",
		at_once and g.iris.state == "heavy" and g.iris.swap == 0)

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
	run(g, Sim.SOB_FRAMES + 150)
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
	for i in 400:
		g.step({"right": g.iris.x < g.bearer.x})
	check("she kneels at the banner and takes the red: the first stripe, the red stance",
		g.has_red and g.stripes == 1 and g.iris.stance == "red" and g.iris.state == "free")

	# the slash: the third cut in red opens what is sealed; nothing else does
	var gate := g.seals[1] as Dictionary
	g.iris.x = float(gate.x) - 20.0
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
		shut_in_gray and shut_on_first_cut and gate.open and g.solids.size() == g.blocks.size() - 1)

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
			g.iris.free = 60  # the axe comes out without its reach-back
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
	g.iris.free = 60
	g.iris.x = k.x - 40.0
	g.step({"heavy": true})
	run(g, 45)
	check("the bell turns the axe aside too; it bites only while the keeper reels, and then to the full",
		turned_aside and k.hp == int(k.spec.hp) - int(Sim.HEAVY.damage))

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
	g.skip_to("after" if k == 3 else "")
	var bot := Bot.new()
	var beasts := beasts_of(g)
	var b: Sim.Foe = beasts[k]
	var woke := -1
	while g.frame < 6000 and g.iris.x < b.hi + 80.0 and not g.done:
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
	while g.frame < 8000 and g.iris.x < until_x and not g.done:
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


func beast_tests() -> void:
	var first_three := walked_past("", 3010.0)
	var the_last := walked_past("after", 3900.0)
	check("someone who only walks right is caught by every beast (caught by %s, and past the gate by %s)" % [str(first_three), str(the_last)],
		first_three == [1, 2, 3] and the_last == [4])

	# someone who stops when a beast wakes and then walks on: however long she waits, it catches her
	var missed_by := []
	for k in 4:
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
	g.iris.x = 2010.0
	g.iris.y = g.ground - 14.0
	g.iris.on_ground = false
	g.iris.jumps = 0
	g._hurt(1, -2.6, Vector2(2010.0, g.ground - 36.0), "husk")
	var fell := false
	for i in 120:
		g.step()
		fell = fell or saw(g, "fell")
	check("a blow taken in mid-air over a pit still drops her", fell)

	# the hop back is the safe step: begun in the air just past the lip (as she comes down from the
	# jump over the pit, say, with a husk already winding up) it still does not carry her in
	var back_in := false
	for up: float in [6.0, 26.0, 40.0]:
		g = Sim.new()
		g.skip_to("ruins")
		for f: Sim.Foe in g.foes:
			if f.kind == "husk":
				f.enter("dead")
				f.t = 999
		g.iris.x = float(g.pits[0][1]) + 3.0
		g.iris.y = g.ground - up
		g.iris.on_ground = false
		g.iris.facing = 1
		g.step({"dodge": true})
		var hopped_back := g.iris.state == "dodge" and g.iris.dodge_dir == -1
		for i in 80:
			g.step()
			back_in = back_in or saw(g, "fell")
		back_in = back_in or not hopped_back
	check("a hop back begun in the air just past a pit's lip does not carry her in", not back_in)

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
	check("the gate still opens from either side", slash_opens(3400.0, 124.0, 1, 1) and slash_opens(3460.0, 124.0, -1, 1))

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
			if block.kind == "palisade" and (block.rect as Rect2).size.y > 60.0:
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
		g.iris.x = 3400.0
		g.iris.y = g.stand_y(3400.0)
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
		axe_out = axe_out or (parry_at >= 0 and g.iris.state == "heavy")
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
	g.sable.x = 1759.0
	g.sable.enter("approach")
	g.iris.x = 1759.0 + side * 43.0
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
		for i in 700:
			g.step()
			if g.led:
				states[g.iris.state] = true
			if g.iris.state == "pickup" and knelt.is_empty():
				knelt = [g.iris.x, g.iris.facing, g.frame]
		by_herself = by_herself and g.has_axe and g.axe_dir == -side and knelt.size() == 3 and absf(knelt[0] - (1759.0 + side * Sim.AXE_STAND)) < 0.1 \
			and knelt[1] == -side and knelt[2] - flash >= WEPT and knelt[2] - flash < WEPT + 30 and states.keys() == ["free"]
	check("touching nothing, once she has wept she is walked to the haft end of the axe and kneels facing it, from either side", by_herself)

	# Sable winds up from 46 px away, so where she took the third parry and stayed is that far
	var g := at_the_flash(-1)
	g.iris.x = 1759.0 - 46.0
	var stayed := until_she_kneels(g, {}, 700)
	check("standing still where she took the third parry, 46 px from the axe, she is still walked to it and kneels",
		stayed.size() == 3 and absf(stayed[0] - 1729.0) < 0.1 and stayed[1] == 1)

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
	g.iris.x = 1759.0 - 20.0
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
	g.iris.x = 1640.0
	run(g, WEPT + 20)
	var waited := g.iris.state == "free" and not g.led
	var knelt := until_she_kneels(g, {"right": true}, 300)
	var from_left: bool = waited and knelt.size() == 3 and absf(knelt[0] - 1729.0) < 0.1 and knelt[1] == 1
	g = at_the_flash(-1)
	g.iris.x = 1870.0
	run(g, WEPT + 20)
	knelt = until_she_kneels(g, {"left": true}, 300)
	check("running straight through the axe from either end of the yard still ends in the same kneel",
		from_left and knelt.size() == 3 and absf(knelt[0] - 1729.0) < 0.1 and knelt[1] == 1)

	# while she is led nothing she presses counts
	g = at_the_flash(-1)
	g.iris.x = 1759.0 + 44.0  # the far side of the axe from where she will kneel: a long lead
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
		obeyed and g.iris.state == "pickup" and absf(g.iris.x - 1729.0) < 0.1 and g.iris.facing == 1)

	# a blow ends the lead; when she is up again she is taken there after all
	g = at_the_flash(-1)
	g.iris.x = 1759.0 + 44.0
	for i in 600:
		if g.led:
			break
		g.step()
	g.step()
	g._hurt(0, -1.0, Vector2(g.iris.x, g.iris.y - 20.0), "husk")  # knocked toward the axe
	var ended := not g.led and g.iris.state == "hurt"
	run(g, 220)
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
			b.x = 3240.0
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


# ---------------------------------------------------------------- the bot

# Runs the bot until she is past `x` (or `limit` frames). Returns whether she got there.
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
		and absf(g.sable.x - g.iris.x) <= 30.0)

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


func bot_gets_past(g: Sim, x: float, limit: int) -> bool:
	var bot := Bot.new()
	for i in limit:
		g.step(bot.decide(g))
		if g.iris.x > x:
			return true
	return false


func bot_tests() -> void:
	# a foe she cannot reach is no reason to turn back: beyond the yard's lock, behind the ruin wall,
	# behind the bank in the Red Kingdom, or a bolt thrower she has got behind
	var g := at_the_flash(-1)  # the axe lies in the closed yard
	g.iris.x = 1610.0
	var outside: Sim.Foe = g.foes[1]  # the second field husk, awake just outside the yard
	outside.enter("approach")
	outside.x = 1530.0
	var yard_ok := bot_gets_past(g, 2010.0, 3000)
	g = Sim.new()
	g.skip_to("ruins")
	var husk: Sim.Foe = null
	for f: Sim.Foe in g.foes:
		if f.kind == "husk" and absf(f.x - 2100.0) < 1.0:
			husk = f
	husk.x = 2140.0
	husk.enter("approach")
	g.iris.x = 2190.0
	var wall_ok := bot_gets_past(g, 2410.0, 3000)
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


func play(stage: String, limit: int, order: Array) -> void:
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
		each_in_turn = each_in_turn and lit[i][0] == i + 1 and absf(float(lit[i][1]) - float(g.lanterns[i + 1])) < 7.0
	check("... lighting every lantern in turn, each as it passes it (%d of %d)" % [lit.size(), g.lanterns.size() - 1], each_in_turn)
	check("... and standing still while it waits to kneel (%d turns), with nothing pressed while it is led" % turns,
		turns <= 3 and pressed_while_led == 0)


func mash() -> void:
	# mash the keys from every starting point: nothing may break, stick or leave the stage
	var known := ["free", "light", "heavy", "parry", "dodge", "hurt", "shove", "dead", "pickup", "take", "end", "sit", "sob"]
	var longest := {"light": 80, "heavy": 90, "parry": 40, "dodge": 30, "hurt": 40, "shove": 30, "dead": Sim.DEAD_FRAMES + 2,
		"pickup": Sim.PICKUP_FRAMES + 2, "take": Sim.TAKE_KNEEL + Sim.ABSORB_FRAMES + Sim.TAKE_RISE + 2, "sit": Sim.SIT_FRAMES + 2, "sob": Sim.SOB_FRAMES + 2}
	var broken := ""
	var runs := 0
	var starts := [["gray", "rooftops"], ["gray", "field"], ["gray", "yard"], ["gray", "ruins"], ["gray", "court"], ["gray", "spark"],
		["red", ""], ["red", "trench"], ["red", "siege"], ["red", "tower"], ["red", "front"], ["red", "after"]]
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
					keys_down = {"left": randf() < 0.3, "right": randf() < 0.6}
				var input := keys_down.duplicate()
				for key: String in ["jump", "light", "heavy", "parry", "dodge", "red", "gray"]:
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
				elif is_nan(p.x) or is_nan(p.y) or p.x < 0.0 or p.x > g.width or p.y > g.ground + 80.0 or p.y < -400.0:
					broken = "left the stage at %.0f, %.0f" % [p.x, p.y]
				elif p.hp < 0 or p.hp > Sim.MAX_HP:
					broken = "health %d" % p.hp
				elif g.locked.x >= 0.0 and (p.x < g.locked.x - 0.01 or p.x > g.locked.y + 0.01):
					broken = "escaped a locked fight"
				for f: Sim.Foe in g.foes:
					if g._beside_her(f) or f.state == "intro_come" or f.state == "intro_sling":
						# Sable in the village goes where Iris goes, roofs and all, but never off the stage
						if is_nan(f.x) or f.x < 0.0 or f.x > g.width or f.y > g.ground + 0.01 or f.y < -400.0:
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


func _init() -> void:
	gray_tests()
	red_tests()
	cue_tests()
	bearer_tests()
	keeper_and_husk_tests()
	beast_tests()
	ground_tests()
	hand_tests()
	red_parry_tests()
	kneel_tests()
	village_tests()
	bot_tests()
	play("gray", 60 * 300, ["mate_jump", "sit", "lantern", "mate_hit", "music", "silence", "redflash", "axe", "court", "keeper_down", "spark"])
	play("red", 60 * 400, ["herd_show", "lantern", "front", "bearer_down", "absorb", "red_returns", "seal_open", "herd_last", "exit"])
	mash()
	print("%d failed" % failures)
	quit(1 if failures else 0)
