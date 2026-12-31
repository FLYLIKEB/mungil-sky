extends Node
## Soljae village: main.js's intro (title turntable, launch, restart dialog)
## and play loop for the parts ported so far (walk, jump, lily, orbit camera,
## hero pose, tail, grass footsteps, clocks, save).
## Probe runs (--drive/--track/--shot) start in play; --mode=intro|play overrides.
##   godot --path . res://game/soljae.tscn -- --bake=<dir> [--drive=walk] [--size=WxH]
## --drive presses keys on a timeline through Godot's Input (same path as a
## keyboard), for recordings that match tools/ref/record.cjs.

const DRIVES := "res://tools/ref/drives.json"  # [seconds, action, pressed]

var view := ThreeView.new()
var cam := Camera3D.new()
var baked: BakedScene
var player := Player.new()
var pose: HeroPose
var tail: MungilTail
var hero: Node3D
var t := 0.0
var elapsed := 0.0
var takeoff := 0.0
var _drive: Array = []
var _steps: Array[Vector3] = []
var _track := ""
var _trace: Array = []
var mode := "intro"  # main.js mode: intro | play
var spin := 0.0       # main.js spin (intro turntable)
var saved: Dictionary = {}  # SaveStore.read(): {raw, data} or {} when damaged
var _replace_at := 0.0

func _ready() -> void:
	add_child(view)
	view.pixel_ratio = minf(get_tree().root.content_scale_factor, Look.PIXEL_RATIO_CAP) if not Probe.active else float(Probe.value("ratio", "1"))
	baked = BakedScene.open(Probe.value("bake", "res://baked/soljae.scn"))
	view.viewport.add_child(baked)
	view.viewport.add_child(cam)
	baked.apply_view(cam)
	cam.current = true
	var f: Variant = baked.manifest.get("finish")
	if f is Dictionary:
		for k: String in ["motion", "tint", "focal", "hero", "strength"]:
			view.set_finish(StringName(k), baked.value(f[k]))
	var shade := CanvasLayer.new()
	shade.layer = 1
	if not OS.has_feature("web"):
		shade.add_child(HudShade.new())  # on the web the DOM's #hud::before draws it
	var hud := TouchHud.new()
	hud.jump.connect(_jump)
	hud.look.connect(_look)
	if FileAccess.file_exists("res://build_stamp.txt"):
		hud.stamp = FileAccess.get_file_as_string("res://build_stamp.txt").strip_edges()
	shade.add_child(hud)
	add_child(shade)
	var rigs: Array = baked.manifest.get("rigs", [])
	if not rigs.is_empty():
		hero = baked.rig_nodes[int(rigs[0].root)]
		player.heading = hero.rotation.y
	var pp: Dictionary = baked.manifest.get("player", {})
	if not pp.is_empty():
		player.x = pp.x
		player.y = pp.y
		player.z = pp.z
		player.start = Vector3(pp.x, pp.y, pp.z)
	var look: Dictionary = baked.manifest.get("look", {})
	if not look.is_empty():
		player.yaw = look.yaw
		player.pitch = look.pitch
		player.zoom = look.zoom
	player.solids = baked.manifest.get("solids", [])
	pose = HeroPose.new(baked)
	tail = MungilTail.new(baked)
	t = baked.t0
	_steps = [Vector3(0, -100, 0), Vector3(0, -100, 0), Vector3(0, -100, 0), Vector3(0, -100, 0)]
	for m: Dictionary in baked.manifest.materials:
		var v: Variant = (m.get("live", {}) as Dictionary).get("meadowSteps")
		if v is Dictionary:
			var arr: Array = baked.value(v)
			for i in 4:
				_steps[i] = arr[i]
			break
	Hud.pressed.connect(_on_pressed)
	mode = Probe.value("mode", "play" if Probe.active else "intro")
	if get_tree().root.get_meta(&"mg_mode", "") == "play":  # back from the prologue
		get_tree().root.remove_meta(&"mg_mode")
		mode = "play"
		saved = SaveStore.read()
	if mode == "intro":
		_show_launch()
	else:
		_enter_play()
	if Probe.args.has("drive"):
		_drive = (JSON.parse_string(FileAccess.get_file_as_string(DRIVES)) as Dictionary)[Probe.value("drive")]
	_track = Probe.value("track")
	if Probe.args.has("shot"):
		Probe.shoot(Probe.value("shot"), int(Probe.value("frames", "10")))


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("jump") and not e.is_echo():
		_jump()
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_look((e as InputEventMouseMotion).relative)


## main.js onpointermove (CSS px): intro spins the hero, play orbits the camera.
func _look(rel: Vector2) -> void:
	if mode == "intro":
		spin += rel.x * 0.01
	else:
		player.yaw -= rel.x * 0.006
		player.pitch = clampf(player.pitch + rel.y * 0.005, -0.16, 1.28)


