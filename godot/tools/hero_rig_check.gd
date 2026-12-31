# tools/ref/hero-golden.cjs replay: character.js update()/express() vs HeroRig
extends SceneTree
## godot --headless --path . --script res://tools/hero_rig_check.gd -- <bake dir> <golden dir>
## Starts the rig from the original's first frame, replays every step and
## prints the largest difference per state (position m, quaternion, scale).


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var baked := BakedScene.open(a[0])
	root.add_child(baked)
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1] + "/steps.json"))
	var f := FileAccess.get_file_as_bytes(a[1] + "/nodes.bin").to_float32_array()
	var count := int(g.count)
	var rig := HeroRig.new(baked)
	var nodes := baked.rig_nodes.slice(0, count)
	_start(nodes, f, 0)
	var faces: Dictionary = {}
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(a[1] + "/faces.json")):
		faces[int(e.step)] = e.meshes
	var arcs: Dictionary = {}
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(a[1] + "/arc.json")):
		arcs[int(e.step)] = e
	var worst: Dictionary = {}  # state -> [pos, quat, scale, visible mismatches, steps]
	var face_err := 0.0
	var arc_err := 0.0
	var arc_flag := 0
	var steps: Array = g.steps
	for i in steps.size():
		var st: Dictionary = steps[i]
		rig.companion = bool(st.get("companion", false))
		rig.update(float(st.t), float(st.dt), str(st.state), st.j)
		if st.has("mood"):
			rig.express(str(st.mood) if st.mood != null else "", float(st.mouth), float(st.dt))
		var key := str(st.state) + (" swim" if st.j.swim else "") + (" climb" if st.j.climb else "") \
			+ (" face" if st.has("mood") else "") + (" 지우" if rig.companion else "")
		var w: Array = worst.get(key, [0.0, 0.0, 0.0, 0, 0])
		var o := (i + 1) * count * 11
		for k in range(1, count):
			var n: Node3D = nodes[k]
			var b := o + k * 11
			w[0] = maxf(w[0], n.position.distance_to(Vector3(f[b], f[b + 1], f[b + 2])))
			var q := Quaternion(f[b + 3], f[b + 4], f[b + 5], f[b + 6])
			var nq := n.quaternion
			w[1] = maxf(w[1], minf((Vector4(nq.x, nq.y, nq.z, nq.w) - Vector4(q.x, q.y, q.z, q.w)).length(), (Vector4(nq.x, nq.y, nq.z, nq.w) + Vector4(q.x, q.y, q.z, q.w)).length()))
			w[2] = maxf(w[2], n.scale.distance_to(Vector3(f[b + 7], f[b + 8], f[b + 9])))
			if n.visible != (f[b + 10] > 0.5):
				w[3] = int(w[3]) + 1
		w[4] = int(w[4]) + 1
		worst[key] = w
		if faces.has(i):
			var mine := rig.face_points()
			for m: Dictionary in faces[i]:
				if not mine.has(int(m.node)):
					continue  # head meshes express() never moves
				var p: PackedVector3Array = mine[int(m.node)]
				var ref: Array = m.pos
				for v in p.size():
					face_err = maxf(face_err, p[v].distance_to(Vector3(ref[v * 3], ref[v * 3 + 1], ref[v * 3 + 2])))
		if arcs.has(i):
			var e: Dictionary = arcs[i]
			var arc_node: Node3D = nodes[int(g.arcNode)]
			if arc_node.visible != bool(e.visible):
				arc_flag += 1
			var p := rig.arc_points()
			var ref: Array = e.pos
			var used := 0 if e.count == null else int(e.count) / 6 + 1
			for v in mini(p.size(), used * 2):
				arc_err = maxf(arc_err, p[v].distance_to(Vector3(ref[v * 3], ref[v * 3 + 1], ref[v * 3 + 2])))
	print("state | steps | max pos m | max quat | max scale | visible mismatches")
	for key: String in worst:
		var w: Array = worst[key]
		print("%s | %d | %s | %s | %s | %d" % [key, w[4], _e(w[0]), _e(w[1]), _e(w[2]), w[3]])
	print("face vertices max m: %s over %d samples" % [_e(face_err), faces.size()])
	print("blade wake max m: %s, visibility mismatches %d over %d samples" % [_e(arc_err), arc_flag, arcs.size()])
	quit()


func _start(nodes: Array, f: PackedFloat32Array, frame: int) -> void:
	var o := frame * nodes.size() * 11
	for k in nodes.size():
		var n: Node3D = nodes[k]
		var b := o + k * 11
		n.position = Vector3(f[b], f[b + 1], f[b + 2])
		n.quaternion = Quaternion(f[b + 3], f[b + 4], f[b + 5], f[b + 6]).normalized()
		n.scale = Vector3(f[b + 7], f[b + 8], f[b + 9])
		n.visible = f[b + 10] > 0.5


func _e(x: float) -> String:
	return String.num_scientific(snappedf(x, 1e-9)) if x != 0.0 else "0"
