class_name CameraClear
## night-ui 17: the one pass every camera goes through last (walk, talk, duel, tea, guests, autoplay).
## After the frame's mode has placed the camera, nothing stands between the lens and what it frames:
## - a wall, rock, post or roof (the bake's solids, scenery.js boxes) on the line → the camera pulls in before it
##   (player.gd's walk camera did this for itself; it now calls scenery_t here too);
## - an animal on the line (a hare filling the frame) → the camera rises over it, then pulls in if still blocked;
## - tree leaves and bark (TreeGrove: the grove trees, the pines, the biome trees) inside a narrow cone from the lens
##   to the subject → not drawn, with a dithered edge; GrassField blades rooted in that cone shrink away
##   (GLSL below, fed by `cam_clear` on the watched materials). Shadows stay whole.
## The camera offset eases, so a hare crossing does not make the picture jump.

const MIN_BOOM := 1.3     # m: a pull never ends closer to the subject than this
const RADIUS := {"hare": 0.35, "bird": 0.2, "cat": 0.35, "dog": 0.42, "fox": 0.45}

static var _off := Vector3.ZERO
static var bodies: Array = []  # [centre, radius] of big bodies near him this frame (RidePlay: the 운룡's body while he is not on it)
static var _mats: Array[ShaderMaterial] = []

## Inserted into a program's uniforms; call cam_clear_keep(world position, CAMERA_POSITION_WORLD) in the colour pass.
const GLSL := """uniform vec4 cam_clear = vec4(0.0);  // night-ui 17 CameraClear: the framed subject (xyz), w = 1 while one is framed
float cam_clear_keep(vec3 p, vec3 eye) {
	if (cam_clear.w < 0.5) return 1.0;
	vec3 v = cam_clear.xyz - eye;
	float len = length(v);
	if (len < 1.2) return 1.0;
	vec3 d = v / len;
	vec3 q = p - eye;
	float u = dot(q, d);
	if (u < -0.2 || u > len - 0.7) return 1.0;
	float w = mix(1.5, 0.45, clamp(u / len, 0.0, 1.0));
	return smoothstep(w * 0.6, w, length(q - d * u));
}
"""


## The colour pass only (shadows stay whole), with a dithered edge.
const DISCARD := "if (!three_is_shadow_pass(CAMERA_VISIBLE_LAYERS) && cam_clear_keep(t3_world, CAMERA_POSITION_WORLD) < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) discard;  // night-ui 17 CameraClear"


## A material whose program has GLSL: it gets the subject every frame.
static func watch(m: ShaderMaterial) -> void:
	if m and not _mats.has(m):
		_mats.append(m)


## subject: the point the shot is about (a face, his chest, the table), or null for a framed view of a place
## (the hall, the 다원 at night, a making close-up): then the camera stays where its mode put it.
static func apply(cam: Camera3D, subject: Variant, solids: Array, animals: Array, dt: float) -> void:
	var eye := cam.global_position
	var fwd := -cam.global_basis.z
	var want := Vector3.ZERO
	if subject is Vector3:
		var s: Vector3 = subject
		var dist := eye.distance_to(s)
		var look := eye + fwd * dist
		var e := eye
		var lift := 0.0
		while lift <= 1.5 and (_animal_t(animals, s, e) < 1.0 or _animal_at_lens(animals, s, e)):
			lift += 0.25
			e = eye + Vector3(0.0, lift, 0.0)
		var t := minf(scenery_t(solids, s, e), _animal_t(animals, s, e))
		if t < 1.0:
			var pulled := s.lerp(e, maxf(0.075, t - 0.035))
			e = pulled if pulled.distance_to(s) >= MIN_BOOM or dist < MIN_BOOM else s + (e - s).normalized() * MIN_BOOM
		want = e - eye
		_off = _off.lerp(want, 1.0 - exp(-dt * 9.0)) if want.length() > 0.02 or _off.length() > 0.02 else Vector3.ZERO
		if _off != Vector3.ZERO:
			cam.look_at_from_position(eye + _off, look, Vector3.UP)
	else:
		_off = Vector3.ZERO
	var cc := Vector4((subject as Vector3).x, (subject as Vector3).y, (subject as Vector3).z, 1.0) if subject is Vector3 else Vector4.ZERO
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter(&"cam_clear", cc)


