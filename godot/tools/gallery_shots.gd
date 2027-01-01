# New (studio-gallery): the studio's 도감, every person, animal and fish of the current build. No original function.
class_name GalleryShots
extends Node
## Window run (tools/gallery.sh wraps it):
##   godot_quiet.sh --path . --resolution 640x640 res://tools/gallery_shots.tscn -- --tune=<values.json> --out=<dir>
## The list is read from the running game, never written here: hero rigs of the bake (문길, and 지우 when a
## rig is named so), Cast.people (cast.json), Wildlife animals and pets (one per kind), Combat's species
## templates (Journey.WAVES), the brook fish, the sea visitor and SeaLook's fish kinds. Each model is copied
## (Node.duplicate shares meshes and materials, so Toon's ink hull, toon bands and hero.* shapes show as in
## play) to one stage high above 솔재, in front of one backdrop, and shot twice: body and face.
## A talk spot without its own model (the signboard) is shot where it stands.
## Writes <out>/<id>-body.jpg, -face.jpg, -back.jpg and <out>/gallery.json; 문길 also mungil-dye-<dye>.jpg per wardrobe dye.
## --duo=<bake dir> (tools/ref/bake.cjs with DUO=1): the original's 지우 (companion.js), who is not in the game's own
## bake; without it 지우 is listed as missing ("아직 모델 없음").

const STAGE := Vector3(0.0, 140.0, 200.0)
const BACKDROP := Color("cfc8b8")
const SIZE := 640
# character.js dyes (setOutfit): cut and the coat, pants and inner colours. The button names come from ui/web/title.html #wardrobe.
const DYES := {
	"ink": ["ink", 0x172839, 0x101d30, 0x263749], "rust": ["rust", 0xb4452c, 0x333037, 0xe4d7bd], "moss": ["rust", 0x516438, 0x2b342a, 0xe1d6b6],
	"snow": ["ink", 0xe7e4d6, 0xbabdb8, 0xd5d6cb], "plum": ["rust", 0x78364f, 0x342735, 0xe4d2c7], "ash": ["ink", 0x37383a, 0x202124, 0x494948],
	"river": ["river", 0x203752, 0x162537, 0xe0ddcc], "ember": ["ember", 0x9d3b29, 0x211f21, 0xdcd3b9],
}
const OBI := 0x403830
const SEA_NAMES := {"fish_jack": "전갱이", "fish_perch": "돌돔", "fish_damsel": "자리돔", "fish_blue": "파랑돔", "fish_butterfly": "나비고기"}  # tools/blender/sea_life.py; a new kind shows by its key

var game: Node
var out := ""
var _cam := Transform3D()
var _override := false
var _fov := 30.0
var _stage := Node3D.new()


func _ready() -> void:
	process_priority = 1000
	out = Probe.value("out", "user://gallery")
	DirAccess.make_dir_recursive_absolute(out)
	game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	add_child(game)
	await _frames(40)  # Tune reads --tune every 0.5 s
	var p: Player = game.player
	p.x = STAGE.x + 60.0  # 문길 himself off the stage (his copy stands on it)
	p.z = STAGE.z
	for k: Node in game.find_children("*", "CanvasLayer", true, false):
		if (k as CanvasLayer).layer >= 1:  # HUD shade and touch buttons (the web draws its HUD in the page)
			(k as CanvasLayer).visible = false
	(game.baked as Node).add_child(_stage)
	var wall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(60, 60)
	wall.mesh = quad
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = BACKDROP
	m.disable_fog = true
	wall.material_override = m
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(wall)
	var list := _list()
	var rows: Array = []
	for e: Dictionary in list:
		var ok: bool = await _shoot(e, wall)
		var row := {"id": e.id, "name": e.name, "group": e.group, "model": e.model, "goto": e.get("goto", "")}
		if ok:
			row.body = "%s-body.jpg" % e.id
			row.face = "%s-face.jpg" % e.id
			row.back = "%s-back.jpg" % e.id
			if e.has("dyes"):
				row.dyes = e.dyes
		else:
			row.missing = true
			row.note = "아직 모델 없음"
		rows.append(row)
	var f := FileAccess.open(out.path_join("gallery.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"made": Time.get_datetime_string_from_system(), "build": FileAccess.get_file_as_string("res://build_stamp.txt").strip_edges(),
		"groups": ["주인공", "사람", "동물", "물고기"], "items": rows}, " "))
	f.close()
	print("GALLERY DONE ", rows.size(), " ", out)
	get_tree().quit()


