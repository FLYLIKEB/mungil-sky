class_name StoryLive
extends RefCounted
## New (no original): live story text for the story room (live/story.html).
## A layer over the script: {line id: new text}. The originals (data/scenes.json,
## the strings in code) are never written; a line left out of the layer is the
## original again. Read every 0.5 s like Tune: web fetches data/story/lines.json
## next to index.html, desktop reads --story=<path>. Dev only, never saved.
##   ids: "scene.<scenes.json key>" (the spoken line), "=<original text>" (any HUD text).

const POLL := """
window.mgStory = window.mgStory || (() => {
  const s = { text: '{}' }
  const pull = () => fetch('data/story/lines.json?' + Date.now(), { cache: 'no-store' })
    .then((r) => (r.ok ? r.text() : r.status === 404 ? '{}' : null)).then((t) => { if (t != null) s.text = t }).catch(() => {})
  pull()
  setInterval(pull, 500)
  return s
})()
"""

static var _lines: Dictionary = {}
static var _text := ""
static var _next := 0
static var _path := ""
static var _started := false


## The layer's text for this id, or the original.
static func t(id: String, original: String) -> String:
	_pull()
	var v: Variant = _lines.get(id)
	if v is String and not (v as String).is_empty():
		return v
	return original


## HUD text keyed by what the code wrote.
static func swap(text: String) -> String:
	return t("=" + text, text)


static func _pull() -> void:
	var now := Time.get_ticks_msec()
	if now < _next:
		return
	_next = now + 500
	var text := ""
	if OS.has_feature("web"):
		if not _started:
			JavaScriptBridge.eval(POLL, true)
		text = str(JavaScriptBridge.eval("mgStory.text", true))
	else:
		if not _started:
			for a: String in OS.get_cmdline_user_args():
				if a.begins_with("--story="):
					_path = a.substr(8)
		text = FileAccess.get_file_as_string(_path) if _path != "" and FileAccess.file_exists(_path) else "{}"
	_started = true
	if text == _text or text.strip_edges() == "":
		return
	_text = text
	var data: Variant = JSON.parse_string(text)
	if data is Dictionary:
		_lines = data
