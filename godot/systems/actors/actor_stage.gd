# New (actor-studio, 2027-01-02): no original function. The 인물관's stage, inside the running game.
class_name ActorStage
extends Node
## The studio (live/studio.html 인물관) opens it through window.mgActors.cmd; the game underneath stops
## (soljae._process and _unhandled_input return at once while `active`): no tour step, no clock, no save,
## the player and the save untouched. The actor is posed by the game's own functions (HeroRig.update and
## express, HeroParts, MungilTail; VistaTea.kettle_pose) with ActorFix's layer, the stage's draft first.
## Why inside the game and not a second engine: bundles/actor-studio/REPORT.md (iPhone memory, first frame).
##   cmd  {seq, open, actor, state, mood, rate, paused, step, view, zoom, sel, dots, draft}
##   out  {seq, open, actor, state, t, sel, pick, dots: {joint: [x, y] 0..1 of the canvas}, base: [x, y, z]}

const AT := Vector3(0.0, 140.0, 200.0)  # the 도감's sky spot over 솔재 (tools/gallery_shots.gd STAGE)
const PAPER := Color("e6dfd0")
const INK := Color("2a2420")
const GOLD := Color("d9a441")
const SHARP := 3.0  # the stage is small: render it at up to the screen's own density (the game caps at Look.PIXEL_RATIO_CAP)
const FAR := 40.0  # nothing past the paper cove is drawn
const PICK_PX := 30.0  # a tap this near a joint's dot (canvas px) picks it
const FIT := {"hero": [0.8, 4.4], "kettle": [0.4, 1.9]}  # [look-at height, distance] per rig

var game: Node
var active := false
var actor := ""
var state := ""
var mood := ""
var rate := 1.0
var paused := false
var sel := ""
var show_dots := true
var t := 0.0
var yaw := 0.5
var pitch := 0.1
var zoom := 1.0
var _seq := -1
var _step := 0
var _view := ""
var _pick := 0
var _cmd := ""
var _kept := {}  # what the stage borrowed: camera, hero, HUD layers
var _nodes: Dictionary = {}  # joint key -> node of the actor on the stage
var _dots: Dictionary = {}   # joint key -> dot (a fixed-size billboard)
var _world := Node3D.new()  # everything drawn, in the game's 3D world (this node stays outside it for the input)
var _set: Node3D      # the paper floor and backdrop
var _kettle_set: Node3D
var _kettle: Node3D
var _steam: CPUParticles3D
var _stream: MeshInstance3D
var _cup: Node3D
var _p := Player.new()  # a still player for MungilTail (the game's own player is left alone)
var _drag := Vector2.INF
var _moved := 0.0
var _touch: Dictionary = {}
var _pinch := 0.0
var _out_age := 0.0
var _bones: MeshInstance3D  # thin lines joint to parent joint (the definition's "parent"), drawn over the actor
var _last := {}  # the last command's sel and zoom: a tap or a pinch on the canvas holds until the studio changes them


static func attach(g: Node) -> ActorStage:
	var s := ActorStage.new()
	s.name = "인물관 무대 (actor-studio)"
	s.game = g
	s.process_priority = 1000  # after the game's own nodes
	s._world.name = "인물관 무대"
	(g.baked as Node).add_child(s._world)
	g.add_child(s)  # outside the world's SubViewport: the canvas's touches and clicks reach it
	if OS.has_feature("web"):
		ActorFix.pose("", "")  # starts mgActors
		JavaScriptBridge.eval("mgActors.defs=%s" % JSON.stringify(JSON.stringify(ActorFix.defs())), true)
	return s


