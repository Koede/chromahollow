extends SceneTree
## The six leaning mixed colors (tertiary.gd): that each is made by its chord, that it is locked
## until its way is open, that none parries, and what each does once worn, tried in the
## stage-hands' room (tertiary_room.json).
## Run: godot --headless --path godot -s tests/test_tertiary.gd

const Sim := preload("res://sim.gd")
const Colors := preload("res://colors.gd")
const Tertiary := preload("res://tertiary.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


func room() -> Sim:
	return Sim.new("tertiary_room")


func put(g: Sim, x: float, y := 1.0e9) -> void:
	g.iris.x = x
	g.iris.y = g.stand_y(x) if y > 1.0e8 else y
	g.iris.vx = 0.0
	g.iris.vy = 0.0
	g.iris.on_ground = true


func wear(g: Sim, c: String) -> void:
	g.step({"color": c})
	g.step({})


func wait(g: Sim, n: int) -> void:
	for i in n:
		g.step({})


func saw(g: Sim, type: String) -> bool:
	for e: Dictionary in g.events:
		if e.type == type:
			return true
	return false


## Three sword cuts in a row, as a player presses them, collecting every event.
func chain(g: Sim, cuts := 3) -> Dictionary:
	var seen := {}
	var n := 0
	for i in 400:
		var press := {}
		if n < cuts and (g.iris.state == "free" or (g.phase() == "recovery" and g.iris.state == "light" and g.iris.combo < 2)):
			press = {"light": true}
			n += 1
		g.step(press)
		for e: Dictionary in g.events:
			seen[e.type] = int(seen.get(e.type, 0)) + 1
		if n >= cuts and g.iris.state == "free":
			break
	return seen


func _init() -> void:
	# the wheel: each tertiary is its chord, held then added late
	for id: String in Tertiary.OWNERS:
		var row := Colors.row(id)
		check("%s is a tertiary of the wheel" % id, row.tier == "tertiary" and not row.is_empty())
	check("the six are the wheel's six tertiaries", Tertiary.OWNERS.size() == 6 and Colors.ids().filter(func(c: String) -> bool: return Colors.tier(c) == "tertiary").size() == 6)
	check("a late second key makes the tertiary leaning toward the first", Colors.from_chord("yellow", "blue", 12) == "lime" and Colors.from_chord("blue", "yellow", 12) == "teal"
		and Colors.from_chord("red", "yellow", 12) == "vermilion" and Colors.from_chord("yellow", "red", 12) == "amber"
		and Colors.from_chord("blue", "red", 12) == "indigo" and Colors.from_chord("red", "blue", 12) == "magenta")

	# the lock: owned, and the way to it open
	var lock := Sim.new("gray")
	lock.grant("lime")
	check("owning lime without yellow and green does not unlock it", not lock.wearable("lime"))
	lock.grant("yellow")
	lock.grant("green")
	check("with its primary and its secondary it does", lock.wearable("lime"))
	check("a tertiary she does not own is locked", not lock.wearable("teal"))

	var g := room()
	for id: String in Tertiary.OWNERS:
		wear(g, id)
		check("the room lets her wear %s" % id, g.iris.stance == id)
		g.step({"parry": true})
		g.step({})
		check("... and the shield key does nothing in it", g.iris.state != "parry" and g.iris.state != "guard")
	wear(g, "")

	# the debug room's objects
	check("the room loads its rust wall, curtain, ring, barge and stars", g.tert.rusts.size() == 1 and g.tert.curtains.size() == 1
		and g.tert.rings.size() == 1 and g.tert.barges.size() == 1 and g.tert.stars.size() == 3)

	# vermilion: the rust-cut breaks the rust
	var v := room()
	put(v, 170.0)
	wear(v, "vermilion")
	chain(v, 2)
	check("two cuts leave the rust standing", not v.tert.rust("r1").open)
	wait(v, 60)
	var vs := chain(v, 3)
	check("the third, rust-cut breaks the rusted wall", v.tert.rust("r1").open and vs.has("rust_break"))
	check("... and it was a wall until then", not Sim.new("tertiary_room").blocks.filter(func(b: Dictionary) -> bool: return b.kind == "rust" and b.open).size() > 0)
	var vr := room()
	put(vr, 170.0)
	wear(vr, "red")
	chain(vr, 3)
	check("the red slash does not break rust", not vr.tert.rust("r1").open)
	check("the rust-cut hits harder than the ordinary third cut", Tertiary.THIRD.vermilion.damage > Sim.LIGHT[2].damage and Tertiary.THIRD.vermilion.reach > Sim.LIGHT[2].reach)

	# lime: the third cut plants a spring, the spring throws her to the high ledge
	var l := room()
	put(l, 400.0)
	wear(l, "lime")
	var ls := chain(l, 3)
	check("the third lime cut plants a spring ahead of her", ls.has("spring_plant") and l.tert.springs.size() == 1)
	var sx: float = l.tert.springs[0].x
	check("... about a cut's step in front of her feet", absf(sx - (400.0 + Tertiary.SPRING_AHEAD)) < 12.0)
	put(l, sx - 40.0)
	var up := false
	var top := 150.0
	for i in 40:
		l.step({"right": true})
	for i in 200:
		l.step({"jump": true} if i == 0 else {})
		top = minf(top, l.iris.y)
	check("walking onto the spring throws her much higher than a jump", top < 150.0 - 90.0)
	var plain := room()
	put(plain, 400.0)
	var ptop := 150.0
	for i in 160:
		plain.step({"jump": true} if i == 0 else ({"jump": true} if i == 14 else {}))
		ptop = minf(ptop, plain.iris.y)
	check("... where a double jump alone reaches less than the ledge's 130", ptop > 150.0 - 105.0)
	var l2 := room()
	put(l2, 300.0)
	wear(l2, "lime")
	chain(l2, 3)
	wait(l2, 30)
	chain(l2, 3)
	check("only two springs stand at once", l2.tert.springs.size() <= Tertiary.SPRING_MAX)
	wait(l2, Tertiary.SPRING_LIFE + 5)
	check("a spring is gone after its time", l2.tert.springs.size() == 0)

	# amber: resin halves a foe's speed
	var a := room()
	var husk: Sim.Foe = a.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "husk")[0]
	put(a, husk.x - 22.0)
	husk.awake = true
	wear(a, "amber")
	var amber_seen := chain(a, 1)
	check("an amber cut leaves the foe in resin", amber_seen.has("resin") and husk.resin > 0)
	var a2 := room()
	var h2: Sim.Foe = a2.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "husk")[0]
	h2.resin = 120
	h2.awake = true
	h2.lo = h2.x - 300.0
	put(a2, h2.x - 120.0)
	var x0 := h2.x
	wait(a2, 60)
	var slow := absf(h2.x - x0)
	var a3 := room()
	var h3: Sim.Foe = a3.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "husk")[0]
	h3.awake = true
	h3.lo = h3.x - 300.0
	put(a3, h3.x - 120.0)
	var y0 := h3.x
	wait(a3, 60)
	var fast := absf(h3.x - y0)
	check("a foe in resin covers about half the ground", fast > 5.0 and slow < fast * 0.7)

	# teal: the cut draws the foe in; the undertow pulls the barge
	var t := room()
	var th: Sim.Foe = t.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "husk")[0]
	th.awake = false
	th.x = 1700.0
	put(t, 1670.0)
	wear(t, "teal")
	var before := absf(th.x - t.iris.x)
	t.iris.facing = 1
	chain(t, 1)
	check("a teal cut draws a foe toward her", absf(th.x - t.iris.x) < before or th.state == "dead")
	var tb := room()
	put(tb, 670.0)
	wear(tb, "teal")
	var ts := chain(tb, 3)
	check("the third, undertow cut at the ring pulls the barge", tb.tert.barge("b1").pulled and ts.has("barge_pull"))
	wait(tb, 200)
	check("the barge comes in to the near dock and waits", tb.tert.barge("b1").x < 706.0 and tb.tert.barge("b1").state == "dock")
	wait(tb, 300)
	check("it does not leave without her", tb.tert.barge("b1").state == "dock")
	put(tb, 720.0)
	wait(tb, 40)
	check("once she is aboard it sets out and carries her", tb.tert.barge("b1").state == "going" and tb.iris.x > 724.0)
	wait(tb, 200)
	check("to the far bank, where it rests", tb.tert.barge("b1").state == "far" and absf(tb.tert.barge("b1").x - 856.0) < 1.0 and tb.iris.y < 151.0 and tb.iris.x > 840.0)
	var tn := room()
	put(tn, 200.0)
	wear(tn, "teal")
	chain(tn, 3)
	check("an undertow away from the ring pulls nothing", not tn.tert.barge("b1").pulled)
	# indigo: the stars are solid only while she wears it
	var i := room()
	wait(i, 2)
	var plat0 := i.platforms.size()
	check("without indigo the stars are not ledges", i.platforms.size() == plat0 and not i.tert.stars_solid())
	wear(i, "indigo")
	check("in indigo they are", i.platforms.size() == plat0 + 3 and i.tert.stars_solid())
	wear(i, "")
	wait(i, Tertiary.STAR_GRACE + 3)
	check("... and gone again a moment after she takes it off", i.platforms.size() == plat0)
	var il := room()
	var ih: Sim.Foe = il.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "husk")[0]
	ih.awake = true
	ih.lull = 40
	put(il, ih.x - 40.0)
	wait(il, 30)
	check("a lulled foe does not wind up", ih.state != "windup" and ih.state != "strike")

	# magenta: every fourth landed cut is an ovation, and an ovation opens the curtains
	var m := room()
	var mm: Array = m.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "mannequin")
	put(m, 1405.0)
	wear(m, "magenta")
	m.iris.facing = 1
	var ms := chain(m, 4)
	check("magenta's fourth landed cut in a row is an ovation", ms.has("ovation"))
	check("... near the curtains it opens them", m.tert.curtain("c1").open == (absf(1506.0 - m.iris.x) <= Tertiary.OVATION_REACH))
	var m2 := room()
	put(m2, 1440.0)
	wear(m2, "magenta")
	m2.iris.facing = 1
	for k in 4:
		m2.tert.landed(m2.foes[0], 1, false, "cut", Vector2.ZERO)
	check("an ovation within reach opens the curtain for good", m2.tert.curtain("c1").open and m2.blocks[m2.tert.curtain("c1").block].open)
	m2.tert.landed(m2.foes[0], 1, false, "cut", Vector2.ZERO)
	m2.tert.hurt()
	check("a hit taken ends the run", m2.tert.flourish == 0)

	# a world can use any of these anywhere: the stance works outside the room as well
	var gray := Sim.new("gray")
	check("every stage has the tertiary rules ready", gray.tert != null and gray.tert.springs.is_empty())

	print("%d failed" % failures)
	quit(failures)
