extends Node
## Probe: command-line hooks for captures and checks (user args after `--`).
##   --bake=res://baked/<name>  --shot=/abs/out.png  --frames=N  --size=WxH
## Captures write directly to the absolute path given.

var args: Dictionary = {}
var active := false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	active = not args.is_empty()
	if args.has("size"):
		var wh := str(args.size).split("x")
		get_window().size = Vector2i(int(wh[0]), int(wh[1]))


func value(key: String, fallback: String = "") -> String:
	return str(args.get(key, fallback))


## Save the current frame after `frames` rendered frames, then quit if asked.
func shoot(path: String, frames: int = 8, quit_after := true) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("SHOT ", path, " ", img.get_size())
	if quit_after:
		get_tree().quit()
