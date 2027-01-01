# New (issue 1, 다실 손님 맞이): no original function. Residents visit the rebuilt hall, sit on the long bench,
# show how they feel without words, and answer the tea 문길 serves them.
class_name TearoomGuests
extends Node3D
## Once the hall is lit and its first tea is drunk (j.build 3, j.finished) one or two residents come each
## garden day (j.garden.day). Who comes grows with the story (memories heard + quests done).
## A guest's state (지침, 추위, 슬픔, 들뜸) is read from the body only: posture, a small repeated motion,
## breath puffs, a falling drop, sparks, and a soft sound. No text anywhere.
## Serving: open() shows #guestTea (ui/web/guest_tea.html): cup pictures of every tea plus my own bowls.
## A cup press emits `serve(tea, ware)`; soljae brews it with the normal tea service (auto, no timing).
## When the cup is drunk (j.cups grows) the guest reacts: the tea that suits the state eases it fully
## (몸이 풀림 / 미소 / 조용히 오래 앉음); any other tea still gets a nod and half the ease. Never a penalty.
## My own tea (a can from the garden) or my own bowl adds a look at the bowl (it is turned in both hands).
## Save: j.guests = {day, queue: [{id, mood}], log: [{day, id, mood, tea, react, mine, ware}]}.

signal serve(tea: String, ware: String)

# Seated people from systems/cast (assets/cast/*.glb). 센리큐 already sits at the bench's far end once the
# hall is finished (soljae _elder), so he is not a visiting guest. Order = who comes first as the story grows.
const ROSTER: Array[String] = ["yeoni", "mujin", "sowol", "mukyeon"]  # 백국 노인 (elder.glb) stands: not on the bench
const HOLDS_BOWL: Array[String] = ["yeoni"]  # her model already holds a bowl in both hands: no second cup
const MOODS: Array[String] = ["tired", "cold", "sad", "excited"]
## The tea that suits each state (Tea.TEAS effects): white restores strength, red warms, matcha is held in
## both hands as a bowl, green is light and cool.
const BEST := {"tired": "white", "cold": "red", "sad": "matcha", "excited": "green"}
## What the suiting tea does: ease = the body lets go, smile = a small happy lift, settle = sits quietly long.
const FIX := {"tired": "ease", "cold": "ease", "sad": "smile", "excited": "settle"}
## Bench seat beside 센리큐 (fire + this; he sits at x −1.08). Facing +z, towards the fire and 문길.
const SEAT := Vector3(0.62, 0.64, -1.76)
const REACH := 2.4  # m from the guest: the serve button shows
const GAP := 3.0  # s of an empty seat between two guests
# Tune keys: [description, min, max, default] (systems/tune.gd registers them; group "guest").
const KEYS := {
	"guest.sway": ["손님 몸짓 크기 (지침·추위·슬픔·들뜸을 보여 주는 자세와 떨림의 세기, 0 = 가만히)", 0.0, 2.0, 1.0],
	"guest.react": ["손님 반응 시간 (초, 차를 마신 뒤 반응을 보여 주는 길이. 조용히 오래 앉음은 두 배)", 3.0, 20.0, 7.0],
}

