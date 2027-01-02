class_name SkyState
extends Node
## world.js solarOffset() + updateWorld() daylight, sky-light.js skyMap()/skyLighting(),
## camp.js night glow, scenery.js panes, sunlight.js leafSlope, atmosphere.js grade/rays,
## main.js setTime() (hours 6.7/12/18.28/20.1, T key, save field "hour").
## Autoload "Daylight": the one place every system reads the hour's light from
## (sun_dir, sun_color, hemi_*, fog_*, horizon/zenith/glow, night/warmth/noon, tint).
## `changed` fires when those values change. rate (game hours per second) is 0 like
## the original, where the hour never flows on its own.

signal changed
signal uploaded  # after _upload: Tune lays the studio's values over the hour's

const HOURS: Array[float] = [6.7, 12.0, 18.28, 20.1]  # main.js:125
const DAWN := 5.6  # stage21b: the story's dawn (91-time-of-day 2-10), the sun at the rim; not a T-key hour (its env and canopy are the morning's)
const GLIDE_S := 3.5  # stage21b: s each story change of the hour takes, however far (no jump as a caption opens)
const NAMES: Array[String] = ["아침", "낮", "노을", "저녁"]
const ENV := "res://systems/sky/env_hours.json"

var hour := 12.0  # the player's hour (T key, the hour button, the save's "hour")
var story_hour := -1.0  # stage21b: the story scene's hour (acts.json time), -1 = the player's; never saved
var shown := 12.0  # stage21b: the hour the light is computed for, gliding to story_hour or hour
var force_warmth := -1.0  # Tune time.warmth (노을) 0..1 instead of the hour's; -1 = the hour's
var force_night := -1.0   # Tune time.night (밤)
var turn := Vector2.ZERO  # Tune sun.angle / sun.height (degrees) on top of the hour's sun
var rate := 0.0  # ponytail: >0 flows the clock; per-hour baked data (env, canopy) then snaps to the nearest T-key hour

# Daylight (linear rgb unless noted), recomputed by compute().
var night := 0.0
var warmth := 0.0
var noon := 0.0  # daylight.midsummer
var sun_dir := Vector3.UP
var moon_dir := Vector3.UP  # issue 8: the night's crescent: the hour's bearing, never lower than MOON_MIN (a house template's sun.angle / sun.height would lay it on the horizon behind the trees)
const MOON_MIN := deg_to_rad(34.0)
var sun_offset := Vector3.UP  # solarOffset(): sun position minus target, length 60
var horizon := Vector3.ZERO
var zenith := Vector3.ZERO
var glow := Vector3.ZERO
var sun_color := Vector3.ONE  # key.color (without intensity)
var sun_intensity := 2.0
var hemi_sky := Vector3.ONE  # fill.color after skyLighting's tint
var hemi_ground := Vector3.ONE
var hemi_intensity := 1.8
var fog_color := Vector3.ONE  # linear; three uploads it to the sRGB-space mix
var fog_near := 35.0
var fog_far := 220.0
var shadow_radius := 1.95
var cloud_colors: Array[Vector3] = [Vector3.ONE, Vector3.ONE]
var lantern := Vector3.ZERO  # camp.js nightGlow emissive
var leaf_slope := Vector2.ZERO
var under := false

var _baked: BakedScene
var _key := ""  # inputs of the last upload
var _clouds: Array = [[], []]
var _lanterns: Array[ShaderMaterial] = []
var _air: Array[Node3D] = []
var _env_img: Image
var _env_data: Dictionary = {}
var _canopy: Dictionary = {}
var _env_hour := -1.0
var _glide_want := -99.0  # stage21b: the hour the glide heads for, and its pace (GLIDE_S)
var _glide_speed := 0.0


static func lin(hex: String) -> Vector3:
	var c := Color(hex).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


## main.js setTime(): only the four hours exist; anything else is noon.
func set_hour(h: float) -> void:
	hour = h if HOURS.has(h) or rate > 0.0 else 12.0
	if story_hour < 0.0:
		shown = hour
	compute()


## main.js $('hour').onclick: next of the four hours (caller saves).
func cycle() -> void:
	var i := HOURS.find(nearest(hour))
	set_hour(HOURS[(i + 1) % HOURS.size()])


