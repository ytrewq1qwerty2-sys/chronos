"""Generate winter foliage maps with Python, then build and round-trip the GLBs in headless Blender."""
from pathlib import Path
from math import cos, sin, pi, tau
from random import Random
import sys

out = Path(__file__).resolve().parents[1] / 'Godot/art/trees'
out.mkdir(parents=True, exist_ok=True)
bark, foliage = 'WinterBark', 'WinterFoliage'


def textures():
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter

    rng = np.random.default_rng(1941)
    pick = Random(1941)
    r = pick.uniform

    def noise(w, h):
        return np.array(Image.fromarray(rng.random((h, w), dtype=np.float32)).resize(
            (256, 512), Image.Resampling.BICUBIC)) - .5

    def normal(name, height, strength):
        dy, dx = np.gradient(height.astype(float))
        n = np.stack((-dx * strength, dy * strength, np.ones_like(dx)), axis=2)
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        rgb = np.rint(31.5 * (1 + n)) * 4
        Image.fromarray(rgb.astype('uint8')).save(out / (name + '_Normal.png'), optimize=True)

    # Narrow longitudinal fissures in conifer bark, transverse scars on pale birch.
    y, x = np.mgrid[:512, :256]
    grain = noise(220, 460)
    warp = noise(18, 12) * 8 + noise(47, 64) * 3 + grain * 1.2
    rings = np.abs(np.sin((x + warp) * .49))
    dark = .48 + rings * .39 + noise(33, 38) * .4 + grain * .42 + noise(87, 120) * .32
    birch = .92 + grain * .1 + noise(6, 8) * .14 + noise(13, 175) * .13
    scars = noise(23, 340) + noise(10, 89) * .59
    scars += np.clip((y - 390 + noise(18, 5) * 85) / 175, 0, .6)
    birch -= np.clip((scars - .39) * 5, 0, .77)
    rgba = np.concatenate((dark[...,None] * [114, 94, 72], birch[...,None] * [216, 205, 188]), axis=1)
    Image.fromarray(np.uint8(rgba.clip(0,255))).save(out / (bark + '_BaseColor.png'), optimize=True)
    normal(bark, np.concatenate((dark, birch * .6), axis=1), 2.2)

    def step(p, a, length):
        return p[0] + sin(a) * length, p[1] - cos(a) * length

    def shade(rgb, f):
        return tuple(min(255, int(c*f)) for c in rgb)

    atlas = Image.new('RGBA', (1024, 1024))
    for tile in range(4):
        layer = Image.new('RGBA', (1024, 1024))
        draw = ImageDraw.Draw(layer)

        def shoot(start, angle, length, depth, light):
            # Progressively smaller side branches and upward curling tips.
            pts = [start]
            turn = r(-.25, .25)
            for i in range(5):
                pts.append(step(pts[-1], angle + turn * i / 4, length / 5))
                width = (4, 7, 11, 18)[depth] * (1 - i * .12)
                draw.line(pts[-2:], shade((82,65,49), light), max(1, round(width)))
                if tile == 2 and depth and r(0,1) < .57:
                    draw.line([(a-2,b-2) for a,b in pts[-2:]], (184,192,201), 2)
            if depth:
                count = (0,5,8,15)[depth] if tile != 2 else (0,4,5,9)[depth]
                for i in range(count):
                    f = (i + r(.35,.8)) / count
                    scale = (.59 - .43*f) * r(.73,1.05)
                    side = (-1 if i%2 else 1) * r(.51,1.12)
                    if tile == 2:
                        side *= .71
                    shoot(pts[int(f*5)+1], angle + side, length*scale, depth-1,
                          light * r(.81,1.21) + .03*f)
            elif tile != 2:
                for _ in range(23):
                    a = angle + r(-1.3,1.3)
                    p = step(start,angle,length*r(.03,1))
                    draw.line([p,step(p,a,r(16,42))],shade((57,80,68),light*r(.68,1.54)),pick.randint(2,5))
                if r(0,1) < (.63 if tile == 0 else .19):
                    center = step(start,angle,length*.56)
                    # Partially overlapping lobes. Blue undersides describe snow depth.
                    for j in range(6):
                        cx = center[0] + r(-22,22)
                        cy = center[1] + r(-11,11)
                        rx, ry = r(12,32), r(8,24)
                        draw.ellipse((cx-rx,cy-ry,cx+rx,cy+ry),shade((127,147,164),r(.85,1.1)))
                        draw.ellipse((cx-rx,cy-ry-5,cx+rx,cy+ry*.45),shade((209,221,231),r(.85,1.1)))
            else:
                draw.ellipse((pts[-1][0]-2,pts[-1][1]-4,pts[-1][0]+2,pts[-1][1]+3),(68,47,36))

        if tile < 3:
            shoot((512,1018),.025,800,3,.93)
            if tile < 2:
                for direction in [-1,1]:
                    shoot((512,988),.64*direction,475,2,.81)
        else:
            for i in range(110):
                x0 = r(260,764)
                height = r(230,855)
                bend = r(-242,242)
                base = (x0,1020)
                color = pick.choice([(169,131,82),(199,162,100),(132,100,61),(205,183,146)])
                for n in range(1,12):
                    t = n/11
                    tip = (x0+bend*t*t,1020-height*t+abs(bend)*.58*t*t*t)
                    draw.line([base,tip],shade(color,.45+t*.66),13-n)
                    base = tip
                if i%6 == 0:
                    for j in range(15):
                        sprout = step(base,bend/230,j*6)
                        draw.line([sprout,step(sprout,bend/230+r(-.6,.6),r(15,35))],
                                  shade(color,r(.8,1.2)),6)
        atlas.paste(layer.resize((496,496), Image.Resampling.LANCZOS), (tile%2*512+8, tile//2*512+8))

    # Quantise only the colour atlas. Mipmaps retain the antialiased alpha edge.
    atlas.quantize(colors=256, method=Image.Quantize.FASTOCTREE).save(out/(foliage+'_BaseColor.png'))
    height = np.array(atlas.convert('L').filter(ImageFilter.GaussianBlur(1.5))) / 255.
    normal(foliage,height,1.5)


if 'bpy' not in sys.modules:
    textures()
    raise SystemExit

import bpy
from mathutils import Vector, Quaternion

if not bpy.app.background:
    raise RuntimeError('Run in an isolated background Blender process.')
up = Vector((0,0,1))
origin = Vector((0,0,0))


def radial(angle):
    return Vector((cos(angle),sin(angle),0))


class Model:
    def __init__(self, low):
        self.low = low
        self.vertices, self.faces, self.uv, self.slots = [], [], [], []

    def grid(self, u_steps, v_steps, slot, sample):
        start = len(self.vertices)
        for j in range(v_steps+1):
            for i in range(u_steps+1):
                position, uv = sample(i/u_steps, j/v_steps)
                self.vertices.append(position)
                self.uv.append(uv)
                if i and j:
                    d = start+j*(u_steps+1)+i
                    a = d-u_steps-2
                    self.faces.append((a,a+1,d,d-1))
                    self.slots.append(slot)

    def tube(self, path, radii, sides, white=False):
        tangent = (path[-1]-path[0]).normalized()
        axis = tangent.orthogonal().normalized()
        def sample(u,v):
            i = round(v*(len(path)-1))
            direction = (path[min(len(path)-1,i+1)]-path[max(0,i-1)]).normalized()
            a = direction.cross(axis).normalized()
            b = direction.cross(a)
            radius = radii[i]*(1+.055*sin(18.85*u+2*v))
            p = path[i] + radius*(a*cos(tau*u)+b*sin(tau*u))
            return p, (.5*white+.006+.488*u,.004+.992*v)
        self.grid(sides,len(path)-1,0,sample)

    def spray(self, base, tip, width, tile, roll, sag=0):
        stem = tip-base
        direction = stem.normalized()
        side = direction.cross(up)
        if side.length < .001:
            side = Vector((1,0,0))
        side = Quaternion(direction,roll) @ side.normalized()
        def sample(u,v):
            edge = (u-.5)*width
            p = base + v*stem + side*edge*(1-.18*v)
            p.z -= sin(pi*v)*sag + abs(edge)*.19*(.15+.85*v)
            return p, (.5*(tile%2)+.007+.486*u, .5*(1-tile//2)+.007+.486*v)
        self.grid(1 if self.low else 2,1 if self.low else 2,1,sample)

    def finish(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        assert not mesh.validate(), name
        obj = bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(obj)
        used = sorted(set(self.slots))
        for index in used:
            mesh.materials.append(bpy.data.materials[(bark,foliage)[index]])
        layer = mesh.uv_layers.new(name='UVMap')
        for face, slot in zip(mesh.polygons,self.slots):
            face.material_index = used.index(slot)
            face.use_smooth = True
            for index in face.loop_indices:
                layer.data[index].uv = self.uv[mesh.loops[index].vertex_index]
        mesh.update()
        return obj


def spruce(tree):
    r = Random(805).uniform
    low = tree.low
    def trunk(t):
        return Vector((.21*t*t,.047*sin(8*t),11.7*t))
    ts = [i/16 for i in range(17)]
    tree.tube([trunk(t) for t in ts],[.012+.186*(1-t)+.073*(1-t)**20 for t in ts],6 if low else 12)
    for tier in range(17):
        for j in range(7):
            t = (tier+r(-.18,.18))/19.3+.115
            a = tier*2.39 + j*tau/7+r(-.17,.17)
            root = trunk(t)
            radius = (.14+2.55*(1-t)**.81)*r(.74,1.12)
            lift = .51 - (1-t)*r(.61,1.08)
            def branch(f):
                return root + radial(a+.14*sin(f*pi))*radius*f + up*(lift*f-.27*radius*sin(pi*f))
            if low and j in [2,5]:
                continue
            if not low and t<.86:
                tree.tube([branch(f) for f in [0,.28,.59,.9]],[.031,.023,.014,.004],4)
            tree.spray(root,branch(1),radius*(1.17 if low else .95),int(j%3==0),.57*sin(a),.21*radius)
            for k, side in enumerate((-1,1)):
                if low and k:
                    continue
                start = branch(.24+.09*k)
                tip = start + radial(a+side*.58)*radius*.66+up*(lift*.44-.18)
                tree.spray(start,tip,radius*.68,(j+k+tier)%2,side*1.04,.061*radius)
    for j in range(5):
        tree.spray(trunk(.91),trunk(1)+radial(j*1.3)*.26,.62,j%2,j*1.3)


def birch(tree):
    r = Random(1941).uniform
    low = tree.low
    def trunk(t):
        return Vector((.86*t*t+.115*sin(10*t),.41*t*t-.08*sin(7*t),10.75*t))
    ts = [i/18 for i in range(19)]
    tree.tube([trunk(t) for t in ts],[.012+.159*(1-t)+.071*(1-t)**23 for t in ts],7 if low else 12,True)
    for j in range(29):
        t = .237 + j*.025 + r(-.009,.009)
        a = j*2.4+r(-.26,.26)
        base = trunk(t)
        radius = (2.92-2.27*t)*r(.71,1.25)
        rise = min(3.12,(1.025-t)*8.6)*r(.67,1.16)
        def limb(f):
            return base+radius*f*radial(a+.12*sin(6*f))+up*(rise*f+.18*sin(pi*f))
        tree.tube([limb(f) for f in (0,.29,.61,.82,1)],[.061*(1-t)+.012,.037,.021,.011,.003],3 if low else 5,j<14)
        for k in range(4):
            f = .27+.207*k
            side = (-1)**k
            axis = radial(a + side*r(.47,1.24))
            start = limb(f)
            end = start + axis*radius*r(.2,.52) + up*r(.32,.89)
            pendant = end + axis*r(.18,.58) - up*r(.36,1.19)
            if low and k%2:
                continue
            if not low:
                tree.tube([start,start.lerp(end,.48)+up*.11,end],[.016,.009,.002],3)
            tree.spray(start, end+axis*.35+up*.22,1.18,2,side*.56)
            tree.spray(end,pendant,.83,2,a+.45*k)
    for i in range(8):
        tree.spray(trunk(.95),trunk(1)+radial(i*.8)*.48+up*.42,.92,2,i*.81)


def shrub(tree):
    r = Random(119).uniform
    for i in range(15):
        a = i*2.399
        base = radial(a)*r(.02,.18)
        tip = radial(a)*r(.35,.99)+up*r(.65,1.58)
        mid = base.lerp(tip,.43)+radial(a+.86)*.17
        tree.tube([base,mid,tip],[.019,.011,.002],3 if tree.low else 5)
        tree.spray(mid,tip+up*.12,.91,2,a)
        if not tree.low:
            tree.spray(mid,mid+radial(a+1.12)*.49+up*.47,.7,2,-a)


def grass(tree):
    r = Random(918).uniform
    for i in range(3 if tree.low else 8):
        a = i*2.399
        base = radial(a)*r(.01,.17)
        tree.spray(base,base+up*r(.27,.53)+radial(a)*.078,.48,3,a)


def clean():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.context.scene.unit_settings.scale_length = 1


def export(name, generate):
    clean()
    for slot in (bark,foliage):
        bpy.data.materials.new(slot)
    metrics = {}
    for lod in (0,1):
        m = Model(lod==1)
        generate(m)
        obj = m.finish(f'{name}_LOD{lod}')
        metrics[obj.name] = (obj.dimensions.z,2*len(m.faces))
    path = str(out/(name+'.glb'))
    # Materials retain shared slot names. Separate maps avoid embedding local absolute file paths.
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',export_yup=True,export_animations=False,
                               export_image_format='NONE',export_texcoords=True)
    clean()
    bpy.ops.import_scene.gltf(filepath=path,merge_vertices=True)
    bpy.context.view_layer.update()
    assert set(metrics) == set(bpy.data.objects.keys())
    for obj in bpy.context.scene.objects:
        height, triangles = metrics[obj.name]
        assert abs(obj.dimensions.z-height)<.001, (obj.name,obj.dimensions.z,height)
        assert len(obj.data.polygons)==triangles and len(obj.data.uv_layers)==1
        assert obj.location.length<.0001
        assert set(obj.data.materials.keys()) == ({foliage} if generate == grass else {bark,foliage})
        print('VERIFIED',obj.name,round(height,3),'m',triangles,'tris')


species = {'WinterSpruce':spruce,'WinterBirch':birch,'WinterShrub':shrub,'WinterGrass':grass}
for name, generate in species.items():
    export(name,generate)

if '--preview' in sys.argv:
    clean()
    scene = bpy.context.scene
    mats = {}
    for name in (bark,foliage):
        material = bpy.data.materials.new(name)
        mats[name] = material
        material.use_nodes = True
        nodes = material.node_tree.nodes
        connect = material.node_tree.links.new
        bsdf = nodes.get('Principled BSDF')
        color = nodes.new('ShaderNodeTexImage')
        color.image = bpy.data.images.load(str(out/(name+'_BaseColor.png')))
        connect(color.outputs['Color'],bsdf.inputs['Base Color'])
        if name == foliage:
            cutoff = nodes.new('ShaderNodeMath')
            cutoff.operation = 'GREATER_THAN'
            cutoff.inputs[1].default_value = .43
            connect(color.outputs['Alpha'],cutoff.inputs[0])
            connect(cutoff.outputs[0],bsdf.inputs['Alpha'])
        relief = nodes.new('ShaderNodeTexImage')
        relief.image = bpy.data.images.load(str(out/(name+'_Normal.png')))
        relief.image.colorspace_settings.name = 'Non-Color'
        normal = nodes.new('ShaderNodeNormalMap')
        normal.inputs['Strength'].default_value = .61
        connect(relief.outputs['Color'],normal.inputs['Color'])
        connect(normal.outputs['Normal'],bsdf.inputs['Normal'])
    for name,x in zip(species,[-3.1,3.2,0,1.6]):
        bpy.ops.import_scene.gltf(filepath=str(out/(name+'.glb')))
        obj = bpy.data.objects[name+'_LOD0']
        bpy.data.objects[name+'_LOD1'].hide_render = True
        obj.location = (x, -2 if abs(x)<2 else 0, 0)
        for slot in obj.material_slots:
            slot.material = mats[slot.name.split('.')[0]]
    bpy.ops.mesh.primitive_plane_add(size=200)
    scene.world = bpy.data.worlds.new('Overcast')
    scene.world.color = (.5,.61,.8)
    bpy.ops.object.light_add(type='SUN',rotation=(.6,-.65,-.18))
    bpy.context.object.data.energy = 2.2
    bpy.ops.object.camera_add(location=(0,-24,5.6),rotation=(pi/2,0,0))
    scene.camera = bpy.context.object
    scene.camera.data.type = 'ORTHO'
    scene.camera.data.ortho_scale = 15
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 4
    scene.cycles.transparent_max_bounces = 32
    scene.render.resolution_x = 960
    scene.render.resolution_y = 840
    scene.render.resolution_percentage = 100
    scene.render.filepath = sys.argv[sys.argv.index('--preview')+1]
    bpy.ops.render.render(write_still=True)
