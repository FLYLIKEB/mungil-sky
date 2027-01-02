# New (gd-cast): the people the bake left out (villagers.js potter and monk out of 57 m, camp.js guests
# before the end) and the 안개산 chapter's people (anhaesan-script.md). No original function.
class_name Cast
extends RefCounted
## Each person in systems/cast/cast.json stands (or sits) at a spot with a small idle motion
## (breath, a slow sway, a turn towards 문길 when close). They are drawn with the baked resident
## program (the merchant's material: same light, Toon bands and rim) plus the common ink hull.
## Talk: npc.<id>.1, npc.<id>.2, ... from the live story layer (StoryLive, lines.json). A line may
## start with "화자　" to give it another speaker. With no lines yet the person says "…".
## The lines themselves are written only in the story room (대사 다듬기), never here.

const DATA := "res://systems/cast/cast.json"
const MAX_LINES := 40
# Tune keys: [description, min, max, default].
const KEYS := {
	"npc.breath": ["인물 숨쉬기 (가만히 있을 때 가슴이 오르내리는 크기, 0 = 멈춤)", 0.0, 3.0, 1.0],
	"npc.turn": ["인물 돌아보기 (문길이 가까이 오면 몸을 돌리는 정도, 0 = 안 돌아봄)", 0.0, 1.0, 1.0],
	"npc.talk": ["말 걸기 거리 (m, 이 안에 들어오면 이야기 버튼이 뜸)", 1.0, 4.0, 1.9],
}

var people: Array = []  # {id, name, node, angle, phase, at: Vector3, seated, scale, radius, talk}
var progress: Dictionary = {}  # id -> meetings heard this session
var away: Dictionary = {}  # id -> true: back at the 빈 다실 (issue 6 RebuildView), so hidden here and not talked to


## Every meeting heard (issue 6: only then may the person stand at the 빈 다실, never in two places).
func finished(id: String) -> bool:
	var q := person(id)
	return not q.is_empty() and int(progress.get(id, 0)) >= maxi(1, (q.talk as Array).size())


## autoplay-story (7장 구름문, 소유자 결정 2027-01-02): 센리큐 sits at the summit only after his name is told at
## the 빈 다실 (j.introduced) and 산하 (the first water, meeting 3) and 무진 (the hot tea, meeting 4) have lit their
## own lamps. Once met this session he stays.
func cloud_gate(j: Dictionary) -> bool:
	# autoplay-story stage18: and after the cup brewed again (6-6, truce "peace"): acts.json "cloud".
	return int(progress.get("rikyu", 0)) > 0 or (j.get("introduced") == true and Acts.ok(j, Acts.gate("cloud") as Array))


func set_away(id: String, on: bool) -> void:
	if bool(away.get(id, false)) == on:
		return
	away[id] = on
	for q: Dictionary in people:
		if q.id == id and q.get("node") is Node3D:
			(q.node as Node3D).visible = not on
var _choice: Dictionary = {}  # the open choice: {id, options}
var breath := 1.0
var turn := 1.0
var reach := 1.9
var _t := 0.0


