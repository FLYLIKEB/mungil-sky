extends SceneTree
## grove.js plantGrove(): writes systems/trees/kinds.json from the packed bake (desktop only, reads mesh data back).
## Per grove tree: island, kind (from its foliage colours), age (from its height), the vertex range to hide
## (trunk + roots + crown), and the custom channel values its bark and leaves carry.
## godot --headless --path . --script res://tools/tree_kinds.gd [-- --bake=res://baked/soljae.scn]

const PALETTES := {  # grove.js foliage palettes (sRGB hex)
	"pine": ["174846", "28624b", "508649", "81a44f"],
	"willow": ["355641", "56834c", "90b349", "b2cd68"],
	"zelkova": ["165950", "327f52", "78ac40", "c1d955"],
	"cherry": ["805453", "b66761", "eb9e85", "ffd6ac"],
	"maple0": ["642721", "942e24", "cc4727", "f47c32"],
	"maple1": ["853e21", "be641d", "ed9b2b", "ffcb53"],
	"maple2": ["692f29", "a1442a", "d76a28", "f7ab40"],
	"fir": ["123b41", "205754", "a6ced3", "f5fbff"],
}


func _init() -> void:
	var path := "res://baked/soljae.scn"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bake="):
			path = a.trim_prefix("--bake=")
	var b := (load(path) as PackedScene).instantiate()
	var m: Dictionary = b.get_meta(&"bake")
	var man: Dictionary = m.manifest
	var out := {"groves": [], "pines": []}
	var gi := 0
	for g: Dictionary in man.obstacles.groves:
		var node := b.get_node(m.meshes[int(g.mesh)]) as MeshInstance3D
		var arr := node.mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var c0: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var c1: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM1]
		var trees := []
		var prev_end := -1
		for t: Dictionary in g.trees:
			var first := int(t.first)
			var end := int(t.end)
			var start := prev_end
			if start < 0:  # the grove's first tree: walk back over its trunk and roots
				start = first
				while start > 0:
					var p := pos[start - 1]
					if Vector2(p.x - float(t.x), p.z - float(t.z)).length() > 3.2 or p.y < float(t.y) - 1.0 or p.y > float(t.y) + float(t.h) * 1.1:
						break
					start -= 1
				start -= start % 3
			prev_end = end
			var sum := Vector3.ZERO
			var n := 0
			var leaf := []
			var bark := []
			for k in range(start, end):
				var canopy := c0[k * 4 + 1]
				if canopy > 0.5 and k >= first:
					sum += Vector3(col[k].r, col[k].g, col[k].b)
					n += 1
					if leaf.is_empty():
						leaf = [c0[k * 4], c0[k * 4 + 1], c0[k * 4 + 2], c0[k * 4 + 3], c1[k * 4], c1[k * 4 + 1]]
				elif k < first and bark.is_empty():
					bark = [c0[k * 4], c0[k * 4 + 1], c0[k * 4 + 2], c0[k * 4 + 3], c1[k * 4], c1[k * 4 + 1]]
			var avg := sum / maxf(1.0, n)
			var best := ""
			var bd := INF
			for kind: String in PALETTES:
				var pm := Vector3.ZERO
				for hx: String in PALETTES[kind]:
					var c := Color.html(hx).srgb_to_linear()
					pm += Vector3(c.r, c.g, c.b) * 0.25
				var d := (pm - avg).length()
				if d < bd:
					bd = d
					best = kind
			var h := float(t.h)
			var age := "old" if h > 9.0 else "young" if h < 3.4 else "adult"
			var maple := -1
			if best.begins_with("maple"):
				maple = int(best.right(1))
				best = "maple"
			if gi == 5:
				best = "fir"
			elif best == "fir":
				best = "zelkova"
			trees.append({"x": t.x, "y": t.y, "z": t.z, "r": t.r, "h": h, "kind": best, "age": age, "maple": maple,
				"start": start, "end": end, "leaf": leaf, "bark": bark})
		out.groves.append({"mesh": int(g.mesh), "trees": trees})
		var counts := {}
		for t: Dictionary in trees:
			counts[t.kind + "/" + t.age] = int(counts.get(t.kind + "/" + t.age, 0)) + 1
		print("grove ", gi, " mesh ", g.mesh, " ", counts)
		gi += 1
	var f := FileAccess.open("res://systems/trees/kinds.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	quit()
