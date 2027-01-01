# underwater.js createUnderwater() redrawn as the "새 바닷속" (sea-look): reef, specks, beams.
class_name SeaLook
extends Node3D
## What the camera sees under the sea, only while it is below the surface (y < -15):
## open water behind everything, the surface from below, a rippled seabed, caustics
## on the baked beaches, seagrass, kelp, soft coral, sea fans, rocks and shells
## scattered round the camera (assets/sea/sea_life.glb, tools/blender/sea_life.py),
## three schools of real fish that give the swimmer room, light shafts, drifting
## specks and the swimmer's breath bubbles. It also sets the baked world's fog to
## the same water while under. Picture only: no game rule, save or the fish of
## systems/fish.gd (company school, visitor) changes. sea.new 0 = the original view.
## Made by Tune (after Toon.install: the shaders read the toon globals).

const KEYS := {
	"sea.new": ["새 바닷속 (1 = 켬, 0 = 지금 모습)", 0.0, 1.0, 1.0],
	"sea.shafts": ["물속 빛줄기 세기 (배수)", 0.0, 3.0, 1.0],
	"sea.caustics": ["바닥 물빛 무늬 세기 (배수)", 0.0, 3.0, 1.0],
	"sea.depthfog": ["물속 시야 (m, 작을수록 뿌옇게)", 6.0, 80.0, 30.0],
	"sea.color": ["깊은 물 색", 0, 0, "0a2d6b"],
	"sea.shallow": ["수면 가까운 물 색", 0, 0, "3cc3dc"],
	"sea.plants": ["해초·산호·바위 빽빽함 (배수, 0 = 없음)", 0.0, 3.0, 1.0],
	"sea.sway": ["해초 흔들림 (배수)", 0.0, 3.0, 1.0],
	"sea.fish": ["물고기 떼 (배수, 0 = 없음)", 0.0, 3.0, 1.0],
	"sea.motes": ["떠다니는 입자·공기 방울 (배수)", 0.0, 3.0, 1.0],
	"sea.cliff": ["벼랑 발치 비탈 (모래톱 가파른 면의 물빛 무늬와 깊이 색, 배수, 0 = 없음)", 0.0, 3.0, 1.0],
	"sea.bedmatch": ["열린 바다 바닥 맞춤 (밝기와 안개를 모래톱에 맞춤, 0 = 그대로, 1 = 같게)", 0.0, 1.0, 0.8],
}

const GLB := "res://assets/sea/sea_life.glb"
const STRIDE := 12  # floats per instance: the transform only (Compatibility misreads per-instance colour/custom data; shaders hash INSTANCE_ID or the root)
const CELL := 1.6      # scatter grid (m)
const REACH := 23.0    # scatter radius round the camera (m)
const FRESH := 100     # new cells worked out per frame at most (~35 µs each on a desktop, a few times that on a phone)
# kind: [mode (0 sway, 1 fish, 2 tinted coral), sway amount, ink line]
const KINDS := {
	"seagrass": [0, 1.0, false], "kelp": [0, 1.25, false], "softcoral": [2, 0.35, true], "seafan": [0, 0.25, true],
	"rock_a": [0, 0.0, true], "rock_b": [0, 0.0, true], "urchin": [0, 0.0, true], "starfish": [0, 0.0, true],
	"turban": [0, 0.0, true], "scallop": [0, 0.0, true], "hardcoral": [3, 0.0, true], "anemone": [2, 0.6, true],
	"fish_jack": [1, 0.0, true], "fish_perch": [1, 0.0, true], "fish_damsel": [1, 0.0, true],
	"fish_blue": [1, 0.0, true], "fish_butterfly": [1, 0.0, true],
}
const SMALL := {"anemone": true, "urchin": true, "starfish": true, "turban": true, "scallop": true}  # left out beyond NEAR
const NEAR := 11.0
# schools: kind, fish, speed (m/s), spread (m), hover above the floor (m, -1 = mid water)
# mid-water schools cross in front of the camera; the reef fish hover over the coral round it
const SCHOOLS := [["fish_jack", 60, 1.2, 1.7, -1.0], ["fish_jack", 40, 1.0, 1.4, -1.0], ["fish_jack", 28, 1.3, 1.1, -1.0],
	["fish_perch", 6, 0.6, 0.9, 0.9], ["fish_perch", 5, 0.5, 0.8, 0.8],
	["fish_damsel", 14, 0.3, 0.9, 0.6], ["fish_damsel", 10, 0.3, 0.7, 0.5],
	["fish_blue", 22, 0.35, 0.9, 0.55], ["fish_blue", 16, 0.3, 0.7, 0.45], ["fish_blue", 12, 0.35, 0.6, 0.6],
	["fish_butterfly", 2, 0.4, 0.3, 0.6], ["fish_butterfly", 2, 0.35, 0.3, 0.7], ["fish_butterfly", 3, 0.4, 0.4, 0.5]]

