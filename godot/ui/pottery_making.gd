# New (tea-garden.md §6, owner SKILL.md 차): one-thumb pottery at the 솔바람뜰 camp, no text, no timing.
class_name GardenPottery
extends Node
## Runs a PotteryMaking piece on a PotteryStage with the host's camera. Gestures (slow is fine, fast is capped):
##   흙 dig: tap the clay bank.  꼬박밀기 wedge: push the thumb up the screen, again and again (8 slow pushes).
##   빚기 throw: thumb down on the clay — slide up to raise the wall, out to open it, let go to finish.
##   굽깎기 trim: hold; let go when the foot looks right (it never cuts through).
##   말리기 dry: tap the shaded shelf (or the sunny stand).  유약 glaze: tap a tub, hold to dip (tap elsewhere: no glaze).
##   가마 kiln: tap a chamber, then tap the fire mouth now and then to add a log.  열기 open: tap the kiln.
## The HUD reuses #making (ui/web/garden_making.html): a moving hand, watch (auto) and leave buttons.

signal closed(piece: Dictionary)  # the opened piece, or {} (left, or waiting for drying / cooling)

const IDLE_TO_AUTO_HANDS := 1.2
const HINT := {"dig": "dry", "wedge": "lift", "throw": "lift", "trim": "pick", "dry": "dry", "glaze": "pick", "kiln": "dry", "open": "dry"}

var making: PotteryMaking
var stage: PotteryStage
var cam: Camera3D
var aspect := 0.46
var _down := false
var _start := Vector2.ZERO
var _last := Vector2.ZERO
var _idle := 99.0
var _touch_point := Vector3.ZERO
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _snap := true
var _hand_t := 0.0
var _end := -1.0
var _piece := {}
var _pushed := 0.0  # wedge travel since the last push sound


var _j: Dictionary
var _form := ""


## form "" asks first (two bowl buttons, #potForm) unless a piece is already under way, which just resumes.
func _init(journey: Dictionary, camera: Camera3D, stage_node: PotteryStage, form: String = "", clay: String = "") -> void:
	_j = GardenState.fill(journey)
	_form = form
	if clay == "" and form != "":
		clay = clay_for(form)
	cam = camera
	stage = stage_node
	if form != "":
		making = PotteryMaking.new(_j, form, clay)


## 다완 from the red bank here, 개완 from 돌샘 white clay (tea_data forms/clays; a 개완 is "흔히 백자로 얇게").
static func clay_for(form: String) -> String:
	return "white" if form == "gaiwan" else "red"


func _ready() -> void:
	Hud.pressed.connect(_on_pressed)
	Hud.put("hud", "hidden", true)
	PotteryMaking.settle(_j)
	if making == null and not PotteryMaking.active_piece(_j).is_empty():
		making = PotteryMaking.new(_j)
	if making == null:
		Hud.put("potForm", "hidden", false)
		Hud.put("potGaiwan", "class:lack", int(_j.ware.clay.get("white", 0)) < 2)
		Audio.cue("lid")
		return
	_open()


func _open() -> void:
	Hud.put("potForm", "hidden", true)
	making.step_started.connect(_on_step)
	making.pushed.connect(func(_n: int) -> void: Audio.cue("chop"))
	making.stoked.connect(func() -> void: Audio.cue("build"))
	making.waiting.connect(func(_k: String, _d: int) -> void: _finish({}))
	making.finished.connect(func(p: Dictionary) -> void: _finish(p))
	stage.set_glazes(making.j.ware.glazes)
	var why := making.start()
	if why != "":
		_close.call_deferred({})
		return
	Hud.put("making", "hidden", false)
	Hud.put("makingAuto", "attr:aria-pressed", str(making.auto).to_lower())
	_on_step(making.kind(), making.index)


func _on_step(k: String, _i: int) -> void:
	Hud.put("making", "attr:data-step", HINT.get(k, "dry"))
	if k == "throw":
		Audio.cue("lid")


func _finish(piece: Dictionary) -> void:
	_piece = piece
	_end = 0.0
	Hud.put("making", "attr:data-step", "store")
	if not piece.is_empty():
		stage.flash()
		Audio.cue("ceramic")
	else:
		Audio.cue("seal")


