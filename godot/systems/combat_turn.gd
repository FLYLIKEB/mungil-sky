# Area-end duel in turns (owner 2027-01-01, no original function): a person, not an animal, spars with 문길.
class_name CombatTurn
extends RefCounted
## Animals are always fought in real time (systems/combat.gd). This is only for
## the person who closes an area once its errand is done: systems/duels.json
## names them (now only 후루타 오리베, 이슬터, after questDone 1; the original's
## story_b01_c "오리베 전투 해결"). It is a 대련: nobody dies, the loser bows.
## A round: 문길 picks a skill (the level opens more), then the foe shows its
## move on the ground (lane = a straight cut, green fan = thrown glaze, ring =
## an overhead drop), 문길 answers (회피 / 막기 / 받아치기, 받아치기 only in the
## gold moment) and the blow lands as answered. The tour (autoplay) picks and
## answers by itself. Lines come from the story room (lines.json
## duel.<id>.before|after|lost.<n>); with none the duel is told by the bodies.
## Level = 1 + errands done + duels won (read from the save, nothing extra kept
## but j.duels[id] = true once won).
## "mode": "endure" (무진, 확정 대본 §6): no skills, only 회피 / 막기 through his
## plan; after each blow a short beat shows 베기 alone, and striking first ends it
## (he lowers his sword). A "cast" duel uses a systems/cast person: after meeting
## "heard" they wait at foe_at and the duel opens when 문길 comes "near"; the
## lines are that person's npc.<id>.<n> (before / held / after).

static var on := true  # tune combat.duel
const DATA := "res://systems/duels.json"
## id, button id, level it opens at, the one-word name shown when used
const SKILLS := [["cut", "tbCut", 1, "베기"], ["breath", "tbBreath", 1, "숨 고르기"], ["fire", "tbFire", 2, "여우불"], ["wind", "tbWind", 4, "바람 가르기"]]
const ANSWERS := {"tbDodge": "dodge", "tbBlock": "block", "tbCounter": "counter"}
## share of the blow that lands, by the move's tell: dodge, block, counter (in the gold)
const TAKE := {"lane": [0.5, 0.3, 0.0], "fan": [0.0, 0.6, 1.0], "ring": [0.5, 0.0, 0.5]}
const BEST := {"lane": "counter", "fan": "dodge", "ring": "block"}
const ANSWER_BACK := {"lane": 5.0, "ring": 3.0}  # what a good 받아치기 gives back
const STYLE := {"lane": "rush", "fan": "sweep", "ring": "slam"}  # CombatFx tells
const WIND := 1.15    # s the foe winds up (the last parry_window of it is gold)
const WIND_DROP := 1.5  # the overhead drop is slower, the sword high
const MEET := 2.2     # s walking out, the bow, the guard
const BEAT := 1.4     # stage19 (2-11): 무진 strikes his own chest after the bow, before he comes on (endure only)
const SHEATHE := "거두기"  # stage19 (2-11): the one button left once 베기 is pressed in an endure bout
const CUT_ICON := '<svg aria-hidden="true" viewBox="0 0 24 24"><path d="M5 19 19 5M15 5h4v4"></path></svg>'  # ui/web/combat_turn.html #tbCut
const CHANCE := 1.3   # s the endure beat where 베기 alone shows (striking first)

var p: Player
var j: Dictionary
var auto := false  # soljae: the tour is running (pick and answer by itself)
var cue: Callable = func(_name: String) -> void: pass  # Audio.cue
var talk: Callable = func(_lines: Array, _spot: Dictionary) -> void: pass  # soljae opens a talk
var talking: Callable = func() -> bool: return false
var duels: Dictionary = {}
var d: Dictionary = {}  # the open duel's data
var id := ""
var phase := ""   # "" | meet | pick | hero | foe | win | lost | home
var stage: Dictionary = {}  # the foe as journey.js foe fields (CombatFx, the warn/ready/swing sounds)
var level := 1
var hp := 0.0
var hp_max := 0.0
var foe_hp := 0.0
var foe_max := 1.0
var _t := 0.0
var _act := ""
var _tell := ""
var _turn := 0
var _answer := ""   # "" | dodge | block | counter | early
var _done := false  # this step's one-off has happened
var _struck := false
var _fire_cool := 0
var _wind_cool := 0
var _auto_at := 0.0
var _foe_at := Vector2.ZERO
var _hero_at := Vector2.ZERO
var _from := Vector2.ZERO
var _hero_from := Vector2.ZERO
var _path: Array[Vector2] = []  # home → its gate → the spot of the bout
var _hero_path: Array[Vector2] = []  # 문길's walk to his mark ("hero_path": out of a room by its door)
var _shot := Vector3(4.1, 2.3, 2.6)  # the camera behind 문길: back, side, up (picked clear of walls at open)
var space: Object = null  # soljae: combat.space (Combat.Field view(): nothing between the eye and the two)
var _side := Vector3.ZERO
var _cam := 0.0
var _leveled := false
var _opened := ""  # the skill this win opened
var _said := false
var _bake: Node
var _body: Node3D     # the baked resident (one mesh)
var _rest := Transform3D.IDENTITY
var _sword: Node3D
var _fx: CombatFx
var _drops: MultiMeshInstance3D
var cast: Cast  # soljae: systems/cast (a "cast" duel's body and lines)
var elder: Callable = func() -> Node3D: return null  # soljae: 센리큐 on the long bench ("elder": true)
var _end := ""      # endure: "held" | "struck"
var _low := -1.0    # endure win: when he began to lower his sword (-1 = still up)
var _beat := false  # stage19: his chest struck (the thump said once)
var _free := 0.0  # stage19: s of the meet since its talk ended (the chest beat is seen, not under the talk box)
var _sheathe := false  # stage19: #tbCut shows 거두기
var _said_n := 0
var _wait := 0.0   # s before a lost cast duel opens again
var _fw := 1.3     # s the foe walks out (longer paths walk longer, not faster)
var _hw := 0.9     # s 문길 walks to his mark
var _lean := 0.0
var _swing := 0.0   # sword pitch (0 = level forward, - = up)
var _step := 0.0    # m along the facing
var _cut: Array = []  # [MeshInstance3D, its own mesh] while "hide" trims the model (무진's floor sword: one mesh, the file untouched)
static var _trimmed := {}  # mesh -> the same mesh without the "hide" box


