# New (issue 7, 다실 꾸미기): no original function. What the journey brought home is set out in the 빈 다실:
# a hanging scroll on the back wall, one wild flower in a plain vase below it, and my own bowls on a plank shelf.
class_name TearoomDecor
extends Node3D
## Where things come from (nothing is bought or crafted for this):
##   족자 scroll: one per 찻길의 기억 heard (j.memories 1 / 4 / 5), an ink picture each, no words.
##   들꽃 flower: one kind per island, picked along with its spring water (soljae _gather, j.decor.flowers).
##   그릇 bowl: my fired pieces on the shelf (j.ware.pieces state on_shelf, not given away), drawn from their
##              own wheel profile and glaze colour (PotteryStage.lathe / colour), as they came out of the kiln.
## Three fixed places: wall, vase, shelf. At the hall (build 3) #use shows a scroll picture; the panel
## (#decor in ui/web/guest_tea.html) has one picture button per place and a tap moves that place on to
## its next choice (and back to empty), so it is easy to change. The tour sets the newest of each.
## Save: j.decor = {flowers: [island ids], wall: memory id | "", vase: island id | "", shelf: [piece ids]}.

const ISLAND := 3
## From the hall's fire (world places[3].fire). The back wall's face is 4.78 m behind it, the deck top 0.22 m up.
const WALL := Vector3(-2.0, 2.02, -4.72)  # the scroll's top (left bay, clear of 센리큐 on the bench)
const VASE := Vector3(-2.05, 0.22, -4.05)  # in front of the wall's low rail
const SHELF := Vector3(2.0, 0.22, -4.42)  # the middle of the plank, on the deck past the bench's end
const STAND := Vector3(-0.9, 0.0, 0.55)  # where #use shows (the deck's front, left of the fire)
const REACH := 1.7
## The panel view, above the bench and the guests' heads: the left bay (scroll and vase) or the shelf,
## whichever was tapped last; the camera glides between them.
const LOOK := {"wall": Vector3(-2.0, 1.05, -4.6), "vase": Vector3(-2.0, 1.05, -4.6), "shelf": Vector3(2.0, 0.55, -4.42)}
const EYE := Vector3(1.0, 1.0, 3.3)  # from the look point (x towards the middle)
const SHELF_EYE := Vector3(0.5, 1.5, 2.4)  # higher and closer: over the guest beside the shelf
const STEP := 0.9  # s between the tour's taps
const SCROLLS := {
	"1": [[Vector2(0.08, 0.72), Vector2(0.32, 0.36), Vector2(0.47, 0.56), Vector2(0.68, 0.28), Vector2(0.92, 0.72)], [Vector2(0.2, 0.84), Vector2(0.8, 0.84)]],  # 산: two peaks over mist
	"4": [],  # 원: the ensō (built in _motif)
	"5": [[Vector2(0.12, 0.95), Vector2(0.38, 0.62), Vector2(0.5, 0.32), Vector2(0.78, 0.12)], [Vector2(0.4, 0.6), Vector2(0.72, 0.52)],
		[Vector2(0.52, 0.28)], [Vector2(0.78, 0.12)], [Vector2(0.72, 0.52)], [Vector2(0.62, 0.22)]],  # 매화 가지: a plum branch, five blossoms
}
const FLOWERS := {"0": ["도라지", "#8f7ad8"], "1": ["패랭이꽃", "#e08aa6"], "2": ["들국화", "#efe8cf"], "3": ["제비꽃", "#7a6bc4"],
	"4": ["산수국", "#8fb4e0"], "5": ["억새", "#e3d8b8"]}
const PIECE_SCALE := 0.45  # PotteryStage.PIECE_SCALE

var fire := Vector3.ZERO
var open := false
var auto := false
var _next := 0.0
var _left := 0.0  # the tour: seconds until it closes after the last tap
var _key := ""
var _wall: Node3D
var _vase: Node3D
var _shelf: Node3D
var _grow := {"wall": 1.0, "vase": 1.0, "shelf": 1.0}  # 0 → 1 after a change: unroll, rise, settle
var _paper := {}
var _focus := "wall"
var _look := Vector3.ZERO


# ---- rules (no nodes) ------------------------------------------------------

static func box(j: Dictionary) -> Dictionary:
	if not j.get("decor") is Dictionary:
		j.decor = {}
	var d: Dictionary = j.decor
	if not d.get("flowers") is Array:
		d.flowers = []
	if not d.get("shelf") is Array:
		d.shelf = []
	for k: String in ["wall", "vase"]:
		d[k] = str(d.get(k, ""))
	return d


