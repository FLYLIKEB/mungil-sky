extends SceneTree
## issue 2 (물 긷기) rules and the draw → carry → pour loop, headless.
##   godot --headless --path . --script res://tools/water_check.gd
## Prints ok/FAIL lines and "water_check ok", exits 1 on any failure.

var fails := 0


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


## A sip at `heat` ℃ (white tea wants 85 ℃, 4 s) with `kind` water in the jar.
func _cup(kind: String, heat: float) -> Dictionary:
	var j := {"leaves": 3, "water": 3, "tea": "white", "phase": "sip", "heat": heat, "steep": 4.0, "clock": 0.0, "hp": 0.5, "cups": 0}
	if kind != "spring":
		j.jar = {kind: 3}
	Tea.serve(j, 0)
	return j


func _initialize() -> void:
	Tour.load_world()
	ok(WaterDraw.KINDS.size() >= 4, "four waters: " + str(WaterDraw.KINDS))
	var sp := WaterDraw.taste("spring")
	ok(float(sp[0]) == 6.0 and float(sp[1]) == 1.5 and float(sp[2]) == 1.0, "spring water keeps the original serve numbers (6 ℃, 1.5 s)")

	# the taste: the same cup, different water
	var plain := _cup("spring", 93.0)
	var stone := _cup("stone", 93.0)
	ok(float(plain.get("strong", 0)) == 0.0 and str(plain.flavor).ends_with("떫은맛"), "93 ℃ white tea with spring water: astringent (%s)" % plain.flavor)
	ok(str(stone.flavor).ends_with("긴 여운") and stone.cupWater == "stone", "the same cup with 돌샘물: a long finish (%s)" % stone.flavor)
	var snow := _cup("snow", 85.0)
	var spring_hp := _cup("spring", 85.0)
	ok(float(snow.hp) > float(spring_hp.hp), "눈 녹은 물 restores more (%s > %s)" % [snow.hp, spring_hp.hp])
	var red := {"leaves": 1, "water": 1, "tea": "red", "phase": "sip", "heat": 90.0, "steep": 3.0, "clock": 0.0, "jar": {"creek": 1}}
	Tea.serve(red, 0)
	ok(is_equal_approx(float(red.strong), 120.0 * 1.15), "계곡물 makes the effect last longer (strong %s)" % red.strong)
	ok(not (red.jar as Dictionary).has("creek") and int(red.water) == 0, "the cup spent the jar's water")
	var tinted := WaterDraw.tint({"water": 2, "jar": {"snow": 2}}, Color(0.5, 0.6, 0.2))
	ok(not tinted.is_equal_approx(Color(0.5, 0.6, 0.2)), "the liquor colour shows the water")

	# the jar: best first, never more than the water
	var j := {"water": 5, "jar": {"stone": 3, "snow": 1}}
	ok(WaterDraw.next(j) == "snow", "the jar gives its best water first")
	j.water = 2
	ok(WaterDraw.jar(j).get("snow", 0) == 1 and WaterDraw.jar(j).get("stone", 0) == 1, "water spent elsewhere comes out of the jar too (%s)" % [j.jar])

	# the sources stand on land and the tour finds them
	for k: String in ["stone", "creek", "snow"]:
		var at := WaterDraw.source(k).origin
		ok(is_finite(at.y) and at.y > 10.0, "%s spout on the ground (%s)" % [k, at])
	var you := Player.new()
	var s5 := WaterDraw.source("stone") * Vector3(0, 0, 0.75)
	you.ground = 5
	you.x = s5.x
	you.y = s5.y
	you.z = s5.z
	var jw := {"water": 0, "phase": ""}
	ok(WaterDraw.near_source(you, jw) == "stone", "standing at the 돌샘 spout")
	var spot: Variant = WaterDraw.spot(jw, 5, "물 긷기 · 돌샘")
	ok(spot is Dictionary and str(spot.kind) == "stone", "the tour's 물 긷기 · 돌샘 walks to it")
	var hill: Variant = WaterDraw.spot(jw, 0, "물 긷기 · 안개산")
	ok(hill is Dictionary and str(hill.kind) == "creek", "the tour's 물 긷기 · 안개산 starts with the creek")
	ok(WaterDraw.spot({"water": 3, "jar": {"creek": 3}}, 0, "물 긷기 · 안개산").kind == "snow", "then the summit's snowmelt")
	ok(WaterDraw.spot({"bucket": "stone"}, 5, "물 긷기 · 돌샘") == null, "a full bucket: nothing to draw")
	var rows := TourTable.ROWS.filter(func(r: Array) -> bool: return (r[3] as Array).any(func(l: String) -> bool: return l.begins_with("물 긷기")))
	ok(rows.size() == 2 and TourExt.new().handles("물 긷기 · 돌샘"), "two tour rows carry 물 긷기 (TourExt handles it)")

	hall_at = Vector3(float((Tour.world.places[3].fire as Dictionary).x), float(Tour.world.places[3].fire.y), float(Tour.world.places[3].fire.z))
	w = WaterDraw.attach(root, hall_at)
	body = you
	jj = jw


var w: WaterDraw
var body: Player
var jj: Dictionary
var hall_at: Vector3
var n := 0
var touched := false
var reach := 0.0


## The loop with nodes (after _ready): draw at the spout, carry, pour into the hall's jar.
func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		ok(w.use(body, jj) and w.stage == "draw", "E at the spout starts the draw")
	if n > 2 and n < 100:
		w.update(1.0 / 30.0, body, jj, true)
		if w.stage == "draw" and w._stream.visible:
			var a := w._stream.transform * Vector3(0, -0.5, 0)
			var b := w._stream.transform * Vector3(0, 0.5, 0)
			touched = touched or w.left_tip.distance_to(Geometry3D.get_closest_point_to_segment(w.left_tip, a, b)) < 0.02
			# 문길's own arms must reach: shoulders at the stand (HeroRig: 0.22 m out, 1.235 m up, arms 0.47 m)
			var at := WaterDraw.source("stone")
			for side: float in [-1.0, 1.0]:
				var sh := at * Vector3(side * WaterDraw.SHOULDER.x, WaterDraw.SHOULDER.y, WaterDraw.STAND)
				var tip := w.left_tip if side < 0.0 else w.right_tip
				reach = maxf(reach, sh.distance_to(tip))
	if n == 100:
		ok(touched, "the left hand is in the stream while it fills")
		ok(reach <= WaterDraw.ARM + 0.06, "his own arms reach the stream and the handle (%.2f m of %.2f)" % [reach, WaterDraw.ARM])
		ok(not w.hides_hero(), "문길 stays in the picture")
		ok(w.stage == "" and jj.get("bucket") == "stone" and int(jj.water) == 0, "the bucket is full of 돌샘물 (water not counted until poured)")
		ok(not w.use(body, jj), "a full bucket does not draw again")
		body.ground = 3
		body.x = w._jar.position.x + 0.5
		body.y = hall_at.y
		body.z = w._jar.position.z + 1.0
	if n > 100 and n < 190:
		w.update(1.0 / 30.0, body, jj, true)
	if n == 190:
		ok(jj.get("bucket") == "" and int(jj.water) == WaterDraw.POUR and int((jj.jar as Dictionary).get("stone", 0)) == WaterDraw.POUR, "poured at the hall's jar: %s" % [jj.get("jar")])
		print("water_check " + ("ok" if fails == 0 else "FAIL %d" % fails))
		quit(0 if fails == 0 else 1)
	return false
