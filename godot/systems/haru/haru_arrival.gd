# New (char-future-girl v3, 시안): 하루의 등장. No original function.
# After one of the narrative captions in haru_arrival.json "after" (map first) has been read, a kettle boils somewhere
# in the sky, the steampunk time machine wobbles down in a cloud of steam a few metres from 문길, 하루 hops out, brushes
# her clothes, looks at him, and last looks once at the camera (the person outside the screen). About 10 s.
# Autoplay: the tour waits (soljae _held) and the scene plays by itself. Any touch, key or stick skips to the end at once.
# Seen: j.haruSeen[<scene>] (a new key; old saves simply have none). Lines: only slots (haru_arrival.json "lines");
# with no text in the story layer the scene ends without words. The models are paths in the JSON, swapped there.
class_name HaruArrival
extends Node3D

const DATA := "res://systems/haru/haru_arrival.json"

var cfg: Dictionary = {}
var cast: Cast  # the people standing about (soljae sets it): she never lands on one
var kettle := 0.0  # 0..1: the boiling kettle in the sky (soljae _sound_state → Audio's steam bed and drips)
var scene_id := ""  # the caption this arrival follows (while playing)
var landed := false  # the machine and 하루 stay where they came down (this session)
var age := -1.0  # seconds into the scene; < 0 = not playing
var _living: ShaderMaterial
var _machine := Node3D.new()  # at the landing spot, +Z towards 문길
var _body: Node3D  # the machine model (inside _machine, lifted and wobbled)
var _rider: Node3D  # 하루 seated inside
var _haru := Node3D.new()  # 하루 standing (world space)
var _vents: Array[CPUParticles3D] = []
var _dust := CPUParticles3D.new()
var _spot := Vector3.ZERO
var _me := Vector3.ZERO  # 문길 when it began
var _yaw := 0.0
var _beats: Array[float] = []  # boil, fall, settle, hop, brush, turn, look ends
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _snap := true
var _touched := false
var _cued := {}
var _lines: Array = []
var _solid_added := false
var _wait := 0.0
var _out_eye := Vector3.INF  # the getting-out shot (picked once per arrival)
var _out_look := Vector3.ZERO
var _avoid: Array[Vector3] = []  # the den, fire, spring, people near the last landing (cameras keep away)
var _look_eye := Vector3.INF  # the last shot's camera (picked once per arrival)
var eye_h := 1.43  # her eye height (m), read from the model's head in _build (the model changes; no fixed number)


static func attach(b: BakedScene) -> HaruArrival:
	var h := HaruArrival.new()
	h.name = "하루 등장 (char-future-girl)"
	h.cfg = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	h._living = Cast._living_material(b)
	b.get_parent().add_child(h)
	h._build()
	return h


static func _load(path: String) -> Node3D:
	if ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate() as Node3D
	var doc := GLTFDocument.new()  # an absolute path to a fresh glb (a new version before it is imported)
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_warning("HaruArrival: no model " + path)
		return Node3D.new()
	return doc.generate_scene(st) as Node3D


func _build() -> void:
	add_child(_machine)
	_body = _load(str(cfg.machine))
	_machine.add_child(_body)
	_rider = _load(str(cfg.riding))
	_body.add_child(_rider)
	var still := _body.find_child("*steam_still*", true, false)
	if still:
		(still as Node3D).visible = false  # a parts file: its still puffs give way to the live steam
	add_child(_haru)
	_haru.add_child(_load(str(cfg.model)))
	eye_h = _eye_height(_haru)
	for n: Node3D in [_body, _haru]:
		if _living:
			Cast._dress(n, _living)
	var vs: Dictionary = cfg.machine_steam
	for k: String in ["spout", "chimney"]:
		var marker := _body.find_child("*steam_" + k + "*", true, false) as Node3D
		var v := _steam()
		if marker:
			marker.add_child(v)
		else:
			_body.add_child(v)
			v.position = Vector3(vs[k][0], vs[k][1], vs[k][2])
		_vents.append(v)
	_dust = _puffs(28, 0.9, Color(0.86, 0.82, 0.74, 0.55), 0.5)
	_dust.explosiveness = 0.9
	_dust.one_shot = true
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_dust.emission_ring_axis = Vector3.UP
	_dust.emission_ring_radius = 0.7
	_dust.emission_ring_inner_radius = 0.4
	_dust.emission_ring_height = 0.05
	_dust.direction = Vector3(0, 0.3, 0)
	_dust.spread = 80.0
	_dust.initial_velocity_min = 0.8
	_dust.initial_velocity_max = 1.6
	_dust.gravity = Vector3(0, -0.4, 0)
	_machine.add_child(_dust)
	visible = false