func _on_pressed(id: String) -> void:
	if making == null:
		if id == "potChawan" or (id == "potGaiwan" and int(_j.ware.clay.get("white", 0)) >= 2):
			var f := "chawan" if id == "potChawan" else "gaiwan"
			making = PotteryMaking.new(_j, f, clay_for(f))
			_open()
		elif id == "potGaiwan":
			Audio.cue("seal")  # no white clay yet: the button stays dim, a soft sound, nothing else
		elif id == "makingLeave" or id == "potLeave":
			_close({})
		return
	if id == "makingAuto":
		making.auto = not making.auto
		Hud.put("makingAuto", "attr:aria-pressed", str(making.auto).to_lower())
	elif id == "makingLeave":
		_close({})


func _close(piece: Dictionary) -> void:
	Hud.put("making", "hidden", true)
	Hud.put("potForm", "hidden", true)
	Hud.put("hud", "hidden", false)
	stage.hands(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, false, 0.0)
	stage.fire(0.0, false)
	set_process(false)
	set_process_unhandled_input(false)
	closed.emit(piece)


func _unhandled_input(e: InputEvent) -> void:
	var pos := Vector2(-1, -1)
	var pressed := false
	var released := false
	var moved := false
	if e is InputEventScreenTouch:
		pos = (e as InputEventScreenTouch).position
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (e as InputEventMouseButton).position
	if pos.x >= 0.0:
		pressed = e.is_pressed()
		released = not pressed
		_down = pressed
	elif e is InputEventScreenDrag:
		pos = (e as InputEventScreenDrag).position
		moved = true
	elif e is InputEventMouseMotion and _down:
		pos = (e as InputEventMouseMotion).position
		moved = true
	if pos.x < 0 or _end >= 0.0 or making == null:
		return
	get_viewport().set_input_as_handled()
	_idle = 0.0
	_touch_point = _on_surface(pos)
	if pressed:
		_start = pos
		_last = pos
		_tap(pos)
	if released:
		making.release()
	if moved:
		_gesture(pos, get_process_delta_time())
		_last = pos


## A tap: which thing on screen is nearest (bank, shelf / sunny stand, a tub, a chamber, the fire mouth).
func _tap(pos: Vector2) -> void:
	match making.kind():
		"dig", "open":
			making.tap()
		"dry":
			var shade := pos.distance_to(cam.unproject_position(PotteryStage.surface("shelf")))
			var sun := pos.distance_to(cam.unproject_position(PotteryStage.surface("out")))
			making.tap("shade" if shade <= sun else "sun")
		"glaze":
			if making.choice != "":
				return
			var best := "none"
			var d := 90.0
			for i: int in stage.tubs.size():
				var e := pos.distance_to(cam.unproject_position(stage.tubs[i].global_position + Vector3(0, 0.25, 0)))
				if e < d:
					d = e
					best = stage.tub_glaze[i]
			making.tap(best)
			if best != "none":
				Audio.cue("lid")
		"kiln":
			if making.choice == "":
				var best := "middle"
				var d := INF
				for id: String in PotteryStage.CHAMBERS:
					var e := pos.distance_to(cam.unproject_position(stage.chamber_point(id)))
					if e < d:
						d = e
						best = id
				making.tap(best)
				Audio.cue("seal")
			else:
				making.tap()


## Thumb travel → work (PotteryMaking caps the rate).
func _gesture(pos: Vector2, dt: float) -> void:
	var size := get_viewport().get_visible_rect().size
	var d := (pos - _last) / size.x
	match making.kind():
		"wedge":
			var push := maxf(0.0, -d.y) * 4.0  # a quarter screen up = one push
			making.feed(push, dt)
		"throw":
			var centre := cam.unproject_position(PotteryStage.surface("wheel")).x
			var out := (absf(pos.x - centre) - absf(_last.x - centre)) / size.x
			making.shape_clay(-d.y, out, d.x if absf(d.x) > absf(d.y) * 2.0 else 0.0, dt)


## Where the thumb points on the current station (ray onto its work height).
func _on_surface(pos: Vector2) -> Vector3:
	var s := PotteryStage.surface(PotteryStage.STATION.get(making.kind(), "wheel"))
	var o := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	if absf(dir.y) < 1e-4:
		return s
	var p := o + dir * ((s.y - o.y) / dir.y)
	var off := p - s
	return s + Vector3(off.x, 0, off.z).limit_length(0.25)


