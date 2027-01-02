# 맛 (no original: MASTER.md §2 rules 1-3; story/scenes 00-spine 5장, 02 "첫 물" 2-8, 2-10). 문길 has lost his
# taste: the world is faded, the sky pale and the far land veiled, and every cup tastes of nothing (the murky
# tea in his cracked bowl shows nothing, and the bowl seeps). 맑음 comes back with the first water of 산하's
# channel (owner 2027-01-02): after 산하's third meeting he drinks that water from the same cracked bowl at the
# 안개산 다원; the water shows the sky, then his own face, then the ferry (나루) across the bridge he cut, and the
# world clears from near to far. The tour goes there when its story allows (이슬터), and 회감 comes later on foot:
# by default on the climb up the pass behind the 다원 (2-10), the light warms and the brook sounds near.
# No words, no numbers. The save keeps all five grains.
class_name Taste
extends Node3D
## VistaTea owns one (attach under it). Per frame: step(vista, dt, player, journey); camera(vista, cam)
## while the cup is looked into. Rules are static: has, fresh, back, ready, heading.

const GRAINS := ["clarity", "smooth", "vivid", "body", "density"]  # 맑음 · 매끄러움 · 다채로움 · 두터움 · 밀도
## 맑음이 돌아오는 때: "<사람 id>:<만남 수>" from the meetings heard (j.castHeard, autoplay-story stage15).
## Owner 2027-01-02: 산하's third meeting ("첫 물이에요…"). Change this one value to move it.
const CLEAR_WHEN := "sanha:3"
const CLEAR_SPOT := "dawon"  # the 찻자리 where that cup is drunk (VistaTea: before the 안개산 다원)
const PLACE := 1  # the island the clear cup shows and the tour goes to next: 이슬터 (Terrain.NAMES)
## 회감이 오는 자리: "pass" = 안개산 다원 뒤 고갯길을 오를 때 (02 2-10, 무진에게 가는 길) ·
## "road" = 잔을 내려놓은 뒤 어디든 땅 위를 `taste.after` 초 걸었을 때 (2차 시안). Change this one value.
const HOEGAM_AT := "pass"
const PASS_U := 100.0  # the pass: 안개산 island, past the 다원's back (Anhaesan.uv u, as TourCast.behind)
const PASS_AFTER := 1.2  # s of climbing there before it comes
# Tune keys: [description, min, max, default].
const KEYS := {
	"taste.lost": ["흐린 세상 세기 (맑음 전 바램·흐림·흰 하늘을 함께 키우고 줄임, 0 = 흐림 없음)", 0.0, 2.0, 0.35],
	"taste.fade": ["남은 바램 (맑음 뒤에도 남는 색 빠짐, 네 결 몫, 0 = 끔)", 0.0, 1.0, 0.1],
	"taste.dull": ["맑음 전 바램 (맑음과 함께 돌아오는 색, 풀빛)", 0.0, 1.0, 0.4],
	"taste.veil": ["먼 곳 흐림 (맑음 전 먼 산에 낀 뿌연 기운, 0 = 없음)", 0.0, 1.0, 0.8],
	"taste.veil_far": ["흐림 거리 (m, 이만큼 먼 곳이 반쯤 흐림)", 10.0, 400.0, 35.0],
	"taste.keep": ["바래도 볕은 그대로 (1 = 가까운 곳은 색만 바래고 밝기·명암은 그대로, 0 = 예전처럼 뿌옇게)", 0.0, 1.0, 1.0],
	"taste.sky": ["흐린 하늘 (맑음 전 하늘이 희뿌연 정도)", 0.0, 1.0, 0.6],
	"taste.return": ["맑아지는 시간 (초, 가까운 곳부터 먼 산까지 퍼짐)", 0.5, 10.0, 2.6],
	"taste.mirror": ["물 비침 (맑은 잔에 하늘·얼굴이 비치는 세기)", 0.0, 1.0, 0.9],
	"taste.ripple": ["찻물 일렁임 (비친 그림이 흔들리는 정도)", 0.0, 3.0, 1.0],
	"taste.look": ["사발 들여다보기 (초, 마신 뒤 두 손에 든 사발을 보는 시간)", 2.0, 14.0, 8.5],
	"taste.face": ["얼굴 비침 (초, 들여다본 뒤 하늘 다음에 얼굴이 비치기 시작)", 0.0, 8.0, 1.8],
	"taste.ferry": ["나루 비침 (초, 얼굴 다음에 나루가 비치기 시작)", 0.5, 12.0, 4.2],
	"taste.glimpse": ["나루 머묾 (초, 물에 나루가 비치는 시간)", 0.5, 8.0, 3.2],
	"taste.after": ["회감 오기까지 (초, 회감 자리가 road일 때 잔 뒤 땅 위를 걸은 시간)", 1.0, 120.0, 6.0],
	"taste.hoegam": ["회감 머묾 (초)", 0.5, 20.0, 4.0],
	"taste.warm": ["회감 빛 (몸에서 길로 0.8초에 번지는 따뜻한 빛의 세기)", 0.0, 1.5, 0.7],
	"taste.brook": ["회감 물소리 (가까워지는 세기)", 0.0, 0.3, 0.09],
	"taste.lamp": ["사발 곁 빛 (들여다볼 때 사발과 두 손에 드는 은은한 빛, 흐린 날에도)", 0.0, 3.0, 1.0],
	"taste.leak": ["새는 물방울 (금 간 사발에서 초당 떨어지는 방울, 0 = 안 샘)", 0.0, 4.0, 0.9],
}
const TEA_SHADER := preload("res://systems/taste/taste_tea.gdshader")
const RES := 256  # px, each cup picture
const FRONT_FAR := 600.0  # m: the clearing front's last reach (past the far ranges; the sky clears last)
const LOOK_EYE := Vector3(0.0, 0.34, -0.29)  # the look as he sees it, from the bowl (+Z is his front, spot frame): his eyes, up and back, 50° down into it (the far inner wall shows: a bowl, not a disc)
const LOOK_AIM := Vector3(0.0, 0.0, 0.055)  # a little past the water: the bowl sits below the frame's middle, his hands come in from its foot
const POV_LAYER := 1 << 12  # render layer 13: his body in the look, seen by the face's camera but not the main one (VistaTea.pov)
const FACE_FALLBACK := Vector3(0.0, 1.02, -0.1)  # his eyes kneeling, in the spot's frame (before the rig is known)
const LOOK_FOV := 58.0  # an eye's width: the bowl about half the frame at his arms' reach
const LAMP := Vector3(0.04, 0.15, 0.06)  # the soft light's place from the bowl (spot frame): just above it, so the bowl and the hands round it glow and the sleeves stay dark
const LAMP_REACH := 0.42  # m: the bowl and his hands, not his sleeves
const LAMP_COLOUR := Vector3(1.0, 0.9, 0.74)  # warm, like the sky's light off the water
const HOEGAM_RISE := 0.8  # s: 회감's warm light spreads from his body onto the path
const HOEGAM_REACH := 7.0  # m it spreads to
const HOEGAM_COLOUR := Vector3(1.0, 0.72, 0.42)  # late-afternoon gold, times taste.warm
const WATER := Vector3(0.84, 0.8, 0.7)  # the first water's tint (clear, a little of the earth: "흙 맛")
const SKY_PALE := Vector3(0.62, 0.68, 0.74)  # linear: the whitish sky of a tasteless day
const MIRROR_OUT := Vector3(0.0, -0.2, 0.55)  # the reflection's eye: out in front of his face (+Z looks out) and a little below
const MIRROR_FOV := 58.0  # the face whole and a little sky round it, inside the cup's round

