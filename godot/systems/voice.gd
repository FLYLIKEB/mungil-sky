# live-voice.js cast, settings(), spoken(), createLiveVoice()
class_name Voice
extends RefCounted
## Live ko-KR reading with the device voice for lines that have no recorded clip.
## Web export: the browser's speechSynthesis through JavaScriptBridge (so the iOS unlock runs
## inside the real touch handler). Elsewhere: DisplayServer.tts_*.

const MALE: Array[String] = ["Grandpa", "Reed", "Eddy", "Rocko"]
const FEMALE: Array[String] = ["Yuna", "Sandy", "Shelley", "Flo"]
# One row per speaker: pitch and rate are SpeechSynthesis values (1 = default),
# voice lists preferred macOS/iOS Korean voice names, first one installed wins.
const CAST: Dictionary = {
	"문길": {"pitch": 0.85, "rate": 0.95, "voice": ["Reed", "Eddy", "Grandpa", "Reed", "Eddy", "Rocko"]},
	"연이": {"pitch": 1.05, "rate": 1.0, "voice": FEMALE},
	"센리큐": {"pitch": 0.7, "rate": 0.82, "voice": MALE},
	"무차우": {"pitch": 0.9, "rate": 0.88, "voice": ["Grandma", "Yuna", "Sandy", "Shelley", "Flo"]},
	"평상의 노인": {"pitch": 0.75, "rate": 0.85, "voice": MALE},
	"요괴 다인": {"pitch": 0.6, "rate": 0.9, "voice": ["Rocko", "Grandpa", "Reed", "Eddy", "Rocko"]},
	"다이묘": {"pitch": 0.7, "rate": 0.92, "voice": ["Eddy", "Grandpa", "Reed", "Eddy", "Rocko"]},
	"승려": {"pitch": 0.8, "rate": 0.84, "voice": MALE},
	"떠돌이 차 상인": {"pitch": 1.0, "rate": 1.05, "voice": ["Eddy", "Grandpa", "Reed", "Eddy", "Rocko"]},
}
# JS \s (spaces incl. U+3000 used between sentences), written out: PCRE \s is ASCII only.
const WS := "[\\t\\n\\x{0B}\\f\\r \\x{A0}\\x{1680}\\x{2000}-\\x{200A}\\x{2028}\\x{2029}\\x{202F}\\x{205F}\\x{3000}\\x{FEFF}]+"

static var _female := RegEx.create_from_string("^(연이|사발의 굽|무차우|설원 다실|찻길 수첩)")
static var _dots := RegEx.create_from_string("[…]+|\\.{2,}")
static var _symbols := RegEx.create_from_string("[·・「」『』“”\"'()\\[\\]{}<>~*_#]")
static var _han := RegEx.create_from_string("[\\x{3400}-\\x{9FFF}]")
static var _spaces := RegEx.create_from_string(WS)


static func settings(speaker: String = "") -> Dictionary:
	if CAST.has(speaker):
		return CAST[speaker]
	if _female.search(speaker):
		return {"pitch": 1.0, "rate": 1.0, "voice": FEMALE}
	return {"pitch": 0.85, "rate": 0.95, "voice": MALE}


## Same readings voices.mjs used for the recordings, plus symbols a voice would spell out.
static func spoken(text: String) -> String:
	var s := text.replace("利休", "리큐")
	s = _replace_first(s, "0/2", "두 묶음 중 영 개")
	s = _replace_first(s, "1/2", "두 묶음 중 한 개")
	s = s.replace("+", "플러스 ")
	s = _dots.sub(s, ", ", true)
	s = _symbols.sub(s, " ", true)
	s = _han.sub(s, "", true)
	s = _spaces.sub(s, " ", true)
	return s.strip_edges()


static func _replace_first(s: String, what: String, with: String) -> String:
	var i := s.find(what)
	return s if i < 0 else s.substr(0, i) + with + s.substr(i + what.length())


# --- createLiveVoice() ---

