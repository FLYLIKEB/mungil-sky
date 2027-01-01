# design/sea.md props (no original function): tea parcel, gourd float + net, knot, glazed shard, white shell.
# Blender --background --python tools/blender/sea_props.py -- <out dir>   (.blend sources go to tools/blender/blend/)
# Low-poly, metres, +Y up after glTF export. Two-tone cel shading is baked into
# vertex colours (light from the upper left, soft blue-grey shade), so the game
# draws them unshaded and they still read in the bake's unlit Godot scene.
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

out = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out, exist_ok=True)
BLEND = os.path.join(os.path.dirname(os.path.abspath(__file__)), "blend")  # sources (.gdignore: Godot skips them)
os.makedirs(BLEND, exist_ok=True)
open(os.path.join(BLEND, ".gdignore"), "w").close()
LIGHT = Vector((-0.45, 0.55, 0.70)).normalized()  # Blender Z up
SHADE = Vector((0.62, 0.68, 0.80))                 # shade tint (회청색 그늘)


def clear():
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.object.delete()
	for m in list(bpy.data.meshes):
		bpy.data.meshes.remove(m)


def paint(obj, base, rim=None):
	"""Two-step cel colour per face corner from its normal; rim = (colour, z above which it applies)."""
	me = obj.data
	if not me.color_attributes:
		me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
	col = me.color_attributes[0]
	world = obj.matrix_world.to_3x3()
	for poly in me.polygons:
		n = (world @ poly.normal).normalized()
		lit = n.dot(LIGHT)
		k = 1.0 if lit > 0.12 else 0.0
		for li in poly.loop_indices:
			c = Vector(base)
			if rim and (obj.matrix_world @ me.vertices[me.loops[li].vertex_index].co).z > rim[1]:
				c = Vector(rim[0])
			c = c if k else Vector((c.x * SHADE.x, c.y * SHADE.y, c.z * SHADE.z))
			col.data[li].color = (c.x, c.y, c.z, 1.0)


def material():
	m = bpy.data.materials.get("prop") or bpy.data.materials.new("prop")
	m.use_nodes = True
	nt = m.node_tree
	bsdf = nt.nodes["Principled BSDF"]
	attr = nt.nodes.get("Color Attribute") or nt.nodes.new("ShaderNodeVertexColor")
	nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
	bsdf.inputs["Roughness"].default_value = 1.0
	return m


def finish(objs, name):
	for o in objs:
		o.data.materials.clear()
		o.data.materials.append(material())
		o.select_set(True)
	bpy.context.view_layer.objects.active = objs[0]
	if len(objs) > 1:
		bpy.ops.object.join()
	o = bpy.context.view_layer.objects.active
	o.name = name
	bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
	bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLEND, name + ".blend"), copy=True)
	bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format="GLB", use_selection=True,
		export_attributes=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_yup=True)
	print("PROP", name, len(o.data.polygons), "faces")


def shade_flat(o):
	for p in o.data.polygons:
		p.use_smooth = False


# --- tea parcel: oil paper box, cross twine, a knot on top --------------------
clear()
bpy.ops.mesh.primitive_cube_add(size=1)
box = bpy.context.object
box.scale = (0.36, 0.28, 0.24)
bpy.ops.object.transform_apply(scale=True)
bpy.ops.object.modifier_add(type="BEVEL")
box.modifiers[-1].width = 0.03
box.modifiers[-1].segments = 2
bpy.ops.object.modifier_apply(modifier=box.modifiers[-1].name)
box.location.z = 0.12
paint(box, (0.72, 0.56, 0.33), ((0.80, 0.66, 0.42), 0.235))  # 기름종이: warm ochre, paler top
parts = [box]
for rot, sx, sy in ((0, 0.372, 0.03), (math.pi / 2, 0.292, 0.03)):
	bpy.ops.mesh.primitive_cube_add(size=1)
	band = bpy.context.object
	band.scale = (sx, sy, 0.252)
	band.rotation_euler.z = rot
	band.location.z = 0.12
	paint(band, (0.36, 0.25, 0.16))
	parts.append(band)
bpy.ops.mesh.primitive_torus_add(major_radius=0.035, minor_radius=0.014, major_segments=10, minor_segments=5, location=(0, 0, 0.255))
knot = bpy.context.object
knot.rotation_euler.x = math.pi / 2
paint(knot, (0.36, 0.25, 0.16))
parts.append(knot)
for o in parts:
	shade_flat(o)
finish(parts, "sea_cargo")

# --- gourd float (테왁) with the net bag (망사리) hanging under it ----------------
clear()
bm = bmesh.new()
prof = [(0.0, -0.20), (0.15, -0.18), (0.27, -0.10), (0.31, 0.0), (0.27, 0.10), (0.17, 0.15), (0.12, 0.20), (0.15, 0.27), (0.12, 0.33), (0.0, 0.36)]
rings = []
seg = 14
for r, z in prof:
	ring = [bm.verts.new((r * math.cos(a * math.tau / seg), r * math.sin(a * math.tau / seg), z)) for a in range(seg)]
	rings.append(ring)
for a, b in zip(rings, rings[1:]):
	for k in range(seg):
		bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