func label() -> String:
	return NAMES[HOURS.find(nearest(hour))]


static func nearest(h: float) -> float:
	var best := 12.0
	for x: float in HOURS:
		if absf(h - x) < absf(h - best):
			best = x
	return best


## world.js solarOffset(hour).
static func solar_offset(h: float) -> Vector3:
	var phase := PI * (h - 6.0) / 13.0
	var dusk := smoothstep(18.9, 20.4, h)
	return Vector3(-0.82 * cos(phase) - 0.21 - 1.2 * dusk, 0.095 + 0.92 * sin(phase) + 0.81 * dusk, -1.0).normalized() * 60.0


func _grade(day: String, warm: String, dark: String) -> Vector3:
	return lin(day).lerp(lin(warm), warmth).lerp(lin(dark), night)


## world.js updateWorld() daylight and lights, then sky-light.js tint. compact: 128-px sky map (phones).
func compute(eye_y: float = 0.0, compact: bool = true) -> void:
	var h := shown
	night = maxf(smoothstep(18.32, 20.18, h), 1.0 - smoothstep(4.8, 6.4, h))  # stage21b: before the morning, the night's last (DAWN half of it; the four hours as before)
	warmth = (1.0 - smoothstep(6.0, 9.6, h)) * 0.71 + smoothstep(15.0, 18.44, h)
	noon = smoothstep(8.0, 11.3, h) * (1.0 - smoothstep(14.5, 17.8, h))
	if force_warmth >= 0.0 or force_night >= 0.0:  # the studio's dusk / night on any hour: same formulas below
		warmth = force_warmth if force_warmth >= 0.0 else warmth
		night = force_night if force_night >= 0.0 else night
		noon *= 1.0 - maxf(warmth, night)
	sun_offset = solar_offset(h)
	if turn != Vector2.ZERO:
		var flat := Vector2(sun_offset.x, sun_offset.z).length()
		var el := clampf(atan2(sun_offset.y, flat) + deg_to_rad(turn.y), -1.5, 1.5)
		var az := atan2(sun_offset.x, sun_offset.z) + deg_to_rad(turn.x)
		sun_offset = Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * 60.0
	sun_dir = sun_offset.normalized()
	var md := solar_offset(h).normalized()  # the hour's own bearing: sun.angle turns the daylight, not the moon over the rims
	var mf := Vector2(md.x, md.z)
	var mel := maxf(atan2(md.y, mf.length()), MOON_MIN)
	mf = mf.normalized() if mf.length() > 0.001 else Vector2(0.0, -1.0)
	moon_dir = Vector3(mf.x * cos(mel), sin(mel), mf.y * cos(mel))
	horizon = _grade("e4f7ec", "ffbd83", "514677").lerp(lin("a9e4fa"), noon)
	zenith = _grade("428fce", "63599a", "0b1c47").lerp(lin("268fcd"), noon)
	glow = _grade("ffedb6", "ff8038", "4875b6").lerp(lin("fff4cd"), noon)
	cloud_colors = [_grade("d0eceb", "ffc498", "534f7f"), _grade("fffcef", "ffbaa1", "534b78")]
	sun_color = _grade("fff1cf", "ffaa69", "a0ceff").lerp(lin("fff6df"), noon)
	shadow_radius = 2.6 - 0.65 * noon
	sun_intensity = lerpf(2.08 - 0.18 * warmth + 0.62 * noon, 0.93, night)
	hemi_sky = _grade("fffbef", "ffd2c1", "b3c2ff").lerp(lin("d9f5ff"), noon)
	hemi_ground = _grade("a8bfd1", "ad94b8", "8378bb")
	hemi_intensity = lerpf(1.8 - 0.39 * noon, 1.03, night)
	under = eye_y < -15.0
	fog_color = _grade("087982", "176576", "0a354f") if under else _grade("9ed9d9", "f6ad94", "474c77")
	fog_near = 1.0 if under else 30.0 - 9.0 * noon
	fog_far = 47.0 if under else 223.0 - night * 29.0 - 30.0 * noon
	hemi_sky = hemi_sky.lerp(sky_tint(128 if compact else 256), 0.13)
	lantern = Vector3(1.0, 0.62, 0.3) * 0.85 * minf(1.0, night + 0.35 * warmth)  # camp.js:702
	leaf_slope = Vector2(sun_dir.x, sun_dir.z) / maxf(0.32, sun_dir.y)  # sunlight.js
	changed.emit()


