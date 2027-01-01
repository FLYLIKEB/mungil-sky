class_name WaterReflect
extends SubViewport
## 물에 비침: the landscape (sky colour, hills, trees, houses, 문길 and the
## animals) mirrored in the streams and the sea. One small camera under the
## nearest water plane (sea-mirror.js's way) draws the opaque world a few
## times a second; the water reads it with its ripples and a grazing-angle
## fresnel, and falls back to the sky colour where the mirror shows nothing.
## install() patches the baked programs once, before the first frame;
## set_values() only moves uniforms. Strength 0 is the picture before this.

const INCLUDE := "\n#include \"res://render/water/water_reflect.gdshaderinc\""
const THREE_INCLUDE := "#include \"res://render/three/three.gdshaderinc\""
const MIRROR_LAYER := 1 << 18  # = WATER_MIRROR_LAYER in the include
const MAIN_LAYER := 2  # the main camera only: water, sky dome, see-through effects, grass, glow pass
const DEPTH_K := 0.5  # mirror depth scale: height/distance up to 2 stays inside the far plane
const FAR := 110.0  # mirror camera reach (m): past it the water shows the sky colour
const STREAM_REACH := 45.0  # a stream closer than this (m, across) takes the mirror from the sea
# Tune keys: [description, min, max, default].
const KEYS := {
	"water.reflect": ["물에 비침 (0 = 없음, 1 = 또렷하게)", 0.0, 1.5, 1.0],
	"water.ripple": ["비친 그림 일렁임 (0 = 거울처럼, 1 = 물결 따라, 3 = 크게)", 0.0, 3.0, 1.0],
	"water.fresnel": ["비스듬할수록 더 비침 (0 = 어디서 봐도 같게, 1 = 비스듬할 때만)", 0.0, 1.0, 0.5],
	"water.sky": ["하늘빛 비침 (비친 그림이 없는 곳의 하늘 색 세기)", 0.0, 1.0, 0.6],
	"water.res": ["비침 해상도 (화면 대비 배수, 낮을수록 가볍다)", 0.15, 0.6, 0.25],
	"water.rate": ["비침 새로 그리기 (초당 횟수, 낮을수록 가볍다)", 4.0, 60.0, 12.0],
}

static var _globals := false
static var _node: WaterReflect

var cam := Camera3D.new()
var _baked: BakedScene
var _sea: Array[ShaderMaterial] = []
var _streams: Array[ShaderMaterial] = []
var _sea_y := -15.0
var _planes: Array = []  # streams: [centre (y = surface), half size x, half size z]
var _strength := 0.0
var _res := 0.25
var _rate := 12.0
var _wait := 0.0
var _layered := false


static func install(baked: BakedScene) -> void:
	var values := {
		&"water_reflect": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		&"water_clip": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, DEPTH_K, 0.05, FAR)],
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals = true
	var w := WaterReflect.new()
	w.name = "water mirror"
	w._baked = baked
	var done := {}
	var sky := Vector3(0.6, 0.75, 0.9)
	var top := Vector3(0.3, 0.5, 0.8)
	for m: ShaderMaterial in baked._all:
		var sh := m.shader
		var code := sh.code
		if code.contains("uniform mat4 mirrorVP;"):
			w._sea.append(m)
			if m.get_shader_parameter(&"horizon") is Vector3 and m.get_shader_parameter(&"zenith") is Vector3:
				sky = m.get_shader_parameter(&"horizon")
				top = m.get_shader_parameter(&"zenith")
		elif code.contains("current=charge[int(channel)]"):
			w._streams.append(m)
		if done.has(sh):
			continue
		done[sh] = true
		code = patch_code(code)
		if code != sh.code:
			sh.code = code
	for m: ShaderMaterial in w._streams:  # Sky.gd keeps these in step from now on
		m.set_shader_parameter(&"horizon", sky)
		m.set_shader_parameter(&"zenith", top)
	baked._by_uniform.erase(&"horizon")
	baked._by_uniform.erase(&"zenith")
	w._find_planes()
	if is_instance_valid(_node):
		_node.queue_free()
	_node = w
	baked.add_child(w)
	set_values(KEYS["water.reflect"][3], KEYS["water.ripple"][3], KEYS["water.fresnel"][3], KEYS["water.sky"][3], KEYS["water.res"][3], KEYS["water.rate"][3])