func _init(walker: Player, journey: Dictionary, baked: Node) -> void:
	p = walker
	j = journey
	_bake = baked
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	if data is Dictionary:
		for k: String in data:
			if data[k] is Dictionary:
				duels[k] = data[k]


## Level from the save: errands done and duels won.
static func level_of(journey: Dictionary) -> int:
	var n := 1
	for key: String in ["questDone", "duels"]:
		var m: Variant = journey.get(key)
		if m is Dictionary:
			for v: Variant in (m as Dictionary).values():
				n += 1 if v == true else 0
	return n


## The duel that opens here now (its area's errand done, not yet won), or "".
## stage17: none after the sword is melted (06-empty-room: every spar is over the sword, and all come before 6-8).
func due(ground: int) -> String:
	if not on or Journey.calm(j):
		return ""
	for k: String in duels:
		var x: Dictionary = duels[k]
		var won: bool = j.get("duels") is Dictionary and (j.duels as Dictionary).get(k) == true
		if x.has("after_quest") and int(x.island) == ground and (Acts.open(j, "duel", k) if Acts.has("duel", k) else Tour._flag(j, "questDone", int(x.after_quest))) and not won:  # stage18: oribe after the three shards (acts.json)
			return k
	return ""


## Lines of the story room for this duel moment ("before" | "after" | "lost"), [[speaker, line], ...].
func lines(moment: String) -> Array:
	if d.has("cast"):
		return _cast_lines(moment)
	if d.has("truce") and moment != "before":  # 센리큐: the spar is over, the sword put up: his waiting line (the game's own)
		j.truce = str(d.truce)
		return QuestTalk.conversation(j)
	var out: Array = []
	for n in range(1, 9):
		var text := StoryLive.t("%s.%s.%d" % [str(d.lines), moment, n], "")
		if text == "":
			break
		var cut := text.find("　")
		out.append([text.substr(0, cut), text.substr(cut + 1)] if cut > 0 and cut <= 14 else [str(d.name), text])
	return out


## Start the duel `which` (soljae: right after the talk that closes the area).
func open(which: String) -> bool:
	if phase != "" or not duels.has(which) or p.ground != int((duels[which] as Dictionary).island):
		return false
	id = which
	d = duels[which]
	var q := _person()
	_body = (q.node as Node3D) if not q.is_empty() else (elder.call() as Node3D) if bool(d.get("elder", false)) else (_find(_bake, str(d.get("node", ""))) as Node3D)
	if _body == null:
		push_warning("CombatTurn: no body for " + which)
		return false
	if not q.is_empty():
		q.still = true  # Cast.update keeps off the body while the duel moves it
	if d.has("hide"):
		_trim(_body, AABB(_v3(d.hide[0]), _v3(d.hide[1]) - _v3(d.hide[0])))
	_rest = _body.global_transform
	_foe_at = _xz(d.foe_at) if d.has("foe_at") else Vector2(_rest.origin.x, _rest.origin.z)  # none: where they sit
	_hero_at = _xz(d.hero_at)
	var u := (_hero_at - _foe_at).normalized()
	_side = Vector3(u.y, 0.0, -u.x)
	_from = Vector2(_rest.origin.x, _rest.origin.z)
	_hero_from = Vector2(p.x, p.z)
	_path = [_from]
	for w: Array in d.get("path", []):
		_path.append(Vector2(float(w[0]), float(w[1])))
	_path.append(_foe_at)
	_shot = _pick_shot()
	var length := 0.0
	for n in range(1, _path.size()):
		length += _path[n - 1].distance_to(_path[n])
	_fw = maxf(1.3, length / 2.4)
	_hero_path = [_hero_from]
	for w: Array in d.get("hero_path", []):
		_hero_path.append(Vector2(float(w[0]), float(w[1])))
	_hero_path.append(_hero_at)
	length = 0.0
	for n in range(1, _hero_path.size()):
		length += _hero_path[n - 1].distance_to(_hero_path[n])
	_hw = maxf(0.9, length / 3.5)
	_dress()
	level = level_of(j)
	hp_max = 24.0 + 3.0 * (level - 1)
	hp = hp_max
	foe_max = float(d.get("hp", (d.plan as Array).size()))  # endure: the bar is the blows left
	foe_hp = foe_max
	_end = ""
	_low = -1.0
	_beat = false
	_free = 0.0
	_said_n = 0
	_turn = 0
	_fire_cool = 0
	_wind_cool = 0
	_leveled = false
	_opened = ""
	_said = false
	stage = {"type": str(d.name), "hp": 1.0, "active": true, "wind": 0.0, "swing": 0.0, "hit": 0.0, "block": 0.0, "broken": 0.0, "contact": 0.0, "style": "sweep", "reach": 2.4, "angle": 0.0}
	_place(_from)
	if bool(d.get("cut_in", false)):
		_cam = 1.0  # the talk was indoors: cut to the duel shot, no glide through the walls
	_go("meet")
	cue.call("select")
	_hud("act", "hidden", true)
	_hud("stick", "hidden", true)
	_hud("tb", "hidden", false)
	_hud("tbWin", "hidden", true)
	_hud("tbUp", "hidden", true)
	_hud("tbAns", "hidden", true)
	_hud("tbName", "text", "")
	var before := lines("before")
	if not before.is_empty():
		talk.call(before, {})
	return true


func endure() -> bool:
	return str(d.get("mode", "")) == "endure"


## A "cast" duel's person in systems/cast ({} for a baked resident).
func _person() -> Dictionary:
	return cast.person(str(d.cast)) if cast != null and d.has("cast") else {}


## [x, z] in the world or {u, v} on the 안개산 spur.
static func _xz(a: Variant) -> Vector2:
	if a is Dictionary:
		return Anhaesan.world(float(a.u), float(a.v))
	return Vector2(float(a[0]), float(a[1]))


