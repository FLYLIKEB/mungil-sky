"""Export evaluated Blender geometry in local Y-up millimetres."""
import bpy,json
from pathlib import Path
verts,ids,tris=[],{},[]
graph=bpy.context.evaluated_depsgraph_get()
for ob in sorted(bpy.context.scene.objects,key=lambda o:o.name):
    if ob.type!='MESH' or ob.hide_render: continue
    obj=ob.evaluated_get(graph)
    mesh=obj.to_mesh()
    mesh.calc_loop_triangles()
    for t in mesh.loop_triangles:
        color=mesh.materials[t.material_index].diffuse_color
        rgb=sum(round(255*(1.055*c**(1/2.4)-.055 if c>.0031308 else 12.92*c))<<i for c,i in zip(color,(16,8,0)))
        face=[]
        for index in t.vertices:
            x,y,z=obj.matrix_world@mesh.vertices[index].co
            v=tuple(round(n*1000) for n in (x,z,-y))
            if v not in ids:
                ids[v]=len(verts)
                verts.append(v)
            face.append(ids[v])
        if len(set(face))==3: tris.append(face+[rgb])
    obj.to_mesh_clear()
assert len(tris)>0
if globals().get('prop'):
    low=min(z for x,z,y in verts)
    scale=320/(max(z for x,z,y in verts)-low)
    mid=[(max(a)+min(a))/2 for a in zip(*verts)]
    mid[1]=low
    verts=[tuple(round((v-m)*scale) for v,m in zip(point,mid)) for point in verts]
    assert len(tris)<=1200
else:
    out=Path(__file__).resolve().parent.parent/'soljae.json'
    out.write_text(json.dumps(dict(vertices=verts,faces=tris),separators=(',',':'))+'\n')
    print(out,len(verts),len(tris))