## Everyone, from the game's own data. {id, name, group, model, node (copied to the stage) or spot (shot in place), head, goto}
func _list() -> Array[Dictionary]:
	var b: BakedScene = game.baked
	var out_list: Array[Dictionary] = []
	var rigs: Array = b.manifest.get("rigs", [])
	for i in rigs.size():  # character.js heroes: rig 0 is 문길, a companion rig is named 지우
		var r: Dictionary = rigs[i]
		if i == 0 or str(r.get("name")) == "지우":
			var rig: HeroRig = game.rig if i == 0 else HeroRig.new(b, i)
			var root: Node3D = b.rig_nodes[int(r.root)]
			out_list.append({"id": "mungil" if i == 0 else "jiwoo", "name": "문길" if i == 0 else "지우", "group": "주인공", "model": "구운 장면 (character.js)",
				"node": root, "head": rig.head, "goto": _go(root.global_position, root.global_rotation.y), "torso": rig.torso if i == 0 else null})
	if not out_list.any(func(x: Dictionary) -> bool: return x.id == "jiwoo"):
		var jiwoo := {"id": "jiwoo", "name": "지우", "group": "주인공", "model": "없음"}
		var duo: Variant = _duo()
		if duo:
			jiwoo.merge({"node": duo.root, "head": duo.head, "model": "두 사람 구운 장면 (companion.js, bake.cjs DUO=1)"}, true)
		out_list.append(jiwoo)
	var seen := {}
	for q: Dictionary in (game.cast as Cast).people:
		if seen.has(q.id):
			continue
		seen[q.id] = true
		var e := {"id": "npc-" + str(q.id), "name": q.name, "group": "사람", "goto": _go(q.at, q.angle, 2.2),
			"eye": (q.at as Vector3) + Vector3(0.0, float(q.face) * float(q.scale), 0.0), "scale": float(q.scale)}  # cast.json face: the talk portrait's eye height
		var node: Node3D = q.node
		if node.get_child_count() == 0:  # a talk spot: the merchant is baked under his own name, the signboard is part of the 다원
			var baked := b.find_child(str(q.name), true, false) as Node3D
			if baked:
				e.merge({"node": baked, "model": "구운 장면"})
			else:
				e.merge({"spot": q.at, "angle": q.angle, "model": "다원 건물 (dawon.glb)"})
		else:
			e.merge({"node": node, "model": "assets/cast/%s.glb" % _model_of(str(q.id))})
		out_list.append(e)
	var kinds := {}
	var wild: Wildlife = game.wildlife
	for a: Wildlife.Animal in wild.animals + wild.pets:
		if kinds.has(a.kind) or a.root == null:
			continue
		kinds[a.kind] = true
		out_list.append({"id": "animal-" + a.kind, "name": a.name, "group": "동물", "model": "구운 장면 (wildlife.js)", "node": a.root, "head": a.head,
			"goto": _go(a.root.global_position, 0.0, 2.5, a.island)})
	var templates: Dictionary = (game.combat as Combat)._templates
	for sp: String in templates:
		var den := -1
		for i in Journey.WAVES.size():
			if (Journey.WAVES[i] as Array).has(sp):
				den = i
				break
		var d := Journey.den(maxi(den, 0))
		out_list.append({"id": "foe-" + str(sp.hash() & 0xffff), "name": sp, "group": "동물", "model": "구운 장면 (combat, Journey.WAVES)", "node": templates[sp],
			"goto": _go(Vector3(float(d.x), float(d.y), float(d.z)), 0.0, 4.0, maxi(den, 0))})
	var fish := b.find_child("fish", true, false) as MultiMeshInstance3D
	if fish:
		var s: Dictionary = Fish.stream(0)
		out_list.append({"id": "fish-brook", "name": "개울 물고기", "group": "물고기", "model": "구운 장면 (fish.js)", "mesh": fish,
			"goto": _go(s.spring as Vector3, 0.0, 2.0, 0)})
	var pet: Petting = game.petting
	if pet and pet.visitor.root and pet.visitor.root.get_child_count() > 0:
		out_list.append({"id": "fish-visitor", "name": "바다 물고기", "group": "물고기", "model": "구운 장면 (underwater.js visitor)", "node": pet.visitor.root})
	var sea: SeaLook = null
	for k: Node in game.get_children():
		if k is Tune:
			sea = (k as Tune)._sea
	if sea:
		for k: String in SeaLook.KINDS:
			if k.begins_with("fish_") and sea._mm.has(k):
				out_list.append({"id": "sea-" + k.trim_prefix("fish_"), "name": SEA_NAMES.get(k, k.trim_prefix("fish_")), "group": "물고기", "model": SeaLook.GLB + " " + k, "sea": sea._mm[k]})
	return out_list


