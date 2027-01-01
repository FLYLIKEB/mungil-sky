# lily.js createLily(): flower.onclick / page() (the lotus dial), goalMark peekGoal(), stopTrip
class_name Lily
extends RefCounted
## The lotus button (#lilyMenu) opens the petal dial (#petals) as in lily.js.
## Each petal presses the same button id the original clicks ($(id).click()),
## through Hud.press, so soljae.gd's own handlers run. A petal whose action is
## not ported yet (not in WORKS) is drawn dimmed and disabled rather than doing
## nothing when pressed. While the tour runs the original ignores the lotus;
## here it is also drawn dimmed (.off) so the state shows without words.

# lily.js strokes (the original's own 32-unit ink marks)
const STROKES := {
	"lily": "M16 26C9 26 4 21 2 13Q11 13 16 23Q21 13 30 13C28 21 23 26 16 26ZM16 22Q7 13 16 3Q25 13 16 22ZM6 13L5 7Q10 8 12 12M26 13L27 7Q22 8 20 12M11 29Q16 27 21 29",
	"jump": "M5 23Q10 14 16 9Q22 14 27 23M10 24L16 18L22 24M16 17V5M12 8L16 4L20 8",
	"eye": "M2 16Q16 0 30 16Q16 32 2 16ZM21 16A5 5 0 1 1 11 16A5 5 0 1 1 21 16M16 3V6M5 6L8 9M27 6L24 9",
	"hand": "M10 27L4 17Q3 13 7 15L11 19V8Q13 4 15 8V15V5Q17 2 19 5V15V7Q21 4 23 7V16V11Q26 8 27 12L26 22L22 28Z",
	"cup": "M4 15H28Q26 25 19 25H13Q6 25 4 15ZM11 28H21M11 11C7 7 15 7 12 3M19 11C15 7 23 7 20 3",
	"blade": "M5 27L12 20M7 16L16 25M10 18L23 5L29 3L27 10L14 22M6 24L9 27",
	"roll": "M3 16H11M5 21H9M13 26A10 10 0 1 0 11 10L18 10M11 10L12 4M22 15Q20 10 16 15T20 21",
	"foot": "M10 20C2 17 5 6 10 6Q16 6 13 16L13 20ZM9 23L13 23Q13 29 10 28ZM20 15C15 4 23 1 26 7Q29 12 24 16ZM19 19L23 20Q21 25 18 23Z",
	"path": "M16 2L27 28L16 22L5 28ZM16 22V11",
	"wind": "M3 12H20C28 12 28 3 21 4Q18 4 18 7M3 17H26M7 22H18C25 22 24 30 18 28",
	"book": "M3 6Q10 4 16 9Q22 4 29 6V25Q22 23 16 27Q10 23 3 25ZM16 9V27M7 11L12 12M7 15L12 16",
	"sun": "M23 16A7 7 0 1 1 9 16A7 7 0 1 1 23 16M16 2V5M16 27V30M2 16H5M27 16H30M6 6L8 8M24 24L26 26M6 26L8 24M24 8L26 6",
	"tune": "M4 9H11M17 9H28M4 22H17M23 22H28M17 9A3 3 0 1 1 11 9A3 3 0 1 1 17 9M23 22A3 3 0 1 1 17 22A3 3 0 1 1 23 22",
	"home": "M3 15L16 5L29 15M7 14V26H25V14M13 26V18H19V26",
	"back": "M12 6L4 14L12 22M5 14H21Q29 14 27 21Q26 26 18 26",
	"close": "M8 8L24 24M8 24L24 8",
	"music": "M12 22V8L26 5V19M12 22C12 28 3 29 4 24Q5 20 12 22M26 19C26 25 17 26 18 21Q19 17 26 19",
	"sound": "M4 12H10L17 6V26L10 20H4ZM21 11Q26 16 21 21M25 7Q33 16 25 25",
	"robe": "M11 5L16 12L21 5L30 10L27 17L23 15V27H9V15L5 17L2 10ZM16 12L12 19M9 19H23",
	"paw": "M9 18Q16 10 23 18C31 29 21 27 16 25C11 27 1 29 9 18ZM5 9Q1 11 6 15Q10 15 5 9ZM12 4Q8 6 13 11Q17 9 12 4ZM20 4Q24 6 19 11Q15 9 20 4ZM27 9Q31 11 26 15Q22 15 27 9Z",
	"pair": "M3 26Q4 17 11 17Q18 17 19 26M16 10A5 5 0 1 1 6 10A5 5 0 1 1 16 10M21 6Q29 9 21 15M21 18Q28 18 29 26",
}
const PAGES := {
	"root": [["tour", "자동 여행", "foot"], ["travel", "비행", "wind"], ["draw", "발도", "blade"], ["nearby", "주변", "hand"], ["life", "여정", "book"], ["options", "설정", "tune"]],
	"travel": [["guide", "안내 비행", "wind"], ["route", "이슬터 ↻", "path"], ["trail", "바람길 도전", "foot"], ["back", "섬 복귀", "back"]],
	"life": [["journal", "기록", "book"], ["animals", "동물 도감", "paw"], ["partyOpen", "동행", "pair"], ["change", "옷장", "robe"], ["labOpen", "연무장", "blade"]],
	"options": [["hour", "낮", "sun"], ["sound", "소리 켬", "sound"], ["music", "음악 켬", "music"], ["home", "처음으로", "home"], ["help", "조작법", "book"]],
}
const TITLES := {"root": "", "nearby": "주변", "travel": "비행", "options": "설정", "life": "여정"}
static var note := ""  # issue 3: the root page's line (VistaTea.stamps: the 찻자리 he has sat at, pictures only)
# lily.js keys: the key hint under a petal (desktop)
const KEYS := {"use": "E", "pet": "G", "jump": "␣", "guide": "F", "cut": "J", "roll": "K", "heavy": "L", "bond": "1", "tour": "P", "route": "Q", "trail": "M", "back": "R", "journal": "B", "animals": "Z", "hour": "T", "change": "C"}
# Button ids game/soljae.gd answers today (its _on_pressed). Add an id here when its action is ported.
const WORKS := ["tour", "hour", "sound", "music", "use", "jump", "bond", "bondPlay", "bondExit", "cut", "heavy", "roll", "help"]
const NEARBY := {"bond": ["손 내밀기", "paw"], "bondPlay": ["날갯짓", "foot"], "use": ["살피기", "eye"], "cut": ["베기", "blade"], "roll": ["회피", "roll"], "heavy": ["강공", "blade"], "jump": ["점프", "jump"]}

