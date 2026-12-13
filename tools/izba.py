"""Generate and round-trip the CHRONOS winter izba with Blender 5.2 in background."""

import math
from math import atan, cos, hypot, pi, sin, tau
from pathlib import Path
from random import Random

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

if not bpy.app.background:
    raise RuntimeError("Run as a separate background job from the repository root")
bpy.ops.wm.read_factory_settings(use_empty=True)
folder = Path("Godot/art/izba").resolve()
folder.mkdir(exist_ok=True, parents=True)
rng = Random(1941)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1
materials = {}
for name, color, rough in [
    ("Timber", "77563d", 0.82),
    ("Trim", "dbcbae", 0.77),
    ("Glass", "3e535c", 0.19),
    ("Snow", "eef6ff", 0.82),
    ("Iron", "383533", 0.45),
    ("Brick", "855344", 0.89),
    ("Endgrain", "a68763", 0.8),
]:
    m = bpy.data.materials.new(name)
    m.diffuse_color = [float(v / 255) ** 2.2 for v in bytes.fromhex(color)] + [1.0]
    m.roughness = rough
    m.metallic = 0.6 if name == "Iron" else 0
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = m.diffuse_color
    shader.inputs["Roughness"].default_value = m.roughness
    shader.inputs["Metallic"].default_value = m.metallic
    materials[name] = m

verts, faces, surfaces, coords = [], [], [], []
basis = Matrix.Identity(3)
pieces = []


def wall(a):
    global basis
    basis = Matrix.Rotation(a, 3, "Z")


def emit(points, polygons, material, tex=None):
    """Project the long grain along a board's longest local axis."""
    start = len(verts)
    verts.extend([basis @ Vector(p) for p in points])
    offset = (rng.random(), rng.random())
    for i, poly in enumerate(polygons):
        faces.append(tuple(v + start for v in poly))
        surfaces.append(material[i] if isinstance(material, list) else material)
        if tex is not None:
            coords.append(tex[i])
            continue
        p = [Vector(points[v]) for v in poly]
        e = (p[1] - p[0], p[-1] - p[0])
        long, short = sorted(e, key=lambda axis: -axis.length)
        long.normalize()
        short.normalize()
        coords.append([(offset[0] + v.dot(short) / 0.74, offset[1] + v.dot(long) / 2.3) for v in p])


def box(mat, x, y, z, w, d, h, rotation=(0, 0, 0)):
    rot = Euler(rotation).to_matrix()
    points = [
        Vector((x, y, z)) + rot @ Vector((i * w / 2, j * d / 2, k * h / 2))
        for k in (-1, 1)
        for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    ]
    emit(
        points,
        [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)],
        mat,
    )


def log(y, z, length):
    n = 16
    radius = rng.uniform(0.126, 0.135)
    points = []
    polygons = []
    uv = []
    start = rng.random()
    for x, r in [
        (-length / 2, radius * 0.92),
        (-length / 2 + 0.011, radius),
        (length / 2 - 0.011, radius * 0.975),
        (length / 2, radius * 0.92),
    ]:
        for i in range(n):
            angle = tau * i / n
            points.append((x, y + r * cos(angle), z + r * sin(angle)))
    for ring in range(3):
        for i in range(n):
            a = ring * n + i
            b = ring * n + (i + 1) % n
            polygons.append((a, b, b + n, a + n))
            uv.append(
                [
                    (start + j / n, points[k][0] / 2.55 + start)
                    for j, k in [(i, a), (i + 1, b), (i + 1, b + n), (i, a + n)]
                ]
            )
    for end in [list(reversed(range(n))), list(range(3 * n, 4 * n))]:
        polygons.append(end)
        uv.append([(0.5 + 0.47 * cos(tau * j / n), 0.5 + 0.47 * sin(tau * j / n)) for j in end])
    emit(points, polygons, ["Timber"] * (n * 3) + ["Endgrain"] * 2, uv)


