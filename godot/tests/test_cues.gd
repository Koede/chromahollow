extends SceneTree
## Fairness: every blow that is cued lands CUE frames after its cue (one more for the few that are timed by a warning or a charge).
## Each kind of foe is stood next to her alone and left to hit. The bolt thrower and the banner bearer cue in their own way
## and are covered by test_sim.
## Run: godot --headless --path godot -s tests/test_cues.gd
const Sim := preload("res://sim.gd")
const Colors := preload("res://colors.gd")
func _init():
	var seen := {}
	var failures := 0
	for stage in ["gray","red","blue","yellow","purple","orange","green","teal","indigo","magenta","vermilion","amber","lime","final"]:
		var carry := {}
		if stage == "final": carry = {"owned": Colors.ORDER.map(func(c): return c.id), "has_axe": true}
		var probe = Sim.new(stage, carry)
		for i in probe.foes.size():
			var f0 = probe.foes[i]
			if f0.kind in ["sable", "thrower", "bearer"] or seen.has(f0.kind): continue
			var g = Sim.new(stage, carry)
			g.village = "over"
			var f = g.foes[i]
			if f.state == "gone": continue
			seen[f.kind] = true
			for o in g.foes:
				if o != f and o.kind != "sable": o.enter("gone")
			if f.wakes == "red": g.grant("red")
			var reach := float(f.spec.get("reach", f.spec.get("thrust_reach", f.spec.get("slam_reach", 60.0))))
			var dist = minf(reach*0.6, 60.0)
			if f.kind in ["thrower","repeater","hookman"]: dist = 100
			if f.kind == "beast" or f.kind == "hound": dist = 50
			f.awake = true
			var cue := -999
			var gaps := {}
			var strong := {}
			var bad := {}
			var hits := 0
			for k in 2400:
				g.iris.hp = 5
				if g.iris.state == "free" and g.iris.safe == 0 and f.state in ["idle","approach","rest","hang"]:
					g.iris.x = f.x - dist
					g.iris.y = f.y if f.kind != "dropper" else g.stand_y(f.x)
				g.step({})
				for e in g.events:
					if e.type in ["glint","tell","toll","warn","rake","halo_glint","ring","lash_warn","flash_warn"] or str(e.type).ends_with("glint") or str(e.type).ends_with("_tell"):
						cue = k
					if e.type == "hurt":
						hits += 1
						var d = k - cue
						var key = "%s/%s" % [f.state, f.spec.get("name","")]
						if d > 80: bad[key] = d
						else:
							gaps["%s %d" % [key, d]] = true
							if g.answer_of(f) == "dodge": strong["%s %d" % [key, d]] = true
			var ok := bad.is_empty()
			for key: String in gaps:
				var d := int(key.get_slice(" ", 1))
				# (a strong blow is told a held beat sooner)
				var lead := Sim.CUE + (Sim.STRONG_HOLD if strong.has(key) else 0)
				ok = ok and d >= lead and d <= lead + 1
			if not ok:
				failures += 1
			print("%s  %s %s: cue to blow %s %s" % ["PASS" if ok else "FAIL", stage, f.kind, gaps.keys(), bad if not bad.is_empty() else ""])
	print("%d failed" % failures)
	quit(1 if failures else 0)