var open := false
var running := false
var _page := "root"
var _help := false
var _goal_left := 0.0


## soljae.gd: every play frame (the tour state gates the lotus, like lily.update()).
func update(dt: float, tour_running: bool) -> void:
	if tour_running != running:
		running = tour_running
		Hud.put("lilyMenu", "class:off", running)
		Hud.put("lilyMenu", "attr:aria-disabled", "true" if running else null)
		Hud.put("hud", "class:travelling", running)  # lily.js hud.classList.toggle('travelling', running): no stick or action buttons on a tour
		if running and open:
			close()
	if _goal_left > 0.0:
		_goal_left -= dt
		if _goal_left <= 0.0:
			Hud.put("hud", "class:peekGoal", false)
			Hud.put("goalMark", "attr:aria-expanded", "false")


## Returns true when the id was the dial's own (soljae.gd then does nothing more).
func press(id: String) -> bool:
	match id:
		"lilyMenu":
			if not running:
				_open()
			return true
		"goalMark":  # lily.js peekGoal(4000)
			_goal_left = 4.0
			Hud.put("hud", "class:peekGoal", true)
			Hud.put("goalMark", "attr:aria-expanded", "true")
			return true
		"heart":
			if _page == "root":
				close()
			else:
				_show("root")
			return true
		"petalsBack":
			close()
			return true
	if not id.begins_with("pick-"):
		return false
	var pick := id.trim_prefix("pick-")
	if PAGES.has(pick) or pick == "nearby":
		_show(pick)
	elif pick == "help":
		_help = not _help
		Hud.put("petals", "class:help", _help)
	elif pick in WORKS:
		close()
		Hud.press(pick)  # lily.js: $(id).click()
	return true


func close() -> void:
	open = false
	Hud.put("petals", "modal", false)
	Hud.put("lilyMenu", "attr:aria-expanded", "false")


func _open() -> void:
	open = true
	# Escape closes the <dialog> natively; reset the cached value so it opens again.
	Hud.put("petals", "modal", false)
	Hud.put("petals", "modal", true)
	Hud.put("lilyMenu", "attr:aria-expanded", "true")
	_show("root")


static func glyph(name: String) -> String:
	return '<svg aria-hidden="true" viewBox="0 0 32 32" stroke-width="1.7"><path d="%s"/></svg>' % STROKES[name]


## lily.js page(kind): the petals of one page around the centre button.
func _show(kind: String) -> void:
	_page = kind
	var items: Array = []
	if kind == "nearby":
		for k: String in NEARBY:
			if Hud.state.get(k + "|hidden", false) != true:
				items.append([k, NEARBY[k][0], NEARBY[k][1]])
	else:
		for it: Array in PAGES[kind]:
			var label: Variant = Hud.state.get(str(it[0]) + "|text")
			items.append([it[0], (str(label).replace("배경음악", "음악") if label is String and it[0] in ["hour", "sound", "music"] else it[1]), it[2]])
	var html := '<button id="petalsBack" aria-label="닫기"></button><div id="lilyNotes"><div id="lilyInfo">%s</div><div id="lilyHelp">왼쪽 이동 · 빈 곳을 끌어 시점 변경<br>WASD 이동　Space 점프　E 행동<br>J 베기　K 회피　L 강공　P 자동 여행</div></div><div id="dial">' % (note if kind == "root" else TITLES.get(kind, ""))
	html += '<button id="heart" aria-label="%s">%s</button>' % ["닫기" if kind == "root" else "이전", glyph("close" if kind == "root" else "back")]
	for i in items.size():
		var it: Array = items[i]
		var pid: String = it[0]
		var works: bool = PAGES.has(pid) or pid == "nearby" or pid in WORKS
		var muted: bool = pid in ["sound", "music"] and str(it[1]).ends_with("끔")  # night-ui: 소리·음악 끔 shows as a struck-through mark (touch never sees the name)
		var mark := glyph(it[2]).replace('"/></svg>', ' M5 27L27 5"/></svg>') if muted else glyph(it[2])
		html += '<button id="pick-%s" data-pick="%s" style="--angle:%sdeg"%s%s%s>%s<span>%s</span></button>' % [pid, pid, i * 360.0 / items.size(), (' data-key="%s"' % KEYS[pid]) if KEYS.has(pid) else "", "" if works else ' class="off" disabled aria-disabled="true"', ' aria-pressed="false"' if muted else (' aria-pressed="true"' if pid in ["sound", "music"] else ""), mark, str(it[1]).xml_escape()]
	html += "</div>"
	Hud.put("petals", "html", html)
