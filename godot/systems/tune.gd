class_name Tune
extends Node
## Live tuning (dev only, never saved): the open game reads tune.json every
## 0.5 s and applies changed values without a restart. Web: fetched next to
## index.html (live/tune.json); desktop: --tune=<path>. A missing or broken
## file keeps the current values; a key left out goes back to its default.
## Edit it with tune.py (set / get / list / reset / goto).

# Read by Player.place_camera and Flight.step (1.0 / 0.0 = the original).
static var cam_distance := 1.0
static var cam_height := 0.0
static var fov := 0.0
static var speed := 1.0
static var jump := 1.0

const POLL := """
window.mgTune = window.mgTune || (() => {
  const s = { text: '', style: document.createElement('style') }
  document.head.append(s.style)
  setInterval(() => fetch('tune.json?' + Date.now(), { cache: 'no-store' })
    .then((r) => (r.ok ? r.text() : null)).then((t) => { if (t != null) s.text = t }).catch(() => {}), 500)
  return s
})()
"""

var game: Node
var _path := ""
var _age := 0.0
var _text := ""
var _applied := {}
var _keys := {}  # key -> [desc, min, max, default]
var _grass: Array[ShaderMaterial] = []
var _tail: Node3D


func _init(g: Node) -> void:
	game = g
	name = "Tune"
	var baked: BakedScene = g.baked
	for l: Dictionary in baked.manifest.lights:
		var c: Array = l.color
		var hex := Color(float(c[0]), float(c[1]), float(c[2])).to_html(false)
		if l.type == "DirectionalLight":
			_key("sun.energy", "햇빛 세기 (배수)", 0, 4, 1.0)
			_key("sun.color", "햇빛 색", 0, 0, hex)
			_key("sun.angle", "해 방위 회전 (도)", -180, 180, 0.0)
			_key("sun.height", "해 높이 더하기 (도)", -60, 60, 0.0)
		elif l.type == "HemisphereLight":
			var gc: Array = l.groundColor
			_key("ambient.energy", "주변광 세기 (배수)", 0, 4, 1.0)
			_key("ambient.sky", "주변광 하늘 색", 0, 0, hex)
			_key("ambient.ground", "주변광 땅 색", 0, 0, Color(float(gc[0]), float(gc[1]), float(gc[2])).to_html(false))
	var fog: Variant = baked.manifest.get("fog")
	if fog is Dictionary:
		var f: Color = BakedScene.srgb(fog.color)
		_key("fog.color", "안개 색", 0, 0, f.to_html(false))
		_key("fog.near", "안개 시작 거리 (m)", 0, 400, float(fog.get("near", 0.0)))
		_key("fog.far", "안개 끝 거리 (m)", 1, 1000, float(fog.get("far", 0.0)))
	for u: String in ["horizon", "zenith", "glow"]:
		var v: Variant = _uniform(u)
		if v is Vector3:
			_key("sky." + u, "하늘 색 (%s)" % u, 0, 0, Color(v.x, v.y, v.z).to_html(false))
	_key("grade.saturation", "채도 (배수)", 0, 3, 1.0)
	_key("grade.contrast", "대비 (배수)", 0, 3, 1.0)
	_key("grade.brightness", "밝기 (배수)", 0, 3, 1.0)
	_key("grass.height", "풀 키 (배수)", 0, 4, 1.0)
	_key("grass.sway", "풀 흔들림 (배수)", 0, 5, 1.0)
	_key("grass.color", "풀 색 곱하기", 0, 0, "ffffff")
	_key("camera.distance", "카메라 거리 (배수)", 0.2, 4, 1.0)
	_key("camera.height", "카메라 높이 더하기 (m)", -3, 6, 0.0)
	_key("camera.fov", "시야각 (도, 0 = 원래)", 0, 120, 0.0)
	_key("hero.height", "문길 키 (배수)", 0.3, 3, 1.0)
	_key("hero.head", "문길 머리 크기 (배수)", 0.3, 3, 1.0)
	_key("hero.speed", "걷기·달리기 속도 (배수)", 0.1, 5, 1.0)
	_key("hero.jump", "점프 높이 (배수)", 0.1, 4, 1.0)
	_key("tail.size", "꼬리 크기 (배수)", 0, 4, 1.0)
	_key("ui.scale", "HUD 전체 크기 (배수)", 0.4, 3, 1.0)
	_key("ui.button", "버튼 크기 (배수)", 0.4, 3, 1.0)
	_key("ui.text", "글자 크기 (배수)", 0.4, 3, 1.0)
	_key("sound.volume", "전체 소리 (0~1)", 0, 1, 1.0)
	_key("time.night", "밤 정도 0~1 (-1 = 원래)", -1, 1, -1.0)
	_key("time.warmth", "노을 따뜻함 0~1 (-1 = 원래)", -1, 1, -1.0)
	_key("goto", "문길 위치: 섬 이름 또는 섬.fire|spring|den|resident", 0, 0, "")
	for n in baked.rig_nodes:
		if n.name == "문길 꼬리":
			_tail = n
	_patch_grass()  # before the first frame: a later patch recompiles the meadow (~14 s hitch in WebKit)
	if OS.has_feature("web"):
		JavaScriptBridge.eval(POLL, true)
	else:
		_path = Probe.value("tune")


