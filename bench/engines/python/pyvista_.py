# PyVista (on VTK): many things are glyphs, one mesh put down at every point, which VTK turns by a vector; shapes and rays as its handbook does it. Drawing isn't in it
import pyvista as pv, vtk
from vtkmodules.util.numpy_support import numpy_to_vtk
from scene import *
n = np.arange(things)

def rows():
    c = pv.PolyData(np.stack([n % 100 * 2.0 - 100.0, n // 100 % 50 * 2.0 - 50.0, -(n // 5000) * 2.0], 1).astype(np.float32)); return c, pv.Cube()
def turn():      # (a mesh for every thing, turned about two axes: that's what vtkActor is for)
    l = []; box = vtk.vtkPolyDataMapper(); box.SetInputData(pv.Cube())
    for i in range(things): a = vtk.vtkActor(); a.SetMapper(box); a.SetPosition(*at(i)); l.append(a)
    def frame(t):
        b = math.degrees(t * 0.5); s = 0.0
        for i, a in enumerate(l): a.SetOrientation(math.degrees(t + i), b, 0.0); a.ComputeMatrix()
        return round(sum(a.GetMatrix().GetElement(0, 2) + a.GetMatrix().GetElement(1, 3) for a in l[:100]), 3)
    return frame
def wave():      # glyphs: numpy works out the places, and VTK puts the meshes down
    x, z = n % 250 - 124.5, n // 250 - 99.5; far = np.sqrt(x * x + z * z) * 0.35; c, box = rows()
    def frame(t): c.points = np.stack([x, np.sin(far - t * 2.0) * 1.6, z], 1).astype(np.float32); return c.glyph(geom=box, orient=False, scale=False).n_points
    return frame
def make(): return lambda t: rows()[0].glyph(geom=pv.Cube(), orient=False, scale=False).n_points
def shapes():
    def frame(t):
        p, q, tri = knot(1.0, 0.3, 1024, 64, 2.0, 3.0); m = pv.PolyData.from_regular_faces(p.astype(np.float32), tri); m.point_data.active_normals = q.astype(np.float32); return m.n_points + pv.Sphere(radius=1.0, theta_resolution=256, phi_resolution=128).n_points
    return frame
def pick():
    p, _, tri = knot(0.6, 0.2, 64, 8, 2.0, 3.0); pos, faces = [], []
    for i in range(1000): pos.append(p @ turned(i, i * 0.5).T + np.array([i % 10 * 2 - 9, i // 10 % 10 * 2 - 9, -(i // 100 * 2)])); faces.append(tri + i * len(p))
    m = pv.PolyData.from_regular_faces(np.concatenate(pos).astype(np.float64), np.concatenate(faces)); tree = vtk.vtkStaticCellLocator(); tree.SetDataSet(m); tree.BuildLocator(); d = rays(); eye = np.array([0.0, 0.0, 25.0])
    a, x, pc, sub, cell = vtk.mutable(0.0), [0.0] * 3, [0.0] * 3, vtk.mutable(0), vtk.mutable(0)
    def frame(t):
        s = 0.0
        for r in d:
            if tree.IntersectWithLine(eye, eye + r * 1000.0, 1e-9, a, x, pc, sub, cell): s += cell.get() // len(tri) + a.get() * 1000.0
        return round(s, 2)
    return frame
run('PyVista', {'turn': turn, 'wave': wave, 'make': make, 'shapes': shapes, 'pick': pick})