## soljae _bye: a cast person whose meeting `heard` just ended goes to their duel spot and waits.
func heard() -> void:
	if cast == null or not on:
		return
	for k: String in duels:
		var x: Dictionary = duels[k]
		if not x.has("cast") or _won(k):
			continue
		var q := cast.person(str(x.cast))
		if not q.is_empty() and int(cast.progress.get(x.cast, 0)) == int(x.heard) and not x.has("_home"):
			x._home = Transform3D(Basis(Vector3.UP, float(q.angle)), q.at)
			var at := _xz(x.foe_at)
			var to := _xz(x.hero_at) - at
			cast.move(q, Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), Vector3(at.x, Terrain.height(int(x.island), at.x, at.y), at.y)))


## combat.gd press (베기 / 강타 beside the guest): a "drawn" duel opens once its flag is set
## (센리큐: j.introduced, his name told); true = it opened, no instant truce.
func drawn() -> bool:
	if not on or phase != "":
		return false
	for k: String in duels:
		var x: Dictionary = duels[k]
		if x.has("drawn") and Tour._t(j.get(x.drawn)) and not _won(k) and str(j.get("truce", "")) == "" and p.ground == int(x.island):
			return open(k)
	return false


func _won(k: String) -> bool:
	return j.get("duels") is Dictionary and (j.duels as Dictionary).get(k) == true


## A waiting cast duel, or one after a memory ("after_memory", its "near_at"), opens when 문길
## comes near. soljae only runs this with no tea or making open, so the bout never starts
## under the tour's brewing (the memory talk can end while the tour still has a making open).
func _watch(dt: float) -> void:
	_wait = maxf(0.0, _wait - dt)
	if not on or _wait > 0.0 or talking.call():
		return
	for k: String in duels:
		var x: Dictionary = duels[k]
		if _won(k) or not (x.has("_home") or (x.has("after_memory") and Tour._flag(j, "memories", int(x.after_memory)) and Acts.open(j, "duel", k))):
			continue
		var at := _xz(x.get("near_at", x.foe_at))
		if Vector2(p.x - at.x, p.z - at.y).length() < float(x.get("near", 4.5)) and p.ground == int(x.island):
			open(k)
			return


## A cast person's lines npc.<id>.<n> for the duel's "before" / "held" / "after".
func _cast_lines(key: String) -> Array:
	var q := _person()
	return cast._lines(q, d.get(key, []) as Array) if not q.is_empty() and d.has(key) else []


static func _find(n: Node, want: String) -> Node:
	if n == null:
		return null
	if str(n.name) == want:
		return n
	for c: Node in n.get_children():
		var f := _find(c, want)
		if f != null:
			return f
	return null


## The wooden sword in the right hand, the tells and the glaze drops (made once per duel body).
## night-gfx 09: lit like the world (render/garden/prop.gdshader: the bake's sun, sky light, shadow and fog) with
## the common ink line; a real steel blade ("blade" in duels.json, up to 1.2 m) is a curved, ridged 칼날 with a
## guard and a wrapped grip, so its two faces catch the light differently and its edge reads. Staffs stay a bar.
const PROP_SHADER := preload("res://render/garden/prop.gdshader")


func _dress() -> void:
	var steel := str(d.get("blade", ""))  # a real sword's steel; "" = the pale oak 목검
	var long := float(d.get("length", 1.02))  # 요괴 다인's staff is longer than a sword
	var katana := steel != "" and long <= 1.2
	if _sword != null and is_instance_valid(_sword) and bool(_sword.get_meta("katana", false)) != katana:
		_sword.queue_free()
		_sword = null
	if _sword == null or not is_instance_valid(_sword):
		_sword = Node3D.new()
		_sword.name = str(d.name) + " 칼"
		_sword.set_meta("katana", katana)
		var blade := MeshInstance3D.new()
		blade.name = "blade"
		blade.material_override = _lit(Color(0.66, 0.5, 0.31))
		_sword.add_child(blade)
		var grip := MeshInstance3D.new()
		grip.name = "grip"
		grip.material_override = _lit(Color(0.2, 0.17, 0.15))
		_sword.add_child(grip)
		if katana:
			var guard := MeshInstance3D.new()
			guard.name = "guard"
			var tsuba := CylinderMesh.new()
			tsuba.top_radius = 0.042
			tsuba.bottom_radius = 0.042
			tsuba.height = 0.012
			tsuba.radial_segments = 12
			tsuba.rings = 1
			var tm := ArrayMesh.new()  # an ArrayMesh: the ink line (Toon._hull_mesh) reads surfaces, not a PrimitiveMesh
			tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tsuba.get_mesh_arrays())
			guard.mesh = tm
			guard.rotation = Vector3(PI * 0.5, 0.0, 0.0)
			guard.position = Vector3(0.0, 0.0, 0.045)
			guard.material_override = _lit(Color(0.16, 0.13, 0.1))
			_sword.add_child(guard)
	if _sword.get_parent() != _body:
		if _sword.get_parent():
			_sword.get_parent().remove_child(_sword)
		_body.add_child(_sword)
	var blade_mi := _sword.get_node("blade") as MeshInstance3D
	var grip_mi := _sword.get_node("grip") as MeshInstance3D
	((blade_mi.material_override as ShaderMaterial)).set_shader_parameter(&"albedo", Color.hex(("%sff" % steel).hex_to_int()) if steel != "" else Color(0.66, 0.5, 0.31))
	if katana:
		blade_mi.mesh = _katana(long * 0.78)
		blade_mi.position = Vector3(0.0, 0.0, 0.052)
		grip_mi.mesh = _grip(long * 0.24)
		grip_mi.position = Vector3(0.0, 0.0, 0.04)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(0.05, 0.056, long)
		blade_mi.mesh = box
		blade_mi.position = Vector3(0.0, 0.0, long * 0.41)
		var g := BoxMesh.new()
		g.size = Vector3(0.04, 0.044, 0.24)
		grip_mi.mesh = g
		grip_mi.position = Vector3(0.0, 0.0, -0.08)
	if _sword.is_inside_tree():
		for mi: Node in _sword.get_children():
			var hull := mi.get_node_or_null("toon hull")
			if hull:
				hull.free()  # the mesh may have changed (another duel's blade)
			Toon._add_hull(mi as MeshInstance3D)


	var at: Array = d.get("sword", [-0.26, 0.98, 0.16])
	_sword.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
	_sword.visible = false
	if _fx == null or not is_instance_valid(_fx):
		_fx = CombatFx.new()
		_drops = _fx._instanced(CombatFx._surface(CombatFx._icosahedron()), 0x7fb04a, 0.95, 14)
		_body.get_parent().add_child(_fx)
	_fx.visible = false


