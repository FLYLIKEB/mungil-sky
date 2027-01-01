extends SceneTree
## issue 7 check: 다실 꾸미기 (systems/decor/tearoom_decor.gd) — rules, then the real game scene.
##   godot --headless --path . --fixed-fps 60 --script res://tools/decor_check.gd -- --mode=play
## Where things come from, the tap order of each place, the tour's choice, the touch path (#use, the
## picture buttons), the tour's auto taps, what stands in the hall, the flower from _gather, the save round trip.

var g: Node
var n := 0
var fails := 0
var at := 0
var step := 0
var _rules := {}


func ok(c: bool, what: String) -> void:
	print("ok   " if c else "FAIL ", what)
	if not c:
		fails += 1


static func piece(id: String, form: String, glaze: String) -> Dictionary:
	var a := func(part: String) -> Dictionary:
		var v: Array = PotteryMaking.AUTO_SHAPE[part]
		return {"height": v[0], "wall": v[1], "flare": v[2], "warp": v[3]}
	var p := {"id": id, "form": form, "clay": "red", "glaze": glaze, "dip": 1.2, "state": "on_shelf", "marks": [], "shape": a.call("chawan" if form == "chawan" else "body")}
	if form == "gaiwan":
		p.parts = {"body": a.call("body"), "lid": a.call("lid"), "saucer": a.call("saucer")}
	return p


