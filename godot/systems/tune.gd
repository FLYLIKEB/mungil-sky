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
  const s = { text: '', style: document.createElement('style'), framed: window.top !== window, spot: localStorage.getItem('mgDevSpot') || '' }
  document.head.append(s.style)
  const file = new URLSearchParams(location.search).get('tune') || 'tune.json'  // ?tune=<file>: a private test file
  setInterval(() => fetch(file + '?' + Date.now(), { cache: 'no-store' })
    .then((r) => (r.ok ? r.text() : null)).then((t) => { if (t != null) s.text = t }).catch(() => {}), 500)
  // Outside the studio the game starts from the studio's default template (owner: "내 기본"),
  // read from the server when it has one; the build's data/tune_house.json covers the rest.
  s.house = ''
  if (!s.framed) fetch('data/templates/_설정.json', { cache: 'no-store' }).then((r) => r.json())
    .then((c) => fetch('data/templates/' + encodeURIComponent(c.default) + '.json', { cache: 'no-store' })).then((r) => r.json())
    .then((t) => { if (t && t.values) s.house = JSON.stringify(t.values) }).catch(() => {})
  return s
})()
"""

var game: Node
var _path := ""
var _age := 0.5  # first poll on the first frame: the house defaults apply at once
var _text := ""
var _applied := {}
var _house := {}  # outside the studio: defaults from the studio's default template (mgTune.keys keep the original's)
var _house_text := ""
var _keys := {}  # key -> [desc, min, max, default]
var _tail: Node3D
var _restored := false
var _scale_base := {}  # node -> baked scale
var _day: SkyState
var _cloud_nodes: Array[MeshInstance3D] = []
var _ground := -1
var _sea: SeaLook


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
	_key("sun.shafts", "햇살 줄기 세기 (배수)", 0, 5, 1.0)
	_key("wind.angle", "바람 방향 회전 (도)", -180, 180, 0.0)
	_key("wind.gust", "돌풍 세기 (배수)", 0, 5, 1.0)
	_key("leaf.sway", "나뭇잎 빛 흔들림 (배수)", 0, 5, 1.0)
	_key("water.waves", "물결 세기 (배수)", 0, 5, 1.0)
	for k: String in WaterLook.KEYS:  # render/water: owner-water-ref.jpg's teal and light net (caustic 0, clear 0 = the current picture)
		var d: Array = WaterLook.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in WaterReflect.KEYS:  # render/water: the landscape mirrored in the streams and the sea
		var d: Array = WaterReflect.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in Komorebi.KEYS:  # render/komorebi: sunlight through the leaves (0 = the current picture)
		var d: Array = Komorebi.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in Glow.KEYS:  # render/glow: soft light, warm air, backlit edges (all 0 = the current picture)
		var d: Array = Glow.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	var ek := Emitters.keys()  # render/glow/emitters.gd: only the lights of data/emitters.json bleed, halo, warm pool
	for k: String in ek:
		var d: Array = ek[k]
		_key(k, d[0], d[1], d[2], d[3])
	_key("grade.saturation", "채도 (배수)", 0, 3, 1.0)
	_key("grade.contrast", "대비 (배수)", 0, 3, 1.0)
	_key("grade.brightness", "밝기 (배수)", 0, 3, 1.0)
	for k: String in Toon.KEYS:  # render/toon: toon shading and the common ink line (0 = the current picture)
		var d: Array = Toon.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in BuildingTex.KEYS:  # systems/building_tex: wood, stone, roof tile, plaster, paper (0 = the current picture)
		var d: Array = BuildingTex.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in CampProps.KEYS:  # systems/props_tripo: the Tripo-remade lantern and tea tools
		var d: Array = CampProps.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	_key("grass.height", "풀 키 (배수)", 0, 4, 1.0)
	_key("grass.sway", "풀 흔들림 (배수)", 0, 5, 1.0)
	_key("grass.color", "풀 색 곱하기", 0, 0, "ffffff")
	_key("grass.density", "풀 빽빽함 (배수, 0 = 원래 풀)", 0, 4, 0.0)
	_key("grass.distance", "풀 보이는 거리 (m)", 10, 120, 40.0)
	_key("grass.match", "풀 색이 땅색 따라가기 (0 = 원래 색, 1 = 땅색)", 0, 1, 0.85)
	_key("grass.length", "새 풀 길이 (배수, grass.height는 원래 풀만)", 0, 3, 1.0)
	_key("grass.width", "새 풀 잎 폭 (배수, 1 = 얇은 기본)", 0.2, 3, 1.0)
	_key("grass.pastel", "새 풀 파스텔 (0 = 선명, 1 = 부드럽게)", 0, 1, 0.5)
	_key("grass.tip", "새 풀 끝 밝기·노란 강조 (0 = 없음, 1 = 원래 풀)", 0, 1, 0.25)
	for k: String in TreeGrove.KEYS:  # systems/trees: the Blender trees (trees.new 0 = the original trees)
		var d: Array = TreeGrove.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in SeaLook.KEYS:  # render/sea: the new underwater view (sea.new 0 = the current picture)
		var d: Array = SeaLook.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in MountainRange.KEYS:  # systems/mountains: the snowy far ranges (mountain.new 0 = the original peaks)
		var d: Array = MountainRange.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in Anhaesan.KEYS:  # systems/cast: 안개산 mist (gd-cast)
		var d: Array = Anhaesan.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in Cast.KEYS:  # systems/cast: the people's idle motion and talk reach (gd-cast)
		var d: Array = Cast.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in Taste.KEYS:  # systems/taste: the lost taste, the clear cup, 회감
		var d: Array = Taste.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	for k: String in TearoomGuests.KEYS:  # systems/guests: the hall's guests (issue 1)
		var d: Array = TearoomGuests.KEYS[k]
		_key(k, d[0], d[1], d[2], d[3])
	var bk := Biomes.keys()  # systems/biomes: terrain kinds (biome.on 0 = the current picture)
	for k: String in bk:
		var d: Array = bk[k]
		_key(k, d[0], d[1], d[2], d[3])
	_key("camera.distance", "카메라 거리 (배수)", 0.2, 4, 1.0)
	_key("camera.height", "카메라 높이 더하기 (m)", -3, 6, 0.0)
	_key("camera.fov", "시야각 (도, 0 = 원래)", 0, 120, 0.0)
	_key("hero.height", "문길 키 (배수)", 0.3, 3, 1.0)
	_key("hero.head", "문길 머리 크기 (배수)", 0.3, 3, 1.0)
	_key("hero.face", "문길 얼굴 길이 (배수, 1 = 원본)", 0.8, 1.2, 1.0)
	_key("hero.cheek", "아래 볼살 (코끝~입 높이 옆볼을 옆으로 통통하게, 0 = 예전 얼굴, 1 = 통통, 2 = 아주 통통)", 0, 2, HeroParts.CHEEK)
	_key("hero.cheekbone", "광대 폭 (눈 아래~눈 옆 앞볼 부풀림, 0 = 볼 키우기 전, 1 = 앞서 키운 광대)", 0, 2, HeroParts.CHEEKBONE)
	_key("hero.backhair", "문길 뒷머리 길이 (1 = 목을 덮는 새 길이, 0.55 = 예전 길이)", 0.3, 1.4, 1.0)
	_key("hero.outfit", "새 옷·머리 (0 = 지금, 1 = 새 모습)", 0, 1, HeroParts.OUTFIT)
	_key("hero.look", "연이 수준 마감 (0 = 지금, 1 = 1차: 눈·피부·머리 다발·겹깃·소매 끝, 2 = 2차: 손가락·무광 천·턱선·머리 결·소매 주름, 3 = 템플릿 문길: 캐릭터 틀로 만든 얼굴·옷, 비교용)", 0, 3, HeroParts.LOOK)
	_key("hero.speed", "걷기·달리기 속도 (배수)", 0.1, 5, 1.0)
	_key("hero.jump", "점프 높이 (배수)", 0.1, 4, 1.0)
	_key("tail.size", "꼬리 크기 (배수)", 0, 4, 1.0)
	_key("ui.scale", "HUD 전체 크기 (배수)", 0.4, 3, 1.0)
	_key("ui.button", "버튼 크기 (배수)", 0.4, 3, 1.0)
	_key("ui.text", "글자 크기 (배수)", 0.4, 3, 1.0)
	_key("sound.volume", "전체 소리 (0~1)", 0, 1, 1.0)
	_key("time.night", "밤 정도 0~1 (-1 = 원래)", -1, 1, -1.0)
	_key("sky.cloudmesh", "각진 구름 덩어리 (0 = 숨김: 하늘에 그린 구름만, 1 = 보임)", 0, 1, 0.0)
	_key("night.dark", "밤 어둡기 (0 = 원본 밤, 1 = 아주 캄캄; 등불·화덕은 그대로)", 0, 0.95, 0.6)
	_key("time.warmth", "노을 따뜻함 0~1 (-1 = 원래)", -1, 1, -1.0)
	_key("combat.duel", "영역 끝 대결 (1 = 영역 일을 마치면 그 영역 사람과 턴제로 겨룸, 이슬터 오리베·안개산 무진·약초섬 요괴 다인·솔재 센리큐; 0 = 끔. 동물은 늘 실시간)", 0, 1, 1.0)
	_key("combat.duel_show", "대결 바로 보기 (켜면 이슬터 의뢰를 마친 상태로 오리베 앞에 서서 대련 시작)", 0, 1, 0.0)
	_key("look.new", "새 모습 켜기 (0 = 원본, 1 = 새 모습)", 0, 1, 0.0)
	_key("ride.on", "운룡 켜기 (1 = 안개산 구름바다와 운룡, 0 = 끔)", 0, 1, 1.0)  # ride-giant
	_key("ride.speed", "운룡 나는 빠르기 (m/초)", 8, 40, 19.0)
	_key("ride.reach", "올라탈 수 있는 거리 (m, 등이 지나갈 때 점프)", 3, 20, 9.0)
	_key("ride.cam", "타고 있을 때 카메라 거리 (배수)", 0.5, 3, 1.25)
	_key("ride.wave", "등 물결 높이 (m, 구름 위로 솟았다 잠기는 정도)", 0, 12, 5.0)
	_key("ride.wave_len", "등 물결 간격 (m)", 15, 90, 40.0)
	_key("ride.mane", "갈기 흔들림 (배수)", 0, 3, 1.0)
	_key("ride.color_back", "운룡 등 색 (비늘 가운데)", 0, 0, "2f6c78")
	_key("ride.color_edge", "운룡 비늘 테·등줄기·마디 색", 0, 0, "1d3f4c")
	_key("ride.color_flank", "운룡 옆구리 색", 0, 0, "72a9a6")
	_key("ride.color_belly", "운룡 배 색", 0, 0, "f0e4c2")
	_key("ride.color_mix", "운룡 색 입히기 (0 = 구운 원래 색, 1 = 위 색)", 0, 1, 1.0)
	_key("goto", "문길 위치: 섬 이름 또는 섬.fire|spring|den|resident, 또는 @x,y,z[,yaw[,섬 번호]] (좌표, 섬 기본 0 솔재), guest·guest.menu (다실 손님 시험), duel (오리베 대련 바로 보기), duel.mujin · duel.yokai · duel.rikyu (그 대련 바로 보기), water (돌샘 물 긷는 자리)", 0, 0, "")
	for n in baked.rig_nodes:
		if n.name == "문길 꼬리":
			_tail = n
	for n: Node3D in [g.hero, g.rig.head if g.rig else null, _tail]:
		if n:
			_scale_base[n] = n.scale
	_day = (Engine.get_main_loop() as SceneTree).root.get_node("Daylight")  # by path: --script checks compile Tune before autoloads exist
	for k: int in 2:  # world.js cloud meshes (Daylight finds their materials); the sky's own wisps stay
		for m: ShaderMaterial in (_day.get("_clouds") as Array)[k]:
			for i: int in baked.mesh_nodes:
				var mi := baked.mesh_nodes[i] as MeshInstance3D
				if mi and mi.get_active_material(0) == m:
					_cloud_nodes.append(mi)
	_show_clouds()
	_day.uploaded.connect(_overlay)  # the hour's light first, then what the studio changed
	Toon.install(baked)  # before the first frame: later changes are uniforms only
	if g.grass:  # the grass takes the ground's toon shading
		(g.grass as GrassField).toon()
	Komorebi.install(baked)  # before the first frame: later changes are uniforms only
	Glow.install(baked)  # one screen pass, hidden when every value is 0
	Emitters.install(baked, g.hero, g.view)  # lights of the world, into the glow pass each frame
	WaterLook.install(baked)  # before WaterReflect: the mirror lies over the light net
	WaterReflect.install(baked)  # before the first frame: later changes are uniforms only
	_sea = SeaLook.install(g)  # after Toon: its shaders read the toon globals
	_patch_shaders()
	BuildingTex.install(baked)  # before the first frame: later changes are uniforms only
	if OS.has_feature("web"):
		JavaScriptBridge.eval(POLL, true)
		JavaScriptBridge.eval("mgTune.keys=%s" % JSON.stringify(_keys), true)  # studio: {key: [desc, min, max, default]} of this build
	else:
		for a in OS.get_cmdline_user_args():  # --tune=<path> (no Probe: --script checks load Tune via Flight)
			if a.begins_with("--tune="):
				_path = a.trim_prefix("--tune=")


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
	_spot()
	if OS.has_feature("web") and not bool(JavaScriptBridge.eval("mgTune.framed", true)):
		var h := str(JavaScriptBridge.eval("mgTune.house", true))
		if h == "" and _house_text == "":
			h = FileAccess.get_file_as_string("res://data/tune_house.json")
		if h != "" and h != _house_text:
			_house_text = h
			_house = _valid(JSON.parse_string(h))
			_text = ""  # apply again over the new defaults
			if text.strip_edges() == "":
				text = "{}"
	if text == _text or text.strip_edges() == "":
		return
	_text = text
	var data: Variant = JSON.parse_string(text)
	if data is Dictionary:
		apply(data)


## Template values the game knows, inside each key's range (old placeholders are dropped).
func _valid(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		return out
	for k: String in v:
		if not _keys.has(k) or k.begins_with("css."):
			continue
		var x: Variant = v[k]
		var d: Variant = _keys[k][3]
		if d is String:
			if x is String or x is Array:
				out[k] = x
		elif (x is float or x is int) and float(x) >= float(_keys[k][1]) and float(x) <= float(_keys[k][2]):
			out[k] = x
	return out


## Every known key: the file's value, or the default when it is left out.
func apply(data: Dictionary) -> void:
	var want := {}
	for k: String in _keys:
		want[k] = data.get(k, _house.get(k, _keys[k][3]))
	var changed: Array = want.keys().filter(func(k: String) -> bool: return str(_applied.get(k, _keys[k][3])) != str(want[k]))
	_applied = want
	var groups := {}
	for k: String in changed:
		groups[k.get_slice(".", 0)] = true
	if groups.has("sun") or groups.has("ambient") or groups.has("fog") or groups.has("sky") or groups.has("time") or groups.has("night"):
		_day.turn = Vector2(_num("sun.angle"), _num("sun.height"))
		_day.force_warmth = _num("time.warmth")
		_day.force_night = _num("time.night")
		_day.refresh()  # next frame: the hour's light, then _overlay
	if groups.has("grade"):
		(game.view as ThreeView).set_finish(&"grade", Vector3(_num("grade.saturation"), _num("grade.contrast"), _num("grade.brightness")))
	if groups.has("grass") or groups.has("wind") or changed.has("biome.on"):
		var gc := _color("grass.color")
		game.baked.set_uniform(&"tune_grass", Vector3(_num("grass.height"), _num("grass.sway"), 1.0))
		game.baked.set_uniform(&"tune_grass_tint", Vector3(gc.r, gc.g, gc.b))
		game.baked.set_uniform(&"tune_wind", Vector2(deg_to_rad(_num("wind.angle")), _num("wind.gust")))
		game.baked.set_uniform(&"grass_match", _num("grass.match"))
		game.baked.set_uniform(&"grass_length", _num("grass.length"))
		game.baked.set_uniform(&"grass_blade", _num("grass.width"))
		game.baked.set_uniform(&"grass_pastel", _num("grass.pastel"))
		game.baked.set_uniform(&"grass_tip", _num("grass.tip"))
		if game.grass:
			(game.grass as GrassField).configure(maxf(_num("grass.density"), 1.0 if _num("biome.on") >= 0.5 else 0.0), _num("grass.distance"))  # the kinds need the new grass
	if groups.has("trees") and game.get("trees"):
		(game.trees as TreeGrove).configure(_num("trees.new") >= 0.5, _num("trees.sway"), _num("trees.flutter"), _num("trees.leaf"), _num("trees.cut"), _num("trees.detail"), _num("trees.cherry"))
	if groups.has("biome") and game.get("biomes"):
		var bv := {}
		for k: String in want:
			if k.begins_with("biome."):
				bv[k] = want[k]
		(game.biomes as Biomes).configure(bv)
	if groups.has("sea"):
		_sea.configure(_num("sea.new") >= 0.5, _num("sea.shafts"), _num("sea.caustics"), _num("sea.depthfog"), _color("sea.color"), _color("sea.shallow"), _num("sea.plants"), _num("sea.sway"), _num("sea.fish"), _num("sea.motes"))
		_sea.edges(_num("sea.cliff"), _num("sea.bedmatch"))
	if groups.has("ride") and game.get("ride"):  # ride-giant
		var rv := {}
		for k: String in want:
			if k.begins_with("ride."):
				rv[k] = want[k]
		(game.ride as RidePlay).configure(rv)
	if groups.has("mountain") and game.get("mountains"):
		(game.mountains as MountainRange).configure(_num("mountain.new") >= 0.5, _num("mountain.snow"), _num("mountain.haze"))
	if groups.has("npc") and game.get("anhaesan"):
		(game.anhaesan as Anhaesan).set_mist(_num("npc.mist"), _num("npc.mistrise"))
	if groups.has("npc") and game.get("cast"):
		(game.cast as Cast).tune(_num)
	if groups.has("taste"):
		Taste.tune(_num)
	if groups.has("guest") and game.get("guests"):
		(game.guests as TearoomGuests).tune(_num)
	if groups.has("leaf"):
		game.baked.set_uniform(&"tune_leaf", _num("leaf.sway"))
	if groups.has("toon") or groups.has("outline"):
		Toon.set_values(_num("toon.strength"), _num("toon.steps"), _num("toon.soft"), _num("toon.world"), _color("toon.shadow"), 0.0, _num("outline.width"), _num("outline.far"), _color("outline.color"))
		Toon.set_face(_num("toon.face"), _color("toon.skin"))
		Toon.set_calm(_num("toon.calm"), _num("toon.calm_white"), _color("toon.calm_tint"))
	if groups.has("rim"):
		Toon.set_rim(_num("rim.strength"), _num("rim.width"), _num("rim.sharp"), _color("rim.color"), _num("rim.glow"), _num("rim.world"))
	if groups.has("building"):
		BuildingTex.set_values(_num("building.texture"), _num("building.scale"), _num("building.far"))
		CampProps.set_values(_num("building.lantern_size"), _num("building.prop_bright"))
	if groups.has("sun"):
		game.baked.set_uniform(&"tune_shaft", _num("sun.shafts"))
	if groups.has("water"):
		game.baked.set_uniform(&"tune_water", _num("water.waves"))
		WaterLook.set_values(_num("water.caustic"), _num("water.caustic.size"), _num("water.caustic.speed"), _color("water.teal"), _num("water.clear"))
		WaterReflect.set_values(_num("water.reflect"), _num("water.ripple"), _num("water.fresnel"), _num("water.sky"), _num("water.res"), _num("water.rate"))
	if groups.has("komorebi"):
		Komorebi.set_values(_num("komorebi.strength"), _num("komorebi.size"), _num("komorebi.soft"), _num("komorebi.glow"))
	if groups.has("glow") or groups.has("haze"):
		Glow.set_values(_num("glow.strength"), _num("glow.threshold"), _num("glow.size"), _num("glow.soft"), _num("haze.strength"), _color("haze.color"), _num("haze.far"), _num("glow.back"))
	if groups.has("emit"):
		var ev := {}
		for k: String in _keys:
			if k.begins_with("emit."):
				ev[k] = _num(k)
		Emitters.set_values(ev)
	if groups.has("vignette"):
		Glow.set_vignette(_num("vignette.strength"), _num("vignette.size"), _num("vignette.soft"), _color("vignette.color"))
	CombatTurn.on = _num("combat.duel") >= 0.5 or _num("combat.duel_show") >= 0.5
	cam_distance = _num("camera.distance")
	cam_height = _num("camera.height")
	fov = _num("camera.fov")
	speed = _num("hero.speed")
	jump = _num("hero.jump")
	# Multiply the baked scales: the head group is squashed (1.025, 0.895, 1) in character.js.
	for n: Node3D in _scale_base:
		var f := _num("hero.height") if n == game.hero else _num("tail.size") if n == _tail else _num("hero.head")
		n.scale = _scale_base[n] * f * (Vector3(1.0, _num("hero.face"), 1.0) if n != game.hero and n != _tail else Vector3.ONE)
	if game.hero_parts != null:  # systems/hero_parts: face skin and back hair meshes
		if changed.has("hero.cheek"):
			(game.hero_parts as HeroParts).set_cheek(_num("hero.cheek"))
		if changed.has("hero.cheekbone"):
			(game.hero_parts as HeroParts).set_cheekbone(_num("hero.cheekbone"))
		if changed.has("hero.backhair"):
			(game.hero_parts as HeroParts).set_backhair(_num("hero.backhair"))
		if changed.has("hero.outfit"):
			(game.hero_parts as HeroParts).set_outfit(_num("hero.outfit"))
		if changed.has("hero.look"):
			(game.hero_parts as HeroParts).set_look(_num("hero.look"))
	if groups.has("ui") and OS.has_feature("web"):
		var css := "#mgUi{zoom:%s}#mgUi button{zoom:%s}#mgUi{font-size:%s%%}" % [_num("ui.scale"), _num("ui.button"), _num("ui.text") * 100.0]
		JavaScriptBridge.eval("mgTune.style.textContent=%s" % JSON.stringify(css), true)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(_num("sound.volume"), 0.0001)))
	if changed.has("sky.cloudmesh"):
		_show_clouds()
	if changed.has("look.new"):  # render/look LookLayer follows profile_changed
		var look: Node = game.get_tree().root.get_node("Look")
		look.call("set_profile", 1 if _num("look.new") >= 0.5 else 0)
	if changed.has("combat.duel_show") and _num("combat.duel_show") >= 0.5:
		_goto("duel")
	if changed.has("goto") and str(want.goto) != "":
		_goto(str(want.goto).get_slice("#", 0))


func _show_clouds() -> void:
	for n: MeshInstance3D in _cloud_nodes:
		n.visible = _num("sky.cloudmesh") >= 0.5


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


func _moved(k: String) -> bool:
	return _keys.has(k) and str(_applied.get(k, _keys[k][3])) != str(_keys[k][3])


func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## The studio's colour is the day's: it scales the hour's (or 노을 / 밤's) own colour by
## studio ÷ default per channel, so noon shows it as set and dusk / night keep its tint and depth.
func _day_of(k: String, hour_value: Vector3) -> Vector3:
	if not _moved(k):
		return hour_value
	var c := _v(_color(k))
	var base := _v(Color.from_string(str(_keys[k][3]), Color.WHITE))
	return hour_value * Vector3(minf(c.x / maxf(base.x, 0.02), 4.0), minf(c.y / maxf(base.y, 0.02), 4.0), minf(c.z / maxf(base.z, 0.02), 4.0))


func _day_num(k: String, hour_value: float) -> float:
	return hour_value * _num(k) / maxf(float(_keys[k][3]), 0.01) if _moved(k) else hour_value


## After Daylight uploads the hour: the keys the studio moved, over the hour's light.
## sun.angle / sun.height go through Daylight.turn (sun, sky sunDir, shadow, leaf slope together);
## time.warmth / time.night through Daylight.force_* (sky, fog, sun, fill, clouds, lanterns).
func _overlay() -> void:
	var rs := RenderingServer
	var d := _day
	(game.view as ThreeView).set_finish(&"moon", _num("night.dark") * clampf(d.night, 0.0, 1.0))  # finish.gdshader: moonlit land, warm lights kept
	var sun := _day_of("sun.color", d.sun_color) * d.sun_intensity * _num("sun.energy")
	rs.global_shader_parameter_set(&"three_sun_color", sun)
	var e := d.hemi_intensity * _num("ambient.energy")
	rs.global_shader_parameter_set(&"three_hemi_sky", _day_of("ambient.sky", d.hemi_sky) * e)
	rs.global_shader_parameter_set(&"three_hemi_ground", _day_of("ambient.ground", d.hemi_ground) * e)
	var f := Color(d.fog_color.x, d.fog_color.y, d.fog_color.z).linear_to_srgb()
	var fog := _day_of("fog.color", _v(f))
	if _moved("fog.color"):
		rs.global_shader_parameter_set(&"three_fog_color", fog)
	var fog_range := Vector2(_day_num("fog.near", d.fog_near), _day_num("fog.far", d.fog_far))
	rs.global_shader_parameter_set(&"three_fog_range", fog_range)
	if game.get("biomes"):  # systems/biomes: the kind at the camera tints this fog and sun
		(game.biomes as Biomes).lit(sun, fog, fog_range)
	for u: String in ["horizon", "zenith", "glow"]:
		if _moved("sky." + u):
			game.baked.set_uniform(StringName(u), _day_of("sky." + u, d.get(u) as Vector3))


## Inputs the baked programs lack, added before the first frame (a later edit
## recompiles: ~14 s hitch in WebKit). Defaults leave every picture as it was.
## [marker, uniforms, [[find, replace], ...]]; "find" ending in "…;" keeps the statement.
const PATCHES := [
	["float tall=abs(root.w)*farFade", "uniform vec3 tune_grass = vec3(1.0);\nuniform vec3 tune_grass_tint = vec3(1.0);\nuniform vec2 tune_wind = vec2(0.0, 1.0);\n", [
		["float tall=abs(root.w)*farFade;", "float tall=abs(root.w)*farFade*tune_grass.x;"],
		["-meadowTime*1.6);", "-meadowTime*1.6); gust*=tune_wind.y;"],
		["offset+=wind*h*h*", "wind=mat2(vec2(cos(tune_wind.x),sin(tune_wind.x)),vec2(-sin(tune_wind.x),cos(tune_wind.x)))*wind; offset+=wind*tune_grass.y*h*h*"],
		["bladeTone=mix(pigment*", "bladeTone=tune_grass_tint*mix(pigment*"]]],
	["float gustLeaf=", "uniform float tune_leaf = 1.0;\n", [
		["-leafTime*1.6);", "-leafTime*1.6); gustLeaf*=tune_leaf; sway*=tune_leaf;"]]],
	["float shaft=", "uniform float tune_shaft = 1.0;\n", [
		["c+=glow*shaft*", "c+=tune_shaft*glow*shaft*"]]],
	["float wave=sin(q.y*3.4", "uniform float tune_water = 1.0;\n", [
		["float wave=sin(q.y*3.4", "float wave=tune_water*sin(q.y*3.4"]]],
]


func _patch_shaders() -> void:
	var done := {}
	for m in (game.baked as BakedScene)._all:
		var sh := m.shader
		if done.has(sh):
			continue
		done[sh] = true
		var code := sh.code
		for pt: Array in PATCHES:
			if not code.contains(pt[0]) or code.contains(str(pt[1]).get_slice(" =", 0)):
				continue
			var at := code.find("\nuniform ") + 1
			if at <= 0:
				continue
			code = code.insert(at, pt[1])
			for r: Array in pt[2]:
				code = code.replace(r[0], r[1])
		if code != sh.code:
			sh.code = code


## Studio only (the game inside studio.html's frame): a reload returns to the
## spot and camera being watched, not the save's. localStorage mgDevSpot, never the save.
func _spot() -> void:
	if not OS.has_feature("web") or game.mode != "play" or not bool(JavaScriptBridge.eval("mgTune.framed", true)):
		return
	var p: Player = game.player
	if not _restored:
		_restored = true
		var d: Variant = JSON.parse_string(str(JavaScriptBridge.eval("mgTune.spot", true)))
		if d is Dictionary and Time.get_unix_time_from_system() - float(d.get("at", 0)) < 900.0:
			if int(d.ground) >= 0:
				Flight.reset(p, p.stage, int(d.ground))
			for k: String in ["x", "y", "z", "yaw", "pitch", "zoom", "heading"]:
				p.set(k, float(d[k]))
			print("tune: back to the watched spot")
		return
	if p.ground >= 0:
		_ground = p.ground
	var spot := {"at": Time.get_unix_time_from_system(), "ground": _ground, "x": p.x, "y": p.y, "z": p.z, "yaw": p.yaw, "pitch": p.pitch, "zoom": p.zoom, "heading": p.heading}
	JavaScriptBridge.eval("localStorage.setItem('mgDevSpot', %s)" % JSON.stringify(JSON.stringify(spot)), true)


func _goto(place: String) -> void:
	if place in ["duel.mujin", "duel.yokai", "duel.rikyu"] and game.get("turn"):  # 3차 대련 바로 보기: 그 판이 열리기 직전 상태로
		CombatTurn.on = true
		var dt: CombatTurn = game.turn
		var which := place.substr(5)
		var j: Dictionary = game.journey
		if j.get("duels") is Dictionary:
			(j.duels as Dictionary).erase(which)
		match which:
			"mujin":  # 군령장을 들은 뒤: 무진은 고갯마루, 문길은 그 아래 길
				var cast: Cast = game.get("cast")
				if cast == null:
					return
				cast.progress["mujin"] = 2
				dt.heard()
				var w := Anhaesan.world(113.9, -0.4)  # duels.json hero_at: inside the 5 m that opens the bout
				_goto("@%f,%f,%f,%f,0" % [w.x, Terrain.height(0, w.x, w.y) + 0.6, w.y, 0.0])
			"yokai":  # 기억 4를 들은 뒤, 숲의 다실 앞
				for key: String in ["memories", "questDone"]:
					if not j.get(key) is Dictionary:
						j[key] = {}
				(j.memories as Dictionary)["4"] = true
				_goto("@52.6,35.0,17.6,0.0,4")
			"rikyu":  # 정체를 밝힌 뒤, 평상 앞에서 칼을 뽑음
				j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "phase": "", "truce": ""}, true)
				var gs := Tour.guest_spot(j)
				_goto("@%f,32.4,%f,0.0,3" % [float(gs.x) + 0.2, float(gs.z) + 1.3])
				get_tree().create_timer(2.0).timeout.connect(func() -> void: dt.drawn())  # 센리큐 on the 평상 is placed a frame or so after the finished hall
		return
	if place == "water":  # issue 2 captures: 문길 in front of 돌샘's bamboo spout (island 5)
		var t := WaterDraw.source("stone")
		var at := t * Vector3(0, 0, 0.75)
		_goto("@%f,%f,%f,%f,5" % [at.x, at.y + 0.6, at.z, t.basis.get_euler().y + PI])
		return
	if place.begins_with("cast.") and game.get("cast"):  # cast captures: 문길 1.4 m in front of that person, facing them (#use talks)
		var q: Dictionary = (game.cast as Cast).person(place.substr(5))
		if q.is_empty():
			return
		var at: Vector3 = q.at
		var a := float((q.node as Node3D).global_rotation.y) if q.get("node") is Node3D else 0.0
		var isl := 5 if at.z < -60.0 and at.x < 0.0 else 0  # 돌샘 (the rower, the monk) or 솔재 and the 안개산 ridge
		_goto("@%f,%f,%f,%f,%d" % [at.x + sin(a) * 1.4, at.y + 0.6, at.z + cos(a) * 1.4, a, isl])  # yaw a: the camera behind him looks at the person
		return
	if place == "night" or place == "day":  # issue 8 captures: 저녁 (20.1, night) at 솔재's lantern post (the 등롱 button shows), or back to 낮
		game.call("_hour_to", 20.1 if place == "night" else 13.0)
		var nf := NightPlay.fire(0)
		var ns := nf + NightPlay.STAND + Vector3(0, 0, 0.9)
		_goto("@%f,%f,%f,%f,0" % [ns.x, ns.y + 0.6, ns.z, atan2(ns.x - (nf.x + NightPlay.POST.x), ns.z - (nf.z + NightPlay.POST.z))])
		return
	if place == "decor":  # issue 7 captures: a finished hall, two scrolls, three flowers, four fired bowls; 문길 where #use shows 꾸미기
		var j: Dictionary = game.journey
		j.merge({"build": 3, "style": "open", "finished": true, "phase": "", "memories": {"1": true, "4": true, "5": true}}, true)
		TearoomDecor.box(j).flowers = ["0", "3", "4"]
		var sh := func(part: String) -> Dictionary:
			var v: Array = PotteryMaking.AUTO_SHAPE[part]
			return {"height": v[0], "wall": v[1], "flare": v[2], "warp": v[3]}
		var pieces: Array = []
		for k: int in 4:
			pieces.append({"id": "tune%d" % k, "form": "chawan", "clay": "red", "glaze": ["ash", "clear", "none", "ash"][k], "dip": 1.2, "state": "on_shelf", "marks": [], "shape": sh.call("chawan")})
		GardenState.fill(j).ware.pieces = pieces  # the rest of ware (clay, drying) as the game keeps it
		var st := TearoomDecor._fire() + TearoomDecor.STAND
		_goto("@%f,%f,%f,%f,3" % [st.x, st.y + 0.6, st.z + 0.4, 0.0])
		return
	if place.begins_with("build.") and game.get("rebuild"):  # issue 6 captures: the 빈 다실 at stage N (0-3, 4 = finished), r = the repair buttons (phase build, timber 3)
		var k := place.substr(6)
		if k == "r":
			game.journey.merge({"build": 0, "finished": false, "phase": "build", "timber": 3}, true)
		else:
			game.journey.merge({"build": mini(3, int(k)), "finished": int(k) >= 4, "phase": "", "timber": 0}, true)
		var f: Vector3 = (game.rebuild as RebuildView).fire
		var h := f + Vector3(0.6, 0, 9.0)
		_goto("@%f,%f,%f,%f,3" % [h.x, Terrain.height(3, h.x, h.z) + 0.6, h.z, atan2(h.x - f.x, h.z - f.z)])
		return
	if place.begins_with("day.") and not game.journey.is_empty():  # issue 5 captures: garden day N (TeaSeason.CALENDAR), 문길 by the tea bush
		GardenState.fill(game.journey).garden.day = int(place.substr(4))
		var b: Vector2 = MakingStage.AT.bush  # on 약초섬 (MakingStage.ISLAND)
		var h: Vector2 = b + (MakingStage.AT.tray - b).normalized() * 2.2  # on the tray side, the camera behind him looks at the bush
		_goto("@%f,%f,%f,%f,%d" % [h.x, Terrain.height(MakingStage.ISLAND, h.x, h.y) + 0.6, h.y, atan2(h.x - b.x, h.y - b.y), MakingStage.ISLAND])
		return
	if place == "charcoal":  # issue 4 captures: 문길 at the 숯가마 with spare timber (the 숯 button shows)
		game.journey.merge({"timber": int(game.journey.get("timber", 0)) + 4, "phase": ""}, true)
		var kf := CharcoalKiln.frame()
		var ks := kf * CharcoalKiln.STAND
		_goto("@%f,%f,%f,%f,0" % [ks.x, ks.y + 0.6, ks.z, kf.basis.get_euler().y])
		return
	if place == "vista" or place.begins_with("vista."):  # issue 3 captures: 문길 on 솔재's 찻자리 (vista.herb / vista.stone: the other rims), a leaf and water in hand (the use button shows)
		game.journey.merge({"leaves": 6, "water": 6, "phase": ""}, true)
		var f := VistaTea.frame(place.get_slice(".", 1) if place.contains(".") else "soljae")
		var at := f * Vector3(0, 0, -0.9)
		_goto("@%f,%f,%f,%f,%d" % [at.x, at.y + 0.6, at.z, f.basis.get_euler().y, VistaTea.island_of(place.get_slice(".", 1) if place.contains(".") else "soljae")])
		return
	if place == "duel" and game.get("turn"):  # 대결 바로 보기: 이슬터's errand done, 문길 before 오리베, the duel opens
		CombatTurn.on = true
		var dt: CombatTurn = game.turn
		var o: Dictionary = dt.duels.get("oribe", {})
		if o.is_empty():
			return
		var j: Dictionary = game.journey
		for key: String in ["questStarted", "questDone"]:
			if not j.get(key) is Dictionary:
				j[key] = {}
			(j[key] as Dictionary)["1"] = true
		if j.get("duels") is Dictionary:
			(j.duels as Dictionary).erase("oribe")
		var x := float(o.hero_at[0]) + 1.2
		var z := float(o.hero_at[1]) + 0.6
		_goto("@%f,%f,%f,%f,1" % [x, Terrain.height(1, x, z) + 0.6, z, 0.0])
		dt.open("oribe")
		return
	if place in ["guest", "guest.menu"] and game.get("guests"):  # dev: a finished hall with 연이 waiting (issue 1 captures)
		var j: Dictionary = game.journey
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3,
			"leaves": 12, "water": 12, "cups": 4, "phase": "", "hp": 6.0}, true)
		j.guests = {"day": TearoomGuests.day(j), "queue": [{"id": "yeoni", "mood": "tired"}], "log": []}
		var gs: TearoomGuests = game.guests
		gs._leave()
		gs._gap = 0.0
		var seat: Vector3 = gs._seat.position
		var at := seat + (gs.fire - seat).normalized() * 1.5  # in reach of the guest (TearoomGuests.REACH 2.4 m): the serve button shows
		_goto("@%f,%f,%f,%f,3" % [at.x, gs.fire.y + 0.6, at.z, atan2(at.x - seat.x, at.z - seat.z)])
		if place == "guest.menu":
			get_tree().create_timer(2.0).timeout.connect(func() -> void: gs.open(false, j))
		return
	if place.begins_with("@"):  # a point: x,y,z[,yaw[,island]] (island 0 = 솔재 and the 안개산 ridge)
		var v := place.substr(1).split_floats(",")
		var q: Player = game.player
		Flight.reset(q, q.stage, int(v[4]) if v.size() > 4 else 0)
		q.x = v[0]; q.y = v[1]; q.z = v[2]
		if v.size() > 3:
			q.yaw = v[3]  # the camera sits behind the hero along yaw
			q.heading = v[3] + PI  # facing away from the camera
		var inn: Variant = game.get("anhaesan")
		if inn != null:
			inn.set("_level", -1e9)  # forget the storey he left (a jump from the 3rd floor to the 2nd)
			inn.set("_last_y", q.y)
			inn.stand(q)  # a 다원 storey at this height becomes his floor now, before the next step drops him to the ground
		return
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