static var _globals := false

var game: Node
var on := true
var values := {"shafts": 1.0, "caustics": 1.0, "depthfog": 30.0, "deep": Color("0a2d6b"), "shallow": Color("3cc3dc"), "plants": 1.0, "sway": 1.0, "fish": 1.0, "motes": 1.0}
var under := false
var stats := {"instances": 0, "cells": 0, "fresh": 0, "fish": 0, "rebuild_ms": 0.0}
var _meshes := {}      # kind -> Mesh
var _mm := {}          # kind -> [MultiMesh body, MultiMesh hull or null]
var _cells := {}       # Vector2i -> Array of [kind, Transform3D]
var _cell := Vector2i(1 << 20, 0)
var _ring: Array[Vector2i] = []  # cell offsets inside REACH, nearest first
var _pending := false
var _clear: Array[Vector2] = []  # sea errand things: no plant on top of them
var _backdrop := MeshInstance3D.new()
var _surface := MeshInstance3D.new()
var _floor := MeshInstance3D.new()
var _shelf := MeshInstance3D.new()
var _shafts := MultiMeshInstance3D.new()
var _motes := MultiMeshInstance3D.new()
var _breath := MultiMeshInstance3D.new()
var _schools: Array[Dictionary] = []
var _bubbles: Array[Vector4] = []  # x, y, z, age
var _breath_t := 1.0
var _rng := RandomNumberGenerator.new()
var _day: SkyState  # autoload Daylight (by path: a --script run compiles before autoloads)


static func install(g: Node) -> SeaLook:
	var values := {
		&"sea_deep": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0.05, 0.25, 0.4)],
		&"sea_shallow": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0.18, 0.62, 0.61)],
		&"sea_look": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 1.0, 24.0, 0.0)],
		&"sea_more": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 1.0, -15.0, 0.0)],
		&"sea_edge": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 0.8, 0.0, 0.0)],  # sea.cliff, sea.bedmatch
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals = true
	var s := SeaLook.new()
	s.name = "SeaLook"
	s.game = g
	(g.get("view") as ThreeView).viewport.add_child(s)
	return s