var TEA_HUD: GDScript = load("res://ui/tea_hud.gd")  # TeaHud.cup_art (by path, as the autoloads)
var sway := 1.0
var react_s := 7.0
var fire := Vector3.ZERO
var living: ShaderMaterial
var stage := ""  # "" (seat empty) | wait | menu | brew | react | stay
var who := ""
var mood := ""
var reaction := ""
var admire := false
var auto := false  # the tour serves: the best cup lights up, then is pressed
var _age := 0.0
var _w := 0.0  # how strongly the state shows (1 waiting → 0 eased)
var _w_to := 1.0
var _cups := 0
var _tea := ""
var _ware := ""
var _mine := ""
var _gap := 0.0
var _cue_at := 0.0
var _face := 1.0  # this model's eye height and front (m, measured in _sit)
var _hands := 0.5
var _front := 0.2
var _seat := Node3D.new()
var _pose := Node3D.new()
var _model: Node3D
var _models := {}
var _cup := MeshInstance3D.new()
var _brew := MeshInstance3D.new()
var _cup_mat := ShaderMaterial.new()
var _brew_mat := ShaderMaterial.new()
var _puff := CPUParticles3D.new()
var _drop := CPUParticles3D.new()
var _spark := CPUParticles3D.new()
var _steam := CPUParticles3D.new()
var brew: BrewStage  # G2: 문길's two hands, the kettle, the 개완 or 다완 and the water stream at the hall hearth
var _baked: Node
var _cam_side := Vector3.RIGHT
var _props: Array = []  # [MeshInstance3D, AABB]: small baked things around the hall (shrubs, lanterns, stones)
var _cleared: Array[MeshInstance3D] = []  # hidden while they stand between the guest camera and what it frames
var _kettle: Array[Node3D] = []  # the hall's own big kettle (body, lid, ring) and what stands on the brewing spot: hidden only while 문길 brews for a guest
var brew_eye := Vector3(0.9, 1.9, 1.8)  # from the table (portrait); wide screens pull in a little
var brew_aim := 0.3  # how far from the table towards the guest's face the camera looks


static func attach(b: BakedScene, at_fire: Vector3) -> TearoomGuests:
	var g := TearoomGuests.new()
	g.name = "다실 손님 (issue 1)"
	g.fire = at_fire
	g.living = Cast._living_material(b)
	g._baked = b
	b.get_parent().add_child(g)  # beside the bake, as Cast.attach does
	return g


func _ready() -> void:
	add_child(_seat)
	_seat.position = fire + SEAT
	_seat.add_child(_pose)
	for m: ShaderMaterial in [_cup_mat, _brew_mat]:
		m.shader = MakingStage.PROP_SHADER
	_cup.material_override = _cup_mat
	_brew.material_override = _brew_mat
	var disc := CylinderMesh.new()
	disc.height = 0.01
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	_brew.mesh = disc
	_pose.add_child(_cup)
	_cup.add_child(_brew)
	_particles(_puff, Color(1, 1, 1, 0.8), 0.045, Vector3(0, 0.12, 0.4), 1.1, Vector3(0, 0.35, 0))
	_particles(_drop, Color(0.55, 0.72, 0.9, 0.9), 0.014, Vector3(0, -0.5, 0.05), 0.9, Vector3(0, -6.0, 0))
	_particles(_spark, Color(1.0, 0.86, 0.45, 0.95), 0.02, Vector3(0, 0.45, 0), 0.8, Vector3(0, -0.6, 0))
	_spark.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_spark.emission_sphere_radius = 0.24
	for e: CPUParticles3D in [_puff, _drop, _spark]:
		_pose.add_child(e)
	_puff.amount = 3
	_drop.amount = 1
	_spark.amount = 6
	_particles(_steam, Color(1, 1, 1, 0.5), 0.02, Vector3(0, 0.12, 0), 1.6, Vector3(0, 0.08, 0))
	_cup.add_child(_steam)
	_steam.position = Vector3(0, 0.3, 0)  # wheel units (the cup node is scaled)
	_seat.visible = false


static func _particles(p: CPUParticles3D, c: Color, size: float, velocity: Vector3, life: float, gravity: Vector3) -> void:
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2.0
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = c
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	p.mesh = m
	p.emitting = false
	p.amount = 8
	p.lifetime = life
	p.direction = velocity.normalized() if velocity.length() > 0.0 else Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = velocity.length() * 0.7
	p.initial_velocity_max = velocity.length()
	p.gravity = gravity
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.6))
	grow.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = grow


# ---- rules (no nodes) ------------------------------------------------------

static func day(j: Dictionary) -> int:
	var g: Variant = j.get("garden")
	return int((g as Dictionary).get("day", 0)) if g is Dictionary else 0


