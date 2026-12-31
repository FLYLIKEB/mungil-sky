class_name HudShade
extends TextureRect
## shell.html `#hud::before`: linear-gradient(#0a223850, transparent 24%,
## transparent 75%, #051e3059) over the whole screen. CSS interpolates in
## premultiplied alpha, so the transparent stops keep the neighbouring colour.


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch_mode = TextureRect.STRETCH_SCALE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var top := Color8(0x0a, 0x22, 0x38, 0x50)
	var bottom := Color8(0x05, 0x1e, 0x30, 0x59)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.24, 0.75, 1.0])
	g.colors = PackedColorArray([top, Color(top, 0.0), Color(bottom, 0.0), bottom])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 1
	t.height = 256
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	texture = t