static var v := {}  # key -> value (Tune.apply, else the defaults)
static var brook := 0.0  # systems/sound.gd adds it to the brook bed (회감)

var clear_cup := false  # this cup brings back 맑음
var _on := false  # this cup is tasted (a save with j.taste)
var _front := -1.0  # the clearing: -1 lost, 0..1 spreading near to far, 2 clear and at rest
var _shown := Vector3(-1, -1, -1)  # eased: lost colour (the four), dull (맑음's), veil
var _air := Vector4(-1, -1, -1, -1)
var _clear := Vector4(-1, -1, -1, -1)
var _warm := 0.0
var _walked := 0.0  # s walked towards 회감 (on the pass, or anywhere: HOEGAM_AT)
var _hg := -1.0  # s into 회감
var _tea: MeshInstance3D
var _plain: Material
var _mat: ShaderMaterial
var _mirror: SubViewport
var _glimpse_cue := false
var _attrs: CameraAttributes
var _baked: BakedScene
var _pale := 0.0  # how pale the sky dome is now (-1: the hour set it again)
var _base: Array = []  # the sky dome's own horizon and zenith
var _dof: CameraAttributesPractical
var _look_cam: Camera3D
var _look_mask := 0  # the main camera's cull mask before the look
var _him := Vector3.ZERO
var _drip: CPUParticles3D
var _lamp := false
var _drip_f := -1.0