static func open_hall(j: Dictionary) -> bool:  # after the hall's own first guest (the 손님 errand; narrative.gd's test)
	return int(j.get("build", 0)) >= 3 and Tour._t(j.get("finished")) and (Tour._t(j.get("introduced")) or j.get("style") == "quiet")


## Memories heard and quests done: each one lets one more resident find the hall.
static func progress(j: Dictionary) -> int:
	var n := 0
	for k: String in ["memories", "questDone"]:
		var v: Variant = j.get(k)
		if v is Dictionary:
			for x: Variant in (v as Dictionary).values():
				n += 1 if Tour._t(x) else 0
		elif v is Array:
			for x: Variant in v:
				n += 1 if Tour._t(x) else 0
	return n


## Today's visitors (one, every third day two), made once per garden day.
static func today(j: Dictionary) -> Dictionary:
	if not j.get("guests") is Dictionary:
		j.guests = {"day": -1, "queue": [], "log": []}
	var g: Dictionary = j.guests
	var d := day(j)
	if int(g.get("day", -1)) != d:
		var known := clampi(1 + progress(j), 1, ROSTER.size())
		var queue: Array = []
		for k in (2 if d % 3 == 2 and known >= 2 else 1):
			var id: String = ROSTER[(d + k * 2) % known]
			queue.append({"id": id, "mood": MOODS[(d + k * 2) % MOODS.size()]})
		g.day = d
		g.queue = queue
	return g


static func waiting(j: Dictionary) -> bool:
	return open_hall(j) and not (today(j).queue as Array).is_empty()


## There is something to brew with (Tea.choose's check: leaves or a can of my own tea, and water).
static func can_brew(j: Dictionary) -> bool:
	if int(j.get("water", 0)) <= 0:
		return false
	return int(j.get("leaves", 0)) > 0 or not (j.get("pantry", []) as Array).is_empty()


## The tour's cup: the suiting tea (it is always brewable from gathered leaves).
static func best(m: String) -> String:
	return str(BEST.get(m, "green"))


static func reaction_of(m: String, tea: String) -> String:
	return str(FIX.get(m, "nod")) if tea == best(m) else "nod"


## My own bowls that can hold this tea (tea_data forms[].for), newest first, at most three.
static func bowls(j: Dictionary, tea: String) -> Array:
	var out: Array = []
	var ware: Variant = j.get("ware")
	if not ware is Dictionary:
		return out
	var pieces: Array = (ware as Dictionary).get("pieces", [])
	for i in range(pieces.size() - 1, -1, -1):
		var p: Variant = pieces[i]
		if p is Dictionary and str(p.get("state", "")) == "on_shelf" and str(p.get("given", "")) == "" \
				and (PotteryMaking.form_data(str(p.get("form", ""))).get("for", []) as Array).has(tea) and out.size() < 3:
			out.append(p)
	return out


# ---- the guest on the bench ---------------------------------------------------

func tune(get_num: Callable) -> void:
	sway = float(get_num.call("guest.sway"))
	react_s = float(get_num.call("guest.react"))


func near(p: Object) -> bool:
	return stage == "wait" and Vector2(float(p.x) - _seat.position.x, float(p.z) - _seat.position.z).length() < REACH \
		and absf(float(p.y) - _seat.position.y) < 2.5


## Serving in progress: the tour and the walk wait, the camera frames the guest.
func busy() -> bool:
	return stage in ["menu", "brew", "react"]


func framing() -> bool:
	return stage in ["menu", "brew", "react"]


func open(by_tour: bool, j: Dictionary) -> void:
	if stage != "wait":
		return
	stage = "menu"
	auto = by_tour
	_age = 0.0
	_menu(j)
	_cue("lid")


func close_menu() -> void:
	if stage == "menu":
		stage = "wait"
	_hud("guestTea", "hidden", true)


