class_name ThreeView
extends Node
## The 3D world drawn the way the original's canvas is: a SubViewport at
## css size × pixelRatio (three: min(devicePixelRatio, 1.5)), shown full screen
## through atmosphere.js's finish pass. Put the world and its camera under
## `viewport`; HUD layers go above (CanvasLayer.layer >= 1).

const FINISH := preload("res://render/three/finish.gdshader")

var viewport := SubViewport.new()
var finish := ShaderMaterial.new()
var _screen := TextureRect.new()
var _layer := CanvasLayer.new()
var pixel_ratio := 1.0


func _init() -> void:
	viewport.name = "World"
	viewport.msaa_3d = Viewport.MSAA_4X  # three: antialias:true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	finish.shader = FINISH
	_screen.texture = viewport.get_texture()
	_screen.material = finish
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.stretch_mode = TextureRect.STRETCH_SCALE
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.layer = 0
	_layer.add_child(_screen)
	add_child(_layer)


func _ready() -> void:
	get_tree().root.size_changed.connect(_resize)
	_resize()


## css size × ratio, like three's setPixelRatio + setSize.
func _resize() -> void:
	var css := Vector2(get_tree().root.size) / get_tree().root.content_scale_factor
	viewport.size = Vector2i((css * pixel_ratio).round())
	set_finish(&"pixel", Vector2(1.0 / viewport.size.x, 1.0 / viewport.size.y))


func set_finish(key: StringName, value: Variant) -> void:
	finish.set_shader_parameter(key, value)
