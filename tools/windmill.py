# Makes examples/windmill.glb: a model with pictures, holes and named parts. Needs Blender's own Python (pip install bpy).
#   python tools/windmill.py [windmill.glb]
import math, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix

out = sys.argv[1] if len(sys.argv) > 1 else 'examples/windmill.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng(3)

def picture(name, dots, plain=False):
    h, w = dots.shape[:2]
    i = bpy.data.images.new(name, w, h, alpha=dots.shape[2] == 4, is_data=plain)
    rgba = np.ones((h, w, 4), np.float32); rgba[:, :, :dots.shape[2]] = dots
    i.pixels.foreach_set(rgba[::-1].ravel()); i.pack()
    return i

# bricks: how high each dot stands, and from that the picture with the bumps
N = 256
y, x = np.mgrid[0:N, 0:N] / N
row = np.floor(y * 8).astype(int); across = x * 4 + 0.5 * (row % 2); col = np.floor(across).astype(int) % 4
gap = np.minimum(np.minimum(across % 1, 1 - across % 1) * 2, np.minimum(y * 8 % 1, 1 - y * 8 % 1))
brick = np.clip((gap - 0.05) / 0.07, 0, 1)
grain = rng.random((N, N)); grain = (grain + np.roll(grain, 1, 0) + np.roll(grain, 1, 1) + np.roll(grain, (1, 1), (0, 1))) / 4
tone = rng.random((8, 4))[row, col]
high = brick * (1 + 0.15 * tone) + 0.12 * grain
color = np.stack([0.66 + 0.16 * tone, 0.40 + 0.12 * tone, 0.30 + 0.08 * tone], 2) * (0.85 + 0.3 * grain[:, :, None])
mortar = np.array([0.72, 0.68, 0.60]) * (0.85 + 0.3 * grain[:, :, None])
color = color * brick[:, :, None] + mortar * (1 - brick[:, :, None])
dx = (np.roll(high, 1, 1) - np.roll(high, -1, 1)) * 1.6; dy = (np.roll(high, -1, 0) - np.roll(high, 1, 0)) * 1.6
long = np.sqrt(dx * dx + dy * dy + 1)
bumps = np.stack([0.5 + 0.5 * dx / long, 0.5 + 0.5 * dy / long, 0.5 + 0.5 / long], 2)

# a sail: cloth on a lattice, with holes in it
W, H = 64, 256
y, x = np.mgrid[0:H, 0:W] / np.array([H, W]).reshape(2, 1, 1)
bar = np.minimum(x * 4 % 1, 1 - x * 4 % 1) * 16; rung = np.minimum(y * 16 % 1, 1 - y * 16 % 1) * 16
solid = ((bar < 2) | (rung < 2.2) | (x > 0.55)).astype(float)
wood = np.array([0.50, 0.34, 0.20]); cloth = np.array([0.93, 0.88, 0.76])
sail = np.where((x > 0.55)[:, :, None], cloth * (0.9 + 0.1 * np.sin(y * 50)[:, :, None]), wood)
sail = np.concatenate([sail, solid[:, :, None]], 2)

