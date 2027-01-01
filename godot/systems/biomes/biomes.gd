# (new, no original function) terrain kinds: biome_map.png + biomes.json over the baked islands.
class_name Biomes
extends Node3D
## One map says which kind each square metre is (biome_map.png, colours from biomes.json);
## one file holds each kind's look (biomes.json, tune keys biome.<kind>.<value>).
## The kinds are blended into four small maps with soft edges (biome.blend m), read by:
##  - the island ground programs (ground colour),
##  - the GrassField program (grass amount, length, wheat ears / flowers, sway, wind waves, colour),
##  - props and the Blender trees (snow on what faces the sky),
##  - Fall: snowflakes and petals around the camera, where the kind has them,
##  - the mood at the camera: fog colour and distance, sunlight colour.
## biome.on 1 (default, owner 2027-01-02) shows the kinds; 0 is the old picture; every change is uniforms or a small texture upload.

const DIR := "res://systems/biomes/"
const CONF := DIR + "biomes.json"
const STEP := 2          # blended maps: one texel per STEP map cells
const INCLUDE := "#include \"res://systems/biomes/biomes.gdshaderinc\"\n"
const SNOW_FLAKES := 4000
const PETALS := 900
# Per kind: [value, description, min, max]; defaults come from biomes.json. Colours have min = max = 0.
const PARAMS := [
	["ground", "땅 색", 0, 0], ["mix", "땅 색 섞기 (0 = 원래 땅)", 0, 1],
	["grass", "풀 양 (1 = 지금, 아래는 성기게, 위는 다발을 넓게)", 0, 2], ["length", "풀 길이 (배수)", 0, 4],
	["heads", "이삭·꽃 양 (0 = 없음)", 0, 1], ["head", "이삭·꽃 색", 0, 0], ["round", "이삭 모양 (0 = 밀 이삭, 1 = 꽃)", 0, 1],
	["sway", "풀 흔들림 (배수)", 0, 4], ["wave", "바람 결 물결 (0 = 없음)", 0, 2],
	["snow", "눈 (땅 위·지붕·나무 위 눈, 내리는 눈)", 0, 1], ["petals", "날리는 꽃잎 양", 0, 1],
	["fog", "안개 색", 0, 0], ["fog_mix", "안개 색 섞기", 0, 1], ["fog_near", "안개 거리 (배수, 작을수록 가까이)", 0.1, 2],
	["light", "햇빛 색 곱하기", 0, 0],
]
const GENERAL := {
	"biome.on": ["지형 종류 켜기 (0 = 지금 모습, 1 = 숲·밀밭·눈·꽃밭 구역)", 0.0, 1.0, 1.0],
	"biome.blend": ["구역 경계 섞이는 폭 (m)", 1.0, 24.0, 7.0],
	"biome.mapview": ["지형 지도 보기 (위에서 본 그림, 1 = 보임)", 0.0, 1.0, 0.0],
	"biome.fall": ["눈 내리는 양 (배수)", 0.0, 3.0, 1.0],
	"biome.fall_speed": ["눈 떨어지는 속도 (m/s)", 0.1, 4.0, 0.9],
	"biome.flake": ["눈송이 크기 (m)", 0.01, 0.4, 0.1],
}

static var _globals := false

var game: Node
var conf: Dictionary
var kinds: Array[String] = []
var on := false
var _vals := {}
var _map: Image
var _mw := 0
var _mh := 0
var _gw := 0
var _gh := 0
var _w: Array[PackedFloat32Array] = []  # per kind, blended weight on the STEP grid
var _blend := -1.0
var _planted: Node3D  # the kinds' extra trees (TreeGrove.add_trees)
var _trunks: Array = []  # their trunk boxes in the player's solids while shown
var _made := ""  # the values the maps were last made from
var _imgs: Array[Image] = []
var _texs: Array[ImageTexture] = []
var _snow: MultiMeshInstance3D
var _petals: MultiMeshInstance3D
var _view: TextureRect
var _dot: ColorRect
var _base := {}                  # the hour's fog and sun after Daylight (and Tune) uploaded them
var _mood := Vector4(-1, 0, 0, 0)