## Every baked program: the mirror pass's near plane on the water. The sea
## (effects.js, already mirror-ready) keeps the sky where the mirror is empty;
## the streams get the mirror and a sky reflection.
static func patch_code(code: String) -> String:
	if not code.contains(THREE_INCLUDE) or code.contains("water_mirror_clip"):
		return code
	var out := code.replace(THREE_INCLUDE, THREE_INCLUDE + INCLUDE)
	out = out.replace("POSITION = t3_pos;", "POSITION = water_mirror_clip(t3_pos, CAMERA_VISIBLE_LAYERS, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, PROJECTION_MATRIX);")
	out = out.replace("vec2 st=.5+.5*hit.xy/hit.w+slopes*.052;", "vec2 st=.5+.5*hit.xy/hit.w+slopes*.052*water_reflect.y;")
	out = out.replace("c=mix(c,texture(mirrorMap,st).rgb,mirrorMix*fade*",
		"vec4 mm=texture(mirrorMap,st); c=mix(c,water_decode(mm.rgb/max(mm.a,.001)),mm.a*mirrorMix*fade*")
	out = out.replace("uniform sampler2D mirrorMap;", "uniform sampler2D mirrorMap : filter_linear, repeat_disable;")
	if out.contains("current=charge[int(channel)]"):
		var at := out.find("\nuniform ") + 1
		out = out.insert(at, "uniform sampler2D mirrorMap : filter_linear, repeat_disable;\nuniform mat4 mirrorVP;\nuniform float mirrorMix = 0.0;\nuniform vec3 horizon = vec3(0.6, 0.75, 0.9);\nuniform vec3 zenith = vec3(0.3, 0.5, 0.8);\n")
		out = out.replace("        t3_frag=vec4(c,1.);", "        c=water_stream(c, t3_world, CAMERA_POSITION_WORLD, pos, clock, mirrorMap, mirrorVP, mirrorMix, horizon, zenith);\n        t3_frag=vec4(c,1.);")
	return out


## Live values from the studio (Tune).
static func set_values(strength: float, ripple: float, fresnel: float, sky: float, res: float, rate: float) -> void:
	RenderingServer.global_shader_parameter_set(&"water_reflect", Vector4(strength, ripple, fresnel, sky))
	if is_instance_valid(_node):
		_node._strength = strength
		_node._res = res
		_node._rate = rate
		_node._wait = 0.0


func _init() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	transparent_bg = true  # alpha 0 where only sky: the water draws its own sky there
	msaa_3d = Viewport.MSAA_DISABLED
	use_debanding = false
	positional_shadow_atlas_size = 0
	cam.cull_mask = 1 | MIRROR_LAYER
	cam.near = 0.05
	cam.far = FAR
	add_child(cam)


func _ready() -> void:
	world_3d = get_parent().get_viewport().world_3d
	var tex := get_texture()
	for m: ShaderMaterial in _sea + _streams:
		m.set_shader_parameter(&"mirrorMap", tex)


## Streams are flat quads (environment.js): one plane each, from the bake.
func _find_planes() -> void:
	var meshes := _baked.find_children("*", "MeshInstance3D", true, false)
	for n: Node in meshes:
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if mi.mesh.get_surface_count() == 0: print("DBG empty planes ", mi.get_path())
		var sm := mi.mesh.surface_get_material(0) as ShaderMaterial
		if sm == null or not _streams.has(sm):
			continue
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var by := {}
		for p: Vector3 in v:
			var key := snappedf(p.y, 0.01)
			by[key] = (by.get(key, []) as Array) + [mi.transform * p]
		for key: float in by:
			var pts: Array = by[key]
			var lo: Vector3 = pts[0]
			var hi: Vector3 = pts[0]
			for p: Vector3 in pts:
				lo = lo.min(p)
				hi = hi.max(p)
			_planes.append([(lo + hi) * 0.5, (hi.x - lo.x) * 0.5, (hi.z - lo.z) * 0.5])
	for m: ShaderMaterial in _sea:
		for n: Node in meshes:
			var mi := n as MeshInstance3D
			if mi.mesh and mi.mesh.surface_get_material(0) == m:  # ==, not has(): any material type
				_sea_y = mi.position.y


## Things the mirror never draws go on MAIN_LAYER (and the main camera sees it):
## water, sky dome, see-through effects, screen passes, grass and ink hulls.
func _split_layers(main: Camera3D) -> void:
	main.cull_mask |= MAIN_LAYER
	if _layered:
		return
	_layered = true
	for n: Node in get_parent().get_viewport().find_children("*", "GeometryInstance3D", true, false):
		_classify(n)
	get_tree().node_added.connect(_classify)  # hulls, tufts and passes made later


