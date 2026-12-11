extends SceneTree
## Checks for the orange world (the Amber Hearth): the mixed stance's plumbing and, as the slices
## land, the flame system, the machines and the foes. Kept apart from test_sim.gd so it merges
## cleanly beside the other worlds' checks.
## Run: godot --headless --path godot -s tests/test_orange.gd

const Sim := preload("res://sim.gd")

var g: Sim
var failures := 0


func check(name: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + name)
	if not ok:
		failures += 1


## Runs `n` frames holding `held`. Returns every event type seen.
func run(held: Dictionary, n := 1) -> Array:
	var seen := []
	for i in n:
		g.step(held)
		for e: Dictionary in g.events:
			seen.append(e.type)
	return seen


## Presses `first`, waits `gap` frames, presses `second`, then lets her settle.
func chord(first: String, second: String, gap: int) -> Array:
	var seen := run({first: true})
	seen += run({}, gap - 1)
	seen += run({second: true})
	seen += run({}, 2)
	return seen


func fresh(orange := true) -> void:
	g = Sim.new("orange")
	g.has_orange = orange
	run({}, 3)


func _init() -> void:
	# ---- slice 0: plumbing
	fresh()
	check("the Amber Hearth loads: a 5,160 px road with a lantern at the head of each station",
		g.width == 5160.0 and g.lanterns.size() == 8 and g.lanterns[7] == 4200)
	check("she begins in white and gray: no stance, and she can raise the shield", g.iris.stance == "" and g.can_parry())

	chord("red", "yellow", 3)
	check("U then P three frames apart puts orange on", g.iris.stance == "orange")
	fresh()
	chord("yellow", "red", 5)
	check("P then U five frames apart puts orange on (either order)", g.iris.stance == "orange")
	fresh()
	g.step({"red": true, "yellow": true})
	check("U and P on the same frame put orange on", g.iris.stance == "orange")
	fresh()
	chord("red", "yellow", 7)
	check("... but seven frames apart is no chord: red stays on", g.iris.stance == "red")
	fresh()
	chord("red", "yellow", 6)
	check("six frames apart is the last that counts", g.iris.stance == "orange")

	fresh()
	var seen := chord("red", "yellow", 2)
	chord("red", "yellow", 2)
	check("the chord again takes orange off: back to gray", g.iris.stance == "" and seen.has("stance"))
	fresh()
	run({"red": true}, 1)
	run({}, 20)
	check("... and U alone, with orange not on, still wears pure red", g.iris.stance == "red")
	chord("red", "yellow", 2)
	check("from red, the chord is orange", g.iris.stance == "orange")
	run({}, 20)
	run({"red": true}, 1)
	check("U alone while in orange goes to pure red", g.iris.stance == "red")

	fresh(false)
	seen = chord("red", "yellow", 2)
	check("until the Hearthwarden has fallen the chord is locked: a cue, no orange", seen.has("locked") and g.iris.stance != "orange")
	check("... and she keeps the pure red the first key put on", g.iris.stance == "red")

	# no parry in a mix
	fresh()
	chord("red", "yellow", 2)
	run({}, 20)
	run({"parry": true, "parry_held": true}, 1)
	run({"parry_held": true}, 20)
	check("in orange the shield does nothing: no parry, no guard", g.iris.state != "parry" and g.iris.state != "guard" and not g.can_parry())
	chord("red", "yellow", 2)
	run({}, 20)
	run({"parry": true}, 1)
	check("back in gray the shield comes up again", g.iris.state == "parry" and g.can_parry())

	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)