## Hud.pressed: gt_<tea> serves, gw_<n> picks a bowl, gtLeave closes. True when it was ours.
func pressed(id: String, j: Dictionary) -> bool:
	if stage != "menu":
		return false
	if id == "gtLeave":
		close_menu()
		return true
	if id.begins_with("gw_"):
		_ware = id.substr(3)
		_menu(j)
		_cue("ceramic")
		return true
	if id.begins_with("gt_") and Tea.TEAS.has(id.substr(3)):
		_tea = id.substr(3)
		if _ware != "" and _ware != "plain" and not bowls(j, _tea).any(func(p: Dictionary) -> bool: return str(p.id) == _ware):
			_ware = ""  # that bowl is for the other kind of tea: the newest that fits
		_hud("guestTea", "hidden", true)
		stage = "brew"
		_age = 0.0
		_cups = int(j.get("cups", 0))
		serve.emit(_tea, _ware)
		var bw: Variant = j.get("brewWith")
		_mine = str((bw as Dictionary).get("tea", "")) if bw is Dictionary else ""
		if bw is Dictionary and _ware != "":
			(bw as Dictionary).ware = "" if _ware == "plain" else _ware
		_ware = str((bw as Dictionary).get("ware", "")) if bw is Dictionary else ""
		if str(j.get("phase", "")) == "" or str(j.get("phase", "")) == "choose":  # Tea.choose refused (nothing to brew with)
			stage = "wait"
		return true
	return false


func _menu(j: Dictionary) -> void:
	var html := ""
	for key: String in Tea.ORDER:
		var own := TeaMaking.pantry_id(j, key) != ""
		var hint := auto and key == best(mood)
		html += "<button id=\"gt_%s\" class=\"%s%s\" aria-label=\"%s\">%s</button>" % [key, "mine " if own else "", "hint" if hint else "", Tea.SHORT[key], TEA_HUD.cup_art(key)]
	_hud("gtCups", "html", html)
	var wares := ""
	var mine := bowls(j, "matcha") + bowls(j, "green")
	if not mine.is_empty():
		wares += "<button id=\"gw_plain\" class=\"%s\" aria-label=\"기본 그릇\">%s</button>" % ["on" if _ware in ["", "plain"] else "", _bowl_svg("#eee6d2", false)]
		for p: Dictionary in mine:
			var c := PotteryStage.colour(p)
			wares += "<button id=\"gw_%s\" class=\"mine %s\" aria-label=\"내 그릇\">%s</button>" % [p.id, "on" if _ware == str(p.id) else "", _bowl_svg("#" + c.to_html(false), str(p.get("form", "")) == "chawan")]
	_hud("gtWares", "html", wares)
	_hud("gtWares", "hidden", wares == "")
	_hud("guestTea", "hidden", false)


static func _bowl_svg(fill: String, chawan: bool) -> String:
	var body := "M5 13h22q-1 11-8 12h-6Q6 24 5 13Z" if chawan else "M8 14h16q-1 8-8 9-7-1-8-9Zm-1-2q9-6 18 0"
	return "<svg aria-hidden=\"true\" viewBox=\"0 0 32 32\"><path d=\"%s\" fill=\"%s\"/><path d=\"M11 26h10\"/></svg>" % [body, fill]


func update(dt: float, t: float, j: Dictionary, p: Object) -> void:
	_age += dt
	if not open_hall(j):
		_leave()
		return
	var queue: Array = today(j).queue
	if stage == "":
		_gap -= dt
		if _gap <= 0.0 and not queue.is_empty():
			_sit(str(queue[0].id), str(queue[0].mood))
		return
	match stage:
		"menu":
			if auto and _age > 1.6:
				_press_best(j)
		"brew":
			_brew_step(j, dt)
			if int(j.get("cups", 0)) > _cups:
				_react(j)
			elif str(j.get("phase", "")) == "":
				stage = "wait"  # left before drinking: the guest still waits
		"react":
			if _age > react_s * (1.8 if reaction == "settle" else 1.0):
				stage = "stay"
				_age = 0.0
		"stay":
			var far := Vector2(float(p.x) - _seat.position.x, float(p.z) - _seat.position.z).length() > 7.0
			if _age > 25.0 or (far and _age > 4.0):
				_leave()
				return
	if not framing() and not _cleared.is_empty():
		_restore_view()
	if not framing() and brew and brew.visible:
		_baked_set(true)  # the set stays on the table until the camera lets go of the guest (the cut back is not over a half-restored hall)
	_animate(dt, t, p)


