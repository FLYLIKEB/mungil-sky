extends SceneTree
## issue 6 check: the 빈 다실's rebuild stages (systems/rebuild/rebuild_view.gd) in the real game scene.
##   godot --headless --path . --script res://tools/rebuild_check.gd -- --mode=play
## Stage rules, what each stage shows, a rise only when a stage goes up in play (not on a load),
## the repair (the tour's 재건 presses openHall) raising the stages, and the save round trip.

var g: Node
var n := 0
var fails := 0
var step := 0
var seen: Array = []
var _t0 := 0.0


func ok(c: bool, what: String) -> void:
	print("ok   " if c else "FAIL ", what)
	if not c:
		fails += 1


func _initialize() -> void:
	ok(RebuildView.stage_of({}) == 0, "a fresh save is stage 0 (불탄 기둥)")
	ok(RebuildView.stage_of({"build": 1}) == 1 and RebuildView.stage_of({"build": 2}) == 2, "build 1 = 뼈대, 2 = 지붕")
	ok(RebuildView.stage_of({"build": 3}) == 3 and RebuildView.stage_of({"build": 3, "finished": true}) == 4, "build 3 = 등불, finished = 사람")
	ok(RebuildView.stage_of({"build": 9.0}) == 3, "out of range is clamped")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _frames(k: int) -> void:
	step = n + k


func _process(_d: float) -> bool:
	n += 1
	if n < step or n < 10:
		return false
	var j: Dictionary = g.journey
	var r: RebuildView = g.rebuild
	match seen.size():
		0:
			ok(r != null, "soljae attaches the rebuild view")
			j.merge({"build": 0, "finished": false, "phase": "", "timber": 0}, true)
			seen.append(0)
			_frames(5)
		1:
			var s := r.state()
			print("     stage 0: ", s)
			ok(s.stage == 0 and s.smoke and not s.frame and s.glow == 0.0 and s.helpers == 0, "stage 0: smoke over the charred posts, no frame, no light, nobody")
			ok(not s.rise, "a loaded stage does not play the rise")
			var c: Cast = g.cast
			for id: String in RebuildView.HELPERS:  # all their meetings heard: they may come back (else they stay where they are)
				c.progress[id] = maxi(1, (c.person(id).talk as Array).size())
			j.merge({"phase": "build", "timber": 3}, true)
			g._repair("open")
			seen.append(1)
			_frames(3)
		2:
			var s := r.state()
			print("     stage 1: ", s)
			ok(int(j.build) == 1 and s.stage == 1 and s.frame and not s.smoke, "repair 1: the fresh timber frame, the smoke is gone")
			ok(s.rise and r.framing(), "the rise plays: the camera holds the hall")
			ok(s.helpers == 1 and s.walking, "the first resident walks in")
			var c2: Cast = g.cast
			ok(c2.away.get("rower", false) and not (c2.person("rower").node as Node3D).visible and c2.near(c2.person("rower").at) == "",
				"the resident is not also at their own place (hidden there, not talked to)")
			c2.progress["rower"] = 0
			r.update(0.0, j, g._hall, c2)
			ok(r.state().helpers == 0 and not c2.away.get("rower", false) and (c2.person("rower").node as Node3D).visible,
				"with meetings left the resident stays at their own place and the hall spot is empty")
			c2.progress["rower"] = maxi(1, (c2.person("rower").talk as Array).size())
			r.update(0.0, j, g._hall, c2)
			var hud: Dictionary = root.get_node("Hud").get("state")
			ok(hud.get("repairs|hidden") == false and str(hud.get("openHall|html", "")).contains("<svg") and str(hud.get("openHall|html", "")).contains("문짝으로 지붕 받치기"), "touch: #repairs shows the next repair as a picture button (문짝으로 지붕 받치기)")
			ok(hud.get("quietHall|hidden") == true, "the quiet hall choice waits for the last step")
			var c: Vector3 = g.cam.global_position
			var d := minf(c.distance_to(r.fire + RebuildView.RISE_EYE), c.distance_to(r.fire + RebuildView.RISE_EYE * Vector3(1, 0.8, 0.6)))
			ok(d < 0.5, "the camera is on the hall (%.2f m from the rise view)" % d)
			_t0 = g.elapsed
			seen.append(2)
			_frames(int(RebuildView.RISE * 60.0) + 10)
		3:
			var s := r.state()
			print("     %.2f s of game time later: " % (g.elapsed - _t0), s, " rise ", r.rise)
			ok(not s.rise and not s.walking, "after %.1f s the rise is over and the resident stands at the spot" % RebuildView.RISE)
			root.get_node("Hud").press("openHall")  # the touch path: the #openHall button
			ok(int(j.build) == 2, "a press on #openHall (touch) repairs: build 2")
			g._repair("open")
			seen.append(3)
			_frames(120)
		4:
			var s := r.state()
			print("     stage 3: ", s)
			ok(int(j.build) == 3 and str(j.phase) == "" and s.stage == 3 and not s.frame, "repairs 2 and 3: the roof, then the lamps (phase ends)")
			ok(s.glow > 0.99 and int(s.lamps) >= 2, "the lamps glow (%d lights)" % int(s.lamps))
			ok(s.helpers == 3, "three residents are back")
			j.finished = true
			seen.append(4)
			_frames(5)
		5:
			var s := r.state()
			ok(s.stage == 4 and s.helpers == 3 and s.glow > 0.99, "finished: stage 4 (사람), lights and people stay")
			# save round trip: what SaveStore.write/read do
			var data := {"version": 2, "home": 3, "stage": 3, "elapsed": 1.0, "hour": 12.0, "j": j.duplicate(true)}
			for k: String in ["foes", "felled", "regrow"]:
				if not data.j.has(k):
					data.j[k] = []
			var raw := JSON.stringify(data, "", true, true)
			var back: Dictionary = load("res://core/save_store.gd").inspect(raw)
			ok(back.get("data") is Dictionary and RebuildView.stage_of(back.data.j) == 4, "save round trip keeps stage 4")
			# a reload at stage 2: shows at once, no rise, the two residents already standing
			j.merge({"build": 2, "finished": false, "phase": "build"}, true)
			r.stage = -1
			r.rise = 0.0
			seen.append(5)
			_frames(3)
		6:
			var s := r.state()
			ok(s.stage == 2 and not s.rise and s.helpers == 2 and not s.walking and not s.frame and s.glow < 1.0, "reload at stage 2: roof, two residents standing, no rise")
			print("rebuild_check ", "ok" if fails == 0 else "FAIL (%d)" % fails)
			quit(1 if fails else 0)
	return false