## main.js showLaunch().
func _show_launch() -> void:
	Hud.show_screen("title")
	saved = SaveStore.read()
	var has: bool = saved.get("data") != null
	Hud.put("resume", "hidden", not has)
	Hud.put("resume", "attr:disabled", null if has else "")
	Hud.put("start", "attr:disabled", null if not saved.is_empty() else "")
	Hud.put("start", "class:gold", not has)
	Hud.put("start", "text", "새 여정" if has else "여정 시작")
	Hud.put("saveNotice", "hidden", not saved.is_empty())
	Hud.put("launch", "attr:inert", null)


func _on_pressed(id: String) -> void:
	match id:
		"jump":
			_jump()
		"resume":  # main.js resume: a prologue checkpoint goes back to the ruins
			if mode == "intro" and saved.get("data") is Dictionary:
				if load("res://game/prologue.gd").can_resume(saved.data):
					get_tree().change_scene_to_file.call_deferred("res://game/prologue.tscn")
				else:
					_enter_play()
		"start":  # main.js chooseStart
			if mode != "intro":
				return
			saved = SaveStore.read()
			if saved.is_empty():
				return _show_launch()
			if saved.get("data") == null:
				return _start_fresh()
			Hud.put("replaceSave", "attr:disabled", "")
			Hud.put("restart", "modal", true)
			_replace_at = elapsed + 0.6
		"keepSave":
			_replace_at = 0.0
			Hud.put("restart", "modal", false)
		"replaceSave":
			if _replace_at == 0.0 and SaveStore.read_raw() == saved.get("raw"):
				Hud.put("restart", "modal", false)
				_start_fresh()


## main.js startFresh → openRuins(): the fresh save (prologue step 0), then the prologue.
func _start_fresh() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
	SaveStore.begin_fresh()
	SaveStore.write(d)
	get_tree().change_scene_to_file.call_deferred("res://game/prologue.tscn")


func _enter_play() -> void:
	mode = "play"
	Hud.show_screen("play")
	if hero:
		hero.rotation.y = player.heading


func _jump() -> void:
	var was := player.ground
	player.action()
	if was >= 0 and player.ground < 0:
		takeoff = elapsed


func _process(dt: float) -> void:
	if elapsed == 0.0:
		print("mungil: first frame at %d ms" % Time.get_ticks_msec())
	# Timeline keys land before this frame's step, like a keydown before a tick.
	while not _drive.is_empty() and float(_drive[0][0]) <= elapsed + 1e-6:
		var ev: Array = _drive.pop_front()
		if ev[2]:
			Input.action_press(ev[1])
			if ev[1] == "jump":
				_jump()
		else:
			Input.action_release(ev[1])
	elapsed += dt
	t += dt
	if _replace_at > 0.0 and elapsed >= _replace_at:  # main.js confirmTimer (600 ms)
		_replace_at = 0.0
		Hud.put("replaceSave", "attr:disabled", null)
	var aspect := float(view.viewport.size.x) / maxf(1.0, float(view.viewport.size.y))
	if mode == "intro":
		_intro_frame(aspect)
	else:
		player.diving = Input.is_action_pressed("jump")  # main.js keys.has('Space')
		player.update(dt, GameInput.move_vector())
		if hero:
			hero.position = Vector3(player.x, player.y, player.z)
			hero.rotation.y = player.heading
		player.place_camera(cam, aspect)
	pose.apply(player.pose_state(), t, elapsed - takeoff)
	tail.update(t, dt, player)
	_meadow(dt)
	baked.set_clock(t)
	if _track != "":
		_trace.append([snappedf(elapsed, 0.001), player.x, player.y, player.z, cam.global_position.x, cam.global_position.y, cam.global_position.z])
		if elapsed >= float(Probe.value("track_for", "8")):
			var fa := FileAccess.open(_track, FileAccess.WRITE)
			fa.store_string(JSON.stringify(_trace))
			fa.close()
			_track = ""


## main.js tick, mode intro (not dressing): the hero turns on the island,
## the camera frames the face.
func _intro_frame(aspect: float) -> void:
	var home := player.start
	if hero:
		hero.position = home
		hero.rotation.y = spin - 0.24 + sin(t * 0.5) * 0.09
	var portrait := aspect < 0.8
	cam.position = Vector3(0, home.y + 1.54, 1.74 if portrait else 1.33)
	cam.look_at(Vector3(0.0 if portrait else -0.27 * aspect, home.y + (1.26 if portrait else 1.45), 0.0))


## meadow.js updateMeadow(): footsteps that press the grass.
func _meadow(dt: float) -> void:
	var blend := 1.0 - exp(-6.0 * maxf(0.0, dt))
	var heel := Vector3(0, -100, 0) if player.ground < 0 else Vector3(player.x, player.y, player.z)
	_steps[0] = heel
	if heel.distance_squared_to(_steps[1]) > 16.0:
		_steps[1] = heel
	else:
		_steps[1] = _steps[1].lerp(heel, blend)
	_steps[2] = Vector3(0, -100, 0)
	_steps[3] = _steps[3] if _steps[3].distance_squared_to(_steps[2]) <= 16.0 else _steps[2]
	baked.set_uniform(&"meadowSteps", _steps)
