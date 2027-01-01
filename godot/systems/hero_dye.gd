# character.js setOutfit(id): four cuts, eight dyes (the title's robe swatches and the closet)
class_name HeroDye
extends RefCounted
## Shows the cut of a dye and tints its coat, pants and inner robe, as character.js
## setOutfit does (it recolours the shared cloth materials of the cut's own colours).
## The cloth layers are the baked Group children of the torso, skirt panels, sleeves,
## pleats and knees (character.js fabric()); each is told apart by its cloth colours.
## Materials are duplicated onto material_override, so nothing else in the bake changes.

const DYES := {
	"ink": ["ink", 0x172839, 0x101d30, 0x263749],
	"rust": ["rust", 0xb4452c, 0x333037, 0xe4d7bd],
	"moss": ["rust", 0x516438, 0x2b342a, 0xe1d6b6],
	"snow": ["ink", 0xe7e4d6, 0xbabdb8, 0xd5d6cb],
	"plum": ["rust", 0x78364f, 0x342735, 0xe4d2c7],
	"river": ["river", 0x203752, 0x162537, 0xe0ddcc],
	"ember": ["ember", 0x9d3b29, 0x211f21, 0xdcd3b9],
	"ash": ["ink", 0x37383a, 0x202124, 0x494948],
}
const CUTS := ["ink", "rust", "river", "ember"]

var _layers := {}  # cut -> [Node3D]
var _cloth := []   # [MeshInstance3D, cut, slot 1..3 (coat, pants, inner), source ShaderMaterial, its diffuse was a Vector3]
var _made := {}    # "source id|dye|slot" -> tinted material
var obi: Node3D    # character.js obi: shown with the ink and rust cuts


func _init(rig: HeroRig) -> void:
	var parents: Array[Node3D] = [rig.torso]
	parents.append_array(rig.skirts)
	for l: Dictionary in rig.limbs:
		for k: String in ["sleeve", "pleats", "knee"]:
			if l.get(k) is Node3D:
				parents.append(l[k])
	for cut: String in CUTS:
		_layers[cut] = []
	for p in parents:
		for c in p.get_children():
			var layer := c as Node3D
			if layer == null or layer == rig.head or layer is MeshInstance3D:
				continue
			var found := _classify(layer)
			if found != "":
				(_layers[found] as Array).append(layer)
	for c in rig.torso.get_children():  # the obi: a lone cloth surface on the torso (0x403830), its mesh under a node of its own
		for k: Node in [c] + c.get_children():
			if k is MeshInstance3D and _rgb(k as MeshInstance3D) == 0x403830:
				obi = c


## The cut whose colours this layer's cloth meshes carry ("" = not a wardrobe layer).
func _classify(layer: Node3D) -> String:
	var cut := ""
	var hits: Array = []
	for n in layer.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		var rgb := _rgb(m)
		for k: String in CUTS:
			var slot: int = (DYES[k] as Array).find(rgb, 1)
			if slot > 0:
				if cut != "" and cut != k:
					return ""
				cut = k
				hits.append([m, k, slot])
	if cut != "":
		for h: Array in hits:
			var sm := (h[0] as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
			_cloth.append([h[0], h[1], h[2], sm, sm.get_shader_parameter(&"diffuse") is Vector3])
	return cut


## The diffuse of a mesh's baked material as 0xRRGGBB (sRGB), or -1.
static func _rgb(m: MeshInstance3D) -> int:
	if m.mesh == null or m.mesh.get_surface_count() == 0:
		return -1
	var sm := m.mesh.surface_get_material(0) as ShaderMaterial
	if sm == null:
		return -1
	var d: Variant = sm.get_shader_parameter(&"diffuse")
	var c: Color
	if d is Color:
		c = d
	elif d is Vector3:
		c = Color((d as Vector3).x, (d as Vector3).y, (d as Vector3).z)
	else:
		return -1
	c = c.linear_to_srgb()
	return (roundi(c.r * 255.0) << 16) | (roundi(c.g * 255.0) << 8) | roundi(c.b * 255.0)


## character.js setOutfit(id). Returns false when this bake has no wardrobe layers.
func apply(id: String) -> bool:
	var dye: Array = DYES.get(id, DYES.ink)
	var cut: String = dye[0]
	for k: String in CUTS:
		for layer: Node3D in _layers[k]:
			layer.visible = k == cut
	if obi:
		obi.visible = cut == "ink" or cut == "rust"
	for e: Array in _cloth:
		if e[1] != cut:
			continue
		var m: MeshInstance3D = e[0]
		var slot: int = e[2]
		var sm: ShaderMaterial = e[3]
		var key := "%d|%s|%d" % [sm.get_instance_id(), id, slot]
		if not _made.has(key):
			var c := Color.hex((int(dye[slot]) << 8) | 0xff).srgb_to_linear()
			var t := sm.duplicate() as ShaderMaterial
			t.set_shader_parameter(&"diffuse", Vector3(c.r, c.g, c.b) if e[4] else c)
			_made[key] = t
		m.material_override = null if id == cut else _made[key]
	return not _cloth.is_empty()


func count() -> String:
	var parts: Array = []
	for k: String in CUTS:
		parts.append("%s %d" % [k, (_layers[k] as Array).size()])
	return "%s · cloth %d · obi %s" % [", ".join(parts), _cloth.size(), obi != null]