me = bpy.data.meshes.new("gourd")
bm.to_mesh(me)
gourd = bpy.data.objects.new("gourd", me)
bpy.context.collection.objects.link(gourd)
gourd.location.z = 0.12
bpy.context.view_layer.update()
paint(gourd, (0.86, 0.74, 0.46), ((0.80, 0.70, 0.42), 0.40))  # dried gourd cream-ochre
bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.02, depth=0.08, location=(0, 0, 0.51))
stem = bpy.context.object
paint(stem, (0.42, 0.33, 0.18))
bpy.ops.mesh.primitive_torus_add(major_radius=0.305, minor_radius=0.016, major_segments=18, minor_segments=4, location=(0, 0, 0.12))
band = bpy.context.object
paint(band, (0.30, 0.22, 0.14))
# net: an open cone of rope mesh under the float
bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.08, radius2=0.26, depth=0.5, end_fill_type="NOTHING", location=(0, 0, -0.18))
net = bpy.context.object
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.subdivide(number_cuts=3)
bpy.ops.object.mode_set(mode="OBJECT")
mod = net.modifiers.new("w", "WIREFRAME")
mod.thickness = 0.012
bpy.ops.object.modifier_apply(modifier=mod.name)
paint(net, (0.30, 0.25, 0.20))
parts = [gourd, stem, band, net]
for o in parts:
	shade_flat(o)
finish(parts, "sea_float")

# --- knot bead tied on the float rope (one per stowed thing) -------------------
clear()
bpy.ops.mesh.primitive_torus_add(major_radius=0.04, minor_radius=0.02, major_segments=10, minor_segments=5)
k1 = bpy.context.object
bpy.ops.mesh.primitive_torus_add(major_radius=0.04, minor_radius=0.02, major_segments=10, minor_segments=5, rotation=(math.pi / 2, 0, 0))
k2 = bpy.context.object
for o in (k1, k2):
	paint(o, (0.40, 0.28, 0.17))
	shade_flat(o)
finish([k1, k2], "sea_knot")

# --- glazed shard: a curved piece of a green-glazed tea bowl -------------------
clear()
bm = bmesh.new()
R, T = 0.42, 0.025
cols, rows_ = 6, 4
outer, inner = [], []
for i in range(rows_ + 1):
	for j in range(cols + 1):
		a = math.radians(-26 + 52 * j / cols) + 0.05 * math.sin(i * 1.7)
		b = math.radians(50 + 34 * i / rows_) + 0.04 * math.sin(j * 2.3)
		d = Vector((math.cos(a) * math.sin(b), math.sin(a) * math.sin(b), math.cos(b)))
		outer.append(bm.verts.new(d * R))
		inner.append(bm.verts.new(d * (R - T)))
W = cols + 1
for i in range(rows_):
	for j in range(cols):
		q = (i * W + j, i * W + j + 1, (i + 1) * W + j + 1, (i + 1) * W + j)
		bm.faces.new([outer[k] for k in q])
		bm.faces.new([inner[k] for k in reversed(q)])
edge = [i * W for i in range(rows_ + 1)] + [rows_ * W + j for j in range(1, W)] + [i * W + cols for i in range(rows_ - 1, -1, -1)] + [j for j in range(cols - 1, 0, -1)]
for a, b in zip(edge, edge[1:] + edge[:1]):
	bm.faces.new((outer[b], outer[a], inner[a], inner[b]))
me = bpy.data.meshes.new("shard")
bm.to_mesh(me)
shard = bpy.data.objects.new("shard", me)
bpy.context.collection.objects.link(shard)
shard.matrix_world = Matrix.Translation((-0.3, 0, -0.17)) @ Matrix.Rotation(math.radians(-62), 4, "Y")
bpy.context.view_layer.update()
bpy.ops.object.select_all(action="DESELECT")
shard.select_set(True)
bpy.context.view_layer.objects.active = shard
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
paint(shard, (0.40, 0.58, 0.36), ((0.84, 0.80, 0.70), 0.065))  # 녹유 glaze, biscuit-coloured broken rim higher up
shade_flat(shard)
finish([shard], "sea_shard")

# --- white shell: a ribbed clam half -----------------------------------------
clear()
bm = bmesh.new()
seg_a, seg_b = 12, 6
grid = []
for i in range(seg_b + 1):
	b = (math.pi / 2) * i / seg_b
	row = []
	for j in range(seg_a + 1):
		a = math.pi * j / seg_a
		rib = 1.0 + 0.06 * math.cos(a * 14)
		r = 0.1 * math.sin(b) * rib
		row.append(bm.verts.new((r * math.cos(a), r * math.sin(a) * 0.9, 0.045 * math.cos(b))))
	grid.append(row)
for i in range(seg_b):
	for j in range(seg_a):
		bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bottom = [v for v in bm.verts if abs(v.co.z) < 1e-4]
me = bpy.data.meshes.new("shell")
bm.to_mesh(me)
shell = bpy.data.objects.new("shell", me)
bpy.context.collection.objects.link(shell)
bpy.context.view_layer.update()
mod = shell.modifiers.new("s", "SOLIDIFY")
mod.thickness = 0.008
bpy.ops.object.select_all(action="DESELECT")
shell.select_set(True)
bpy.context.view_layer.objects.active = shell
bpy.ops.object.modifier_apply(modifier=mod.name)
paint(shell, (0.95, 0.93, 0.86), ((0.98, 0.97, 0.93), 0.03))
shade_flat(shell)
finish([shell], "sea_shell")
