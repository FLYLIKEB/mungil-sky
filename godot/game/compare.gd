extends Node
## Renders a bake from the original's own camera for side-by-side comparison.
##   godot --path . res://game/compare.tscn -- --bake=<dir> --shot=/abs/out.png [--size=WxH] [--hud=0]

var view := ThreeView.new()
var cam := Camera3D.new()


func _ready() -> void:
	add_child(view)
	var baked := BakedScene.open(Probe.value("bake", "res://baked/soljae.scn"))
	view.viewport.add_child(baked)
	view.viewport.add_child(cam)
	baked.apply_view(cam)
	cam.current = true
	LookLayer.apply(view, baked, cam)  # render/look: does nothing on the "original" profile
	var f: Variant = baked.manifest.get("finish")
	if f is Dictionary:
		for k: String in ["motion", "tint", "focal", "hero", "strength"]:
			view.set_finish(StringName(k), baked.value(f[k]))
	# --hour=6.7|12|18.28|20.1 relights the bake (systems/sky); without it the bake's own hour.
	Daylight.bind(baked)
	Daylight.set_hour(float(Probe.value("hour", str(baked.manifest.get("hour", 12.0)))))
	var pp: Dictionary = baked.manifest.get("player", {})
	var hero := Vector3(float(pp.get("x", 0.0)), float(pp.get("y", 0.0)), float(pp.get("z", 0.0)))
	Daylight.apply(view, cam.global_position, hero, 0)
	if Probe.value("hud", "1") == "1":
		var layer := CanvasLayer.new()
		layer.layer = 1
		layer.add_child(HudShade.new())
		add_child(layer)
	if Probe.args.has("shot"):
		Probe.shoot(Probe.value("shot"), int(Probe.value("frames", "10")))