static func num(k: String) -> float:
	return float(v.get(k, KEYS[k][3]))


## Tune: every key's value (Tune._num).
static func tune(value: Callable) -> void:
	for k: String in KEYS:
		v[k] = value.call(k)
	RenderingServer.global_shader_parameter_set(&"taste_keep", num("taste.keep"))


# ---- save (j.taste: the five grains 0/1, cups, go = the island the cup showed or -1) ----------

static func has(j: Dictionary) -> bool:
	return j.get("taste") is Dictionary


static func fresh() -> Dictionary:
	var t := {"cups": 0, "go": -1, "sweet": 0}  # sweet: 1 = a 회감 is owed (the clear cup drunk, not yet come)
	for g: String in GRAINS:
		t[g] = 0
	return t


## A save without j.taste (made before this) has every grain: its world stays as it was.
static func back(j: Dictionary, g: String) -> bool:
	return not has(j) or int(j.taste.get(g, 0)) > 0


static func missing(j: Dictionary) -> int:
	return GRAINS.filter(func(g: String) -> bool: return not back(j, g)).size()


## 맑음 is waiting for its cup: CLEAR_WHEN's meeting heard (j.castHeard, read only), not back yet.
static func ready(j: Dictionary) -> bool:
	var heard: Variant = j.get("castHeard")
	var who := CLEAR_WHEN.get_slice(":", 0)
	return has(j) and not back(j, "clarity") and heard is Dictionary and int((heard as Dictionary).get(who, 0)) >= int(CLEAR_WHEN.get_slice(":", 1))


## The tour's next island: the one the cup showed (Tour._depart, once the landing's errands are done), or -1.
static func heading(j: Dictionary) -> int:
	return int(j.taste.get("go", -1)) if has(j) else -1


# ---- nodes ----------------------------------------------------------------------------

func build(tea: MeshInstance3D) -> void:
	_tea = tea
	_plain = tea.material_override
	_mat = ShaderMaterial.new()
	_mat.shader = TEA_SHADER
	_mirror = _view(1 | POV_LAYER)  # his face: his body is on POV_LAYER in the look
	_mat.set_shader_parameter(&"mirror_tex", _mirror.get_texture())
	_drip = _make_drip()
	tea.get_parent().add_child.call_deferred(_drip)
	_dof = CameraAttributesPractical.new()
	_dof.dof_blur_far_enabled = true  # the grass round his knees soft (Forward+; the web's compatibility renderer has no blur)
	_dof.dof_blur_far_distance = 0.72  # past the bowl (~0.45 m) and its ink line (render/toon's shell sits 0.12 m behind it): the grass before his knees goes soft
	_dof.dof_blur_far_transition = 0.2
	_dof.dof_blur_amount = 0.16
	if is_inside_tree():
		_ready()