## journey.js gather(): the island's own flower comes with its water (once).
static func pick_flower(j: Dictionary, island: int) -> bool:
	var d := box(j)
	var k := str(island)
	if not FLOWERS.has(k) or (d.flowers as Array).has(k):
		return false
	d.flowers.append(k)
	return true


static func scrolls(j: Dictionary) -> Array:
	var out: Array = []
	for k: String in SCROLLS:
		if Tour._flag(j, "memories", int(k)):
			out.append(k)
	return out


## My fired pieces that can stand on a shelf, newest first.
static func bowls(j: Dictionary) -> Array:
	var out: Array = []
	var ware: Variant = j.get("ware")
	var pieces: Array = (ware as Dictionary).get("pieces", []) if ware is Dictionary else []
	for i in range(pieces.size() - 1, -1, -1):
		var p: Variant = pieces[i]
		if p is Dictionary and str(p.get("state", "")) == "on_shelf" and str(p.get("given", "")) == "" and str(p.get("id", "")) != "":
			out.append(p)
	return out


## The choices for a place, in tap order ("" / [] = empty first).
static func choices(j: Dictionary, place: String) -> Array:
	match place:
		"wall":
			return [""] + scrolls(j)
		"vase":
			return [""] + (box(j).flowers as Array)
		_:
			var ids: Array = bowls(j).map(func(p: Dictionary) -> String: return str(p.id))
			var out: Array = [[]]  # empty, then three at a time (newest first), one step along each tap
			if not ids.is_empty():
				for k: int in maxi(1, ids.size() - 2):
					out.append(ids.slice(k, k + 3))
			return out


static func current(j: Dictionary, place: String) -> Variant:
	var d := box(j)
	if place == "shelf":
		var ids: Array = bowls(j).map(func(p: Dictionary) -> String: return str(p.id))
		return (d.shelf as Array).filter(func(id: Variant) -> bool: return ids.has(str(id)))  # a piece given away leaves the shelf
	return d[place]


## A tap on a place: its next choice.
static func tap(j: Dictionary, place: String) -> void:
	var c := choices(j, place)
	var i := c.find(current(j, place))
	box(j)[place] = c[(i + 1) % c.size()] if not c.is_empty() else ("" if place != "shelf" else [])


## The tour's choice: the newest of each.
static func goal(j: Dictionary, place: String) -> Variant:
	var c := choices(j, place)
	return c[1] if c.size() > 1 and place == "shelf" else c[-1]


static func can_open(j: Dictionary) -> bool:
	return int(j.get("build", 0)) >= 3 and str(j.get("phase", "")) == "" and \
		(not scrolls(j).is_empty() or not (box(j).flowers as Array).is_empty() or not bowls(j).is_empty())


static func settled(j: Dictionary) -> bool:
	for pl: String in ["wall", "vase", "shelf"]:
		if str(current(j, pl)) != str(goal(j, pl)):
			return false
	return true


## The tour's 꾸미기 · 다실: a press beside the hall when something new is not yet set out.
static func spot(j: Dictionary, home: int) -> Variant:
	if home != ISLAND or not can_open(j) or settled(j):
		return null
	var f := _fire()
	return {"x": f.x + STAND.x, "z": f.z + STAND.z, "act": "use"}


static func _fire() -> Vector3:
	var a: Dictionary = Tour.world.places[ISLAND].fire
	return Vector3(float(a.x), float(a.y), float(a.z))


static func near(p: Object) -> bool:
	if int(p.get("ground")) != ISLAND:
		return false
	var f := _fire() + STAND
	return Vector2(float(p.get("x")) - f.x, float(p.get("z")) - f.z).length() < REACH


# ---- the panel ---------------------------------------------------------------

static func attach(parent: Node) -> TearoomDecor:
	var d := TearoomDecor.new()
	d.name = "다실 꾸미기 (issue 7)"
	d.fire = _fire()
	parent.add_child(d)
	return d


func busy() -> bool:
	return open


## #use / E beside the hall, or the tour's press there.
func use(p: Object, j: Dictionary, by_tour := false) -> bool:
	if open:
		return true
	if not near(p) or not can_open(j):
		return false
	open = true
	auto = by_tour
	_focus = "wall"
	_look = fire + LOOK.wall
	_next = STEP
	_left = 0.0
	_menu(j)
	return true


func close() -> void:
	open = false
	auto = false
	TearoomGuests._hud("decor", "hidden", true)


