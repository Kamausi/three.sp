# Blender's Python (bpy): objects that share a mesh. All their turns are handed over in one go, the quickest way it has; then Blender works out where everything is
import bpy
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from scene import *

def clean(): bpy.ops.wm.read_factory_settings(use_empty=True)
def cube(): m = bpy.data.meshes.new('cube'); m.from_pydata([(x, y, z) for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)], [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]); return m
def add(m, p, parent=None):
    o = bpy.data.objects.new('o', m); o.location = p; o.parent = parent; bpy.context.scene.collection.objects.link(o); return o
def handed(key, l, of):      # (bpy.data.objects is in the order of the names)
    a = np.zeros(3 * len(bpy.data.objects), np.float32); idx = np.array([o['i'] for o in bpy.data.objects])
    def give(values): a.reshape(-1, 3)[:] = values[idx]; bpy.data.objects.foreach_set(key, a); [bpy.data.objects[0].update_tag()]; bpy.context.view_layer.update()
    return give
def rows(n):
    clean(); m = cube(); l = []
    for i in range(n): o = add(m, at(i)); o['i'] = i; l.append(o)
    bpy.context.view_layer.update(); return l
def said(l): bpy.context.view_layer.update(); return round(sum(o.matrix_world[0][2] + o.matrix_world[1][3] for o in l[:100]), 3)

def turn():
    l = rows(things); n = np.arange(things, dtype=np.float32)
    def frame(t):
        b = t * 0.5
        for i, o in enumerate(l): o.rotation_euler = (t + i, b, 0.0)
        return said(l)
    return frame
def wave():
    l = rows(things)
    def frame(t):
        for i, o in enumerate(l): o.location = spot(i, t)
        return said(l)
    return frame
def groups():
    clean(); m = cube(); g = []; l = []
    for i in range(things):
        if i % 50 == 0: g.append(add(None, at(i)))
        else: l.append(add(m, (i % 7 - 3, i % 5 - 2, i % 3 - 1), g[-1]))
    def frame(t):
        b = t * 0.5
        for i, o in enumerate(g): o.rotation_euler = (t + 50 * i, b, 0.0)
        return said(l)
    return frame
def make(): return lambda t: said(rows(things))
def shapes():
    clean()
    def frame(t):
        p, n, tri = knot(1.0, 0.3, 1024, 64, 2.0, 3.0); m = bpy.data.meshes.new('k'); m.vertices.add(len(p)); m.vertices.foreach_set('co', p.astype(np.float32).ravel()); m.loops.add(tri.size); m.loops.foreach_set('vertex_index', tri.astype(np.int32).ravel())
        m.polygons.add(len(tri)); m.polygons.foreach_set('loop_start', np.arange(0, tri.size, 3, dtype=np.int32)); m.update(calc_edges=False); bpy.ops.mesh.primitive_uv_sphere_add(segments=256, ring_count=128); return len(m.vertices)
    return frame
def pick():
    clean(); p, n, tri = knot(0.6, 0.2, 64, 8, 2.0, 3.0); m = bpy.data.meshes.new('k'); m.from_pydata([tuple(map(float, x)) for x in p], [], [tuple(map(int, x)) for x in tri]); ids = {}
    for i in range(1000):
        o = add(m, (0, 0, 0)); w = np.eye(4); w[:3, :3] = turned(i, i * 0.5); w[:3, 3] = (i % 10 * 2 - 9, i // 10 % 10 * 2 - 9, -(i // 100 * 2)); o.matrix_world = Matrix(w.tolist()); o['i'] = i
    bpy.context.view_layer.update(); deps = bpy.context.evaluated_depsgraph_get(); d = [Vector(x) for x in rays()]; eye = Vector((0, 0, 25)); sc = bpy.context.scene
    def frame(t):
        s = 0.0
        for x in d:
            hit, at, _, _, o, _ = sc.ray_cast(deps, eye, x)
            if hit: s += o['i'] + (at - eye).length
        return round(s, 2)
    return frame
run('Blender', {'turn': turn, 'wave': wave, 'groups': groups, 'make': make, 'shapes': shapes, 'pick': pick})
