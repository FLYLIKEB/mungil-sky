# sound.js createSound() + music.js createMusic() + zzfx-voice.js zzfxSamples()
class_name Sound
extends Node
## Effects, music, recorded dialogue clips and live reading, as in the original.
## Add one to the tree: `var sound := Sound.new(); add_child(sound)`.
## Web Audio graph → Godot: cue sounds (oscillators, filtered noise, the bronze echo) are
## rendered offline into AudioStreamWAV with the same automation curves, a few variants per
## cue so repeats differ; the six ambience beds are looping band-passed noise whose centre
## follows the original by pitch_scale (constant Q). mix → compressor → volume 0.72 → out.

signal line_finished(line: Dictionary)  ## a clip or live reading reached its end

# ponytail: cues and beds render at 22.05 kHz (every band centre is under 7 kHz) so the
# GDScript render stays short on iPhone web; raise to 44100 if highs sound dull.
const RATE := 22050
const QUIET := 0.00001
const VARIANTS := 3  # ponytail: up to 3 rendered takes per cue instead of a fresh render per play
const VOICES := "res://assets/voices/"
var _live_only := {}  # texts whose recording has another speaker's voice
const MUSIC := "res://assets/audio/morning_tea_and_iron.wav"
const MIX_BUS := "MgMix"
const VOLUME_BUS := "MgVolume"
const CUES: Array[String] = ["select", "seal", "end", "pair", "splash", "rescue", "chop", "build", "book",
	"pick", "parry", "hit", "kill", "ripple", "dodge", "drink", "whisk", "lid", "ceramic", "pour",
	"ride_call", "ride_rise", "ride_mount", "ride_leap", "ride_wind"]  # ride-giant (no original)
# Sounds sound.js update() makes from movement and the camp (same calls, named here).
const INNER: Array[String] = ["jump", "jump_up", "land", "glide_open", "glide_close", "updraft", "slash",
	"warn", "ready", "swing", "step_grass", "step_wood", "spark", "drip", "bird", "bell_quiet", "bell_open"]
# ZzFX patches (MIT, Frank Force). sound.js zz.
const ZZ: Dictionary = {
	"grass": [1, 0.45, 70, 0.004, 0, 0.075, 4, 1, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 1500],
	"wood": [1, 0.2, 190, 0.002, 0, 0.05, 1, 1, 0, 0, 0, 0, 0, 0.4],
	"pick": [1, 0.04, 1046, 0.005, 0.02, 0.2, 0, 1, 0, 0, 523, 0.06],
	"pair": [1, 0, 523, 0.03, 0.1, 0.55, 0, 1, 0, 0, 262, 0.14],
	"select": [1, 0.05, 540, 0.002, 0, 0.055],
}
# name: [band Hz, Q] (sound.js noiseBand loops)
const BEDS: Dictionary = {"breeze": [265.0, 0.76], "leaf": [1900.0, 0.94], "brook": [3200.0, 1.7],
	"fire": [425.0, 1.8], "steam": [2500.0, 2.3], "lift": [710.0, 5.0]}

var enabled := true
var live := Voice.new()
var _ctx := false  # the AudioContext exists (first gesture seen)
var _suspended := false
var _hidden := false
var _clips: Dictionary = {}
var _streams: Dictionary = {}
var _takes: Dictionary = {}  # cue → Array[AudioStreamWAV]
var _warm: Array[String] = []
var _cues: AudioStreamPlayer
var _poly: AudioStreamPlaybackPolyphonic
var _voice: AudioStreamPlayer
var _music: AudioStreamPlayer
var _beds: Dictionary = {}  # name → {player, gain, hz, gain_to, hz_to}
var _volume := 0.72
# speak()
var _reading: Dictionary = {}
var _clip: Dictionary = {}
var _mouth := PackedByteArray()
var _finish_by := 0.0
var _audio_time := -1.0
# music.js
var _music_on := true
var _talking := false
var _music_gain := 0.0
# update()
var _previous: Dictionary = {}
var _stride := 0.0
var _next_bird := 0.0
var _next_spark := 0.0
var _next_drop := 0.0
var _next_bell := 0.0
# offline render buffers
var _buf := PackedFloat32Array()
var _send := PackedFloat32Array()
var _echo := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bus(VOLUME_BUS, "Master")
	_bus(MIX_BUS, VOLUME_BUS)
	var mix := AudioServer.get_bus_index(MIX_BUS)
	if AudioServer.get_bus_effect_count(mix) == 0:
		# DynamicsCompressorNode defaults (threshold -24, knee 30, ratio 12, attack 3 ms, release
		# 250 ms) are a soft knee with +3.66 dB makeup. Chrome's measured sine curve (in → out dB:
		# -24 → -20.3, -12 → -9.4, -6 → -5.2, 0 → -2.3) is matched by Godot's hard-knee compressor
		# at these values within 1.1 dB (-24 → -20.3, -12 → -8.3, -6 → -5.1, 0 → -1.9).
		var c := AudioEffectCompressor.new()
		c.threshold = -12.0
		c.ratio = 1.3
		c.gain = 3.66
		c.attack_us = 3000.0
		c.release_ms = 250.0
		AudioServer.add_bus_effect(mix, c)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(VOLUME_BUS), linear_to_db(_volume))
	_cues = _player(MIX_BUS)
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = 48
	_cues.stream = poly
	_voice = _player(MIX_BUS)
	_voice.finished.connect(_clip_ended)
	_music = _player(VOLUME_BUS)
	_music.volume_db = linear_to_db(QUIET)
	var f := FileAccess.open(VOICES + "index.json", FileAccess.READ)
	if f:
		_clips = JSON.parse_string(f.get_as_text())
	# The scenes' 문길 lines were recorded when the speaker was 무차우 (a grandmother's voice):
	# read them live in 문길's voice instead (owner: 주인공 이름은 문길, 목소리는 문길).
	var scenes: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenes.json"))
	if scenes is Dictionary:
		for v: Variant in (scenes as Dictionary).values():
			if v is Array and (v as Array).size() > 2 and str(v[1]).begins_with("문길"):
				_live_only[str(v[2])] = true