func _model_of(id: String) -> String:
	for p: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string(Cast.DATA)) as Dictionary).people:
		if str(p.id) == id:
			return str(p.model)
	return id


## A tune goto that puts 문길 `back` metres in front of `at` (along its angle) looking at it.
func _go(at: Vector3, angle: float, back := 2.2, island := -1) -> String:
	var px := at.x + sin(angle) * back
	var pz := at.z + cos(angle) * back
	if island < 0:
		island = 0
		for k in Terrain.ISLANDS.size():
			var a := Terrain.island(k)
			var b := Terrain.island(island)
			if Vector2(a.x - px, a.z - pz).length() < Vector2(b.x - px, b.z - pz).length():
				island = k
	return "@%.2f,%.2f,%.2f,%.3f,%d" % [px, at.y + 0.3, pz, atan2(px - at.x, pz - at.z), island]


func _shoot(e: Dictionary, wall: MeshInstance3D) -> bool:
	var subject: Node3D
	var center := STAGE
	var yaw := 0.0
	if e.has("spot"):  # in place, the game's world behind
		center = e.spot
		yaw = e.angle
		wall.visible = false
		var p: Player = game.player
		p.x = center.x + sin(yaw) * 12.0
		p.z = center.z + cos(yaw) * 12.0
	else:
		wall.visible = true
		subject = _copy(e)
		if subject == null:
			return false
		_stage.add_child(subject)
		subject.global_transform = Transform3D(Basis.IDENTITY.scaled(subject.global_basis.get_scale()), STAGE)
		if e.has("sea"):
			subject.global_basis = Basis(Vector3.UP, PI / 2.0)  # the sea fish swim along +X: turn them side-on to the camera
	await _frames(2)
	var box := _aabb(subject) if subject else AABB(center + Vector3(-0.6, 0.0, -0.6), Vector3(1.2, 2.2, 1.2))
	if box.size == Vector3.ZERO:
		if subject:
			subject.queue_free()
		return false
	var c := box.get_center()
	var front := Vector3(sin(yaw), 0.0, cos(yaw))
	var side := front.rotated(Vector3.UP, 0.55)  # three-quarter: the face and the side of an animal both read
	wall.global_transform = Transform3D(Basis(Vector3.UP, atan2(side.x, side.z)), c - side * 6.0)
	(game.cam as Camera3D).near = 0.05
	var r := maxf(box.size.y, Vector2(box.size.x, box.size.z).length() * 0.8) * 0.5  # the height or the (turned) length, whichever is more
	_aim(c, side, r * 1.18)
	await _frames(12)
	_save(out.path_join("%s-body.jpg" % e.id))
	var back := -front.rotated(Vector3.UP, 0.4)
	wall.global_transform = Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), c - back * 6.0)
	_aim(c, back, r * 1.18)
	await _frames(12)
	_save(out.path_join("%s-back.jpg" % e.id))
	wall.global_transform = Transform3D(Basis(Vector3.UP, atan2(side.x, side.z)), c - side * 6.0)
	var head: Variant = e.get("head")
	var hc: Vector3
	var hr: float
	if e.has("eye") and subject:  # cast.json face heights do not fit every model: x, z from the person's spot, y from the top
		var at := subject.global_position if e.model.begins_with("assets/") \
			else subject.global_transform * ((e.node as Node3D).global_transform.affine_inverse() * (e.eye as Vector3))  # the baked merchant is in world metres
		hr = box.size.y * 0.19
		hc = Vector3(at.x, box.end.y - hr, at.z)
	elif head is Node3D and subject:
		var rel := (e.node as Node3D).global_transform.affine_inverse() * (head as Node3D).global_position
		hc = subject.global_transform * rel
		hr = clampf(box.size.y * 0.24, 0.12, 0.6)
	elif e.group == "사람" or e.group == "주인공":
		hr = box.size.y * 0.19
		hc = Vector3(c.x, box.end.y - hr, c.z)
	elif e.group == "물고기":  # the head end: every fish faces the picture's right in the body shot
		var right := _cam.basis.x
		hc = c + right * absf(box.size.dot(right.abs())) * 0.22
		hr = r * 0.6
		_aim(hc, side, hr)
		await _frames(12)
		_save(out.path_join("%s-face.jpg" % e.id))
		if subject:
			subject.queue_free()
		return true
	else:  # no head node: the nearer half, a little closer
		hc = c + Vector3(0.0, box.size.y * 0.15, 0.0)
		hr = r * 0.62
	_aim(hc, front.rotated(Vector3.UP, 0.25), hr)
	await _frames(12)
	_save(out.path_join("%s-face.jpg" % e.id))
	if e.get("torso") is Node3D and subject:  # 문길's wardrobe: every dye, the body shot again
		var torso := subject.get_node((e.node as Node3D).get_path_to(e.torso as Node3D)) as Node3D
		var names := _dye_names()
		var dyes: Array = []
		var keep := {}
		for id: String in DYES:
			_dye(subject, torso, id, keep)
			_aim(c, side, r * 1.18)
			await _frames(8)
			_save(out.path_join("mungil-dye-%s.jpg" % id))
			dyes.append({"id": id, "name": names.get(id, id), "img": "mungil-dye-%s.jpg" % id})
		_dye(subject, torso, "ink", keep)
		e.dyes = dyes
	if subject:
		subject.queue_free()
	return true


