# Open3D: it has no scene of things that move, but it makes shapes, and it finds what a ray hits (with Embree, Intel's library for just that)
import open3d as o3d, open3d.core as c
from scene import *

def shapes():
    def frame(t):
        p, q, tri = knot(1.0, 0.3, 1024, 64, 2.0, 3.0); m = o3d.t.geometry.TriangleMesh(c.Tensor(p.astype(np.float32)), c.Tensor(tri.astype(np.int32))); m.vertex.normals = c.Tensor(q.astype(np.float32)); b = o3d.geometry.TriangleMesh.create_sphere(1.0, 128); b.compute_vertex_normals(); return len(p) + len(b.vertices)
    return frame
def pick():
    p, _, tri = knot(0.6, 0.2, 64, 8, 2.0, 3.0); s = o3d.t.geometry.RaycastingScene()
    for i in range(1000): s.add_triangles(c.Tensor((p @ turned(i, i * 0.5).T + np.array([i % 10 * 2 - 9, i // 10 % 10 * 2 - 9, -(i // 100 * 2)])).astype(np.float32)), c.Tensor(tri.astype(np.uint32)))
    r = np.zeros((100, 6), np.float32); r[:, 2] = 25.0; r[:, 3:] = rays(); r = c.Tensor(r)
    def frame(t): h = s.cast_rays(r); far = h['t_hit'].numpy(); hit = np.isfinite(far); return round(float(far[hit].sum(dtype=np.float64) + h['geometry_ids'].numpy()[hit].sum(dtype=np.int64)), 2)
    return frame
run('Open3D', {'shapes': shapes, 'pick': pick})