## Hud.pressed ids of the duel (tb*).
func press(button: String) -> void:
	if phase == "pick" and endure() and button == "tbCut":
		_go("yield")  # stage19 (2-11): no blade lands on 무진: he lowers his sword and waits, the neck given
		cue.call("select")
		_hud("tbName", "text", "")
	elif phase == "yield" and button == "tbCut":
		cue.call("ceramic")  # 거두기: the bout goes on (only blocking and dodging to its end)
		_foe_turn()
	elif phase == "pick":
		for s: Array in SKILLS:
			if s[1] == button and _open(s) and (not endure() or s[0] == "cut"):
				_act = s[0]
				_go("hero")
				cue.call("select")
				_hud("tbName", "text", s[3])
	elif phase == "foe" and ANSWERS.has(button) and not (endure() and button == "tbCounter") and _answer == "" and _tell != "" and Journey._n(stage.get("wind")) > 0.0:
		var a: String = ANSWERS[button]
		_answer = "early" if a == "counter" and not _gold() else a
		if a == "dodge":
			j.dodge = 0.42
			cue.call("dodge")
		elif a == "block":
			cue.call("seal")


func _open(s: Array) -> bool:
	return level >= int(s[2]) and not (s[0] == "fire" and _fire_cool > 0) and not (s[0] == "wind" and _wind_cool > 0)


## The answer that takes least of this blow (its "take" row, else the tell's).
func _best() -> String:
	var m: Dictionary = (d.moves as Dictionary).get(_act, {})
	if not m.has("take"):
		return BEST.get(_tell, "")
	var row: Array = m.take
	return ["dodge", "block", "counter"][row.find(row.min())]


## endure won (held to the end or struck first): the held line, the sword lowered, the after lines, home.
func _endure_end() -> void:
	if _said_n == 0:
		_said_n = 1
		var held := _cast_lines("held") if _end == "held" else []
		if not held.is_empty():
			talk.call(held, _talk_spot())
			return
	if _low < 0.0:
		_low = _t  # the talk is over (update holds while it is open): now he lowers it
		cue.call("ceramic")
	if _said_n == 1 and _t - _low > 1.5:
		_said_n = 2
		var after := _cast_lines("after")
		if not after.is_empty():
			talk.call(after, _talk_spot())
			return
	if _said_n == 2 and _t - _low > 1.7:
		_go("home")


func _gold() -> bool:
	var w := Journey._n(stage.get("wind"))
	return w > 0.0 and w <= Journey.parry_window(j)  # a drunk 황차 (roast) widens it, as in the real-time fight


## One frame. True while the duel owns the frame (no stick, no real-time fight, no tour walk).
func update(dt: float) -> bool:
	if phase == "":
		_watch(dt)
	if phase == "":
		return false
	_t += dt
	for k: String in ["slash", "dodge", "hurt", "impact", "counter", "combo"]:
		j[k] = maxf(0.0, Journey._n(j.get(k)) - dt)
	for k: String in ["hit", "swing", "block"]:
		stage[k] = maxf(0.0, Journey._n(stage.get(k)) - dt)
	if p.ground != int(d.island):  # the tour flew off mid-bout (or 문길 fell): no bout, the body home
		_finish()
		return false
	_free = 0.0 if talking.call() else _free + dt
	if talking.call():
		_pose_foe(dt)
		_ui()
		return true
	match phase:
		"meet":
			var k := smoothstep(0.0, _fw, _t)
			_walk(_along(smoothstep(0.0, _hw, _t), _hero_path))
			_place(_along(k))
			if _t > maxf(_fw, _hw) + MEET - 1.3 and (not endure() or _free > BEAT):
				if endure():
					_foe_turn()
				else:
					_pick()
		"pick":
			if endure():
				if _t > CHANCE:  # he did not strike: the next blow (the tour never strikes first)
					_foe_turn()
			elif auto and _t > _auto_at:
				press(_auto_skill())
		"hero":
			_hero_step()
		"foe":
			_foe_step()
		"win" when endure():
			_endure_end()
		"win":
			if _t > 1.0 and not _done:
				_done = true
				cue.call("build" if _leveled else "ceramic")
			if _t > 3.6 and not _said:
				_said = true
				var after := lines("after")
				if not after.is_empty():
					talk.call(after, _talk_spot())
			if _t > 3.6:
				_go("home")
		"lost":
			if _t > 2.6 and not _said:
				_said = true
				var sorry := lines("lost")
				if not sorry.is_empty():
					talk.call(sorry, _talk_spot())
			if _t > 2.6:
				_go("home")
		"home":
			var k := smoothstep(0.0, _fw * 1.2, _t)
			_place(_along(1.0 - k))
			if _t > _fw * 1.2 + 0.1:
				_finish()
				return false
	_pose_foe(dt)
	if phase != "home":
		p.heading = atan2(_foe_at.x - p.x, _foe_at.y - p.z)
		var eye := _eye(_shot, _ground())
		p.yaw = atan2(eye.x - p.x, eye.z - p.z)  # the orbit camera waits where the duel's shot is: no swing when it hands back
	_ui()
	return true


## A point k (0..1) of the way along the walk out, by length.
func _along(k: float, path: Array[Vector2] = _path) -> Vector2:
	var total := 0.0
	for n in range(1, path.size()):
		total += path[n - 1].distance_to(path[n])
	var left := clampf(k, 0.0, 1.0) * total
	for n in range(1, path.size()):
		var seg := path[n - 1].distance_to(path[n])
		if left <= seg or n == path.size() - 1:
			return path[n - 1].lerp(path[n], clampf(left / maxf(seg, 0.001), 0.0, 1.0))
		left -= seg
	return path[path.size() - 1]