## The eye line from the model: a part named *head* (a parts file) → a little under its middle (hair above, chin
## below); one mesh → 0.225 m under the top of the hair (1.653 − 1.428, char-future-girl README).
static func _eye_height(root: Node3D) -> float:
	var head := AABB()
	var all := AABB()
	var got := false
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var box := root.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		all = box if not got else all.merge(box)
		got = true
		if str(mi.name).to_lower().contains("head"):
			head = box
	if head.size.y > 0.05:
		return head.position.y + head.size.y * 0.42
	return all.end.y - 0.225 if got else 1.43  # the head is the same size whatever the neck


## The game's kettle steam (BrewStage._setup_steam: the same soft puff), larger for a machine's vent.
func _steam() -> CPUParticles3D:
	var c := _puffs(26, 1.5, Color(1, 1, 1, 0.9), 0.34)
	c.direction = Vector3.UP
	c.spread = 14.0
	c.gravity = Vector3(0, 0.35, 0)
	c.initial_velocity_min = 0.5
	c.initial_velocity_max = 0.9
	c.scale_amount_min = 0.7
	c.scale_amount_max = 1.6
	return c


func _puffs(amount: int, life: float, col: Color, size: float) -> CPUParticles3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = MakingStage._puff()
	q.material = m
	var c := CPUParticles3D.new()
	c.mesh = q
	c.amount = amount
	c.lifetime = life
	c.color = col
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.2, Color(1, 1, 1, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	c.color_ramp = fade
	c.emitting = false
	return c


## soljae _held: the tour and the narrator wait while it plays.
func busy() -> bool:
	return age >= 0.0


func framing() -> bool:
	return age >= 0.0


## Any press of a button in the HUD (soljae _on_pressed): skip.
func touched() -> void:
	_touched = true


func _input(event: InputEvent) -> void:
	if age > 0.3 and ((event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and not event.echo)):
		_touched = true


## The latest caption in "after" that has been read and 하루 has not followed yet (an old save that already read
## several gets one arrival, the latest, and the earlier ones count as seen).
func _want(narr: Narrative, j: Dictionary) -> String:
	var seen: Dictionary = j.get("haruSeen", {}) if j.get("haruSeen") is Dictionary else {}
	var best := ""
	for id: String in cfg.after:
		if narr.seen.has(id) and not seen.has(id):
			var reading: bool = narr.current == id and (narr.left > 0.0 or Audio.dialogue_busy()) and not narr.reading.get("finished", false)
			best = "" if reading else id
	return best


## Per frame. blocked: something else holds the screen (a talk, a making, tea, a duel, not in play).
func update(dt: float, p: Player, j: Dictionary, narr: Narrative, blocked: bool) -> void:
	if age < 0.0:
		_idle(dt, p)
		_wait -= dt
		if blocked or _wait > 0.0 or p.ground < 0 or p.glide or p.swim or p.climb or absf(p.vy) > 0.5:
			return
		var foes: Array = j.get("foes", []) if j.get("foes") is Array else []
		if p.ground < foes.size() and foes[p.ground] is Dictionary and (foes[p.ground] as Dictionary).get("active", false):
			return
		var id := _want(narr, j)
		if id == "":
			return
		var at: Variant = _pick(p)
		if at == null:
			_wait = 0.5  # no clear ground here: try again as he moves
			return
		_begin(id, at, p)
		return
	age += dt
	if _touched or GameInput.move_vector().length() > 0.3:
		age = _beats[6]  # skip: everything where it ends
	_play(p)
	if age >= _beats[6]:
		_end(j)


func _begin(id: String, at: Vector3, p: Player) -> void:
	scene_id = id
	_spot = at
	_me = Vector3(p.x, p.y, p.z)
	_yaw = atan2(_me.x - at.x, _me.z - at.z)  # the machine's front towards him
	p.heading = atan2(at.x - _me.x, at.z - _me.z)  # he turns to where the sound comes from
	var b: Dictionary = cfg.beats
	_beats.clear()
	var e := 0.0
	for k: String in ["boil", "fall", "settle", "hop", "brush", "turn", "look"]:
		e += float(b[k])
		_beats.append(e)
	_machine.global_transform = Transform3D(Basis(Vector3.UP, _yaw).scaled(Vector3.ONE * float(b.get("machine_size", 1.0))), at)
	_rider.visible = true
	_haru.visible = false
	visible = true
	landed = false
	age = 0.0
	_snap = true
	_look_eye = Vector3.INF
	_out_eye = Vector3.INF
	_touched = false
	_cued = {}
	_lines = []
	for v in _vents:
		v.emitting = true


## Where it all is at `age`.
func _play(p: Player) -> void:
	var b := _beats
	var drop := float(cfg.beats.drop_height)
	var side := Basis(Vector3.UP, _yaw)
	# the machine: high and small over the trees, then down with a wobble, a bounce, still
	var lift := Vector3.ZERO
	var tilt := Vector3.ZERO
	var squash := 1.0
	if age < b[1]:
		var u := clampf((age - b[0]) / (b[1] - b[0]), 0.0, 1.0)
		var k := (1.0 - u)
		lift = Vector3(sin(age * 2.1) * 1.4 * k * k, drop * k * k + sin(age * 9.0) * 0.12 * k, cos(age * 1.7) * 1.0 * k * k)
		tilt = Vector3(cos(age * 5.3) * 0.2 * (0.3 + k), 0.0, sin(age * 7.1) * 0.28 * (0.3 + k))
		kettle = minf(1.0, age / maxf(0.1, b[0]))
	else:
		var v := clampf((age - b[1]) / (b[2] - b[1]), 0.0, 1.0)
		lift.y = absf(sin(v * TAU)) * 0.14 * (1.0 - v)
		tilt.z = sin(v * TAU * 1.5) * 0.08 * (1.0 - v)
		squash = 1.0 - 0.1 * sin(minf(1.0, v * 3.0) * PI) * (1.0 - v)
		kettle = maxf(0.0, 1.0 - (age - b[1]) / 1.6)
		_cue("land", 0.9)
		if not _cued.has("dust"):
			_cued.dust = true
			_dust.restart()
			_dust.emitting = true
	_body.position = side.inverse() * lift
	_body.rotation = tilt
	_body.scale = Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash))
	var strong := 1.0 if age < b[2] else clampf(1.0 - (age - b[2]) / 3.0, 0.25, 1.0)
	for v in _vents:
		v.color.a = 0.9 * strong
	# 하루: seated until the lid, then a hop out over the rim, a brush-off, a look at him, a look at the camera
	var face_me := atan2(_me.x - _haru.global_position.x, _me.z - _haru.global_position.z)
	var so: Array = cfg.step_out
	var out := _machine.global_transform * Vector3(so[0], so[1], so[2])
	var ri: Array = cfg.rim
	var rim := _machine.global_transform * Vector3(ri[0], ri[1], ri[2])
	var outward := atan2(out.x - _spot.x, out.z - _spot.z)  # away from the machine, the side she steps out on (not under the spout)
	var to_him := atan2(_me.x - out.x, _me.z - out.z)
	var half := lerp_angle(outward, to_him, 0.55)  # hop and brush-off turned most of the way to him and the camera (no long back view)
	if age >= b[2]:
		_cue("lid", 1.0)
		_rider.visible = false
		_haru.visible = true
		var w := clampf((age - b[2]) / (b[3] - b[2]), 0.0, 1.0)
		var pos := rim.lerp(out, w)
		pos.y += sin(w * PI) * 0.45
		var yaw := lerp_angle(outward, half, smoothstep(0.0, 0.7, w))
		var rz := 0.0
		var sq := 1.0
		if age >= b[3]:
			_cue("step", 0.6)
			var r := clampf((age - b[3]) / (b[4] - b[3]), 0.0, 1.0)
			rz = sin(r * TAU * 3.0) * 0.07 * sin(r * PI)  # a quick brush-off: the skirt and sleeves shaken
			sq = 1.0 - 0.025 * absf(sin(r * TAU * 3.0)) * sin(r * PI)
			if r > 0.2 and not _cued.has("brush"):
				_cued.brush = true
				Audio._play("step_grass", 0.7)
		if age >= b[4]:
			var tw := smoothstep(b[4], b[5], age)
			yaw = lerp_angle(half, face_me, tw)
		if age >= b[5]:
			var cam_yaw := atan2(_eye.x - pos.x, _eye.z - pos.z)
			yaw = lerp_angle(face_me, cam_yaw, smoothstep(b[5], b[5] + 0.6, age))
			_show_look()
		_haru.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, rz).scaled(Vector3(1.0, sq, 1.0)), pos)
	if age >= b[1] and not _solid_added:  # he walks round it from now on
		_solid_added = true
		p.solids.append({"x": _spot.x, "z": _spot.z, "c": cos(_yaw), "s": sin(_yaw), "w": 0.75, "d": 0.75, "bottom": _spot.y - 0.2, "top": _spot.y + 1.4})