## All the tune keys: general ones, then biome.<kind>.<value> for every kind but "none".
static func keys() -> Dictionary:
	var out := GENERAL.duplicate(true)
	var c: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONF))
	if not c is Dictionary:
		return out
	out["biome.blend"][3] = float(c.get("blend", 7.0))
	for k: String in c.kinds:
		var d: Dictionary = c.kinds[k]
		if k == "none":
			continue
		for p: Array in PARAMS:
			if d.has(p[0]):
				var def: Variant = d[p[0]] if int(p[2]) != 0 or int(p[3]) != 0 else str(d[p[0]])
				out["biome.%s.%s" % [k, p[0]]] = ["%s: %s" % [d.get("name", k), p[1]], p[2], p[3], def]
	return out


## Call after GrassField.attach and TreeGrove.attach, before Tune (Toon and Komorebi patch after it).
static func attach(g: Node) -> Biomes:
	var c: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONF))
	var tex := load(str((c as Dictionary).get("map", DIR + "biome_map.png"))) as Texture2D if c is Dictionary else null
	if tex == null:
		push_warning("Biomes: no biomes.json or biome_map.png; the terrain stays as it is")
		return null
	var b := Biomes.new()
	b.name = "Biomes"
	b.game = g
	b.conf = c
	for k: String in b.conf.kinds:
		b.kinds.append(k)
	b._map = tex.get_image()
	if b._map.is_compressed():
		b._map.decompress()
	b._map.convert(Image.FORMAT_RGB8)
	b._mw = b._map.get_width()
	b._mh = b._map.get_height()
	b._gw = ceili(float(b._mw) / STEP)
	b._gh = ceili(float(b._mh) / STEP)
	b._globals_add()
	b._patch(g.baked as BakedScene)
	b._fall()
	for k: String in keys():
		b._vals[k] = keys()[k][3]
	if g.get("grass"):  # wheat ears and flowers on the tufts (folded away where a kind has none)
		for n: MultiMeshInstance3D in [g.grass.near, g.grass.mid]:
			n.multimesh.mesh = tuft_with_heads(n.multimesh.mesh as ArrayMesh)
	(g.baked as BakedScene).add_child(b)
	b.configure(b._vals)
	return b


func _globals_add() -> void:
	var cell := float(conf.get("cell", 1.0))
	var o: Array = conf.get("origin", [0.0, 0.0])
	for i in 4:
		var img := Image.create(_gw, _gh, false, Image.FORMAT_RGBA8)
		_imgs.append(img)
		_texs.append(ImageTexture.create_from_image(img))
	var values := {
		&"biome_on": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
		&"biome_hero": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0, -1000, 0)],
		&"biome_area": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(float(o[0]), float(o[1]), _gw * STEP * cell, _gh * STEP * cell)],
		&"biome_ground": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, _texs[0]],
		&"biome_cover": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, _texs[1]],
		&"biome_head": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, _texs[2]],
		&"biome_move": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, _texs[3]],
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals = true


# ------------------------------------------------------------------ live values

## Tune: every biome.* value (missing ones keep their default).
func configure(v: Dictionary) -> void:
	for k: String in v:
		_vals[k] = v[k]
	on = _num("biome.on") >= 0.5
	RenderingServer.global_shader_parameter_set(&"biome_on", 1.0 if on else 0.0)
	if on:  # the map work waits until the kinds are first switched on
		var b := _num("biome.blend")
		if not is_equal_approx(b, _blend):
			_blend = b
			_weights()
			_made = ""
		if _planted == null:
			_plant()
		var now := str(_vals)
		if now != _made:
			_made = now
			_bake_maps()
	_snow.visible = on
	_petals.visible = on
	_show_trees(on)
	for m: MultiMeshInstance3D in [_snow, _petals]:
		var mat := m.material_override as ShaderMaterial
		mat.set_shader_parameter(&"amount", _num("biome.fall") if m == _snow else 1.0)
	(_snow.material_override as ShaderMaterial).set_shader_parameter(&"speed", _num("biome.fall_speed"))
	(_snow.material_override as ShaderMaterial).set_shader_parameter(&"size", _num("biome.flake"))
	_show_view(on and _num("biome.mapview") >= 0.5)
	_mood = Vector4(-1, 0, 0, 0)
	if not on and not _base.is_empty():
		_restore()


func _num(k: String) -> float:
	var v: Variant = _vals.get(k, 0.0)
	return float(v) if v is float or v is int else 0.0


func _col(k: String) -> Color:
	var v: Variant = _vals.get(k, "ffffff")
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color.from_string(str(v), Color.WHITE)


## The kind's value, or what "none" (the current picture) means for it.
func _p(kind: String, p: String) -> float:
	if kind == "none":
		return {"grass": 1.0, "length": 1.0, "sway": 1.0, "fog_near": 1.0}.get(p, 0.0)
	return _num("biome.%s.%s" % [kind, p])