## Wildlife animals and pets on this island as [centre, radius] (the one being framed is skipped by the caller's line:
## the test starts 0.8 m from the subject).
static func animals_of(w: Wildlife, ground: int) -> Array:
	var out: Array = bodies.duplicate()
	if w == null:
		return out
	for a: Variant in w.animals + w.pets:
		if a == null or a.root == null or not a.root.visible or int(a.island) != ground:
			continue
		var r: float = RADIUS.get(str(a.kind), 0.5)
		out.append([a.root.global_position + Vector3(0.0, r, 0.0), r])
	return out


## scenery.js sceneryHit (player.gd _avoid_scenery): the first solid box on focus→eye, as a fraction (1 = clear).
static func scenery_t(solids: Array, focus: Vector3, eye: Vector3) -> float:
	var t := 1.0
	var dx := eye.x - focus.x
	var dy := eye.y - focus.y
	var dz := eye.z - focus.z
	for b: Dictionary in solids:
		var ox := focus.x - float(b.x)
		var oz := focus.z - float(b.z)
		if absf(ox) > absf(dx) + 6.0 or absf(oz) > absf(dz) + 6.0:
			continue
		var c: float = b.c
		var s: float = b.s
		var span := Vector2(0.0, t)
		span = _slab(span, ox * c - oz * s, dx * c - dz * s, -float(b.w) - 0.1, float(b.w) + 0.1)
		if span.x > span.y:
			continue
		span = _slab(span, ox * s + oz * c, dx * s + dz * c, -float(b.d) - 0.1, float(b.d) + 0.1)
		if span.x > span.y:
			continue
		span = _slab(span, focus.y, dy, float(b.bottom), float(b.top) + 0.13)
		if span.x <= span.y and span.x > 0.0:
			t = span.x
	return t


## sceneryHit() slab: narrow [lo, hi]; an empty span (lo > hi) is a miss.
static func _slab(span: Vector2, offset: float, change: float, lo_v: float, hi_v: float) -> Vector2:
	if absf(change) < 1e-6:
		return span if offset >= lo_v and offset <= hi_v else Vector2(1.0, 0.0)
	var a := (lo_v - offset) / change
	var k := (hi_v - offset) / change
	return Vector2(maxf(span.x, minf(a, k)), minf(span.y, maxf(a, k)))


## The first animal sphere on focus→eye (past 0.8 m from the subject, so the fox he pets is not "in the way").
static func _animal_t(animals: Array, focus: Vector3, eye: Vector3) -> float:
	var v := eye - focus
	var len2 := v.length_squared()
	if len2 < 0.01:
		return 1.0
	var t := 1.0
	var skip := 0.8 / sqrt(len2)
	for a: Variant in animals:
		var c: Vector3 = (a as Array)[0]
		var r := float((a as Array)[1]) + 0.15
		var u := clampf((c - focus).dot(v) / len2, 0.0, 1.0)
		if u > skip and u < t and (focus + v * u).distance_to(c) < r:
			t = u - r / sqrt(len2)
	return maxf(t, 0.0)


## An animal right in front of the lens (a hare filling the lower half of the picture), under the line.
static func _animal_at_lens(animals: Array, focus: Vector3, eye: Vector3) -> bool:
	var ahead := focus - eye
	for a: Variant in animals:
		var c: Vector3 = (a as Array)[0]
		var q := c - eye
		if q.length() < 1.6 + float((a as Array)[1]) and q.dot(ahead) > 0.0 and q.length() < ahead.length() - 0.8:
			return true
	return false


## A check without the game (godot --headless -s): the slab finds a wall, the hare is stepped over.
static func demo() -> void:
	var wall := {"x": 0.0, "z": 2.0, "c": 1.0, "s": 0.0, "w": 2.0, "d": 0.1, "bottom": 0.0, "top": 3.0}
	assert(absf(scenery_t([wall], Vector3(0, 1, 0), Vector3(0, 1, 4)) - 0.45) < 0.01)
	assert(scenery_t([wall], Vector3(0, 1, 0), Vector3(0, 7, 4)) == 1.0)
	var hare := [[Vector3(0, 1, 2), 0.35]]
	assert(_animal_t(hare, Vector3(0, 1, 0), Vector3(0, 1, 4)) < 1.0)
	assert(_animal_t(hare, Vector3(0, 1, 0), Vector3(0, 3, 4)) == 1.0)
	assert(_animal_at_lens([[Vector3(0, 0.4, 3), 0.35]], Vector3(0, 1.15, 0), Vector3(0, 1.6, 4)))
	assert(not _animal_at_lens([[Vector3(0, 0.4, 3), 0.35]], Vector3(0, 1.15, 0), Vector3(0, 3.6, 4)))
	print("camera_clear demo ok")