func _bus(bus_name: String, send: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, send)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	# Web defaults to "sample" playback (browser buffer sources): no bus compressor, and
	# pause/pitch behave differently. Mix everything in Godot like the original's one graph.
	p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p)
	return p


## The first user gesture creates the audio graph (sound.js unlock()). Called from _input too.
func unlock() -> void:
	if not _ctx:
		_ctx = true
		_cues.play()
		_poly = _cues.get_stream_playback()
		_start_music()
		# Beds first, then one take of every cue, one render per frame.
		_warm.assign(BEDS.keys())
		_warm.append_array(CUES)
		_warm.append_array(INNER)
	if _suspended and enabled and not _hidden:
		_suspend(false)


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.is_pressed():
		unlock()


func _notification(what: int) -> void:
	# Native mobile: app to background is the page going hidden.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_set_hidden(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_set_hidden(false)


func _set_hidden(h: bool) -> void:
	if h == _hidden:
		return
	_hidden = h
	if h:
		# A suspended context freezes queued sources. Do not wake an old line
		# (or queued button cues) after the tour has moved on.
		silence()
		_suspend(true)
	elif enabled and _ctx:
		_suspend(false)


func _suspend(s: bool) -> void:
	_suspended = s
	for p: AudioStreamPlayer in [_music, _voice]:
		p.stream_paused = s
	if s:
		_cues.stop()  # queued cues are dropped, not resumed
	elif _ctx:
		_cues.play()
		_poly = _cues.get_stream_playback()
	for b: Dictionary in _beds.values():
		(b.player as AudioStreamPlayer).stream_paused = s


func _process(dt: float) -> void:
	if live.poll():
		silence()
	if OS.has_feature("web") and live.hidden() != _hidden:
		_set_hidden(live.hidden())
	if not _warm.is_empty():
		var name: String = _warm.pop_front()
		if BEDS.has(name):
			_make_bed(name)
		elif _takes.get(name, []).size() < VARIANTS:
			_take(name)
	# setTargetAtTime smoothing
	var bus := AudioServer.get_bus_index(VOLUME_BUS)
	var vol_to := 0.72 if enabled else 0.0
	_volume = _approach(_volume, vol_to, dt, 0.018)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(_volume, QUIET)))
	var music_to := (0.023 if _talking else 0.115) if _music_on else 0.0
	_music_gain = _approach(_music_gain, music_to, dt, 0.025 if _talking or not _music_on else 0.25)
	_music.volume_db = linear_to_db(maxf(_music_gain, QUIET))
	for b: Dictionary in _beds.values():
		b.gain = _approach(b.gain, b.gain_to, dt, 0.13)
		b.hz = _approach(b.hz, b.hz_to, dt, 0.19)
		var p: AudioStreamPlayer = b.player
		p.volume_db = linear_to_db(maxf(b.gain, QUIET))
		p.pitch_scale = clampf(b.hz / b.base, 0.05, 4.0)


static func _approach(v: float, to: float, dt: float, tau: float) -> float:
	return to + (v - to) * exp(-dt / tau)


# --- music.js ---

func _start_music() -> void:
	var s := load(MUSIC) as AudioStreamWAV
	if s == null:
		push_warning("배경음악을 재생할 수 없습니다.")
		return
	# extract.mjs baked the 0.18 s crossfade at the 57.7 s seam; loop [fade, seam + fade).
	var fade := roundi(0.18 * s.mix_rate)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = fade
	s.loop_end = roundi(57.7 * s.mix_rate) + fade
	_music.stream = s
	_music.play()