func _cue(k: String, gain: float) -> void:
	if _cued.has(k):
		return
	_cued[k] = true
	Audio._play("land" if k == "step" else k, gain)


func _show_look() -> void:
	if _cued.has("look"):
		return
	_cued.look = true
	var slot: Dictionary = (cfg.lines as Dictionary).get(scene_id, {})
	var id := str(slot.get("look", ""))
	var text := StoryLive.t(id, "") if id != "" else ""
	if text != "":
		Hud.put("toast", "text", text)  # ponytail: a slot only; the owner decides how a fourth-wall line shows


func _end(j: Dictionary) -> void:
	if not j.get("haruSeen") is Dictionary:
		j.haruSeen = {}
	for id: String in cfg.after:  # this one and every earlier one
		j.haruSeen[id] = true
		if id == scene_id:
			break
	var slot: Dictionary = (cfg.lines as Dictionary).get(scene_id, {})
	for id: String in slot.get("talk", []):
		var text := StoryLive.t(id, "")
		if text != "":
			var cut := text.find("　")
			_lines.append([text.substr(0, cut), text.substr(cut + 1)] if cut > 0 and cut <= 14 else [str(cfg.speaker), text])
	if _cued.has("look"):
		Hud.put("toast", "text", "")
	age = -1.0
	kettle = 0.0
	landed = true
	_rider.visible = false
	_haru.visible = true
	_body.position = Vector3.ZERO
	_body.rotation = Vector3.ZERO
	_body.scale = Vector3.ONE