## character.js setOutfit(id) on a copy of 문길: the cut's layers shown, the cut's three cloth colours set to the dye,
## the obi only with the ink and rust cuts. The materials are shared with the game's 문길 (a throwaway run); `keep`
## remembers each material's baked colour so every dye starts from the bake.
func _dye(hero: Node3D, torso: Node3D, id: String, keep: Dictionary) -> void:
	var d: Array = DYES[id]
	for mi: Node in hero.find_children("*", "GeometryInstance3D", true, false):
		if str(mi.name) == "toon hull":
			continue
		for m: ShaderMaterial in Toon._materials(mi as GeometryInstance3D):
			if not keep.has(m):
				keep[m] = m.get_shader_parameter(&"diffuse")
			var hex := _hex(keep[m])
			var cut := ""
			var slot := -1
			for k: String in ["ink", "rust", "river", "ember"]:
				var o: Array = DYES[k]
				if o[0] == k and [o[1], o[2], o[3]].has(hex):
					cut = k
					slot = [o[1], o[2], o[3]].find(hex)
			if cut != "":
				(mi as Node3D).visible = cut == d[0]
				var p := (mi as Node3D).get_parent() as Node3D
				while p and p != hero:
					p.visible = true  # the layer groups of the cuts the bake hid
					p = p.get_parent() as Node3D
				m.set_shader_parameter(&"diffuse", _color_like(keep[m], d[1 + slot]) if cut == d[0] else keep[m])
			elif hex == OBI and (mi as Node3D).get_parent() == torso:
				(mi as Node3D).visible = d[0] == "ink" or d[0] == "rust"


func _hex(v: Variant) -> int:
	var c := Color(v.x, v.y, v.z) if v is Vector3 else (v as Color) if v is Color else Color.BLACK
	return c.linear_to_srgb().to_rgba32() >> 8


func _color_like(v: Variant, hex: int) -> Variant:
	var c := Color.hex((hex << 8) | 0xff).srgb_to_linear()
	return Vector3(c.r, c.g, c.b) if v is Vector3 else c


func _dye_names() -> Dictionary:
	var names := {}
	var html := FileAccess.get_file_as_string("res://ui/web/title.html")
	var re := RegEx.create_from_string('<button id="(\\w+)" aria-pressed="\\w+">([^<]+)</button>')
	for m: RegExMatch in re.search_all(html):
		names[m.get_string(1)] = m.get_string(2)
	return names


