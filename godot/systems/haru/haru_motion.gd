class_name HaruMotion
extends Node
## New (char-future-girl, 2027-01-02): 하루 and her time machine, alive on screen.
## - 하루 (haru_*_parts.glb): the pleated skirt (node "*_skirt") sways from the waist as she walks, a breath of
##   movement when she stands. Set `walk` 0..1 from whoever moves her (0 = standing).
## - the time machine (timemachine_parts.glb): the gears ("tm_gear_*") turn, the big and small ones meshing
##   the other way; the game's steam (the brew stage's puffs) rises from "steam_spout" and "steam_chimney";
##   the modelled cloud puffs ("tm_steam_still", for still pictures) are hidden.
## Use: HaruMotion.attach(model_root) after Cast._dress. Works on either file; does nothing it can't find.

var walk := 0.0  # 0 standing .. 1 walking
var running := true  # false: the machine is parked cold (gears stop, no steam)
var _t := 0.0
var _phase := 0.0
var _skirt: Node3D
var _pivot := Vector3.ZERO
var _gears: Array[Node3D] = []
var _gear_base: Array[Basis] = []
var _steam: Array[CPUParticles3D] = []


static func attach(root: Node3D) -> HaruMotion:
	var hm := HaruMotion.new()
	hm.name = "HaruMotion"
	root.add_child(hm)
	hm._find(root)
	return hm


func _find(root: Node3D) -> void:
	for n: Node in root.find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		if nm.ends_with("_skirt") and n is MeshInstance3D:
			_skirt = n as Node3D
			var box := (n as MeshInstance3D).get_aabb()
			_pivot = Vector3(0, box.end.y, 0)  # the waist: the skirt's top
		elif nm.begins_with("tm_gear_"):
			_gears.append(n as Node3D)
			_gear_base.append((n as Node3D).transform.basis)
		elif nm.begins_with("tm_steam_still"):
			(n as Node3D).visible = false
		elif nm == "steam_spout" or nm == "steam_chimney":
			var p := _puffs(1.0 if nm == "steam_spout" else 1.25)
			(n as Node3D).add_child(p)
			_steam.append(p)


## The brew stage's steam (render/garden/brew_stage.gd _setup_steam), made machine sized.
static func _puffs(k: float) -> CPUParticles3D:
	var steam := CPUParticles3D.new()
	steam.name = "steam"
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.26) * k
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1, 1, 1, 0.8)  # no vertex colour: with it the puffs at the mouth drew as black discs in the village scene
	m.albedo_texture = MakingStage._puff()
	q.material = m
	steam.mesh = q
	steam.amount = 18
	steam.lifetime = 2.0
	steam.direction = Vector3.UP
	steam.spread = 12.0
	steam.gravity = Vector3(0.05, 0.25, 0)
	steam.initial_velocity_min = 0.3
	steam.initial_velocity_max = 0.55
	steam.scale_amount_min = 0.7
	steam.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.0))  # born small, swells, thins away (the fade is in the size)
	grow.add_point(Vector2(0.25, 0.9))
	grow.add_point(Vector2(0.75, 1.5))
	grow.add_point(Vector2(1, 0.0))
	steam.scale_amount_curve = grow
	steam.emitting = true
	return steam


func _process(dt: float) -> void:
	_t += dt
	if _skirt:
		var w := clampf(walk, 0.0, 1.0)
		_phase += dt * (TAU * 0.9 * w + 0.9)  # two steps a second when walking
		var side := (0.04 * w) * sin(_phase) + 0.004 * sin(_t * 1.3)  # the pleats swing side to side with the steps
		var fore := (0.018 * w) * sin(_phase * 2.0 + 0.6) + 0.003 * sin(_t * 0.9)
		var flare := 1.0 + 0.025 * w * absf(sin(_phase))
		var b := Basis(Vector3(0, 0, 1), side) * Basis(Vector3(1, 0, 0), fore) * Basis.from_scale(Vector3(flare, 1, flare))
		_skirt.transform = Transform3D(b, _pivot - b * _pivot)
	var spin := 0.9 if running else 0.0
	for i in _gears.size():
		var g := _gears[i]
		var small := String(g.name).ends_with("small")
		var a := _t * spin * (-2.0 if small else 1.0)
		g.transform.basis = _gear_base[i] * Basis(Vector3(1, 0, 0), a)
	for s in _steam:
		s.emitting = running