## music.dialogue(): duck under a spoken line.
func music_dialogue(active: bool) -> void:
	_talking = active


## music.toggle(): the 배경음악 button. Returns the new state.
func music_toggle() -> bool:
	_music_on = not _music_on
	return _music_on


func music_enabled() -> bool:
	return _music_on


# --- dialogue (sound.js speak / silence / dialogueBusy / playback) ---

## A subtitle line. It owns its playback position, even across a menu or tab switch.
static func make_line(speaker: String, text: String, seconds: float = 0.0) -> Dictionary:
	return {"text": text, "speaker": speaker, "offset": 0.0, "done": false, "finished": false, "progress": 0.0, "seconds": seconds}


## True when this exact text has a recorded clip (else it is read live).
func has_clip(text: String) -> bool:
	return _clips.has(text)


## main.js / narrative.js call this every frame while the line shows and is not done.
func speak(line: Dictionary) -> void:
	if is_same(_reading, line) or line.done:
		return
	var text: String = line.text
	silence()
	if not enabled or _hidden:
		return
	if not _ctx or not _clips.has(text) or (_live_only.has(text) and String(line.get("speaker", "")).begins_with("문길")):
		# No recording, or the text changed since it was recorded: read it live.
		var finish := func() -> void:
			if not is_same(_reading, line):
				return
			line.done = true
			line.finished = true
			_reading = {}
			music_dialogue(false)
			line_finished.emit(line)
		if _ctx and live.speak(text, String(line.get("speaker", "")), 0.9, finish):
			_reading = line
			music_dialogue(true)
			_finish_by = _now() + live.estimate() * 1000.0 + 5000.0
			return
		line.done = true
		return
	_clip = _clips[text]
	_mouth = Marshalls.base64_to_raw(String(_clip.mouth))
	var stream := _stream(String(_clip.file))
	if stream == null:
		line.done = true
		return
	if float(line.offset) >= stream.get_length():
		line.done = true
		return
	_reading = line
	_voice.stream = stream
	_voice.play(float(line.offset))
	music_dialogue(true)
	_audio_time = -1.0
	_finish_by = _now() + 4000.0


func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		_streams[file] = load(VOICES + file)
	return _streams[file]


func _clip_ended() -> void:
	if _reading.is_empty():
		return
	var line := _reading
	line.done = true
	line.finished = true
	_reading = {}
	music_dialogue(false)
	line_finished.emit(line)


## Stop any line (skip, closing the dialogue, mute).
func silence() -> void:
	if _voice.playing and not _reading.is_empty():
		_reading.offset = _voice.get_playback_position()
	_reading = {}
	music_dialogue(false)
	_finish_by = 0.0
	live.stop()
	_voice.stop()


func stop() -> void:
	silence()


## narrative.js: leaving the chronicle pauses the line where it is.
func pause(line: Dictionary) -> void:
	if is_same(_reading, line):
		silence()


## sound.dialogueBusy. Call once per frame like the original getter: expires a stalled
## clock or a missing end event.
func dialogue_busy() -> bool:
	if _voice.playing:
		var at := _voice.get_playback_position()
		if at > _audio_time:
			_audio_time = at
			_finish_by = _now() + 4000.0
	if not _reading.is_empty() and _now() > _finish_by:
		_reading.done = true
		silence()
	return _voice.playing or live.speaking()


## {progress 0..1, mouth 0..1} for expression.js direction(), or {} when not this line.
func playback(line: Dictionary) -> Dictionary:
	if line.is_empty() or not is_same(_reading, line):
		return {}
	if live.speaking():
		return {"progress": live.progress(), "mouth": maxf(0.0, sin(_now() / 65.0)) * 0.6}
	if not _voice.playing or _suspended:
		return {"progress": float(line.get("progress", 0.0)), "mouth": 0.0}
	var seconds := _voice.get_playback_position()
	var k := int(seconds * 60.0)
	return {"progress": seconds / float(_clip.seconds), "mouth": _mouth[k] / 255.0 if k < _mouth.size() else 0.0}


func speaking() -> bool:
	return _voice.playing or live.speaking()


## The 소리 button. Returns the new state.
func toggle() -> bool:
	unlock()
	enabled = not enabled
	if not enabled:
		silence()
	if enabled:
		cue("select")
	return enabled


static func _now() -> float:
	return float(Time.get_ticks_msec())


# --- cues ---

## One of CUES (sound.js cue()). Unknown names are silent, like the original switch.
func cue(name: String) -> void:
	if CUES.has(name):
		_play(name)


