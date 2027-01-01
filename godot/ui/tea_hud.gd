# main.js showCamp() + tea button handlers, tea-ui.js renderTeaUI()/addEffects()/gauge(), through Hud.
class_name TeaHud
extends Node
## Writes the original #ritual panel (ui/web/play.html, styles.css) with Hud.put
## and turns Hud.pressed(id) into Tea calls. The browser draws the Hangul text
## (RULES: no draw_string for UI text). Call show() after every state change
## (once a frame is fine: Hud.put drops unchanged values).

var tea: Tea
var _effects := false  # tea-ui.js `initialized` (per mounted play screen)
var hud_off := false  # issue 1: a guest is being served (the play HUD and the ritual panel step aside)
var covered := false  # night-ui: a talk or the ending is on screen (only #hud steps aside; the ritual panel stays as it is)


func _init(service: Tea) -> void:
	tea = service


## GameInput action -> the main.js e.code Tea.key reads. choice_3..7 and tea_auto
## come from patches/integrate-soljae.patch (game_input.gd).
const KEY_OF := {"cancel": KEY_ESCAPE, "interact": KEY_E, "jump": KEY_SPACE, "tea_auto": KEY_A,
	"choice_1": KEY_1, "choice_2": KEY_2, "choice_3": KEY_3, "choice_4": KEY_4, "choice_5": KEY_5, "choice_6": KEY_6, "choice_7": KEY_7}

var _drag := false


func _ready() -> void:
	Hud.pressed.connect(_on_pressed)
	Hud.screen.connect(func(_name: String) -> void: _effects = false)