func _key(k: String, desc: String, lo: float, hi: float, def: Variant) -> void:
	_keys[k] = [desc, lo, hi, def]


func _uniform(u: String) -> Variant:
	for m in (game.baked as BakedScene)._all:
		if m.shader.get_shader_uniform_list().any(func(d: Dictionary) -> bool: return d.name == u):
			return m.get_shader_parameter(u)
	return null


func _process(dt: float) -> void:
	_age += dt
	if _age < 0.5:
		return
	_age = 0.0
	var text := ""
	if OS.has_feature("web"):
		text = str(JavaScriptBridge.eval("mgTune.text", true))
	elif _path != "" and FileAccess.file_exists(_path):
		text = FileAccess.get_file_as_string(_path)
	if text == _text or text.strip_edges() == "":
		return
	_text = text
	var data: Variant = JSON.parse_string(text)
	if data is Dictionary:
		apply(data)


## Every known key: the file's value, or the default when it is left out.
func apply(data: Dictionary) -> void:
	var want := {}
	for k: String in _keys:
		want[k] = data.get(k, _keys[k][3])
	var changed: Array = want.keys().filter(func(k: String) -> bool: return str(_applied.get(k, _keys[k][3])) != str(want[k]))
	_applied = want
	var groups := {}
	for k: String in changed:
		groups[k.get_slice(".", 0)] = true
	if groups.has("sun") or groups.has("ambient"):
		_lights()
	if groups.has("fog"):
		var fc := _color("fog.color")
		RenderingServer.global_shader_parameter_set(&"three_fog_color", Vector3(fc.r, fc.g, fc.b))
		RenderingServer.global_shader_parameter_set(&"three_fog_range", Vector2(_num("fog.near"), _num("fog.far")))
	if groups.has("sky"):
		for u: String in ["horizon", "zenith", "glow"]:
			if _keys.has("sky." + u):
				var c := _color("sky." + u)
				game.baked.set_uniform(StringName(u), Vector3(c.r, c.g, c.b))
	if groups.has("grade"):
		(game.view as ThreeView).set_finish(&"grade", Vector3(_num("grade.saturation"), _num("grade.contrast"), _num("grade.brightness")))
	if groups.has("grass"):
		_patch_grass()
		var gc := _color("grass.color")
		for m in _grass:
			m.set_shader_parameter(&"tune_grass", Vector3(_num("grass.height"), _num("grass.sway"), 1.0))
			m.set_shader_parameter(&"tune_grass_tint", Vector3(gc.r, gc.g, gc.b))
	cam_distance = _num("camera.distance")
	cam_height = _num("camera.height")
	fov = _num("camera.fov")
	speed = _num("hero.speed")
	jump = _num("hero.jump")
	var hero: Node3D = game.hero
	if hero:
		hero.scale = Vector3.ONE * _num("hero.height")
	if game.rig and game.rig.head:
		(game.rig.head as Node3D).scale = Vector3.ONE * _num("hero.head")
	if _tail:
		_tail.scale = Vector3.ONE * _num("tail.size")
	if groups.has("ui") and OS.has_feature("web"):
		var css := "#mgUi{zoom:%s}#mgUi button{zoom:%s}#mgUi{font-size:%s%%}" % [_num("ui.scale"), _num("ui.button"), _num("ui.text") * 100.0]
		JavaScriptBridge.eval("mgTune.style.textContent=%s" % JSON.stringify(css), true)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(_num("sound.volume"), 0.0001)))
	for u: String in ["night", "warmth"]:
		if changed.has("time." + u) and _num("time." + u) >= 0.0:
			game.baked.set_uniform(StringName(u), _num("time." + u))
	if changed.has("goto") and str(want.goto) != "":
		_goto(str(want.goto).get_slice("#", 0))