## The first shoulder shot with nothing between the eye and the two (walls, posts, canopies).
func _pick_shot() -> Vector3:
	var shots := [Vector3(4.1, 2.3, 2.6), Vector3(4.1, -2.3, 2.6), Vector3(3.6, 3.0, 2.2), Vector3(3.6, -3.0, 2.2), Vector3(3.3, 1.5, 2.5), Vector3(3.3, -1.5, 2.5), Vector3(4.4, 0.9, 3.6), Vector3(4.4, -0.9, 3.6), Vector3(3.0, 0.6, 4.4)]
	if d.has("shots") or d.has("shot"):  # this place's own shoulder shots first (요괴 다인: up over the tall grass)
		var own: Array = []
		for v: Array in d.get("shots", [d.get("shot")]):
			own.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
		shots = own + shots
	if space == null or d.has("shot"):  # "shot": this place's one (센리큐 sits inside the hall's fight solids, where view() sees only walls)
		return shots[0]
	var g := int(d.island)
	var a := Vector3(_hero_at.x, Terrain.height(g, _hero_at.x, _hero_at.y) + 0.73, _hero_at.y)
	var b := Vector3(_foe_at.x, Terrain.height(g, _foe_at.x, _foe_at.y) + 0.9, _foe_at.y)
	for s: Vector3 in shots:
		var e := _eye(s, a.y - 0.73)
		if space.call("view", g, a, b, e) and space.call("view", g, a, a.lerp(b, 0.5), e):
			return s
	return shots[shots.size() - 1]


## The ground under 문길's mark (the eye is set from it, not from 문길 still walking out of a room).
func _ground() -> float:
	return Terrain.height(int(d.island), _hero_at.x, _hero_at.y)


func _eye(s: Vector3, ground: float) -> Vector3:
	var u := (_foe_at - _hero_at).normalized()
	var e := _hero_at - u * s.x + Vector2(_side.x, _side.z) * s.y
	return Vector3(e.x, ground + s.z, e.y)


func _talk_spot() -> Dictionary:
	if not _person().is_empty():
		return cast.spot(str(d.cast))  # the person's own eye height (seated 무진)
	var face := atan2(_hero_at.x - _foe_at.x, _hero_at.y - _foe_at.y)
	var y := _rest.origin.y if d.has("face") else Terrain.height(int(d.island), _foe_at.x, _foe_at.y)
	return {"x": _foe_at.x, "z": _foe_at.y, "face": y + float(d.get("face", 1.6)), "angle": face}


## The tour's pick: breathe when low, the strongest open skill otherwise.
func _auto_skill() -> String:
	if hp < hp_max * 0.45:
		return "tbBreath"
	for s: Array in [SKILLS[3], SKILLS[2], SKILLS[0]]:
		if _open(s):
			return s[1]
	return "tbCut"


func _go(next: String) -> void:
	phase = next
	_t = 0.0
	_done = false


func _walk(at: Vector2) -> void:
	p.x = at.x
	p.z = at.y


func _place(at: Vector2) -> void:
	stage.x = at.x
	stage.z = at.y


func _pick() -> void:
	_go("pick")
	_act = ""
	_tell = ""
	_auto_at = 0.9 + 0.25 * (_turn % 2)
	cue.call("select")


func _hero_step() -> void:
	var toward := _hero_at.lerp(_foe_at, 0.3)
	match _act:
		"cut", "fire", "wind":
			var out := smoothstep(0.0, 0.22, _t) * (1.0 - smoothstep(0.6, 0.9, _t))
			_walk(_hero_at.lerp(toward, out * (0.35 if _act == "fire" else 1.0)))
			if _t > 0.16 and not _done and Journey._n(j.get("slash")) <= 0.0:
				j.slash = 0.38
				j.combo = 3 if _act == "wind" else (2 if _turn % 2 == 1 or _act == "fire" else 1)
			if _t > 0.34 and not _done:
				_done = true
				match _act:
					"cut" when endure():  # struck first: the cut lands, he lowers his sword
						stage.hit = 0.24
						cue.call("slash")
						cue.call("hit")
					"cut":
						_damage_foe(6.0)
						cue.call("slash")
					"fire":
						_fire_cool = 2
						cue.call("splash")
						_damage_foe(10.0)
					"wind":
						_wind_cool = 2
						cue.call("slash")
						_damage_foe(13.0)
		"breath":
			if not _done:
				_done = true
				hp = minf(hp_max, hp + 9.0)
				cue.call("drink")
	if _t > 1.05:
		_walk(_hero_at)
		if endure():
			_end = "struck"
			_win()
		elif foe_hp <= 0.0:
			_win()
		else:
			_foe_turn()


func _damage_foe(dmg: float) -> void:
	foe_hp = maxf(0.0, foe_hp - dmg)
	stage.hit = 0.24
	cue.call("hit")


func _foe_turn() -> void:
	_fire_cool = maxi(0, _fire_cool - 1)
	_wind_cool = maxi(0, _wind_cool - 1)
	var plan: Array = d.plan
	if endure() and _turn >= plan.size():  # held to the end
		_end = "held"
		_win()
		return
	_act = str(plan[_turn % plan.size()])
	_turn += 1
	var m: Dictionary = (d.moves as Dictionary).get(_act, {})
	_tell = str(m.get("tell", ""))
	_answer = ""
	_struck = false
	_go("foe")
	_hud("tbName", "text", "")


