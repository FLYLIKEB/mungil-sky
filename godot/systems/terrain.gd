class_name Terrain
extends RefCounted
## terrain.js radius/gap/height and flight.js islands, line for line.
## Angles face +X, turning towards +Z (three's x/z plane).

const NAMES := ["솔재", "이슬터", "솔바람뜰", "빈 다실", "약초섬", "돌샘"]
# x, y, z, r
const ISLANDS := [[0, 30, 0, 10], [-5, 21, -42, 10], [7, 27, -89, 11], [0, 32, -139, 13], [33, 29, 0, 9], [-28, 26, -89, 9]]
# x,z, ridge & spur bearings, lengths, widths, north/south limits, ascent
const PLANS := [
	[0, 0, 150, 217, 46, 34, 56, 48, 18, 49, 8],
	[-5, -42, 184, 141, 48, 30, 50, 45, 20, 18, 7],
	[7, -89, -36, 37, 55, 45, 36, 36, 25, 23, 4.5],
	[0, -139, -127, -50, 50, 41, 75, 50, 55, 20, 10],
	[33, 0, 49, -40, 47, 34, 45, 35, 18, 48, 9],
	[-28, -89, 167, 230, 58, 36, 67, 54, 23, 22, 12],
]
const RAD := PI / 180.0

static var _layouts: Array = []


static func island(i: int) -> Vector4:
	var a: Array = ISLANDS[i]
	return Vector4(a[0], a[1], a[2], a[3])


static func smooth(x: float) -> float:
	var t := minf(1.0, maxf(0.0, x))
	return t * t * (3.0 - 2.0 * t)


static func _lobe(angle: float, bearing: float, width: float) -> float:
	var offset := angle - bearing * RAD
	var d := absf(atan2(sin(offset), cos(offset))) / (width * RAD)
	return 1.0 - smooth((d - 0.1) / 0.9)


static func radius(i: int, angle: float) -> float:
	return maxf(radius0(0, angle), Anhaesan.reach(angle)) if i == 0 else radius0(i, angle)  # gd-cast: 솔재 with the 안개산 spur


static func radius0(i: int, angle: float) -> float:
	var p: Array = PLANS[i]
	var r := float(ISLANDS[i][3])
	var main := (float(p[4]) - r) * _lobe(angle, p[2], p[6])
	var spur := (float(p[5]) - r) * _lobe(angle, p[3], p[7])
	var fold := 1.0 + 0.05 * sin(11.0 * angle + p[2]) + 0.045 * cos(7.0 * angle + p[3]) + 0.025 * sin(18.0 * angle)
	var s := sin(angle)
	var limit := -float(p[8]) / s if s < 0.0 else float(p[9]) / (s if s != 0.0 else 0.001)
	return minf(limit + sin(9.0 * angle) * 0.68, r + Vector2(main, spur).length() * fold)


static func gap(i: int, x: float, z: float) -> float:
	var a := island(i)
	return minf(Vector2(x - a.x, z - a.z).length() - radius(i, atan2(z - a.z, x - a.x)), BrokenBridge.deck_gap(i, x, z))  # 끊긴 백합교: the deck strips


static func height(i: int, x: float, z: float) -> float:
	var h := height0(i, x, z)
	if BrokenBridge.deck_gap(i, x, z) > 0.0:
		return h
	var a := island(i)
	return BrokenBridge.height(i, x, z, h, Vector2(x - a.x, z - a.z).length() <= radius(i, atan2(z - a.z, x - a.x)))  # 끊긴 백합교


static func _point(i: int, angle: float, r: float) -> Vector2:
	var a := island(i)
	return Vector2(a.x + r * cos(angle), a.z + r * sin(angle))


static func _layout(i: int) -> Dictionary:
	if _layouts.is_empty():
		for k in ISLANDS.size():
			var p: Array = PLANS[k]
			var m := float(p[2]) * RAD
			var s := float(p[3]) * RAD
			_layouts.append({"summit": _point(k, m, radius0(k, m) - 5.0), "shelf": _point(k, s, radius0(k, s) - 4.5), "ascent": float(p[10]), "m": m, "s": s})
	return _layouts[i]


static func height0(i: int, x: float, z: float) -> float:
	var a := island(i)
	var d := Vector2(x - a.x, z - a.z).length() - a.w
	if d <= 0.0:
		return a.y
	var l: Dictionary = _layout(i)
	var summit: Vector2 = l.summit
	var shelf: Vector2 = l.shelf
	var ascent: float = l.ascent
	var m: float = l.m
	var s: float = l.s
	var h := Vector2(x - summit.x, z - summit.y).length()
	var ll := Vector2(x - shelf.x, z - shelf.y).length()
	var length := Vector2(summit.x - a.x, summit.y - a.z).length() - a.w
	var u := ((x - a.x) * cos(m) + (z - a.z) * sin(m) - a.w) / length
	var side := (z - a.z) * cos(m) - (x - a.x) * sin(m)
	var sg := signf(sin(s - m))
	var ridge := (1.0 - 0.6 * smooth((side * sg - 7.0) / 25.0)) * ascent * (0.45 * smooth(u * 2.2) + 0.55 * smooth((u - 0.42) * 1.96))
	var hollow := -1.65 * smooth(d / 8.0) * smooth((side * sg - 4.0) / 10.0)
	var ripple := 0.34 * sin(0.33 * x + 0.14 * z) + 0.22 * cos(0.46 * z - 0.1 * x)
	var level := (ridge + hollow + ripple) * smooth(d / 4.0)
	level += (ascent - level) * (1.0 - smooth((h - 3.2) / 5.0))
	level += (-1.5 - level) * (1.0 - smooth((ll - 3.1) / 8.0))
	return Anhaesan.lift(x, z, a.y + level) if i == 0 else a.y + level  # gd-cast: the 안개산 spur