static func attach(b: BakedScene) -> Cast:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not data is Dictionary:
		push_warning("Cast: cast.json is missing or broken")
		return null
	var living := _living_material(b)
	if living == null:
		push_warning("Cast: the resident program was not found in the bake")
		return null
	var c := Cast.new()
	var root := Node3D.new()
	root.name = "인물 (cast)"
	b.get_parent().add_child(root)  # beside the bake: Toon.install treats whatever is inside it as scenery or people by name
	var inn := FileAccess.file_exists(Anhaesan.WALK)
	for p: Dictionary in data.people:
		if p.has("inn") and bool(p.inn) != inn:  # a room in the 다원 (inn: true) or its stand-in outside (inn: false)
			continue
		var body := Node3D.new()
		body.name = str(p.name)
		if str(p.get("model", "")) != "":  # "" = a talk spot only (a baked resident, a signboard)
			var scene := load("res://assets/cast/%s.glb" % str(p.model)) as PackedScene
			if scene == null:
				push_warning("Cast: no model " + str(p.model))
				continue
			body.add_child(scene.instantiate())
		var xf := Anhaesan._place(Anhaesan.site(), p) if (p.has("u") or bool(p.get("site", false))) else \
			Transform3D(Basis(Vector3.UP, float(p.angle)), Vector3(float(p.x), float(p.y), float(p.z)))
		var at := xf.origin
		var angle := xf.basis.get_euler().y
		var later: Variant = null  # where the person goes after the first meeting (the script's other spot)
		if p.has("later"):
			var lp: Dictionary = (p.later as Dictionary).duplicate()
			lp.site = p.get("site", false)
			later = Anhaesan._place(Anhaesan.site(), lp) if bool(lp.site) else \
				Transform3D(Basis(Vector3.UP, float(lp.angle)), Vector3(float(lp.x), float(lp.y), float(lp.z)))
		body.position = at
		body.rotation.y = angle
		body.scale = Vector3.ONE * float(p.get("scale", 1.0))
		root.add_child(body)
		_dress(body, living)
		c.people.append({"id": str(p.id), "name": str(p.name), "node": body, "angle": angle, "talk": p.get("talk", []), "lines": str(p.get("lines", p.id)),
			"still": str(p.get("model", "")) == "",
			"phase": float(people_hash(str(p.id))), "at": at, "seated": bool(p.get("seated", false)),
			"scale": float(p.get("scale", 1.0)), "radius": float(p.get("radius", 0.42)), "portrait": bool(p.get("portrait", true)), "later": later,
			"face": float(p.get("face", 1.05 if bool(p.get("seated", false)) else 1.55))})  # eye height (m): the talk portrait
	print("Cast ", c.people.size(), " people")
	return c


static func people_hash(s: String) -> int:
	return absi(s.hash()) % 628


## The merchant's material (villagers.js: one vertex-coloured Lambert for every resident).
static func _living_material(b: BakedScene) -> ShaderMaterial:
	for i: int in b.mesh_nodes:
		var md: Dictionary = b.manifest.meshes[i]
		if str(md.get("name", "")) == "떠돌이 차 상인":
			var mi := b.mesh_nodes[i] as MeshInstance3D
			if mi and mi.mesh:
				return mi.mesh.surface_get_material(0) as ShaderMaterial
	return null


static func _dress(n: Node, living: ShaderMaterial) -> void:
	if n.name == &"toon hull":
		return
	var kids := n.get_children()
	var mi := n as MeshInstance3D
	if mi and mi.mesh:
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, living)
		mi.set_instance_shader_parameter(&"receiveShadow", true)
		mi.layers = 1 | BakedScene.SHADOW_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the bake's own shadow pass draws layer 20
		Toon._add_hull(mi)
	for k: Node in kids:
		_dress(k, living)


## The nearest person within talk reach, or "".
func near(p: Variant) -> String:
	var best := ""
	var bd := reach
	for q: Dictionary in people:
		if away.get(q.id, false):
			continue
		var at: Vector3 = q.at
		var d := Vector2(float(p.x) - at.x, float(p.z) - at.z).length()
		if d < bd and absf(float(p.y) - at.y) < 2.5:
			bd = d
			best = q.id
	return best


func person(id: String) -> Dictionary:
	for q: Dictionary in people:
		if q.id == id:
			return q
	return {}


## soljae.gd _talk_at for the talk portrait ({x, z, face, angle}); {} = the follow camera.
func spot(id: String) -> Dictionary:
	var q := person(id)
	if q.is_empty() or not q.portrait:  # a signboard: the follow camera (문길 reads it)
		return {}
	var at: Vector3 = q.at
	var n: Node3D = q.node
	return {"x": at.x, "z": at.z, "face": at.y + float(q.face) * float(q.scale), "angle": n.rotation.y}


## [[speaker, line], ...] for the talk box (soljae.gd _talk). A choice is ["선택", [labels], id].
func talk(id: String) -> Array:
	var q := person(id)
	if q.is_empty():
		return []
	var meetings: Array = q.talk
	if meetings.is_empty():
		return [[q.name, "…"]]
	var k := mini(int(progress.get(id, 0)), meetings.size() - 1)
	progress[id] = k + 1
	var out := _lines(q, meetings[k] as Array)
	if out.is_empty():
		out.append([q.name, "…"])
	return out