func _ready() -> void:
	_day = get_tree().root.get_node("Daylight")
	_rng.seed = 1407
	var scene: Node = (load(GLB) as PackedScene).instantiate()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[str(mi.name)] = mi.mesh
	scene.free()
	for k: String in KINDS:
		if not _meshes.has(k):
			push_warning("sea-look: no mesh " + k)
			continue
		var spec: Array = KINDS[k]
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://render/sea/sea_life.gdshader")
		mat.set_shader_parameter(&"mode", spec[0])
		mat.set_shader_parameter(&"sway_amp", spec[1])
		var body := _multi(_meshes[k], mat)
		var hull: MultiMesh = null
		if spec[2]:
			var hm := ShaderMaterial.new()
			hm.shader = preload("res://render/sea/sea_hull.gdshader")
			hm.set_shader_parameter(&"mode", 1 if spec[0] == 1 else 0)
			hm.set_shader_parameter(&"sway_amp", spec[1])
			hull = _multi(_hull_mesh(_meshes[k]), hm)
		_mm[k] = [body, hull]
	_backdrop.mesh = _sphere()
	_backdrop.material_override = _mat(preload("res://render/sea/sea_backdrop.gdshader"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(110, 110)
	_surface.mesh = plane
	_surface.material_override = _mat(preload("res://render/sea/sea_surface.gdshader"))
	var ground := PlaneMesh.new()
	ground.size = Vector2(72, 72)
	ground.subdivide_width = 47
	ground.subdivide_depth = 47
	_floor.mesh = ground
	_floor.material_override = _mat(preload("res://render/sea/sea_floor.gdshader"))
	_shelf.mesh = _shelf_mesh()
	_shelf.material_override = _mat(preload("res://render/sea/sea_shelf.gdshader"))
	var quad := QuadMesh.new()
	_shafts.multimesh = _quads(quad, 22)
	_shafts.material_override = _mat(preload("res://render/sea/sea_shafts.gdshader"))
	_motes.multimesh = _quads(quad, 1200)
	_motes.material_override = _mat(preload("res://render/sea/sea_motes.gdshader"))
	_breath.multimesh = _quads(quad, 0)
	var bm := _mat(preload("res://render/sea/sea_motes.gdshader"))
	bm.set_shader_parameter(&"placed", true)
	_breath.material_override = bm
	for n: GeometryInstance3D in [_backdrop, _surface, _floor, _shelf, _shafts, _motes, _breath]:
		n.extra_cull_margin = 16384.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	_clear_spots()
	for s: Array in SCHOOLS:
		_schools.append({"kind": s[0], "n": int(s[1]), "speed": float(s[2]), "spread": float(s[3]), "hover": float(s[4]), "c": Vector3.INF, "v": Vector3.ZERO,
			"goal": Vector3.ZERO, "fish": [], "vel": [], "off": [], "phase": [], "side": 1.0,
			"size": {"fish_blue": 1.6, "fish_butterfly": 1.3}.get(s[0], 1.0)})
	RenderingServer.frame_pre_draw.connect(_fog)
	visible = false


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_fog):
		RenderingServer.frame_pre_draw.disconnect(_fog)


## Tune: sea.cliff (the shelf's steep lip) and sea.bedmatch (the open seabed against the baked sand).
func edges(cliff: float, bedmatch: float) -> void:
	RenderingServer.global_shader_parameter_set(&"sea_edge", Vector4(cliff, clampf(bedmatch, 0.0, 1.0), 0.0, 0.0))


## Tune: every sea.* value at once.
func configure(new_on: bool, shafts: float, caustics: float, depthfog: float, deep: Color, shallow: Color, plants: float, sway: float, fish: float, motes: float) -> void:
	var was := on
	on = new_on
	var dense_changed := absf(plants - float(values.plants)) > 1e-4
	values = {"shafts": shafts, "caustics": caustics, "depthfog": depthfog, "deep": deep, "shallow": shallow, "plants": plants, "sway": sway, "fish": fish, "motes": motes}
	if dense_changed:
		_cells.clear()
		_cell = Vector2i(1 << 20, 0)
	if was != on:
		_day.refresh()  # the hour's own fog comes back (or ours goes on) next frame
	_shelf.visible = caustics > 0.0
	_shafts.visible = shafts > 0.0
	_push()


func _push() -> void:
	var rs := RenderingServer
	var d: Color = values.deep
	var s: Color = values.shallow
	rs.global_shader_parameter_set(&"sea_deep", Vector3(d.r, d.g, d.b))
	rs.global_shader_parameter_set(&"sea_shallow", Vector3(s.r, s.g, s.b))
	rs.global_shader_parameter_set(&"sea_look", Vector4(values.caustics, values.shafts, values.depthfog, clampf(_day.night, 0.0, 1.0)))
	rs.global_shader_parameter_set(&"sea_more", Vector4(values.sway, minf(1.0, values.motes), -15.0, 0.0))


func _process(dt: float) -> void:
	_hold(game.get("player"))
	var cam: Camera3D = game.get("cam")
	var eye := cam.global_position
	var now := on and eye.y < -15.0
	if now != under:
		under = now
		visible = now
		if now:
			_push()
	if not now:
		return
	_push()
	var snap := Vector3(roundf(eye.x), 0.0, roundf(eye.z))
	_backdrop.global_position = eye
	_surface.global_position = snap + Vector3(0.0, -15.03, 0.0)
	_floor.global_position = snap + Vector3(0.0, -20.3, 0.0)
	_motes.multimesh.visible_instance_count = int(400.0 * clampf(float(values.motes), 0.0, 3.0))
	var c := Vector2i(floori(eye.x / CELL), floori(eye.z / CELL))
	if absi(c.x - _cell.x) > 1 or absi(c.y - _cell.y) > 1:  # two cells of slack: no rebuild while bobbing on a boundary
		_cell = c
		_scatter(eye)
	elif _pending:
		_scatter(eye)
	var p: Player = game.get("player")
	var fwd := -cam.global_basis.z
	_update_schools(dt, eye, Vector3(fwd.x, 0.0, fwd.z).normalized(), Vector3(p.x, p.y + 0.35, p.z))
	_update_breath(dt, p)


## --sea_hold=x,y,z[,yaw,pitch]: keep the swimmer still there (captures and web frame timing).
func _hold(p: Player) -> void:
	var probe: Node = get_tree().root.get_node_or_null("Probe")
	if probe == null or not (probe.get("args") as Dictionary).has("sea_hold"):
		return
	var v := str(probe.call("value", "sea_hold")).split_floats(",")
	p.x = v[0]
	p.y = v[1]
	p.z = v[2]
	p.vx = 0.0
	p.vy = 0.0
	p.vz = 0.0
	if v.size() >= 5:
		p.yaw = v[3]
		p.pitch = v[4]


## Baked world's fog = the same water (after Daylight and Tune have uploaded the hour).
func _fog() -> void:
	if not (on and under):
		return
	var d: Color = values.deep
	var s: Color = values.shallow
	var up := smoothstep(0.0, 0.62, smoothstep(-0.7, 0.8, 0.05))  # sea_backdrop() looking level
	var low := Vector3(d.r, d.g, d.b) * 0.5
	var high := Vector3(d.r, d.g, d.b).lerp(Vector3(s.r, s.g, s.b), 0.45)
	var fog := low.lerp(high, up) * (1.0 - 0.6 * clampf(_day.night, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set(&"three_fog_color", fog)
	RenderingServer.global_shader_parameter_set(&"three_fog_range", Vector2(0.0, float(values.depthfog)))


# --- seabed life ------------------------------------------------------------

static func seabed(x: float, z: float) -> float:  # sea.gdshaderinc sea_floor_y
	return -20.3 + 0.38 * sin(0.52 * x + 0.21 * z) + 0.25 * cos(0.76 * z - 0.18 * x)


## The sand the camera sees at (x, z): a beach sheet where one is, else the open seabed. NAN inside a cliff.
static func floor_at(x: float, z: float) -> float:
	var w := Flight.water_target(x, z)
	if float(w.distance) < 0.35:
		return NAN
	var b := Flight.beach_floor(int(w.index), x, z)
	var s := seabed(x, z)
	return maxf(b, s) if b > -19.95 else s


static func _h(a: int, b: int, k: int) -> float:
	var v := sin(float(a) * 127.1 + float(b) * 311.7 + float(k) * 74.7) * 43758.5453
	return v - floorf(v)


func _clear_spots() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea_quests.json"))
	if not data is Dictionary:
		return
	for q: Dictionary in (data.get("quests", {}) as Dictionary).values():
		for e: Array in q.get("items", []):
			var p := SeaItems.spot(int(e[1]), float(e[2]), float(e[3]))
			_clear.append(Vector2(p.x, p.z))


## One cell's things: [kind, Transform3D, seen far]. The seabed is laid out in patches some
## 20-30 m across (low-frequency noise): 잘피 meadows, 감태 (kelp) forest, coral garden
## (soft and stony coral of many colours, sea fans, anemones, rocks) and shell sand.
## Solid things only where the swimmer cannot reach (floor below -18.9): nothing passes through the body.
func _cell_life(ix: int, iz: int) -> Array:
	var out: Array = []
	var dense := float(values.plants)
	if dense <= 0.0:
		return out
	var x := (ix + _h(ix, iz, 1)) * CELL
	var z := (iz + _h(ix, iz, 2)) * CELL
	var y := floor_at(x, z)
	if is_nan(y) or y > -15.45:
		return out
	for c: Vector2 in _clear:
		if c.distance_to(Vector2(x, z)) < 1.3:
			return out
	var w := Flight.water_target(x, z)
	var isle := int(w.index)
	var cliff := 1.0 - smoothstep(1.0, 7.0, float(w.distance))
	var roomy := float(w.distance) > 2.0  # room for a cluster round the cell's point
	var deep := y < -18.9
	var r := func(k: int) -> float: return _h(ix, iz, k)
	# patches: a = coral (+) or kelp (-), b = seagrass (+) or shell sand (-); dithered edges
	var a := sin(x * 0.085 + sin(z * 0.07) * 2.0) * cos(z * 0.075 - x * 0.03) + 0.3 * (float(r.call(20)) - 0.5)
	var b := sin(x * 0.05 - z * 0.11 + 1.3) + 0.6 * sin(z * 0.13 + x * 0.04) + 0.4 * (float(r.call(21)) - 0.5)
	var put := func(kind: String, scale: float, sink: float, k: int, spread: float, far: bool, tilt := 0.0) -> void:
		var px := x + (float(r.call(k)) - 0.5) * spread
		var pz := z + (float(r.call(k + 1)) - 0.5) * spread
		var py := y
		if spread > 0.0:
			var bf := Flight.beach_floor(isle, px, pz)
			var sf := seabed(px, pz)
			py = maxf(bf, sf) if bf > -19.95 else sf
			if (deep and py > -18.9) or py > -15.45:
				return
		var yaw := float(r.call(k + 2)) * TAU
		var bs := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale)
		if tilt != 0.0:
			bs = Basis(Vector3(cos(yaw), 0.0, sin(yaw)), tilt) * bs
		out.append([kind, Transform3D(bs, Vector3(px, py - sink, pz)), far])
	var spread := CELL * 0.9 if roomy else 0.0
	var more := func(k: int, p: float) -> bool: return float(r.call(k)) < p * dense
	if not deep:  # the shallow shelves: soft things only
		if b > -0.2 or a > 0.0:
			put.call("seagrass", 0.9 + 0.7 * float(r.call(5)), 0.02, 30, 0.0, true)
			for k: int in [33, 36, 39]:
				if more.call(k + 60, 0.75):
					put.call("seagrass", 0.6 + 0.6 * float(r.call(k + 61)), 0.02, k, spread, false)
		elif a < -0.3 and y < -17.0:
			put.call("kelp", 1.0 + 0.6 * float(r.call(5)), 0.02, 30, 0.0, true)
		if more.call(50, 0.25):
			put.call(["anemone", "starfish", "turban", "scallop"][int(float(r.call(51)) * 3.999)], 0.9 + 0.5 * float(r.call(52)), 0.0, 53, spread, false)
		return out
	if cliff > 0.35 and more.call(49, 0.35 * cliff):  # boulders at the foot of the cliffs
		put.call("rock_a" if r.call(5) < 0.5 else "rock_b", 1.0 + 1.6 * float(r.call(6)) + 0.8 * cliff, 0.18, 40, 0.0, true, (float(r.call(7)) - 0.5) * 0.5)
	if a > 0.2:  # coral garden: something on every cell, several things on most
		var base: float = r.call(5)
		if base < 0.38:
			put.call("hardcoral", 1.0 + 1.4 * float(r.call(6)), 0.05, 30, 0.0, true)
		elif base < 0.74:
			put.call("softcoral", 0.9 + 0.9 * float(r.call(6)), 0.03, 30, 0.0, true)
		elif base < 0.88:
			put.call("seafan", 0.9 + 0.8 * float(r.call(6)), 0.02, 30, 0.0, true)
		else:
			put.call("rock_a" if r.call(8) < 0.5 else "rock_b", 0.7 + 0.8 * float(r.call(6)), 0.2, 30, 0.0, true, 0.3)
		var extra := ["softcoral", "hardcoral", "anemone", "anemone", "seafan", "softcoral", "hardcoral", "urchin"]
		for k: int in [60, 64, 68]:
			if more.call(k + 3, 0.7 if k < 68 else 0.45):
				var kind: String = extra[int(float(r.call(k + 2)) * 7.999)]
				put.call(kind, (0.6 if kind == "hardcoral" or kind == "softcoral" else 0.9) + 0.7 * float(r.call(k + 4)), 0.03, k, spread, not SMALL.has(kind))
		return out
	if a < -0.3:  # kelp forest, with urchins and rocks in its shade
		put.call("kelp", 1.1 + 0.7 * float(r.call(5)), 0.02, 30, 0.0, true)
		if more.call(63, 0.8):
			put.call("kelp", 0.9 + 0.6 * float(r.call(64)), 0.02, 60, spread, true)
		if more.call(67, 0.3):
			put.call("urchin" if r.call(68) < 0.6 else "rock_a", 0.9 + 0.4 * float(r.call(69)), 0.1, 70, spread, false)
		return out
	if b > 0.0:  # 잘피 meadow
		put.call("seagrass", 0.9 + 0.7 * float(r.call(5)), 0.02, 30, 0.0, true)
		for k: int in [33, 36, 39]:
			if more.call(k + 60, 0.8):
				put.call("seagrass", 0.7 + 0.6 * float(r.call(k + 61)), 0.02, k, spread, false)
		if more.call(50, 0.12):
			put.call("starfish", 1.0, 0.0, 53, spread, false)
		return out
	# shell sand, with a few lone coral heads and stones
	var shells := ["starfish", "turban", "scallop", "urchin", "anemone"]
	for k: int in [60, 64]:
		if more.call(k + 3, 0.55):
			put.call(shells[int(float(r.call(k + 2)) * 4.999)], 0.9 + 0.5 * float(r.call(k + 4)), -0.005, k, spread, false)
	if more.call(50, 0.12):
		put.call("hardcoral" if r.call(51) < 0.6 else "rock_b", 0.7 + 0.6 * float(r.call(52)), 0.1, 30, 0.0, true)
	return out


func _scatter(eye: Vector3) -> void:
	var us := Time.get_ticks_usec()
	var chunks := {}  # kind -> Array of PackedFloat32Array (joined once at the end)
	for k: String in _mm:
		chunks[k] = []
	if _ring.is_empty():
		var span := ceili(REACH / CELL)
		for dz in range(-span, span + 1):
			for dx in range(-span, span + 1):
				if dx * dx + dz * dz <= span * span:
					_ring.append(Vector2i(dx, dz))
		_ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	var fresh := 0
	_pending = false
	if _cells.size() > 6000:
		_cells.clear()
	for o: Vector2i in _ring:  # nearest first; at most FRESH new cells a frame, the rest next frames
		var key := _cell + o
		if not _cells.has(key):
			if fresh >= FRESH:
				_pending = true
				continue
			_cells[key] = _packed(_cell_life(key.x, key.y))
			fresh += 1
		var cell: Dictionary = _cells[key]["far" if o.length_squared() * CELL * CELL > NEAR * NEAR else "all"]
		for k: String in cell:
			(chunks[k] as Array).append(cell[k])
	var n := 0
	for k: String in chunks:
		if k.begins_with("fish_"):
			continue
		var buf := PackedFloat32Array()
		for c: PackedFloat32Array in chunks[k]:
			buf.append_array(c)
		n += buf.size() / STRIDE
		_fill(k, buf)
	stats.instances = n
	stats.cells = _cells.size()
	stats.fresh = fresh
	stats.rebuild_ms = (Time.get_ticks_usec() - us) / 1000.0


## One cell's things as ready MultiMesh rows per kind: "all" near the camera, "far" the big ones only.
func _packed(life: Array) -> Dictionary:
	var out := {"all": {}, "far": {}}
	for e: Array in life:
		if not _mm.has(e[0]):
			continue
		var t: Transform3D = e[1]
		var b := t.basis
		var row := PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])
		for bag: String in (["all", "far"] if e[2] else ["all"]):
			var d: Dictionary = out[bag]
			var prev: PackedFloat32Array = d.get(e[0], PackedFloat32Array())
			prev.append_array(row)
			d[e[0]] = prev
	return out


