extends SceneTree
## The six leaning mixed colors' worlds (vermilion.json ... magenta.json, made by tools/gen_tertiary.py):
## that each loads and lints, that each gate stands until its color's power opens it, that its keeper
## can be beaten by the bot, and that beating it gives the color and ends the stage.
## Run: godot --headless --path godot -s tests/test_tertiary_worlds.gd

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")
const Colors := preload("res://colors.gd")
const Tertiary := preload("res://tertiary.gd")

var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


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


func in_pit(lv: Dictionary, x: float) -> bool:
	for p: Array in lv.pits:
		if x >= float(p[0]) - 4.0 and x <= float(p[1]) + 4.0:
			return true
	return false


## Hold right for n frames (or left when dir is -1); returns where she ends.
func walk(g: Sim, dir: int, n: int) -> float:
	for i in n:
		g.step({"right": dir > 0, "left": dir < 0})
	return g.iris.x


## Three cuts as a player presses them (the chain's third, on the ground).
func cuts(g: Sim, n := 3) -> void:
	var made := 0
	for i in 300:
		var press := {}
		if made < n and (g.iris.state == "free" or (g.phase() == "recovery" and g.iris.state == "light" and g.iris.combo < 2)):
			press = {"light": true}
			made += 1
		g.step(press)
		if made >= n and g.iris.state == "free":
			return


func keeper(g: Sim) -> Sim.Foe:
	return g.tert_boss


## Cross a stretch of ledges the way a player does: walk to the near edge of the ledge, jump toward the
## middle of the next, steer onto it.
func hop_across(g: Sim, to_x: float, frames: int) -> void:
	var p := g.iris
	var target := -1.0
	for i in frames:
		var press := {}
		if p.on_ground and p.state == "free":
			var nxt: Rect2 = Rect2()
			var found := false
			for r: Rect2 in g.platforms:
				if r.position.x > p.x - 4.0 and (not found or r.position.x < nxt.position.x) and r.position.y < p.y + 40.0:
					nxt = r
					found = true
			if found:
				target = nxt.position.x + nxt.size.x * 0.5
				var edge: float = nxt.position.x
				var floor_ahead := g.floor_at(p.x + 14.0, p.y - 2.0)
				if floor_ahead == INF or floor_ahead > p.y + 10.0 or edge - p.x < 40.0:
					press = {"right": true, "jump": true} if floor_ahead == INF or floor_ahead > p.y + 10.0 else {"right": true}
				else:
					press = {"right": true}
			else:
				press = {"right": true}
		else:
			press = {"right": p.x < target}
		g.step(press)
		if p.x >= to_x:
			return


