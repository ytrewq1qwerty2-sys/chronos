import bpy as b, math as m, os
if not b.app.background:
    raise RuntimeError("Run in a separate Blender background process")
b.ops.wm.read_factory_settings(use_empty=True)
mats=[]
for name,hex in zip(['Travertine','Sandstone','Plinth','Copper','Light','Bronze','Limestone'],['c8bbaa','9d907f','554d47','db9552','ffbd66','463329','efe1cb']):
    mat=b.data.materials.new(name)
    mat.diffuse_color=[(v/255.)**2.2 for v in bytes.fromhex(hex)]+[1.]
    mat.metallic=.28 if name=='Copper' else 0
    mat.roughness=.35 if name=='Copper' else .8
    mat.use_nodes=True
    principled=mat.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value=mat.diffuse_color
    principled.inputs["Roughness"].default_value=mat.roughness
    principled.inputs["Metallic"].default_value=mat.metallic
    mats.append(mat)
vs=[]; fs=[]; ms=[]
pi=m.pi
def rings(rs,i,n=8):
    base=len(vs)
    for j,(r,z) in enumerate(rs):
        for k in range(n):
            a=2*pi*(k+.5)/n
            vs.append((r*m.sin(a),-r*m.cos(a),z))
            if j:
                v=base+j*n+k
                w=base+j*n+(k+1)%n
                fs.append((v-n,w-n,w,v)); ms.append(i)
def panel(a,u,d,z,w,h,i):
    left=len(vs)
    for x,y in [(-w,0),(w,0)]+[(w*m.cos(k*pi/16),h+w*m.sin(k*pi/16)) for k in range(17)]:
        vs.append(((u+x)*m.cos(a)+d*m.sin(a),(u+x)*m.sin(a)-d*m.cos(a),z+y))
    fs.append(tuple(range(left,len(vs))));ms.append(i)
def box(a,u,d,z,w,l,h,i):
    base=len(vs)
    for t in (z,z+h):
        for x,y in [(-w,-l),(w,-l),(w,l),(-w,l)]:
            vs.append(((u+x)*m.cos(a)+(d-y)*m.sin(a),(u+x)*m.sin(a)-(d-y)*m.cos(a),t))
    for f in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:
        fs.append(tuple(base+k for k in f));ms.append(i)
rings([(2.69,0),(2.69,.13),(2.49,.14),(2.49,.26),(2.25,.27),(2.25,.35),(0,.35)],2)
rings([(2.1,.35),(2.1,3.54),(0,3.54)],1)
for j in range(13):
    z=.35+.24*j
    rings([(2.12,z),(2.12,z+.232)],0 if j%4 else 6)
for k in range(8):
    a=pi*k/4
    for side in (-1,1):
        for z,w,h,i in [(.35,.082,2.95,6),(.35,.118,.24,1),(3,.119,.1,1),(3.1,.14,.08,6)]:
            box(a,.68*side,1.957,z,w,.083,h,i)
    front=k%4==0
    z=.36 if front else 1.15
    for j,i in enumerate((6,1,5,4)):
        panel(a,0,1.966+j*.007,z,(.585 if front else .417)-.043*j,2.16-z,i)
    for v in (0,-.213,.213):
        box(a,v,2,z,.015,.022,2.47-z,5)
    for h in (1.42,2.13):
        box(a,0,2,h,.45 if front else .29,.022,.023,5)
rings([(2.13,3.2),(2.24,3.24),(2.24,3.37),(2.3,3.4),(2.3,3.5),(1.6,3.55)],6)
rings([(2.36,3.5),(2.36,3.57),(1.34,4.07)],5)
rings([(1.34,4.04),(1.34,4.16),(1.25,4.16),(1.25,5.48),(1.4,5.60)],6,24)
for k in range(16):
    panel(pi*k/8,0,1.258,4.36,.15,.78,5)
rings([(1.45,5.57),(1.45,5.66)]+[(1.43*m.cos(j*pi/32),5.66+1.23*m.sin(j*pi/32)) for j in range(17)],3,40)
rings([(.14,6.84),(.14,7),(.065,7.12),(0,7.14)],3,16)
box(0,0,0,7,.035,.035,.88,3)
box(0,0,0,7.5,.27,.032,.066,3)
box(0,0,0,7.71,.132,.032,.05,3)
mesh=b.data.meshes.new('Chapel')
mesh.from_pydata(vs,[],fs)
for mat in mats:mesh.materials.append(mat)
for face,i in zip(mesh.polygons,ms):face.material_index=i
ob=b.data.objects.new('Chapel',mesh)
b.context.collection.objects.link(ob)
b.ops.export_scene.gltf(filepath=os.path.abspath('public/world/chapel.glb'),export_format='GLB',export_texcoords=False,export_meshopt_compression_enable=True)
