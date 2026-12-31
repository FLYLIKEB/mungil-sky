extends SceneTree
## B8 sound check against the original (reference from check.mjs):
##   node assets/voices/check.mjs > /tmp/mg-sound-ref.json
##   godot --headless --path . --script res://assets/voices/check.gd -- /tmp/mg-sound-ref.json
## 1. every spoken line goes to clip or live reading exactly as the original decides
## 2. spoken() and the cast settings match live-voice.js
## 3. ZzFX samples match zzfx-voice.js (Math.random fixed)  4. cue table = sound.js switch
## 5. every cue renders, a clip line plays to its end and reports line_finished

var fails := 0


func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		printerr("FAIL ", what)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0] if args.size() else "/tmp/mg-sound-ref.json"))
	var sound := Sound.new()
	root.add_child(sound)
	await process_frame
	if args.size() > 1:  # dump noise-free renders for webaudio.cjs
		var cues := {}
		for name: String in ["ceramic", "ready", "warn", "updraft", "bell_open", "jump_up"]:
			var w := sound.render(name)
			var a := []
			for i in range(0, w.data.size(), 2):
				a.append(w.data.decode_s16(i) / 32767.0)
			cues[name] = a
		var f := FileAccess.open(args[1], FileAccess.WRITE)
		f.store_string(JSON.stringify({"rate": Sound.RATE, "cues": cues}))
		f.close()
	var clip := 0
	var live := 0
	for l: Dictionary in ref.lines:
		var text: String = l.text
		ok(sound.has_clip(text) == bool(l.clip), "clip/live split: " + text)
		if l.clip: clip += 1
		else: live += 1
		ok(Voice.spoken(text) == String(l.spoken), "spoken(%s) = [%s] want [%s]" % [text, Voice.spoken(text), l.spoken])
		var s := Voice.settings(String(l.speaker))
		var want: Dictionary = l.settings
		ok(is_equal_approx(float(s.pitch), float(want.pitch)) and is_equal_approx(float(s.rate), float(want.rate)) \
			and str(s.voice) == str(want.voice), "settings(%s) %s want %s" % [l.speaker, s, want])
	print("lines %d: clip %d, live %d (original: clip %d)" % [ref.lines.size(), clip, live, ref.lines.filter(func(x: Dictionary) -> bool: return x.clip).size()])
	var worst := 0.0
	for name: String in ref.zzfx:
		var want: Array = ref.zzfx[name]
		var got := Sound.zzfx_samples(44100, Sound.ZZ[name], 0.5)
		ok(got.size() == want.size(), "zzfx %s length %d want %d" % [name, got.size(), want.size()])
		var d := 0.0
		for i in mini(got.size(), want.size()):
			d = maxf(d, absf(got[i] - float(want[i])))
		worst = maxf(worst, d)
		ok(d < 1e-4, "zzfx %s max diff %f" % [name, d])
	print("zzfx max sample diff ", worst)
	ok(str(Sound.CUES) == str(ref.cues), "cue table %s want %s" % [Sound.CUES, ref.cues])
	var total := 0.0
	var slowest := ""
	var slow_ms := 0.0
	for name: String in Sound.CUES + Sound.INNER:
		var a := Time.get_ticks_usec()
		var w := sound.render(name)
		var ms := (Time.get_ticks_usec() - a) / 1000.0
		total += ms
		if ms > slow_ms:
			slow_ms = ms
			slowest = name
		ok(w != null and w.get_length() > 0.04, "render " + name)
		var peak := 0.0
		for i in range(0, w.data.size(), 2):
			peak = maxf(peak, absf(w.data.decode_s16(i) / 32768.0))
		ok(peak > 0.001 and peak < 1.0, "render %s peak %f" % [name, peak])
	print("rendered %d cues in %.0f ms (slowest %s %.0f ms)" % [Sound.CUES.size() + Sound.INNER.size(), total, slowest, slow_ms])
	# A recorded line plays to its end and reports it; skipping stops it at once.
	sound.unlock()
	var first: Dictionary = ref.lines[0]
	var line := Sound.make_line(first.speaker, first.text)
	var ended := [false]
	sound.line_finished.connect(func(l: Dictionary) -> void: ended[0] = is_same(l, line))
	sound.speak(line)
	ok(sound.speaking(), "clip starts")
	await create_timer(0.5).timeout
	ok(float(sound.playback(line).get("progress", 0.0)) > 0.0, "playback progress")
	sound.silence()
	ok(not sound.speaking() and float(line.offset) > 0.2, "skip stops and keeps offset %f" % line.offset)
	sound.speak(line)
	var until := Time.get_ticks_msec() + 15000
	while not ended[0] and Time.get_ticks_msec() < until:
		await process_frame
		sound.dialogue_busy()
	ok(ended[0] and line.finished, "clip line finished signal")
	sound.free()
	print("sound check: ", "FAIL %d" % fails if fails else "PASS")
	quit(1 if fails else 0)
