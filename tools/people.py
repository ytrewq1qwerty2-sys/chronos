"""Blender background script. Winter outerwear, footwear, articulated figures and firewood sled."""
import bpy
import math
from math import sin, cos, pi
import random
from pathlib import Path
from mathutils import Vector

dest = Path("Godot/people").resolve()
rng = random.Random(1601)


def begin():
    global vertices, faces, colors, groups
    bpy.ops.wm.read_factory_settings(use_empty=True)
    vertices, faces, colors, groups = [], [], [], {}


def vert(co, color, tone, bone):
    if bone:
        groups.setdefault(bone, []).append(len(vertices))
    vertices.append(co)
    colors.append(tuple(((c / 255.)**2.2)*tone for c in bytes.fromhex(color)) + (1.,))


def loft(b, col, profile, n=20, wrinkle=0):
    # Horizontal sections: elevation, half breadth/depth, centre x,y, ambient tint.
    start = len(vertices)
    for i, row in enumerate(profile):
        z, w, d, x, y, tone = (*row, *[0, 0, 1][len(row)-3:])
        for j in range(n):
            a = j * 2 * pi / n
            pleat = sin(11*a + z*6)*.52 + .22*sin(a*7-z*27) + .25*sin(91*z + a*3)
            r = 1 + wrinkle*pleat
            vert((x+w*r*cos(a), y+d*r*sin(a), z), col,
                 tone*(1+pleat*wrinkle*3)*rng.uniform(.91, 1.07), b)
            if i:
                u = start+i*n+j
                v = start+i*n+(j+1)%n
                faces.append((u-n, v-n, v, u))
    faces.append(tuple(reversed(range(start,start+n))))
    faces.append(tuple(range(len(vertices)-n, len(vertices))))