## main.js window.onkeydown while a tea is open, and the canvas whisk drag
## (pointerdown/pointermove on the 3D view; the DOM panel takes its own clicks).
func _unhandled_input(e: InputEvent) -> void:
	if tea.j.get("phase", "") == "":
		return
	if e is InputEventKey and (e as InputEventKey).pressed and not e.is_echo():
		if tea.j.get("phase", "") == "build":  # issue 6: main.js keydown in 'build': E / 1 / Space repair, 2 the quiet hall
			for action: String in ["interact", "jump", "choice_1", "choice_2"]:
				if InputMap.has_action(action) and e.is_action_pressed(action):
					if action != "choice_2":
						Hud.press("openHall")
					elif int(tea.j.get("build", 0)) == 2:
						Hud.press("quietHall")
					get_viewport().set_input_as_handled()
					return
		for action: String in KEY_OF:
			if InputMap.has_action(action) and e.is_action_pressed(action) and tea.key(KEY_OF[action], 0):
				get_viewport().set_input_as_handled()
				show()
				return
	elif (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
		_drag = e.is_pressed()
		if _drag:
			tea.pointer_down((e as InputEventMouse).position.x if e is InputEventMouse else (e as InputEventScreenTouch).position.x)
	elif _drag and (e is InputEventMouseMotion or e is InputEventScreenDrag):
		tea.pointer_move((e as InputEventMouse).position.x if e is InputEventMouse else (e as InputEventScreenDrag).position.x, 0)


## main.js button handlers for the panel.
func _on_pressed(id: String) -> void:
	if tea.j.get("phase", "") == "":
		return
	if Tea.TEAS.has(id):
		tea.pick(id)
	elif id == "autoTea":
		tea.toggle_auto()
	elif id == "leave":
		tea.leave()
	elif id == "serve":
		tea.serve_click(0)  # ponytail: ground 0 (Soljae camp) until the journey port gives places
	else:
		return
	show()


## main.js showCamp() for every phase except 'build' (hall repair, not ported).
func show() -> void:
	var phase: String = tea.j.get("phase", "")
	Hud.put("ritual", "hidden", phase == "" or hud_off)  # issue 1: a guest's cup brews by itself; the guest is the picture
	Hud.put("hud", "hidden", phase != "" or hud_off or covered)
	Hud.put("ritual", "attr:data-phase", phase)
	Hud.put("ritual", "attr:data-auto", str(tea.auto_tea).to_lower())
	Hud.put("autoTea", "attr:aria-pressed", str(tea.auto_tea).to_lower())  # main.js sets it on each toggle (click or A)
	if phase == "build":
		_render_build()  # issue 6: the hall repair panel (main.js showCamp 'build')
		return
	if phase == "":
		return
	_render()


## issue 6: main.js showCamp() in 'build' with pictures: the button shows the stage it raises
## (마루 · 지붕 · 등불), the timber in hand is a count of logs. The original names stay as short labels;
## the original recipe lines are left out (the narrative shows the chapter lines).
const REPAIR_NAMES: Array[String] = ["나룻배로 마루 잇기", "문짝으로 지붕 받치기", "긴 평상 · 모두에게"]
const REPAIR_ART: Array[String] = [
	"M3 17h18M3 20h18M5 17V7M19 17V7M5 7h14M12 7v10",  # fresh posts on a deck
	"M2 10l10-6 10 6M5 10v9M19 10v9M3 19h18M8 14h8",  # the roof on its posts
	"M12 2v3M9 5h6l-1 8h-4zM10 13v2h4v-2M3 20h18M5 20v-3M19 20v-3",  # a lit lamp over the long bench
]
const QUIET_ART := "M3 19q9-3 18 0M5 15a2.5 2 0 1 0 5 0a2.5 2 0 1 0-5 0M13 14a3.5 2.5 0 1 0 7 0a3.5 2.5 0 1 0-7 0M4 22h16"  # a stone garden for two


static func _svg(d: String) -> String:
	return '<svg aria-hidden="true" width="30" height="30" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="%s"/></svg>' % d


func _render_build() -> void:
	var b := clampi(int(tea.j.get("build", 0)), 0, 2)
	var wood := int(tea.j.get("timber", 0))
	for key: String in ["choices", "serve", "meter", "teaValue"]:
		Hud.put(key, "hidden", true)
	Hud.put("repairs", "hidden", false)
	Hud.put("ritualName", "text", "다실을 잇다　%d / 3" % b)
	var logs := ""
	for i: int in mini(wood, 3):
		logs += '<svg aria-hidden="true" width="22" height="14" viewBox="0 0 22 14" fill="none" stroke="currentColor" stroke-width="1.4"><rect x="1" y="3" width="16" height="8" rx="4"/><ellipse cx="17" cy="7" rx="3" ry="4"/></svg>'
	Hud.put("recipe", "hidden", false)
	Hud.put("recipe", "html", '<span class="timber" aria-label="목재 %d">%s</span>' % [wood, logs if wood > 0 else _svg("M12 21V9M7 13l5-4 5 4M4 21h16")])  # no timber: a pine to fell
	Hud.put("openHall", "html", "%s<span><span>1</span> %s</span>" % [_svg(REPAIR_ART[b]), REPAIR_NAMES[b]])
	Hud.put("openHall", "attr:aria-label", REPAIR_NAMES[b])
	Hud.put("quietHall", "hidden", b != 2)
	Hud.put("quietHall", "html", "%s<span><span>2</span> 돌정원 · 두 사람</span>" % _svg(QUIET_ART))
	Hud.put("quietHall", "attr:aria-label", "돌정원 · 두 사람")


## tea-ui.js addEffects(): cup art and titles on the seven buttons.
func _add_effects() -> void:
	for i: int in Tea.ORDER.size():
		var key: String = Tea.ORDER[i]
		var row: Array = Tea.TEAS[key]
		Hud.put(key, "html", "<span>%d</span> %s%s" % [i + 1, Tea.SHORT[key], cup_art(key)])
		Hud.put(key, "attr:aria-keyshortcuts", str(i + 1))
		var prep := "다완 · 격불 7회" if key == "matcha" else "개완 · %s초" % row[2]
		var title := "%s · %s · %s℃ · %s · %s" % [row[0], row[3], row[1], prep, row[4]]
		Hud.put(key, "attr:title", title)
		Hud.put(key, "attr:aria-label", title)
	_effects = true


## tea-ui.js cupArt(key), same markup.
static func cup_art(key: String) -> String:
	var c: Array = Tea.CUPS[key]
	var clay := key == "matcha"
	return ("<svg class=\"infusion\" aria-hidden=\"true\" viewBox=\"0 0 56 42\" stroke=\"none\">"
		+ "<defs><linearGradient id=\"ware-%s\"><stop stop-color=\"%s\"/><stop offset=\".32\" stop-color=\"%s\"/><stop offset=\"1\" stop-color=\"%s\"/></linearGradient>"
		% [key, "#8b5c3d" if clay else "#acc1bb", "#e5bf8e" if clay else "#fff9e8", "#96633e" if clay else "#8faaa9"]
		+ "<radialGradient id=\"brew-%s\" cx=\".36\" cy=\".65\" r=\".64\"><stop stop-color=\"%s\"/><stop offset=\"1\" stop-color=\"%s\"/></radialGradient></defs>" % [key, c[1], c[0]]
		+ "<g stroke=\"none\"><ellipse cx=\"28\" cy=\"36\" rx=\"18\" ry=\"3\" fill=\"#071518\" opacity=\".56\"/>"
		+ "<path d=\"M18 30v5q10 4 20 0v-5M3 13Q8 35 28 34T53 13\" fill=\"url(#ware-%s)\"/>" % key
		+ "<ellipse cx=\"28\" cy=\"13\" rx=\"25\" ry=\"10\" fill=\"%s\"/>" % ("#e3b884" if clay else "#fff6d9")
		+ "<ellipse cx=\"28\" cy=\"13\" rx=\"22\" ry=\"8\" fill=\"url(#brew-%s)\"/>" % key
		+ "<path d=\"M10 13q1-4 13-5m17 9 4-2\" fill=\"none\" stroke=\"#fffbd9\" opacity=\".72\" stroke-width=\"1.6\"/>"
		+ ("<path d=\"M7 21q20 10 42 0M12 27q13 6 30 2\" stroke=\"#8e5d39\" opacity=\".55\" fill=\"none\"/><g fill=\"#d2e095\"><circle cx=\"33\" cy=\"10\" r=\"1.5\"/><circle cx=\"30\" cy=\"8\" r=\".8\"/><circle cx=\"37\" cy=\"11\" r=\"1\"/></g>" if clay else "")
		+ "</g></svg><svg class=\"tea-effect\" aria-hidden=\"true\" viewBox=\"0 0 24 24\"><path d=\"%s\"/></svg>" % c[2])


## tea-ui.js renderTeaUI(j, warning); the numbers come from Tea.view().
func _render() -> void:
	if not _effects:
		_add_effects()
	var v := tea.view()
	var menu: bool = v.menu
	var phase: String = v.phase
	Hud.put("ritual", "attr:data-tea", v.tea)
	Hud.put("choices", "hidden", not menu)
	Hud.put("repairs", "hidden", true)
	Hud.put("recipe", "hidden", false)
	var warn: bool = v.warning
	Hud.put("recipe", "attr:data-warning", str(warn).to_lower())
	Hud.put("recipe", "attr:role", "alert" if warn else "status")
	Hud.put("recipe", "attr:aria-live", "assertive" if warn else "polite")
	Hud.put("teaValue", "hidden", menu)
	Hud.put("serve", "hidden", menu)
	Hud.put("meter", "hidden", menu or phase == "pour" or phase == "sip")
	if menu:
		for key: String in Tea.ORDER:  # G2: a small can mark on teas I made myself (garden_making.css .mine)
			Hud.put(key, "class:mine", TeaMaking.pantry_id(tea.j, key) != "")
		Hud.put("ritual", "attr:data-timing", "none")
		Hud.put("ritualName", "text", v.name)
		Hud.put("leafCount", "text", str(v.leaves))
		Hud.put("waterCount", "text", str(v.water))
		Hud.put("recipe", "text", v.recipe)
		return
	if not Tea.ACTIONS.has(phase):
		return
	Hud.put("serve", "attr:data-action", phase)
	Hud.put("serve", "html", "<svg aria-hidden=\"true\" width=\"21\" height=\"21\" viewBox=\"0 0 24 24\" stroke-width=\"1.5\"><path d=\"%s\"/></svg><span>%s</span><kbd>E</kbd>" % [v.icon, v.label])
	Hud.put("serve", "attr:aria-label", "%s (E)" % v.label)
	Hud.put("serve", "attr:aria-keyshortcuts", "E Space")
	Hud.put("ritualName", "text", v.name)
	if phase in ["heat", "steep", "whisk"]:
		_gauge(v, phase)
	Hud.put("ritual", "attr:data-timing", v.timing)
	Hud.put("teaValue", "text", v.value)
	Hud.put("recipe", "text", v.recipe)


## tea-ui.js gauge(): the golden zone, the bar and the meter's aria values.
func _gauge(v: Dictionary, phase: String) -> void:
	var heat := phase == "heat"
	var whisk := phase == "whisk"
	var row: Array = Tea.TEAS[v.tea]
	var n := float(tea.j.strokes) if whisk else (float(tea.j.heat) if heat else float(tea.j.clock))
	var lo := 0.0 if not heat else 48.0
	var target := 7.0 if whisk else (float(row[1]) if heat else Tea.steep_target(tea.j))
	var hi := 7.0 if whisk else (100.0 if heat else maxf(6.0, target + 3.0))
	Hud.put("teaTarget", "hidden", whisk)
	Hud.put("teaTarget", "style:left", _pct(v.start))
	Hud.put("teaTarget", "style:width", _pct(v.width))
	Hud.put("bar", "style:width", _pct(v.bar))
	Hud.put("meter", "attr:role", "meter")
	Hud.put("meter", "attr:aria-valuemin", _num(lo))
	Hud.put("meter", "attr:aria-valuemax", _num(hi))
	Hud.put("meter", "attr:aria-valuenow", "%.1f" % clampf(n, lo, hi))
	if whisk:
		Hud.put("meter", "attr:aria-label", "격불 횟수")
		Hud.put("meter", "attr:aria-valuetext", "%d / 7" % int(n))
	else:
		var unit := " ℃" if heat else " 초"
		Hud.put("meter", "attr:aria-valuetext", "%s / %s%s" % [v.value, _num(target), unit])
		Hud.put("meter", "attr:aria-label", ("다완 물 온도" if v.tea == "matcha" else "개완 물 온도") if heat else "우림 시간")


## JS String(number) for the integers and short decimals the panel shows.
static func _num(x: float) -> String:
	return str(int(x)) if x == floorf(x) else str(x)


static func _pct(x: float) -> String:
	return _num(x) + "%"