func _press_best(j: Dictionary) -> void:
	var tea := best(mood)
	var bw := bowls(j, tea)
	_ware = str(bw[0].id) if not bw.is_empty() else ""
	pressed("gt_" + tea, j)


func _sit(id: String, m: String) -> void:
	who = id
	mood = m
	stage = "wait"
	reaction = ""
	admire = false
	_age = 0.0
	_w = 1.0
	_w_to = 1.0
	_ware = ""
	_cup.visible = false
	if _model:
		_model.visible = false
	if not _models.has(id):
		var scene := load("res://assets/cast/%s.glb" % id) as PackedScene
		if scene == null:
			push_warning("TearoomGuests: no model " + id)
			return
		var n := scene.instantiate() as Node3D
		_pose.add_child(n)
		if living:
			Cast._dress(n, living)
			for part: Node in n.find_children("*", "MeshInstance3D", true, false):
				(part as MeshInstance3D).set_instance_shader_parameter(&"receiveShadow", false)  # under the roof the whole body went dark
		_models[id] = n
	_model = _models[id]
	_model.visible = true
	_pose.transform = Transform3D.IDENTITY
	var box := AABB()
	var first := true
	for mi: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var part := mi as MeshInstance3D
		if part.mesh == null or part.name == &"toon hull":
			continue
		var b := _pose.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		box = b if first else box.merge(b)
		first = false
	_face = box.end.y - 0.13 if not first else 1.0  # eyes a hand below the top of the head
	_hands = box.position.y + box.size.y * 0.42
	_front = box.end.z * 0.75
	_puff.position = Vector3(0, _face - 0.1, _front * 0.55)
	_drop.position = Vector3(0.05, _face - 0.02, _front * 0.5)
	_spark.position = Vector3(0, _face + 0.12, 0)
	_seat.visible = true
	_snd("bell_quiet", 0.35)  # ponytail: placeholder sounds, the owner picks by ear (만드는 순서 8)


func _react(j: Dictionary) -> void:
	stage = "react"
	_age = 0.0
	reaction = reaction_of(mood, _tea)
	admire = _mine != "" or _ware != ""
	_w_to = 0.0 if reaction != "nod" else 0.5
	_cup.visible = not HOLDS_BOWL.has(who)
	var piece := {}
	for q: Dictionary in bowls(j, _tea):
		if str(q.id) == _ware:
			piece = q
	var shape: Dictionary = piece.get("shape", BrewStage._auto("cup"))
	var prof := PotteryWheel.profile(shape)
	_cup.mesh = PotteryStage.lathe(prof, shape, (_ware if _ware != "" else "guest") + "g")
	_cup.scale = Vector3.ONE * BrewStage.SCALE * (0.75 if piece.has("shape") else 0.9)
	_cup_mat.set_shader_parameter("albedo", PotteryStage.colour(piece) if not piece.is_empty() else Color("#efe8d6"))
	var w := WaterDraw.taste(str(j.get("cupWater", "spring")))  # issue 2: the water shows in the cup
	_brew_mat.set_shader_parameter("albedo", Color.hex(int(Tea.INFUSION.get(_tea, 0xb6b94b)) << 8 | 0xff).lerp(w[4], float(w[5])))
	var top := 0.0
	var rim := 0.0
	for q: Vector2 in prof:
		top = maxf(top, q.y)
		rim = maxf(rim, q.x)
	_brew.position = Vector3(0, top * 0.82, 0)  # wheel units: the cup node carries the metre scale
	_brew.scale = Vector3(rim * 0.82, 1.0, rim * 0.82)
	var log: Array = j.guests.log
	log.append({"day": day(j), "id": who, "mood": mood, "tea": _tea, "react": reaction, "mine": _mine != "", "ware": _ware})
	while log.size() > 40:
		log.pop_front()
	(j.guests.queue as Array).pop_front()
	_cue("drink")


