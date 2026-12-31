# New rule (tea-garden.md §6.3, tea_data.json kiln/results). No kiln in the web game.
class_name PotteryKiln
extends RefCounted
## Kiln result from a piece: one state (whole/burst/crack/slump/stuck) and marks.
## The random draws come from the piece id only, so a reloaded save or the autoplay gets the same bowl.
## FNV-1a + mulberry32 on 32-bit ints, so a JS port can give the same numbers.


## Returns a Callable that yields floats in [0, 1), seeded by `id`.
static func rng(id: String) -> Callable:
	var h := 0x811c9dc5
	for b: int in id.to_utf8_buffer():
		h = ((h ^ b) * 0x01000193) & 0xffffffff
	var state := [h]
	return func() -> float:
		state[0] = (int(state[0]) + 0x6d2b79f5) & 0xffffffff
		var t: int = state[0]
		t = _imul(t ^ (t >> 15), t | 1)
		t ^= (t + _imul(t ^ (t >> 7), t | 61)) & 0xffffffff
		return float((t ^ (t >> 14)) & 0xffffffff) / 4294967296.0


static func _imul(a: int, b: int) -> int:
	return (a * b) & 0xffffffff


static func _find(list: Array, id: String) -> Dictionary:
	for d: Dictionary in list:
		if d.id == id:
			return d
	return {}


## glaze_dip: seconds held in the glaze → thin / even / thick.
static func dip_band(seconds: float) -> String:
	var d: Dictionary = GardenState.data().glaze_dip.minigame
	if seconds >= float(d.thick[0]):
		return "thick"
	return "even" if seconds >= float(d.even[0]) else "thin"


## {"result", "marks", "warp"} for `piece` (the j.ware.pieces entry of §9).
## Draw order is fixed: burst, slump, stuck, crack, then one draw per mark.
## Marks the piece already has (paw from drying) are kept.
static func fire(piece: Dictionary) -> Dictionary:
	var d := GardenState.data()
	var clay := _find(d.clays, str(piece.get("clay", "red")))
	var kiln: Dictionary = piece.get("kiln", {})
	var chamber := _find(d.kiln.chambers, str(kiln.get("chamber", "middle")))
	var stoke := float(kiln.get("stoke", 0.0))
	var shape: Dictionary = piece.get("shape", {})
	var wall := float(shape.get("wall", 0.5))
	var warp := float(shape.get("warp", 0.0))
	var dry := _find(d.drying.choices, str(piece.get("dry", "shade")))
	var glaze_id := str(piece.get("glaze", "none"))
	var bias: Dictionary = _find(d.glazes, glaze_id).get("kiln_bias", {})
	var thick := dip_band(float(piece.get("dip", 0.0))) == "thick" and glaze_id != "none"
	var r := rng(str(piece.get("id", "")))

	var chances := {
		"burst": float(clay.crack_risk) + clampf(float(piece.get("air", 0.0)), 0.0, 0.15),
		"slump": float(clay.slump_risk) * float(chamber.slump_mul) * (2.0 - wall) * (1.5 if stoke > 0.9 else 1.0),
		"stuck": (0.1 if thick else 0.0) * float(chamber.heat),
		"crack": float(clay.crack_risk) + float(dry.get("crack_risk_add", 0.0)),
	}
	var result := "whole"
	for k: String in chances:
		if r.call() < chances[k] and result == "whole":
			result = k
	if result == "slump":
		warp = minf(warp + 0.3, 1.0)

	var marks: Array = (piece.get("marks", []) as Array).filter(func(m: Variant) -> bool: return m == "paw")
	var mark_chances := {
		"natural_ash": float(chamber.ash) * 0.3,
		"kiln_change": 0.03 + stoke * 0.05,
		"crawl": 0.25 if thick and (glaze_id == "ash" or glaze_id == "clear") else 0.0,
		"drip": 0.3 if thick else 0.0,
		"pool": 0.2 if float(shape.get("flare", 0.5)) < 0.4 else 0.0,
		"fingerprint": 1.0 if warp > 0.5 else 0.0,
	}
	for k: String in mark_chances:
		var c: float = mark_chances[k] + float(bias.get(k, 0.0))
		if k == "pool" and mark_chances[k] == 0.0:
			c = 0.0  # glaze bias only adds to pool when the flare condition holds
		if r.call() < c and result != "burst":
			marks.append(k)
	return {"result": result, "marks": marks, "warp": warp}
