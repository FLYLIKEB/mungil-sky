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
	# render/look/** knobs (LookLayer only reads these on the NEW profile).
	"outline": {},
	"cel": {},
	"post": {},
	"grass": {},
	"quality": "",
	"qualities": {},
}
# "새 모습" values (render/look/LookLayer). Lines on every object in the colour
# of contour.js's brush, cel light, blue air, a dense meadow. Lead keys first.
const NEW_STYLE := {
	"outline_width": 1.25,          # px half-width at 800 px tall (scaled with the view)
	"outline_color": Color(0.22, 0.135, 0.10, 0.88),  # contour.js sepia multiplier (linear); a = strength .88
	"outline_targets": ["MeshLambertMaterial", "MeshStandardMaterial", "MeshPhongMaterial", "MeshPhysicalMaterial", "MeshToonMaterial"],
	"grass_density": 5.0,           # tries per original tuft (1 + extra rounds) before the occupancy test
	"shade_steps": 2,               # cel steps on N·L (see "cel")
	"grade": Color(1, 1, 1),
	"outline_level": "all",         # all | characters | none (owner picks; see outline_levels)
	"outline_levels": {             # ink strength × (x: objects, y: characters and animals)
		"all": Vector2(1.0, 1.0),
		"characters": Vector2(0.0, 0.55),
		"none": Vector2(0.0, 0.0),
	},
	"outline": {
		"fade": Vector2(7.0, 46.0),     # metres: full ink → none (no clumping far away)
		"edge": Vector2(0.55, 1.35),    # convex 1/z bend ÷ slope: no line → full line (facets of curves stay below)
		"ridge": 0.6,                   # creases inside a shape, against silhouettes (1)
		"jump": 0.04,                   # pixel on the far side of an edge stays clean
		"brush": 1.85,                  # Compatibility (web, phone): contour.js in-material line width per view-normal bend
		"skip_uniforms": ["meadowSteps"],  # meadow.js grass blades never get a line
		# Characters and animals: programs carrying contour.js's brush, the hero rig, and these names.
		"characters": ["붉은여우", "산토끼", "산새", "고양이", "강아지", "山兎", "문길", "후루타 오리베", "요괴 다인", "떠돌이 차 상인", "황무지 다이묘"],
	},
	"cel": {
		"edges": Vector2(0.05, 0.50),   # N·L of the first and second step
		"soft": 0.13,                   # half-width of each step (keeps some gradient)
		"mid": 0.52,                    # light on the middle band
		"top": 0.86,                    # light on the sunny band (keeps energy near Lambert)
		"shadow_band": Vector2(0.0, 1.0),  # remap of the soft shadow edge; (0, 1) keeps three's PCF softness
		"hero_mix": 0.3,                # 문길 (character.js rig) takes this much of the new light: keeps the original face
		"shade": Color(0.70, 0.84, 1.18),  # indirect multiplier where the sun does not reach (linear)
		"shade_amount": 0.85,
		"ambient": 1.04,                # clearer sky fill
		"rim": Color(1.0, 0.94, 0.80),
		"rim_amount": 0.20,
		"paint": Vector3(0.07, 0.03, 1.2),  # painted mottling: brightness, warm/cool shift, world scale
	},
	"post": {
		"air": Color("a6bccb"),         # blue-grey air by day (owner-target-1.png): far land fades towards it
		"air_tint": 0.7,                # by day: share of that blue vs. the hour's fog colour (dusk/night: fog colour)
		"air_amount": 0.40,
		"air_range": Vector2(32.0, 210.0),
		"saturation": 0.88,             # calm overall
		"contrast": 0.93,               # softer, painted
		"bloom_threshold": 0.86,
		"bloom_strength": 0.22,
		"bloom_radius_px": 9.0,         # at 800 px tall
		"lift": Color(-0.008, 0.006, 0.036),  # added to dark tones (display): blue-grey shade
		"gain": Color(0.045, 0.034, 0.002),   # added to bright tones: cream sunlight
	},
	"grass": {
		"jitter": 0.55,                 # metres from the source tuft
		"cell": 1.0,                    # occupancy grid: all 9 cells around a new root hold original tufts
		"fade": Vector2(7.0, 24.0),     # extra tufts thin out between these distances
		"blades": 12,                   # blades per extra tuft (meadow.js 8, compact 4)
		"blade_width": 0.6,             # × meadow.js blade width
		"size": 1.0,                    # × source tuft height
		"dry": 0.35,                    # straw tone mixed into some tufts
		"root": Color(0.20, 0.28, 0.33),   # meadow.js blade tone at the root (was .32,.56,.73): blue-grey shade
		"tip": Color(1.46, 1.32, 0.74),    # at the tip, reached only near the top (h²): olive with cream light (was 1.48,1.39,.99)
		"saturation": 0.88,                # blade tone saturation: olive, not neon
		"flowers": 0.012,                  # share of extra tufts that carry a wildflower clump
		"flower_tones": [Color(0.97, 0.95, 0.88), Color(1.0, 0.99, 0.95), Color(0.98, 0.96, 0.90), Color(0.64, 0.58, 0.82)],  # mostly white and cream, one soft purple
		"flower_heart": Color(1.0, 0.80, 0.34),   # vertex tone of the flower centre (times the petal tone)
		"flower_stem": Color(0.30, 0.42, 0.20),    # thin stem under each head
		"flower_size": 0.8,                        # head scale against meadow.js 들꽃
		"edge_jitter": 0.28,               # metres: border tufts stay this close to their source
		"edge_size": 0.55,                 # border tufts are short
		"chunk": 12.0,                     # extra tufts are drawn in squares this wide (m), each culled on its own
		"terrain_light": true,             # light blades with the ground normal, not each blade's facet (no glitter)
		"wave": Vector4(0.55, 0.07, 0.32, 0.20),  # rolling gust: amplitude, waves/m, waves/s, sheen
	},
	"quality": "high",
	"qualities": {                      # extra grass rounds (≤ grass_density - 1), bloom taps, crease lines
		"high": {"grass_extra": 4, "bloom_taps": 12, "creases": true},
		"medium": {"grass_extra": 3, "bloom_taps": 6, "creases": true},
		"low": {"grass_extra": 2, "bloom_taps": 0, "creases": false},
	},
}
var new_style := NEW_STYLE.duplicate(true)


func style(key: String) -> Variant:
	return (new_style if profile == Profile.NEW else ORIGINAL_STYLE)[key]


func set_profile(p: Profile) -> void:
	if p != profile:
		profile = p
		profile_changed.emit()