func pressed(id: String, j: Dictionary) -> bool:
	if not open:
		return false
	match id:
		"dcClose":
			close()
		"dcWall", "dcVase", "dcShelf":
			_change(j, id.substr(2).to_lower())
		_:
			return false
	return true


func _change(j: Dictionary, place: String) -> void:
	tap(j, place)
	_grow[place] = 0.0
	_focus = place
	TearoomGuests._cue("ceramic" if place == "shelf" else "pick")
	_menu(j)


func _menu(j: Dictionary) -> void:
	var hint := func(pl: String) -> String: return " hint" if auto and str(current(j, pl)) != str(goal(j, pl)) else ""
	var none := func(pl: String) -> String: return " none" if choices(j, pl).size() < 2 else ""
	var html := '<button id="dcClose" aria-label="닫기"><svg aria-hidden="true" viewBox="0 0 24 24"><path d="M6 6l12 12M18 6 6 18"/></svg></button>'
	html += '<button id="dcWall" class="dc%s%s" aria-label="벽 · 족자">%s</button>' % [hint.call("wall"), none.call("wall"), _scroll_svg(str(current(j, "wall")))]
	html += '<button id="dcVase" class="dc%s%s" aria-label="꽃병 · 들꽃">%s</button>' % [hint.call("vase"), none.call("vase"), _vase_svg(str(current(j, "vase")))]
	html += '<button id="dcShelf" class="dc%s%s" aria-label="선반 · 그릇">%s</button>' % [hint.call("shelf"), none.call("shelf"), _shelf_svg(j)]
	TearoomGuests._hud("dcRow", "html", html)
	TearoomGuests._hud("decor", "hidden", false)


static func _motif(id: String) -> Array:
	if id == "4":
		var ring: Array = []
		for k: int in 23:
			var a := -1.2 + TAU * 0.9 * k / 22.0
			ring.append(Vector2(0.5 + cos(a) * 0.36, 0.5 + sin(a) * 0.36))
		return [ring]
	return SCROLLS.get(id, [])


static func _scroll_svg(id: String) -> String:
	var ink := ""
	for line: Array in _motif(id):
		if line.size() == 1:
			var q: Vector2 = line[0]
			ink += '<circle cx="%.1f" cy="%.1f" r="1.1" fill="currentColor" stroke="none"/>' % [8.5 + q.x * 7.0, 6.0 + q.y * 11.0]
			continue
		var d := ""
		for q: Vector2 in line:
			d += ("M" if d == "" else "L") + "%.1f %.1f" % [8.5 + q.x * 7.0, 6.0 + q.y * 11.0]
		ink += '<path d="%s"/>' % d
	return '<svg aria-hidden="true" viewBox="0 0 24 24"><path d="M12 1v2M6.5 3h11M6.5 21h11" /><rect x="7.5" y="3" width="9" height="18"%s/>%s</svg>' % [
		' stroke-dasharray="1.6 1.6" opacity=".55"' if id == "" else "", ink]


static func _vase_svg(id: String) -> String:
	var bloom := ""
	if FLOWERS.has(id):
		bloom = '<path d="M12 13V5q1-2 3-3"/><circle cx="15" cy="3.5" r="2.4" fill="%s" stroke="none"/><path d="M12 9q-3-1-4-3"/>' % FLOWERS[id][1]
	return '<svg aria-hidden="true" viewBox="0 0 24 24">%s<path d="M9.5 13h5l1.5 3-1 6h-6l-1-6Z"%s/></svg>' % [bloom, "" if bloom != "" else ' opacity=".55"']


func _shelf_svg(j: Dictionary) -> String:
	var ids: Array = current(j, "shelf")
	var bowls_svg := ""
	for i: int in ids.size():
		for p: Dictionary in bowls(j):
			if str(p.id) == str(ids[i]):
				bowls_svg += '<path d="M%.1f 11h5q-.5 4-2.5 4.5-2-.5-2.5-4.5Z" fill="#%s"/>' % [2.5 + i * 7.0, PotteryStage.colour(p).to_html(false)]
	return '<svg aria-hidden="true" viewBox="0 0 24 24">%s<path d="M2 16h20M5 16v4M19 16v4"%s/></svg>' % [bowls_svg, "" if bowls_svg != "" else ' opacity=".55"']


# ---- per frame -----------------------------------------------------------------

