"""Convert solid-colour GLB and neutral-first, upright FBX nod to game data."""
import bpy, json, math, os, runpy
from pathlib import Path
root=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.getenv('KETTLE_GLB',str(root/'kettle.glb')))
for mat in bpy.data.materials:
    if mat.use_nodes:
        shader=next(node for node in mat.node_tree.nodes if node.type=='BSDF_PRINCIPLED')
        base=shader.inputs['Base Color']
        if base.is_linked: raise ValueError('Bake a solid base colour before importing')
        mat.diffuse_color=base.default_value
data=runpy.run_path(str(root.parent/'export.py'),init_globals={'prop':True})
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=os.getenv('BOW_FBX',str(root/'greeting.fbx')),use_anim=True)
rig,=[o for o in bpy.context.scene.objects if o.type=='ARMATURE']
bones={b.name.split(':')[-1].lower().removeprefix('mixamorig'):b for b in rig.pose.bones}
def pitch(b):
    axis=rig.matrix_world.to_3x3()@(b.tail-b.head)
    return math.atan2(-axis.y,axis.z)
scene=bpy.context.scene
start,end=map(round,rig.animation_data.action.frame_range)
fps=scene.render.fps/scene.render.fps_base
assert 1<=end-start<=fps*5
samples=[]
for frame in range(start,end+1):
    scene.frame_set(frame)
    angles=[pitch(bones['spine']),pitch(bones['head'])]
    if frame==start: rest=angles
    delta=[round(a-b,5) for a,b in zip(angles,rest)]
    assert max(map(abs,delta))<.65
    samples.append(delta)
assert max(map(abs,samples[-1]))<.01 and max(a[1] for a in samples)>.05
out=dict(vertices=data['verts'],faces=data['tris'],fps=fps,samples=samples)
(root/'greeting.json').write_text(json.dumps(out,separators=(',',':'))+'\n')
print(len(data['tris']),fps,len(samples),max(samples))
