extends Node
## Hud (autoload): the one place for HUD state and HUD input. Game code writes
## put(element id, prop, value) and listens to pressed(id); a draw layer only
## mirrors it. Today the layer is ui/web_layer.gd (the original shell.html DOM
## over the web canvas); a Godot UI layer can replace it by reading `state`
## and connecting `changed`, with no game code changing.
##   props: "text", "html" (trusted markup only), "hidden", "modal" (dialogs),
##          "class:<name>" bool, "attr:<name>" (null removes), "style:<css prop>"

signal changed(id: String, prop: String, value: Variant)
signal pressed(id: String)
signal held(id: String, on: bool)  # press-and-hold buttons (data-hold)
signal screen(name: String)  # a whole snapshot: "title" | "prologue" | "play"

const KNOB_TRAVEL := 35.0  # main.js moveStick

var state := {}  # "id|prop" -> value, in order of first write
var current := ""
var stick := Vector2.ZERO  # main.js stickX/stickZ, -1..1 (z down the screen)
var layer: Node


func _ready() -> void:
	if OS.has_feature("web"):
		layer = WebLayer.new()
		add_child(layer)


func show_screen(name: String) -> void:
	current = name
	state.clear()
	screen.emit(name)


func put(id: String, prop: String, value: Variant) -> void:
	if prop == "text" and value is String:
		value = StoryLive.swap(value)  # story.html live text (dev)
	var key := id + "|" + prop
	if state.has(key) and state[key] == value:
		return
	state[key] = value
	changed.emit(id, prop, value)


func press(id: String) -> void:
	pressed.emit(id)


func hold(id: String, on: bool) -> void:
	held.emit(id, on)


## action-label.js actionLabel: the full label keeps its box, the key hint is a span.
func label(id: String, before: String, key: String) -> void:
	if key == "":
		put(id, "text", before)
		return
	var full := (before + key).xml_escape()
	put(id, "html", "<span class=\"actionLabel\" data-full=\"%s\"><span>%s<span>%s</span></span></span>" % [full, before.xml_escape(), key.xml_escape()])


## main.js moveStick: offset from the stick centre in CSS px; released = ZERO.
func move_stick(offset: Vector2, held: bool) -> void:
	if not held:
		stick = Vector2.ZERO
		put("knob", "style:transform", "")
	else:
		stick = offset / maxf(KNOB_TRAVEL, offset.length())
		put("knob", "style:transform", "translate(%spx,%spx)" % [stick.x * KNOB_TRAVEL, stick.y * KNOB_TRAVEL])
	GameInput.touch_move = Vector2(stick.x, -stick.y)