## The cracked bowl seeps: a drop now and then from the crack's lower end (crack_bowl.py CRACK_A, the bead).
const DRIP_AT := Vector3(0.0285, 0.029, 0.0456)  # in the bowl's frame (foot at 0)
func _make_drip() -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.position = DRIP_AT
	d.amount = 1
	d.emitting = false
	d.direction = Vector3.DOWN
	d.spread = 0.0
	d.initial_velocity_min = 0.0
	d.initial_velocity_max = 0.02
	d.gravity = Vector3(0, -3.5, 0)  # a heavy drop, not a spray
	var m := SphereMesh.new()
	m.radius = 0.0022
	m.height = 0.0052
	m.radial_segments = 8
	m.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.78, 0.8, 0.72)
	m.material = mat
	d.mesh = m
	return d


func _view(mask: int) -> SubViewport:
	var sv := SubViewport.new()
	sv.size = Vector2i(RES, RES)
	sv.transparent_bg = true  # alpha 0 where only sky: the tea paints its own sky there
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sv.msaa_3d = Viewport.MSAA_DISABLED
	sv.positional_shadow_atlas_size = 0
	var cam := Camera3D.new()
	cam.cull_mask = mask
	cam.near = 0.02
	cam.far = 400.0
	cam.fov = MIRROR_FOV
	sv.add_child(cam)
	add_child(sv)
	return sv


func _ready() -> void:
	for n: Node in get_parent().get_parent().get_children() if get_parent() and get_parent().get_parent() else []:
		if n is BakedScene:
			_baked = n as BakedScene
			ClearView.install(_baked)
	var day := get_node_or_null(^"/root/Daylight") as SkyState
	if day:
		day.uploaded.connect(func() -> void: _pale = -1.0)  # the hour set the sky again: lay the paleness back over it
	if _mirror:
		_mirror.world_3d = get_viewport().world_3d


## VistaTea.use(): the cup starts. Returns the extra seconds the look into the cup adds (0 = untasted).
func begin(j: Dictionary, k: String) -> float:
	_on = has(j) and k != ""
	clear_cup = _on and k == CLEAR_SPOT and ready(j)
	_glimpse_cue = false
	_tea.material_override = _mat if _on else _plain  # an old save: the tea as it always was
	_mat.set_shader_parameter(&"show", 0.0)
	_mat.set_shader_parameter(&"mirror", 0.0)
	_mat.set_shader_parameter(&"place", 0.0)
	_mat.set_shader_parameter(&"tea", WATER if clear_cup else Vector3(0.7, 0.72, 0.4))
	return num("taste.look") if _on else 0.0


