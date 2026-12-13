"""blender -b -P tools/valley.py. Distant landscape, track bed and memorial."""
import bpy, json, math, random, os
from math import sin, cos, pi
from random import uniform as u, choice as pick
random.seed(1941)
bpy.ops.wm.read_factory_settings(use_empty=True)
dem=json.load(open("Godot/art/terrain.json"))
def ground(x,z):
    a,b=[min(max(64+p/5,0),127.99) for p in (x,z)]
    i=int(a)+129*int(b)
    def row(j): return dem[j]*(1-a%1)+dem[j+1]*(a%1)
    return row(i)*(1-b%1)+row(i+129)*(b%1)-dem[8320]
def hill(x,z):
    d=max(0,-320-z)
    # Compressed profile informed by Copernicus samples over the next 1.2 km.
    if d == 0:
        return ground(x,z)+1.4
    t=min(1,d/88)
    return (ground(x,-320)+1.4)*(1-t)+t*(-3+min(53,max(0,d-103)*.176)+3.5*sin(.021*x+.016*z)+1.9*cos(z*.06))

verts,faces,colors=[],[],[]
def face(col,*points):
    start=len(verts)
    verts.extend((x,-z,y) for x,y,z in points)
    colors.extend([tuple(bytes.fromhex(col))]*len(points))
    faces.append(tuple(range(start,start+len(points))))
