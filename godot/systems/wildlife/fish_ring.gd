# new (design/sea.md §2 S2): the sea school circles the swimmer once; no original function
class_name FishRing
extends RefCounted
## Swim evenly for STEADY seconds while the school keeps you company (speed
## 4..7 m/s, no sharp turns) and the seven fish circle 문길 once, the first
## time only (j.sea.ring). Runs after Fish.update and only moves the school's
## positions for LAP seconds, blending in and out; fish.js's company (16 s) and
## rest (24 s) clocks are read, never written.

const STEADY := 8.0   # seconds of even swimming
const SLOW := 4.0     # m/s, swimStep tops out at 7
const FAST := 7.0
const TURN := 0.6     # rad: drifting further from the slow-following heading restarts the count
const LAP := 4.5      # seconds for the one circle
const RADIUS := 1.5   # metres around the swimmer
const BLEND := 0.7    # seconds to blend into and out of the circle

var steady := 0.0
var time := -1.0      # < 0: not circling
var _heading := INF
var _start := 0.0


static func _company(fish: Fish) -> float:
	return float(fish.get("_company"))


## One frame after fish.update(). sea = j.sea. Returns true on the frame the circle begins.
func update(p: Player, dt: float, fish: Fish, sea: Dictionary) -> bool:
	if time >= 0.0:
		time += dt
		_place(p, fish)
		if time >= LAP:
			time = -1.0
		return false
	var speed := Vector2(p.vx, p.vz).length()
	var heading := atan2(p.vx, p.vz)
	# Heading drift from a slowly following reference, not per-frame jitter.
	var drift := absf(wrapf(heading - _heading, -PI, PI)) if _heading != INF else 0.0
	_heading = lerp_angle(_heading, heading, minf(1.0, dt * TURN)) if speed > 0.4 and _heading != INF else (heading if speed > 0.4 else INF)
	var even := p.swim and _company(fish) > 0.0 and speed >= SLOW and speed <= FAST + 0.2 and drift <= TURN
	steady = steady + dt if even else 0.0
	if sea.get("ring", false) == true or steady < STEADY:
		return false
	sea.ring = true
	steady = 0.0
	time = 0.0
	_start = atan2(p.vz, p.vx)
	return true


func _place(p: Player, fish: Fish) -> void:
	var w := smoothstep(0.0, BLEND, time) * (1.0 - smoothstep(LAP - BLEND, LAP, time))
	var n := fish.school.size()
	var spin := _start + TAU * time / LAP
	for k in n:
		var f: Fish.One = fish.school[k]
		var a := spin + k * TAU / n
		var tx := p.x + RADIUS * cos(a)
		var tz := p.z + RADIUS * sin(a)
		f.x = lerpf(f.x, tx, w)
		f.z = lerpf(f.z, tz, w)
		# Tangent, counter-clockwise; fish.js yaw is atan2(-vz, vx).
		var vx := -sin(a) * TAU * RADIUS / LAP
		var vz := cos(a) * TAU * RADIUS / LAP
		f.vx = lerpf(f.vx, vx + p.vx, w)
		f.vz = lerpf(f.vz, vz + p.vz, w)
		f.yaw = lerp_angle(f.yaw, atan2(-vz, vx), w)