## sky-light.js skyMap() average, normalised by its largest channel.
func sky_tint(width: int) -> Vector3:
	var height := width / 2
	var avg := Vector3.ZERO
	var weight := 0.0
	var top := 0.54 - 0.105 * noon
	var halo_k := 1.0 - 0.86 * night
	for j in height:
		var lat := PI * ((j + 0.5) / height - 0.5)
		var y := sin(lat)
		if y < 0.0:
			continue  # below the horizon: not in the average
		var r := cos(lat)
		var base := horizon.lerp(zenith, smoothstep(-0.045, top, y)) * (1.0 - 0.5 * smoothstep(0.46, 1.0, y))
		for i in width:
			var lon := TAU * ((i + 0.5) / width - 0.5)
			var mu := r * (cos(lon) * sun_dir.x + sin(lon) * sun_dir.z) + y * sun_dir.y
			var halo := halo_k * (3.6 * exp(360.0 * (mu - 1.0)) + 0.28 * exp(16.0 * (mu - 1.0)))
			avg += (base + glow * halo) * y * r
			weight += y * r
	avg /= weight
	return avg / maxf(0.001, maxf(avg.x, maxf(avg.y, avg.z)))


func atmosphere_tint(ground: int) -> Vector3:
	# atmosphere.js: grade only past noon .5; season = p.ground
	if noon <= 0.5:
		return Vector3.ZERO
	if ground == 5:
		return Vector3(0.007, 0.013, 0.023)
	if ground == 2:
		return Vector3(0.031, 0.009, -0.009)
	return Vector3(0.021, 0.012, -0.004)


## Find the hour-driven materials of a bake (by their values at the bake's hour).
func bind(baked: BakedScene) -> void:
	_baked = baked
	_key = ""
	_env_hour = -1.0
	_clouds = [[], []]
	_lanterns.clear()
	_air.clear()
	var keep := shown
	shown = float(baked.manifest.get("hour", 12.0))
	compute()
	var at_bake := cloud_colors.duplicate()
	shown = keep
	var paper := lin("f1dfb6")
	for m: ShaderMaterial in baked._all:
		var d: Variant = m.get_shader_parameter(&"diffuse")
		if not d is Vector3:
			continue
		for k in 2:
			if (d as Vector3).distance_to(at_bake[k]) < 1e-4:
				(_clouds[k] as Array).append(m)
		if (d as Vector3).distance_to(paper) < 1e-5 and m.get_shader_parameter(&"emissive") is Vector3:
			_lanterns.append(m)
	for i: int in baked.mesh_nodes:
		if int((baked.manifest.meshes[i] as Dictionary).get("pass", 0)) > 0:
			_air.append(baked.mesh_nodes[i])
	if baked.env_texture:
		_env_img = baked.env_texture.get_image()
		if _env_data.is_empty():
			_env_data = (JSON.parse_string(FileAccess.get_file_as_string(ENV)) as Dictionary).hours
	compute()


## Upload again on the next apply (Tune changed turn or went back to a default).
func refresh() -> void:
	_key = ""


## Push the hour's light to the bake. eye: camera position; hero: shadow target; ground: p.ground.
func apply(view: ThreeView, eye: Vector3, hero: Vector3, ground: int) -> void:
	if rate > 0.0:
		hour = fmod(hour + rate * get_process_delta_time(), 24.0)
	var want := story_hour if story_hour >= 0.0 else hour
	if rate > 0.0 and story_hour < 0.0:
		shown = want
	elif shown != want:  # stage21b: the story's hour comes and goes softly, the short way round the clock (dawn to night through midnight, not noon)
		var d := wrapf(want - shown, -12.0, 12.0)
		if want != _glide_want:
			_glide_want = want
			_glide_speed = absf(d) / GLIDE_S
		var step := _glide_speed * get_process_delta_time()
		shown = want if absf(d) <= step else wrapf(shown + signf(d) * step, 0.0, 24.0)
	var key := "%s|%s|%d" % [shown if rate == 0.0 else snappedf(shown, 0.02), eye.y < -15.0, ground]
	if key != _key:
		_key = key
		compute(eye.y, view.viewport.size.x < 700 * view.pixel_ratio or DisplayServer.is_touchscreen_available())
		_upload(view, ground)
	if _baked and _baked.shadow:
		_baked.shadow.place(hero + sun_offset, hero)  # main.js:1892-1893