def piece(name, bevel=0):
    """One mesh per kit part, sharing a ground-centred pivot. Units are metres."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    assert not mesh.validate(), name
    names = list(dict.fromkeys(surfaces))
    for mat in names:
        mesh.materials.append(materials[mat])
    uv = mesh.uv_layers.new(name="Surface")
    for f, mat, values in zip(mesh.polygons, surfaces, coords):
        f.material_index = names.index(mat)
        for i, v in zip(f.loop_indices, values):
            uv.data[i].uv = v
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    if bevel:
        modifier = obj.modifiers.new("Edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 1
        modifier.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    pieces.append((name, obj))
    verts.clear()
    faces.clear()
    surfaces.clear()
    coords.clear()


# Alternating crowns, through-notched corners and longitudinal boards below the eaves.
for i, length in enumerate((6.0, 8.0)):
    wall(pi * i / 2)
    for s in (-1, 1):
        for j in range(15):
            log(s * (7 - length / 2), 0.052 + i * 0.105 + j * 0.211, length + rng.uniform(0.47, 0.595))
    piece(["IzbaLogsA", "IzbaLogsB"][i])

pitch = 0.745
ridge = 5.52
for side in (0, pi):
    wall(side)
    for j in range(-17, 18):
        x = j * 0.18
        height = ridge - pitch * abs(x) - 3.08
        box("Timber", x, -4.025, 3.04 + height / 2, 0.177, 0.084, height)
    box("Trim", 0, -4.179, 3.089, 6.52, 0.092, 0.147)
    box("Timber", 0, -4.273, 3.166, 6.57, 0.428, 0.071, (0.19, 0, 0))
    box("Snow", 0, -4.281, 3.23, 6.55, 0.414, 0.075, (0.19, 0, 0))
    for s in (-1, 1):
        box(
            "Trim",
            1.8 * s,
            -4.475,
            ridge - 1.8 * pitch,
            3.65 * hypot(1, pitch),
            0.075,
            0.193,
            (0, s * atan(pitch), 0),
        )
        box(
            "Timber",
            1.8 * s,
            -4.51,
            ridge - 1.8 * pitch - 0.025,
            3.65 * hypot(1, pitch),
            0.031,
            0.055,
            (0, s * atan(pitch), 0),
        )
        for j in range(6):
            box("Timber", s * (0.33 + j * 0.478), -4.233, 3.023, 0.091, 0.41, 0.122, (0.26, 0, 0))
    box("Trim", 0, -4.523, 5.18, 0.126, 0.052, 0.77)
    box("Trim", 0, -4.526, 4.87, 0.165, 0.056, 0.165, (0, pi / 4, 0))
    box("Timber", 0, -4.524, 5.33, 0.047, 0.061, 0.55)
wall(0)
for s in (-1, 1):
    for j in range(16):
        box("Timber", s * 3.2, j * 0.535 - 4, 2.994, 0.68, 0.097, 0.123, (0, s * atan(pitch), 0))
    box(
        "Timber",
        s * 1.78,
        0,
        ridge - 1.78 * pitch,
        3.56 * hypot(1, pitch),
        8.884,
        0.11,
        (0, s * atan(pitch), 0),
    )
    box("Timber", s * 3.51, 0, 2.869, 0.1, 8.885, 0.178)
# Bricked chimney with a corbelled cap, flashing and a dark flue.
for j in range(15):
    box("Brick", -0.86, 0.915, 4.71 + 0.102 * j, 0.427, 0.574, 0.098)
for z, w in [(6.19, 0.483), (6.263, 0.552)]:
    box("Brick", -0.86, 0.915, z, w, w + 0.14, 0.077)
box("Iron", -0.86, 0.915, 5.125, 0.544, 0.664, 0.16, (0, -atan(pitch), 0))
box("Snow", -0.86, 0.915, 6.33, 0.571, 0.704, 0.058)
box("Iron", -0.86, 0.915, 6.363, 0.294, 0.411, 0.025)
piece("IzbaRoof", 0.005)


def window(x, y, z, scale, carved):
    def board(mat, u, d, h, w, b, t, rot=0):
        box(
            mat,
            x + u * scale,
            y - d * scale,
            z + h * scale,
            w * scale,
            b * scale,
            t * scale,
            (0, rot, 0),
        )

    board("Timber", 0, 0.152, 0, 1.15, 0.152, 1.5)
    board("Glass", 0, 0.239, 0, 0.977, 0.022, 1.345)
    for s in (-1, 1):
        board("Trim", s * 0.543, 0.262, 0, 0.141, 0.129, 1.635)
        board("Trim", s * 0.461, 0.261, 0, 0.042, 0.054, 1.351)
        board("Timber", s * 0.563, 0.334, 0, 0.02, 0.025, 1.46)
        board("Trim", 0, 0.26, s * 0.683, 1.03, 0.089, 0.073)
        board("Trim", 0, 0.264, s * 0.218, 0.947, 0.05, 0.035)
        board("Timber", s * 0.531, 0.295, -0.802, 0.108, 0.087, 0.108, pi / 4)
    board("Trim", 0, 0.271, 0, 0.055, 0.066, 1.35)
    board("Trim", 0, 0.306, -0.712, 1.339, 0.234, 0.093)
    board("Snow", 0, 0.373, -0.642, 1.292, 0.135, 0.064, 0.012)
    board("Trim", 0, 0.277, 0.806, 1.246, 0.141, 0.21)
    board("Timber", 0, 0.322, 0.928, 1.422, 0.24, 0.062)
    board("Snow", 0, 0.338, 0.994, 1.408, 0.231, 0.083, -0.008)
    if carved:
        for j in range(9):
            a = j * pi / 8
            board("Timber", 0.155 * cos(a), 0.358, 0.726 + 0.131 * sin(a), 0.09, 0.027, 0.02, -a)
        for s in (-1, 1):
            for j in range(3):
                board("Timber", s * (0.287 + j * 0.112), 0.355, 0.812, 0.062, 0.025, 0.062, pi / 4)


for i, (angle, depth, centers) in enumerate(
    [
        (0, 4.0, (-1.815, 0, 1.815)),
        (pi / 2, 3.0, (-2.575, -0.64)),
        (-pi / 2, 3.0, (-1.52, 0.626, 2.61)),
        (pi, 4.0, (-1.475, 1.475)),
    ]
):
    wall(angle)
    for x in centers:
        window(x, -depth, 1.719, 1.0, True)
    if depth == 4:
        window(0, -depth, 3.978, 0.624, False)
    if i % 2:
        piece("IzbaFrames" + ("A" if i == 1 else "B"))

# Raised side entrance. Its separate local renderer doubles as a collision proxy.
wall(pi / 2)
for i in range(7):
    box("Timber", 1.433 + i * 0.162, -3.18, 1.444, 0.157, 0.157, 2.005)
for h in (0.731, 2.154):
    box("Iron", 1.773, -3.274, h, 0.698, 0.03, 0.046)
box("Iron", 2.264, -3.314, 1.317, 0.048, 0.095, 0.193)
for s in (-1, 1):
    box("Timber", 1.92 + s * 0.64, -3.226, 1.455, 0.14, 0.192, 2.178)
    box("Timber", 1.92 + s * 0.743, -4.138, 1.493, 0.114, 0.117, 2.005)
    box("Timber", 1.92 + s * 0.743, -3.739, 1.291, 0.078, 1.14, 0.074)
    for j in range(6):
        box("Timber", 1.92 + s * 0.745, -3.3 - 0.146 * j, 0.898, 0.048, 0.048, 0.786)
box("Timber", 1.92, -3.72, 0.287, 1.616, 1.244, 0.538)
for j in range(3):
    box("Timber", 1.92, -4.362 - 0.274 * j, 0.393 - 0.141 * j, 1.482, 0.303, 0.14)
    box("Snow", 1.92, -4.362 - 0.274 * j, 0.478 - 0.141 * j, 1.487, 0.296, 0.033)
box("Timber", 1.92, -3.821, 2.597, 1.871, 1.586, 0.096, (0.175, 0, 0))
box("Snow", 1.92, -3.821, 2.702, 1.877, 1.588, 0.124, (0.175, 0, 0))
piece("IzbaPorch", 0.007)

# A coherent drift with scalloped, slightly overhanging lips and a rounded ridge.
wall(0)
rows, cols = 35, 49
points = []
quads = []
mapping = []


def flake(i, j):
    return i * cols + j


for i in range(rows):
    for j in range(cols):
        x = (2 * i / (rows - 1) - 1) * 3.652
        y = (2 * j / (cols - 1) - 1) * 4.546
        if i in (0, rows - 1):
            x += 0.059 * sin(6.7 * y) + rng.uniform(-0.041, 0.041)
        if j in (0, cols - 1):
            y += 0.04 * cos(5.2 * x) + rng.uniform(-0.035, 0.035)
        h = (
            ridge
            - pitch * hypot(x, 0.11)
            + 0.286
            + 0.043 * sin(y * 1.72 + x)
            + 0.027 * cos(4 * x - 1.42 * y)
        )
        if i in (0, rows - 1) or j in (0, cols - 1):
            h -= rng.uniform(0.021, 0.083)
        points.append((x, y, h + rng.uniform(-0.012, 0.012)))

for i in range(rows - 1):
    for j in range(cols - 1):
        a = flake(i, j)
        quads.append((a, a + cols, a + cols + 1, a + 1))
        mapping.append([(points[k][0] * 0.526, points[k][1] * 0.474) for k in quads[-1]])

boundary = (
    [flake(i, 0) for i in range(rows)]
    + [flake(rows - 1, j) for j in range(1, cols)]
    + [flake(i, cols - 1) for i in range(rows - 2, -1, -1)]
    + [flake(0, j) for j in range(cols - 2, 0, -1)]
)
outer = boundary
for level in range(2):
    next_ring = []
    for k in boundary:
        x, y, z = points[k]
        factor = 1.006 if level == 0 else 0.965
        next_ring.append(len(points))
        points.append(
            (
                x * factor,
                y * factor,
                z - rng.uniform(0.09, 0.127)
                if level == 0
                else ridge - pitch * abs(x) - rng.uniform(0.046, 0.089),
            )
        )
    for i, b in enumerate(outer):
        quads.append((outer[i - 1], next_ring[i - 1], next_ring[i], b))
        mapping.append([(0, 0), (0, 0.14), (0.126, 0.14), (0.126, 0)])
    outer = next_ring
emit(points, quads, "Snow", mapping)
for s in (-1, 1):
    for i in range(39):
        y = rng.uniform(-4.4, 4.4)
        x = s * (3.627 + 0.057 * sin(6.7 * y))
        z = ridge - pitch * abs(x) + 0.155
        r = rng.uniform(0.009, 0.028)
        emit(
            [(x + r * cos(a * pi / 3), y + r * sin(a * pi / 3), z) for a in range(6)]
            + [(x, y, z - rng.uniform(0.182, 0.457))],
            [(j, (j + 1) % 6, 6) for j in range(6)],
            "Snow",
        )
piece("IzbaSnow")
for f in pieces[-1][1].data.polygons:
    f.use_smooth = True


# Growth rings and radial splits share one small atlas tile on all end faces.
def endgrain():
    n = 512
    image = bpy.data.images.new("Endgrain", width=n, height=n, alpha=False)
    cracks = [(-2.41, 0.2), (-0.58, 0.65), (0.83, 0.34), (1.72, 0.81), (2.21, 0.68), (-1.48, 0.61)]
    pixels = []
    for j in range(n):
        for i in range(n):
            x = (i - n * 0.47) / (n * 0.47)
            y = (j - n * 0.51) / (n * 0.47)
            angle = math.atan2(y, x)
            radius = hypot(x, y)
            wave = radius * (
                1 + 0.025 * sin(3 * angle) + 0.017 * cos(5 * angle) + 0.009 * cos(9 * angle)
            )
            rings = 0.5 + 0.5 * cos(wave * 145 + 2.1 * sin(wave * 12) + 0.27 * cos(24 * angle))
            tone = 0.76 + 0.12 * cos(wave * 19) - 0.36 * rings**5 + rng.uniform(-0.135, 0.135)
            for direction, start in cracks:
                split = abs(angle - direction - 0.038 * sin(radius * 11) - 0.011 * sin(radius * 76))
                if radius > start and split < 0.018 * (radius - start) + 0.002:
                    tone *= 0.20
            if hypot(x - 0.03 / 0.47, y + 0.01 / 0.47) > 0.94:
                tone *= 0.64
            pixels.extend((tone * 0.48, tone * 0.302, tone * 0.18, 1.0))
    image.pixels.foreach_set(pixels)
    image.filepath_raw = str(folder / "endgrain.jpg")
    image.file_format = "JPEG"
    image.save()


endgrain()


def export(name):
    out = folder / (name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=str(out),
        export_format="GLB",
        export_texcoords=True,
        export_yup=True,
        export_animations=False,
        export_cameras=False,
        export_lights=False,
        use_selection=name == "fence",
    )
    print("Exported", name, out.stat().st_size, "bytes")
    assert out.stat().st_size < 4300000


export("izba")

# Three-metre repeat with one post per bay, nail heads and hand-cut crowns.
box("Timber", -1.411, 0.09, 0.626, 0.144, 0.143, 1.51, (0, 0.012, 0))
box("Snow", -1.412, 0.089, 1.41, 0.163, 0.161, 0.081, (0.036, 0.022, 0))
for z in [0.318, 0.91]:
    box("Timber", 0, 0.002, z, 3, 0.066, 0.094)
    for i in range(12):
        box("Snow", -1.375 + i * 0.25, 0.008, z + 0.056, 0.25, 0.057, rng.uniform(0.028, 0.052))
for i in range(18):
    x = -1.416 + i / 6 + rng.uniform(-0.011, 0.011)
    width = rng.uniform(0.091, 0.136)
    tilt = rng.uniform(-0.037, 0.035) if i not in (0, 17) else 0
    height = rng.uniform(1.11, 1.274)
    cut = rng.uniform(0.017, 0.068)
    profile = [
        (-0.5, -0.05),
        (0.5, -0.05),
        (0.5, height - cut),
        (0.18, height),
        (-0.39, height - 0.013),
        (-0.5, height - cut),
    ]
    points = [(x + u * width + tilt * (h - 0.55), y, h) for y in (-0.076, -0.029) for u, h in profile]
    emit(
        points,
        [tuple(range(6)), tuple(reversed(range(6, 12)))]
        + [(k, (k + 1) % 6, (k + 1) % 6 + 6, k + 6) for k in range(6)],
        "Timber",
    )
    for z in (0.318, 0.91):
        box("Iron", x + tilt * (z - 0.55), -0.078, z, 0.017, 0.007, 0.017, (0, tilt, 0))
    if i % 7 != 4:
        box(
            "Snow",
            x + tilt * (height - 0.55),
            -0.051,
            height + 0.006,
            width * 0.94,
            0.065,
            rng.uniform(0.048, 0.078),
            (0, -0.151, 0),
        )
piece("IzbaFence")
export("fence")
names = {name for name, obj in pieces}
bpy.ops.wm.read_factory_settings(use_empty=True)
for path in ("izba.glb", "fence.glb"):
    bpy.ops.import_scene.gltf(filepath=str(folder / path), merge_vertices=False)
objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
assert {obj.name for obj in objects} == names
assert {mat.name.split(".")[0] for obj in objects for mat in obj.data.materials} == set(materials)
triangles = 0
for obj in objects:
    assert not obj.data.validate(), obj.name
    assert obj.data.uv_layers.active
    assert all(v.normal.length > 0.9 for v in obj.data.vertices)
    triangles += len(obj.data.loop_triangles)
    if obj.name == "IzbaPorch":
        assert all(v.co.x > 2.8 and v.co.y > 0.9 for v in obj.data.vertices)
    if obj.name == "IzbaFence":
        assert abs(obj.dimensions.x - 3) < 0.001
    print(obj.name, len(obj.data.loop_triangles), obj.dimensions[:])
print("Checked round trip", triangles, "triangles")