func _play(name: String, gain: float = 1.0) -> void:
	if not _ctx or not enabled or _hidden or _poly == null:
		return
	var takes: Array = _takes.get(name, [])
	var s: AudioStreamWAV = _take(name) if takes.is_empty() else takes.pick_random()
	if _takes.get(name, []).size() < VARIANTS:
		_warm.append(name)  # another take on a later frame, so repeats differ
	if s:
		_poly.play_stream(s, 0.0, linear_to_db(gain))


func _take(name: String) -> AudioStreamWAV:
	var s := render(name)
	if s:
		if not _takes.has(name):
			_takes[name] = []
		_takes[name].append(s)
	return s


## Offline render of one cue: same nodes and automation the original builds per play.
func render(name: String) -> AudioStreamWAV:
	_buf = PackedFloat32Array()
	_send = PackedFloat32Array()
	_echo = false
	match name:
		"select":
			_tone(635, 408, 0.092, 0.053, 0, "triangle")
			_brush(3800, 1100, 0.07, 0.046)
			_zzfx("select", 0.03)
		"seal", "end":
			_bronze(326, 0.084, 0, 3.4)
			_bronze(981, 0.035, 0.14, 2.7)
			_brush(390, 3600, 1.8, 0.08, 0, 0.36)
			if name == "end":
				_bronze(164, 0.068, 0.45, 4.2)
		"pair":
			_brush(1600, 480, 0.56, 0.06, 0, 0.16)
			_bronze(812, 0.037, 0.72, 1.4)
			_zzfx("pair", 0.035, 0.08)
		"splash":
			_brush(350, 3900, 0.52, 0.32, 0, 0.028)
			_brush(1600, 130, 1.45, 0.25, 0.13, 0.11)
			for i in 10:
				_drop(0.12 + i * 0.079, 0.038)
		"rescue":
			_brush(2200, 230, 1.3, 0.19, 0, 0.1)
			_bronze(433, 0.055, 0.4)
		"chop":
			_tone(202, 82, 0.16, 0.14, 0, "triangle")
			_brush(1790, 385, 0.18, 0.15)
		"build":
			for delay: float in [0.0, 0.21, 0.53]:
				_tone(randf_range(195, 218), 91, 0.21, 0.14, delay, "triangle")
				_brush(1900, 540, 0.16, 0.18, delay)
			_bronze(651, 0.04, 0.72)
		"book":
			_brush(910, 4400, 0.32, 0.085, 0, 0.07)
			_brush(2950, 840, 0.24, 0.062, 0.1)
		"pick":
			_brush(2400, 6800, 0.23, 0.087)
			_drop(0.08)
			_drop(0.17)
			_zzfx("pick", 0.03, 0.03)
		"parry":
			_brush(5900, 950, 0.21, 0.32)
			_bronze(1067, 0.11, 0, 1.12)
			_bronze(1435, 0.052, 0.014, 0.74)
		"hit":
			_tone(133, 44, 0.31, 0.26, 0, "triangle")
			_brush(1500, 95, 0.38, 0.36)
		"kill":
			_brush(180, 2550, 1.2, 0.22, 0, 0.16)
			_tone(167, 57, 0.81, 0.105, 0, "triangle")
			_bronze(732, 0.046, 0.34)
		"ripple":
			_drop(0, 0.024)
			_drop(0.11, 0.014)
			_brush(2600, 900, 0.24, 0.022, 0.03, 0.05)
		"dodge":
			_brush(1100, 260, 0.41, 0.23, 0, 0.065)
		"drink":
			_drop(0, 0.046)
			_brush(1600, 510, 0.56, 0.066, 0.04, 0.08)
			_bronze(861, 0.044, 0.43, 0.78)
		"whisk":
			# Short bristle sweeps come in pairs as the wrist reverses direction.
			_brush(1850, 4900, 0.155, 0.104, 0, 0.037)
			_brush(4250, 1350, 0.16, 0.085, 0.115, 0.034)
			_drop(0.11, 0.011)
		"lid":
			_bronze(1242, 0.052, 0, 0.36)
			_bronze(1370, 0.023, 0.059, 0.28)
			_brush(3800, 910, 0.115, 0.038)
		"ceramic":
			_bronze(764, 0.063, 0, 0.68)
			_tone(186, 132, 0.09, 0.067, 0, "triangle")
		"pour":
			_brush(830, 3700, 1.15, 0.135, 0, 0.24)
			for i in 12:
				_drop(i * 0.078, randf_range(0.012, 0.026))
		# ride-giant (no original): the 운룡
		"ride_call":  # a low bronze breath over the clouds
			_bronze(196, 0.07, 0, 3.2)
			_brush(300, 900, 1.6, 0.09, 0.05, 0.5)
		"ride_rise":  # the clouds part: a long deep rush
			_brush(120, 620, 2.2, 0.2, 0, 0.6)
			_tone(70, 112, 1.8, 0.09, 0.1, "triangle", 0.5)
		"ride_mount":  # onto the scales
			_tone(150, 70, 0.3, 0.13, 0, "triangle")
			_brush(700, 260, 0.45, 0.17)
		"ride_leap":
			_brush(460, 1670, 0.32, 0.12)
			_brush(370, 3300, 0.6, 0.2, 0.12, 0.05)
		"ride_wind":  # the air past him on the back (played every ~2 s)
			_brush(520, 760, 2.6, 0.07, 0, 0.8)
		# update() sounds
		"jump":
			_brush(460, 1670, 0.32, 0.12)
		"jump_up":
			_tone(146, 281, 0.18, 0.045, 0, "triangle")
		"land":
			_tone(153, 61, 0.26, 0.14, 0, "triangle")
			_brush(890, 340, 0.31, 0.19)
		"glide_open":
			_brush(370, 3300, 0.54, 0.21, 0, 0.05)
			_bronze(872, 0.036, 0.08)
		"glide_close":
			_brush(2900, 390, 0.54, 0.21, 0, 0.05)
		"updraft":
			_tone(312, 715, 1.1, 0.026, 0, "sine", 0.21)
		"slash":
			_brush(4600, 320, 0.32, 0.29, 0, 0.05)
			_tone(1230, 732, 0.19, 0.042)
		"warn":
			_tone(167, 82, 0.55, 0.11, 0, "triangle")
		"ready":
			_bronze(1190, 0.079, 0, 0.85)
		"swing":
			_brush(1900, 128, 0.42, 0.19, 0, 0.09)
		"step_grass":
			_zzfx("grass", 0.06)
		"step_wood":
			_zzfx("wood", 0.08)
		"spark":  # played at gain flame (sound.js: brush(..., flame * 0.093))
			_brush(randf_range(2100, 5200), 980, randf_range(0.048, 0.11), 0.093)
		"drip":  # played at gain / 0.023
			_drop(0, 0.023)
		"bird":
			var hz := randf_range(1510, 2220)
			_tone(hz, hz * 1.33, 0.155, 0.014, 0, "sine", 0.04)
			_tone(hz * 1.2, hz * 0.92, 0.18, 0.012, 0.18, "sine", 0.046)
		"bell_quiet":
			_bronze(596, 0.026, 0, 2.6)
		"bell_open":
			_bronze(724, 0.026, 0, 2.6)
		_:
			return null
	if _echo:
		_apply_echo()
	return _wav(_buf)