func _process(dt: float) -> void:
	if making == null:
		_camera(dt, "throw")  # choosing: look at the wheel
		return
	_idle += dt
	_hand_t += dt
	if _end >= 0.0:
		_end += dt
		if _end > 2.2:
			_close(_piece)
			return
	else:
		if _down:
			if making.kind() in ["trim", "glaze"]:
				making.hold(dt)
			elif making.kind() == "throw" and (_last - _start).length() < 3.0:
				making.shape_clay(0.0, 0.0, 0.0, dt)  # a still thumb thins the wall
		making.step(dt)
	var k := making.kind() if _end < 0.0 else ("open" if not _piece.is_empty() else "dry")
	var part := making.part() if making.kind() == "throw" else ""
	stage.show_piece(making.piece, making.shape, part, k)
	stage.place(k, making.progress, making.pressing, dt)
	stage.fire(making.glow, k == "kiln" and making.choice != "", making.coal)  # issue 4: charcoal in the mouth
	_camera(dt, k)
	_hands(dt, k)


func _camera(dt: float, k: String) -> void:
	var v := PotteryStage.view(k, aspect)
	if _snap:
		_eye = v[0]
		_look = v[1]
		_snap = false
	var e := 1.0 - exp(-dt / 0.5)
	_eye = _eye.lerp(v[0], e)
	_look = _look.lerp(v[1], e)
	cam.global_position = _eye
	cam.look_at(_look, Vector3.UP)


## The hands are always on the work: on the clay, around the wall, under the bowl, at the fire.
func _hands(dt: float, k: String) -> void:
	var n: String = PotteryStage.STATION.get(k, "wheel")
	var c := PotteryStage.surface(n)
	var side := (cam.global_basis.x * Vector3(1, 0, 1)).normalized()
	var fwd := (-cam.global_basis.z * Vector3(1, 0, 1)).normalized()
	var t := _hand_t
	var h := float(stage._body_h) * PotteryStage.PIECE_SCALE
	var right := c
	var left := c - side * 0.12
	match k:
		"dig":
			right = c + Vector3(0.05, 0.02 + 0.03 * maxf(0.0, sin(t * 3.0)), -0.05)
			left = c - side * 0.2
		"wedge":
			var push := 0.5 + 0.5 * sin(making.progress * 8.0 * TAU)
			right = c + side * 0.05 + fwd * (0.04 * push) + Vector3(0, 0.1 - 0.03 * push, 0)
			left = c - side * 0.05 + fwd * (0.04 * push) + Vector3(0, 0.1 - 0.03 * push, 0)
		"throw":
			var hh := h * float(making.shape.height * 0.4 + 0.6)
			var r := 0.06 + 0.05 * float(making.shape.flare)
			right = c + side * r + Vector3(0, hh * (0.5 + 0.4 * sin(t * 0.9)), 0)  # outside the wall, walking up
			left = c + side * (r - 0.02) + fwd * 0.02 + Vector3(0, hh * 0.8, 0)  # thumb inside the bowl
		"trim":
			right = c + side * 0.06 + Vector3(0, h + 0.02, 0)
			left = c - side * 0.07 + Vector3(0, h * 0.6, 0)
		"dry":
			right = c + side * 0.06 + Vector3(0, 0.04, 0)
			left = c - side * 0.08 + Vector3(0, 0.04, 0)
		"glaze":
			var dip := -0.12 if making.pressing else 0.05
			right = c + side * 0.05 + Vector3(0, 0.14 + dip, 0)
			left = c - side * 0.05 + Vector3(0, 0.14 + dip, 0)
		"kiln":
			var m := stage.mouth_point()
			right = m + Vector3(0, 0.05 + 0.05 * maxf(0.0, sin(t * 2.0)), 0.15)
			left = m - side * 0.35 + Vector3(0, 0.1, 0.2)
			c = m
		"open":
			right = c + side * 0.07 + Vector3(0, 0.05, 0)
			left = c - side * 0.07 + Vector3(0, 0.05, 0)
	if _idle < IDLE_TO_AUTO_HANDS and not making.auto and k in ["dig", "dry", "open"]:
		right = _touch_point + Vector3(0, 0.03, 0)
	var body := c - fwd * 0.8 + Vector3(0, -0.05, 0)
	stage.hands(right, left, body + side * 0.2, body - side * 0.2, true, dt)


func sound_state() -> Dictionary:
	var firing := making != null and making.kind() == "kiln" and making.choice != ""
	return {"mode": "play", "ground": PotteryStage.ISLAND, "phase": "", "heat": 0.0,
		"fire_dist": 0.6 if firing else 4.0, "spring_dist": 6.0}
