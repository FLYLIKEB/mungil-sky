# new (design/sea.md §1·§2·§5 S1): picking up from the sea floor, holding, stowing in the float; no original function
class_name SeaItems
extends Node3D
## One errand's things on the sand under the sea (beaches.js beachFloor) and
## its float. Reads the swimmer only: Flight/Player numbers are never touched,
## so swim/dive/climb stay exactly the original's.
##   var sea := SeaItems.new("cargo", SeaItems.CARGO_TEST, 3, Vector2(fx, fz))
##   var event := sea.update(player, dt)   # "", "pick", "surface", "stow", "ready"
## State round-trips through j.sea.quests[<quest>] (design §5): got, float, carry.
## Things are props (assets/sea/<model>.glb); the layout per errand comes from data/sea_quests.json.

const REACH := 0.6       # design §2: the hand within 0.6 m
const SURFACED := -16.6  # fish.js / underwater.js deep threshold
# Test layout on Soljae's north-west sand (floor -17.69, -17.75, -17.76): island, bearing (deg), metres off the cliff.
const CARGO_TEST := [["cargo-a", 0, 113.0, 4.5], ["cargo-b", 0, 116.0, 5.0], ["cargo-c", 0, 122.0, 5.5]]  # = data/sea_quests.json cargo (floors checked)

signal changed(event: String, id: String)

var quest := ""
var need := 0
var enabled := true
var things: Dictionary = {}  # id → Vector3 on the floor
var got: Array[String] = []  # stowed in the net
var carry := ""              # in hand, not yet stowed
var buoy: SeaFloat
var _deep := false           # carrying and below SURFACED since the pick
var _meshes: Dictionary = {}
var _t := 0.0


## Floor point at a bearing off island i's cliff (terrain.js radius), on the sand of the
## nearest island as swimStep clamps it (beaches.js beachFloor of waterTarget's index).
static func spot(i: int, bearing_deg: float, off: float) -> Vector3:
	var a := Terrain.island(i)
	var ang := deg_to_rad(bearing_deg)
	var r := Terrain.radius(i, ang) + off
	var x := a.x + cos(ang) * r
	var z := a.z + sin(ang) * r
	return Vector3(x, Flight.beach_floor(int(Flight.water_target(x, z).index), x, z), z)  # the floor the swimmer stands on (flight.js swimStep)


func _init(quest_id: String = "cargo", layout: Array = CARGO_TEST, needed: int = 3, float_at: Vector2 = Vector2.INF, model := "sea_cargo") -> void:
	quest = quest_id
	need = needed
	for e: Array in layout:
		things[e[0]] = spot(int(e[1]), float(e[2]), float(e[3]))
	if float_at == Vector2.INF:
		float_at = _open_water(things.values())
	buoy = SeaFloat.new(float_at)
	add_child(buoy)
	for id: String in things:
		var m := SeaFloat.prop(model)
		m.position = things[id]
		m.rotation.y = hash(id) % 628 / 100.0  # each lies its own way
		add_child(m)
		_meshes[id] = m


## The nearest point to the things' middle that is 5 m clear of every cliff.
static func _open_water(points: Array) -> Vector2:
	var c := Vector2.ZERO
	for v: Vector3 in points:
		c += Vector2(v.x, v.z)
	c /= maxf(1.0, points.size())
	for r in range(2, 40):
		for k in 24:
			var at := c + Vector2.from_angle(k * TAU / 24.0) * r
			if float(Flight.water_target(at.x, at.y).distance) >= 5.0:
				return at
	return c


func left() -> Array[String]:
	var out: Array[String] = []
	for id: String in things:
		if id != carry and not got.has(id):
			out.append(id)
	return out


func full() -> bool:
	return got.size() >= need


## One tick after Player.update(). Returns the first thing that happened.
func update(p: Player, dt: float) -> String:
	_t += dt
	_shimmer(p)
	if not enabled or not p.swim:
		return ""
	var here := Vector3(p.x, p.y, p.z)
	if carry == "":
		for id: String in left():
			if here.distance_to(things[id]) <= REACH:
				carry = id
				_deep = true
				return _emit("pick", id)
		return ""
	if _deep and p.y >= SURFACED:
		_deep = false
		return _emit("surface", carry)  # 숨비소리 cue (B8)
	if buoy.near(p):
		var id := carry
		got.append(id)
		carry = ""
		buoy.tie()
		(_meshes[id] as Node3D).visible = false
		if full():
			buoy.shake()
			_emit("stow", id)
			return _emit("ready", id)
		return _emit("stow", id)
	return ""


func _emit(event: String, id: String) -> String:
	changed.emit(event, id)
	return event


## Held thing rides at the chest; the rest glint faintly while underwater (design §4).
func _shimmer(p: Player) -> void:
	for id: String in _meshes:
		var m: Node3D = _meshes[id]
		if id == carry:
			m.position = Vector3(p.x + sin(p.heading) * 0.35, p.y + 0.9, p.z + cos(p.heading) * 0.35)
		elif not got.has(id):
			m.position = things[id]
			m.scale = Vector3.ONE * (1.0 + (0.08 * sin(_t * 3.0) if p.y < SURFACED else 0.0))


## j.sea.quests[quest] (design §5) plus j.sea.carry.
func to_save() -> Dictionary:
	return {"got": got.duplicate(), "float": [buoy.position.x, SeaFloat.SEA, buoy.position.z], "carry": carry}


func load_save(q: Dictionary) -> void:
	got.clear()
	for id: Variant in q.get("got", []):
		if things.has(str(id)) and not got.has(str(id)):
			got.append(str(id))
			buoy.tie()
			(_meshes[str(id)] as Node3D).visible = false
	var f: Array = q.get("float", [])
	if f.size() == 3:
		buoy.position = Vector3(float(f[0]), SeaFloat.SEA, float(f[2]))
	carry = ""  # a thing held when the game closed is back on the floor (design §5: only got ids matter)
