extends Node
## prologue.js (서막): the walk along the broken bridge, ported line by line.
## State (q.step, q.x, rising, sip, flight), the subtitles and buttons, the
## camera, mark/motes/shadow, and the hero: pose clips, plus wakePose(u) and
## serve(sip) as tables sampled from the original (tools/ref/bake.cjs
## prologuePoses). Not yet: hero.express moods (B4), voice (B8).

# [goal x, title, subtitle, action]
const BEATS := [
	[0.0, "백합교가 끊긴 지 일곱 해", "문길　돌이 무너졌나… 숨 쉴 때마다 갈비뼈가 아파. 누이가 보내 준 찻사발이 왜 여기 있지.", "몸 일으키기"],
	[3.0, "불탄 구호소", "문길　아직도 포성이 들려. 아니, 가만… 여우 귀가 듣는 건 물 끓는 소리야.", "상처 감싸고 차 마시기"],
	[6.0, "되감기는 첫 잔", "문길　분명 다 마셨는데, 잔이 다시 차 있어. 저기… 재 위에 발자국도 하나 늘었어.", "발자국 살피기"],
	[9.0, "아홉 갈래 꼬리 자국", "문길　꼬리 자국 아홉 줄이 여기서 끊겼어. 아버지가 날 내려놓고 가신 걸까. 끝에 흰 종이가 있어.", "접힌 백합 줍기"],
	[11.0, "끊어진 다리", "연이의 글씨　「문길아. 이번엔 밧줄을 놓아. 백합을 펴면 바람이 널 솔재까지 데려다줄 거야.」", "백합 펴기"],
]
const SIP_LINES := ["문길　이 향… 아버지가 밤새 내 곁을 지키며 우리시던 차야.", "문길　손이 더는 안 떨려. 그런데, 빈 잔에…"]

var view := ThreeView.new()
var cam := Camera3D.new()
var baked: BakedScene
var pose: HeroPose
var hero: Node3D
var q := {"version": 1, "step": 0, "x": 0.0}
var rising := 0.0
var sip := 0.0
var flight := 0.0
var age := 0.0
var dir := 0
var walking := false
var automatic := Probe.value("autoplay") == "1"  # main.js tour.running while in the prologue (autoplay-story: --autoplay=1 starts it)
var t := 0.0
var data: Dictionary = {}  # the save being played (SaveStore.read().data)
var _pp: Dictionary
var _shadow: Node3D
var _mark: Node3D
var _motes: Array[Node3D] = []
var _ceramic: Node3D
var _tea: Node3D
var _done := false
var _shown := ""  # the ruinsLine text (main.js speakPrologue reads #ruins p)
var _line: Dictionary = {}


## prologue.js canResume.
static func can_resume(d: Dictionary) -> bool:
	var p: Variant = d.get("prologue")
	if not p is Dictionary or float(d.get("stage", -1)) != 0.0 or float(d.get("home", -1)) != 0.0 or float(p.get("version", 0)) != 1.0:
		return false
	var step: Variant = p.get("step")
	var x: Variant = p.get("x")
	if not (step is float or step is int) or float(step) != floorf(float(step)) or float(step) < 0.0 or int(step) >= BEATS.size():
		return false
	return (x is float or x is int) and is_finite(float(x)) and float(x) >= 0.0 and float(x) <= float(BEATS[int(step)][0])