## The foe's turn: each move is read from its body and the mark on the ground.
func _foe_step() -> void:
	var m: Dictionary = (d.moves as Dictionary).get(_act, {})
	stage.angle = atan2(p.x - float(stage.x), p.z - float(stage.z))
	if _tell == "":  # 차 한 모금 (sip): the tea man's breath; no blow, a free turn
		if _t > 0.5 and not _done:
			_done = true
			foe_hp = minf(foe_max, foe_hp + float(m.get("heal", 0)))
			cue.call("drink")
		if _t > 1.8:
			_pick()
		return
	var wind := WIND_DROP if _tell == "ring" else WIND
	stage.style = STYLE[_tell]
	stage.reach = float(m.get("reach", 2.4))
	if auto and _answer == "" and _t > 0.35:
		var best := _best()
		if best != "counter" or _gold():
			press({"dodge": "tbDodge", "block": "tbBlock", "counter": "tbCounter"}[best])
	if _t < wind:
		stage.wind = wind - _t
		return
	stage.wind = 0.0
	if not _struck:
		_struck = true
		stage.swing = 0.35
		var row: Array = m.get("take", TAKE[_tell])
		var share := 1.0
		match _answer:
			"dodge": share = row[0]
			"block": share = row[1]
			"counter": share = row[2]
		var dmg := float(m.get("hit", 6)) * share
		hp = maxf(0.0, hp - dmg)
		if _answer == "block" or (_answer == "counter" and share < 1.0):
			stage.block = 0.2   # the ward ring and pale sparks: the blow was met
			j.slash = 0.3
			j.combo = 1
			cue.call("parry")
		elif _answer == "dodge" and share < 0.01:
			cue.call("dodge")
		else:
			j.hurt = 0.5
			j.impact = 0.3
			cue.call("hit")
		if _answer == "counter" and ANSWER_BACK.has(_tell) and share < 1.0:
			j.counter = 0.5
			j.slash = 0.38
			_damage_foe(float(ANSWER_BACK[_tell]))
	if _t > wind + 1.0:
		if endure() and hp > 0.0 and not _done:
			_done = true
			foe_hp = maxf(0.0, foe_hp - 1.0)  # one blow fewer to hold
		if hp <= 0.0:
			_lose()
		elif foe_hp <= 0.0 and not endure():
			_win()
		else:
			_pick()


## The foe's body this frame: the baked mesh moved as a whole (step, turn, lean), the sword on its own pivot.
func _pose_foe(dt: float) -> void:
	if _body == null:
		return
	var face := atan2(p.x - float(stage.x), p.z - float(stage.z))
	var lean := 0.0
	var swing := -1.0  # guard: the point up at 문길's eyes
	var step := 0.0
	var twist := 0.0
	var t := _t
	var wind := Journey._n(stage.get("wind"))
	match phase:
		"meet":
			swing = -1.4
			if t < _fw:
				var next := _along(smoothstep(0.0, _fw, t + 0.15))
				if next.distance_to(Vector2(float(stage.x), float(stage.z))) > 0.02:
					face = atan2(next.x - float(stage.x), next.y - float(stage.z))
			var bow := maxf(_fw, _hw) + 0.05
			if t > bow and t < bow + 0.6:  # the bow before the bout
				lean = 0.38 * sin(PI * (t - bow) / 0.6)
				swing = 0.9
			elif endure() and t > bow + 0.6 and _free > 0.25 and _free < 1.05:  # stage19 (2-11): once the talk is over, the hilt struck to his own chest, then he comes on
				var k := sin(PI * (_free - 0.25) / 0.8)
				swing = lerpf(-1.4, 1.5, k)
				lean = -0.26 * k  # chest out to the blow
				twist = 0.45 * k
				step = 0.18 * k  # and a half step in
				if not _beat and _free > 0.65:
					_beat = true
					cue.call("hit")
		"foe":
			match _tell:
				"lane":  # a straight cut: draw back, then the long step in
					if wind > 0.0:
						lean = -0.1
						swing = -0.2
						step = -0.15
					else:
						var k := smoothstep(0.0, 0.14, t - WIND) * (1.0 - smoothstep(0.35, 0.8, t - WIND))
						step = 0.55 * k
						lean = 0.14 * k
						swing = -0.2 + 0.25 * k
				"fan":  # the glaze thrown from the bowl hand: a turn away, then the fling
					if wind > 0.0:
						twist = -0.6 * smoothstep(0.0, 0.5, t)
						swing = 0.6
					else:
						var k := smoothstep(0.0, 0.12, t - WIND) * (1.0 - smoothstep(0.4, 0.9, t - WIND))
						twist = -0.6 + 1.1 * k
						swing = 0.6
				"ring":  # the overhead drop: the sword high, then down with a hop
					if wind > 0.0:
						swing = -2.4 * smoothstep(0.0, 0.5, t)
						lean = -0.12
					else:
						var k := smoothstep(0.0, 0.12, t - WIND_DROP)
						var back := 1.0 - smoothstep(0.45, 0.95, t - WIND_DROP)
						swing = lerpf(-2.4, 0.45, k) * back + -0.5 * (1.0 - back)
						step = 0.4 * k * back
						lean = 0.3 * k * back
				"":  # the sip: sword lowered, a tilt back to drink
					swing = 0.9
					lean = -0.2 * sin(PI * clampf((t - 0.2) / 1.2, 0.0, 1.0))
		"yield":  # stage19 (2-11): the sword lowered, the head bowed: the neck given to 문길's blade
			swing = lerpf(-1.0, 1.1, smoothstep(0.0, 0.8, t))
			lean = 0.75 * smoothstep(0.5, 1.3, t)  # deeper than the 'win' bow (0.5): the neck given, not a greeting
		"win" when endure():  # 무진 lowers his sword once the held line is said, then bows his head
			var k := 0.0 if _low < 0.0 else smoothstep(0.0, 0.9, t - _low)
			swing = lerpf(-1.0, 1.1, k)
			lean = 0.22 * smoothstep(0.9, 1.5, t - _low) if _low >= 0.0 else 0.0
		"win":  # 문길 won: the sword down, a deep bow, held
			swing = 1.1
			lean = 0.5 * smoothstep(0.6, 1.3, t) * (1.0 - smoothstep(3.0, 3.6, t))
		"lost":  # he won: the sword down, a nod
			swing = 1.1
			lean = 0.2 * sin(PI * clampf((t - 0.4) / 1.0, 0.0, 1.0))
		"home":
			swing = 1.1
			var next := _along(1.0 - smoothstep(0.0, _fw * 1.2, t + 0.15))
			face = atan2(next.x - float(stage.x), next.y - float(stage.z)) if t < _fw * 1.2 - 0.2 else _rest.basis.get_euler().y
	if Journey._n(stage.get("hit")) > 0.0:  # struck: a jolt back
		var r := Journey._n(stage.get("hit")) / 0.24
		lean -= 0.18 * r
		step -= 0.12 * r
	var reach := float(d.get("length", 1.02)) * 0.82  # autoplay-story: the blade's tip from the hand
	swing = minf(swing, asin(clampf((_sword.position.y - 0.02) / reach, 0.0, 1.0)))  # lowered, the tip rests on the floor (a seated hand holds it at the knee)
	var k := 1.0 - exp(-14.0 * dt)
	_lean = lerpf(_lean, lean, k)
	_swing = lerp_angle(_swing, swing, k)
	_step = lerpf(_step, step, k)
	var at := Vector3(float(stage.x), 0.0, float(stage.z)) + Vector3(sin(face), 0.0, cos(face)) * _step
	at.y = _rest.origin.y if bool(d.get("keep_y", false)) else Terrain.height(int(d.island), at.x, at.z)  # 센리큐 stays on his bench
	if (phase == "meet" or phase == "home") and _path[0].distance_to(_foe_at) > 0.1:
		var walk := _fw if phase == "meet" else _fw * 1.2
		at.y += 0.03 * absf(sin(_t * 9.0)) * (1.0 - smoothstep(walk - 0.1, walk + 0.05, _t))  # walking
	var sc := _rest.basis.get_scale()
	_body.global_transform = Transform3D(Basis(Vector3.UP, face + twist) * Basis(Vector3.RIGHT, _lean) * Basis.from_scale(sc), at)
	_sword.visible = phase != "" and phase != "home"
	_sword.rotation = Vector3(_swing, -0.35, 0.0)  # a little out from the body, so it is seen beside the coat
	if d.has("tilt"):  # autoplay-story: a seated hand at the knee: the raised blade leans out past the face (duels.json "tilt", rad)
		_sword.basis = Basis(Vector3.BACK, float(d.tilt)) * _sword.basis
	_fx_update()