## The getting-out camera: in front of her (towards him), turned to the side; of the turns, the one farthest from the den,
## the fire, the spring and the people (a wolf lying at its den once filled the frame), clear of the machine.
func _side_eye(out: Vector3, away: Vector3, to_me: Vector3, dist: float) -> Vector3:
	var side := signf(to_me.cross(Vector3.UP).dot(away))
	var best := out + (away * 0.75 + to_me).normalized() * dist
	var best_d := -INF
	for turn: float in [0.65, 0.35, 1.0, -0.35, -0.65]:
		var e := out + to_me.rotated(Vector3.UP, -turn * side) * dist
		if Vector2(e.x - _spot.x, e.z - _spot.z).length() < 1.6:
			continue
		var d := INF
		for v: Vector3 in _avoid:
			d = minf(d, minf(Vector2(v.x - e.x, v.z - e.z).length(), _seg(v, out, e) + 0.5))
		if d > best_d + 0.3:
			best_d = d
			best = e
	return best


## soljae _making_seat: the fox waits at his side away from the cameras (never in front of the lens) while she comes.
func fox_seat() -> Dictionary:
	var to := Vector3(_spot.x - _me.x, 0.0, _spot.z - _me.z).normalized()
	var sv := to.cross(Vector3.UP)
	var s := _me - sv * 1.1 - to * 0.4
	return {"x": s.x, "z": s.z, "yaw": atan2(to.x, to.z)}


