class_name Emitters
extends Node
## Lights of the world (render/glow, data/emitters.json): lanterns, hearth fires, night
## windows, kettle steam, fireflies, moon and stars. The glow pass lets only these bleed
## (emit.only), draws a soft halo round them and warms the ground under them. Each frame
## the nearest MAX sources go to the glow material as view-space points: no lights, no
## extra draws. Sources are found once in the bake (camp.js offsets, scenery.js vertex
## colours, baked node names), so a new bake needs no edit here.

const DATA := "res://data/emitters.json"
const MAX := 8  # same as the shader's arrays
const FAR := 70.0  # metres: further sources are left out

## Tune keys [description, min, max, default]; emit.<kind> per kind from the data file.
static func keys() -> Dictionary:
	var out := {
		"emit.strength": ["빛나는 물체 세기 (등불·불·창호 빛 전체, 0 = 끔)", 0.0, 3.0, 1.0],
		"emit.only": ["빛나는 물체만 번지게 (0 = 지금처럼 밝은 곳 전부, 1 = 목록만)", 0.0, 1.0, 1.0],
		"emit.flicker": ["불빛 흔들림 (불꽃·등불이 살짝 일렁임, 0 = 멈춤)", 0.0, 3.0, 1.0],
		"emit.night": ["밤에 더 밝게 (해 진 뒤 빛을 더함, 0 = 그대로)", 0.0, 3.0, 0.6],
		"emit.halo": ["빛무리 (빛나는 물체 둘레 부드러운 빛, 0 = 없음)", 0.0, 3.0, 1.0],
		"emit.pool": ["주변 물들이기 (등불 아래 바닥·벽이 따뜻해짐, 0 = 없음)", 0.0, 3.0, 1.0],
	}
	for k: String in _data().kinds:
		out["emit." + k] = [str(_data().kinds[k].key), 0.0, 3.0, 1.0]
	return out


static var _cache: Dictionary = {}
static func _data() -> Dictionary:
	if _cache.is_empty():
		_cache = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _cache


static var _self: Emitters
static var dim := {}  # GeometryInstance3D -> 0..1: a lamp put out (issue 8, systems/night)

var _baked: BakedScene
var _view: ThreeView  # its finish keeps lamp-lit ground soft (finish.gdshader keep_soft)
var _hero: Node3D
var _values := {}
var _kinds := {}
var _sources: Array = []  # [kind, world position, GeometryInstance3D (visibility) or null, phase]
var _found := false
var _day: Node


## After Glow.install: one node in the bake, values from the keys' defaults.
static func install(baked: BakedScene, hero: Node3D, view: ThreeView = null) -> void:
	_self = Emitters.new()
	_self.name = "emitters"
	_self._baked = baked
	_self._hero = hero
	_self._view = view
	_self._kinds = _data().kinds
	var d := keys()
	for k: String in d:
		_self._values[k] = d[k][3]
	baked.add_child(_self)


## Live values from the studio: {emit.*: number}.
static func set_values(v: Dictionary) -> void:
	if _self:
		for k: String in v:
			_self._values[k] = v[k]


func _num(k: String) -> float:
	return float(_values.get(k, 0.0))


func _find() -> void:
	_found = true
	var camps: Array = []
	var world: Variant = JSON.parse_string(FileAccess.get_file_as_string(Tour.WORLD_PATH)) if FileAccess.file_exists(Tour.WORLD_PATH) else null
	if world is Dictionary:
		for p: Dictionary in world.places:
			var f: Dictionary = p.fire
			camps.append(Vector3(float(f.x), float(f.y), float(f.z)))
	var small: Array[GeometryInstance3D] = []
	var named := {}
	var scan := {}  # mesh rule -> [GeometryInstance3D]
	for n: Node in _baked.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var ab := gi.global_transform * gi.get_aabb()
		if ab.size.length() < 2.5:
			small.append(gi)
		named[str(gi.name)] = gi
		if gi is MeshInstance3D:
			var mesh := (gi as MeshInstance3D).mesh
			for s in (mesh.get_surface_count() if mesh else 0):
				var m := mesh.surface_get_material(s) as ShaderMaterial
				if m and m.shader.code.contains("uniform float paneNight"):
					scan.get_or_add("uniform:paneNight", []).append([gi, s])
			if str(gi.name).begins_with("home-details") and mesh:
				for s in mesh.get_surface_count():
					scan.get_or_add("name:home-details", []).append([gi, s])
	for kind: String in _kinds:
		for f: Dictionary in _kinds[kind].find:
			if f.has("camp"):
				var o := _vec(f.camp)
				var near := _vec(f.get("near", f.camp))
				for c: Vector3 in camps:
					var host := _nearest(small, c + near, 0.6)
					if host:
						_sources.append([kind, c + o, host, randf() * TAU])
			elif f.has("colors"):
				for rule: String in f.meshes:
					for e: Array in scan.get(rule, []):
						for at: Vector3 in _clusters(e[0], e[1], f.colors, float(f.get("merge", 1.0))):
							_sources.append([kind, at, e[0], randf() * TAU])
			elif f.has("node") and named.has(str(f.node)):
				var gi: GeometryInstance3D = named[str(f.node)]
				_sources.append([kind, (gi.global_transform * gi.get_aabb()).get_center(), gi, randf() * TAU])
			elif f.has("hero"):
				_sources.append([kind, _vec(f.hero), null, randf() * TAU])
	var count := {}
	for s: Array in _sources:
		count[s[0]] = int(count.get(s[0], 0)) + 1
	print("EMITTERS ", count)


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _nearest(list: Array[GeometryInstance3D], at: Vector3, within: float) -> GeometryInstance3D:
	var best: GeometryInstance3D = null
	var bd := within
	for gi: GeometryInstance3D in list:
		var d := (gi.global_transform * gi.get_aabb()).get_center().distance_to(at)
		if d < bd:
			bd = d
			best = gi
	return best


