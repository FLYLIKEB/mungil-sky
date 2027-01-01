extends SceneTree
## issue 8 check: 밤의 놀이 (systems/night/night_play.gd, systems/vista 달맞이) — rules, then the real game scene.
##   godot --headless --path . --fixed-fps 60 --script res://tools/night_check.gd -- --mode=play
## Fireflies only after dark, the lantern post's #use (touch) puts the camp's lanterns out and lights them
## (emissive and the glow both fade), nothing by day, the tour's 밤 · 등롱 turns the hour to 저녁 and back,
## 달맞이 차 at the 솔재 rim at night with the moon and him in the last shot, the stamp's crescent, the save.

var g: Node
var n := 0
var fails := 0
var at := 0
var step := 0
var host: MeshInstance3D


func ok(c: bool, what: String) -> void:
	print("ok   " if c else "FAIL ", what)
	if not c:
		fails += 1


func _initialize() -> void:
	var j := {}
	ok(NightPlay.lit(j, 0) and NightPlay.box(j).is_empty(), "every camp's lanterns are lit to begin with")
	var labels: Array = []
	for row: Array in TourTable.ROWS:
		if int(row[1]) == 0:
			labels.append_array(row[3])
	ok(labels.has("밤 · 등롱") and labels.has("달맞이 · 솔재 벼랑") and labels.find("달맞이 · 솔재 벼랑") > labels.find("밤 · 등롱") and labels.find("밤 · 등롱") > labels.find("찻자리 · 솔재 벼랑"), "the tour on 솔재: 찻자리 by day, then 밤 · 등롱, then 달맞이 at the same rim")
	ok("밤" in TourExt.PREFIXES and "달맞이" in TourExt.PREFIXES and TourTable.timeout([9, 0, 0, [], 20.0, "none", ""], "달맞이 · 솔재 벼랑") >= 30.0, "the tour knows the night errands (long enough for the cup)")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _day() -> Node:
	return root.get_node("Daylight")


func _put(x: float, z: float, ground: int = 0) -> void:
	var p: Object = g.player
	p.ground = ground
	p.x = x
	p.z = z
	p.y = Terrain.height(ground, x, z)
	p.vx = 0.0
	p.vz = 0.0