func _grow(n: int) -> void:
	if _buf.size() < n:
		_buf.resize(n)
		_send.resize(n)


func _tone(hz: float, end: float, duration: float, gain: float, delay: float = 0.0, type: String = "sine", attack: float = 0.006) -> void:
	var start := roundi(delay * RATE)
	var n := roundi(duration * RATE)
	_grow(start + n)
	_echo = true
	var ph := 0.0
	var f := hz / RATE
	var ratio := pow(end / hz, 1.0 / n)  # exponentialRampToValueAtTime, as a per-sample factor
	var e := _env(duration, gain, attack)
	var left := int(e[0])
	var v := QUIET
	var tri := type == "triangle"
	for i in n:
		var x: float
		if tri:
			var p := ph - floorf(ph)
			x = 4.0 * p if p < 0.25 else (2.0 - 4.0 * p if p < 0.75 else 4.0 * p - 4.0)
		else:
			x = sin(TAU * ph)
		ph += f
		f *= ratio
		var y := x * v
		_buf[start + i] += y
		_send[start + i] += y  # amp.connect(echo)
		if i < left:
			v += e[1]
		else:
			v *= e[2]


# Web Audio: setValueAtTime(quiet), linearRamp(gain, attack), exponentialRamp(quiet, duration),
# stepped per sample (the exponential as a constant factor): [attack samples, step, factor].
static func _env(duration: float, gain: float, attack: float) -> Array[float]:
	var left := maxi(1, roundi(attack * RATE))
	return [left, (gain - QUIET) / left, pow(QUIET / gain, 1.0 / maxf(1.0, (duration - attack) * RATE))]


# Band-passed white noise with an exponential centre sweep (noiseBand Q 0.9).
func _brush(hz: float, end: float, duration: float, gain: float, delay: float = 0.0, attack: float = 0.012) -> void:
	var start := roundi(delay * RATE)
	var n := roundi(duration * RATE)
	_grow(start + n)
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var b0 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var e := _env(duration, gain, attack)
	var left := int(e[0])
	var v := QUIET
	for i in n:
		if i % 32 == 0:
			var c := _bandpass(hz * pow(end / hz, float(i) / n), 0.9)
			b0 = c[0]
			a1 = c[1]
			a2 = c[2]
		var x := randf_range(-1.0, 1.0)
		var y := b0 * x - b0 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		_buf[start + i] += y * v
		if i < left:
			v += e[1]
		else:
			v *= e[2]