func _pc(kind: String, p: String) -> Color:
	return Color.WHITE if kind == "none" else _col("biome.%s.%s" % [kind, p])


# ------------------------------------------------------------------ maps

## Which kind each map cell is, then a soft weight per kind on the STEP grid (two box blurs).
func _weights() -> void:
	var pal: Array[Color] = []
	for k in kinds:
		pal.append(Color.from_string(str(conf.kinds[k].get("map", "808080")), Color.GRAY))
	var n := _gw * _gh
	_w.clear()
	for k in kinds:
		var f := PackedFloat32Array()
		f.resize(n)
		_w.append(f)
	var share := 1.0 / float(STEP * STEP)
	for y in _mh:
		for x in _mw:
			var c := _map.get_pixel(x, y)
			var best := 0
			var bd := 9.0
			for i in pal.size():  # nearest palette colour: a hand-painted map may be a little off
				var d := absf(c.r - pal[i].r) + absf(c.g - pal[i].g) + absf(c.b - pal[i].b)
				if d < bd:
					bd = d
					best = i
			_w[best][(y / STEP) * _gw + x / STEP] += share
	var r := maxi(1, roundi(_blend * 0.5 / (STEP * float(conf.get("cell", 1.0)))))
	for i in kinds.size():
		for pass_ in 2:
			_w[i] = _blur(_blur(_w[i], r, true), r, false)


func _blur(src: PackedFloat32Array, r: int, along_x: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(src.size())
	var lines := _gh if along_x else _gw
	var count := _gw if along_x else _gh
	var inv := 1.0 / float(2 * r + 1)
	for l in lines:
		var at := func(i: int) -> int: return l * _gw + clampi(i, 0, count - 1) if along_x else clampi(i, 0, count - 1) * _gw + l
		var s := 0.0
		for i in range(-r, r + 1):
			s += src[at.call(i)]
		for i in count:
			out[at.call(i)] = s * inv
			s += src[at.call(i + r + 1)] - src[at.call(i - r)]
	return out


## The four maps the programs read: every kind's values, weighted.
func _bake_maps() -> void:
	var k := kinds.size()
	var tab := []  # per kind: [ground rgb, mix, grass, length, heads, snow, head rgb, round, sway, wave, petals]
	for kind in kinds:
		var g := _pc(kind, "ground")
		var h := _pc(kind, "head")
		tab.append([g, _p(kind, "mix"), _p(kind, "grass"), _p(kind, "length"), _p(kind, "heads"), _p(kind, "snow"), h, _p(kind, "round"), _p(kind, "sway"), _p(kind, "wave"), _p(kind, "petals")])
	var bytes: Array[PackedByteArray] = []
	for i in 4:
		var pb := PackedByteArray()
		pb.resize(_gw * _gh * 4)
		bytes.append(pb)
	for p in _gw * _gh:
		var gr := 0.0
		var gg := 0.0
		var gb := 0.0
		var ga := 0.0
		var hr := 0.0
		var hg := 0.0
		var hb := 0.0
		var hw := 0.0
		var v := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])  # grass, length, heads, snow, round, sway, wave, petals
		var tot := 0.0
		for i in k:
			var w: float = _w[i][p]
			if w <= 0.0:
				continue
			tot += w
			var t: Array = tab[i]
			var c: Color = t[0]
			var m: float = w * float(t[1])
			gr += c.r * m
			gg += c.g * m
			gb += c.b * m
			ga += m
			var hc: Color = t[6]
			var hm: float = w * (float(t[4]) + 0.001)
			hr += hc.r * hm
			hg += hc.g * hm
			hb += hc.b * hm
			hw += hm
			v[0] += w * float(t[2])
			v[1] += w * float(t[3])
			v[2] += w * float(t[4])
			v[3] += w * float(t[5])
			v[4] += hm * float(t[7])
			v[5] += w * float(t[8])
			v[6] += w * float(t[9])
			v[7] += w * float(t[10])
		if tot <= 0.0:
			tot = 1.0
			v[0] = 1.0
			v[1] = 1.0
			v[5] = 1.0
		var inv := 1.0 / tot
		var gi := 1.0 / maxf(ga, 1e-5)
		var hi := 1.0 / maxf(hw, 1e-5)
		var o := p * 4
		_put(bytes[0], o, [gr * gi, gg * gi, gb * gi, ga * inv])
		_put(bytes[1], o, [v[0] * inv * 0.5, v[1] * inv * 0.25, v[2] * inv, v[3] * inv])
		_put(bytes[2], o, [hr * hi, hg * hi, hb * hi, v[4] * hi])
		_put(bytes[3], o, [v[5] * inv * 0.25, v[6] * inv * 0.5, v[7] * inv, 0.0])
	for i in 4:
		_imgs[i].set_data(_gw, _gh, false, Image.FORMAT_RGBA8, bytes[i])
		_texs[i].update(_imgs[i])
	if _view:
		_view.texture = _preview()


