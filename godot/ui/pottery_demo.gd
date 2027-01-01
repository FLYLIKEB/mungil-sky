# New (G2 pottery recording and check scene): 솔바람뜰 — wedge → throw ×3 → trim → dry … glaze → kiln … open → brew in it.
class_name PotteryDemo
extends Node
## Loads the baked world, makes one piece at the 솔바람뜰 camp (island 2) with GardenPottery, lets the garden days
## pass (drying 2, cooling 1: a short cut, the game counts flights), then brews green tea in the new 개완 at the
## 약초섬 fire with b10 Tea and BrewStage. The save j is data/fresh_save.json's (never written).
##   timeout 300 godot --path . res://ui/pottery_demo.tscn -- --auto=1 [--form=gaiwan|chawan] [--sound=1]

var view := ThreeView.new()
var cam := Camera3D.new()
var baked: BakedScene
var stage := PotteryStage.new()
var brew := BrewStage.new()
var pottery: GardenPottery
var tea: Tea
var j: Dictionary
var t := 0.0
var form := "gaiwan"
var _look := Vector3.ZERO
var _menu := 0.0
var _cut := -1.0  # seconds into a "days later" pause


func _ready() -> void:
	get_window().content_scale_factor = DisplayServer.screen_get_scale() if not Probe.active else 1.0
	add_child(view)
	view.pixel_ratio = minf(get_tree().root.content_scale_factor, Look.PIXEL_RATIO_CAP)
	baked = BakedScene.open(Probe.value("bake", "res://baked/soljae.scn"))
	view.viewport.add_child(baked)
	view.viewport.add_child(cam)
	baked.apply_view(cam)
	cam.current = true
	var f: Variant = baked.manifest.get("finish")
	if f is Dictionary:
		for k: String in ["motion", "tint", "focal", "hero", "strength"]:
			view.set_finish(StringName(k), baked.value(f[k]))
	view.viewport.add_child(stage)
	view.viewport.add_child(brew)
	brew.setup(MakingStage.FIRE, baked)
	t = baked.t0
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
	j = GardenState.fill(data.j)
	j.water = 1
	j.leaves = 1  # ponytail: one handful of gathered leaves for the brew (the tea can comes from the tea-making demo)
	j.ware.glazes = ["none", "ash"]  # ponytail: three handfuls of hearth ash already turned into ash glaze
	form = Probe.value("form", "gaiwan")
	if form == "gaiwan":
		j.ware.clay.white = 2  # ponytail: white clay from 돌샘 (another bundle gathers it)
	Hud.show_screen("play")
	if Probe.value("sound", "0") == "1":
		Audio.unlock()
	_open_pottery()


func _open_pottery() -> void:
	pottery = GardenPottery.new(j, cam, stage, form, "white" if form == "gaiwan" else "red")
	pottery.making.auto = Probe.value("auto", "0") == "1"
	pottery.closed.connect(_on_closed)
	add_child(pottery)

var _tea := "green"


func _on_closed(piece: Dictionary) -> void:
	pottery.queue_free()
	pottery = null
	var p := PotteryMaking.active_piece(j)
	if not p.is_empty():
		print("pottery: waiting ", p.state, " until day ", p.ready)
		_cut = 0.0
		return
	print("pottery: opened ", piece)
	if not piece.is_empty():
		brew.set_ware(piece)  # Tea.choose puts the piece in brewWith.ware (PotteryMaking.ware_for); G5 adds its effects
		_tea = "matcha" if str(piece.get("form", "")) == "chawan" else "green"
	tea = Tea.new(j)
	tea.auto_tea = true
	tea.announced.connect(func(text: String) -> void: print("pottery: ", text))
	tea.cue.connect(func(name: String) -> void: Audio.cue(name))
	tea.open_fire(4, false)


func _aspect() -> float:
	return float(view.viewport.size.x) / maxf(1.0, float(view.viewport.size.y))


func _process(dt: float) -> void:
	t += dt
	if pottery:
		pottery.aspect = _aspect()
	if _cut >= 0.0:
		_cut += dt
		t += dt * 6.0  # the light moves on while the piece dries
		if _cut > 1.2:
			_cut = -1.0
			j.garden.day = int(PotteryMaking.active_piece(j).ready)
			_open_pottery()
	var sound := pottery.sound_state() if pottery else {"mode": "play", "ground": 4, "phase": str(j.get("phase", "")),
		"heat": float(j.get("heat", 0.0)), "fire_dist": 1.0, "spring_dist": 4.0}
	Audio.update(t, dt, sound)
	if tea:
		Tea.tick_timers(j, dt)
		Tea.tick_phase(j, dt)
		_menu = _menu + dt if str(j.get("phase", "")) == "choose" else 0.0
		if _menu > 1.0:
			tea.pick(_tea)  # ponytail: the HTML menu tap (web only)
			print("pottery: brewing ", _tea, " in ", j.brewWith.ware)
		if str(j.get("phase", "")) != "":
			tea.brew(4)
			var v := brew.view()
			var k := 1.0 - exp(-dt / 0.4)
			cam.global_position = cam.global_position.lerp(v[0], k) if _look != Vector3.ZERO else v[0]
			_look = _look.lerp(v[1], k) if _look != Vector3.ZERO else v[1]
			cam.look_at(_look, Vector3.UP)
			brew.update(j, dt, brew.body(), (cam.global_basis.x * Vector3(1, 0, 1)).normalized())
		else:
			brew.rest()
	baked.set_clock(t)