# Web Audio BiquadFilter "bandpass" (cookbook, 0 dB peak): [b0 (= -b2), a1, a2] over a0.
static func _bandpass(hz: float, q: float) -> PackedFloat32Array:
	var w := TAU * hz / RATE
	var alpha := sin(w) / (2.0 * q)
	var a0 := 1.0 + alpha
	return PackedFloat32Array([alpha / a0, -2.0 * cos(w) / a0, (1.0 - alpha) / a0])


func _bronze(hz: float, gain: float, delay: float = 0.0, length: float = 1.5) -> void:
	_tone(hz, hz * 0.998, length, gain, delay)
	_tone(hz * 2.68, hz * 2.68, length * 0.42, gain * 0.31, delay)
	_tone(hz * 4.12, hz * 4.12, length * 0.16, gain * 0.15, delay)


func _drop(delay: float = 0.0, gain: float = 0.029) -> void:
	var hz := randf_range(440, 810)
	_tone(hz, hz * 1.91, 0.083, gain, delay)


func _zzfx(name: String, gain: float, delay: float = 0.0) -> void:
	var data := zzfx_samples(RATE, ZZ[name])
	var start := roundi(delay * RATE)
	_grow(start + data.size())
	for i in data.size():
		_buf[start + i] += data[i] * gain


# Short, dark reflections for bronze, wood and ceramic transients: delay 0.143 s →
# lowpass 2300 Hz (Q 1) → gain 0.19 → mix, fed back into the delay. Linear, so per cue.
func _apply_echo() -> void:
	var d := roundi(0.143 * RATE)
	var n := _buf.size()
	_grow(n + d * 5)
	n = _buf.size()
	var line := PackedFloat32Array()
	line.resize(n)
	var w := TAU * 2300.0 / RATE
	var alpha := sin(w) / (2.0 * pow(10.0, 1.0 / 20.0))  # lowpass Q is in dB
	var a0 := 1.0 + alpha
	var b0 := (1.0 - cos(w)) / 2.0 / a0
	var b1 := (1.0 - cos(w)) / a0
	var a1 := -2.0 * cos(w) / a0
	var a2 := (1.0 - alpha) / a0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in n:
		var x := line[i - d] if i >= d else 0.0
		var y := b0 * x + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		var tail := y * 0.19
		_buf[i] += tail
		line[i] = _send[i] + tail


static func _wav(data: PackedFloat32Array, rate: int = RATE) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, clampi(roundi(data[i] * 32767.0), -32768, 32767))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = bytes
	return s


