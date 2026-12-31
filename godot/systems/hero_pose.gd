class_name HeroPose
extends RefCounted
## Plays the pose clips tools/ref/bake.cjs sampled from character.js update().
## Poses are functions of the game clock (run: sin(12t), breeze: sin(3t)), so
## run and idle are indexed by absolute time; dive by time since take-off.
## ponytail: glide, slash, swim etc. are not sampled yet (B4 ports update()).

var _nodes: Array[Node3D] = []
var _clips: Dictionary = {}
var _data := PackedFloat32Array()
var _stride := 11


func _init(baked: BakedScene) -> void:
	var c: Dictionary = baked.manifest.get("clips", {})
	if c.is_empty():
		return
	for id: float in c.nodes:
		_nodes.append(baked.rig_nodes[int(id)])
	_clips = c.list
	_stride = int(c.get("stride", 11))
	_data = baked.clip_data


func apply(state: String, t: float, since_takeoff: float) -> void:
	if _nodes.is_empty():
		return
	var name := state if _clips.has(state) else ("dive" if state == "glide" else "idle")
	var clip: Dictionary = _clips[name]
	var n := int(clip.frames)
	var k := 0
	if bool(clip.loop):
		k = int(floor(fposmod(t, n * float(clip.dt)) / float(clip.dt))) % n
	else:
		k = mini(n - 1, int(since_takeoff / float(clip.dt)))
	var o := (int(clip.first) + k) * _nodes.size() * _stride
	for node in _nodes:
		node.position = Vector3(_data[o], _data[o + 1], _data[o + 2])
		node.quaternion = Quaternion(_data[o + 3], _data[o + 4], _data[o + 5], _data[o + 6])
		node.scale = Vector3(_data[o + 7], _data[o + 8], _data[o + 9])
		node.visible = _data[o + 10] > 0.5
		o += _stride