func _ready() -> void:
	_set = Node3D.new()
	_set.visible = false
	_world.add_child(_set)
	var cove := MeshInstance3D.new()  # a photographer's paper sweep: floor, a soft curve, the wall behind, all round
	cove.mesh = _cove()
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.vertex_color_use_as_albedo = true
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.disable_fog = true
	cove.material_override = cm
	cove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set.add_child(cove)
	var shade := MeshInstance3D.new()  # the contact shadow under whoever stands there
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	q.orientation = PlaneMesh.FACE_Y
	shade.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _soft(64, 0.0, 1.0)
	sm.albedo_color = Color(0.2, 0.16, 0.12, 0.42)
	sm.disable_fog = true
	shade.material_override = sm
	shade.position = Vector3(0, 0.003, 0)
	shade.name = "shade"
	_set.add_child(shade)
	_set.global_position = AT


## The sweep, turned round the stage's centre: floor to FLOOR m, a quarter round of CURVE m, a wall up to TOP m.
## Colour by height and reach: a lighter pool under the actor, the paper a little deeper towards the wall's top.
const FLOOR := 4.0
const CURVE := 1.8
const TOP := 10.0
func _cove() -> ArrayMesh:
	var prof: Array[Vector2] = []  # (radius, height)
	for i in 9:
		prof.append(Vector2(FLOOR * i / 8.0, 0.0))
	for i in range(1, 13):
		var a := PI * 0.5 * i / 12.0
		prof.append(Vector2(FLOOR + CURVE * sin(a), CURVE * (1.0 - cos(a))))
	for i in range(1, 7):
		prof.append(Vector2(FLOOR + CURVE, CURVE + (TOP - CURVE) * i / 6.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 72
	var col := func(p: Vector2) -> Color:
		var pool := 1.0 - smoothstep(0.0, FLOOR + CURVE, p.x)  # 1 under the actor, 0 at the wall
		var up := smoothstep(CURVE, TOP, p.y)
		return PAPER.lightened(0.05 * pool).darkened(0.03 + 0.1 * up)
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		for i in prof.size() - 1:
			var q := [prof[i], prof[i + 1]]
			var v := [Vector3(sin(a0) * q[0].x, q[0].y, cos(a0) * q[0].x), Vector3(sin(a1) * q[0].x, q[0].y, cos(a1) * q[0].x),
				Vector3(sin(a1) * q[1].x, q[1].y, cos(a1) * q[1].x), Vector3(sin(a0) * q[1].x, q[1].y, cos(a0) * q[1].x)]
			var c := [col.call(q[0]), col.call(q[0]), col.call(q[1]), col.call(q[1])]
			for t: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(c[t])
				st.add_vertex(v[t])
	return st.commit()


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.disable_fog = true
	return m


## A round soft spot (the contact shadow, the dots): alpha from `inner` (solid) out to `outer` (gone).
static func _soft(n: int, inner: float, outer: float, ring := -1.0) -> ImageTexture:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)
			var a := 1.0 - smoothstep(inner, outer, r)
			var c := Color(1, 1, 1, a)
			if ring > 0.0 and r > ring:  # a dark ring round a light dot: it reads on the paper and on the ink robe
				c = Color(0.1, 0.08, 0.06, a)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# --- the studio's commands --------------------------------------------------------

var _idle := 0.0


func _process(dt: float) -> void:
	_idle += dt
	if OS.has_feature("web") and (active or _idle >= 0.25):  # closed: a look four times a second is enough
		_idle = 0.0
		var c := str(JavaScriptBridge.eval("(window.mgActors && mgActors.cmd) || ''", true))
		if c != _cmd and c.begins_with("{"):
			_cmd = c
			var d: Variant = JSON.parse_string(c)
			if d is Dictionary:
				command(d)
	if not active:
		return
	step(dt)
	_out_age += dt
	if OS.has_feature("web") and _out_age >= 1.0 / 30.0:
		_out_age = 0.0
		JavaScriptBridge.eval("mgActors.out=%s" % JSON.stringify(JSON.stringify(report())), true)


## One command from the studio (also tools/actor_stage_shots.gd).
func command(d: Dictionary) -> void:
	var seq := int(d.get("seq", 0))
	if seq == _seq:
		return
	_seq = seq
	if not bool(d.get("open", false)):
		close()
		return
	var who := str(d.get("actor", "mungil"))
	if ActorFix.def(who).is_empty():
		return
	if not active or who != actor:
		open(who)
	state = str(d.get("state", state))
	mood = str(d.get("mood", ""))
	rate = clampf(float(d.get("rate", 1.0)), 0.0, 2.0)
	paused = bool(d.get("paused", false))
	for k: String in ["zoom", "sel"]:  # a new value from the studio (not the echo of one the canvas set)
		if d.has(k) and str(d[k]) != str(_last.get(k, "")):
			_last[k] = d[k]
			if k == "zoom":
				zoom = clampf(float(d.zoom), 0.35, 3.0)
			else:
				sel = str(d.sel)
	show_dots = bool(d.get("dots", true))
	if int(d.get("step", 0)) != _step:
		_step = int(d.get("step", 0))
		_advance(1.0 / 30.0)  # 한 장씩: one frame of a 30 fps film
	var v := str(d.get("view", ""))
	if v != _view:
		_view = v
		var base := v.get_slice("#", 0)
		if base in ["front", "side", "back", "three"]:
			yaw = {"front": 0.0, "side": PI / 2.0, "back": PI, "three": 0.5}[base]
			pitch = 0.1
	if d.has("turn") and d.turn is Array and (d.turn as Array).size() == 2:
		yaw = float(d.turn[0])
		pitch = float(d.turn[1])
	ActorFix.set_draft(actor, d.get("draft"))


func open(who: String) -> void:
	if active:
		_leave()
	_last = {}
	actor = who
	active = true
	t = 0.0
	var def := ActorFix.def(who)
	state = str((def.states as Array)[0].id) if (def.get("states", []) as Array).size() > 0 else ""
	var cam: Camera3D = game.cam
	_kept = {"cam": cam.global_transform, "fov": cam.fov, "near": cam.near, "far": cam.far, "layers": []}
	for k: Node in game.find_children("*", "CanvasLayer", true, false):
		if (k as CanvasLayer).layer >= 1 and (k as CanvasLayer).visible:  # the touch HUD (the web draws its HUD in the page)
			(k as CanvasLayer).visible = false
			(_kept.layers as Array).append(k)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(() => { const u = document.getElementById('mgUi'); if (u) u.style.visibility = 'hidden' })()", true)
	_set.visible = true
	if str(def.rig) == "hero":
		var hero: Node3D = game.hero
		_kept.hero = hero.global_transform
		_kept.hero_visible = hero.visible
		hero.visible = true
		var rig: HeroRig = game.rig
		_nodes = ActorFix.bind(who, rig.joint)
	elif str(def.rig) == "kettle":
		_make_kettle()
		_nodes = {"body": _kettle, "bail": _kettle.find_child("kettle_bail", true, false)}
	_make_dots(def)
	cam.fov = 30.0
	cam.near = 0.05
	cam.far = FAR
	_kept.ratio = game.view.pixel_ratio
	game.view.pixel_ratio = minf(get_tree().root.content_scale_factor, SHARP)
	game.view._resize()
	step(0.0)


func close() -> void:
	if active:
		_leave()
	active = false
	actor = ""
	if OS.has_feature("web"):
		JavaScriptBridge.eval("mgActors.out=%s" % JSON.stringify(JSON.stringify({"seq": _seq, "open": false})), true)


func _leave() -> void:
	ActorFix.set_draft(actor, null)
	var cam: Camera3D = game.cam
	cam.global_transform = _kept.get("cam", cam.global_transform)
	cam.fov = float(_kept.get("fov", cam.fov))
	cam.near = float(_kept.get("near", cam.near))
	cam.far = float(_kept.get("far", cam.far))
	if _kept.has("ratio"):
		game.view.pixel_ratio = float(_kept.ratio)
		game.view._resize()
	for k: CanvasLayer in _kept.get("layers", []):
		k.visible = true
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(() => { const u = document.getElementById('mgUi'); if (u) u.style.visibility = '' })()", true)
	if _kept.has("hero"):
		var hero: Node3D = game.hero
		hero.global_transform = _kept.hero
		hero.visible = bool(_kept.hero_visible)
	if _kettle_set:
		_kettle_set.queue_free()
		_kettle_set = null
	for k: String in _dots:
		(_dots[k] as Node).queue_free()
	_dots.clear()
	_nodes.clear()
	if _bones:
		(_bones.mesh as ImmediateMesh).clear_surfaces()
	_set.visible = false
	_kept = {}


func _make_kettle() -> void:
	_kettle_set = Node3D.new()
	_world.add_child(_kettle_set)
	_kettle_set.global_position = AT
	TeaTools.make("brazier", _kettle_set, Vector3.ZERO, Vector3(0, PI, 0))  # as at the 찻자리 (VistaTea._ready), the fire window to the camera
	var ember := MeshInstance3D.new()
	ember.mesh = WaterDraw._cyl(0.07, 0.07, 0.01, 10)
	ember.material_override = _flat(Color(0.95, 0.45, 0.2))
	ember.position = Vector3(0, 0.265, 0)
	_kettle_set.add_child(ember)
	_kettle = Node3D.new()
	_kettle.position = Vector3(0, 0.39, 0)
	_kettle_set.add_child(_kettle)
	TeaTools.make("kettle", _kettle)
	_steam = VistaTea.make_steam()
	_kettle.add_child(_steam)
	_cup = Node3D.new()
	_cup.position = Vector3(-0.46, 0.0, 0.0)  # under the spout when it pours (-X), on the floor
	_kettle_set.add_child(_cup)
	TeaTools.make("crack_bowl", _cup)
	_stream = MeshInstance3D.new()
	_stream.mesh = WaterDraw._cyl(0.008, 0.006, 1.0, 8)
	_stream.material_override = WaterDraw.water_mat(Color(0.7, 0.72, 0.4), false)
	_stream.visible = false
	_kettle_set.add_child(_stream)


func _make_dots(def: Dictionary) -> void:
	var tex := _soft(48, 0.62, 0.72, 0.5)
	for k: String in _nodes:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.fixed_size = true
		m.no_depth_test = true
		m.disable_fog = true
		m.render_priority = 100
		m.albedo_texture = tex
		var q := QuadMesh.new()
		q.size = Vector2(0.034, 0.034)
		var dot := MeshInstance3D.new()
		dot.mesh = q
		dot.material_override = m
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.name = "dot " + str((def.joints[k] as Dictionary).name)
		_world.add_child(dot)
		_dots[k] = dot


# --- the actor, posed by the game's own functions ---------------------------------------

func _advance(d: float) -> void:
	t += d
	_pose(d)


func step(dt: float) -> void:
	if not active:
		return
	_advance(0.0 if paused else dt * rate)
	if paused:
		_face(dt)
	_camera()
	_place_dots()
	var day := NightPlay.day()
	if day:
		day.apply(game.view, (game.cam as Camera3D).global_position, AT, (game.player as Player).ground)


func _state_def() -> Dictionary:
	for s: Dictionary in ActorFix.def(actor).get("states", []):
		if str(s.id) == state:
			return s
	return {"id": state}


func _pose(d: float) -> void:
	var def := ActorFix.def(actor)
	var sd := _state_def()
	if str(def.rig) == "hero":
		var hero: Node3D = game.hero
		hero.global_position = AT
		hero.rotation = Vector3.ZERO
		var j: Dictionary = (sd.get("j", {}) as Dictionary).duplicate()
		var tm: Variant = sd.get("timer")
		if tm is Array and (tm as Array).size() == 3:  # a move that runs on a countdown (베기, 피하기, 달래기): again and again
			j[str(tm[0])] = maxf(0.0, float(tm[1]) - fmod(t, float(tm[2])))
		var real := str(sd.get("state", sd.id))
		var rig: HeroRig = game.rig
		rig.unarmed = false
		rig.update(t, d, real, j)
		_face(d)
		(game.hero_parts as HeroParts).update(real)
		_p.ground = -1 if real in ["glide", "dive"] else 0
		_p.glide = real == "glide"
		_p.vx = float(j.get("speed", 0.0))
		if game.tail:
			(game.tail as MungilTail).update(t, maxf(d, 1e-4), _p)
	elif str(def.rig) == "kettle" and _kettle:
		VistaTea.kettle_pose(_kettle, _steam, state, d if d > 0.0 else 0.0)
		var lip := _kettle.global_transform * VistaTea.SPOUT
		var into := _cup.global_position + Vector3(0, 0.03, 0)
		_stream.visible = state == "pour" and _kettle.rotation.z > 0.5
		if _stream.visible:
			VistaTea.pour_stream(_stream, lip, into)


func _face(d: float) -> void:
	if str(ActorFix.def(actor).get("rig", "")) == "hero":
		(game.rig as HeroRig).express(mood, 0.0, maxf(d, 1.0 / 60.0))


func _center() -> Vector3:
	var f: Array = FIT.get(str(ActorFix.def(actor).get("rig", "")), [0.8, 3.0])
	return AT + Vector3(0, float(f[0]) * _height(), 0)


func _height() -> float:
	var hero: Node3D = game.hero
	return hero.scale.y if str(ActorFix.def(actor).get("rig", "")) == "hero" else 1.0


func _camera() -> void:
	var cam: Camera3D = game.cam
	var f: Array = FIT.get(str(ActorFix.def(actor).get("rig", "")), [0.8, 3.0])
	var dist := float(f[1]) * _height() / zoom
	var c := _center()
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), c + dir * dist)