## 지우 from a two-player bake (--duo): the bake is opened beside the game, its programs get Toon's bands and ink, and
## everything but 지우's rig stays hidden. {root, head} or null.
func _duo() -> Variant:
	var dir := Probe.value("duo")
	if dir == "" or not FileAccess.file_exists(dir.path_join("manifest.json")):
		return null
	var duo := BakedScene.open(dir)
	(game.view as ThreeView).viewport.add_child(duo)
	Toon.install(duo)
	var rigs: Array = duo.manifest.get("rigs", [])
	for i in rigs.size():
		if str((rigs[i] as Dictionary).get("name")) == "지우":
			var root: Node3D = duo.rig_nodes[int(rigs[i].root)]
			for k: Node in duo.find_children("*", "VisualInstance3D", true, false):
				if not root.is_ancestor_of(k):
					(k as VisualInstance3D).visible = false
			return {"root": root, "head": HeroRig.new(duo, i).head}
	duo.queue_free()
	return null

func _copy(e: Dictionary) -> Node3D:
	if e.has("node"):
		var n: Node3D = (e.node as Node3D).duplicate()
		n.visible = true  # the species templates and the sea visitor wait hidden
		return n
	if e.has("mesh"):  # the brook's MultiMesh: one fish, its own material
		var src: MultiMeshInstance3D = e.mesh
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = src.multimesh.use_colors
		mm.use_custom_data = src.multimesh.use_custom_data
		mm.mesh = src.multimesh.mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY.scaled(Vector3.ONE * 0.42))
		if mm.use_colors:
			mm.set_instance_color(0, src.multimesh.get_instance_color(0))
		if mm.use_custom_data:
			mm.set_instance_custom_data(0, src.multimesh.get_instance_custom_data(0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = src.material_override
		mi.extra_cull_margin = 100.0
		var holder := Node3D.new()
		holder.add_child(mi)
		return holder
	if e.has("sea"):  # SeaLook kind: [body MultiMesh, hull MultiMesh or null], each drawn by its MultiMeshInstance3D
		var holder := Node3D.new()
		for src: Variant in e.sea:
			if src == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = (src as MultiMesh).mesh
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			for owner: Node in game.find_children("*", "MultiMeshInstance3D", true, false):
				if (owner as MultiMeshInstance3D).multimesh == src:
					mi.material_override = (owner as MultiMeshInstance3D).material_override
					break
			holder.add_child(mi)
		return holder
	return null


func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for k: Node in n.find_children("*", "VisualInstance3D", true, false):
		var v := k as VisualInstance3D
		if not v.is_visible_in_tree() or v is MultiMeshInstance3D and (v as MultiMeshInstance3D).multimesh == null:
			continue
		var b := v.global_transform * v.get_aabb()
		if Probe.args.has("debug"):
			print("  AABB ", n.get_path_to(v), " ", v.get_class(), " ", b)
		if b.size.length() > 30.0:  # a stray big helper mesh
			continue
		box = b if first else box.merge(b)
		first = false
	return box


## The camera on `dir` from c, r (m) filling the frame. At least 1.5 m out (SeaLook's fish shrink within 1.3 m
## of the camera): small things get a narrower lens instead.
func _aim(c: Vector3, dir: Vector3, r: float) -> void:
	_fov = 30.0
	var dist := r / sin(deg_to_rad(_fov) * 0.5)
	if dist < 1.5:
		dist = 1.5
		_fov = rad_to_deg(2.0 * asin(r / dist))
	var eye := c + dir.normalized() * dist + Vector3(0.0, r * 0.18, 0.0)
	_cam = Transform3D.IDENTITY.looking_at(c - eye, Vector3.UP).translated(eye)
	_override = true


func _process(_dt: float) -> void:
	if _override and game:
		(game.cam as Camera3D).global_transform = _cam
		(game.cam as Camera3D).fov = _fov  # Player.place_camera sets its own every frame


func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var s := mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i((img.get_width() - s) / 2, (img.get_height() - s) / 2, s, s))
	if s != SIZE:
		img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	img.save_jpg(path, 0.86)
	print("SHOT ", path)