static func _put(pb: PackedByteArray, o: int, c: Array) -> void:
	for i in 4:
		pb[o + i] = clampi(roundi(float(c[i]) * 255.0), 0, 255)


## The kind (and its blended weight) under a world point, from the soft maps.
func weight_at(kind: String, x: float, z: float) -> float:
	var i := kinds.find(kind)
	if i < 0 or _w.is_empty():
		return 0.0
	var o: Array = conf.get("origin", [0.0, 0.0])
	var cell := float(conf.get("cell", 1.0)) * STEP
	var gx := clampi(int((x - float(o[0])) / cell), 0, _gw - 1)
	var gz := clampi(int((z - float(o[1])) / cell), 0, _gh - 1)
	return _w[i][gz * _gw + gx]


# ------------------------------------------------------------------ trees

# [height m, crown radius m] by kind and age (from the baked groves)
const TREE_SIZE := {
	"pine": {"old": [11.0, 3.9], "adult": [6.0, 2.1], "young": [3.6, 1.25]},
	"zelkova": {"old": [10.5, 4.0], "adult": [6.3, 2.4], "young": [4.5, 1.7]},
	"fir": {"old": [12.0, 2.6], "adult": [6.5, 1.4], "young": [4.6, 1.0]},
	"cherry": {"old": [5.5, 2.0], "adult": [4.5, 1.7], "young": [2.6, 0.85]},
	"maple": {"old": [11.0, 4.0], "adult": [6.5, 2.4], "young": [5.0, 1.9]},
}
const TREE_GAP := 4.5     # m between a new tree and any other tree
const PLACE_GAP := 6.0    # m from tour places (fire, spring, den, resident, witness) and homes


