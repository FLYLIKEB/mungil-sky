class_name ShadowPass
extends SubViewport
## three's directional shadow map, drawn by our own shaders (they write packed
## depth when the camera sees only the shadow layer). Same camera as three:
## orthographic box at the light position looking at its target, up +Y.

var cam := Camera3D.new()
var box: Array = [-12.0, 12.0, 12.0, -12.0, 1.0, 100.0]
var light_pos := Vector3.ZERO
var light_target := Vector3.ZERO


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
	place(light_pos, light_target)
	RenderingServer.global_shader_parameter_set(&"three_shadow_map", get_texture())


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
	# three: shadow.matrix = bias × projection × view⁻¹ (OpenGL clip, z → [0,1]).
	var proj := Projection.create_orthogonal(left, right, bottom, top, near, far)
	var bias := Projection(Vector4(0.5, 0, 0, 0), Vector4(0, 0.5, 0, 0), Vector4(0, 0, 0.5, 0), Vector4(0.5, 0.5, 0.5, 1))
	var m := bias * proj * Projection(view.affine_inverse())
	# Godot's viewport texture has row 0 at the top; three's shadow v=0 is the bottom.
	var flip := Projection(Vector4(1, 0, 0, 0), Vector4(0, -1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 1, 0, 1))
	RenderingServer.global_shader_parameter_set(&"three_shadow_matrix", flip * m)