const WEB_JS := """
(function () {
  if (window.__mgVoice) return;
  var synth = window.speechSynthesis, U = window.SpeechSynthesisUtterance;
  var V = window.__mgVoice = { ok: !!synth && !!U, korean: 0, voices: 0, unlocked: false, current: 0, ended: 0, cut: 0 };
  var korean = [], cur = null;
  function load() { var all = synth.getVoices(); korean = all.filter(function (v) { return /^ko/i.test(v.lang); }); V.korean = korean.length; V.voices = all.length; }
  if (synth) { load(); if (synth.addEventListener) synth.addEventListener('voiceschanged', load); }
  V.stop = function () { if (!cur) return; cur.onend = cur.onerror = null; cur = null; V.current = 0; synth.cancel(); };
  V.speak = function (id, words, names, pitch, rate, volume) {
    V.stop();
    var u = new U(words);
    u.lang = 'ko-KR';
    u.voice = JSON.parse(names).map(function (n) { return korean.find(function (v) { return v.name.indexOf(n) === 0; }); }).find(Boolean) || korean[0] || null;
    u.pitch = pitch; u.rate = rate; u.volume = volume;
    u.onend = u.onerror = function () { if (cur !== u) return; cur = null; V.current = 0; V.ended = id; };
    cur = u; V.current = id;
    synth.speak(u);
    return true;
  };
  // iOS only speaks after an utterance started inside a user gesture, so every
  // gesture tries a silent one until the device confirms it ran (sound.js unlock()).
  V.unlock = function () {
    if (!synth || !U || V.unlocked || cur) return;
    var u = new U('.'); u.volume = 0;
    u.onstart = u.onend = function () { V.unlocked = true; };
    synth.speak(u);
  };
  ['pointerdown', 'keydown', 'touchend'].forEach(function (e) { window.addEventListener(e, V.unlock, true); });
  // The Godot loop stops with the tab, so speech is cut here; Godot sees cut and silences.
  V.hidden = document.hidden;
  function cut() { V.stop(); V.cut++; }
  document.addEventListener('visibilitychange', function () { V.hidden = document.hidden; if (document.hidden) cut(); });
  document.addEventListener('freeze', cut);
  window.addEventListener('pagehide', cut);
})();
"""

var _web := OS.has_feature("web")
var _js: JavaScriptObject
var _current := 0
var _serial := 0
var _done := Callable()
var _started_at := 0.0
var _estimate := 1.0
var _korean: Array[Dictionary] = []  # native: {name, id}
var _cut_seen := 0


func _init() -> void:
	if _web:
		JavaScriptBridge.eval(WEB_JS, true)
		_js = JavaScriptBridge.get_interface("__mgVoice")
	elif DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		for v: Dictionary in DisplayServer.tts_get_voices():
			if String(v.get("language", "")).to_lower().begins_with("ko"):
				_korean.append({"name": String(v.get("name", "")), "id": String(v.get("id", ""))})
		DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _ended)


## An empty voice list means the browser has not reported voices yet; try anyway.
func available() -> bool:
	if _web:
		return _js != null and bool(_js.ok) and (int(_js.korean) > 0 or int(_js.voices) == 0)
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) \
		and (not _korean.is_empty() or DisplayServer.tts_get_voices().is_empty())


## Web: call every frame. Delivers the end of a reading; returns true once when the page
## was hidden, frozen or left (the JS side has already cut the speech).
func poll() -> bool:
	if not _web or _js == null:
		return false
	var ended := int(_js.ended)
	if _current != 0 and ended == _current:
		_ended(ended)
	var cut := int(_js.cut)
	if cut != _cut_seen:
		_cut_seen = cut
		return true
	return false


func hidden() -> bool:
	return _web and _js != null and bool(_js.hidden)


func stop() -> void:
	if _current == 0:
		return
	_current = 0
	_done = Callable()
	if _web:
		_js.stop()
	else:
		DisplayServer.tts_stop()


func speak(text: String, speaker: String, volume: float, done: Callable) -> bool:
	stop()
	var words := spoken(text)
	if words.is_empty() or not available():
		return false
	var s := settings(speaker)
	var pitch: float = s.pitch
	var rate: float = s.rate
	_serial += 1
	_current = _serial
	_done = done
	_started_at = Time.get_ticks_msec() / 1000.0
	_estimate = maxf(1.0, words.length() * 0.17) / rate
	if _web:
		_js.speak(_current, words, JSON.stringify(s.voice), pitch, rate, volume)
	else:
		var id := ""
		for name: String in s.voice:
			for v: Dictionary in _korean:
				if String(v.name).begins_with(name):
					id = v.id
					break
			if id != "":
				break
		if id == "" and not _korean.is_empty():
			id = _korean[0].id
		DisplayServer.tts_speak(words, id, roundi(volume * 100.0), pitch, rate, _current, true)
	return true


func _ended(id: int) -> void:
	if id != _current or _current == 0:
		return
	_current = 0
	var done := _done
	_done = Callable()
	if done.is_valid():
		done.call()


## Seconds the line should take; the device gives no position, only end.
func estimate() -> float:
	return _estimate


func progress() -> float:
	return minf(0.98, (Time.get_ticks_msec() / 1000.0 - _started_at) / _estimate) if _current != 0 else 0.0


func speaking() -> bool:
	return _current != 0