func step(vista: VistaTea, dt: float, p: Object, j: Dictionary) -> void:
	var busy := vista.stage != "" and _on
	var age := vista._age
	if busy and age >= VistaTea.DRINK and age - dt < VistaTea.DRINK:
		j.taste.cups = int(j.taste.get("cups", 0)) + 1
	if busy and clear_cup and age >= VistaTea.VIEW and not back(j, "clarity"):
		j.taste.clarity = 1  # kept as he looks out: the world clears over the view, near to far (_colour)
	var look := age - VistaTea.DONE
	var sky := 0.0  # the water shows the sky (from the pour), then his face, then the ferry (in the look)
	var face := 0.0
	var w := 0.0
	if busy and clear_cup:
		sky = clampf((age - VistaTea.POUR - 0.5) / 0.8, 0.0, 1.0) * num("taste.mirror")
		face = _ease((look - num("taste.face")) / 1.6) * num("taste.mirror")
		var f0 := num("taste.ferry")
		var g := num("taste.glimpse")
		w = _ease(minf((look - f0) / 1.6, (f0 + g - look) / 1.4))
		_aim(vista)
		if look > f0 and not _glimpse_cue:
			_glimpse_cue = true
			j.taste.go = PLACE  # the next way: the tour heads there when it leaves (heading)
			_cue("ripple")
	_mat.set_shader_parameter(&"show", sky)
	_mat.set_shader_parameter(&"mirror", face)
	_mat.set_shader_parameter(&"place", w)
	_mat.set_shader_parameter(&"ripple", num("taste.ripple"))
	_mat.set_shader_parameter(&"sky", _sky_colour())
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if face > 0.0 else SubViewport.UPDATE_DISABLED
	_light(vista, busy and age > VistaTea.POUR)
	if _drip:
		var leak := num("taste.leak")
		_drip.emitting = leak > 0.0 and _tea.is_visible_in_tree()
		_drip.lifetime = 1.0 / maxf(leak, 0.05)
		var fall := Curve.new()  # seen only while it falls (0.32 s), then gone till the next
		var f := clampf(0.32 / _drip.lifetime, 0.01, 0.98)
		fall.add_point(Vector2(0, 1))
		fall.add_point(Vector2(f, 1))
		fall.add_point(Vector2(minf(f + 0.01, 1.0), 0))
		_drip.scale_amount_curve = fall if absf(f - _drip_f) > 0.001 else _drip.scale_amount_curve
		_drip_f = f
	if vista.stage == "" and _look_cam:
		_look_cam.attributes = _attrs  # the look is over: the camera as it was
		_look_cam.cull_mask = _look_mask
		vista.pov(false)
		_look_cam = null
	if clear_cup and vista.stage == "" and back(j, "clarity"):
		j.taste.sweet = 1  # the bowl is put down: 회감 is owed (HOEGAM_AT)
		clear_cup = false
	if has(j) and heading(j) >= 0 and Tour._n(p.get("ground")) == float(heading(j)):
		j.taste.go = -1  # he has come to the place the cup showed
	_him = Vector3(Tour._n(p.get("x")), Tour._n(p.get("y")) + 1.0, Tour._n(p.get("z")))
	_road(dt, p, j)
	_colour(dt, j)