## Centres of the patches of these vertex colours (sRGB hex) in one surface, `merge` metres apart.
static func _clusters(gi: GeometryInstance3D, surface: int, colors: Array, merge: float) -> Array[Vector3]:
	var mesh := (gi as MeshInstance3D).mesh
	var arr := mesh.surface_get_arrays(surface)
	var out: Array[Vector3] = []
	if not arr[Mesh.ARRAY_COLOR] is PackedColorArray:
		return out
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var want: Array[Color] = []
	for h: String in colors:
		want.append(Color(h))
		want.append(Color(h).srgb_to_linear())  # the bake may keep either
	var sums: Array[Vector3] = []
	var ns: Array[int] = []
	var xf := gi.global_transform
	for i in cols.size():
		var c := cols[i]
		var hit := false
		for w: Color in want:
			if absf(c.r - w.r) + absf(c.g - w.g) + absf(c.b - w.b) < 0.008:
				hit = true
				break
		if not hit:
			continue
		var p := xf * verts[i]
		var k := 0
		while k < sums.size() and (sums[k] / ns[k]).distance_to(p) > merge:
			k += 1
		if k == sums.size():
			sums.append(Vector3.ZERO)
			ns.append(0)
		sums[k] += p
		ns[k] += 1
	for k in sums.size():
		out.append(sums[k] / ns[k])
	return out


func _process(_dt: float) -> void:
	if not _found:
		_find()
	var mat := Glow.material()
	var cam := get_viewport().get_camera_3d()
	if mat == null or cam == null:
		return
	if _day == null:
		_day = get_tree().root.get_node_or_null("Daylight")
	var night := float(_day.get("night")) if _day else 0.0
	var warmth := float(_day.get("warmth")) if _day else 0.0
	var dusk := minf(1.0, night + 0.35 * warmth)  # camp.js nightGlow
	var t := Time.get_ticks_msec() / 1000.0
	var all := _num("emit.strength")
	var view := cam.global_transform.affine_inverse()
	var eye := cam.global_position
	var picked: Array = []  # [distance / rank, view pos, tint, reach]
	for s: Array in _sources:
		var k: Dictionary = _kinds[s[0]]
		var lvl := _level(k, str(s[0]), dusk, all, t, float(s[3]))
		if lvl < 0.01:
			continue
		var host: GeometryInstance3D = s[2]
		if host and not host.is_visible_in_tree():
			continue
		if host and dim.has(host):
			lvl *= float(dim[host])
			if lvl < 0.01:
				continue
		var at: Vector3 = s[1]
		if s[0] == "firefly" and _hero:
			at = _hero.global_position + at
		var d := eye.distance_to(at)
		if d > FAR:
			continue
		var v := view * at
		if v.z > float(k.get("pool", 0.0)) + 1.0:  # behind the camera and its pool too
			continue
		var c := Color(str(k.color))
		picked.append([d / float(k.get("rank", 1.0)), Vector4(v.x, v.y, v.z, float(k.get("pool", 0.0))), Vector4(c.r * lvl, c.g * lvl, c.b * lvl, float(k.get("halo", 0.0))), Vector4(float(k.get("mask", 0.0)), minf(lvl * 2.0, 1.0), 0.1 + 0.9 * dusk, float(k.get("body", 0.0)))])
	picked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var at_v := PackedVector4Array()
	var tint := PackedVector4Array()
	var reach := PackedVector4Array()
	at_v.resize(MAX)
	tint.resize(MAX)
	reach.resize(MAX)
	var n := mini(picked.size(), MAX)
	for i in n:
		at_v[i] = picked[i][1]
		tint[i] = picked[i][2]
		reach[i] = picked[i][3]
	mat.set_shader_parameter(&"emit_at", at_v)
	mat.set_shader_parameter(&"emit_tint", tint)
	mat.set_shader_parameter(&"emit_reach", reach)
	mat.set_shader_parameter(&"emit_n", n)
	mat.set_shader_parameter(&"emit_set", Vector4(_num("emit.only"), _num("emit.pool"), _num("emit.halo"), 0.0))
	var moon := _level(_kinds.get("moon", {}), "moon", dusk, all, t, 0.0) * night
	var star := _level(_kinds.get("star", {}), "star", dusk, all, t, 0.0) * night
	var sun: Vector3 = _day.get("moon_dir") if _day else Vector3.UP
	mat.set_shader_parameter(&"emit_sky", Vector4(moon, star, 0.0, 0.0))
	mat.set_shader_parameter(&"emit_moon", (sun + Vector3(0.016, 0.012, 0.004)).normalized())
	Glow.emitting(all > 0.0)
	if _view:
		_view.set_finish(&"keep_soft", 1.0 if all > 0.0 else 0.0)


## Brightness of one source now: kind strength x studio x hour x flicker.
func _level(k: Dictionary, kind: String, dusk: float, all: float, t: float, phase: float) -> float:
	if k.is_empty():
		return 0.0
	var hour := lerpf(float(k.get("day", 0.0)), 1.0, dusk) * (1.0 + _num("emit.night") * dusk)
	var fl := float(k.get("flicker", 0.0)) * _num("emit.flicker")
	var flick := 1.0 + fl * 0.22 * (0.55 * sin(t * 9.1 + phase) + 0.3 * sin(t * 15.7 + phase * 2.3) + 0.15 * sin(t * 27.3 + phase * 3.1))
	return float(k.get("strength", 1.0)) * _num("emit." + kind) * all * hour * maxf(flick, 0.0)
