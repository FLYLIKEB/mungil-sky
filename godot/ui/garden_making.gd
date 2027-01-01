# New (tea-garden.md §5.2, owner SKILL.md 차): one-thumb tea making at the 약초섬 camp, no text, no timing.
class_name GardenMaking
extends Node
## Runs a TeaMaking batch on a MakingStage with the host's camera. Gestures (all slow is fine, fast is capped):
##   따기 pick: hold on the screen — the hands pluck shoots one by one while you hold.
##   펴 널기 spread / 비비기 roll: move the thumb across the tray / mat (back and forth).
##   덖기 fix: draw circles around the pan. 말리기 dry: one tap, then watch the steam fade.
## The HUD (ui/web/garden_making.html via Hud) only shows a moving hand for the gesture, an "watch" (auto) toggle
## and a leave button. Leaving keeps the batch at its step (garden.batch) for next time.

signal closed(entry: Dictionary)  # the stored pantry entry, or {} when left before the end

const IDLE_TO_AUTO_HANDS := 1.2  # seconds without a touch before the hands carry on by themselves (they never do the work unless auto)

var making: TeaMaking
var stage: MakingStage
var cam: Camera3D
var aspect := 0.46
var _down := false
var _last := Vector2.ZERO
var _prev_angle := INF
var _touch_point := Vector3.ZERO
var _idle := 99.0
var _rub := 0.0  # travel since the last brush sound
var _end := -1.0
var _entry := {}
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _hand_t := 0.0
var _snap := true


func _init(journey: Dictionary, camera: Camera3D, stage_node: MakingStage) -> void:
	making = TeaMaking.new(journey)
	cam = camera
	stage = stage_node


func _ready() -> void:
	Hud.pressed.connect(_on_pressed)
	making.plucked.connect(func(_n: int) -> void: Audio.cue("pick"))
	making.step_started.connect(_on_step)
	making.finished.connect(_on_finished)
	if not making.start():
		closed.emit.call_deferred({})
		return
	Hud.put("hud", "hidden", true)
	Hud.put("making", "hidden", false)
	Hud.put("makingAuto", "attr:aria-pressed", str(making.auto).to_lower())


func _on_step(k: String, _i: int) -> void:
	Hud.put("making", "attr:data-step", k)
	_prev_angle = INF
	if k == "spread" or k == "roll":
		Audio.cue("lid")


func _on_finished(entry: Dictionary) -> void:
	_entry = entry
	_end = 0.0
	Hud.put("making", "attr:data-step", "store")
	Audio.cue("ceramic")


func _on_pressed(id: String) -> void:
	if id == "makingAuto":
		making.auto = not making.auto
		Hud.put("makingAuto", "attr:aria-pressed", str(making.auto).to_lower())
	elif id == "makingLeave":
		_close({})


func _close(entry: Dictionary) -> void:
	Hud.put("making", "hidden", true)
	Hud.put("hud", "hidden", false)
	stage.hands(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, false, 0.0)
	set_process(false)
	set_process_unhandled_input(false)
	closed.emit(entry)


func _unhandled_input(e: InputEvent) -> void:
	var pos := Vector2(-1, -1)
	var pressed := false
	var moved := false
	if e is InputEventScreenTouch:
		pos = (e as InputEventScreenTouch).position
		pressed = e.is_pressed()
		_down = pressed
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (e as InputEventMouseButton).position
		pressed = e.is_pressed()
		_down = pressed
	elif e is InputEventScreenDrag:
		pos = (e as InputEventScreenDrag).position
		moved = true
	elif e is InputEventMouseMotion and _down:
		pos = (e as InputEventMouseMotion).position
		moved = true
	if pos.x < 0:
		return
	get_viewport().set_input_as_handled()
	_idle = 0.0
	_touch_point = _on_surface(pos)
	if pressed:
		_last = pos
		_prev_angle = INF
		if making.kind() == "dry" and not making.holding:
			making.holding = true
			Audio.cue("lid")
	if moved:
		_gesture(pos, get_process_delta_time())
		_last = pos


## Thumb travel → work for the step (TeaMaking caps the rate).
func _gesture(pos: Vector2, dt: float) -> void:
	var w := float(get_viewport().get_visible_rect().size.x)
	match making.kind():
		"spread", "roll":
			var d := (pos - _last).length() / w
			making.feed(d, dt)
			_rub += d
			if _rub > 0.35:
				_rub = 0.0
				Audio.cue("whisk")
		"fix":
			var c := cam.unproject_position(MakingStage.surface("pan"))
			var a := (pos - c).angle()
			if _prev_angle != INF:
				var da := wrapf(a - _prev_angle, -PI, PI)
				making.feed(absf(da) / TAU, dt)
				stage.swirl(da)
			_prev_angle = a


