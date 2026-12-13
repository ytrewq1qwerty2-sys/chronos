"""python tools/valley.py --sample then blender -b -P tools/valley.py."""
import json, math, random, os, sys
from math import sin, cos, pi
from random import uniform as u, choice as pick
from pathlib import Path

folder=Path("Godot/valley")
points=json.loads((folder/"landmarks.json").read_text())
# 32 m cells keep the sampling near the native resolution of GLO-30.
step=32
x0,z0=-2592,-2688
nx,nz=129,105
if "--sample" in sys.argv:
    import numpy as np
    from PIL import Image
    x=np.arange(nx)*step+x0
    z=np.arange(nz)*step+z0
    lat=math.radians(56.301)
    f=1/298.257223563
    e2=f*(2-f)
    w=math.sqrt(1-e2*sin(lat)**2)
    a=6378137
    rows=(57-56.301-np.degrees(x/(a*(1-e2)/w**3)))*3600
    cols=(.499952+np.degrees(z[:,None]/(a*cos(lat)/w)))*2400
    r,c=rows.astype(int),cols.astype(int)
    source=np.asarray(Image.open("output/godot/terrain.tif"))
    near=source[r,c]*(1-rows+r)+source[r+1,c]*(rows-r)
    far=source[r,c+1]*(1-rows+r)+source[r+1,c+1]*(rows-r)
    h=near*(1-cols+c)+far*(cols-c)
    assert h.shape==(nz,nx) and np.isfinite(h).all()
    assert abs(h[-z0//step,-x0//step]-187.645)<.002
    print("GLO-30", h.shape,h.min(),h.max(),h[-z0//step,-x0//step])
    (folder/"relief.json").write_text(json.dumps((h-187.645).ravel().round(3).tolist(),separators=(",",":"))+"\n")
    sys.exit()

import bpy
random.seed(1941)
bpy.ops.wm.read_factory_settings(use_empty=True)
dem=json.loads((folder/"relief.json").read_text())
def ground(x,z):
    a=min(max((x-x0)/step,0),nx-1.0001)
    b=min(max((z-z0)/step,0),nz-1.0001)
    i=int(a)+nx*int(b)
    def row(j): return dem[j]*(1-a%1)+dem[j+1]*(a%1)
    return row(i)*(1-b%1)+row(i+nx)*(b%1)
def line(name,x):
    seq=points[name]
    for (a,b),(c,d) in zip(seq,seq[1:]):
        if x<=c: return b+max(0,(x-a)/(c-a))*(d-b)
    return seq[-1][1]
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
    if name=="Valley":
        for f in mesh.polygons: f.use_smooth=True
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
# Keep the village mesh in the central square. The short skirts under the seam
# conceal sub-cell differences between its 5 m interpolation and the 32 m grid.
for j in range(nz):
    z=z0+j*step
    for i in range(nx):
        x=x0+i*step
        y=ground(x,z)
        if max(abs(x),abs(z))==320:y-=1
        if -2010<x<1210 and abs(z-line("canal",x))<85:
            y=min(y,-58.8)
        verts.append((x,-z,y))
        # Mottled snow, wooded slopes and a darker floodplain.
        a=min(1,max(0,(y+59)/12))
        value=round(154+32*a+8*sin(x*.023)*cos(z*.014)+u(-5,5))
        colors.append((value-7,value+3,value+15))
        if i and j and not (-320<x<=320 and -320<z<=320):
            k=j*nx+i
            faces.append((k-nx-1,k-1,k,k-nx))
for side in [-320,320]:
    for axis in (0,1):
        a=[]
        for t in range(-320,321,32):
            x,z=(side,t) if axis else (t,side)
            a.append((x,ground(x,z)+3,z))
        strip(a,[(x,y-8,z) for x,y,z in a],"b1bfcb")
save("Valley")
# Restrict illustrative roofs to the mapped settlement bands. Individual yards unknown.
features=json.loads(Path("research/cartography/1941.geojson").read_text())["features"]
occupied=[]
for feature in features:
    if "ось застройки" not in feature["properties"]["name"]: continue
    axis=[((lat-56.301)*111350,(lon-37.499952)*61900) for lon,lat in feature["geometry"]["coordinates"]]
    town=feature["properties"]["name"].startswith("Яхрома")
    for (a,b),(c,d) in zip(axis,axis[1:]):
        for i in range(round(math.hypot(c-a,d-b)/(7 if town else 16))):
            t=random.random()
            x=a+(c-a)*t
            z=b+(d-b)*t+pick([-1,1])*u(24,184 if town else 61)
            if max(abs(x),abs(z))<335 or abs(x+1270)<165 and abs(z+1000)<130:continue
            if any((x-q)**2+(z-r)**2<21**2 for q,r in occupied):continue
            occupied.append((x,z))
            house(x,ground(x,z)-.35,z,u(3.2,6.6),u(3,5),u(3.1,4.4))
save("Roofs")
# The textile works are an area reference. Building outlines are interpretive.
mx,mz=points["mill"]
for dx,dz in [(-60,0),(0,0),(60,0),(-60,-32),(0,-32),(60,-32)]:
    x,z=mx+dx,mz+dz
    house(x,ground(x,z)-.6,z,29.8,10,12,True)
x,z=mx-24,mz-60
y=ground(x,z)
for r1,r2,h1,h2,c in [(2.1,1.05,0,29,"683f32"),(1.05,1.35,29,30,"9a644a"),(1.35,1.3,30,31,"43322d")]:
    strip(ring(x,y+h1,z,r1,12),ring(x,y+h2,z,r2,12),c)
# Orthogonal height and plan axes remain in metres.
for kind in ["church","ascension"]:
    cx,cz=points[kind]
    for dx,dz,w,h in [(0,0,10,15),(3,-32,5,23)] if kind=="church" else [(0,0,6,9),(0,-14,3,14)]:
        x,z=cx+dx,cz+dz
        y=ground(x,z)
        house(x,y,z,w,6,h)
        for r1,r2,b,t,c in [(w*.82,w*.67,3,7,"955e42"),(w*.72,w*.72,7,8,"cdb899"),(w*.71,w*.53,8,11,"306760"),(w*.53,.35,11,12,"48655e"),(.33,.25,12,15,"b09962")]:
            strip(ring(x,y+h+b,z,r1,12),ring(x,y+h+t,z,r2,12),c)
save("Yakhroma")
# Contemporary blue-and-white hall on the panorama. Generic footprint and facade.
for x in (-612,-660):
    z=-850
    y=ground(x,z)
    for dx in [-19,19]:
        face("b5bfc4",(x+dx,y-4,z-8),(x+dx,y-4,z+8),(x+dx,y+8,z+8),(x+dx,y+8,z-8))
    for lo,hi,c in [(-4,1,"8c9295"),(1,3,"305f8c"),(3,7,"e2e8eb"),(7,8,"264569")]:
        face(c,(x-19,y+lo,z+8),(x+19,y+lo,z+8),(x+19,y+hi,z+8),(x-19,y+hi,z+8))
    for dx in range(-18,19,3):
        face("4a6478",(x+dx-1,y+4,z+8.1),(x+dx+1,y+4,z+8.1),(x+dx+1,y+5.8,z+8.1),(x+dx-1,y+5.8,z+8.1))
    face("d1d9e3",(x-20,y+8,z-9),(x+20,y+8,z-9),(x+20,y+8,z+9),(x-20,y+8,z+9))
# White residential rows seen on the contemporary city panorama.
for x,z,n in [(-1920,-1185,5),(-1850,-1175,6),(-2000,-1190,5)]:
    y=ground(x,z)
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
# Simplified historical landscape corridors only, without operational features.
xs=range(-1940,1150,14)
def road(offset,dy=0):
    return [(x,ground(x,line("rail",x))+1.4+dy,line("rail",x)+offset) for x in xs]
for a,b,col in [(-6,-3,"8c8a83"),(-3,3,"706455"),(3,6,"9a9287")]:
    strip(road(a,-6 if a==-6 else 0),road(b,-6 if b==6 else 0),col)
for s in (-.77,.77):
    strip(road(s-.17,.13),road(s+.17,.13),"2b2b30")
for x in range(-1800,1150,39):
    z=line("rail",x)
    y=ground(x,z)
    strip(ring(x,y-2,z+2,.16,5),ring(x,y+7,z+2,.105,5),"4b4134")
    face("352d2b",(x,6.4+y,z+1),(x,6.4+y,z+3),(x,6.58+y,z+3),(x,6.58+y,z+1))
def bank(offset,dy):
    return [(x,-57.2+dy,line("canal",x)+offset) for x in xs]
for side in [-1,1]:
    strip(bank(0,0),bank(40*side,0),"7796ac")
    strip(bank(40*side,0),bank(46*side,1.25),"776c61")
    strip(bank(46*side,1.25),bank(52*side,1.25),"b0b6b8")
    strip(bank(52*side,1.25),bank(96*side,-4),"a6a7a5")
    for i in range(160):
        x=u(-1700,1100)
        z=line("canal",x)+u(2,34)*side
        w=u(.3,3)
        face("a5bac6",(x,-57.07,z),(x+w,-57.07,z+1),(x+w*2,-57.07,z-.6))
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