## zzfx-voice.js zzfxSamples(): ZzFX v1.4.0 buildSamples by Frank Force (MIT), unchanged math.
## `rand` replaces Math.random() (tests pass a fixed value).
static func zzfx_samples(sample_rate: float, args: Array, rand: float = -1.0) -> PackedFloat32Array:
	var a: Array[float] = [1, 0.05, 220, 0, 0, 0.1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]
	for i in args.size():
		a[i] = float(args[i])
	var volume := a[0]
	var randomness := a[1]
	var frequency := a[2]
	var attack := a[3]
	var sustain := a[4]
	var release := a[5]
	var shape := a[6]
	var shape_curve := a[7]
	var slide := a[8]
	var delta_slide := a[9]
	var pitch_jump := a[10]
	var pitch_jump_time := a[11]
	var repeat_time := a[12]
	var noise := a[13]
	var modulation := a[14]
	var bit_crush := a[15]
	var delay := a[16]
	var sustain_volume := a[17]
	var decay := a[18]
	var tremolo := a[19]
	var filter := a[20]
	var r := randf() if rand < 0.0 else rand
	slide *= 500.0 * TAU / sample_rate / sample_rate
	var start_slide := slide
	frequency *= (1.0 + randomness * 2.0 * r - randomness) * TAU / sample_rate
	var start_frequency := frequency
	var mod_offset := 0.0
	var repeat := 0
	var crush := 0
	var jump := 1
	var t := 0.0
	var s := 0.0
	var f := 0.0
	var quality := 2.0
	var w := TAU * absf(filter) * 2.0 / sample_rate
	var cs := cos(w)
	var alpha := sin(w) / 2.0 / quality
	var a0 := 1.0 + alpha
	var a1 := -2.0 * cs / a0
	var a2 := (1.0 - alpha) / a0
	var sg := -1.0 if filter < 0.0 else 1.0
	var b0 := (1.0 + sg * cs) / 2.0 / a0
	var b1 := -(sg + cs) / a0
	var b2 := b0
	var x2 := 0.0
	var x1 := 0.0
	var y2 := 0.0
	var y1 := 0.0
	attack = attack * sample_rate if attack * sample_rate != 0.0 else 9.0  # min attack (no pop)
	decay *= sample_rate
	sustain *= sample_rate
	release *= sample_rate
	delay *= sample_rate
	delta_slide *= 500.0 * TAU / pow(sample_rate, 3.0)
	modulation *= TAU / sample_rate
	pitch_jump *= TAU / sample_rate
	pitch_jump_time *= sample_rate
	var repeat_n := int(repeat_time * sample_rate)
	var length := int(attack + decay + sustain + release + delay)
	var crush_n := int(bit_crush * 100.0)
	var b := PackedFloat32Array()
	b.resize(maxi(length, 0))
	for i in length:
		crush += 1
		if crush_n == 0 or crush % crush_n == 0:
			if shape > 4.0:
				s = 1.0 if fposmod(t / TAU, 1.0) < shape_curve / 2.0 else -1.0
			elif shape > 3.0:
				s = sin(t * t * t)
			elif shape > 2.0:
				s = maxf(minf(tan(t), 1.0), -1.0)
			elif shape > 1.0:
				s = 1.0 - fmod(fmod(2.0 * t / TAU, 2.0) + 2.0, 2.0)
			elif shape > 0.0:
				s = 1.0 - 4.0 * absf(roundf(t / TAU) - t / TAU)
			else:
				s = sin(t)
			var env: float
			if i < attack:
				env = i / attack
			elif i < attack + decay:
				env = 1.0 - ((i - attack) / decay) * (1.0 - sustain_volume)
			elif i < attack + decay + sustain:
				env = sustain_volume
			elif i < length - delay:
				env = (length - i - delay) / release * sustain_volume
			else:
				env = 0.0
			var shaped := s if shape > 4.0 else (-1.0 if s < 0.0 else 1.0) * pow(absf(s), shape_curve)
			s = (1.0 - tremolo + tremolo * sin(TAU * i / repeat_n) if repeat_n != 0 else 1.0) * shaped * env
			if delay != 0.0:
				s = s / 2.0 + (0.0 if delay > i else (1.0 if i < length - delay else (length - i) / delay) * b[int(i - delay)] / 2.0 / volume)
			if filter != 0.0:
				var y := b2 * x2 + b1 * x1 + b0 * s - a2 * y2 - a1 * y1
				x2 = x1
				x1 = s
				y2 = y1
				y1 = y
				s = y
		slide += delta_slide
		frequency += slide
		f = frequency * cos(modulation * mod_offset)
		mod_offset += 1.0
		t += f + f * noise * (fmod(float(i) * i * TAU, 2.0) - 1.0)
		if jump != 0:
			jump += 1
			if jump > pitch_jump_time:
				frequency += pitch_jump
				start_frequency += pitch_jump
				jump = 0
		if repeat_n != 0:
			repeat += 1
			if repeat % repeat_n == 0:
				frequency = start_frequency
				slide = start_slide
				if jump == 0:
					jump = 1
		b[i] = s * volume
	return b


# --- ambience beds (sound.js noiseBand loops + bed()) ---

func _make_bed(name: String) -> void:
	var hz: float = BEDS[name][0]
	var c := _bandpass(hz, BEDS[name][1])
	var n := RATE * 3
	var noise := PackedFloat32Array()
	noise.resize(n)
	for i in n:
		noise[i] = randf_range(-1.0, 1.0)
	# Two passes over the 3 s noise loop: the second starts in the filter's steady state,
	# so the looped output has no seam (the original loops the same 3 s buffer).
	var out := PackedFloat32Array()
	out.resize(n)
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for pass_i in 2:
		for i in n:
			var x := noise[i]
			var y := c[0] * x - c[0] * x2 - c[1] * y1 - c[2] * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			out[i] = y
	var s := _wav(out)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	var p := _player(MIX_BUS)
	p.stream = s
	p.volume_db = linear_to_db(QUIET)
	p.play(randf_range(0.0, 2.0))
	p.stream_paused = _suspended
	_beds[name] = {"player": p, "base": hz, "hz": hz, "hz_to": hz, "gain": 0.0, "gain_to": 0.0}


static func _close(d: float) -> float:
	return maxf(0.0, 1.0 - d / 7.0)


func _bed(name: String, gain: float, hz: float = 0.0) -> void:
	if not _beds.has(name):
		return
	_beds[name].gain_to = gain
	if hz != 0.0:
		_beds[name].hz_to = hz