func _ready() -> void:
	if get_tree().root.get_meta(&"mg_tour", false):  # autoplay-story: the title's ▷ (soljae.gd introTour)
		get_tree().root.remove_meta(&"mg_tour")
		automatic = true
	add_child(view)
	view.pixel_ratio = minf(get_tree().root.content_scale_factor, Look.PIXEL_RATIO_CAP) if not Probe.active else float(Probe.value("ratio", "1"))
	baked = BakedScene.open(Probe.value("bake", "res://baked/prologue.scn"))
	view.viewport.add_child(baked)
	view.viewport.add_child(cam)
	baked.apply_view(cam)
	cam.current = true
	var hud := TouchHud.new()
	hud.controls = false  # the prologue has only its own buttons
	if FileAccess.file_exists("res://build_stamp.txt"):
		hud.stamp = FileAccess.get_file_as_string("res://build_stamp.txt").strip_edges()
	var layer := CanvasLayer.new()
	layer.layer = 1
	layer.add_child(hud)
	add_child(layer)
	_pp = baked.manifest.prologuePoses
	hero = baked.rig_nodes[int(baked.manifest.rigs[0].root)]
	pose = HeroPose.new(baked)
	for i: int in baked.mesh_nodes:
		match str(baked.manifest.meshes[i].geoType):
			"CircleGeometry": _shadow = baked.mesh_nodes[i]
			"OctahedronGeometry": _mark = baked.mesh_nodes[i]
			"LatheGeometry": _ceramic = baked.mesh_nodes[i]
	var mi := baked.mesh_nodes.find_key(_mark) as int
	for k in 80:  # motes: the 80 meshes made right after the mark
		_motes.append(baked.mesh_nodes[mi + 1 + k])
	_tea = baked.mesh_nodes[(baked.mesh_nodes.find_key(_ceramic) as int) + 1]
	t = baked.t0
	Hud.pressed.connect(_on_pressed)
	Hud.held.connect(_on_held)
	var r := SaveStore.read()
	data = r.get("data") if r.get("data") is Dictionary else {}
	var state: Variant = data.get("prologue")
	if state is Dictionary and can_resume(data):
		q = {"version": 1, "step": int(state.step), "x": float(state.x)}
		var s: Variant = state.get("sip")
		sip = float(s) if q.step == 1 and q.x == 3.0 and (s is float or s is int) and float(s) > 0.0 and float(s) < 3.2 else 0.0
	Hud.show_screen("prologue")
	_refresh()
	if Probe.args.has("step"):  # captures: --step=N --sip=S --x=X
		q.step = int(Probe.value("step"))
		q.x = float(Probe.value("x", str(BEATS[q.step][0])))
		sip = float(Probe.value("sip", "0"))
		_refresh()
	if Probe.args.has("shot"):
		Probe.shoot(Probe.value("shot"), int(Probe.value("frames", "10")))


func _goal() -> float:
	return float(BEATS[q.step][0])


func _refresh() -> void:
	var b: Array = BEATS[q.step]
	Hud.put("ruinsHealth", "text", "반요 문길　" + ("부상  2 / 6" if q.step < 2 else "회복  6 / 6"))
	Hud.put("ruinsTitle", "text", "서막　·　" + str(b[1]))
	_shown = StoryLive.swap(str(b[2]))
	Hud.put("ruinsLine", "text", _shown)
	var wide := get_viewport().get_visible_rect().size.x / get_tree().root.content_scale_factor > 600.0
	if flight > 0.0:
		Hud.put("ruinsUse", "text", "솔재에 닿기")
	elif _goal() - float(q.x) > 0.35:
		Hud.label("ruinsUse", "걷기 ▶", "　D / →")
	else:
		Hud.label("ruinsUse", str(b[3]), ("　" + ("Space" if q.step == 4 else "E")) if wide else "")
	if sip > 0.0:
		Hud.put("ruinsHealth", "text", "반요 문길　" + ("부상  2 / 6" if sip < 1.15 else "회복 중  4 / 6"))
		_shown = StoryLive.swap(SIP_LINES[0 if sip < 1.55 else 1])
		Hud.put("ruinsLine", "text", _shown)
		Hud.label("ruinsUse", "계속", "　E")
	Hud.label("ruinsAuto", "Ⅱ 멈춤" if automatic else "▷ 자동", " P")
	var off: Variant = "" if (q.step == 0 or flight > 0.0) else null
	Hud.put("ruinsLeft", "attr:disabled", off)
	Hud.put("ruinsRight", "attr:disabled", off)


## main.js save() with prologue.checkpoint(); j.hp = prologue.health().
func _save() -> void:
	if data.is_empty():
		return
	var cp := {"version": 1, "step": q.step, "x": q.x}
	if sip > 0.0:
		cp.sip = sip
	data.prologue = cp
	(data.j as Dictionary).hp = 6 if q.step >= 2 else (4 if sip >= 1.15 else 2)
	SaveStore.write(data)


func _act() -> void:
	if flight > 0.0:
		return _end(true)
	var goal := _goal()
	if sip > 0.0:
		sip = 0.0
		q.step = 2
	elif goal - float(q.x) > 0.35:
		rising = 0.0
		q.x = minf(goal, float(q.x) + 1.0)
	elif q.step == 1:
		q.x = goal
		sip = 0.001
	elif q.step == 0:
		q.step = 1
		rising = 1.8
	elif q.step == 4:
		flight = 0.001
	else:
		q.x = goal
		q.step += 1
	age = 0.0
	_refresh()
	_save()


