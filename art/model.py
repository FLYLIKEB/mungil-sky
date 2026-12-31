"""Generate the editable Soljae tea pavilion crown. Units in metres."""
import bpy, math
from pathlib import Path
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
palette={}
def part(name):
    global verts, faces, colors, ids, title
    title=name
    verts,faces,colors,ids=[],[],[],{}
def face(col,*points):
    loop=[]
    for x,y,z in points:
        v=tuple(round(n,5) for n in (x,-z,y))
        if v not in ids:
            ids[v]=len(verts)
            verts.append(v)
        if ids[v] not in loop: loop.append(ids[v])
    if len(loop)>2:
        faces.append(loop)
        colors.append(col)
def finish():
    mesh=bpy.data.meshes.new(title)
    mesh.from_pydata(verts,[],faces)
    obj=bpy.data.objects.new(title,mesh)
    bpy.context.collection.objects.link(obj)
    slots=list(dict.fromkeys(colors))
    for col in slots:
        if col not in palette:
            m=bpy.data.materials.new('%06x'%col)
            m.diffuse_color=[(((col>>i)&255)/255/1.055+.055/1.055)**2.4 for i in (16,8,0)]+[1]
            palette[col]=m
        mesh.materials.append(palette[col])
    for p,c in zip(mesh.polygons,colors): p.material_index=slots.index(c)
    mesh.update()
def beam(a,b,w,h,col):
    a,b=Vector(a),Vector(b)
    l=(b-a).normalized()
    u=l.cross(Vector((0,1,0))).normalized()*w/2
    v=u.cross(l).normalized()*h/2
    rings=[[p+u+v,p-u+v,p-u-v,p+u-v] for p in (a,b)]
    face(col,*rings[0])
    face(col,*rings[1][::-1])
    for j in range(4):
        face(col,rings[0][j-1],rings[1][j-1],rings[1][j],rings[0][j])
# The hip corners share one curve, from the swept drip edge to the ridge.
for side,count in enumerate((16,10,16,10)):
    part(['Road tiles','East tiles','Valley tiles','West tiles'][side])
    def point(t,q,offset=0):
        x=.91+1.5*q
        z=1.98*q
        y=1.14-1.55*q+.61*q*q+.31*q**2*abs(t)**3+offset
        return Vector(((t,1,-t,-1)[side]*x,y,(1,-t,-1,t)[side]*z))
    for j in range(count):
        t=2*j/count-1
        u=2*(j+1)/count-1
        for k in range(4):
            a,b=k/4,(k+1)/4
            face([0x354654,0x3b505d,0x394d58][(j+side)%3],point(t,a),point(u,a),point(u,b),point(t,b))
            # Folded convex tile cap with a shaded return.
            A,B=point(t,a),point(t,b)
            r=Vector((.034,0,0) if side%2==0 else (0,0,.034))
            up=Vector((0,.046,0))
            if j==0: r*=1.9;up*=1.65
            face(0x526775,A-r,A+up,B+up,B-r)
            face(0x435763,A+up,A+r,B+r,B+up)
            if k==3: face(0x243441,B-r,B+up,B+r)
        for lo,hi,c in [(-.201,-.112,0x975731),(-.112,-.084,0xe4a755),(-.084,0,0x293948)]:
            face(c,point(t,1,lo),point(u,1,lo),point(u,1,hi),point(t,1,hi))
        face(0x593628,point(t,1,-.201),point(u,1,-.201),(0,.05,0))
        m=(t+u)/2
        beam(point(m,.71,-.34),point(m,1,-.225),.104,.103,0xbb7947)
    finish()
part('Cloud ridge')
for s in [-1,1]:
    beam((0,1.145,0),(s*.84,1.16,0),.225,.17,0x344451)
    beam((s*.82,1.16,0),(s*1.12,1.245,0),.218,.145,0x455f69)
    beam((s*1.07,1.245,0),(s*1.15,1.27,0),.155,.089,0xe1a151)
finish()
part('Interlocking cedar brackets')
for s in (-1,1):
    for f in (-1,1):
        x,z=s*1.79,f*1.34
        beam((x,-.49,z),(x-s*.52,-.24,z),.165,.125,0x713924)
        beam((x,-.46,z),(x,-.15,z+f*.48),.145,.132,0x996138)
        beam((x-.36,-.21,z+f*.19),(x+.36,-.21,z+f*.19),.147,.092,0x26645c)
        beam((x-.12,-.45,z),(x+.12,-.45,z),.24,.056,0xe7ad56)
finish()
part('Paired tea buds')
for s in [-1,1]:
    beam((-.36,-.223,s*1.49),(.36,-.223,s*1.49),.087,.37,0x234c49)
    for k in [-1,1]:
        face(0xffce74,(0,-.332,s*1.54),(k*.16,-.29,s*1.54),(k*.26,-.124,s*1.54),(k*.068,-.18,s*1.54))
finish()
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).with_name('Soljae.blend')))