## More trees where a kind asks for them (biomes.json trees, tree_density per 100 m2), on open
## grass only (the grass map leaves out houses, decks, paths, rocks and water), away from the
## old trees, the harvest pines and the tour places. Built once, at the first switch-on.
func _plant() -> void:
	_planted = Node3D.new()
	var grove: Variant = game.get("trees")
	if grove == null:
		return
	var gmap := (load("res://systems/grass/ground.png") as Texture2D).get_image()
	var hmap := (load("res://systems/grass/height.png") as Texture2D).get_image()
	var ginfo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://systems/grass/ground.json"))
	var go := Vector2(float(ginfo.origin[0]), float(ginfo.origin[1]))
	var gc := float(ginfo.cell)
	var gh: Array = ginfo.height
	var grass_at := func(x: float, z: float) -> float:
		var px := int((x - go.x) / gc)
		var pz := int((z - go.y) / gc)
		if px < 0 or pz < 0 or px >= gmap.get_width() or pz >= gmap.get_height():
			return 0.0
		return gmap.get_pixel(px, pz).a
	var taken: Array[Vector3] = []  # x, z, keep-away radius
	var kinds_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://systems/trees/kinds.json"))
	for g: Dictionary in kinds_json.groves:
		for t: Dictionary in g.trees:
			taken.append(Vector3(float(t.x), float(t.z), float(t.r) + TREE_GAP * 0.5))
	for p: Dictionary in (game.baked.manifest.get("obstacles", {}) as Dictionary).get("pines", []):
		taken.append(Vector3(float(p.get("x", 0.0)), float(p.get("z", 0.0)), TREE_GAP))
	var boxes: Array = game.baked.manifest.get("solids", [])  # houses, walls, rocks, posts: 0.9 m clear of each box
	var in_box := func(x: float, z: float) -> bool:
		for b: Dictionary in boxes:
			var dx := x - float(b.x)
			var dz := z - float(b.z)
			if absf(dx) > 30.0 or absf(dz) > 30.0:
				continue
			if absf(dx * float(b.c) - dz * float(b.s)) < float(b.w) + 0.9 and absf(dx * float(b.s) + dz * float(b.c)) < float(b.d) + 0.9:
				return true
		return false
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Tour.WORLD_PATH))
	for pl: Dictionary in world.places:
		for k: String in pl:
			if pl[k] is Dictionary:
				taken.append(Vector3(float(pl[k].x), float(pl[k].z), PLACE_GAP))
	for hk: String in world.get("homes", {}):
		var h: Dictionary = world.homes[hk]
		taken.append(Vector3(float(h.x), float(h.z), PLACE_GAP + 2.0))
	var list := []
	var o: Array = conf.get("origin", [0.0, 0.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	var step := 3.0
	for zi in int(_mh * float(conf.get("cell", 1.0)) / step):
		for xi in int(_mw * float(conf.get("cell", 1.0)) / step):
			var x := float(o[0]) + (xi + rng.randf()) * step
			var z := float(o[1]) + (zi + rng.randf()) * step
			var roll := rng.randf()
			var pick := rng.randf()
			var age_roll := rng.randf()
			var size_roll := rng.randf_range(0.85, 1.15)
			for kind in kinds:
				var d: Dictionary = conf.kinds[kind]
				var names := str(d.get("trees", "")).split(",", false)
				var dens := float(d.get("tree_density", 0.0))
				if names.is_empty() or dens <= 0.0 or weight_at(kind, x, z) < 0.7:
					continue
				if roll > dens * step * step / 100.0:
					break
				if grass_at.call(x, z) < 0.5 or grass_at.call(x + 1.0, z) < 0.2 or grass_at.call(x - 1.0, z) < 0.2 or grass_at.call(x, z + 1.0) < 0.2 or grass_at.call(x, z - 1.0) < 0.2:
					break
				if taken.any(func(t: Vector3) -> bool: return Vector2(t.x - x, t.y - z).length() < t.z) or in_box.call(x, z):
					break
				var name := names[int(pick * names.size()) % names.size()]
				var age := "old" if age_roll < 0.12 else "young" if age_roll < 0.42 else "adult"
				var sz: Array = (TREE_SIZE.get(name, TREE_SIZE.zelkova) as Dictionary)[age]
				var hp := hmap.get_pixel(int((x - go.x) / gc), int((z - go.y) / gc))
				var y := float(gh[0]) + float(gh[1]) * (roundf(hp.r * 255.0) * 256.0 + roundf(hp.g * 255.0)) / 65535.0
				list.append({"kind": name, "age": age, "x": x, "y": y - 0.15, "z": z, "h": float(sz[0]) * size_roll, "r": float(sz[1]) * size_roll, "maple": int(pick * 3.0), "start": 0, "end": 0})
				taken.append(Vector3(x, z, TREE_GAP))
				_trunks.append({"x": x, "z": z, "c": 1.0, "s": 0.0, "w": 0.32 if age != "young" else 0.2, "d": 0.32 if age != "young" else 0.2, "bottom": y - 0.5, "top": y + 3.0})
				break
	_planted = (grove as TreeGrove).add_trees(list)
	print("Biomes planted ", list.size(), " trees")


func _show_trees(show: bool) -> void:
	if _planted == null or not is_instance_valid(_planted):
		return
	_planted.visible = show
	var solids: Array = game.player.solids  # shared with Obstacles and CombatSpace
	for b: Dictionary in _trunks:
		var i := solids.find(b)
		if show and i < 0:
			solids.append(b)
		elif not show and i >= 0:
			solids.remove_at(i)


# ------------------------------------------------------------------ programs

## Ground colour in the island ground programs; snow on tops in props and the Blender trees;
## kind-driven grass in the GrassField program. A program that lacks an anchor stays as it is.
func _patch(baked: BakedScene) -> void:
	var done := {}
	for m: ShaderMaterial in baked._all:
		var sh := m.shader
		if done.has(sh) or sh.code.contains("biome_on"):
			continue
		done[sh] = true
		var code := sh.code
		var ground := code.contains("uniform sampler2D contactTile") and (code.contains("finishInfo=vec2(1.,0.);") or code.contains("finishInfo=vec2(2.,0.);") or code.contains("finishInfo=vec2(3.,0.);"))
		var tops := not ground and (code.contains("varying vec2 finishInfo") or code.contains("uniform sampler2D tree_atlas") or code.contains("varying vec2 cloudProjection"))  # props, trees, crowns and bushes
		if code.contains("float grass_place("):
			code = _grass(code)
		elif ground and code.count(" diffuseColor *= vColor;") == 1:
			code = code.replace(" diffuseColor *= vColor;", " diffuseColor *= vColor;\n diffuseColor.rgb = biome_ground_color(diffuseColor.rgb, t3_world.xz);")
		elif tops and code.count("vec3 nonPerturbedNormal = normal;") == 1:
			code = code.replace("vec3 nonPerturbedNormal = normal;", "vec3 nonPerturbedNormal = normal;\n diffuseColor.rgb = biome_snow_top(diffuseColor.rgb, t3_world.xz, (INV_VIEW_MATRIX * vec4(normal, 0.0)).y);")
		if code == sh.code:
			continue
		var at := code.find("\nuniform ") + 1
		sh.code = code.insert(at, INCLUDE)


## [find, replace] on the GrassField program (systems/grass); every find must be there once.
const GRASS := [
	# the kind under the tuft: thin it out, make it longer or shorter, its ground colour
	["grassGround = grassG; grassAO = grassO;", "grassGround = grassG; grassAO = grassO;\n      vec4 biomeC = vec4(.5, .25, 0., 0.); vec4 biomeH = vec4(0.); vec4 biomeM = vec4(.25, 0., 0., 0.); vec4 biomeHash = grass_hash(root.xz * 3.1 + 17.);\n      if (biome_on > .5) { biomeC = biome_at(biome_cover, root.xz); biomeH = biome_at(biome_head, root.xz); biomeM = biome_at(biome_move, root.xz); vec4 bg = biome_at(biome_ground, root.xz);\n        grassGround = mix(grassGround, biome_lin(bg.rgb) * (.93 + .14 * biomeHash.y), bg.a);\n        root.w *= biomeC.g * 4. * step(biomeHash.x, biomeC.r * 2.) * biome_clear(root.xz, CAMERA_POSITION_WORLD.xz, biomeC.g * 4.); }\n      float biomeSpread = sqrt(max(1., biomeC.r * 2.)); float biomeWave = biomeM.g * 2.;"],
	# wind: the kind's sway, and long rolling waves over wheat
	["-meadowTime*1.6); gust*=tune_wind.y;", "-meadowTime*1.6); gust*=tune_wind.y; float biomeRoll=sin(dot(field,vec2(cos(tune_wind.x+.43),sin(tune_wind.x+.43)))*.16-meadowTime*1.25); gust=mix(gust,.45*gust+1.15*biomeRoll,min(1.,biomeWave));"],
	["offset+=wind*tune_grass.y*h*h*", "offset+=wind*biomeM.r*4.*(1.+.35*biomeWave*max(0.,biomeRoll))*tune_grass.y*h*h*"],
	# wheat ears (ear 1) and flowers (ear 2) at the blade tips where the kind has them; elsewhere they fold into the tip
	["if (ear>.5 && root.w<0.) { local=vec2(.19,.09); h=1.; }", "local*=biomeSpread;\n      float biomeShow=0.;\n      if (ear>.5) { float want=biomeC.b*(ear<1.5 ? 1.-biomeH.a : biomeH.a); biomeShow=step(biomeHash.z,want); local=(UV+(position.xz-UV)*biomeShow*(ear<1.5 ? 1. : mix(.6,1.25,biomeHash.w)))*grass_width*biomeSpread; if (biomeShow<.5) h=min(h,1.); }"],
	["float rim=max(0.,dot(normalize(root.xyz-cameraPosition),meadowSun));", "if (ear>.5) { vec3 biomeTone=biome_lin(biomeH.rgb); if (ear>1.5) { int fk=int(biomeHash.w*5.); biomeTone=fk==0?biomeTone:fk==1?vec3(.95,.78,.30):fk==2?vec3(.62,.52,.86):fk==3?vec3(.93,.60,.66):vec3(.58,.74,.95);  } bladeTone=biomeTone*(.9+.2*biomeHash.y)*mix(.75,1.,clamp(h-.8,0.,.3)/.3); }\n      float rim=max(0.,dot(normalize(root.xyz-cameraPosition),meadowSun));"],
	["bladeMoon=meadowNight*(.35+.65*h); bladeLight*=grass_tip;", "bladeMoon=meadowNight*(.35+.65*h); bladeLight*=grass_tip; bladeLight+=biomeWave*.28*h*max(0.,biomeRoll)*(1.-meadowNight);"],
]


static func _grass(code: String) -> String:
	for e: Array in GRASS:
		if code.count(e[0]) != 1:
			push_warning("Biomes: grass program changed (%s), grass keeps its look" % e[0])
			return code
	for e: Array in GRASS:
		code = code.replace(e[0], e[1])
	return code


## GrassField's tuft plus heads: a wheat ear (two crossed strips, ear 1) on three blades and a
## flat six-petal flower (ear 2) on four; both fold away where the kind has none.
static func tuft_with_heads(base: ArrayMesh) -> ArrayMesh:
	var arr := base.surface_get_arrays(0)
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var cus: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var tips: Array[int] = []
	for i in pos.size():  # blade tips: the single top vertex of each blade
		if i % 9 == 8:
			tips.append(i)
	var add := func(p: Vector3, c: Vector2, ear: float) -> int:
		pos.append(p)
		uv.append(c)
		cus.append_array([ear, 0.0, 0.0, 0.0])
		return pos.size() - 1
	for b in tips.size():
		var tip := pos[tips[b]]
		var c := Vector2(tip.x, tip.z)
		var top := tip.y
		if b % 7 < 3:  # wheat ear: 14 cm spike above the tip
			for a: float in [0.0, PI * 0.5]:
				var s := Vector2(cos(a), sin(a)) * 0.018
				var v0: int = add.call(Vector3(c.x - s.x, top - 0.02, c.y - s.y), c, 1.0)
				var v1: int = add.call(Vector3(c.x + s.x, top - 0.02, c.y + s.y), c, 1.0)
				var v2: int = add.call(Vector3(c.x - s.x * 0.6, top + 0.16, c.y - s.y * 0.6), c, 1.0)
				var v3: int = add.call(Vector3(c.x + s.x * 0.6, top + 0.16, c.y + s.y * 0.6), c, 1.0)
				var v4: int = add.call(Vector3(c.x, top + 0.2, c.y), c, 1.0)
				idx.append_array([v0, v1, v2, v1, v3, v2, v2, v3, v4])
		else:  # flower: a flat disc of six petals, a little above the tip
			var mid: int = add.call(Vector3(c.x, top + 0.1, c.y), c, 2.0)
			var ring: Array[int] = []
			for k in 12:
				var a := TAU * float(k) / 12.0
				var rr := 0.16 if k % 2 == 0 else 0.07
				ring.append(add.call(Vector3(c.x + cos(a) * rr, top + 0.11 + (0.03 if k % 2 == 0 else 0.0), c.y + sin(a) * rr), c, 2.0))
			for k in 12:
				idx.append_array([mid, ring[k], ring[(k + 1) % 12]])
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_CUSTOM0] = cus
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


# ------------------------------------------------------------------ snow and petals

func _fall() -> void:
	var sh := load(DIR + "fall.gdshader") as Shader
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var make := func(count: int, source: int, c1: Color, c2: Color, speed: float, size: float, drift: float) -> MultiMeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = count
		var buf := PackedFloat32Array()  # identity per instance; the shader does the placing
		buf.resize(count * 12)
		for i in count:
			buf[i * 12] = 1.0
			buf[i * 12 + 5] = 1.0
			buf[i * 12 + 10] = 1.0
		mm.buffer = buf
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter(&"source", source)
		mat.set_shader_parameter(&"color", Vector3(c1.r, c1.g, c1.b))
		mat.set_shader_parameter(&"color2", Vector3(c2.r, c2.g, c2.b))
		mat.set_shader_parameter(&"speed", speed)
		mat.set_shader_parameter(&"size", size)
		mat.set_shader_parameter(&"drift", drift)
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 1
		n.extra_cull_margin = 16384.0  # the shader places every flake around the camera
		n.visible = false
		add_child(n)
		return n
	_snow = make.call(SNOW_FLAKES, 0, Color("f4f8ff"), Color("dfe8f4"), 0.9, 0.045, 0.5)
	_petals = make.call(PETALS, 1, Color("f6ece4"), Color("e9c9cf"), 0.35, 0.05, 1.6)
	(_petals.material_override as ShaderMaterial).set_shader_parameter(&"box", Vector3(34.0, 12.0, 34.0))


# ------------------------------------------------------------------ mood at the camera

func _process(_dt: float) -> void:
	if _view and _view.visible:
		_place_dot()
	if on and game.get("player"):
		var pl: Player = game.player
		RenderingServer.global_shader_parameter_set(&"biome_hero", Vector3(pl.x, pl.y, pl.z))
	if not on or _base.is_empty():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var fog := Vector3.ZERO
	var fm := 0.0
	var near := 0.0
	var light := Vector3.ZERO
	var tot := 0.0
	for i in kinds.size():
		var w := weight_at(kinds[i], at.x, at.z)
		if w <= 0.001:
			continue
		var c := _pc(kinds[i], "fog")
		var m := w * _p(kinds[i], "fog_mix")
		fog += Vector3(c.r, c.g, c.b) * m
		fm += m
		near += w * _p(kinds[i], "fog_near")
		var l := _pc(kinds[i], "light")
		light += Vector3(l.r, l.g, l.b) * w
		tot += w
	if tot < 0.001:
		fog = Vector3.ZERO
		near = 1.0
		light = Vector3.ONE
		tot = 1.0
	var key := Vector4(fm, near / tot, light.x / tot, light.y / tot + fog.x)
	if key.is_equal_approx(_mood):
		return
	_mood = key
	var base_fog: Vector3 = _base.fog
	var f := base_fog.lerp(fog / maxf(fm, 1e-5), clampf(fm, 0.0, 1.0)) if fm > 0.0 else base_fog
	var rs := RenderingServer
	rs.global_shader_parameter_set(&"three_fog_color", f)
	var r: Vector2 = _base.range
	rs.global_shader_parameter_set(&"three_fog_range", Vector2(r.x * near / tot, r.x * near / tot + (r.y - r.x) * lerpf(1.0, near / tot, 0.6)))
	rs.global_shader_parameter_set(&"three_sun_color", (_base.sun as Vector3) * light / tot)


## The hour's (and the studio's) fog and sun, from Tune's overlay after each Daylight upload.
func lit(sun: Vector3, fog: Vector3, fog_range: Vector2) -> void:
	_base = {"fog": fog, "range": fog_range, "sun": sun}
	_mood = Vector4(-1, 0, 0, 0)


func _restore() -> void:
	var rs := RenderingServer
	rs.global_shader_parameter_set(&"three_fog_color", _base.fog)
	rs.global_shader_parameter_set(&"three_fog_range", _base.range)
	rs.global_shader_parameter_set(&"three_sun_color", _base.sun)


# ------------------------------------------------------------------ map view (studio check)

## biome.mapview: the map from above, top-left, with 문길's spot (no text: numbers-only debug rule).
func _show_view(show: bool) -> void:
	if show and _view == null:
		var layer := CanvasLayer.new()
		layer.layer = 50
		add_child(layer)
		_view = TextureRect.new()
		_view.texture = _preview()
		_view.position = Vector2(8, 60)
		_view.size = Vector2(_gw, _gh) * 1.5
		_view.stretch_mode = TextureRect.STRETCH_SCALE
		_view.modulate = Color(1, 1, 1, 0.92)
		_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_view)
		_dot = ColorRect.new()
		_dot.color = Color(0.85, 0.15, 0.1)
		_dot.size = Vector2(6, 6)
		_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_view.add_child(_dot)
	if _view:
		_view.visible = show


