class_name TouchHud
extends Control
## Touch input on the canvas: camera drag (look, CSS px) everywhere, plus a
## stand-in stick and jump button on native builds. On the web the original
## DOM draws the stick and jump (ui/web_layer.gd), so only drag stays here.
## Also the build stamp (digits only: the default font has no Hangul).

signal jump
signal look(rel: Vector2)

const STICK_RADIUS := 57.0
const KNOB_TRAVEL := 35.0
const JUMP_RADIUS := 33.0

var controls := not OS.has_feature("web")
var _hidden := false  # the DOM #hud is hidden (making, tea, talk): the stand-in stick and jump hide with it
var stamp := ""
var _stick_finger := -1
var _stick_at := Vector2.ZERO
var _look_finger := -1
var _knob := Vector2.ZERO


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	Hud.changed.connect(func(id: String, prop: String, value: Variant) -> void:
		if id == "hud" and prop == "hidden" and bool(value) != _hidden:
			_hidden = bool(value)
			_stick_finger = -1
			_knob = Vector2.ZERO
			GameInput.touch_move = Vector2.ZERO
			queue_redraw())


func _stick_center() -> Vector2:
	return Vector2(80.0, size.y - 99.0)


func _jump_center() -> Vector2:
	return Vector2(size.x - 57.0, size.y - 77.0)


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		var p := t.position  # already CSS px (Window.content_scale_factor)
		if t.pressed:
			if controls and not _hidden and p.distance_to(_jump_center()) < JUMP_RADIUS + 12.0:
				jump.emit()
			elif controls and not _hidden and p.distance_to(_stick_center()) < STICK_RADIUS + 30.0 and _stick_finger < 0:
				_stick_finger = t.index
				_move_stick(p)
			elif _look_finger < 0:
				_look_finger = t.index
		else:
			if t.index == _stick_finger:
				_stick_finger = -1
				_knob = Vector2.ZERO
				GameInput.touch_move = Vector2.ZERO
			if t.index == _look_finger:
				_look_finger = -1
		queue_redraw()
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		if d.index == _stick_finger:
			_move_stick(d.position)
		elif d.index == _look_finger:
			look.emit(d.relative)
		queue_redraw()


func _move_stick(p: Vector2) -> void:
	var v := p - _stick_center()
	var n := maxf(KNOB_TRAVEL, v.length())
	_knob = v / n
	GameInput.touch_move = Vector2(_knob.x, -_knob.y)


func _draw() -> void:
	if stamp != "":
		draw_string(get_theme_default_font(), Vector2(size.x - 60.0, 14.0), stamp, HORIZONTAL_ALIGNMENT_RIGHT, 54.0, 10, Color(1, 1, 1, 0.6))
	if not controls or _hidden:
		return
	var c := _stick_center()
	draw_circle(c, STICK_RADIUS, Color(0.06, 0.15, 0.17, 0.35))
	draw_arc(c, STICK_RADIUS, 0, TAU, 48, Color(0.89, 0.78, 0.55, 0.45), 1.5, true)
	draw_circle(c + _knob * KNOB_TRAVEL, 22.0, Color(0.93, 0.89, 0.8, 0.85))
	var j := _jump_center()
	draw_circle(j, JUMP_RADIUS, Color(0.94, 0.88, 0.74, 0.92))
	draw_arc(j, JUMP_RADIUS, 0, TAU, 48, Color(0.75, 0.6, 0.35, 0.9), 2.0, true)