func _classify(n: Node) -> void:
	var g := n as GeometryInstance3D
	if g == null or not (g.layers & 1):
		return
	if _main_only(g):
		g.layers = (g.layers & ~1) | MAIN_LAYER


func _main_only(g: GeometryInstance3D) -> bool:
	if g.extra_cull_margin >= 1000.0 or g.get_parent() is GrassField or g.name == "toon hull" or str(g.name).contains(" look "):
		return true
	var m: Material = g.material_override
	if m == null and g is MeshInstance3D and (g as MeshInstance3D).mesh:
		if (g as MeshInstance3D).mesh.get_surface_count() == 0: print("DBG empty ", g.get_path(), " ", (g as MeshInstance3D).mesh)
		m = (g as MeshInstance3D).mesh.surface_get_material(0)
	elif m == null and g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
		m = (g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
	var sm := m as ShaderMaterial
	if sm == null or sm.shader == null:
		return false
	var mode := sm.shader.code.get_slice("render_mode", 1).get_slice(";", 0)
	return _sea.has(sm) or _streams.has(sm) or mode.contains("blend_") or mode.contains("cull_front")


## The water plane the mirror serves this time: the nearest stream in view, else the sea.
func _plane(main: Camera3D) -> float:
	var eye := main.global_position
	var best := INF
	var y := NAN
	for pl: Array in _planes:
		var c: Vector3 = pl[0]
		var d := Vector2(eye.x - c.x, eye.z - c.z).length()
		if d >= STREAM_REACH or d >= best or eye.y <= c.y + 0.05:
			continue
		var hx: float = pl[1]
		var hz: float = pl[2]
		for p: Vector3 in [c, c + Vector3(hx, 0, hz), c + Vector3(-hx, 0, hz), c + Vector3(hx, 0, -hz), c + Vector3(-hx, 0, -hz)]:
			if main.is_position_in_frustum(p):
				best = d
				y = c.y
				break
	if is_nan(y) and not _sea.is_empty() and eye.y > _sea_y + 0.12 and -main.global_basis.z.y < 0.3:
		return _sea_y
	return y


func _process(dt: float) -> void:
	var main := get_parent().get_viewport().get_camera_3d()
	if main == null or main == cam:
		return
	_split_layers(main)
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 1.0 / maxf(_rate, 1.0)
	var y := _plane(main) if _strength > 0.0 else NAN
	var on_sea := not is_nan(y) and not _sea.is_empty() and is_equal_approx(y, _sea_y)
	for m: ShaderMaterial in _sea:
		m.set_shader_parameter(&"mirrorMix", _strength if on_sea else 0.0)
	for m: ShaderMaterial in _streams:
		m.set_shader_parameter(&"mirrorMix", 1.0 if not is_nan(y) and not on_sea else 0.0)
	if is_nan(y):
		return
	var full: Vector2 = get_parent().get_viewport().get_visible_rect().size
	var want := Vector2i(maxi(1, roundi(full.x * _res)), maxi(1, roundi(full.y * _res)))
	if size != want:
		size = want
	# sea-mirror.js reflectView: eye and both view axes mirrored in the plane.
	var t := main.global_transform
	var eye := Vector3(t.origin.x, 2.0 * y - t.origin.y, t.origin.z)
	var fwd := -t.basis.z
	var up := t.basis.y
	fwd.y = -fwd.y
	up.y = -up.y
	cam.global_transform = Transform3D.IDENTITY.looking_at(fwd, up).translated(eye)
	cam.fov = main.fov
	cam.keep_aspect = main.keep_aspect
	cam.h_offset = main.h_offset
	cam.v_offset = main.v_offset
	RenderingServer.global_shader_parameter_set(&"water_clip", Vector4(y, DEPTH_K, cam.near, cam.far))
	var proj := cam.get_camera_projection()
	var flip := Projection(Vector4(1, 0, 0, 0), Vector4(0, -1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1))  # texture row 0 is the top
	var vp := flip * proj * Projection(cam.global_transform.affine_inverse())
	for m: ShaderMaterial in _sea + _streams:
		m.set_shader_parameter(&"mirrorVP", vp)
	render_target_update_mode = SubViewport.UPDATE_ONCE