## The lines to open as a talk once it ends (soljae), [] with none written yet.
func take_lines() -> Array:
	var l := _lines
	_lines = []
	return l


## soljae _talk_at for a talk with her.
func spot() -> Dictionary:
	var at := _haru.global_position
	return {"x": at.x, "z": at.z, "face": at.y + eye_h, "angle": _haru.rotation.y}


## After: she stands by the machine, turns to him when he comes near, breathes; a thin steam.
func _idle(dt: float, p: Player) -> void:
	if not landed:
		return
	for v in _vents:
		v.color.a = 0.25
	var at := _haru.global_position
	var d := Vector2(p.x - at.x, p.z - at.z)
	if d.length() < 4.0 and d.length() > 0.01:
		var want := atan2(d.x, d.y)
		var b := _haru.global_transform.basis
		var yaw := b.get_euler().y
		yaw += wrapf(want - yaw, -PI, PI) * (1.0 - exp(-3.0 * dt))
		_haru.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)


## The camera: from behind him up at the sky, over his shoulder to the machine and her, then her face (she looks at it).
func camera(cam: Camera3D, aspect: float) -> void:
	var b := _beats
	var far := 1.25 if aspect < 0.8 else 1.0
	var to := Vector3(_spot.x - _me.x, 0.0, _spot.z - _me.z).normalized()
	var sv := to.cross(Vector3.UP)
	var eye: Vector3
	var look: Vector3
	var hp := _haru.global_position
	if age < b[1]:
		eye = _me - to * 3.0 * far + sv * 0.9 + Vector3.UP * 1.3
		look = _body.global_position + Vector3.UP * 0.5
	elif age >= b[2] and age < b[5]:  # she gets out: from in front and to the side of her, the machine behind
		if _out_eye == Vector3.INF:
			var so: Array = cfg.step_out
			var out := _machine.global_transform * Vector3(so[0], so[1], so[2])
			var away := Vector3(out.x - _spot.x, 0.0, out.z - _spot.z).normalized()
			var to_me := Vector3(_me.x - out.x, 0.0, _me.z - out.z).normalized()
			_out_eye = _side_eye(out, away, to_me, 3.0 * far) + Vector3.UP * (eye_h * 0.8)
			_out_look = out.lerp(_spot, 0.2) + Vector3.UP * (eye_h * 0.62)
			_snap = true
		eye = _out_eye
		look = _out_look
	elif age < b[5]:
		eye = _me - to * 1.6 * far + sv * 2.3 + Vector3.UP * (eye_h + 0.8)  # well to his side and above: his head stays low, clear of her
		look = (hp if _haru.visible else _spot).lerp(_spot, 0.35) + Vector3.UP * eye_h * 0.63
	else:  # in front of her on her open side (away from the machine, clear of him and of what stands there)
		if _look_eye == Vector3.INF:
			_look_eye = _clear_eye(hp, far)
			_snap = true
		eye = _look_eye + Vector3.UP * (eye_h + 0.07)
		look = hp + Vector3.UP * (eye_h - 0.18)
	var k := 1.0 if _snap else 1.0 - exp(-4.5 * get_process_delta_time())
	_snap = false
	_eye = _eye.lerp(eye, k)
	_look = _look.lerp(look, k)
	cam.global_position = _eye
	cam.look_at(_look, Vector3.UP)


## Where the last shot stands: between her and him, 1.4 m from her (nothing else fits between), turned a little to her
## open side (away from the machine) so his head stays behind the lens. A cut, not a glide (a glide passes his head).
func _clear_eye(hp: Vector3, far: float) -> Vector3:
	var to_me := Vector3(_me.x - hp.x, 0.0, _me.z - hp.z).normalized()
	var away := Vector3(hp.x - _spot.x, 0.0, hp.z - _spot.z).normalized()
	var side := signf(to_me.cross(Vector3.UP).dot(away))
	return hp + to_me.rotated(Vector3.UP, -0.45 * side) * 1.4 * far


