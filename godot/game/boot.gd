extends Node
## Boot: the original's modes (main.js `mode`): intro → prologue → play → talk/closet/end.
## For now straight into Soljae (title and prologue land next).

func _ready() -> void:
	# CSS-pixel layout like the web page (ThreeView renders 3D at min(dpr, 1.5)).
	get_window().content_scale_factor = DisplayServer.screen_get_scale()
	get_tree().change_scene_to_file.call_deferred("res://systems/ride/ride_demo.tscn" if Probe.value("ride") != "" else "res://game/soljae.tscn")  # ride-giant 시안