func _fx_update() -> void:
	var fighting := phase == "foe" and _tell != ""
	_fx.visible = fighting or Journey._n(stage.get("hit")) > 0.0
	if _fx.visible:
		var f := stage.duplicate()
		f.hp = 1.0
		_fx.update(Time.get_ticks_msec() / 1000.0, p, j, f, Terrain.height(int(d.island), float(stage.x), float(stage.z)))
		if _tell == "fan":
			var m: Dictionary = (d.moves as Dictionary).get(_act, {})
			var hex := str(m.get("color", "7fb04a")).hex_to_int()
			CombatFx._tint(_fx._wedge, CombatFx.GOLD if _gold() and not endure() else hex)
	var throw := phase == "foe" and _tell == "fan" and _t > WIND and _t < WIND + 0.6
	_drops.visible = throw
	if throw:
		var u := (_t - WIND) / 0.6
		var mm := _drops.multimesh
		for n in mm.instance_count:
			var a := -0.55 + 1.1 * float(n) / float(mm.instance_count - 1)
			var r := 0.3 + u * (2.2 + 0.25 * sin(n * 5.1))
			var pos := Vector3(sin(a) * r, 1.0 - 0.9 * u * u + 0.35 * sin(PI * u), cos(a) * r)
			mm.set_instance_transform(n, CombatFx._matrix(pos, Vector3(n, u * 3.0, 0.0), Vector3.ONE * 0.05 * (1.0 - 0.5 * u)))


func _win() -> void:
	_go("win")
	if not j.get("duels") is Dictionary:
		j.duels = {}
	(j.duels as Dictionary)[id] = true
	var was := level
	level = level_of(j)
	_leveled = level > was
	_opened = ""
	for s: Array in SKILLS:
		if int(s[2]) > was and int(s[2]) <= level:
			_opened = s[1]
	cue.call("kill")
	_hud("tbName", "text", "")
	_hud("tbAns", "hidden", true)
	_hud("tbWin", "hidden", false)
	_hud("tbUp", "hidden", not _leveled)
	_hud("tbLvUp", "text", str(level))


func _lose() -> void:
	_go("lost")
	j.hurt = 1.0
	cue.call("end")
	_hud("tbAns", "hidden", true)


func _finish() -> void:
	phase = ""
	_tell = ""
	if _body:
		_body.global_transform = _rest
	for c: Array in _cut:
		(c[0] as MeshInstance3D).mesh = c[1]
	_cut.clear()
	_hud("hud", "class:duel", false)
	var q := _person()
	if not q.is_empty():
		q.still = false
		if _won(id):  # the script's next meeting, back home (Cast.update moves him once 문길 is out of sight)
			cast.progress[str(d.cast)] = int(d.get("after_heard", int(d.heard) + 1))
			q.later = d.get("_home")
		else:
			_wait = 4.0  # lost: he waits where he sits; a breath before he raises his sword again
	if _sword:
		_sword.visible = false
	if _fx:
		_fx.visible = false
	_hud("tb", "hidden", true)
	_hud("act", "hidden", false)
	_hud("stick", "hidden", false)


## Over the orbit camera: behind 문길's shoulder, the foe up the screen (eased out for a talk and the walk home).
func camera(cam: Camera3D, dt: float) -> void:
	var want := 1.0 if phase != "" and phase != "home" and not talking.call() else 0.0
	_cam = move_toward(_cam, want, dt / 0.8)
	if _cam <= 0.0:
		return
	var k := smoothstep(0.0, 1.0, _cam)
	var me := Vector3(p.x, p.y, p.z)
	var foe := Vector3(_foe_at.x, p.y, _foe_at.y)
	var eye := _eye(_shot, _ground())
	var look := me.lerp(foe, 0.6) + Vector3.UP * 0.85
	var view := cam.get_viewport().get_visible_rect().size
	if view.x < view.y * 0.8:  # autoplay-story: a phone held upright (68° tall, ~35° wide): aim between the two, so 문길 is not cut at the left edge
		var up := Vector3.UP * 0.85
		look = eye + ((me + up - eye).normalized() + (foe + up - eye).normalized()).normalized() * eye.distance_to(look)
	var ahead := cam.global_position - cam.global_basis.z * eye.distance_to(look)
	cam.global_position = cam.global_position.lerp(eye, k)
	cam.look_at(ahead.lerp(look, k), Vector3.UP)


