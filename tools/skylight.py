"""Blender -b -P tools/skylight.py from repository root. Bake diffuse sky around one reusable izba."""
import bpy, math, os
from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath('Godot/art/izba/izba.glb'))
verts, faces = [], []
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH':
        continue
    base = len(verts)
    verts.extend(obj.matrix_world @ v.co for v in obj.data.vertices)
    faces.extend(tuple(i+base for i in p.vertices) for p in obj.data.polygons)
tree = BVHTree.FromPolygons(verts, faces)
# Cosine-weighted hemisphere, integrated diffuse visibility and a warm timber return.
rays = []
for i in range(96):
    r = math.sqrt((i+.5)/96)
    a = i * 2.39996323
    rays.append((r*math.cos(a),r*math.sin(a),math.sqrt(1-r*r)))
n = 128
img = bpy.data.images.new("Sky",n,n,alpha=False)
img.colorspace_settings.name = 'Non-Color'
pixels = []
for j in range(n):
    for i in range(n):
        pos = ((i+.5)*16/n-8,(j+.5)*16/n-8,.24)
        blocked = sum(tree.ray_cast(pos,d,12)[0] is not None for d in rays)/len(rays)
        pixels.extend([1-.70*blocked,1-.78*blocked,1-.85*blocked,1])
img.pixels[:] = pixels
img.filepath_raw = os.path.abspath('Godot/art/sky_visibility.png')
img.file_format = 'PNG'
img.save()
