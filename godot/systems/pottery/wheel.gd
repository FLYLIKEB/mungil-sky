# New rule (tea-garden.md §6.2). Output format follows teaware.js wheel(): LatheGeometry profile of [r, y] points.
class_name PotteryWheel
extends RefCounted
## Four wheel measures (height, wall, flare, warp, each 0..1) → a 12-point lathe section, plus the
## rim twist warp adds around the bowl. No target shape: every input is a bowl.
## ponytail: one size for every form (chawan scale, teaware.js chawan is about r 0.29 × h 0.33);
## add per-form scale when G4 draws cups and teapots.

const POINTS := 12


## [r, y] pairs, outer wall from the foot up, over the rim, inner wall down. Same order as teaware.js.
static func profile(shape: Dictionary) -> PackedVector2Array:
	var height := clampf(float(shape.get("height", 0.5)), 0.0, 1.0)
	var wall := clampf(float(shape.get("wall", 0.5)), 0.0, 1.0)
	var flare := clampf(float(shape.get("flare", 0.5)), 0.0, 1.0)
	var h := 0.2 + 0.16 * height
	var foot := 0.1 + 0.03 * flare
	var rim := 0.17 + 0.13 * flare
	var t := 0.008 + 0.024 * wall
	var out := PackedVector2Array([Vector2(0.0, 0.0), Vector2(foot, 0.0)])
	for i: int in range(1, 6):
		var u := i / 5.0
		out.append(Vector2(_side(foot, rim, flare, u), h * u))
	out.append(Vector2(rim - t * 0.5, h + t * 0.5))
	for u: float in [0.66, 0.33, 0.0]:
		out.append(Vector2(_side(foot, rim, flare, u) - t, t + (h - t) * u))
	out.append(Vector2(0.0, t))
	return out


## Low flare bellies out early (round 사발), high flare opens straight like a 평다완.
static func _side(foot: float, rim: float, flare: float, u: float) -> float:
	var round := sin(u * PI * 0.5)
	return lerpf(foot, rim, lerpf(round, u, flare))


## Radius multiplier at `angle` (radians) and height fraction `v` (0 foot .. 1 rim).
## warp twists the lip into 2 or 3 waves; the seed (piece id) picks the count and phase.
static func warp_at(shape: Dictionary, seed_id: String, angle: float, v: float) -> float:
	var warp := clampf(float(shape.get("warp", 0.0)), 0.0, 1.0)
	var r := PotteryKiln.rng(seed_id + ":lip")
	var waves := 2.0 if r.call() < 0.5 else 3.0
	var phase: float = r.call() * TAU
	return 1.0 + 0.07 * warp * v * v * sin(waves * angle + phase)
