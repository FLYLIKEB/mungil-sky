extends SceneTree
## Builds a bake folder into one compressed scene for export (needs a real
## renderer for mesh data, so run it with a window, not --headless):
##   godot --path . --script res://tools/pack_bake.gd -- <bake dir> res://baked/<name>.scn


func _init() -> void:
	var argv := OS.get_cmdline_user_args()
	var b := BakedScene.new()
	b._build(argv[0])
	var err := b.pack(argv[1])
	print("PACK ", argv[1], " ", error_string(err))
	b.free()
	quit(0 if err == OK else 1)
