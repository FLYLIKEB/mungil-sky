# actor-studio: the 인물관's one check. godot --headless --path . --script res://tools/actor_fix_check.gd
extends SceneTree
## 1. No corrections: every state of data/actors/mungil.json, 문길's every rig node each frame, the new HeroRig
##    (ActorFix on, empty layer) against the rig as it was (tools/actor_ref/hero_rig_before.gd, the lead's copy): equal.
## 2. A correction in: the joints it names move, inside their limits; out again: the same frames as a rig that never
##    had one (the formula eases from its own pose, nothing left behind).
## 3. Moods: express() from the data table = the old table, face vertex for vertex; a saved mood moves the face.
## 4. The kettle: no correction = the old formula (VistaTea before); a correction in and out = back.
## Prints PASS / FAIL per line and "ACTOR CHECK OK" or "ACTOR CHECK FAILED".

const FRAMES := 75
const DT := 1.0 / 60.0
var fails := 0
var baked: BakedScene
var rest: Array[Transform3D] = []


func _initialize() -> void:
	baked = BakedScene.open("res://baked/soljae.scn")
	root.add_child(baked)
	for n in baked.rig_nodes:
		rest.append(n.transform if n else Transform3D())
	var before: GDScript = load("res://tools/actor_ref/hero_rig_before.gd")
	var def := ActorFix.def("mungil")
	_ok(not def.is_empty() and (def.states as Array).size() >= 10, "definition data/actors/mungil.json: %d states, %d joints, %d moods" % [(def.get("states", []) as Array).size(), (def.get("joints", {}) as Dictionary).size(), (def.get("moods", []) as Array).size()])
	_reset()
	var o1 := _run(before.new(baked), def.states[0], 0, FRAMES)
	_reset()
	var o2 := _run(before.new(baked), def.states[0], 0, FRAMES)
	print("info: the before rig twice (idle): max diff %s%s" % [_diff(o1, o2), _where(o1, o2, before.new(baked))])
	var some := ["head", "upper_arm_l", "spine", "body"]  # lower_leg_r asks past its limit: it moves only where the formula bends the knee
	for sd: Dictionary in def.states:
		var key := str(sd.id)
		_reset()
		var old: RefCounted = before.new(baked)
		var a := _run(old, sd, 0, FRAMES)
		_reset()
		ActorFix.set_saved("mungil", {})
		var rig := HeroRig.new(baked)
		var b := _run(rig, sd, 0, FRAMES)
		_ok(_diff(a, b) == 0.0, "%-8s no correction = before (%d frames, %d nodes): max diff %s%s" % [key, FRAMES, a[0].size(), _diff(a, b), _where(a, b, rig)])
		# in, then out: against a rig that runs the same 2 x FRAMES with nothing
		_reset()
		var clean := HeroRig.new(baked)
		var c := _run(clean, sd, 0, FRAMES * 2)
		_reset()
		var fixed := HeroRig.new(baked)
		var fix := {"states": {key: {"head": [18, -25, 6], "upper_arm_l": [-30, 0, 25], "spine": [0, 20, 0], "lower_leg_r": [-400, 0, 0], "body": [0, 0, 0, 0.08]}}}
		ActorFix.set_saved("mungil", fix)
		var d := _run(fixed, sd, 0, FRAMES)
		var moved := _moved(c, d, fixed, some)
		_ok(moved.size() == some.size(), "%-8s correction in: moved %s" % [key, ",".join(moved)])
		_ok(_in_limits(fixed, def, key, d), "%-8s correction in: inside the limits (the knee asked -400 deg)" % key)
		ActorFix.set_saved("mungil", {})
		var e := _run(fixed, sd, FRAMES, FRAMES)
		_ok(_diff(c.slice(FRAMES), e) < 1e-5, "%-8s correction out: back to the formula alone: max diff %s" % [key, _diff(c.slice(FRAMES), e)])
	_moods(before)
	_kettle()
	print("ACTOR CHECK OK" if fails == 0 else "ACTOR CHECK FAILED (%d)" % fails)
	quit(1 if fails else 0)