func update(dt: float, j: Dictionary) -> void:
	if j.is_empty():
		return
	var lit := int(j.get("build", 0)) >= 3
	visible = lit
	if open and not lit:
		close()
	if open and auto:
		_next -= dt
		if _next <= 0.0:
			_next = STEP
			var todo := ""
			for pl: String in ["wall", "vase", "shelf"]:
				if todo == "" and str(current(j, pl)) != str(goal(j, pl)):
					todo = pl
			if todo != "":
				_change(j, todo)
			elif _left <= 0.0:
				_left = 2.4
				_menu(j)
		if _left > 0.0:
			_left -= dt
			if _left <= 0.0:
				close()
	var key := "%s|%s|%s" % [current(j, "wall"), current(j, "vase"), str(current(j, "shelf"))]
	if key != _key:
		_key = key
		_build(j)
	for pl: String in _grow:
		_grow[pl] = minf(1.0, float(_grow[pl]) + dt / 0.6)
	var e := func(pl: String) -> float: return 1.0 - pow(1.0 - float(_grow[pl]), 3.0)
	if _wall:
		_wall.scale = Vector3(1.0, maxf(0.02, e.call("wall")), 1.0)  # unrolls down from the rod
	if _vase:
		var st := _vase.get_node_or_null("stem") as Node3D
		if st:
			st.scale = Vector3.ONE * maxf(0.02, e.call("vase"))  # the stem rises out of the vase
	if _shelf:
		_shelf.position = fire + SHELF + Vector3(0, 0.06 * (1.0 - e.call("shelf")), 0)  # set down on the plank


## The panel view: the back wall with the three places, him at the left edge.
func camera(cam: Camera3D, aspect: float) -> void:
	_look = _look.lerp(fire + LOOK[_focus], 0.16)
	var side := -1.0 if _look.x > fire.x else 1.0
	var eye := EYE if _focus != "shelf" else SHELF_EYE
	cam.global_position = _look + Vector3(eye.x * side, eye.y, eye.z) * (1.0 if aspect < 0.8 else 0.8)
	cam.look_at(_look, Vector3.UP)


func state(j: Dictionary) -> Dictionary:
	return {"open": open, "auto": auto, "wall": current(j, "wall"), "vase": current(j, "vase"), "shelf": current(j, "shelf"),
		"shown": {"wall": _wall != null and _wall.get_child_count() > 1, "vase": _vase != null and _vase.get_node_or_null("stem") != null,
			"bowls": _shelf.get_child_count() - 3 if _shelf else 0}}


# ---- building ------------------------------------------------------------------

static func _mat(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = MakingStage.PROP_SHADER
	m.set_shader_parameter("albedo", c)
	return m


static func _box(parent: Node3D, size: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)
	return mi


func _build(j: Dictionary) -> void:
	for n: Node3D in [_wall, _vase, _shelf]:
		if n:
			n.queue_free()
	# wall: the rod, the cord, and the scroll hanging from it (origin at the rod: scale.y unrolls it)
	_wall = Node3D.new()
	_wall.position = fire + WALL
	add_child(_wall)
	var wood := _mat(Color(0.33, 0.24, 0.17))
	var w := str(current(j, "wall"))
	if w != "":
		_box(_wall, Vector3(0.5, 0.025, 0.025), Vector3.ZERO, wood)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.42, 1.2)
		q.mesh = qm
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # paper: the bake's light would leave it black
		pm.albedo_texture = _paper_of(w)
		pm.albedo_color = Color(0.88, 0.86, 0.8)
		q.material_override = pm
		q.position = Vector3(0, -0.61, 0.012)
		_wall.add_child(q)
		_box(_wall, Vector3(0.48, 0.03, 0.03), Vector3(0, -1.22, 0.02), wood)
	# vase: a plain unglazed vase; the flower's stem, one leaf and its head
	_vase = Node3D.new()
	_vase.position = fire + VASE
	add_child(_vase)
	var pot := MeshInstance3D.new()
	pot.mesh = PotteryStage.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.07, 0), Vector2(0.095, 0.08), Vector2(0.088, 0.18),
		Vector2(0.05, 0.28), Vector2(0.038, 0.33), Vector2(0.048, 0.36)]), {}, "vase")
	pot.material_override = _mat(Color(0.62, 0.52, 0.42))  # unglazed, a little uneven (the lathe's warp)
	_vase.add_child(pot)
	var f := str(current(j, "vase"))
	if FLOWERS.has(f):
		var stem := Node3D.new()
		stem.name = "stem"
		stem.position = Vector3(0, 0.3, 0)
		_vase.add_child(stem)
		var green := _mat(Color(0.33, 0.45, 0.24))
		var s := _box(stem, Vector3(0.01, 0.5, 0.01), Vector3(0.025, 0.25, 0), green)
		s.rotation.z = -0.12
		var leaf := _box(stem, Vector3(0.1, 0.005, 0.035), Vector3(-0.03, 0.2, 0), green)
		leaf.rotation.z = 0.5
		var head := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05 if f != "5" else 0.03
		sm.height = sm.radius * (2.0 if f != "5" else 5.0)  # 억새: a long pale plume
		sm.radial_segments = 8
		sm.rings = 4
		head.mesh = sm
		head.material_override = _mat(Color.from_string(FLOWERS[f][1], Color.WHITE))
		head.position = Vector3(0.055, 0.5, 0)
		stem.add_child(head)
	# shelf: a weathered plank on two stones; my bowls on it, each from its own profile and glaze
	_shelf = Node3D.new()
	_shelf.position = fire + SHELF
	add_child(_shelf)
	var stone := _mat(Color(0.36, 0.35, 0.33))
	for x: float in [-0.34, 0.34]:
		var st := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.085
		sp.height = 0.15
		st.mesh = sp
		st.material_override = stone
		st.position = Vector3(x, 0.08, 0)
		st.scale = Vector3(1.0, 1.0, 0.8)
		_shelf.add_child(st)
	_box(_shelf, Vector3(0.95, 0.04, 0.28), Vector3(0, 0.18, 0), _mat(Color(0.45, 0.35, 0.25)))
	var ids: Array = current(j, "shelf")
	for i: int in ids.size():
		for p: Dictionary in bowls(j):
			if str(p.id) == str(ids[i]):
				_shelf.add_child(_piece(p, Vector3((i - (ids.size() - 1) * 0.5) * 0.3, 0.2, 0)))