func _ui() -> void:
	_hud("hud", "class:duel", true)  # combat_turn.css: no 자동 여행 / 길 표식 over the spar
	_hud("tbFoeHp", "style:--v", "%d%%" % roundi(100.0 * foe_hp / foe_max))
	_hud("tbMeHp", "style:--v", "%d%%" % roundi(100.0 * hp / maxf(1.0, hp_max)))
	_hud("tbLv", "text", str(level))
	_hud("tb", "class:me", phase == "pick" or phase == "hero" or phase == "yield")
	if _sheathe != (phase == "yield"):
		_sheathe = phase == "yield"
		_hud("tbCut", "html", "<span>%s</span>" % SHEATHE if _sheathe else CUT_ICON)
		_hud("tbCut", "attr:aria-label", SHEATHE if _sheathe else "베기")
	_hud("tb", "class:foe", phase == "foe")
	_hud("tbSkills", "class:off", phase != "pick")
	_hud("tbSkills", "hidden", phase == "foe" or (phase == "win" and not _leveled) or phase == "lost" or phase == "home" or (endure() and phase == "meet") or talking.call())  # the talk box owns the bottom
	_hud("tb", "hidden", talking.call())  # the talk box and its speaker name own the screen while someone speaks
	_hud("tbWin", "hidden", phase != "win" or talking.call())
	_hud("tbCounter", "hidden", endure())  # 무진: only 회피 and 막기
	for s: Array in SKILLS:
		_hud(s[1], "hidden", endure() and s[0] != "cut" and phase != "win")  # endure: 베기 alone, the strike-first choice
		_hud(s[1], "class:locked", level < int(s[2]))
		_hud(s[1], "class:cool", (s[0] == "fire" and _fire_cool > 0) or (s[0] == "wind" and _wind_cool > 0))
		_hud(s[1], "class:on", phase == "hero" and _act == s[0])
		_hud(s[1], "class:new", phase == "win" and _opened == s[1])
	var winding := phase == "foe" and _tell != "" and Journey._n(stage.get("wind")) > 0.0
	_hud("tbAns", "hidden", not (winding or (phase == "foe" and _answer != "" and _t < WIND_DROP + 0.5)))
	_hud("tbAns", "class:used", _answer != "")
	for b: String in ANSWERS:
		var a: String = ANSWERS[b]
		_hud(b, "class:hint", winding and _answer == "" and _best() == a)  # the fitting answer breathes
		_hud(b, "class:gold", a == "counter" and winding and _gold())
		_hud(b, "class:on", _answer == a or (_answer == "early" and a == "counter"))


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## Every mesh under n (the toon hull too) swapped for a copy without the triangles inside box (mesh space).
func _trim(n: Node, box: AABB) -> void:
	var mi := n as MeshInstance3D
	if mi and mi.mesh is ArrayMesh:
		if not _trimmed.has(mi.mesh):
			_trimmed[mi.mesh] = _without(mi.mesh as ArrayMesh, box)
		_cut.append([mi, mi.mesh])
		mi.mesh = _trimmed[mi.mesh]
	for k: Node in n.get_children():
		_trim(k, box)


static func _without(m: ArrayMesh, box: AABB) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx = PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			if not (box.has_point(v[idx[t]]) and box.has_point(v[idx[t + 1]]) and box.has_point(v[idx[t + 2]])):
				keep.append_array([idx[t], idx[t + 1], idx[t + 2]])
		a[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(m.surface_get_primitive_type(s), a)
		out.surface_set_material(s, m.surface_get_material(s))
	return out


static func _hud(hid: String, prop: String, value: Variant) -> void:
	var hud := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Hud")
	if hud != null:
		hud.call("put", hid, prop, value)


static func _lit(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PROP_SHADER
	m.set_shader_parameter(&"albedo", c)
	return m


## The blade along +Z from the guard: a diamond section (spine up = +Y, edge down) that narrows to the point,
## with a little curve (sori) towards the spine. Flat facets: one face lit, the other in shade, a bright ridge line.
static func _katana(length: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	var rings: Array[PackedVector3Array] = []
	for i: int in n + 1:
		var t := float(i) / n
		var z := t * length
		var bend := 0.028 * 4.0 * t * (1.0 - t) + 0.012 * t * t  # curves up towards the spine, the point lifts a little
		var w := 0.04 * (1.0 - 0.3 * t) * (1.0 if t < 0.9 else maxf(0.02, (1.0 - t) / 0.1))  # spine to edge; the point
		var th := 0.013 * (1.0 - 0.4 * t)  # a little thicker than steel: read from the game camera above, not a hair line
		var y := bend
		var ring := PackedVector3Array([Vector3(0.0, y + w * 0.5, z), Vector3(th, y + w * 0.22, z), Vector3(0.0, y - w * 0.5, z), Vector3(-th, y + w * 0.22, z)])
		rings.append(ring)
	for i: int in n:
		for k: int in 4:
			var a0 := rings[i][k]
			var a1 := rings[i][(k + 1) % 4]
			var b0 := rings[i + 1][k]
			var b1 := rings[i + 1][(k + 1) % 4]
			var nn := (a1 - a0).cross(b0 - a0).normalized()
			var mid := (a0 + a1) * 0.5
			var core := Vector3(0.0, (rings[i][0].y + rings[i][2].y) * 0.5, mid.z)
			if nn.dot(mid - core) < 0.0:
				nn = -nn
			for v: Vector3 in [a0, b0, a1, a1, b0, b1]:
				st.set_normal(nn)
				st.add_vertex(v)
	return st.commit()


## The grip behind the guard (along -Z): a flat oval of dark cord.
static func _grip(length: float) -> ArrayMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.016
	m.bottom_radius = 0.018
	m.height = length
	m.radial_segments = 8
	m.rings = 1
	var xf := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3(1.0, 1.0, 1.25)), Vector3(0.0, 0.0, -length * 0.5))
	var out := ArrayMesh.new()
	var arr := m.get_mesh_arrays()
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i: int in pos.size():
		pos[i] = xf * pos[i]
		nor[i] = (xf.basis.inverse().transposed() * nor[i]).normalized()
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TANGENT] = null
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out
