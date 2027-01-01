extends Node
## Look: every scenery colour and lighting number in one place, per baseline.
## When the owner approves a new web build, update BASELINE and these values
## from the new source (each value names its source line).

const BASELINE := "4586c6b7"

# main.js:70-80 (camera, lights, fog, shadow at load; world.js changes them by hour)
const CAMERA_FOV := 48.0
const CAMERA_NEAR := 0.035
const CAMERA_FAR := 950.0
const PIXEL_RATIO_CAP := 1.5
const FOG_COLOR := Color("c8e8ef")
const FOG_NEAR := 35.0
const FOG_FAR := 220.0
const HEMI_SKY := Color("fffbef")
const HEMI_GROUND := Color("a8bfd1")
const HEMI_INTENSITY := 1.8
const SUN_COLOR := Color("fff1cf")
const SUN_INTENSITY := 2.0
const SHADOW_BOX := 12.0
const SHADOW_MAP := 1024
const SHADOW_BIAS := -0.0003
const SHADOW_NORMAL_BIAS := 0.018
# main.js:108 hours the T key cycles through (아침, 낮, 노을, 저녁)
const HOURS: Array[float] = [6.7, 12.0, 18.28, 20.1]
# ponytail: per-hour sky/fog/light tables live in world.js and sky-light.js; B1 moves them here.

# G2 tea making (tea-garden.md §5): the leaf colour through the steps, steam and the pan fire.
# Order = TeaMaking.look().tone 0..4: fresh → wilted → pan-fixed → rolled → dry.
const TEA_LEAF_TONES: Array[Color] = [Color("86b53f"), Color("8f9f4a"), Color("5b8a38"), Color("3f6630"), Color("48532e")]
const TEA_STEAM := Color(0.97, 0.98, 0.95, 0.5)      # grassy white steam
const TEA_STEAM_SWEET := Color(0.98, 0.86, 0.55, 0.6)  # sweet-scent steam turns faint gold
const TEA_PAN_FIRE := Color("ff8c3a")
const TEA_FLUSH_GLOW := Color("d9ef8a")               # the bush's new shoots shimmer while pickable
# G2 pottery (tea_data.json glazes[].look): fired glaze colours over the clay, smoke, the kiln-opening glint.
const POT_GLAZE := {"ash": Color("9c9a6a"), "green": Color("2f6b3f"), "iron": Color("3b2a22"), "clear": Color("eeeadf")}
const POT_GLAZE_RAW := Color("d8d2c4")      # raw glaze slip before firing: chalky
const POT_KILN_CHANGE := Color("6f7f8e")    # 요변: an unexpected blue-grey flush
const POT_SMOKE := Color(0.62, 0.6, 0.58, 0.42)
const POT_FLASH := Color("ffd9a0")          # light passing over the bowl as it comes out of the kiln
const BREW_WATER := Color(0.82, 0.9, 0.95)  # hot water from the kettle (the tea colour is Tea.CUPS)

# Look profile: "원본 그대로" (ORIGINAL, the default, always the values above) or
# "새 모습" (NEW). Every new-look knob is read through style(); render/look/** owns
# new_style and listens to profile_changed. ORIGINAL_STYLE means "feature off".
enum Profile { ORIGINAL, NEW }
signal profile_changed
var profile := Profile.ORIGINAL
const ORIGINAL_STYLE := {
	"outline_width": 0.0,           # px; 0 = no outline
	"outline_color": Color(0, 0, 0, 0),
	"outline_targets": [],          # group names that get an outline
	"grass_density": 1.0,           # multiplier on the baked grass count
	"shade_steps": 0,               # 0 = original smooth lambert
	"grade": Color(1, 1, 1),        # multiplied after the original finish pass
}
var new_style := ORIGINAL_STYLE.duplicate()


func style(key: String) -> Variant:
	return (new_style if profile == Profile.NEW else ORIGINAL_STYLE)[key]


func set_profile(p: Profile) -> void:
	if p != profile:
		profile = p
		profile_changed.emit()