func _fill(kind: String, buf: PackedFloat32Array) -> void:
	for mm: MultiMesh in _mm[kind]:
		if mm == null:
			continue
		mm.instance_count = buf.size() / STRIDE
		if not buf.is_empty():
			mm.buffer = buf


# --- fish -------------------------------------------------------------------

func _update_schools(dt: float, eye: Vector3, fwd: Vector3, swimmer: Vector3) -> void:
	dt = minf(dt, 0.1)
	var lists := {"fish_jack": [], "fish_perch": [], "fish_damsel": [], "fish_blue": [], "fish_butterfly": []}
	var many := clampf(float(values.fish), 0.0, 3.0)
	var count := 0
	for s: Dictionary in _schools:
		var n := int(round(float(s.n) * many))
		if n <= 0:
			continue
		var c: Vector3 = s.c
		if c == Vector3.INF or Vector2(c.x - eye.x, c.z - eye.z).length() > 27.0 or (s.fish as Array).size() != n:
			var mid := float(s.hover) < 0.0
			if mid:  # off to one side ahead, heading across the view to the other side
				s.side = -1.0 if _rng.randf() < 0.5 else 1.0
				c = _cross_point(eye, fwd, float(s.side), 3.0 if c == Vector3.INF else 11.0)
				s.goal = _cross_point(eye, fwd, -float(s.side), 10.0)
			else:
				c = _spawn_point(eye + fwd * 6.0, 3.0, float(s.hover))
				s.goal = c
			s.v = Vector3.ZERO
			var fish: Array = []
			var vel: Array = []
			var off: Array = []
			var ph: Array = []
			for i in n:
				var o := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.45, 0.45), _rng.randf_range(-1, 1)) * float(s.spread)
				off.append(o)
				fish.append(c + o)
				vel.append(Vector3.ZERO)
				ph.append(_rng.randf())
			s.fish = fish
			s.vel = vel
			s.off = off
			s.phase = ph
		var goal: Vector3 = s.goal
		if c.distance_to(goal) < 1.2 or Vector2(goal.x - eye.x, goal.z - eye.z).length() > 22.0:
			if float(s.hover) >= 0.0:
				goal = _spawn_point(c, 3.0, float(s.hover))
			else:  # cross back the other way
				s.side = -float(s.side)
				goal = _cross_point(eye, fwd, -float(s.side), 10.0)
			s.goal = goal
		var v: Vector3 = s.v
		v = v.lerp((goal - c).normalized() * float(s.speed), minf(1.0, dt * 0.8))
		c += v * dt
		s.c = c
		s.v = v
		var heading := atan2(-v.z, v.x) if v.length() > 0.05 else 0.0
		var hb := Basis(Vector3.UP, heading)
		var fish: Array = s.fish
		var vel: Array = s.vel
		for i in n:
			var o: Vector3 = s.off[i]
			var ph: float = s.phase[i]
			var t := Time.get_ticks_msec() / 1000.0
			var want := c + hb * o + Vector3(sin(t * 0.9 + ph * 9.0), 0.4 * sin(t * 0.7 + ph * 5.0), cos(t * 0.8 + ph * 7.0)) * 0.25 * float(s.spread)
			var away: Vector3 = (fish[i] as Vector3) - swimmer
			var dist := away.length()
			if dist < 2.6:  # give the swimmer room: the school parts round the body and closes behind
				want += away / maxf(dist, 0.05) * (2.6 - dist) * 1.8
			var fl := floor_at(want.x, want.z)
			want.y = clampf(want.y, (fl if not is_nan(fl) else -19.0) + 0.35, -15.45)
			var p: Vector3 = fish[i]
			var nv: Vector3 = (vel[i] as Vector3).lerp((want - p) * 2.2, minf(1.0, dt * 3.0))
			p += nv * dt
			fish[i] = p
			vel[i] = nv
			var sp := nv.length()
			var fv := nv if sp > 0.08 else v
			var yaw := atan2(-fv.z, fv.x)
			var pitch := clampf(atan2(fv.y, Vector2(fv.x, fv.z).length()), -0.5, 0.5)
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), pitch)
			b = b.scaled(Vector3.ONE * (0.85 + 0.3 * ph) * float(s.size))
			(lists[s.kind] as Array).append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z])
			count += 1
	for k: String in lists:
		if _mm.has(k):
			_fill(k, PackedFloat32Array(lists[k]))
	stats.fish = count