func _leave() -> void:
	if stage == "":
		return
	stage = ""
	who = ""
	_gap = GAP
	_restore_view()
	if brew and brew.visible:
		_baked_set(true)
	_seat.visible = false
	_hud("guestTea", "hidden", true)
	for e: CPUParticles3D in [_puff, _drop, _spark, _steam]:
		e.emitting = false


## The state in the body (0 ≤ _w ≤ 1) and the reaction on top; all motion is small and slow but one.
func _animate(dt: float, t: float, p: Object) -> void:
	_w = move_toward(_w, _w_to, dt / 2.2)
	var w := _w * sway
	var pitch := 0.0
	var roll := 0.0
	var yaw := 0.0
	var lift := 0.0
	var narrow := 0.0
	match mood:
		"tired":  # slumped forward, low; the head drops now and then and comes back up
			pitch = 0.3 * w + 0.1 * w * pow(maxf(0.0, sin(t * 0.8)), 6.0)
			roll = 0.05 * w
			lift = -0.06 * w
		"cold":  # hunched in, arms close, a fine fast shiver; breath shows
			pitch = 0.14 * w
			roll = 0.022 * w * sin(t * 44.0)
			yaw = 0.018 * w * sin(t * 51.0)
			narrow = 0.09 * w
			lift = -0.03 * w
		"sad":  # head down, leaning to one side, a slow rock
			pitch = 0.24 * w
			roll = 0.1 * w + 0.035 * w * sin(t * 0.55)
			lift = -0.03 * w
		"excited":  # sits up, bounces, looks this way and that
			pitch = -0.09 * w
			lift = 0.045 * w * absf(sin(t * 4.4))
			yaw = 0.36 * w * sin(t * 1.25)
	var r := _age if stage == "react" else -1.0
	if r >= 0.0:
		match reaction:
			"ease":  # a long breath out, the shoulders drop
				lift -= 0.02 * _bump(r, 1.4, 1.6)
				pitch -= 0.05 * _bump(r, 0.8, 2.0)
			"smile":  # two little lifts of joy
				lift += 0.035 * (_bump(r, 1.1, 0.35) + _bump(r, 1.6, 0.35))
				pitch -= 0.06 * _bump(r, 1.3, 1.2)
			"settle":  # stillness: the slowest breath
				pitch += 0.03 * _bump(r, 1.5, 3.0)
			"nod":  # a small thank-you nod
				pitch += 0.1 * _bump(r, 1.0, 0.5)
	# turn a little towards 문길 while waiting and being served
	var dx := float(p.x) - _seat.position.x
	var dz := float(p.z) - _seat.position.z
	if stage in ["wait", "menu", "brew"] and Vector2(dx, dz).length() < 5.0:
		yaw += clampf(wrapf(atan2(dx, dz), -PI, PI), -0.4, 0.4) * 0.5
	var breath := sin(t * TAU / (5.5 if reaction == "settle" else 3.6))
	_pose.rotation = Vector3(pitch, yaw, roll)
	_pose.position = Vector3(0, lift, 0)
	_pose.scale = Vector3(1.0 - narrow + 0.004 * breath, 1.0 + 0.008 * breath, 1.0 + 0.005 * breath)
	# small pictures of the state, fading with it
	var showing := stage in ["wait", "menu", "brew"] or (stage == "react" and r < 1.2)
	_puff.emitting = (mood == "cold" and showing and _w > 0.3) or (mood == "tired" and showing and fmod(t, 4.2) < 0.5) \
		or (reaction == "ease" and r > 1.0 and r < 2.6)
	_drop.emitting = mood == "sad" and showing and fmod(t, 3.4) < 0.25
	_spark.emitting = (mood == "excited" and showing and _w > 0.3) or (reaction == "smile" and r > 1.0 and r < 2.2) or (admire and r > 0.9 and r < 1.6)
	_steam.emitting = _cup.visible and stage != "stay"
	# the cup in both hands: lifted to drink, turned to look at it when it is my own tea or bowl
	if _cup.visible:
		var sip := _bump(r, 0.5, 0.9) if r >= 0.0 else 0.0
		var mouth := _face - 0.14
		_cup.position = Vector3(0, lerpf(_hands, mouth, sip) + (0.06 * _bump(r, 2.4, 1.2) if admire else 0.0), _front)
		_cup.rotation.y = (PI * clampf((r - 2.0) / 1.6, 0.0, 1.0)) if admire and r > 0.0 else 0.0
	# one soft sound every few seconds while the state shows (placeholders: the owner chooses by ear)
	if showing and t >= _cue_at and Vector2(dx, dz).length() < 8.0:
		_cue_at = t + 4.5
		match mood:
			"tired": _snd("drip", 0.25)
			"cold": _snd("ripple", 0.2)
			"sad": _snd("bell_quiet", 0.18)
			"excited": _snd("spark", 0.25)
	if r >= 0.0 and r - dt < 1.0 and r >= 1.0:
		match reaction:
			"ease": _snd("bell_quiet", 0.4)
			"smile": _snd("bell_open", 0.4)
			"settle": _cue("ceramic")
			"nod": _cue("ceramic")


