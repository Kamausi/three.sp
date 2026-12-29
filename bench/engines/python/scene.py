# What the Python programs share: the numbers of the eight scenes, a torus knot as three.js makes it, and the clock
import sys, time, math
import numpy as np

things = int(sys.argv[1]) if len(sys.argv) > 1 else 50000
frames = int(sys.argv[2]) if len(sys.argv) > 2 else 50
only = sys.argv[3] if len(sys.argv) > 3 else ''

def at(i): return (i % 100 * 2.0 - 100.0, i // 100 % 50 * 2.0 - 50.0, -(i // 5000) * 2.0)
def spot(i, t):
    x, z = i % 250 - 124.5, i // 250 - 99.5
    return (x, math.sin(math.sqrt(x * x + z * z) * 0.35 - t * 2.0) * 1.6, z)
def rays():
    half = math.tan(math.radians(25.0)); l = np.array([((i % 10 - 4.5) * 0.12 * half * 1.5, (i // 10 - 4.5) * 0.15 * half, -1.0) for i in range(100)])
    return l / np.linalg.norm(l, axis=1, keepdims=True)
def turned(x, y):      # the matrix of a turn about x, then y, in three.js's order
    a, b, c, d = math.cos(x), math.sin(x), math.cos(y), math.sin(y)
    return np.array([[c, 0.0, d], [b * d, a, -b * c], [-a * d, b, a * c]])

def knot(radius, tube, along, around, p, q):
    u = np.arange(along + 1) / along * p * 2 * np.pi; v = np.arange(around + 1) / around * 2 * np.pi
    def curve(u):
        w = q / p * u; c = np.cos(w); return np.stack([radius * (2 + c) * 0.5 * np.cos(u), radius * (2 + c) * np.sin(u) * 0.5, radius * np.sin(w) * 0.5], 1)
    p1, p2 = curve(u), curve(u + 0.01); t = p2 - p1; b = np.cross(t, p2 + p1); b /= np.linalg.norm(b, axis=1, keepdims=True); n = np.cross(b, t); n /= np.linalg.norm(n, axis=1, keepdims=True)
    out = -np.cos(v)[None, :, None] * n[:, None, :] + np.sin(v)[None, :, None] * b[:, None, :]; pos = (p1[:, None, :] + tube * out).reshape(-1, 3)
    j, i = np.meshgrid(np.arange(1, along + 1), np.arange(1, around + 1), indexing='ij'); r = around + 1; a, bb, c, d = r * (j - 1) + i - 1, r * j + i - 1, r * j + i, r * (j - 1) + i
    return pos, out.reshape(-1, 3), np.stack([a, bb, d, bb, c, d], -1).reshape(-1, 3)

def run(name, kinds):      # kinds: name -> a function that sets the scene up, and gives back one that does a frame at a time t and may say what came out
    for kind, start in kinds.items():
        if only and only != kind: continue
        many = min(frames, frames // 5 + 1) if kind in ('make', 'shapes', 'pick') else frames; frame = start(); ms = []; t = 0.0; said = None
        frame(0.0); frame(0.008)
        for _ in range(many):
            t += 0.016; a = time.perf_counter(); said = frame(t); ms.append((time.perf_counter() - a) * 1000)
        ms.sort(); print(kind, round(ms[0], 3), round(ms[many // 2], 3), said, flush=True)