## A mid-water point ahead of the camera, `side` of the view (1 = right), `out` m further to that side.
func _cross_point(eye: Vector3, fwd: Vector3, side: float, out: float) -> Vector3:
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	for i in 10:  # nearer and less far out each try (a cliff ahead leaves only a narrow strip of water)
		var k := 1.0 - 0.09 * i
		var p := eye + fwd * _rng.randf_range(3.0, 8.0) * k + right * side * _rng.randf_range(out, out + 4.0) * k
		var fl := floor_at(p.x, p.z)
		if is_nan(fl) or fl > -16.2:
			continue
		return Vector3(p.x, clampf(eye.y + _rng.randf_range(-1.2, 1.0), maxf(fl + 0.9, -18.6), -15.9), p.z)
	return _spawn_point(eye, 6.5, -1.0)


func _spawn_point(around: Vector3, dist: float, hover: float) -> Vector3:
	for i in 12:
		var a := _rng.randf() * TAU
		var r := dist * _rng.randf_range(0.6, 1.2)
		var x := around.x + cos(a) * r
		var z := around.z + sin(a) * r
		var fl := floor_at(x, z)
		if is_nan(fl) or fl > -16.2:
			continue
		var y := fl + hover if hover >= 0.0 else _rng.randf_range(maxf(fl + 0.9, -18.6), -15.9)
		return Vector3(x, minf(y, -15.5), z)
	return Vector3(around.x, -17.2, around.z)