## end() + main.js finish: hp 6, bridgeLily when completed, save without the checkpoint, play.
func _end(completed: bool) -> void:
	if _done:
		return
	_done = true
	Audio.silence()  # main.js finish: sound.silence()
	if not data.is_empty():
		data.erase("prologue")
		(data.j as Dictionary).hp = 6
		if completed:
			(data.j as Dictionary).bridgeLily = true
		SaveStore.write(data)
	get_tree().root.set_meta(&"mg_mode", "play")
	get_tree().root.set_meta(&"mg_tour", automatic)  # autoplay-story: main.js toggleTour is global, the tour goes on in Soljae
	get_tree().change_scene_to_file.call_deferred("res://game/soljae.tscn")


func _on_pressed(id: String) -> void:
	match id:
		"ruinsAuto":
			dir = 0
			automatic = not automatic
			_refresh()
		"ruinsSkip":
			_end(false)
		"ruinsUse":
			automatic = false
			_act()


func _on_held(id: String, on: bool) -> void:
	if not on:
		dir = 0
		_save()
		return
	automatic = false
	dir = -1 if id == "ruinsLeft" else 1
	_refresh()


func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or e.is_echo():
		return
	if e.is_action_released("move_left") or e.is_action_released("move_right") or e.is_action_released("move_forward") or e.is_action_released("move_back"):
		dir = 0
		_save()
		return
	if not e.is_pressed():
		return
	if e.is_action("tour"):
		return _on_pressed("ruinsAuto")
	if e.is_action("cancel"):
		return _on_pressed("ruinsSkip")
	automatic = false
	if e.is_action("jump") or e.is_action("confirm") or e.is_action("interact"):
		return _act()
	if e.is_action("move_left") or e.is_action("move_back"):
		dir = -1
	if e.is_action("move_right") or e.is_action("move_forward"):
		dir = 1
	_refresh()


func _process(dt: float) -> void:
	t += dt
	_update(dt)
	_speak_prologue()
	if not _done:
		_draw_world(dt)
	baked.set_clock(t)


## prologue.js update(): the state part.
func _update(dt: float) -> void:
	age += dt
	var goal := _goal()
	var old := float(q.x)
	var speaking := Audio.dialogue_busy()  # sound.dialogueBusy
	if sip > 0.0:
		var was := sip
		if not (speaking and ((was < 1.55 and was + dt >= 1.55) or was + dt >= 3.2)):
			sip += dt
		if sip >= 3.2:
			return _act()
		if (was < 1.15 and sip >= 1.15) or (was < 1.55 and sip >= 1.55):
			_refresh()
			_save()
	elif rising > 0.0:
		rising = maxf(0.0, rising - dt)
	elif flight > 0.0:
		flight += dt
		if flight >= 2.0:
			return _end(true)
	elif automatic and age > 3.25 and goal - float(q.x) <= 0.35 and not speaking:
		return _act()
	elif q.step > 0:
		q.x = clampf(float(q.x) + (1.0 if automatic else float(dir)) * dt * (1.45 if q.step == 1 else 2.3), 0.0, goal)
	walking = old != float(q.x)
	if (goal - old > 0.35) != (goal - float(q.x) > 0.35):
		_refresh()
		_save()