static func _ease(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The sky the water mirrors: the dome's own zenith (as the hour, the studio and 맑음 left it).
func _sky_colour() -> Vector3:
	var day := get_node_or_null(^"/root/Daylight") as SkyState
	if day == null:
		return Vector3(0.7, 0.82, 0.96)
	var z := day.zenith.lerp(day.horizon, 0.45)
	return Vector3(pow(z.x, 1.0 / 2.2), pow(z.y, 1.0 / 2.2), pow(z.z, 1.0 / 2.2))  # linear → display (the tea shader works in display colour)


## A soft warm light by the bowl while he holds and looks into it (render/three three_lambert's lamp term):
## his hands and the bowl read in their own colours even in shade or on a dull day.
func _light(vista: VistaTea, on: bool) -> void:
	var k := num("taste.lamp") if on and _on else 0.0
	if k <= 0.0 and not _lamp:
		return
	_lamp = k > 0.0
	var at := vista._cup.global_position + vista._at.basis * LAMP
	RenderingServer.global_shader_parameter_set(&"three_lamp", Vector4(at.x, at.y, at.z, LAMP_REACH if _lamp else 0.0))
	RenderingServer.global_shader_parameter_set(&"three_lamp_color", LAMP_COLOUR * k)


## 회감, once owed (j.taste.sweet, after the clear cup): where HOEGAM_AT says. "pass": climbing the path behind
## the 안개산 다원 (up to 무진, 02 2-10) for PASS_AFTER s; "road": `taste.after` s of walking anywhere on the land.
## On foot only (not flying, swimming or sitting), and only once the camera sees him clear; then the light warms
## and the brook nears, and it is not owed any more.
func _road(dt: float, p: Object, j: Dictionary) -> void:
	var on_foot := Tour._n(p.get("ground")) >= 0.0 and not Tour._t(p.get("glide")) and not Tour._t(p.get("swim"))
	var moving := Vector2(Tour._n(p.get("vx")), Tour._n(p.get("vz"))).length() > 0.6
	if has(j) and int(j.taste.get("sweet", 0)) > 0 and _hg < 0.0 and on_foot and moving:
		var need := num("taste.after")
		if HOEGAM_AT == "pass":
			need = PASS_AFTER
			var here := int(Tour._n(p.get("ground"))) == 0 and Anhaesan.uv(Tour._n(p.get("x")), Tour._n(p.get("z"))).x > PASS_U
			_walked = _walked + dt if here else 0.0
		else:
			_walked += dt
		if _walked >= need and open():
			_walked = 0.0
			_hg = 0.0
			j.taste.sweet = 0
	var e := 0.0
	if _hg >= 0.0:
		_hg += dt
		var hold := num("taste.hoegam")
		e = clampf(minf(_hg / HOEGAM_RISE, (HOEGAM_RISE + hold + 2.6 - _hg) / 2.6), 0.0, 1.0)
		e = e * e * (3.0 - 2.0 * e)
		if _hg > HOEGAM_RISE + hold + 2.6:
			_hg = -1.0
		# the warmth spreads out of him onto the path round him (three_lambert's lamp term), over HOEGAM_RISE s
		var reach := HOEGAM_REACH * _ease(_hg / HOEGAM_RISE)
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		var at := cam.global_transform.affine_inverse() * (_him - Vector3(0, 0.5, 0)) if cam else Vector3.ZERO  # his middle, in the pass's view space
		Glow.taste_at(Vector4(at.x, at.y, at.z, maxf(reach, 0.01)) if _hg >= 0.0 and cam else Vector4.ZERO)
		RenderingServer.global_shader_parameter_set(&"three_lamp", Vector4(_him.x, _him.y + 0.2, _him.z, reach if _hg >= 0.0 else 0.0))  # the things by the path catch it too
		RenderingServer.global_shader_parameter_set(&"three_lamp_color", HOEGAM_COLOUR * num("taste.warm") * e * 0.45)
		if _hg < 0.0:
			RenderingServer.global_shader_parameter_set(&"three_lamp_color", Vector3.ZERO)
	brook = num("taste.brook") * e
	_warm = num("taste.warm") * e


## The follow camera sees him clear: no grove crown near its line to him (soljae _clear_crowns' test) and no
## bamboo clump or wall close round the lens.
func open() -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam == null or ClearView.open(cam.global_position, _him)


## The world's colour: the four grains' loss everywhere; 맑음's (dull colour, veil, pale sky) until its cup,
## then cleared as a front from near to far over `taste.return` s. Eased, so a loaded save never jumps.
func _colour(dt: float, j: Dictionary) -> void:
	var lost := not back(j, "clarity")
	var want := Vector3(num("taste.fade") * (missing(j) - (1 if lost else 0)) / float(GRAINS.size() - 1), num("taste.dull") * num("taste.lost"), num("taste.veil") * num("taste.lost"))
	if _shown.x < 0.0:
		_shown = want
		_front = -1.0 if lost else 2.0  # a loaded save: as it is, at once
	_shown = _shown.move_toward(want, dt * 0.5)
	if lost:
		_front = -1.0
	elif _front < 0.0:
		_front = 0.0  # 맑음 came back another way (the studio): clear now, near to far
	elif _front < 1.0:
		_front = minf(1.0, _front + dt / maxf(num("taste.return"), 0.1))
	elif _front < 2.0:
		_front = 2.0
	var air := Vector4(_shown.x, _shown.z, _warm, num("taste.veil_far"))
	var clear := Vector4(_shown.y, minf(num("taste.sky") * num("taste.lost"), 1.0), pow(maxf(_front, 0.0), 2.2) * FRONT_FAR, minf(_front, 1.0))  # slow near, quick far
	if _front >= 2.0:
		air.y = 0.0
		clear = Vector4.ZERO
	_sky(clear.y * (1.0 if _front < 0.0 else 1.0 - smoothstep(0.7, 1.0, _front)))
	if not air.is_equal_approx(_air) or not clear.is_equal_approx(_clear):
		_air = air
		_clear = clear
		Glow.taste(air, clear)


## The sky dome is drawn after the screen pass (Glow can't reach it): its own colours go whitish, from
## the sky as the hour and the studio last set it (read back while it is still theirs).
func _sky(k: float) -> void:
	if _baked == null or absf(k - _pale) < 0.004:
		return
	if _pale <= 0.0:
		_base = []
		for m: ShaderMaterial in _baked._all:
			var h: Variant = m.get_shader_parameter(&"horizon")
			var z: Variant = m.get_shader_parameter(&"zenith")
			if h is Vector3 and z is Vector3:
				_base = [h, z]
				break
	_pale = k
	if _base.size() == 2:
		_baked.set_uniform(&"horizon", (_base[0] as Vector3).lerp(SKY_PALE, k))
		_baked.set_uniform(&"zenith", (_base[1] as Vector3).lerp(SKY_PALE * 0.92, k))


## The two small cameras: up from the tea at his eyes (the sky round his head), and the far look at 이슬터.
func _aim(vista: VistaTea) -> void:
	var eyes := vista.eyes()
	var mc := _mirror.get_child(0) as Camera3D
	var fwd := vista._at.basis.z
	mc.global_position = eyes + fwd * MIRROR_OUT.z + Vector3(0, MIRROR_OUT.y, 0)  # ponytail: a portrait from over the cup, not a true reflection (his chin hid his eyes from the tea)
	mc.look_at(eyes, Vector3.UP)


## The look into the cup held in his two hands, as he sees it: down from his eyes into the tea, the bowl and the
## two hands round it (his body off this camera: VistaTea.pov), the sleeve ends coming in from the frame's
## foot, the mat and grass before his knees soft.
func camera(vista: VistaTea, cam: Camera3D) -> void:
	var look := vista._age - VistaTea.DONE
	if look <= 0.0:
		return
	var c := vista._cup.global_position + Vector3(0, VistaTea.BOWL_FILL_Y, 0)  # the water in the bowl
	var k := clampf(look / num("taste.look"), 0.0, 1.0)
	var eye := c + vista._at.basis * LOOK_EYE
	cam.global_position = eye.lerp(c, 0.08 * k)  # a slow lean in
	cam.look_at(c + vista._at.basis * LOOK_AIM, Vector3.UP)
	cam.fov = LOOK_FOV  # Player.place_camera sets it back after the scene
	if _look_cam == null:
		_look_cam = cam
		_look_mask = cam.cull_mask
		cam.cull_mask &= ~POV_LAYER
		vista.pov(true)
		_attrs = cam.attributes
		var base: CameraAttributes = _attrs if _attrs else cam.get_world_3d().camera_attributes
		if base is CameraAttributesPractical:  # keep the scene's exposure: only the blur is added
			var d := base.duplicate() as CameraAttributesPractical
			for pr: String in ["dof_blur_far_enabled", "dof_blur_far_distance", "dof_blur_far_transition", "dof_blur_amount"]:
				d.set(pr, _dof.get(pr))
			_dof = d
		cam.attributes = _dof


func _cue(name: String) -> void:
	var audio := get_tree().root.get_node_or_null("Audio") if is_inside_tree() else null
	if audio:
		audio.call("cue", name)


func state() -> Dictionary:
	return {"on": _on, "clear_cup": clear_cup, "shown": [snappedf(_shown.x, 0.01), snappedf(_shown.y, 0.01), snappedf(_shown.z, 0.01)], "front": snappedf(_front, 1.0), "walked": snappedf(_walked, 0.1), "hoegam": snappedf(_hg, 0.1)}
