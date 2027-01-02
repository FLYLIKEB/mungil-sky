# New (hero-outfit): 문길 beside 연이 (assets/cast/yeoni.glb), same spot, light and camera, toon on
extends Node
##   godot --path . res://systems/hero_parts/hero_yeoni_shots.tscn -- --bake=res://baked/soljae.scn --out=<dir>
##     [--who=now,new,yeoni] [--views=ref,front,q34,side,body] [--tag=x]
## now = today's 문길 (hero.look 0), new or l1 = 1차 (hero.look 1), l2 = 2차 (hero.look 2). Writes <out>/<tag><who>-<view>.png. Each person stands (연이 sits) at 문길's start spot in turn;
## the camera is placed from that person's eye, so the two frames match. --views=pair puts 연이 beside 문길.

const Parts := preload("res://systems/hero_parts/hero_parts.gd")
const YEONI_EYE := Vector3(0, 0.91, 0.046)  # yeoni.js head matrix (eyes at head-space y 0)

var view := ThreeView.new()
var cam := Camera3D.new()


func _ready() -> void:
	add_child(view)
	var baked := BakedScene.open(Probe.value("bake", "res://baked/soljae.scn"))
	view.viewport.add_child(baked)
	view.viewport.add_child(cam)
	baked.apply_view(cam)
	cam.current = true
	var f: Variant = baked.manifest.get("finish")
	if f is Dictionary:
		for k: String in ["motion", "tint", "focal", "hero", "strength"]:
			view.set_finish(StringName(k), baked.value(f[k]))
	view.set_finish(&"strength", 0.0)
	var rig := HeroRig.new(baked)
	var parts: RefCounted = Parts.new(rig, baked)
	rig.head.scale.y *= float(Probe.value("face", "1"))
	Toon.install(baked)
	Toon.set_values(1.0, 1.0, 0.0, 1.0, Color("ffe0e9"), 0.0, 0.45, 14.26, Color("1b1918"))
	Toon.set_rim(1.3, 0.2, 0.8, Color.WHITE, 0.6, 0.0)
	Toon.set_face(0.15, Color("f6d0c4"))
	var yeoni := Node3D.new()
	yeoni.add_child((load("res://assets/cast/yeoni.glb") as PackedScene).instantiate())
	baked.get_parent().add_child(yeoni)
	Cast._dress(yeoni, Cast._living_material(baked))
	var o := rig.root.global_position
	var tpls := {}  # hero-template: chargen glbs read at run time, --tpls=<who>=<abs path>@<eye m>;...
	for e: String in Probe.value("tpls", "").split(";", false):
		var kv := e.split("=")
		var pe := kv[1].split("@")
		var doc := GLTFDocument.new()
		var gst := GLTFState.new()
		var node := Node3D.new()
		if doc.append_from_file(pe[0], gst) == OK:
			node.add_child(doc.generate_scene(gst))
		baked.get_parent().add_child(node)
		var lm := Cast._living_material(baked)
		if pe.size() > 2 and pe[2] == "cel":  # two-tone skin: the face takes the full toon step like the body
			lm = lm.duplicate() as ShaderMaterial
			var sh := Shader.new()
			sh.code = lm.shader.code.replace("toon_k( TOON_K, material.diffuseColor )", "(TOON_K * mix(1.0, 0.5, toon_skin(material.diffuseColor)))").replace("toon_k( TOON_K, diffuseColor.rgb )", "(TOON_K * mix(1.0, 0.5, toon_skin(diffuseColor.rgb)))")
			lm.shader = sh
		Cast._dress(node, lm)
		node.visible = false
		tpls[kv[0]] = [node, Vector3(0, float(pe[1]), 0.05)]
	var shelter: Node3D = null
	var dye_keep := {}
	var out := Probe.value("out")
	var tag := Probe.value("tag", "")
	var t := baked.t0
	for k in 3:
		t += 1.0 / 60.0
		rig.update(t, 1.0 / 60.0, "idle", {"speed": 0.0})
		parts.call(&"update", "idle")
	rig.express("", 0.0, 1.0)
	rig.head.rotation = Vector3.ZERO
	for who: String in Probe.value("who", "now,new,yeoni").split(","):
		var levels := {"now": 0.0, "new": 1.0, "l1": 1.0, "l2": 2.0, "l3": 3.0}
		if levels.has(who):
			parts.call(&"set_look", levels[who])
		for k in 40:  # back to standing still (a motion view before leaves its pose)
			t += 1.0 / 60.0
			rig.update(t, 1.0 / 60.0, "idle", {"speed": 0.0})
			parts.call(&"update", "idle")
		rig.express("", 0.0, 1.0)
		rig.head.rotation = Vector3.ZERO
		rig.root.visible = who != "yeoni" and not tpls.has(who)
		yeoni.visible = who == "yeoni"
		yeoni.global_transform = Transform3D(rig.root.global_basis, o + rig.root.global_basis * Vector3(0, 0.0, 0))
		for w: String in tpls:
			(tpls[w][0] as Node3D).visible = w == who
			(tpls[w][0] as Node3D).global_transform = yeoni.global_transform
		var basis := rig.root.global_basis
		var eye := rig.head.global_position if who != "yeoni" else yeoni.global_transform * YEONI_EYE
		if tpls.has(who):
			eye = (tpls[who][0] as Node3D).global_transform * (tpls[who][1] as Vector3)
		print("EYE ", who, " ", eye - o)
		for v: String in Probe.value("views", "ref,front,q34,side,body").split(","):
			if v == "pair":
				rig.root.visible = true
				yeoni.visible = true
				yeoni.global_transform = Transform3D(basis.rotated(Vector3.UP, -0.35), o + basis * Vector3(0.75, 0, 0.1))
				eye = rig.head.global_position
			cam.fov = 30.0
			if v.begins_with("m_"):  # motions: m_run, m_slash, m_swim, m_glide, m_climb, m_drink, m_dodge
				var st := v.substr(2)
				var quarter := -1  # m_walk1..4: one stride in four frames (swing = sin(12 t) at 0, 90, 180, 270 degrees)
				if st.begins_with("walk") and st.length() == 5:
					quarter = int(st.substr(4)) - 1
					st = "walk"
				var real: String = {"runback": "run", "walk": "run", "kneel": "drink", "hug": "idle", "pet": "idle", "ride": "idle", "kiss": "idle", "sit": "idle", "sittop": "idle", "sitside": "idle", "counter": "slash"}.get(st, st)  # kneel: drink on the knees (petting.gd's seated pose); hug: no Godot hug, both arms forward
				var jj := {"speed": 5.0 if st == "run" or st == "runback" else (1.6 if st == "walk" else 0.0), "slash": 0.15, "drink": 0.5, "dodge": 0.2, "counter": 0.3 if st == "counter" else 0.0}
				for l: Dictionary in rig.limbs:  # the seated pose shortens the pleats and rig.update never resets them (the game lerps them back on standing)
					(l.pleats as Node3D).scale = Vector3.ONE
					(l.pleats as Node3D).rotation = Vector3.ZERO  # and the seat's turned thighs and crossed shins (RestSpots.pose) stay too
					(l.leg as Node3D).rotation = Vector3.ZERO
					(l.knee as Node3D).rotation = Vector3.ZERO
				var rest: RestSpots = null
				if st == "sit" or st == "sittop" or st == "sitside":  # the 평상 (issue 11): its seated pose, with the shelter placed under him
					rest = RestSpots.new()
					rest.set("_b", 1.0)
					if shelter == null:
						shelter = (load(RestSpots.GLB) as PackedScene).instantiate() as Node3D
						baked.get_parent().add_child(shelter)
						Cast._dress(shelter, Cast._living_material(baked))
					var sb := rig.root.global_basis
					shelter.global_transform = Transform3D(sb, rig.root.global_position - sb * RestSpots.SEAT)
					shelter.visible = true
				elif shelter:
					shelter.visible = false
				for k in 24:
					t += 1.0 / 60.0
					rig.update(t, 1.0 / 60.0, real, jj)
					if rest:
						rest.pose(rig)
					parts.call(&"update", real)
				if quarter >= 0:
					t = ceilf(t * 12.0 / TAU) * TAU / 12.0 + quarter * (PI / 2.0) / 12.0
					rig.update(t, 1.0 / 60.0, real, jj)
					parts.call(&"update", real)
				if rest:
					rest.free()
				if st == "kneel":
					rig.pivot.position.y = 0.47
					rig.torso.rotation = Vector3(0.2, 0.0, 0.0)
					for l: Dictionary in rig.limbs:
						Petting.kneel_legs(l, 1.0)
				elif st == "hug":
					for l: Dictionary in rig.limbs:
						(l.arm as Node3D).rotation = Vector3(-1.25, 0.0, -float(l.s) * 0.45)
				elif st == "kiss":  # no Godot kiss (coop.gd has the verb only): leaning in, head turned and tipped to a cheek, eyes open
					rig.torso.rotation = Vector3(0.14, 0.0, 0.0)
					rig.head.rotation = Vector3(0.16, 0.42, 0.12)
					for l: Dictionary in rig.limbs:
						(l.arm as Node3D).rotation = Vector3(-0.9, 0.0, -float(l.s) * 0.3)
				elif st == "pet":  # petting.gd at full kneel: the right hand raised to the fox
					rig.pivot.position.y = 0.47
					rig.torso.rotation = Vector3(0.51, 0.07, -0.04)
					rig.head.rotation = Vector3(0.24, 0.18, -0.04)
					for l: Dictionary in rig.limbs:
						Petting.kneel_legs(l, 1.0)
						(l.arm as Node3D).rotation.x = -2.05 if float(l.s) > 0.0 else -0.48
				elif st == "ride":  # ride_giant.gd pose() with the leap done: low, leaning into the wind, fists on the grip
					rig.pivot.position.y = 0.3
					rig.pivot.rotation = Vector3(0.62, 0.0, 0.0)
					for l: Dictionary in rig.limbs:
						var s := float(l.s)
						(l.leg as Node3D).rotation = Vector3(-PI / 2.0, 0.0, s * 0.1)
						(l.knee as Node3D).rotation = Vector3(3.0, 0.0, 0.0)
						(l.pleats as Node3D).rotation = Vector3(1.1, 0.0, 0.0)
						(l.pleats as Node3D).scale = Vector3(1.0, 0.55, 1.0)
						var arm := l.arm as Node3D
						arm.quaternion = HeroRig._arc_q(HeroRig.DOWN, (Vector3(s * 0.08, 0.3, 0.48) - arm.position).normalized())
					rig.head.rotation.x = -0.5
				parts.call(&"update", real)
				var mid := rig.root.global_position + Vector3(0, 0.8, 0)
				cam.look_at_from_position(mid + basis * Vector3(2.6, 0.9, 3.0), mid, Vector3.UP)
				if st == "sittop":  # the seated legs from above and in front (책상다리)
					cam.look_at_from_position(mid + basis * Vector3(0.6, 1.5, 3.6), mid + Vector3(0, -0.2, 0), Vector3.UP)
				if st == "sitside":  # the lap from the side, close
					cam.look_at_from_position(mid + basis * Vector3(0.9, -0.45, 2.4), mid + Vector3(0, -0.55, 0), Vector3.UP)
				if st == "runback":  # the back hair's swing, from behind and to the side
					var hd := rig.head.global_position
					cam.look_at_from_position(hd + basis * Vector3(1.1, 0.15, -1.3), hd + Vector3(0, -0.12, 0), Vector3.UP)
			if v.begins_with("e_"):  # expressions: HeroRig.express(mood) held, face-on
				for k in 20:
					for e: Node3D in rig.eyes:  # rig.update resets the lids each frame before express scales them; held here, they compounded shut
						e.scale.y = 1.0
					rig.express(v.substr(2), 0.0, 1.0 / 60.0)
				parts.call(&"update", "idle")
				cam.look_at_from_position(eye + basis * Vector3(0, 0.0, 1.75), eye + Vector3(0, -0.05, 0), Vector3.UP)
			if Probe.args.has("dye") and parts.has_method(&"dress"):  # night-ui's one outfit hook (the title's swatches): both looks
				parts.call(&"dress", Probe.value("dye"))
				for k in 2:
					parts.call(&"update", "idle")
			elif Probe.args.has("dye"):  # gallery_shots' wardrobe: the rig's cloth colours to a character.js dye
				var g: Object = (load("res://tools/gallery_shots.gd") as GDScript).new()
				g.call(&"_dye", rig.root, rig.torso, Probe.value("dye"), dye_keep)
				g.free()
				for k in 31:
					parts.call(&"update", "idle")
			if Probe.args.has("outfit"):
				parts.call(&"set_outfit", float(Probe.value("outfit")))
			match v:
				"ref":  # owner-yeoni-level-ref.png: from above and in front, head and hands
					cam.look_at_from_position(eye + basis * Vector3(0, 0.95, 1.55), eye + Vector3(0, -0.22, 0), Vector3.UP)
				"front":
					cam.look_at_from_position(eye + basis * Vector3(0, 0.02, 1.2), eye, Vector3.UP)
				"blink":  # eyes shut the way rig.update does mid-blink, then the parts follow
					for e: Node3D in rig.eyes:
						e.scale.y = 0.04
					parts.call(&"update", "idle")
					cam.look_at_from_position(eye + basis * Vector3(0, 0.0, 1.75), eye + Vector3(0, -0.05, 0), Vector3.UP)
				"eyes":  # hero-template: both whole eyes, face-on
					cam.look_at_from_position(eye + basis * Vector3(0, 0.0, 2.2), eye + Vector3(0, -0.02, 0), Vector3.UP)
				"above":  # a little from above and in front (owner-face-feel-ref.png)
					cam.look_at_from_position(eye + basis * Vector3(0, 0.62, 1.75), eye + Vector3(0, -0.06, 0), Vector3.UP)
				"face":  # the whole head face-on, chin included
					cam.look_at_from_position(eye + basis * Vector3(0, 0.0, 1.75), eye + Vector3(0, -0.05, 0), Vector3.UP)
				"q34w":  # hero-template cheeks: the whole head at three-quarter, a little further out
					cam.look_at_from_position(eye + basis * Vector3(1.05, 0.0, 1.45), eye + Vector3(0, -0.06, 0), Vector3.UP)
				"sidew":  # the whole head from the side
					cam.look_at_from_position(eye + basis * Vector3(1.8, 0.0, 0.07), eye + basis * Vector3(0, -0.06, 0.07), Vector3.UP)
				"q34":
					cam.look_at_from_position(eye + basis * Vector3(0.85, 0.05, 0.9), eye, Vector3.UP)
				"back":
					var midb := Vector3(eye.x, (eye.y + o.y) * 0.5, eye.z)
					cam.look_at_from_position(midb + basis * Vector3(-0.9, 0.3, -4.6), midb, Vector3.UP)
				"side":
					cam.look_at_from_position(eye + basis * Vector3(1.5, 0.02, 0.07), eye + basis * Vector3(0, 0, 0.07), Vector3.UP)
				"body":
					var mid := Vector3(eye.x, (eye.y + o.y) * 0.5, eye.z)
					cam.look_at_from_position(mid + basis * Vector3(0.9, 0.3, 4.2), mid, Vector3.UP)
				"hands", "drink":  # 문길's hands (relaxed, or the cup pose), 연이's hands on the bowl
					var h := yeoni.global_transform * Vector3(0, 0.4, 0.38)
					if who != "yeoni":
						var st := "drink" if v == "drink" else "idle"
						for k in 30:
							t += 1.0 / 60.0
							rig.update(t, 1.0 / 60.0, st, {"speed": 0.0, "drink": 0.5})
							parts.call(&"update", st)
						var a: Node3D = rig.limbs[0].arm
						var b: Node3D = rig.limbs[1].arm
						h = (a.global_transform * Vector3(0, -0.47, 0) + b.global_transform * Vector3(0, -0.47, 0)) * 0.5
					cam.look_at_from_position(h + basis * Vector3(0.25, 0.3, 1.1), h, Vector3.UP)
				"pair":
					var c := o + basis * Vector3(0.38, 0, 0.05) + Vector3(0, 0.8, 0)
					cam.look_at_from_position(c + basis * Vector3(0, 0.7, 4.4), c, Vector3.UP)
			for i in 6:
				await RenderingServer.frame_post_draw
			var path := "%s/%s%s-%s.png" % [out, tag, who, v]
			get_viewport().get_texture().get_image().save_png(path)
			print("SHOT ", path)
	get_tree().quit()