## prologue.js update(): the drawing part.
func _draw_world(dt: float) -> void:
	var goal := _goal()
	var x := float(q.x) + flight * 3.0
	var y := sin(flight * 1.6) * 1.15 if flight > 0.0 else 0.0
	_shadow.visible = flight == 0.0
	var wake := 1.0 - rising / 1.8 if q.step > 0 else 0.0
	var up := smoothstep(0.0, 1.0, wake)
	_shadow.transform = Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0, 0)).scaled_local(Vector3(1.03 - 0.6 * up, 0.47 - 0.15 * up, 1.0)), Vector3(x + 0.78 * (1.0 - up), 0.001, 0.19 * (1.0 - up)))
	_mark.visible = q.step > 0 and flight == 0.0 and sip == 0.0
	_mark.transform = Transform3D(Basis.from_euler(Vector3(0, t * 2.0, 0)).scaled_local(Vector3(0.24, 0.35, 0.24)), Vector3(goal, 1.18 + 0.11 * sin(t * 3.0), -0.4))
	for i in _motes.size():
		var m := _motes[i]
		m.transform = Transform3D(Basis.from_euler(Vector3(0, 0, i + t)).scaled_local(Vector3(0.045, 0.018, 0.03)),
			Vector3(i % 19 - 4 + 0.6 * sin(t + i), fmod(i * 1.71 + t * 0.37, 5.0), sin(float(i)) * 1.4 - 1.65))
	var close := smoothstep(0.0, 0.52, sip) * (1.0 - smoothstep(2.62, 3.2, sip)) if sip > 0.0 else 0.0
	hero.position = Vector3(x, y, 0)
	hero.rotation = Vector3(0, (-1.2 if dir < 0 and sip == 0.0 else 1.15) * smoothstep(0.51, 1.0, wake), 0)
	pose.apply("glide" if flight > 0.0 else ("run" if walking else "idle"), t, flight)
	if wake < 1.0:
		_apply_table(_pp.wake, _pp.wakeIds, wake * 60.0, 0)
	elif q.step == 1 and not walking:
		(baked.rig_nodes[int(_pp.rig.torso)] as Node3D).rotation.x = 0.21 + 0.018 * sin(t * 3.0)
	_serve()
	var aspect := float(view.viewport.size.x) / maxf(1.0, float(view.viewport.size.y))
	var r := (6.1 if flight > 0.0 else 2.91 + 2.39 * up - 2.24 * close) * maxf(1.0, 0.78 / aspect)
	cam.position = Vector3(x + 0.53 + 0.67 * up - 0.82 * close, y + 1.53 + 1.07 * up - 0.57 * close, r)
	cam.look_at(Vector3(x + (0.0 if flight > 0.0 else 0.8 - 0.22 * up - 0.32 * close), y + 0.23 + 0.51 * up + 0.19 * close, 0.15 * (1.0 - up)))


## A sampled pose at fractional frame f: each node's [pos3, quat4, scale3, visible].
func _apply_table(rows: Array, ids: Array, f: float, offset: int) -> void:
	var a: Array = rows[clampi(floori(f), 0, rows.size() - 1)]
	var b: Array = rows[clampi(floori(f) + 1, 0, rows.size() - 1)]
	var w := f - floorf(f)
	for k in ids.size():
		var o := offset + k * 11
		var n := baked.rig_nodes[int(ids[k])]
		var qa := Quaternion(a[o + 3], a[o + 4], a[o + 5], a[o + 6])
		var qb := Quaternion(b[o + 3], b[o + 4], b[o + 5], b[o + 6])
		n.transform = Transform3D(Basis(qa.slerp(qb, w)).scaled(Vector3(lerpf(a[o + 7], b[o + 7], w), lerpf(a[o + 8], b[o + 8], w), lerpf(a[o + 9], b[o + 9], w))),
			Vector3(lerpf(a[o], b[o], w), lerpf(a[o + 1], b[o + 1], w), lerpf(a[o + 2], b[o + 2], w)))
		n.visible = a[o + 10] > 0.5


## prologue.js serve(): bowl and tea always; torso, head and arms while sipping.
func _serve() -> void:
	var f := clampf(sip * 60.0, 0.0, float(_pp.sip.size() - 1))
	var row: Array = _pp.sip[roundi(f)]
	var ids: Array = _pp.sipIds
	if sip > 0.0:
		_apply_table(_pp.sip, ids, f, 0)
	var o := ids.size() * 11
	_ceramic.transform = _mat(row, o)
	_tea.transform = _mat(row, o + 16)
	_tea.visible = row[o + 32] > 0.5


static func _mat(a: Array, o: int) -> Transform3D:
	return Transform3D(Vector3(a[o], a[o + 1], a[o + 2]), Vector3(a[o + 4], a[o + 5], a[o + 6]), Vector3(a[o + 8], a[o + 9], a[o + 10]), Vector3(a[o + 12], a[o + 13], a[o + 14]))


## main.js speakPrologue(): one line object per shown text, spoken until done.
func _speak_prologue() -> void:
	var parts := _shown.split("　")
	if parts.size() < 2 or parts[1].is_empty():
		return
	if _line.get("shown", "") != _shown:
		_line = Sound.make_line(parts[0], parts[1])
		_line.shown = _shown
	if Audio.enabled and not _line.done and not Audio.dialogue_busy():
		Audio.speak(_line)