func _upload(view: ThreeView, ground: int) -> void:
	var rs := RenderingServer
	rs.global_shader_parameter_set(&"three_sun_color", sun_color * sun_intensity)
	rs.global_shader_parameter_set(&"three_sun_dir", sun_dir)
	rs.global_shader_parameter_set(&"three_hemi_sky", hemi_sky * hemi_intensity)
	rs.global_shader_parameter_set(&"three_hemi_ground", hemi_ground * hemi_intensity)
	var f := Color(fog_color.x, fog_color.y, fog_color.z).linear_to_srgb()
	rs.global_shader_parameter_set(&"three_fog_color", Vector3(f.r, f.g, f.b))
	rs.global_shader_parameter_set(&"three_fog_range", Vector2(fog_near, fog_far))
	rs.global_shader_parameter_set(&"three_shadow_params", Vector4(1024.0, -0.0003, shadow_radius, 1.0))
	view.set_finish(&"tint", atmosphere_tint(ground))
	if _baked == null:
		return
	var b := _baked
	for k: StringName in [&"night", &"leafDusk", &"meadowNight", &"finishNight", &"paneNight", &"ironNight"]:
		b.set_uniform(k, night)
	for k: StringName in [&"warmth", &"leafWarmth", &"paneWarmth"]:
		b.set_uniform(k, warmth)
	for k: StringName in [&"midsummer", &"leafNoon", &"meadowNoon"]:
		b.set_uniform(k, noon)
	b.set_uniform(&"sunDir", sun_dir.slerp(moon_dir, night))  # issue 8: the sky draws its crescent at sunDir after dark: the moon, clear of the horizon
	b.set_uniform(&"meadowSun", sun_dir)
	b.set_uniform(&"horizon", horizon)
	b.set_uniform(&"zenith", zenith)
	b.set_uniform(&"glow", glow)
	b.set_uniform(&"leafSlope", leaf_slope)
	for m: ShaderMaterial in b._all:  # camp.js: the stove glow's {strength: ironNight}
		var names := m.shader.get_shader_uniform_list().map(func(u: Dictionary) -> String: return str(u.name))
		if names.has("strength") and not names.has("clock"):
			m.set_shader_parameter(&"strength", night)
	for k in 2:
		for m: ShaderMaterial in _clouds[k]:
			m.set_shader_parameter(&"diffuse", cloud_colors[k])
	for m: ShaderMaterial in _lanterns:
		m.set_shader_parameter(&"emissive", lantern)
	for n: Node3D in _air:
		n.visible = ground == 0 and noon > 0.5  # atmosphere.js rays/dust (Soljae, past noon .5)
	var h := nearest(shown)
	if h != _env_hour:
		_env_hour = h
		var key := str(h) if h != 12.0 else "12"
		if not _canopy.has(key):
			_canopy[key] = load("res://systems/sky/canopy/%s.png" % key)
		b.set_uniform(&"leafCanopy", _canopy[key])
		_upload_env((_env_data.get(key, {}) as Dictionary).get("env5", []) as Array)
	uploaded.emit()


## Overwrite the PMREM level Lambert reads (LOD 5, 8×8 faces) with the hour's.
func _upload_env(level: Array) -> void:
	if _env_img == null or level.is_empty():
		return
	var size0 := int((_baked.manifest.env as Dictionary).size)
	var s := 8
	var yoff := 0
	var lv := size0
	while lv > s:
		yoff += lv
		lv /= 2
	var k := 0
	for f in 6:
		for y in s:
			for x in s:
				_env_img.set_pixel(f * s + x, yoff + y, Color(float(level[k]), float(level[k + 1]), float(level[k + 2]), float(level[k + 3])))
				k += 4
	_baked.env_texture.update(_env_img)