## The rest of the meeting after choosing option k (0 = the first button).
func choose(k: int) -> Array:
	if _choice.is_empty():
		return []
	var q := person(str(_choice.id))
	var options: Array = _choice.options
	_choice = {}
	var o: Array = options[clampi(k, 0, options.size() - 1)]
	return _lines(q, o[1] as Array)


func _lines(q: Dictionary, items: Array) -> Array:
	var out: Array = []
	for it: Variant in items:
		if it is Dictionary:
			var labels: Array = []
			for o: Array in (it as Dictionary).options:
				var t := str(o[0])
				labels.append(_split(q, _line_id(q, t))[1] if t.is_valid_int() or t.contains(".") else StoryLive.swap(t))  # a line number / id, or the button's own words ("…", 8장's two ways)
			_choice = {"id": q.id, "options": (it as Dictionary).options}
			out.append(["선택", labels, q.id])
			break  # the rest comes from choose()
		var n := str(it)
		if n.contains("/"):  # autoplay-story (8장): "a.n/b.m" = a's line once a's meetings are all heard, else b's (소월's sub or 연이)
			n = n.get_slice("/", 0) if finished(n.get_slice(".", 0)) else n.get_slice("/", 1)
		if Acts.skip(_line_id(q, n)):
			continue  # stage20: a line moved to another time (acts.json moved_from, e.g. 다온's memo to the merchant's ledger)
		var e := _split(q, _line_id(q, n))
		if str(e[1]) != "":
			out.append(e)
	return out


func _line_id(q: Dictionary, n: String) -> String:
	return "npc." + (n if n.contains(".") else str(q.lines) + "." + n)


## "화자\u3000글" -> [화자, 글]; a line without a speaker is the person's own.
func _split(q: Dictionary, line_id: String) -> Array:
	var text := StoryLive.t(line_id, "")
	var cut := text.find("\u3000")
	if cut > 0 and cut <= 14:
		return [text.substr(0, cut), text.substr(cut + 1)]
	return [q.name, text]


## Breath, sway, turn to the walker; keep the walker out of the body.
func update(dt: float, p: Variant) -> void:
	_t += dt
	for q: Dictionary in people:
		if q.still:
			continue
		var body: Node3D = q.node
		var at: Vector3 = q.at
		var k: float = q.scale
		var ph: float = float(q.phase) * 0.01
		var b := sin(_t * TAU / 3.8 + ph) * breath
		body.scale = Vector3(k * (1.0 + 0.0035 * b), k * (1.0 + 0.007 * b), k * (1.0 + 0.0045 * b))
		var dx := float(p.x) - at.x
		var dz := float(p.z) - at.z
		var d := Vector2(dx, dz).length()
		if q.later != null and int(progress.get(q.id, 0)) >= 1 and (d > 8.0 or absf(float(p.y) - at.y) > 2.5):
			move(q, q.later)  # out of sight after the first meeting: to the script's later spot
			continue
		var want: float = q.angle
		if d < 3.2 and turn > 0.0 and absf(float(p.y) - at.y) < 2.5:
			var to := atan2(dx, dz)
			var off := wrapf(to - float(q.angle), -PI, PI)
			want = float(q.angle) + clampf(off, -0.55, 0.55) * turn * (0.5 if q.seated else 1.0)
		want += 0.025 * sin(_t * 0.37 + ph)
		body.rotation.y += wrapf(want - body.rotation.y, -PI, PI) * (1.0 - exp(-3.0 * dt))
		var r: float = q.radius
		if d < r + 0.23 and d > 0.001 and absf(float(p.y) - at.y) < 1.8:
			p.x = at.x + dx / d * (r + 0.23)
			p.z = at.z + dz / d * (r + 0.23)


## Put person q at xf (a Transform3D in the world); clears any pending later spot.
func move(q: Dictionary, xf: Transform3D) -> void:
	var body: Node3D = q.node
	q.at = xf.origin
	q.angle = xf.basis.get_euler().y
	q.later = null
	body.position = q.at
	body.rotation.y = q.angle


func tune(get_num: Callable) -> void:
	breath = float(get_num.call("npc.breath"))
	turn = float(get_num.call("npc.turn"))
	reach = float(get_num.call("npc.talk"))