def light(c): return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c]
def paint(name, color, rough=0.8, glow=0.0, map=None, bumpy=None, holes=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*light(color), 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = 0
    if glow: b.inputs['Emission Color'].default_value = (*light(color), 1); b.inputs['Emission Strength'].default_value = glow
    if map:
        i = t.nodes.new('ShaderNodeTexImage'); i.image = map; t.links.new(i.outputs['Color'], b.inputs['Base Color'])
        if holes: r = t.nodes.new('ShaderNodeMath'); r.operation = 'ROUND'; t.links.new(i.outputs['Alpha'], r.inputs[0]); t.links.new(r.outputs[0], b.inputs['Alpha'])
    if bumpy:
        i = t.nodes.new('ShaderNodeTexImage'); i.image = bumpy; n = t.nodes.new('ShaderNodeNormalMap'); t.links.new(i.outputs['Color'], n.inputs['Color']); t.links.new(n.outputs['Normal'], b.inputs['Normal'])
    m.use_backface_culling = not holes
    return m
bricks = paint('bricks', (1, 1, 1), 0.9, map=picture('bricks', color), bumpy=picture('bumps', bumps, True))
sails = paint('sails', (1, 1, 1), 0.95, map=picture('sail', sail), holes=True)
beams = paint('beams', (0.42, 0.28, 0.17)); roof = paint('roof', (0.23, 0.27, 0.33), 0.6); white = paint('white', (0.93, 0.91, 0.86)); lamp = paint('lamp', (1, 0.78, 0.38), glow=1.2)

def thing(name, up=None, at=(0, 0, 0), turn=(0, 0, 0)):
    m = bpy.data.meshes.new(name); o = bpy.data.objects.new(name, m); bpy.context.scene.collection.objects.link(o); o.parent = up; o.location = at; o.rotation_euler = turn
    return o
def fill(o, b, mats, smooth=0.0):
    b.to_mesh(o.data); b.free()
    for m in mats: o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
        o.data.set_sharp_from_angle(angle=smooth)
    return o
def ring(b, uv, profile, n, mat=0, times=(6, 0.5)):
    # what comes out when a line of (radius, height) goes round
    rows = [[b.verts.new((r * math.cos(a), r * math.sin(a), z)) for a in (2 * math.pi * i / n for i in range(n))] for r, z in profile]; far = 0
    for j in range(len(rows) - 1):
        step = math.dist(profile[j], profile[j + 1])
        for i in range(n):
            f = b.faces.new((rows[j][i], rows[j][(i + 1) % n], rows[j + 1][(i + 1) % n], rows[j + 1][i])); f.material_index = mat
            for l, (u, v) in zip(f.loops, ((i, far), (i + 1, far), (i + 1, far + step), (i, far + step))): l[uv].uv = (u / n * times[0], v * times[1])
        far += step
def box(b, x, y, z, sx, sy, sz, mat=0, turn=None):
    m = Matrix.Translation((x, y, z)) @ (turn or Matrix()) @ Matrix.Diagonal((sx, sy, sz, 1))
    before = set(b.faces); bmesh.ops.create_cube(b, size=1, matrix=m)
    for f in b.faces:
        if f not in before: f.material_index = mat

# the tower, with a gallery, a door and windows (its front looks along -y, which is +z for whoever reads the file)
mill = thing('windmill'); b = bmesh.new(); uv = b.loops.layers.uv.new('UVMap')
ring(b, uv, [(1.75, 0), (1.25, 4.2)], 24); ring(b, uv, [(1.32, 4.2), (1.36, 4.28), (1.36, 4.45), (1.2, 4.5)], 24, 1)
ring(b, uv, [(1.5, 1.5), (2.25, 1.62), (2.25, 1.72), (1.5, 1.72)], 24, 2)
for i in range(16):
    a = 2 * math.pi * i / 16; box(b, 2.17 * math.cos(a), 2.17 * math.sin(a), 1.98, 0.07, 0.07, 0.52, 2)
ring(b, uv, [(2.12, 2.2), (2.22, 2.2), (2.22, 2.28), (2.12, 2.28), (2.12, 2.2)], 24, 2)
box(b, 0, -1.62, 0.62, 0.92, 0.3, 1.3, 1); box(b, 0, -1.70, 0.58, 0.72, 0.22, 1.16, 2)
for x, y, z, a in ((0, -1.42, 2.75, 0), (1.42, 0, 2.75, 90), (-1.42, 0, 2.75, -90), (0, 1.42, 2.75, 180), (1.62, 0, 0.9, 90), (-1.62, 0, 0.9, -90)):
    t = Matrix.Rotation(math.radians(a), 4, 'Z'); box(b, x, y, z, 0.5, 0.16, 0.66, 1, t); box(b, x * 1.02, y * 1.02, z, 0.36, 0.17, 0.52, 3, t)
fill(mill, b, [bricks, white, beams, lamp], math.radians(40))

# the cap, which turns into the wind, and the sails on it
cap = thing('cap', mill, (0, 0, 4.5)); b = bmesh.new(); uv = b.loops.layers.uv.new('UVMap')
ring(b, uv, [(1.38, 0), (1.42, 0.08), (1.34, 0.35), (1.1, 0.75), (0.72, 1.08), (0.3, 1.25), (0.02, 1.3)], 24)
box(b, 0, -1.28, 0.55, 0.42, 0.75, 0.42, 1)
fill(cap, b, [roof, beams], math.radians(50))
wheel = thing('sails', cap, (0, -1.72, 0.55)); b = bmesh.new(); uv = b.loops.layers.uv.new('UVMap')
bmesh.ops.create_cone(b, cap_ends=True, segments=16, radius1=0.24, radius2=0.12, depth=0.34, matrix=Matrix.Translation((0, -0.1, 0)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
for k in range(4):
    t = Matrix.Rotation(math.pi / 2 * k, 4, 'Y'); before = set(b.verts); box(b, 0, 0, 1.65, 0.1, 0.1, 3.3); new = [v for v in b.verts if v not in before]; bmesh.ops.transform(b, matrix=t, verts=new)
    corners = [b.verts.new(t @ Matrix.Translation((0, -0.03, 0)) @ Matrix.Rotation(math.radians(14), 4, 'Z') @ v) for v in (Matrix.Translation(p).to_translation() for p in ((-0.12, 0, 0.75), (0.68, 0, 0.75), (0.68, 0, 3.25), (-0.12, 0, 3.25)))]
    f = b.faces.new(corners); f.material_index = 1
    for l, p in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))): l[uv].uv = p
fill(wheel, b, [beams, sails], math.radians(40))

bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_image_format='JPEG', export_image_quality=82, export_apply=True, export_yup=True, export_animations=False, export_tangents=False)