func _process(_d: float) -> bool:
	n += 1
	if n > 60 * 90:
		print("night_check TIMEOUT at step ", step)
		quit(1)
		return true
	if n < 12 or n < at:
		return false
	var j: Dictionary = g.journey
	var nt: NightPlay = g.night
	var hud: Dictionary = root.get_node("Hud").get("state")
	var c := NightPlay.fire(0)
	match step:
		0:
			ok(nt != null, "soljae attaches the night")
			j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "phase": "", "leaves": 3, "water": 3}, true)
			j.erase("lanterns")
			j.erase("moons")
			g.player.stage = 3
			_day().set_hour(12.0)
			_put(c.x + NightPlay.POST.x, c.z + NightPlay.POST.z - 0.6)
			ok(nt.hosts(0).size() >= 1, "솔재's lanterns found from its fire (%d surfaces)" % nt.hosts(0).size())
			host = nt.hosts(0)[0][0]
			ok(VistaTea.moon_spot(j, 0, "달맞이 · 솔재 벼랑") == null, "by day no 달맞이 stop")
			_day().set_hour(20.1)
			var space := FoxSpace.new("res://baked/animals/space.json")
			for sp: Array in VistaTea.SPOTS:
				var key := str(sp[0])
				var i := int(sp[1])
				var f := VistaTea.moon_frame(key)
				var hs: Array[float] = []
				for q: Vector3 in [Vector3(-0.9, 0, -0.6), Vector3(0.9, 0, -0.6), Vector3(-0.9, 0, 0.6), Vector3(0.9, 0, 0.6), VistaTea.SIT, VistaTea.FOX]:
					var w := f * q
					hs.append(Terrain.height(i, w.x, w.z))
				ok(hs.max() - hs.min() < 0.12 and Terrain.gap(i, (f * VistaTea.SIT).x, (f * VistaTea.SIT).z) < -1.0, "%s turned to the moon: the mat, his place and the fox's are flat and on the land" % key)
				ok(space.safe(i, f * VistaTea.SIT, 0.9) and space.safe(i, f * VistaTea.FOX, 0.9), "%s turned to the moon: no rock or wall on his place or the fox's" % key)
			_day().set_hour(12.0)
			step = 1
			at = n + 10
		1:
			ok(not nt._motes.visible, "by day no fireflies")
			ok(str(hud.get("use|attr:data-short", "")) != "등롱", "by day the post shows no 등롱")
			ok(not nt.use(g.player, j), "by day a press at the post does nothing")
			_day().set_hour(20.1)
			step = 2
			at = n + 10
		2:
			ok(nt._motes.visible and nt._motes.multimesh.instance_count >= 20, "after dark fireflies drift round him (%d)" % nt._motes.multimesh.instance_count)
			var me := Vector3(g.player.x, g.player.y, g.player.z)
			var close := 0
			for k: int in nt._pos.size():
				if nt._pos[k].distance_to(me) < NightPlay.FAR:
					close += 1
			ok(close == nt._pos.size(), "all of them near him (%d)" % close)
			ok(hud.get("use|hidden") == false and str(hud.get("use|attr:data-short")) == "등롱", "at the post after dark: #use shows 등롱 (a lantern picture)")
			root.get_node("Hud").press("use")
			step = 3
			at = n + 90
		3:
			ok(not NightPlay.lit(j, 0), "the touch #use puts 솔재's lanterns out")
			var m := host.get_surface_override_material(int(nt.hosts(0)[0][1])) as ShaderMaterial
			ok(m != null and (m.get_shader_parameter(&"emissive") as Vector3).length() < 0.01, "the paper lantern is dark")
			ok(Emitters.dim.has(host) and float(Emitters.dim[host]) < 0.01, "and its glow is gone")
			root.get_node("Hud").press("use")
			step = 4
			at = n + 90
		4:
			ok(NightPlay.lit(j, 0) and host.get_surface_override_material(int(nt.hosts(0)[0][1])) == null and not Emitters.dim.has(host), "a second press lights them again (the hour's own glow back)")
			# the tour's press, by day
			_day().set_hour(12.0)
			g.tour.label = "밤 · 등롱"
			var s: Variant = g.tour_animals.craft(j, 0, "밤 · 등롱")
			ok(s is Dictionary and s.act == "use", "the tour's 밤 · 등롱 stops at the post")
			_put(float(s.x), float(s.z))
			g._use()
			ok(SkyState.nearest(_day().hour) == 20.1 and NightPlay.is_night(), "the tour's press turns the hour to 저녁 (%s)" % _day().label())
			ok(nt.busy() and g._held() and not NightPlay.lit(j, 0), "then puts the lanterns out while the tour waits")
			step = 5
			at = n + int((NightPlay.OFF_FOR + 0.3) * 60)
		5:
			ok(NightPlay.lit(j, 0), "and lights them again")
			step = 6
			at = n + int((NightPlay.AUTO - NightPlay.OFF_FOR) * 60) + 5
		6:
			ok(not nt.busy(), "the beat ends by itself")
			ok(SkyState.nearest(_day().hour) == 12.0, "a tour no longer on its night errands gives the day back (%s)" % _day().label())
			ok(VistaTea.moon_spot(j, 0, "달맞이 · 솔재 벼랑") == null, "by day again no 달맞이 stop")
			g._hour_to(20.1)  # the player's own hour button
			var s: Variant = g.tour_animals.craft(j, 0, "달맞이 · 솔재 벼랑")
			ok(s is Dictionary and s.kind == "soljae", "at night the tour has a 달맞이 stop at the 솔재 rim")
			_put(float(s.x), float(s.z))
			step = 61
			at = n + 3
		61:
			ok(hud.get("use|hidden") == false and str(hud.get("use|attr:data-short")) == "찻자리", "on the rim at night: #use shows the cup (찻자리)")
			root.get_node("Hud").press("use")
			ok(g.vista.busy() and g.vista.moon, "the touch press sits him down for 달맞이 차")
			step = 7
			at = n + int((VistaTea.VIEW + 2.0) * 60)
		7:
			var cam: Camera3D = g.cam
			var moon_at: Vector3 = cam.global_position + _day().moon_dir * 150.0
			var him := Vector3(g.player.x, g.player.y + 0.6, g.player.z)
			ok(cam.is_position_in_frustum(moon_at) and cam.is_position_in_frustum(him), "the last shot holds him and the moon")
			var was: Vector2 = _day().turn
			_day().turn = Vector2(70.0, -27.0)  # the owner's house template (sun.angle 70, sun.height -27)
			_day().compute()
			ok(_day().moon_dir.y >= sin(SkyState.MOON_MIN) - 0.01 and _day().moon_dir.is_equal_approx(_day().moon_dir.normalized()), "a template's sun turn leaves the moon high (%.2f)" % _day().moon_dir.y)
			_day().turn = was
			_day().compute()
			step = 8
			at = n + int((VistaTea.DONE - VistaTea.VIEW) * 60)
		8:
			ok(not g.vista.busy() and VistaTea.moons(j).has("soljae") and VistaTea.stamps(j).count("M13 4a2.6") == 1, "the cup is kept under the moon: a crescent on the stamp")
			ok(VistaTea.moon_spot(j, 0, "달맞이 · 솔재 벼랑") == null, "the tour does not stop there again")
			step = 9
			at = n + 3
		9:
			NightPlay.box(j)["3"] = false
			var data := {"version": 2, "home": 0, "stage": 3, "elapsed": 1.0, "hour": 12.0, "j": j.duplicate(true)}
			for k: String in ["foes", "felled", "regrow"]:
				if not data.j.has(k):
					data.j[k] = []
			var back: Dictionary = load("res://core/save_store.gd").inspect(JSON.stringify(data, "", true, true))
			var bj: Dictionary = back.data.j if back.get("data") is Dictionary else {}
			ok(not bj.is_empty() and not NightPlay.lit(bj, 3) and NightPlay.lit(bj, 0) and VistaTea.moons(bj).has("soljae"), "save round trip keeps the lanterns out and the moon seen")
			print("night_check ", "ok" if fails == 0 else "FAIL (%d)" % fails)
			quit(1 if fails else 0)
	return false
