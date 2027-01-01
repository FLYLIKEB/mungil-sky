# New (G2 recording and check scene): 약초섬 camp — pick → spread → fix/roll ×3 → dry → can → brew it (b10 Tea).
class_name GardenMakingDemo
extends Node
## Loads the baked world, runs GardenMaking at the 약초섬 camp, then opens the b10 tea service at the
## 약초섬 fire (ground 4) so the new can is brewed. Not a game scene: the game opens GardenMaking from
## soljae.gd (patches/soljae-garden.patch). The save j is data/fresh_save.json's (never written).
##   godot --path . res://ui/garden_making_demo.tscn [-- --auto=1 --brew_auto=1]

var view := ThreeView.new()
var cam := Camera3D.new()
var baked: BakedScene
var stage := MakingStage.new()
var brew := BrewStage.new()  # the kettle, 개완 and cup Munggil brews with (the bake has no teaware rig)
var making: GardenMaking
var tea: Tea
var tea_hud: TeaHud
var j: Dictionary
var t := 0.0
var _toast := 0.0
var _entry := {}
var _look := Vector3.ZERO
var _menu := 0.0  # seconds the tea menu has been open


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
	j.water = 1  # ponytail: one bottle of spring water for the brew (the spring gather is another bundle's)
	Hud.show_screen("play")
	if Probe.value("sound", "0") == "1":
		Audio.unlock()  # recordings: no first touch to open the audio graph
	making = GardenMaking.new(j, cam, stage)
	making.making.auto = Probe.value("auto", "0") == "1"
	making.closed.connect(_brew)
	add_child(making)


func _aspect() -> float:
	return float(view.viewport.size.x) / maxf(1.0, float(view.viewport.size.y))


## b10: the fire at the 약초섬 camp, with my new can on the 녹차 button.
func _brew(entry: Dictionary) -> void:
	print("garden: stored ", entry)
	_entry = entry
	tea = Tea.new(j)
	tea.auto_tea = Probe.value("brew_auto", "0") == "1"
	tea_hud = TeaHud.new(tea)
	add_child(tea_hud)
	tea.announced.connect(func(text: String) -> void:
		Hud.put("toast", "text", text)
		Hud.put("toast", "class:show", true)
		_toast = 4.0
		print("garden: ", text))
	tea.cue.connect(func(name: String) -> void: Audio.cue(name))
	tea.open_fire(4, false)
	tea_hud.show()


func _process(dt: float) -> void:
	t += dt
	making.aspect = _aspect()
	var sound := making.sound_state() if tea == null else {"mode": "play", "ground": 4, "phase": str(j.get("phase", "")),
		"heat": float(j.get("heat", 0.0)), "fire_dist": 1.0, "spring_dist": 4.0}
	Audio.update(t, dt, sound)
	if tea:
		Tea.tick_timers(j, dt)
		Tea.tick_phase(j, dt)
		_menu = _menu + dt if str(j.get("phase", "")) == "choose" else 0.0
		if _menu > 1.5 and tea.auto_tea and not _entry.is_empty():
			tea.pick(str(_entry.tea))  # ponytail: the recording taps the 녹차 button with the can mark (HTML menu, web only)
			print("garden: brewing ", _entry.tea, " ", j.get("brewWith", {}))
		if str(j.get("phase", "")) != "":
			tea.brew(4)
			var v := brew.view()  # ponytail: Tea.camera(4) looks through the camp lantern post; BrewStage's corner doesn't
			cam.global_position = cam.global_position.lerp(v[0], 1.0 - exp(-dt / 0.4))
			_look = _look.lerp(v[1], 1.0 - exp(-dt / 0.4)) if _look != Vector3.ZERO else v[1]
			cam.look_at(_look, Vector3.UP)
			brew.update(j, dt, brew.body(), (cam.global_basis.x * Vector3(1, 0, 1)).normalized())
		else:
			brew.rest()
		tea_hud.show()
	if _toast > 0.0:
		_toast -= dt
		if _toast <= 0.0:
			Hud.put("toast", "class:show", false)
	baked.set_clock(t)
