extends Node
## GameInput: the original's key layout (main.js window.onkeydown, e.code) as
## named actions, plus virtual inputs the touch HUD writes. B7 adds the rest.

const KEYS := {
	"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE], "interact": [KEY_E], "tour": [KEY_P], "time_of_day": [KEY_T],
	"greet": [KEY_G], "guide": [KEY_F], "route": [KEY_Q], "back": [KEY_R],
	"closet": [KEY_C], "book": [KEY_B], "observe": [KEY_X], "trail": [KEY_M],
	"heavy": [KEY_L], "cut": [KEY_J], "roll": [KEY_K], "hug": [KEY_H], "kiss": [KEY_V],
	"earth": [KEY_Y], "team": [KEY_N], "lab": [KEY_O], "inventory": [KEY_I], "split": [KEY_Z],
	"pet_partner": [KEY_U], "belly": [KEY_COMMA], "play_fox": [KEY_PERIOD],
	"choice_1": [KEY_1], "choice_2": [KEY_2], "choice_3": [KEY_3], "choice_4": [KEY_4],
	"choice_5": [KEY_5], "choice_6": [KEY_6], "choice_7": [KEY_7], "tea_auto": [KEY_A], "confirm": [KEY_ENTER, KEY_KP_ENTER], "cancel": [KEY_ESCAPE],
	"mute": [KEY_M],  # night-ui 20: 소리 켬/끔 (M is also "trail", which nothing answers yet)
}

## night-ui 18: HUD button id -> the action that is its key. The one table: WebLayer draws each
## button's keycap from it (caps()), soljae / TeaHud / CombatTurn / the prologue answer the same
## actions. A button that is not here shows no key. Buttons never on screen together may share a key.
const BUTTONS := {
	"use": "interact", "jump": "jump", "cut": "cut", "roll": "roll", "heavy": "heavy",
	"bond": "choice_1", "bondPlay": "choice_2", "bondExit": "cancel", "belly": "belly", "playFox": "play_fox",
	"hour": "time_of_day", "tour": "tour", "stopTrip": "tour", "gtLeave": "cancel", "dcClose": "cancel",
	"nextLine": "jump", "lesson": "choice_2", "bye": "cancel",
	"green": "choice_1", "white": "choice_2", "yellow": "choice_3", "oolong": "choice_4", "red": "choice_5", "dark": "choice_6", "matcha": "choice_7",
	"autoTea": "tea_auto", "serve": "interact", "leave": "cancel", "openHall": "interact", "quietHall": "choice_2",
	"tbCut": "choice_1", "tbBreath": "choice_2", "tbFire": "choice_3", "tbWind": "choice_4",
	"tbDodge": "choice_1", "tbBlock": "choice_2", "tbCounter": "choice_3",
	"resume": "confirm", "continue": "confirm",
	"pet": "greet", "sound": "mute", "muteTalk": "mute", "introTour": "tour",  # night-ui 20: G pets as the button does (petting.greet)
	"ruinsAuto": "tour", "ruinsSkip": "cancel", "ruinsUse": "jump", "ruinsLeft": "move_left", "ruinsRight": "move_right",
}
const SHORT := {KEY_SPACE: "␣", KEY_ESCAPE: "Esc", KEY_ENTER: "↵", KEY_COMMA: ",", KEY_PERIOD: "."}


## button id -> its keycap text, the first key of its action (KEYS).
func caps() -> Dictionary:
	var out := {}
	for id: String in BUTTONS:
		var k := int(KEYS[BUTTONS[id]][0])
		out[id] = SHORT.get(k, OS.get_keycode_string(k as Key))
	return out


var touch_move := Vector2.ZERO   # left stick from the touch HUD, -1..1
var touch_look := Vector2.ZERO   # pixels dragged this frame on the right side
var touch_mode := false          # last input was touch (hides key hints, game-ui-hud)
signal first_input


func _ready() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k: int in KEYS[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(action, e)


var _seen := false
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		touch_mode = true
	elif e is InputEventKey or e is InputEventMouseButton:
		touch_mode = false
	if not _seen and (e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch):
		_seen = true
		first_input.emit()


## Keyboard + touch stick, x right, y forward (original stickX/stickZ).
func move_vector() -> Vector2:
	var v := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))
	if touch_move != Vector2.ZERO:
		v = touch_move
	return v.limit_length(1.0)
