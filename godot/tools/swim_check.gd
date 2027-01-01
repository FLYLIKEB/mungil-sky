extends SceneTree
## autoplay-story: the free sea swim in TourExt, no scene needed.
##   timeout 60 godot --headless --path . --script res://tools/swim_check.gd
## Every 5th landing adds 바다로 → 바다 헤엄 → 벼랑 오르기 before 출발; the swim is
## an even 5.6 m/s line for 9 s, then one "jump" (the dive), then the cliff.


class Body:
	extends RefCounted
	var x := 0.0
	var y := -15.9
	var z := 12.0
	var vx := 0.0
	var vz := 0.0
	var ground := 0
	var stage := 0
	var swim := true
	var climb := false


func _init() -> void:
	var presses: Array[String] = []
	var tour := Tour.new(func(id: String) -> void: presses.append(id))
	tour.ext = TourExt.new(null)
	var p := Body.new()
	var seen: Array[int] = []
	for n in range(1, 11):
		tour.tasks = ["출발"]
		tour.home = n % 6
		tour.ext.plan(tour, p, {})
		if tour.tasks.has("바다 헤엄"):
			seen.append(n)
			assert(tour.tasks.slice(-4) == ["바다로", "바다 헤엄", "벼랑 오르기", "출발"], str(tour.tasks))
	assert(seen == [5, 10], "free swim on landings %s" % [seen])
	tour.ext.coop = true
	for n in 5:
		tour.tasks = ["출발"]
		tour.ext.plan(tour, p, {})
		assert(not tour.tasks.has("바다 헤엄"), "co-op keeps the sea off")
	tour.tasks = ["바다 헤엄", "벼랑 오르기", "출발"]
	tour.age = 0.0
	var dt := 1.0 / 60.0
	var v: Variant = null
	for k in 530:  # 8.8 s
		v = tour.ext.water(tour, p, {}, dt)
	assert(v != null and absf(Vector2(v.x, v.z).length() - 0.8) < 1e-4, "even pace: %s" % [v])
	assert(presses.is_empty())
	for k in 20:
		tour.ext.water(tour, p, {}, dt)
	assert(presses == ["jump"], "one dive: %s" % [presses])
	tour.ext.water(tour, p, {}, dt)
	assert(tour.tasks[0] == "벼랑 오르기", str(tour.tasks))
	print("swim_check ok")
	quit(0)