## Autoloads by path (Audio, Hud): --script checks compile this before the autoloads exist (as combat.gd).
static func _autoload(n: String) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(n) if tree != null else null


static func _hud(id: String, prop: String, value: Variant) -> void:
	var h := _autoload("Hud")
	if h:
		h.call("put", id, prop, value)


static func _cue(n: String) -> void:
	var a := _autoload("Audio")
	if a:
		a.call("cue", n)


static func _snd(n: String, gain: float) -> void:
	var a := _autoload("Audio")
	if a:
		a.call("_play", n, gain)  # sound.gd's own player: it also knows the inner names (drip, spark, bell_quiet …)


static func _bump(x: float, at: float, width: float) -> float:
	var u := (x - at) / width
	return exp(-u * u * 4.0)


## The hall hearth is camp.js's hearth (kettle on the hook at −0.41, the plank table at +0.55): BrewStage
## replaces the baked kettle and table set there the first time a guest is served, then stays on the table.
func _brew_step(j: Dictionary, dt: float) -> void:
	if brew == null:
		brew = BrewStage.new()
		get_parent().add_child(brew)
		if _baked:
			brew.setup(fire, _baked)
			for n: Node in _baked.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				var bb := (mi.global_transform * mi.get_aabb()).abs()
				var d := bb.get_center() - fire
				if Vector2(d.x + 0.41, d.z).length() < 0.6 and d.y > 0.2 and d.y < 1.3 and not brew.hidden.has(mi):
					_kettle.append(mi)  # BrewStage's hook test (0.55 m up) misses this kettle's low body
			for n: Node in _baked.find_children("*", "GeometryInstance3D", true, false):
				var gi := n as GeometryInstance3D
				var bb := (gi.global_transform * gi.get_aabb()).abs()
				if bb.get_center().distance_to(brew.table()) < 0.5 and (bb.size.y > 0.8 or (bb.size.x > 1.2 and bb.size.y < 0.1)):
					_kettle.append(gi)  # what stands where the set goes (a 1 m instanced piece, its flat twin, a wide ring): a pale disc and an arc over every brewing view
	if _age < dt * 1.5:  # the first brewing frame: my bowl, if I chose one
		var piece := {}
		var bw: Variant = j.get("brewWith")
		var id := str((bw as Dictionary).get("ware", "")) if bw is Dictionary else ""
		for q: Dictionary in bowls(j, str(j.get("tea", ""))):
			if str(q.id) == id:
				piece = q
		brew.set_ware(piece)
	_baked_set(false)
	brew.update(j, dt, brew.body(), _cam_side)


