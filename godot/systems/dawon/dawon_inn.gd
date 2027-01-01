# 안개산 다원 (bundles/dawon-inn): Blender 모델 dawon.glb 를 구운 장면의 건물 프로그램으로 그린다. 원본 JS 없음(새 장소).
class_name DawonInn
extends RefCounted
## attach(baked) 를 Tune 보다 먼저 부른다(Toon·Komorebi·BuildingTex·Emitters 가 이 노드들도 고치고 찾게).
##  - 메시마다 구운 장면 바로 아래 MeshInstance3D 하나(BuildingTex 는 baked 의 자식만 건물로 본다).
##  - 재질: 구운 "찻길 0" 프로그램(정점색·창호 밤빛 paneKeys·먹선 border·건물 결)의 사본. 메시마다 CUSTOM0/1 을 채운다:
##    CUSTOM0 = (0, 0, 0, 0) 길·수관 아님, CUSTOM1.xy = glb UV(면마다 0..1 테두리) → 먹선.
##  - 빛: 창호 한지 ffe4aa·등 종이 ffdb89 는 data/emitters.json 의 colors 찾기(uniform:paneNight)가 그대로 찾는다.
##  - 문길 방(8장): dawon_mungil_off 를 숨기고 dawon_mungil_on 을 보이면 켜짐(set_mungil_lit). on 은 처음에 숨김.

const GLB := "res://systems/dawon/dawon.glb"
const STEAM := "res://systems/dawon/dawon_steam.gdshader"
const TEMPLATE := "찻길 0"
## 인물 담당(gd-cast)이 정한 터: 다원 원점 = 세계 (-75.48, 48.00, 47.16), rotation.y 2.129 rad. Anhaesan.site() 가 생기면 그것을 넘긴다.
const SITE := Transform3D(Basis(Vector3.UP, 2.129), Vector3(-75.48, 48.0, 47.16))

var nodes: Dictionary = {}  # 이름 -> MeshInstance3D
var site := SITE


static func attach(baked: BakedScene, at: Transform3D = SITE, ground := false) -> DawonInn:
	var d := DawonInn.new()
	d.site = at
	var tmpl := _template(baked)
	if tmpl == null:
		push_warning("DawonInn: no baked building program (%s); not drawn" % TEMPLATE)
		return d
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(GLB), "res://systems/dawon/", st) != OK:
		push_warning("DawonInn: cannot read " + GLB)
		return d
	var scene := doc.generate_scene(st)
	var mat := tmpl.duplicate() as ShaderMaterial
	mat.shader = _indoor_shader(tmpl.shader)
	var steam := ShaderMaterial.new()
	steam.shader = load(STEAM) as Shader
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var nm := str(mi.name)
		var node := MeshInstance3D.new()
		node.name = nm
		node.mesh = _rebuild(mi.mesh, steam if nm == "dawon_steam" else mat, mat.get_shader_parameter(&"paneKeys"))
		if nm == "dawon_steam":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		baked.add_child(node)
		node.global_transform = at * mi.transform
		d.nodes[nm] = node
	scene.free()
	if d.nodes.has("dawon_mungil_on"):
		(d.nodes["dawon_mungil_on"] as Node3D).visible = false
	if ground:
		var g := MeshInstance3D.new()
		g.name = "dawon_preview_ground"
		g.mesh = _rebuild(_ground_mesh(), mat)
		baked.add_child(g)
		g.global_transform = at
	baked._all.append(mat)
	baked._by_uniform.clear()
	return d


## 8장: 문길이 자기 방의 불을 켠다.
func set_mungil_lit(on: bool) -> void:
	if nodes.has("dawon_mungil_on"):
		(nodes["dawon_mungil_on"] as Node3D).visible = on
		(nodes["dawon_mungil_off"] as Node3D).visible = not on


static func _template(baked: BakedScene) -> ShaderMaterial:
	for n: Node in baked.get_children():
		if n is MeshInstance3D and str(n.name) == TEMPLATE:
			var mi := n as MeshInstance3D
			if mi.mesh and mi.mesh.surface_get_material(0) is ShaderMaterial:
				return mi.mesh.surface_get_material(0) as ShaderMaterial
	return null


## 실내(층 몸채 안, 그 층 바닥~윗층 바닥): LAYOUT.md 의 몸채 크기. 회랑·처마 밑은 바깥으로 둔다.
## 바깥벽 면 위의 점은 안쪽을 보는 면(벽 안쪽)만 실내.
const BODIES := [  # y0, y1, x0, x1, z0, z1
	[0.6, 4.0, -8.0, 8.0, -6.0, 4.5],
	[4.0, 7.4, -7.0, 7.0, -4.5, 3.0],
	[7.4, 10.8, -6.0, 6.0, -3.5, 2.0],
]


static func _indoor(p: Vector3, n: Vector3) -> bool:
	const E := 0.12
	for b: Array in BODIES:
		if p.y < float(b[0]) - 0.05 or p.y >= float(b[1]):
			continue
		var x0: float = b[2]
		var x1: float = b[3]
		var z0: float = b[4]
		var z1: float = b[5]
		if p.x < x0 - E or p.x > x1 + E or p.z < z0 - E or p.z > z1 + E:
			continue
		if (p.x < x0 + E and n.x < -0.5) or (p.x > x1 - E and n.x > 0.5) or (p.z < z0 + E and n.z < -0.5) or (p.z > z1 - E and n.z > 0.5):
			return false  # 바깥을 보는 벽 겉면
		return true
	return false


