class_name ShadowPass
extends SubViewport
## three's directional shadow map, drawn by our own shaders (they write packed
## depth when the camera sees only the shadow layer). Same camera as three:
## orthographic box at the light position looking at its target, up +Y.

var cam := Camera3D.new()
var box: Array = [-12.0, 12.0, 12.0, -12.0, 1.0, 100.0]
var light_pos := Vector3.ZERO
var light_target := Vector3.ZERO
# WebGL refuses a draw whose program binds the texture it draws into ("feedback loop"):
# every material binds three_shadow_map, so on the web the map never got drawn (all shade).
# There two maps take turns: one draws while the materials read the other (one frame late).
var _twin: SubViewport
var _tcam: Camera3D
var _flip := false


func _init() -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	transparent_bg = false
	msaa_3d = Viewport.MSAA_DISABLED
	use_debanding = false
	positional_shadow_atlas_size = 0
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.cull_mask = BakedScene.SHADOW_LAYER
	add_child(cam)


func configure(manifest: Dictionary) -> void:
	for l: Dictionary in manifest.lights:
		if l.type != "DirectionalLight" or not bool(l.castShadow):
			continue
		var s: Dictionary = l.shadow
		var ms: Array = s.mapSize
		size = Vector2i(int(ms[0]), int(ms[1]))
		box = s.camera
		var p: Array = l.position
		var t: Array = l.target
		light_pos = Vector3(float(p[0]), float(p[1]), float(p[2]))
		light_target = Vector3(float(t[0]), float(t[1]), float(t[2]))
		RenderingServer.global_shader_parameter_set(&"three_shadow_params", Vector4(float(ms[0]), float(s.bias), float(s.radius), 1.0))
		RenderingServer.global_shader_parameter_set(&"three_shadow_normal_bias", float(s.normalBias))
	world_3d = get_parent().get_viewport().world_3d
	if OS.has_feature("web") and _twin == null:
		_twin = SubViewport.new()
		_twin.size = size
		_twin.transparent_bg = false
		_twin.msaa_3d = Viewport.MSAA_DISABLED
		_twin.positional_shadow_atlas_size = 0
		_twin.world_3d = world_3d
		_twin.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_tcam = Camera3D.new()
		_tcam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_tcam.cull_mask = BakedScene.SHADOW_LAYER
		_twin.add_child(_tcam)
		get_parent().add_child.call_deferred(_twin)
		render_target_update_mode = SubViewport.UPDATE_DISABLED
	place(light_pos, light_target)
	RenderingServer.global_shader_parameter_set(&"three_shadow_map", get_texture())


func _process(_dt: float) -> void:
	if _twin == null or not _twin.is_inside_tree():
		return
	_flip = not _flip
	var draw: SubViewport = self if _flip else _twin
	var read: SubViewport = _twin if _flip else self
	draw.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.global_shader_parameter_set(&"three_shadow_map", read.get_texture())


func place(pos: Vector3, target: Vector3) -> void:
	light_pos = pos
	light_target = target
	var left := float(box[0])
	var right := float(box[1])
	var top := float(box[2])
	var bottom := float(box[3])
	var near := float(box[4])
	var far := float(box[5])
	var view := Transform3D.IDENTITY.looking_at(target - pos, Vector3.UP)
	view.origin = pos
	cam.global_transform = view
	cam.size = top - bottom
	cam.near = near
	cam.far = far
	cam.h_offset = (left + right) * 0.5
	cam.v_offset = (top + bottom) * 0.5
	if _tcam:
		_tcam.transform = view
		_tcam.size = cam.size
		_tcam.near = near
		_tcam.far = far
		_tcam.h_offset = cam.h_offset
		_tcam.v_offset = cam.v_offset
	# three: shadow.matrix = bias × projection × view⁻¹ (OpenGL clip, z → [0,1]).
	var proj := Projection.create_orthogonal(left, right, bottom, top, near, far)
	var bias := Projection(Vector4(0.5, 0, 0, 0), Vector4(0, 0.5, 0, 0), Vector4(0, 0, 0.5, 0), Vector4(0.5, 0.5, 0.5, 1))
	var m := bias * proj * Projection(view.affine_inverse())
	# Godot's viewport texture has row 0 at the top; three's shadow v=0 is the bottom.
	var flip := Projection(Vector4(1, 0, 0, 0), Vector4(0, -1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 1, 0, 1))
	RenderingServer.global_shader_parameter_set(&"three_shadow_matrix", flip * m)