## sound.js update(t, dt, p, j, mode), once per frame. `s` holds what the original reads from
## p, j and journey.js (the caller computes them):
##   mode: String; ground: int (-1 = not on an island); vx, vy, vz: float; swim, climb, glide: bool
##   fire_dist, spring_dist: float, distance(p, places[ground].fire / .spring) (INF if none)
##   phase: String ("" = no tea step); heat: float; slash: int; build: int; style: String
##   foe_active, foe_wind, foe_swing: bool (j.foes[ground]); ready: bool (canParry(p, j, foe))
func update(t: float, dt: float, s: Dictionary) -> void:
	var mode: String = s.get("mode", "")
	if not _reading.is_empty() and (_hidden or not (mode == "play" or mode == "talk")):
		silence()
	if not _ctx or not enabled or _suspended:
		return
	var play := mode == "play"
	var ground: int = s.get("ground", -1)
	var on_land := ground >= 0
	var vy: float = s.get("vy", 0.0)
	var speed := Vector2(s.get("vx", 0.0), s.get("vz", 0.0)).length()
	var swim: bool = s.get("swim", false)
	var glide: bool = s.get("glide", false)
	var air: bool = play and not on_land and not swim and not s.get("climb", false)
	var wind := minf(1.0, (speed + absf(vy)) / 24.0) if air else 0.0
	var gust := 0.8 + 0.13 * sin(t * 0.63) + 0.07 * sin(t * 1.74)
	var phase: String = s.get("phase", "")
	var heat: float = s.get("heat", 0.0)
	var focus := 0.32 if phase != "" else 1.0
	var flame := 1.0 if phase != "" else (_close(s.get("fire_dist", INF)) if on_land else 0.0)
	var spring := _close(s.get("spring_dist", INF)) if on_land else 0.0
	var pouring := phase == "pour"
	var whisking := phase == "whisk"
	var boiling := phase == "heat"
	var up: bool = air and glide and vy > 1.0
	_bed("breeze", (0.064 + wind * 0.19) * gust * focus, 220 + wind * 380)
	_bed("leaf", (0.018 + wind * 0.044) * gust * focus, 1600 + 620 * gust)
	_bed("lift", 0.077 if up else 0.0, 550 + maxf(0.0, vy) * 25)
	_bed("brook", (0.07 + speed * 0.014 if swim else spring * 0.036 * focus) + Taste.brook)  # systems/taste: 회감, the water sounds near
	_bed("fire", flame * 0.056)
	var kettle: float = s.get("kettle", 0.0)  # char-future-girl v3: 하루's time machine boiling as it comes down
	_bed("steam", maxf(kettle * 0.05, 0.016 if whisking else (0.042 if pouring else (heat * 0.00067 if boiling else 0.0))), 1300 + heat * 24 + kettle * 900)
	var slash: int = s.get("slash", 0)
	var foe_wind: bool = s.get("foe_wind", false)
	var foe_swing: bool = s.get("foe_swing", false)
	var ready: bool = s.get("ready", false)
	var build: int = s.get("build", 0)
	var prev := _previous
	if play and prev.get("play", false) and phase == "":
		if air and prev.on_land:
			_play("jump")
			if vy > 0.0:
				_play("jump_up")
		if on_land and not prev.on_land:
			_play("land")
		if air and glide != prev.glide:
			_play("glide_open" if glide else "glide_close")
		if up and not prev.up:
			_play("updraft")
		if slash > prev.slash:
			_play("slash")
		if foe_wind and not prev.warning:
			_play("warn")
		if ready and not prev.ready:
			_play("ready")
		if foe_swing and not prev.swing:
			_play("swing")
		if on_land and speed > 0.8:
			_stride += speed * dt
			if _stride > 2.15:
				_stride = fmod(_stride, 2.15)
				_play("step_wood" if ground == 3 and build > 0 and flame > 0.2 else "step_grass")
	if t > _next_spark and flame > 0.11:
		_play("spark", flame)
		_next_spark = t + randf_range(0.15, 0.82)
	if t > _next_drop and (pouring or boiling or spring > 0.35 or kettle > 0.3):
		_play("drip", 1.0 if pouring or boiling or kettle > 0.3 else 0.012 * spring / 0.023)
		_next_drop = t + (randf_range(0.09, 0.34) if pouring or boiling else randf_range(0.7, 2.2))
	if t > _next_bird and on_land and phase == "" and not s.get("foe_active", false):
		_play("bird")
		_next_bird = t + randf_range(5, 12)
	if t > _next_bell and ground == 3 and build >= 2:
		_play("bell_quiet" if s.get("style", "") == "quiet" else "bell_open")
		_next_bell = t + randf_range(7, 14)
	_previous = {"on_land": on_land, "glide": glide, "up": up, "slash": slash, "warning": foe_wind,
		"swing": foe_swing, "ready": ready, "play": play}