func _init() -> void:
	for id: String in Tertiary.OWNERS:
		var lv := Sim.level(id)
		var g := Sim.new(id)
		check("%s: the stage loads, with the keeper asleep in its arena" % id, Sim.STAGES.has(id) and g.tert_boss != null
			and g.tert_boss.x > float(lv.arena[0]) and g.tert_boss.x < float(lv.arena[1]) and not g.tert_boss.awake)
		check("%s: she comes in with the colors its way needs, and not the color" % id,
			g.owns("red") or g.owns("blue") or g.owns("yellow"))
		check("%s: the color is lent to her for the world, and wearable" % id, g.lent.has(id) and g.owns(id) and g.wearable(id))
		var lint := true
		for lx: float in lv.lanterns:
			lint = lint and not in_pit(lv, lx)
		for f: Dictionary in lv.foes:
			lint = lint and not in_pit(lv, float(f.x))
		check("%s: no lantern and no foe stands in a pit" % id, lint)
		check("%s: the way out lies past the arena" % id, float(lv.exit) > float(lv.arena[1]) - 40.0 and float(lv.arena[1]) <= float(lv.width))
		check("%s: it has its own gating objects" % id, lv.has("rusts") or lv.has("combs") or lv.has("platforms") and id == "lime" or lv.has("barges") or lv.has("stars") or lv.has("curtains"))

	# ---- vermilion: the rust walls
	var v := Sim.new("vermilion")
	var rx: float = v.tert.rusts[0].x
	put(v, rx - 60.0)
	wear(v, "vermilion")
	check("vermilion: a plain walk stops at the rust wall", walk(v, 1, 120) < rx)
	cuts(v, 2)
	check("vermilion: two cuts leave it standing", not v.tert.rust("r1").open)
	wait(v, 40)
	put(v, rx - 40.0)
	cuts(v, 3)
	check("vermilion: the third cut breaks it", v.tert.rust("r1").open)
	check("vermilion: and she walks through", walk(v, 1, 90) > rx + 20.0)
	var vj := Sim.new("vermilion")
	put(vj, rx - 40.0)
	var top := 150.0
	for i in 120:
		vj.step({"right": true, "jump": i % 20 == 0})
		top = minf(top, vj.iris.y)
	check("vermilion: and no jump clears it", vj.iris.x < rx + 8.0)

	# ---- amber: the honeycomb
	var a := Sim.new("amber")
	var comb: Dictionary = a.tert.comb("k1")
	put(a, float(comb.x) - 60.0)
	check("amber: the honeycomb stands", walk(a, 1, 120) < float(comb.x))
	var mid := float(comb.x) + 8.0
	var near: Array = a.foes.filter(func(f: Sim.Foe) -> bool: return f.kind == "husk" and absf(f.x - mid) < Tertiary.COMB_RADIUS)
	near[0].resin = 100
	a.step({})
	check("amber: one foe in resin does not open it", not a.tert.comb("k1").open)
	near[1].resin = 100
	a.step({})
	check("amber: two in resin at once do", a.tert.comb("k1").open)
	put(a, float(comb.x) - 40.0)
	check("amber: and she walks through", walk(a, 1, 90) > float(comb.x) + 20.0)

	# ---- lime: the springs
	var l := Sim.new("lime")
	var wx: float = l.solids[0].position.x
	put(l, wx - 130.0)
	var plain_top := 150.0
	for i in 150:
		l.step({"right": true, "jump": i % 12 == 0})
	check("lime: no jump clears the tall wall", l.iris.x < wx)
	var l2 := Sim.new("lime")
	put(l2, wx - 160.0)
	wear(l2, "lime")
	l2.iris.facing = 1
	cuts(l2, 3)
	check("lime: the third cut plants a spring", l2.tert.springs.size() == 1)
	put(l2, wx - 160.0)
	var got := false
	var best := 150.0
	for i in 140:
		var press := {"right": true}
		if l2.iris.vy > -0.2 and not l2.iris.on_ground and l2.iris.jumps > 0 and l2.iris.y < 100.0:
			press["jump"] = true
		l2.step(press)
		best = minf(best, l2.iris.y)
		if l2.iris.x > wx + 20.0 and l2.iris.y < 60.0:
			got = true
	check("lime: the spring and the double jump put her on the far ledge over the wall", got)

	# ---- teal: the barges
	var t := Sim.new("teal")
	var lip: float = t.level("teal").pits[0][0]
	var ring: float = t.tert.rings[0].x
	put(t, lip - 60.0)
	var cross := false
	var hop := Sim.new("teal")
	put(hop, lip - 30.0)
	for i in 200:
		hop.step({"right": true, "jump": hop.iris.on_ground, "dash": true})
		if hop.iris.x > lip + 270.0:
			cross = true
	check("teal: without the barge no run, jump and dash crosses the pit", not cross)
	wear(t, "teal")
	put(t, ring + 20.0)
	t.iris.facing = 1
	cuts(t, 3)
	check("teal: the third cut beside the ring pulls the barge", t.tert.barge("b1").pulled)
	t = Sim.new("teal")
	put(t, ring + 20.0)
	wear(t, "teal")
	t.iris.facing = 1
	cuts(t, 3)
	wait(t, 200)
	check("teal: the barge comes to the near dock and waits for her", t.tert.barge("b1").state == "dock" and absf(t.tert.barge("b1").x - 646.0) < 1.0)
	put(t, lip - 12.0)
	var jumped := false
	for k in 60:
		var go: bool = t.iris.x >= lip - 4.0 and not jumped and t.iris.on_ground
		if go:
			jumped = true
		t.step({"right": t.iris.x < (lip + 10.0 if jumped else lip + 24.0), "jump": go})
	var aboard: bool = t.iris.on_ground and t.iris.y < 151.0 and t.iris.x > lip + 6.0
	var x_board: float = t.iris.x
	wait(t, 100)
	check("teal: she steps aboard and is carried out over the water", aboard and t.iris.x > x_board + 60.0 and t.iris.y < 151.0)
	wait(t, 120)
	walk(t, 1, 90)
	check("teal: and walks off on the far side", t.iris.x > float(t.level("teal").pits[0][1]) + 10.0 and t.iris.y < 151.0)
	var plain := Sim.new("teal")
	put(plain, lip - 12.0)
	wait(plain, 100)
	var fell := false
	for k in 200:
		plain.step({"right": true})
		fell = fell or plain.iris.hp < 5
	check("teal: and left alone the barge is not there to cross on", fell or plain.iris.x < lip + 10.0)

	# ---- indigo: the stars
	var i := Sim.new("indigo")
	var ilip: float = i.level("indigo").pits[0][0]
	put(i, ilip - 20.0)
	hop_across(i, ilip + 280.0, 600)
	check("indigo: without indigo she falls", i.iris.x < ilip + 270.0 or i.iris.hp < 5)
	var i2 := Sim.new("indigo")
	put(i2, ilip - 20.0)
	wear(i2, "indigo")
	hop_across(i2, ilip + 280.0, 600)
	check("indigo: with it she crosses on the stars", i2.iris.x >= ilip + 270.0 and i2.iris.hp == 5)

	# ---- magenta: the curtains
	var m := Sim.new("magenta")
	var cx: float = m.tert.curtains[0].x
	put(m, cx - 80.0)
	wear(m, "magenta")
	m.iris.facing = 1
	check("magenta: the curtain is drawn", walk(m, 1, 20) < cx and not m.tert.curtain("c1").open)
	for k in 4:
		m.tert.landed(m.foes[0], 1, false, "cut", Vector2.ZERO)
	check("magenta: an ovation within reach draws it back", m.tert.curtain("c1").open)

	# ---- every keeper: the bot beats it, takes the color, and the stage ends
	for id: String in Tertiary.OWNERS:
		var lv := Sim.level(id)
		var g := Sim.new(id)
		var bot := Bot.new()
		put(g, float(lv.arena[0]) + 10.0)
		var hits := 0
		var frames := 0
		var seen := {}
		for k in 9000:
			g.step(bot.decide(g))
			frames += 1
			for e: Dictionary in g.events:
				seen[e.type] = true
				if e.type == "hurt":
					hits += 1
			if g.done:
				break
		check("%s: the bot beats its keeper and the color is hers" % id, g.tert_boss.state == "dead" and g.owns(id) and seen.has("absorb") and seen.has("color_returns"))
		check("%s: taking it adds a stripe and makes it hers for good" % id, g.stripes == 4 and not g.lent.has(id))
		check("%s: and the stage ends at its way out" % id, g.done and seen.has("exit"))
		print("      %s: %d frames, %d hits" % [id, frames, hits])

	# ---- dying to a keeper gives it its health back, like every other boss
	for id: String in Tertiary.OWNERS:
		var g := Sim.new(id)
		g.tert_boss.hp = 3
		g._respawn()
		check("%s: after she falls its keeper is whole again" % id, g.tert_boss.hp == int(g.tert_boss.spec.hp))

	print("%d failed" % failures)
	quit(failures)