## A piece as it came out of the kiln: body (and the 개완's lid and saucer) at the pottery scale.
static func _piece(p: Dictionary, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	var sid := str(p.id)
	var parts: Dictionary = p.get("parts", {})
	var gaiwan := str(p.get("form", "")) == "gaiwan" and parts.has("body")
	var m := _mat(PotteryStage.colour(p))
	var body := MeshInstance3D.new()
	body.mesh = PotteryStage.lathe(PotteryWheel.profile(parts.body if gaiwan else p.get("shape", {})), parts.body if gaiwan else p.get("shape", {}), sid)
	body.material_override = m
	body.scale = Vector3.ONE * PIECE_SCALE
	n.add_child(body)
	if gaiwan and parts.has("saucer"):
		var sc := MeshInstance3D.new()
		sc.mesh = PotteryStage.lathe(PotteryWheel.profile(parts.saucer), {}, sid)
		sc.material_override = m
		sc.scale = Vector3(PIECE_SCALE, PIECE_SCALE * 0.25, PIECE_SCALE)
		n.add_child(sc)
		body.position.y = 0.02
	if gaiwan and parts.has("lid"):
		var top := 0.0
		for q: Vector2 in PotteryWheel.profile(parts.body):
			top = maxf(top, q.y)
		var ld := MeshInstance3D.new()
		ld.mesh = PotteryStage.lid_mesh(parts.lid, sid)
		ld.material_override = m
		ld.scale = Vector3.ONE * PIECE_SCALE
		ld.position.y = 0.02 + top * PIECE_SCALE
		n.add_child(ld)
	return n


## The scroll's paper: a mounting of dull indigo silk, cream paper, the ink picture.
func _paper_of(id: String) -> ImageTexture:
	if _paper.has(id):
		return _paper[id]
	var w := 96
	var h := 272
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.24, 0.27, 0.3))
	img.fill_rect(Rect2i(8, 44, w - 16, h - 76), Color(0.93, 0.89, 0.8))
	var ink := Color(0.13, 0.12, 0.11)
	var area := Rect2(14, 84, w - 28, w - 28)  # a square: the ensō stays round
	for line: Array in _motif(id):
		var pts: Array = line.map(func(q: Vector2) -> Vector2: return area.position + q * area.size)
		if pts.size() == 1:
			_dab(img, pts[0], 3.2, ink)
		for i: int in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n := int(a.distance_to(b))
			for k: int in n + 1:
				var t := float(k) / maxf(1.0, n)
				_dab(img, a.lerp(b, t), lerpf(2.2, 1.3, t), ink)  # the brush thins as it goes
	var tex := ImageTexture.create_from_image(img)
	_paper[id] = tex
	return tex


static func _dab(img: Image, c: Vector2, r: float, ink: Color) -> void:
	for y: int in range(int(c.y - r), int(c.y + r) + 1):
		for x: int in range(int(c.x - r), int(c.x + r) + 1):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and Vector2(x, y).distance_to(c) <= r:
				img.set_pixel(x, y, ink)