func _dot_at(k: String) -> Vector3:
	var n: Node3D = _nodes[k]
	var jd: Dictionary = (ActorFix.def(actor).joints as Dictionary).get(k, {})
	match str(jd.get("dot", "")):
		"floor":
			return Vector3(n.global_position.x, AT.y, n.global_position.z)
		"mesh":
			var box := AABB()
			var first := true
			for c: Node in [n] + n.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).mesh and c.name != &"toon hull":
					var b := (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
					box = b if first else box.merge(b)
					first = false
			if not first:
				return box.get_center()
	var off: Variant = jd.get("dot_at")
	if off is Array:
		return n.global_transform * Vector3(float(off[0]), float(off[1]), float(off[2]))
	return n.global_position


func _place_dots() -> void:
	if _bones == null:
		_bones = MeshInstance3D.new()
		_bones.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.disable_fog = true
		m.render_priority = 99
		_bones.material_override = m
		_bones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world.add_child(_bones)
	var im := _bones.mesh as ImmediateMesh
	im.clear_surfaces()
	_bones.visible = show_dots and not _dots.is_empty()
	if _bones.visible:
		var joints: Dictionary = ActorFix.def(actor).get("joints", {})
		var any := false
		for k: String in _dots:
			var par := str((joints.get(k, {}) as Dictionary).get("parent", ""))
			if not _dots.has(par):
				continue
			if not any:
				im.surface_begin(Mesh.PRIMITIVE_LINES)
				any = true
			var c := Color(1, 1, 1, 0.55) if k != sel and par != sel else Color(GOLD, 0.9)
			im.surface_set_color(c)
			im.surface_add_vertex(_dot_at(par))
			im.surface_set_color(c)
			im.surface_add_vertex(_dot_at(k))
		if any:
			im.surface_end()
	for k: String in _dots:
		var dot: MeshInstance3D = _dots[k]
		dot.visible = show_dots
		if not show_dots:
			continue
		dot.global_position = _dot_at(k)
		var on := k == sel
		var m := dot.material_override as StandardMaterial3D
		m.albedo_color = GOLD if on else Color(1, 1, 1, 0.92)
		(dot.mesh as QuadMesh).size = Vector2.ONE * (0.05 if on else 0.032)


## What the studio shows: the dots on the canvas (0..1), the selected joint's formula angles.
func report() -> Dictionary:
	var cam: Camera3D = game.cam
	var vs := Vector2((game.view as ThreeView).viewport.size)
	var dots := {}
	for k: String in _nodes:
		var w := _dot_at(k)
		if cam.is_position_behind(w):
			continue
		var s := cam.unproject_position(w) / vs
		dots[k] = [snappedf(s.x, 0.0001), snappedf(s.y, 0.0001)]
	var out := {"seq": _seq, "open": active, "actor": actor, "state": state, "t": snappedf(t, 0.001), "sel": sel, "pick": _pick, "dots": dots,
		"yaw": snappedf(yaw, 0.001), "pitch": snappedf(pitch, 0.001), "zoom": snappedf(zoom, 0.001)}
	if _nodes.get(sel) is Node3D:  # the selected joint's angles now (formula + correction), degrees
		var e := (_nodes[sel] as Node3D).rotation * (180.0 / PI)
		out.cur = [snappedf(e.x, 0.1), snappedf(e.y, 0.1), snappedf(e.z, 0.1)]
	return out


# --- touch and mouse: turn round, zoom, tap a joint ---------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if not active:
		return
	get_viewport().set_input_as_handled()
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_WHEEL_UP and b.pressed:
			zoom = clampf(zoom * 1.1, 0.35, 3.0)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN and b.pressed:
			zoom = clampf(zoom / 1.1, 0.35, 3.0)
		elif b.button_index == MOUSE_BUTTON_LEFT:
			_press(b.position, b.pressed)
	elif e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn((e as InputEventMouseMotion).relative)
	elif e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.pressed:
			_touch[st.index] = st.position
		else:
			_touch.erase(st.index)
		_pinch = 0.0
		if _touch.size() <= 1:
			_press(st.position, st.pressed and _touch.size() == 1)
		else:
			_drag = Vector2.INF  # two fingers: a pinch, not a tap
	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		_touch[sd.index] = sd.position
		if _touch.size() >= 2:
			var pts: Array = _touch.values()
			var gap := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			if _pinch > 0.0:
				zoom = clampf(zoom * gap / _pinch, 0.35, 3.0)
			_pinch = gap
		else:
			_turn(sd.relative)
	elif e is InputEventMagnifyGesture:
		zoom = clampf(zoom * (e as InputEventMagnifyGesture).factor, 0.35, 3.0)


func _turn(rel: Vector2) -> void:
	if _drag == Vector2.INF:
		return
	_moved += rel.length()
	yaw -= rel.x * 0.008
	pitch = clampf(pitch + rel.y * 0.006, -0.5, 1.2)


func _press(at: Vector2, down: bool) -> void:
	if down:
		_drag = at
		_moved = 0.0
		return
	if _drag != Vector2.INF and _moved < 8.0:
		var hit := pick(at / get_viewport().get_visible_rect().size)
		if hit != "" or sel != "":
			sel = hit
			_pick += 1
	_drag = Vector2.INF


## The joint whose dot is nearest this point (0..1 of the canvas), within PICK_PX; "" = none.
func pick(at: Vector2) -> String:
	if not show_dots:
		return ""
	var px := get_viewport().get_visible_rect().size
	var best := ""
	var near := PICK_PX
	var dots: Dictionary = report().dots
	for k: String in dots:
		var d := ((Vector2(float(dots[k][0]), float(dots[k][1])) - at) * px).length()
		if d < near:
			near = d
			best = k
	return best