# --- breath bubbles -----------------------------------------------------------

func _update_breath(dt: float, p: Player) -> void:
	_breath_t -= dt
	if _breath_t <= 0.0 and p.swim and p.y < -15.6:
		_breath_t = _rng.randf_range(2.2, 3.6)
		var f := Vector3(sin(p.heading), 0.0, cos(p.heading))
		for i in 4:
			_bubbles.append(Vector4(p.x + f.x * 0.42 + _rng.randf_range(-0.04, 0.04), p.y + 0.28 - 0.05 * i, p.z + f.z * 0.42, -0.12 * i))
	var buf := PackedFloat32Array()
	var keep: Array[Vector4] = []
	var t := Time.get_ticks_msec() / 1000.0
	for b: Vector4 in _bubbles:
		b.w += dt
		if b.w > 0.0:
			b.y += dt * (0.45 + 0.5 * minf(b.w, 1.0))
			b.x += sin(t * 7.0 + b.z * 3.0) * 0.08 * dt
		if b.y < -15.05 and b.w < 8.0:
			keep.append(b)
			if b.w > 0.0:
				var s := 0.028 + 0.012 * sin(b.z * 13.0)
				buf.append_array([s, 0, 0, b.x, 0, s, 0, b.y, 0, 0, s, b.z])
	_bubbles = keep
	_breath.multimesh.instance_count = buf.size() / STRIDE
	if not buf.is_empty():
		_breath.multimesh.buffer = buf