## The hall as baked (true) or 문길's own brewing set in its place (false, while serving a guest).
func _baked_set(on: bool) -> void:
	if brew == null:
		return
	if on:
		brew.rest()
	brew.visible = not on
	for n: Node3D in brew.hidden + _kettle:
		n.visible = on


## 문길 is seen as his two hands at the table while he brews for a guest (the body would fill the lens).
func hides_hero() -> bool:
	return stage == "brew"


## The framing while choosing and reacting: the guest a little to the side, upper half of a phone screen
## (the cup row sits at the bottom).
func camera(cam: Camera3D, aspect: float) -> void:
	var face := _seat.position + Vector3(0, _face, 0)
	if stage == "brew" and brew:
		# over 문길's shoulder from the table's front-left corner (BrewStage.view, clear of the lantern post):
		# his hands, the kettle and the bowl low in the frame, the guest watching beyond the table
		var table := brew.table()
		var eye := table + (brew_eye if aspect < 0.8 else brew_eye * Vector3(1.2, 0.9, 0.85))
		cam.global_position = eye
		cam.look_at(table.lerp(face, brew_aim), Vector3.UP)
	else:
		# eye level, a three-quarter view: the face, the lean and the small signs all read
		var r := 2.4 if aspect < 0.8 else 1.9
		var side := 0.55
		cam.global_position = face + Vector3(sin(side) * r, 0.02, cos(side) * r)
		cam.look_at(face + Vector3(0, -0.3 if aspect < 0.8 else -0.15, 0), Vector3.UP)
	_cam_side = (cam.global_basis.x * Vector3(1, 0, 1)).normalized()
	_clear_view(cam.global_position, [face + Vector3(0, -0.25, 0), brew.table() if brew and stage == "brew" else face + Vector3(0, -0.6, 0)])


## What the camera frames, at a walker's foot height (soljae _clear_crowns measures 1.05 m up from it).
func focus() -> Vector3:
	var at := brew.table() if brew and stage == "brew" else _seat.position + Vector3(0, _face - 0.3, 0)
	return at - Vector3(0, 1.05, 0)


## grove.js clearCrowns in small: a baked prop (under 1.8 m across) on the line from the lens to the face
## or the table, or within 0.9 m of the lens, is hidden while the guest is framed, and comes back after.
func _clear_view(eye: Vector3, targets: Array) -> void:
	if _props.is_empty() and _baked:
		for n: Node in _baked.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var bb := (mi.global_transform * mi.get_aabb()).abs()
			if bb.size.length() < 1.8 and bb.get_center().distance_to(fire) < 5.0:
				_props.append([mi, bb.grow(-minf(0.02, bb.size[bb.get_shortest_axis_index()] * 0.5)), bb.grow(0.9)])  # flat decals must not shrink below zero
	var now: Array[MeshInstance3D] = []
	for pr: Array in _props:
		var mi: MeshInstance3D = pr[0]
		if (pr[2] as AABB).has_point(eye) and (mi.visible or _cleared.has(mi)):
			now.append(mi)  # right at the lens: the lantern's glow sprite fills the whole screen
			continue
		for to: Vector3 in targets:
			if (pr[1] as AABB).intersects_segment(eye, eye.lerp(to, 0.92)) and (mi.visible or _cleared.has(mi)):
				now.append(mi)
				break
	for mi: MeshInstance3D in _cleared:
		if not now.has(mi):
			mi.visible = true
	for mi: MeshInstance3D in now:
		mi.visible = false
	_cleared = now


func _restore_view() -> void:
	for mi: MeshInstance3D in _cleared:
		mi.visible = true
	_cleared = []


func state() -> Dictionary:
	return {"stage": stage, "who": who, "mood": mood, "reaction": reaction, "admire": admire, "w": snappedf(_w, 0.01)}
