# issue 9 (차 도구, no original function): the Blender tools (assets/tea_tools/blender/tea_tools.py) in the game.
class_name TeaTools
## make(name, parent) adds tool_<name>.glb under `parent`, lit like the world (MakingStage.relight: the baked
## Lambert, shadows) and with the common ink line (render/toon: Toon._add_hull, the studio's outline.* keys).
## Where each one stands: 화로 · 무쇠 주전자 at the 찻자리 (systems/vista), 차솔 in his hand while he whisks
## (render/garden/brew_stage), 바구니 at the 숯가마 and by the 약초섬 tea bush, 묘목 in a row by that bush
## (render/garden/making_stage), 물통 · 물지게 at the springs (systems/water), 숯가마 (systems/charcoal).

const NAMES := ["brazier", "kettle", "whisk", "basket", "seedling", "bucket", "yoke", "kiln"]
const DIR := "res://assets/tea_tools/tool_%s.glb"


static func make(name: String, parent: Node3D, at := Vector3.ZERO, rot := Vector3.ZERO, soot: Array[ShaderMaterial] = []) -> Node3D:
	var n := (load(DIR % name) as PackedScene).instantiate() as Node3D
	n.name = "tool_" + name
	n.position = at
	n.rotation = rot
	parent.add_child(n)
	MakingStage.relight(n, soot)
	if n.is_inside_tree():
		ink(n)
	else:
		n.ready.connect(ink.bind(n), CONNECT_ONE_SHOT)  # ready: the parts are in the tree too (tree_entered comes before them)
	return n


## The common ink line on every part (render/toon's shell; width 0 in the studio = no line).
static func ink(n: Node) -> void:
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		if mi.name != &"toon hull":
			Toon._add_hull(mi as MeshInstance3D)