def save(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    attr=mesh.color_attributes.new(name="Tint",type="BYTE_COLOR",domain="POINT")
    for p,rgb in zip(attr.data,colors): p.color_srgb=(*[c/255 for c in rgb],1)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.export_scene.gltf(filepath=os.path.abspath("Godot/valley/"+name+".glb"), use_selection=True,export_materials='NONE',export_vertex_color='ACTIVE',export_normals=True)
    verts.clear()
    faces.clear()
    colors.clear()
def strip(a,b,col):
    for i in range(len(a)-1): face(col,a[i],a[i+1],b[i+1],b[i])
def ring(x,y,z,r,steps):
    return [(x+r*cos(t*2*pi/steps),y,z+r*sin(t*2*pi/steps)) for t in range(steps+1)]
def house(x,y,z,w,d,h,factory=False):
    col="854e39" if factory else pick(["674b37","5b4538","796450","8f785f","a59174","754736","978a79"])
    for side in (-1,1):
        a,b=x-w,x+w
        f=z+d*side
        face(col,(a,y-5,f),(b,y-5,f),(b,y+h,f),(a,y+h,f))
        face(col,(x+w*side,y-5,z-d),(x+w*side,y-5,z+d),(x+w*side,y+h,z+d),(x+w*side,y+h,z-d))
        face(col,(x+w*side,y+h,z-d),(x+w*side,y+h,z+d),(x+w*side,y+h+d*.72,z))
        g=z+(d+.55)*side
        face("d9e3eb" if side==1 else "99a4b7",(a-.5,y+h-.3,g),(b+.5,y+h-.3,g),(b+.5,y+h+d*.72,z),(a-.5,y+h+d*.72,z))
    for k in range(3 if factory else 1):
        for i in range(1,int(2*w/2.5)+1):
            t=x-w+2*w*i/(int(2*w/2.5)+1)
            r=y+.8+3.45*k
            face("25303a",(t-.68,r,z+d+.05),(t+.68,r,z+d+.05),(t+.68,r+1.9,z+d+.05),(t-.68,r+1.9,z+d+.05))
        if factory:
            r=y+3.13+3.45*k
            face("bdab93",(a,r,z+d+.1),(b,r,z+d+.1),(b,r+.23,z+d+.1),(a,r+.23,z+d+.1))
# Far bank on the edge of the sampled DSM, extrapolated skyline.
for z in range(-272,-781,-8):
    a=[(x,hill(x,z),z) for x in range(-320,321,8)]
    b=[(x,hill(x,z-8),z-8) for x in range(-320,321,8)]
    strip(a,b,"adbcc9" if z>-322 else "b9c9d6")
# Follow broad contour lines in loose clusters, retaining the break by the mill.
for row in range(6):
    for x in range(-302,303,18):
        if random.random()>.62 or (row<2 and -148<x<70): continue
        t=x+u(-4,4)
        l=-355-row*47+u(-12,12)+13*sin(t*.022+row)
        house(t,hill(t,l),l,u(3.2,6.6),u(3,5),u(3.1,4.4))
for x in [-117,-59]:
    z=-354
    y=hill(x,z)
    house(x,y,z,27,6,11,True)
x,z=-84,-372
y=hill(x,z)
for r1,r2,h1,h2,c in [(2.1,1.05,0,29,"683f32"),(1.05,1.35,29,30,"9a644a"),(1.35,1.3,30,31,"43322d")]:
    strip(ring(x,y+h1,z,r1,12),ring(x,y+h2,z,r2,12),c)
# Red masonry, drum and belfry represented only as distant skyline forms.
for x,z,w,h in [(-183,-514,7,10),(-164,-515,4,18)]:
    y=hill(x,z)
    house(x,y,z,w,6,h)
    for r1,r2,b,t,c in [(w*.82,w*.67,3,7,"955e42"),(w*.72,w*.72,7,8,"cdb899"),(w*.71,w*.53,8,11,"306760"),(w*.53,.35,11,12,"48655e"),(.33,.25,12,15,"b09962")]:
        strip(ring(x,y+h+b,z,r1,12),ring(x,y+h+t,z,r2,12),c)
save("Yakhroma")
# Contemporary blue-and-white hall on the panorama. Generic footprint and facade.
for x in (94,134):
    z=-345
    y=hill(x,z)
    for dx in [-19,19]:
        face("b5bfc4",(x+dx,y-4,z-8),(x+dx,y-4,z+8),(x+dx,y+8,z+8),(x+dx,y+8,z-8))
    for lo,hi,c in [(-4,1,"8c9295"),(1,3,"305f8c"),(3,7,"e2e8eb"),(7,8,"264569")]:
        face(c,(x-19,y+lo,z+8),(x+19,y+lo,z+8),(x+19,y+hi,z+8),(x-19,y+hi,z+8))
    for dx in range(-18,19,3):
        face("4a6478",(x+dx-1,y+4,z+8.1),(x+dx+1,y+4,z+8.1),(x+dx+1,y+5.8,z+8.1),(x+dx-1,y+5.8,z+8.1))
    face("d1d9e3",(x-20,y+8,z-9),(x+20,y+8,z-9),(x+20,y+8,z+9),(x-20,y+8,z+9))
# White residential rows seen on the contemporary city panorama.
for x,z,n in [(-209,-451,5),(-152,-460,6),(-73,-482,5)]:
    y=hill(x,z)
    a,b=x-24,x+24
    h=y+n*2.9
    face("aaa9a1",(a,y-5,z),(b,y-5,z),(b,h,z),(a,h,z))
    face("dadfe8",(a,h,z),(b,h,z),(b,h,z-9),(a,h,z-9))
    for t in (a,b):
        face("848783",(t,y-5,z),(t,y-5,z-9),(t,h,z-9),(t,h,z))
    for row in range(n):
        for dx in range(-22,23,3):
            t=x+dx
            r=y+.75+2.9*row
            face("4e575e",(t-.8,r,z+.12),(t+.8,r,z+.12),(t+.8,r+1.5,z+.12),(t-.8,r+1.5,z+.12))
save("Today")
# Curved embankments follow the relief. This is a compressed interpretive view.
def road(offset,dy=0):
    out=[]
    for x in range(-314,315,4):
        z=-136-9*sin((x+87)*.012)
        out.append((x,ground(x,z)+.85+dy,z+offset))
    return out
for a,b,col in [(-6,-3,"8c8a83"),(-3,3,"706455"),(3,6,"9a9287")]:
    strip(road(a,-5 if a==-6 else 0),road(b,-5 if b==6 else 0),col)
for s in (-.77,.77):
    strip(road(s-.14,.13),road(s+.14,.13),"2b2b30")
    strip(road(s-.14,.13),road(s-.14,.22),"96847b")
for i in range(-142,142):
    x=i*.89
    z=-136-9*sin((x+87)*.012)
    y=ground(x,z)+.91
    face("362d26",(x,y,z-1.42),(x+.3,y,z-1.42),(x+.3,y,z+1.42),(x,y,z+1.42))
for i in range(-7,8):
    x=i*29
    z=-136-9*sin((x+87)*.012)+2.4
    y=ground(x,z-2.4)
    strip(ring(x,y,z,.16,5),ring(x,y+7,z,.105,5),"4b4134")
    face("352d2b",(x,6.4+y,z-1),(x,6.4+y,z+1),(x,6.58+y,z+1),(x,6.58+y,z-1))
for side in [-1,1]:
    def bank(offset,dy):
        return [(x,-12.15+dy,-225+offset*side+min(0,x+40)*.07) for x in range(-320,321,5)]
    strip(bank(0,0),bank(34,0),"839eac")
    strip(bank(34,0),bank(39,.95),"7e7973")
    strip(bank(39,.95),bank(45,.95),"b0b6b8")
    strip(bank(45,.95),bank(51,-1),"a6a7a5")
    for i in range(125):
        x=u(-280,280)
        z=-225+u(2,34)*side+min(0,x+40)*.07
        w=u(.3,3)
        face("a5bac6",(x,-12.08,z),(x+w,-12.08,z+1),(x+w*2,-12.08,z-.6))
# Worn snow road under the opposite bank, with parallel tracks.
for a,b,col in [(-2.2,2.2,"999590"),(-1,-.72,"726c69"),(.74,1.02,"726c69")]:
    def road_edge(q):
        return [(x,ground(x,-282-4*cos(x*.02))+2.1+(.09 if abs(q)<1.2 else 0),-282-4*cos(x*.02)+q) for x in range(-318,319,3)]
    strip(road_edge(a),road_edge(b),col)
for x in range(-315,315,3):
    z=-265+min(0,x+40)*.07
    if sin(x*.12)+random.random()<.48: continue
    for j in range(5):
        t=x+u(-2.2,2.2)
        h=u(.45,2.4)
        face(pick(["59615a","5c574a","57483a"]),(t-1,-11.5,z),(t+1,-11.5,z),(t+.5,-11+h,z),(t-.6,-11+h*.8,z))
save("Canal")
# Engraved stone ensemble. Coordinates relative to the pedestal centre.
def slab(w,d,y,bevel=.12,shift=0):
    b=bevel
    return [(x+shift,y,z) for x,z in [(-w+b,d),(w-b,d),(w,d-b),(w,-d+b),(w-b,-d),(-w+b,-d),(-w,-d+b),(-w,d-b),(-w+b,d)]]
for w,d,y,h,c in [(1.74,1.24,-1.7,1.84,"555861"),(1.54,1,.14,.13,"535159"),(1.28,.75,.27,.15,"423e3e"),(1.18,.69,.42,.09,"736966")]:
    a=slab(w,d,y)
    b=slab(w,d,y+h-.025)
    t=slab(w-.028,d-.028,y+h)
    strip(a,b,c)
    strip(b,t,"afa49a")
    face("cdd4db",*t[:-1])
a=slab(1.06,.38,.51)
b=slab(.99,.33,2.38)
strip(a,b,"514b48")
t=slab(.95,.29,2.43)
strip(b,t,"948578")
face("e8edf0",*t[:-1])
for w,d,h,c in [(.905,.396,.8,"baa079"),(.887,.4,.78,"27272b")]:
    face(c,(-w,1.44-h,d),(w,1.44-h,d),(w,1.44+h,d),(-w,1.44+h,d))
for i in range(12):
    x=u(-.78,.78)
    z=u(.47,.63)
    y=.53+u(0,.035)
    face("374133",(x,y,z),(x*.18,y,.61),(x*.18+.02,y,.62),(x+.015,y,z))
    for j in range(4):
        a=ring(x+u(-.025,.025),y,z+u(-.03,.03),.02,6)
        b=ring(x+u(-.03,.03),y+.08,z+u(-.03,.03),u(.026,.046),6)
        strip(a,b,pick(["822b35","b02930","c63437"]))
        face("991625",*b[:-1])
save("Stone")