def cord(b, col, path, r, n=7):
    start = len(vertices)
    pts = list(map(Vector,path))
    for i, p in enumerate(pts):
        d = (pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        a = d.cross(Vector((0,0,1)) if abs(d.z)<.88 else Vector((1,0,0))).normalized()
        side = d.cross(a)
        for j in range(n):
            phi = j * 2 * pi / n
            vert(tuple(p+r*(a*cos(phi)+side*sin(phi))),col,rng.uniform(.8,1.1),b)
            if i:
                k = start+i*n+j
                q = start+i*n+(j+1)%n
                faces.append((k-n,q-n,q,k))
    faces.extend((tuple(reversed(range(start,start+n))),tuple(range(len(vertices)-n, len(vertices)))))


def write(name, bones):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    colorset = mesh.color_attributes.new(name="Color",type='BYTE_COLOR',domain='POINT')
    for p,c in zip(colorset.data,colors):
        p.color = c
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    for poly in mesh.polygons:
        poly.use_smooth = len(poly.vertices) == 4
    if bones:
        arm = bpy.data.armatures.new("Body")
        rig = bpy.data.objects.new("Rig",arm)
        bpy.context.collection.objects.link(rig)
        bpy.context.view_layer.objects.active = rig
        bpy.ops.object.mode_set(mode='EDIT')
        for key,(parent,x,z) in bones.items():
            joint=arm.edit_bones.new(key)
            joint.head = (x,0,z)
            joint.tail = (x,0,z+.1)
            if parent:
                joint.parent=arm.edit_bones[parent]
        bpy.ops.object.mode_set(mode='OBJECT')
        obj.parent=rig
        obj.modifiers.new("Clothes","ARMATURE").object=rig
        for key,ids in groups.items():
            obj.vertex_groups.new(name=key).add(ids,1.,'REPLACE')
    bpy.ops.export_scene.gltf(filepath=str(dest/(name+'.glb')),export_format='GLB',
        export_vertex_color='ACTIVE', export_all_vertex_colors=True, export_materials='NONE',
        export_animations=False, export_skins=True)


def villager(name, fabric, wool, lining):
    begin()
    man = name == 'Woodsman'
    child = name == 'Daughter'
    bones={'Pelvis':(None,0,.91),'Chest':('Pelvis',0,1.05),'Head':('Chest',0,1.47)}
    body = 'Chest'
    head = 'Head'
    shoulder = .235 if man else .214
    hem = .69 if man else (.45 if child else .355)
    # Double-breasted wool coat, overlapping front panel, welt and piping.
    profile=[(hem,.267,.202,0,0,.51),(hem+.017,.268,.204),(hem+.045,.263,.20),
             (.735,.241,.177),(.79,.232,.17),(.9,.219,.166),(1.01,.188,.139),
             (1.052,.191,.136,0,0,.52),(1.087,.195,.143),(1.15,.202,.149),
             (1.22,.222,.16),(1.32,.236,.166),(1.38,.228,.151),
             (1.423,.196,.134),(1.454,.122,.11,0,0,.48)]
    loft(body,fabric,profile,36,.054)
    cord(body,lining,[(.063,-row[2]*.986,row[0]) for row in profile],.004)
    for x in [-.058,.055]:
        for z in [1.13,1.225,1.32,.96,.87,.78]:
            d=.145+abs(z-1.08)*.083
            cord(body,'33271d',[(x,-d+.012,z),(x,-d-.008,z)],.013,10)
    loft(body,'503b2a' if man else lining,[(1.017,.196,.15),(1.025,.201,.154),(1.067,.202,.15),(1.071,.198,.145)],32)
    cord(body,'a49670',[(-.03,-.155,1.025),(.03,-.155,1.025),(.03,-.155,1.064),(-.03,-.155,1.064),(-.03,-.155,1.025)],.004)
    for sign, side in [(-1,'L'),(1,'R')]:
        x = sign*.103
        thigh,knee,foot = ['Thigh'+side,'Knee'+side,'Foot'+side]
        arm,wrist = 'Arm'+side, 'Elbow'+side
        bones[thigh]=('Pelvis',x,.898)
        bones[knee]=(thigh,x,.493)
        bones[foot]=(knee,x,.113)
        bones[arm]=(body,shoulder*sign,1.367)
        bones[wrist]=(arm,sign*(shoulder+.052),1.079)
        for b,profile_leg in [(thigh,[(.438,.069),(.474,.081),(.52,.087),(.55,.078),(.575,.09),(.617,.082),(.735,.102),(.85,.109),(.92,.087)]),
                              (knee,[(.265,.064),(.364,.071),(.39,.074),(.413,.087),(.445,.079),(.50,.084),(.547,.077)])]:
            loft(b,'3b3935',[(z,r,r*1.12,x,0) for z,r in profile_leg],16,.06)
        boot='423b34' if man else '554c41'
        loft(knee,boot,[(z,w,d,x,y) for z,w,d,y in [(.063,.06,.077,0),(.14,.059,.073,.003),(.19,.064,.076,.007),(.27,.071,.085,0),(.372,.082,.09,0),(.38,.083,.093,0),(.39,.078,.09,0)]],20,.028)
        loft(foot,boot,[(z,w,d,x,y) for z,w,d,y in [(.012,.065,.139,-.055),(.036,.073,.145,-.057),(.063,.074,.143,-.06),(.081,.069,.132,-.058),(.108,.065,.103,-.026),(.14,.058,.071,-.001)]],20)
        loft(foot,'231e1a',[(.004,.074,.148,x,-.059),(.027,.075,.15,x,-.059)],20)
        cord(body,lining,[(sign*.122,-.153,.8),(sign*.184,-.093,.912)],.009)
        for b, sections in [(arm,[(1.014,.06,.06),(1.072,.075,.055),(1.15,.074,.05),(1.18,.081,.041),(1.255,.084,.033),(1.337,.092,.008),(1.385,.084,-.01),(1.421,.054,-.032),(1.439,.019,-.056)]),
                            (wrist,[(.817,.063,.071),(.84,.068,.071),(.897,.069,.069),(.973,.078,.064),(1.014,.068,.063),(1.053,.081,.063),(1.086,.072,.054),(1.124,.043,.053)])]:
            loft(b,fabric,[(z,r,r*1.12,sign*(shoulder+offset),0) for z,r,offset in sections],20,.059)
        q=sign*(shoulder+.073)
        loft(wrist,lining,[(.808,.065,.071,q,0),(.816,.073,.079,q,0),(.858,.074,.078,q,0),(.865,.065,.073,q,0)],20,.05)
        loft(wrist,'584b3c',[(z,w,d,q,y) for z,w,d,y in [(.646,.014,.025,-.019),(.667,.035,.048,-.018),(.715,.044,.058,-.01),(.782,.039,.05,0),(.826,.043,.05,0)]],14,.04)
        cord(wrist,'584b3c',[(q,-.03,.76),(q-.032*sign,-.063,.732),(q-.034*sign,-.07,.695)],.019)
    loft(body,lining,[(1.295,.123,.16,0,-.011),(1.359,.169,.181),(1.399,.189,.169),(1.453,.168,.141),(1.518,.14,.121)],32,.091)
    # A scarf over the mouth, brow ridge, cheeks and bridge of the nose.
    skin='c3896c' if man else 'd39a82'
    loft(head,skin,[(1.49,.045,.055),(1.515,.064,.078,0,-.02),(1.558,.078,.089,0,-.014),(1.586,.084,.102,0,-.006),(1.611,.082,.094,0,-.006,.82),(1.626,.085,.108,0,-.002),(1.652,.084,.103),(1.707,.065,.081),(1.73,.03,.048)],28)
    loft(head,'bd8069',[(1.566,.013,.012,0,-.111),(1.573,.018,.021,0,-.113),(1.584,.014,.019,0,-.114),(1.617,.009,.012,0,-.103)],14)
    for s in [-1,1]:
        cord(head,'563b29',[(.011*s,-.109,1.616),(.034*s,-.106,1.623),(.057*s,-.089,1.619)],.005)
        cord(head,'382221',[(.017*s,-.101,1.6),(.035*s,-.098,1.604),(.054*s,-.083,1.604)],.0037)
    loft(head,wool,[(1.383,.113,.132,0,-.026),(1.423,.15,.167,0,-.013),(1.453,.125,.154,0,-.024),(1.488,.133,.154,0,-.012),(1.51,.114,.139,0,-.013),(1.547,.111,.14,0,-.011),(1.564,.098,.124,0,-.01)],36,.041)
    if man:
        loft(head,'52483a',[(1.633,.107,.137),(1.676,.123,.143),(1.723,.118,.139),(1.759,.103,.119),(1.771,.061,.084)],28,.038)
        loft(head,'3a3129',[(1.636,.094,.035,0,-.108),(1.644,.11,.046,0,-.101),(1.71,.105,.04,0,-.109),(1.727,.087,.039,0,-.107)],26,.086)
        for s in [-1,1]:
            loft(head,'41382c',[(1.476,.023,.039,.091*s,0),(1.509,.031,.067,.095*s,0),(1.613,.034,.094,.094*s,0),(1.687,.032,.104,.09*s,.014)],20,.089)
    else:
        for i,col in enumerate((wool,lining,wool)):
            loft(head,col,[(1.061+.026*i,.038,.014,.102,-.167),(1.176,.043,.012,.08,-.167),(1.32,.041,.018,.064,-.18),(1.452,.06,.023,.038,-.163)],16,.035)
        # Open-front kerchief covering hair, wrapping behind the neck.
        for j in range(3):
            loop = [(.128*cos(a),-.069+j*.034,1.595+.15*sin(a)) for a in [i*pi/20 for i in range(-5,26)]]
            cord(head,wool,loop,.047)
        cord(head,lining,[(.112*cos(i*pi/20),-.112,1.596+.136*sin(i*pi/20)) for i in range(-5,26)],.008)
        loft(head,wool,[(1.506,.112,.067,0,.053),(1.584,.119,.078,0,.052),(1.684,.117,.102,0,.031),(1.747,.086,.093,0,.014),(1.766,.054,.072)],24,.059)
    write(name,bones)


villager('Woodsman','76624b','4c443c','372e24')
villager('Neighbor','41494c','a17a5e','342a26')
villager('Daughter','754439','d8c8a9','665145')

begin()
for s in [-1,1]:
    x = s*.23
    cord(None,'795333',[(x,.65,.028),(x,-.48,.028),(x,-.57,.046),(x,-.61,.096),(x,-.61,.172),(x,-.55,.218),(x,-.45,.223)],.028)
    for y in [-.39,.38]:
        cord(None,'8f693e',[(x,y,.04),(x,y,.238)],.027)

for i in range(-4,5):
    cord(None,'937048',[(i*.06,-.48,.219),(i*.06,.53,.219)],.038,6)
for i in range(4):
    for j in range(4-i):
        x=(j-(3-i)*.5)*.136
        h=.32+i*.122
        y=rng.uniform(-.07,.07)
        cord(None,'493629',[(x,y-.45,h),(x+.015,0,h),(x,y+.46,h)],.074,11)
        cord(None,'ad8150',[(x,y-.451,h),(x,y+.461,h)],.061,11)
        cord(None,'91643a',[(x,y-.452,h),(x,y+.462,h)],.034,11)
        for angle in [-.62, .45, .81]:
            cord(None,'362b25',[(x+.07*sin(angle),y-.41,h+.07*cos(angle)),(x+.009+.07*sin(angle),y+.39,h+.07*cos(angle))],.006,5)
for y in [-.29,.29]:
    cord(None,'9d8558',[(-.23,y,.223),(-.28,y,.375),(-.06,y,.75),(.065,y,.75),(.28,y,.375),(.23,y,.223)],.008)
write("Sled",{})