func _num(k: String) -> float:
	var v: Variant = _applied.get(k, _keys[k][3])
	var lo: float = _keys[k][1]
	var hi: float = _keys[k][2]
	return clampf(float(v), lo, hi) if v is float or v is int else float(_keys[k][3])


func _color(k: String) -> Color:
	var v: Variant = _applied.get(k, _keys[k][3])
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color.from_string(str(v), Color.from_string(str(_keys[k][3]), Color.WHITE))


func _lights() -> void:
	for l: Dictionary in game.baked.manifest.lights:
		if l.type == "DirectionalLight":
			var p: Array = l.position
			var t: Array = l.target
			var dir := (Vector3(float(p[0]), float(p[1]), float(p[2])) - Vector3(float(t[0]), float(t[1]), float(t[2]))).normalized()
			var flat := Vector2(dir.x, dir.z).length()
			var elev := clampf(atan2(dir.y, flat) + deg_to_rad(_num("sun.height")), -1.5, 1.5)
			var az := atan2(dir.x, dir.z) + deg_to_rad(_num("sun.angle"))
			dir = Vector3(sin(az) * cos(elev), sin(elev), cos(az) * cos(elev))
			var c := _color("sun.color")
			RenderingServer.global_shader_parameter_set(&"three_sun_color", Vector3(c.r, c.g, c.b) * float(l.intensity) * _num("sun.energy"))
			RenderingServer.global_shader_parameter_set(&"three_sun_dir", dir)
		elif l.type == "HemisphereLight":
			var e: float = float(l.intensity) * _num("ambient.energy")
			var s := _color("ambient.sky")
			var g := _color("ambient.ground")
			RenderingServer.global_shader_parameter_set(&"three_hemi_sky", Vector3(s.r, s.g, s.b) * e)
			RenderingServer.global_shader_parameter_set(&"three_hemi_ground", Vector3(g.r, g.g, g.b) * e)


## The meadow program has no height/sway/tint inputs: add them the first time
## a grass key is set (defaults 1 = the original blade).
func _patch_grass() -> void:
	if not _grass.is_empty():
		return
	var done := {}
	for m in (game.baked as BakedScene)._all:
		var sh := m.shader
		if not sh.code.contains("float tall=abs(root.w)*farFade"):  # also matches once patched (shared shaders)
			continue
		_grass.append(m)
		if done.has(sh):
			continue
		done[sh] = true
		sh.code = sh.code.replace("uniform float meadowTime;", "uniform float meadowTime;\nuniform vec3 tune_grass = vec3(1.0);\nuniform vec3 tune_grass_tint = vec3(1.0);") \
			.replace("float tall=abs(root.w)*farFade;", "float tall=abs(root.w)*farFade*tune_grass.x;") \
			.replace("offset+=wind*h*h*", "offset+=wind*tune_grass.y*h*h*") \
			.replace("bladeTone=mix(pigment*", "bladeTone=tune_grass_tint*mix(pigment*")
	print("tune: grass materials %d, programs %d" % [_grass.size(), done.size()])


func _goto(place: String) -> void:
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Tour.WORLD_PATH))
	var names: Array = world.names
	var i := names.find(place.get_slice(".", 0))
	if i < 0:
		push_warning("tune goto: unknown place " + place)
		return
	var p: Player = game.player
	Flight.reset(p, p.stage, i)
	var sub := place.get_slice(".", 1) if place.contains(".") else ""
	var spot: Variant = (world.places[i] as Dictionary).get(sub) if sub != "" else null
	if spot is Dictionary:
		p.x = float(spot.x)
		p.z = float(spot.z)
		p.y = float(spot.y)