# --- building -------------------------------------------------------------------

func _multi(mesh: Mesh, mat: ShaderMaterial) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.extra_cull_margin = 16384.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


func _quads(quad: QuadMesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = n
	for i in n:  # placed by the shader; a zero transform would not be drawn
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	return mm


func _mat(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _sphere() -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 45.0
	s.height = 90.0
	s.radial_segments = 24
	s.rings = 12
	return s


## beaches.js addBeaches(): the same sheet, only where it lies under the water, 3 cm higher.
func _shelf_mesh() -> ArrayMesh:
	var pos := PackedVector3Array()
	var idx := PackedInt32Array()
	var sectors := 224
	for i in Terrain.ISLANDS.size():
		var a := Terrain.island(i)
		var prev := -1
		for s in sectors + 1:
			var angle := s * TAU / sectors
			var edge := Terrain.radius(i, angle)
			var start := pos.size()
			for j in 13:
				var d := j * 0.5
				var x := a.x + cos(angle) * (edge + d)
				var z := a.z + sin(angle) * (edge + d)
				pos.append(Vector3(x, Flight.beach_floor(i, x, z) + 0.03, z))
				if prev >= 0 and j > 0:
					var u := prev + j
					var v := start + j
					var top := maxf(maxf(pos[u].y, pos[v].y), maxf(pos[u - 1].y, pos[v - 1].y))
					var low := minf(pos[u].y, pos[v].y)
					if low > -19.92 and top < -15.0:
						idx.append_array([u - 1, v - 1, v, u - 1, v, u])
			prev = start
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	if not idx.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## render/toon Toon._hull_mesh, keeping the vertex colour (the bend weight moves the hull with the part).
static func _hull_mesh(mesh: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(pos.size())
			for i in pos.size():
				idx[i] = i
		var sums := {}
		var keys := PackedVector3Array()
		keys.resize(pos.size())
		for i in pos.size():
			keys[i] = (pos[i] * 2000.0).round()
		for t in range(0, idx.size() - 2, 3):
			var p0 := pos[idx[t]]
			var fn := (pos[idx[t + 1]] - p0).cross(pos[idx[t + 2]] - p0)
			for j in 3:
				var k := keys[idx[t + j]]
				sums[k] = sums.get(k, Vector3.ZERO) + fn
		var nrm := PackedVector3Array()
		nrm.resize(pos.size())
		for i in pos.size():
			var v: Vector3 = sums.get(keys[i], Vector3.UP)
			nrm[i] = v.normalized() if v.length_squared() > 1e-20 else Vector3.UP
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_COLOR] = a[Mesh.ARRAY_COLOR]
		arrays[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