func _initialize() -> void:
	var j := {"build": 3, "phase": ""}
	ok(not TearoomDecor.can_open(j), "nothing brought home yet: no 꾸미기")
	ok(TearoomDecor.pick_flower(j, 4) and not TearoomDecor.pick_flower(j, 4) and (j.decor.flowers as Array) == ["4"], "a flower per island, once")
	j.memories = {"1": true, "5": true}
	ok(TearoomDecor.scrolls(j) == ["1", "5"], "a scroll for each memory heard")
	j.ware = {"pieces": [piece("a", "chawan", "ash"), piece("b", "gaiwan", "green"), piece("c", "cup", "none"), piece("d", "chawan", "none")]}
	j.ware.pieces[2].state = "shards"
	ok(TearoomDecor.bowls(j).map(func(p: Dictionary) -> String: return p.id) == ["d", "b", "a"], "my bowls: fired and whole, newest first")
	ok(TearoomDecor.choices(j, "wall") == ["", "1", "5"] and TearoomDecor.choices(j, "vase") == ["", "4"], "wall and vase: empty, then each thing")
	ok(TearoomDecor.choices(j, "shelf") == [[], ["d", "b", "a"]], "shelf: empty, then three at a time")
	TearoomDecor.tap(j, "wall")
	TearoomDecor.tap(j, "wall")
	ok(str(TearoomDecor.current(j, "wall")) == "5", "two taps: the second scroll")
	TearoomDecor.tap(j, "wall")
	ok(str(TearoomDecor.current(j, "wall")) == "", "and round to the bare wall")
	j.ware.pieces.append(piece("e", "chawan", "ash"))
	ok(TearoomDecor.choices(j, "shelf") == [[], ["e", "d", "b"], ["d", "b", "a"]], "four bowls: the shelf steps along them")
	j.decor.shelf = ["d", "b", "a"]
	j.ware.pieces[1].given = "mujin"
	ok(TearoomDecor.current(j, "shelf") == ["d", "a"], "a bowl given away leaves the shelf")
	ok(TearoomDecor.goal(j, "wall") == "5" and TearoomDecor.goal(j, "vase") == "4" and TearoomDecor.goal(j, "shelf") == ["e", "d", "a"], "the tour picks the newest of each")
	_rules = j
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if n < 12 or n < at:
		return false
	var j: Dictionary = g.journey
	var d: TearoomDecor = g.decor
	var hud: Dictionary = root.get_node("Hud").get("state")
	var f := TearoomDecor._fire()
	match step:
		0:
			ok(d != null, "soljae attaches the decor")
			ok(TearoomDecor.spot(_rules, 3) != null and TearoomDecor.spot(_rules, 0) == null, "the tour's 꾸미기 · 다실 stops at the hall only")
			_rules.build = 2
			ok(TearoomDecor.spot(_rules, 3) == null, "not before the hall is lit (build 3)")
			j.merge({"build": 3, "style": "open", "finished": true, "phase": "", "memories": {"1": true, "4": true}}, true)
			j.erase("decor")
			j.ware = {"pieces": [piece("p1", "chawan", "ash"), piece("p2", "gaiwan", "clear")]}
			var p: Object = g.player
			p.ground = 4
			g._gather()
			ok((TearoomDecor.box(j).flowers as Array) == ["4"], "gathering on 약초섬 brings its flower (산수국)")
			p.ground = 3
			p.x = f.x + TearoomDecor.STAND.x
			p.z = f.z + TearoomDecor.STAND.z
			p.y = Terrain.height(3, p.x, p.z)
			step = 1
			at = n + 4
		1:
			ok(hud.get("use|hidden") == false and str(hud.get("use|attr:data-short")) == "꾸미기", "beside the hall: #use shows 꾸미기 (a scroll picture)")
			Hud_press("use")
			step = 2
			at = n + 3
		2:
			ok(d.busy() and hud.get("decor|hidden") == false and str(hud.get("dcRow|html", "")).contains("dcShelf"), "the touch #use opens the three place pictures")
			ok(g._held(), "the stick and the tour wait while it is open")
			var c: Vector3 = g.cam.global_position
			var aim: Vector3 = f + TearoomDecor.LOOK.wall
			ok(c.z > aim.z + 2.0 and c.y > aim.y + 0.5 and (-g.cam.global_basis.z).dot((aim - c).normalized()) > 0.99, "the camera looks at the scroll's bay from above the bench")
			Hud_press("dcWall")
			Hud_press("dcVase")
			Hud_press("dcShelf")
			step = 3
			at = n + 60
		3:
			var s := d.state(j)
			print("     ", s)
			ok(str(s.wall) == "1" and str(s.vase) == "4" and s.shelf == ["p2", "p1"], "one tap each: scroll 1, the flower, both bowls")
			ok(s.shown.wall and s.shown.vase and int(s.shown.bowls) == 2, "they stand in the hall: the scroll, the stem in the vase, two bowls on the plank")
			Hud_press("dcWall")
			ok(str(TearoomDecor.current(j, "wall")) == "4", "another tap changes the scroll")
			Hud_press("dcClose")
			ok(not d.busy() and hud.get("decor|hidden") == true, "close")
			# the tour: back to empty, then a press from the tour
			j.decor.wall = ""
			j.decor.vase = ""
			j.decor.shelf = []
			ok(TearoomDecor.spot(j, 3) != null, "something new: the tour has a 꾸미기 stop")
			ok(d.use(g.player, j, true), "the tour's press opens it in auto")
			step = 4
			at = n + int((TearoomDecor.STEP * 6 + 2.0) * 60)
		4:
			ok(not d.busy() and TearoomDecor.settled(j), "the tour tapped each place to the newest and closed (%s)" % d.state(j))
			ok(TearoomDecor.spot(j, 3) == null, "then no more 꾸미기 stop")
			var data := {"version": 2, "home": 3, "stage": 3, "elapsed": 1.0, "hour": 12.0, "j": j.duplicate(true)}
			for k: String in ["foes", "felled", "regrow"]:
				if not data.j.has(k):
					data.j[k] = []
			var raw := JSON.stringify(data, "", true, true)
			var back: Dictionary = load("res://core/save_store.gd").inspect(raw)
			var bj: Dictionary = back.data.j if back.get("data") is Dictionary else {}
			ok(not bj.is_empty() and str(TearoomDecor.current(bj, "wall")) == "4" and str(TearoomDecor.current(bj, "vase")) == "4" and TearoomDecor.current(bj, "shelf") == ["p2", "p1"], "save round trip keeps the three places")
			print("decor_check ", "ok" if fails == 0 else "FAIL (%d)" % fails)
			quit(1 if fails else 0)
	return false


func Hud_press(id: String) -> void:
	root.get_node("Hud").press(id)