## A landing spot near him: on the island, level, clear of the fire, spring, den, people, the 평상 and the tour's ways.
func _pick(p: Player) -> Variant:
	var c: Dictionary = cfg.place
	Tour.load_world()
	var i := p.ground
	var places: Array = Tour.world.places
	var pl: Dictionary = places[i] if i < places.size() else {}
	var avoid: Array[Vector3] = []
	var keys: Dictionary = {}
	for k: String in ["fire", "spring", "den", "resident", "witness"]:
		if pl.get(k) is Dictionary:
			var a: Dictionary = pl[k]
			keys[k] = Vector3(float(a.x), float(a.get("y", p.y)), float(a.z))
			avoid.append(keys[k])
	if cast:
		for q: Dictionary in cast.people:
			avoid.append(q.at)
	if i == RestSpots.ISLAND:
		avoid.append(RestSpots.seat())
	_avoid = avoid
	var me := Vector3(p.x, p.y, p.z)
	var ways: Array = []
	for pair: Array in [["fire", "spring"], ["fire", "den"], ["spring", "den"]]:
		if keys.has(pair[0]) and keys.has(pair[1]):
			ways.append([keys[pair[0]], keys[pair[1]]])
	if keys.has("fire"):
		ways.append([me, keys.fire])
	var homes: Variant = Tour.world.get("homes")
	if homes is Dictionary:  # the tour's walks to the houses (world homes[].road)
		for h: Variant in (homes as Dictionary).values():
			if h is Dictionary and int((h as Dictionary).get("i", -1)) == i and (h as Dictionary).get("road") is Array:
				var road: Array = h.road
				for r in range(1, road.size()):
					ways.append([Vector3(float(road[r - 1].x), p.y, float(road[r - 1].z)), Vector3(float(road[r].x), p.y, float(road[r].z))])
	var best: Variant = null
	var best_score := -INF
	for ri in 3:
		var r := lerpf(float(c.near), float(c.far), ri / 2.0)
		for k in 24:
			var a := p.heading + k * TAU / 24.0
			var q := me + Vector3(sin(a) * r, 0.0, cos(a) * r)
			if Terrain.gap(i, q.x, q.z) > -float(c.edge):
				continue
			q.y = Terrain.height(i, q.x, q.z)
			if absf(q.y - p.y) > 1.2:
				continue
			var level := true
			for o: Vector2 in [Vector2(0.9, 0), Vector2(-0.9, 0), Vector2(0, 0.9), Vector2(0, -0.9)]:
				if absf(Terrain.height(i, q.x + o.x, q.z + o.y) - q.y) > float(c.slope):
					level = false
			if not level:
				continue
			var clear := INF
			for v in avoid:
				if absf(v.y - q.y) < 3.0:
					clear = minf(clear, Vector2(v.x - q.x, v.z - q.z).length())
			if clear < float(c.clear):
				continue
			var on_way := false
			for w: Array in ways:
				if _seg(q, w[0], w[1]) < float(c.path_clear):
					on_way = true
			if on_way:
				continue
			var hit := false
			for s: Dictionary in p.solids:
				if Vector2(float(s.x) - q.x, float(s.z) - q.z).length() < Vector2(float(s.w), float(s.d)).length() + 1.3:
					hit = true
					break
			if hit:
				continue
			var score := cos(a - p.heading) * 1.5 - absf(r - float(c.near) - 1.0) * 0.4 + minf(clear, 6.0) * 0.2
			if score > best_score:
				best_score = score
				best = q
	return best


static func _seg(q: Vector3, a: Vector3, b: Vector3) -> float:
	var p := Vector2(q.x, q.z)
	var u := Vector2(a.x, a.z)
	var v := Vector2(b.x, b.z)
	var d := v - u
	var t := clampf((p - u).dot(d) / maxf(0.0001, d.length_squared()), 0.0, 1.0)
	return p.distance_to(u + d * t)