## What the programs see: the blended ground colour where a kind is, its map colour as a hint.
func _preview() -> ImageTexture:
	var img := Image.create(_gw, _gh, false, Image.FORMAT_RGBA8)
	var pal: Array[Color] = []
	for k in kinds:
		pal.append(Color.from_string(str(conf.kinds[k].get("map", "808080")), Color.GRAY))
	var ground := (load("res://systems/grass/ground.png") as Texture2D).get_image()  # land: the islands' outline
	var o: Array = conf.get("origin", [0.0, 0.0])
	var ginfo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://systems/grass/ground.json"))
	var cell := float(conf.get("cell", 1.0)) * STEP
	for y in _gh:
		for x in _gw:
			var c := Color(0, 0, 0, 0)
			for i in kinds.size():
				c += pal[i] * _w[i][y * _gw + x]
			var gx := int((float(o[0]) + (x + 0.5) * cell - float(ginfo.origin[0])) / float(ginfo.cell))
			var gz := int((float(o[1]) + (y + 0.5) * cell - float(ginfo.origin[1])) / float(ginfo.cell))
			var g := ground.get_pixel(clampi(gx, 0, ground.get_width() - 1), clampi(gz, 0, ground.get_height() - 1))
			if g.r + g.g + g.b < 0.05:
				c = c.darkened(0.78)
			c.a = 1.0
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _place_dot() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var o: Array = conf.get("origin", [0.0, 0.0])
	var cell := float(conf.get("cell", 1.0)) * STEP
	var s := _view.size / Vector2(_gw, _gh)
	_dot.position = Vector2((cam.global_position.x - float(o[0])) / cell, (cam.global_position.z - float(o[1])) / cell) * s - Vector2(3, 3)
