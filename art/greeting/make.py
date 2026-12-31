"""Regenerate the original kettle and humanoid interchange sources."""
import bpy, math
from math import pi, sin, cos
from pathlib import Path
root=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
def material(name,hexcolor):
    m=bpy.data.materials.new(name)
    m.diffuse_color=[((int(hexcolor[k:k+2],16)/255+.055)/1.055)**2.4 for k in (0,2,4)]+[1]
    return m
jade=material('Celadon','579888')
deep=material('Foot','205257')
brass=material('Brass','e7ac54')
reed=material('Bamboo','b86f32')
ink=material('Iron','422c27')
def rings(name,profile,n):
    vertices,faces=[],[]
    for i,(x,z,r,tilt,m) in enumerate(profile):
        for j in range(n):
            t=j*2*pi/n
            vertices.append((x+r*cos(t)*cos(tilt),r*sin(t),z-r*cos(t)*sin(tilt)))
            if i:
                a=(i-1)*n+j
                b=(i-1)*n+(j+1)%n
                faces.append((a,b,b+n,a+n))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    mats=[jade,deep,brass,reed,ink]
    for m in mats: mesh.materials.append(m)
    for f in mesh.polygons: f.material_index=mats.index(profile[f.index//n+1][-1])
rings('Jade kettle',[(0,z,r,0,m) for z,r,m in [
 (0,0,deep),(0,7,deep),(1,7,deep),(3,10,jade),(7,12,jade),(11,12,jade),
 (12,11.8,brass),(15,10,jade),(16,7,deep),(17,8,brass),(19,5,jade),
 (19,1.4,jade),(21,2.2,ink),(22,1.8,brass),(22,0,brass)]],16)
rings('Spout',[(9,7,4,1.3,jade),(15,10,3,.8,jade),(18,16,1.7,.4,jade),
 (19,18,2,.5,brass),(19,18,1.4,.5,ink),(18,16,0,.5,ink)],10)
rings('Wrapped bail',[(11*cos(i*pi/16),12+20*sin(i*pi/16),1.25 if 4<=i<=12 else .85,
 -i*pi/16,brass if i in (1,4,6,11,13,16) else reed if 4<i<13 else ink) for i in range(17)],8)
bpy.ops.export_scene.gltf(filepath=str(root/'kettle.glb'),export_format='GLB')
arm=bpy.data.armatures.new('Greeter')
rig=bpy.data.objects.new('Greeter',arm)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig
rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
def bone(name,head,tail,parent=None):
    b=arm.edit_bones.new('mixamorig:'+name)
    b.head=head
    b.tail=tail
    b.parent=parent
    return b
hip=bone('Hips',(0,0,.8),(0,0,.92))
spine=bone('Spine',hip.tail,(0,0,1.34),hip)
neck=bone('Neck',spine.tail,(0,0,1.43),spine)
bone('Head',neck.tail,(0,0,1.7),neck)
for side,x in [('Left',.18),('Right',-.18)]:
    a=bone(side+'Arm',(x,0,1.33),(x*1.5,0,1.04),spine)
    bone(side+'ForeArm',a.tail,(x,-.12,.8),a)
    l=bone(side+'UpLeg',(x*.5,0,.85),(x*.5,-.02,.45),hip)
    bone(side+'Leg',l.tail,(x*.5,0,0),l)
bpy.ops.object.mode_set(mode='OBJECT')
scene=bpy.context.scene
scene.render.fps=24
scene.frame_end=37
for name,angles in [('Spine',[0,0,6,12,12,5,0]),('Neck',[0,2,6,6,5,1,0])]:
    b=rig.pose.bones['mixamorig:'+name]
    b.rotation_mode='XYZ'
    for t,v in zip([1,4,10,15,20,28,37],angles):
        b.rotation_euler.x=math.radians(v)
        b.keyframe_insert('rotation_euler',frame=t)
scene.frame_set(1)
bpy.ops.export_scene.fbx(filepath=str(root/'greeting.fbx'),object_types={'ARMATURE'},add_leaf_bones=False,bake_anim_simplify_factor=0)