## 구운 프로그램 사본: 실내 정점(COLOR.a = 0 → vColor.a)은 간접광(하늘 반구·환경광)을 같은 밝기의 따뜻한 빛으로 바꾼다
## (지붕 밑 다다미·벽에 파란 하늘빛이 비치지 않게). 바리잉 16개 한도라 새로 만들지 않고 vColor.a 에 싣는다
## (프로그램이 diffuseColor.a = 1.0 으로 되돌리므로 투명해지지 않음).
static func _indoor_shader(src: Shader) -> Shader:
	var c := src.code
	var call := " RE_IndirectDiffuse_Lambert( irradiance, geometryPosition"
	if not (c.contains(call) and c.contains(" vColor = vec4( 1.0 );") and c.contains("diffuseColor.a = 1.0;")):
		return src
	c = c.replace(" vColor = vec4( 1.0 );", " vColor = vec4( 1.0 ); vColor.a = COLOR.a;")
	c = c.replace(call, " irradiance = mix( irradiance, vec3( dot( irradiance, vec3( .3, .45, .25 ) ) ) * vec3( 1.1, .96, .8 ), 1.0 - vColor.a );\n" + call)
	var out := Shader.new()
	out.code = c
	return out


## glb 메시 -> 구운 프로그램이 읽는 꼴(COLOR, CUSTOM0, CUSTOM1 = 테두리 UV).
static func _rebuild(src: Mesh, mat: Material, keys: Variant = null) -> ArrayMesh:
	var out := ArrayMesh.new()
	var flags := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nv := verts.size()
		if a[Mesh.ARRAY_COLOR] == null:
			var white := PackedColorArray()
			white.resize(nv)
			white.fill(Color.WHITE)
			a[Mesh.ARRAY_COLOR] = white
		var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var pane := PackedByteArray()
		pane.resize(nv)
		var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		for i in nv:
			cols[i].a = 0.0 if _indoor(verts[i], norms[i] if norms.size() > i else Vector3.ZERO) else 1.0  # 실내 표시: 복사한 프로그램이 하늘빛 대신 따뜻한 실내빛을 쓴다
			if keys is PackedVector3Array or keys is Array:
				# 창호·등 종이를 밤빛 열쇠색에 딱 맞춘다(구운 프로그램은 0.004 안쪽만 빛남, glb 8비트 색은 그보다 어긋날 수 있음).
				# 프로그램은 테두리 정점(|border.x-.5|>.4)의 색에 (1.09, 1.04, .98)을 곱한 뒤 비교하므로, 종이 면은 테두리를 0.5 로
				# 둔다(종이에는 먹선 없음, 살·틀은 제 먹선). emitters 의 색 찾기도 같은 정확한 색을 본다.
				for kv: Vector3 in keys:
					if absf(cols[i].r - kv.x) + absf(cols[i].g - kv.y) + absf(cols[i].b - kv.z) < 0.012:
						cols[i] = Color(kv.x, kv.y, kv.z, cols[i].a)
						pane[i] = 1
						break
		a[Mesh.ARRAY_COLOR] = cols
		var c0 := PackedFloat32Array()
		c0.resize(nv * 4)
		var c1 := PackedFloat32Array()
		c1.resize(nv * 4)
		if a[Mesh.ARRAY_TEX_UV] != null:
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			for i in nv:
				c1[i * 4] = 0.5 if pane[i] == 1 else uv[i].x
				c1[i * 4 + 1] = 0.5 if pane[i] == 1 else uv[i].y
		else:
			c1.fill(0.5)
		a[Mesh.ARRAY_CUSTOM0] = c0
		a[Mesh.ARRAY_CUSTOM1] = c1
		a[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out


## 캡처용 땅(--dawon_ground=1): 인물 담당의 안개산 땅이 들어오기 전 임시. 평지 x -13~13, z -18~22, 개울 파임, 북쪽 오르막(z -49 높이 64), 가장자리는 벼랑.
static func _ground_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 56
	var nz := 64
	for i in nx:
		for j in nz:
			var x0 := -40.0 + 80.0 * i / nx
			var x1 := -40.0 + 80.0 * (i + 1) / nx
			var z0 := -58.0 + 96.0 * j / nz
			var z1 := -58.0 + 96.0 * (j + 1) / nz
			var p := [Vector3(x0, _h(x0, z0), z0), Vector3(x1, _h(x1, z0), z0), Vector3(x1, _h(x1, z1), z1), Vector3(x0, _h(x0, z1), z1)]
			var far := absf((x0 + x1) / 2.0) > 14.0 or (z0 + z1) / 2.0 < -19.0 or (z0 + z1) / 2.0 > 23.0
			var col := Color.hex(0x6f7d43ff if far else 0x8c8a5cff).srgb_to_linear()
			for tri: Array in [[0, 2, 1], [0, 3, 2]]:
				var a: Vector3 = p[tri[0]]
				var b: Vector3 = p[tri[1]]
				var c: Vector3 = p[tri[2]]
				var nrm := (b - a).cross(c - a).normalized()
				for v: Vector3 in [a, b, c]:
					st.set_color(col)
					st.set_normal(nrm)
					st.set_uv(Vector2(0.5, 0.5))
					st.add_vertex(v)
	return st.commit()


static func _h(x: float, z: float) -> float:
	var y := 0.0
	if z < -18.0:
		y = 64.0 * pow(minf(1.0, (-18.0 - z) / 31.0), 1.4) * (1.0 - 0.55 * minf(1.0, absf(x) / 40.0))
	if z > 13.2 and z < 16.8 and absf(x) < 20.0:
		y = -0.62
	var edge := maxf(absf(x) - 30.0, z - 30.0)
	if edge > 0.0:
		y -= edge * 2.5
	return y