## Where the thumb points on the current station's work surface.
func _on_surface(pos: Vector2) -> Vector3:
	var n: String = MakingStage.STATION.get(making.kind(), "pan")
	var s := MakingStage.surface(n)
	var o := cam.project_ray_origin(pos)
	var d := cam.project_ray_normal(pos)
	if absf(d.y) < 1e-4:
		return s
	var p := o + d * ((s.y - o.y) / d.y)
	var off := p - s
	var reach := 0.38
	return s + Vector3(off.x, 0, off.z).limit_length(reach)


func _process(dt: float) -> void:
	_idle += dt
	_hand_t += dt
	if making.kind() == "pick" and _down:
		making.feed(dt * 2.2, dt)  # holding plucks at a gentle pace
	making.step(dt)
	if making.auto and making.kind() == "fix":
		stage.swirl(TAU * 0.6 * dt)
	var look := making.look()
	if _end >= 0.0:
		_end += dt
		look = {"where": "store", "tone": 4.0, "curl": 1.0}
		if _end > 1.8:
			Audio.cue("pair")
			_close(_entry)
			return
	var picked := int(floorf(making.progress * 6.0)) if making.kind() == "pick" else 6
	stage.update(dt, look, picked, making.kind() == "pick")
	_camera(dt, str(look.where))
	_hands(dt, str(look.where))


func _camera(dt: float, where: String) -> void:
	var v := MakingStage.view(where if where != "store" else "store", aspect)
	if _snap:
		_eye = v[0]
		_look = v[1]
		_snap = false
	var k := 1.0 - exp(-dt / 0.45)
	_eye = _eye.lerp(v[0], k)
	_look = _look.lerp(v[1], k)
	cam.global_position = _eye
	cam.look_at(_look, Vector3.UP)


## The two hands touch the work: the right one follows the thumb (or its own gentle path), the left one steadies.
func _hands(dt: float, where: String) -> void:
	var n: String = MakingStage.STATION.get(where, "can")
	var c := MakingStage.surface(n)
	var side := (cam.global_basis.x * Vector3(1, 0, 1)).normalized()
	var fwd := (-cam.global_basis.z * Vector3(1, 0, 1)).normalized()
	var t := _hand_t
	var auto_r := c
	var left := c - side * 0.3
	match where:
		"pick":
			auto_r = c + side * (0.15 * sin(t * 2.4)) + fwd * (0.08 * cos(t * 2.4)) + Vector3(0, 0.12 + 0.04 * maxf(0.0, sin(t * 4.8)), 0)
			left = c - side * 0.3 + Vector3(0, 0.05, 0)
		"tray", "spread":
			auto_r = c + side * (0.22 * sin(t * 1.6)) + fwd * (0.06 * sin(t * 0.8))
			left = c - side * 0.38 - fwd * 0.1
		"fix", "dry":
			var a := t * TAU * (0.6 if where == "fix" else 0.15)
			auto_r = c + side * (0.17 * cos(a)) + fwd * (0.12 * sin(a))
			left = c - side * 0.42 - fwd * 0.05 + Vector3(0, 0.12, 0)  # on the pan rim
		"roll":
			auto_r = c + side * (0.1 + 0.12 * sin(t * 2.2))
			left = c - side * (0.1 + 0.12 * sin(t * 2.2 + PI))
		"store":
			auto_r = c + Vector3(0, 0.08, 0)
			left = c - side * 0.15
	var right := auto_r
	if _idle < IDLE_TO_AUTO_HANDS and not making.auto:
		right = _touch_point + Vector3(0, 0.02, 0)
		if where == "roll":
			left = right - side * 0.22  # both palms on the leaves
	var body := c - fwd * 0.95 + Vector3(0, 0.4 if n == "pan" else 0.05, 0)  # Munggil's chest: below the screen edge, over the stove rim
	stage.hands(right, left, body + side * 0.2, body - side * 0.2, true, dt)


## What sound.gd update() reads while making tea (the host passes it to Audio.update).
func sound_state() -> Dictionary:
	var look := making.look()
	var at_pan := str(look.where) in ["fix", "dry"]
	return {"mode": "play", "ground": MakingStage.ISLAND, "phase": "heat" if at_pan else "",
		"heat": 48.0 + 52.0 * float(look.get("steam", 0.0)), "fire_dist": 1.0 if at_pan else 3.0, "spring_dist": 4.0}
