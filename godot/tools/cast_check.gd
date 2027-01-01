extends SceneTree
## gd-cast: headless check of cast.json talk order against lines.json (--story=<lines.json>).
##   godot --headless --path . --script res://tools/cast_check.gd -- --story=<lines.json>
func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Cast.DATA))
	var c := Cast.new()
	var bad := 0
	for p: Dictionary in data.people:
		c.people.append({"id": str(p.id), "name": str(p.name), "talk": p.get("talk", []), "lines": str(p.get("lines", p.id)), "at": Vector3.ZERO})
	for q: Dictionary in c.people:
		var meetings: Array = q.talk
		for m in maxi(1, meetings.size()):
			var lines := c.talk(q.id)
			var s := ""
			for e: Array in lines:
				if e.size() == 3:
					s += " [선택 " + " / ".join(e[1]) + "]"
					lines.append_array(c.choose(0))
				else:
					s += " | " + str(e[0]) + ": " + str(e[1]).left(18)
					if str(e[1]) == "…":
						bad += 1
			print(q.id, " #", m + 1, s)
	print("CAST CHECK ", "ok" if bad == 0 else "%d empty" % bad)
	quit(0 if bad == 0 else 1)
