# fox-terrain.test.js 'a walking leader passes the wing perch without crossing the fox or its brush', both yield_fix states.
extends SceneTree


func _run(fix: bool) -> void:
	var baked := BakedScene.new()
	root.add_child(baked)
	baked.load_bake(OS.get_environment("BAKE"))
	var space := FoxSpace.new("res://baked/animals/space.json")
	var w := Wildlife.new(baked, space)
	w.yield_fix = fix
	var j := {"foes": [], "pet": {"trust": 3, "tamed": true, "owner": 1}}
	var t := 0.0
	var a0 := Terrain.island(0)
	var p := Wildlife.Actor.new()
	p.x = a0.x
	p.y = a0.y
	p.z = a0.z
	w.start(t, j)
	t += 0.05
	w.update(t, p, null, j)
	var fox := w.animals[0]
	fox.root.position = Vector3(1.05, 30.015, -0.89)
	fox.root.rotation.y = -0.87
	var gap := INF
	var brush := INF
	var xs := [0.06, 0.18, 0.34, 0.53, 0.74, 0.94, 1.05, 1.11, 1.14, 1.16, 1.17, 1.18, 1.18, 1.18]
	for n in xs.size():
		var x: float = xs[n]
		var dt := 0.038 if n < 5 else 0.05
		p.vx = (x - p.x) / dt
		p.vz = -1.05 * p.vx
		p.x = x
		p.z = -1.05 * x
		t += dt
		w.update(t, p, null, j)
		var s := w.spot(j)
		var tip := _world(fox.tail) * Vector3(0, 0, -0.52)
		gap = minf(gap, Vector2(s.x - p.x, s.z - p.z).length())
		brush = minf(brush, Vector2(tip.x - p.x, tip.z - p.z).length())
	print("yield_fix=%s min fox gap %.3f m, min brush gap %.3f m (test wants >1.15 and >0.5)" % [fix, gap, brush])
	baked.queue_free()


## The tree is not live in _initialize, so chain the local transforms.
func _world(n: Node) -> Transform3D:
	var x := Transform3D.IDENTITY
	while n is Node3D:
		x = (n as Node3D).transform * x
		n = n.get_parent()
	return x


func _initialize() -> void:
	_run(false)
	_run(true)
	quit()