func _ok(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _reset() -> void:
	for i in baked.rig_nodes.size():
		if baked.rig_nodes[i]:
			baked.rig_nodes[i].transform = rest[i]
			baked.rig_nodes[i].visible = true


## The stage's j for a state (ActorStage._pose does the same).
func _j(sd: Dictionary, t: float) -> Dictionary:
	var j: Dictionary = (sd.get("j", {}) as Dictionary).duplicate()
	var tm: Variant = sd.get("timer")
	if tm is Array:
		j[str(tm[0])] = maxf(0.0, float(tm[1]) - fmod(t, float(tm[2])))
	return j


func _run(rig: RefCounted, sd: Dictionary, from: int, frames: int) -> Array:
	var out: Array = []
	var nodes: Array = []
	for n in baked.rig_nodes:
		if n and (rig.get("root") as Node3D).is_ancestor_of(n):
			nodes.append(n)
	for f in range(from, from + frames):
		var t := (f + 1) * DT
		rig.call(&"update", t, DT, str(sd.get("state", sd.id)), _j(sd, t))
		var row: Array = []
		for n: Node3D in nodes:
			row.append(n.transform)
		out.append(row)
	return out


func _diff(a: Array, b: Array) -> float:
	var m := 0.0
	for f in mini(a.size(), b.size()):
		for i in (a[f] as Array).size():
			var x: Transform3D = a[f][i]
			var y: Transform3D = b[f][i]
			for k in 3:
				m = maxf(m, (x.basis[k] - y.basis[k]).length())
			m = maxf(m, (x.origin - y.origin).length())
	return m


## Where two runs part first: frame, node name, the two transforms.
func _where(a: Array, b: Array, rig: RefCounted) -> String:
	var nodes: Array = []
	for n in baked.rig_nodes:
		if n and (rig.get("root") as Node3D).is_ancestor_of(n):
			nodes.append(n)
	for f in mini(a.size(), b.size()):
		for i in (a[f] as Array).size():
			if not (a[f][i] as Transform3D).is_equal_approx(b[f][i]) or a[f][i] != b[f][i]:
				return "  first at frame %d node %s (%s): %s vs %s" % [f, (nodes[i] as Node).name, nodes[i].get_parent().name, a[f][i], b[f][i]]
	return ""


func _moved(clean: Array, fixed: Array, rig: HeroRig, keys: Array) -> Array:
	var out: Array = []
	var nodes: Array = []
	for n in baked.rig_nodes:
		if n and rig.root.is_ancestor_of(n):
			nodes.append(n)
	for k: String in keys:
		var at := nodes.find(rig.joint(str(ActorFix.def("mungil").joints[k].node)))
		var m := 0.0
		for f in fixed.size():
			var x: Transform3D = clean[f][at]
			var y: Transform3D = fixed[f][at]
			m = maxf(m, (x.basis.get_euler() - y.basis.get_euler()).length() + (x.origin - y.origin).length())
		if m > 1e-3:
			out.append(k)
	return out


func _in_limits(rig: HeroRig, def: Dictionary, _key: String, _frames: Array) -> bool:
	var knee := rig.joint(str(def.joints.lower_leg_r.node))
	return knee.rotation.x >= deg_to_rad(float(def.joints.lower_leg_r.limit[0][0])) - 1e-4


func _moods(before: GDScript) -> void:
	for md: Dictionary in ActorFix.def("mungil").moods:
		_reset()
		var old: RefCounted = before.new(baked)
		for i in 20:
			old.call(&"update", (i + 1) * DT, DT, "idle", {})
			old.call(&"express", str(md.id), 0.0, DT)
		var a: Dictionary = old.call(&"face_points")
		var eyes_a: Array = (old.get("eyes") as Array).map(func(e: Node3D) -> Transform3D: return e.transform)
		old.call(&"express", "", 0.0, DT)
		_reset()
		var rig := HeroRig.new(baked)
		for i in 20:
			rig.update((i + 1) * DT, DT, "idle", {})
			rig.express(str(md.id), 0.0, DT)
		var b := rig.face_points()
		var m := 0.0
		for k: int in a:
			var p: PackedVector3Array = a[k]
			var q: PackedVector3Array = b[k]
			for v in p.size():
				m = maxf(m, p[v].distance_to(q[v]))
		for i in rig.eyes.size():
			m = maxf(m, (rig.eyes[i].transform.origin - (eyes_a[i] as Transform3D).origin).length() + (rig.eyes[i].transform.basis.y - (eyes_a[i] as Transform3D).basis.y).length())
		_ok(m == 0.0, "mood %-8s data table = old table: max diff %s" % [md.id, m])
		rig.express("", 0.0, DT)
	# a saved mood moves the face, and clearing it brings the table back
	_reset()
	var rig2 := HeroRig.new(baked)
	ActorFix.set_saved("mungil", {"moods": {"joy": [0.0, 0.0, 0.3, 0.02, 0.0, 0.008]}})
	for i in 30:
		rig2.update((i + 1) * DT, DT, "idle", {})
		rig2.express("joy", 0.0, DT)
	var p1 := rig2.face_points()
	ActorFix.set_saved("mungil", {})
	for i in 60:
		rig2.update((i + 31) * DT, DT, "idle", {})
		rig2.express("joy", 0.0, DT)
	var p2 := rig2.face_points()
	rig2.express("", 0.0, DT)  # relaxed again: the next rig binds the face's rest from the mesh
	_reset()
	var rig3 := HeroRig.new(baked)
	for i in 90:
		rig3.update((i + 1) * DT, DT, "idle", {})
		rig3.express("joy", 0.0, DT)
	var p3 := rig3.face_points()
	var moved := 0.0
	var back := 0.0
	for k: int in p1:
		for v in (p1[k] as PackedVector3Array).size():
			moved = maxf(moved, (p1[k] as PackedVector3Array)[v].distance_to((p3[k] as PackedVector3Array)[v]))
			back = maxf(back, (p2[k] as PackedVector3Array)[v].distance_to((p3[k] as PackedVector3Array)[v]))
	_ok(moved > 1e-3, "mood joy saved: the face moves (%s m)" % moved)
	_ok(back < 1e-6, "mood joy cleared: the table's joy again (%s m)" % back)


func _kettle() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var k := Node3D.new()
	k.position = Vector3(0.48, 0.39, 0.55)
	holder.add_child(k)
	TeaTools.make("kettle", k)
	var steam := VistaTea.make_steam()
	k.add_child(steam)
	var old := Node3D.new()  # the formula as VistaTea had it
	old.position = k.position
	holder.add_child(old)
	var seq := ["rest", "boil", "boil", "pour", "pour", "pour", "boil", "rest"]
	var m := 0.0
	ActorFix.set_saved("kettle", {})
	for i in 240:
		var st: String = seq[i * seq.size() / 240]
		VistaTea.kettle_pose(k, steam, st, DT)
		old.rotation.z = lerpf(old.rotation.z, 0.75 if st == "pour" else 0.0, minf(1.0, DT * 5.0))
		m = maxf(m, (k.transform.basis.get_euler() - old.transform.basis.get_euler()).length() + (k.position - old.position).length())
		if steam.emitting != (st == "boil" or st == "pour"):
			m = 1.0
	_ok(m < 1e-6, "kettle no correction = VistaTea before (240 frames): max diff %s" % m)
	var bail := k.find_child("kettle_bail", true, false) as Node3D
	ActorFix.set_saved("kettle", {"states": {"pour": {"body": [0, 0, 10], "bail": [0, 0, 70]}}})
	for i in 60:
		VistaTea.kettle_pose(k, steam, "pour", DT)
	var lug := bail.transform * Vector3(0, 0.07, 0)
	_ok(absf(bail.rotation.z - deg_to_rad(70)) < 1e-3 and lug.distance_to(Vector3(0, 0.07, 0)) < 1e-4, "kettle pour: the bail turns 70 deg on its lugs (lug moved %s m)" % lug.distance_to(Vector3(0, 0.07, 0)))
	var tilt := k.rotation.z
	ActorFix.set_saved("kettle", {})
	VistaTea.kettle_pose(k, steam, "pour", DT)
	_ok(bail.transform.is_equal_approx(Transform3D.IDENTITY) and absf(k.rotation.z - (tilt - deg_to_rad(10))) < 0.02, "kettle correction out: bail at rest, body back to the formula's tilt")
	holder.queue_free()
