// What the pages of all engines share: the numbers of the eight scenes, and a torus knot as three.js makes it
export const at = (i) => [i % 100 * 2 - 100, (i / 100 | 0) % 50 * 2 - 50, -(i / 5000 | 0) * 2];
export const inGroup = (i) => [i % 7 - 3, i % 5 - 2, i % 3 - 1];
export const spot = (i, t, o) => { const x = i % 250 - 124.5, z = (i / 250 | 0) - 99.5; o[0] = x; o[1] = Math.sin(Math.sqrt(x * x + z * z) * 0.35 - t * 2) * 1.6; o[2] = z; return o; };
export const inPick = (i) => [i % 10 * 2 - 9, (i / 10 | 0) % 10 * 2 - 9, -(i / 100 | 0) * 2];
export const ray = (i) => { const h = Math.tan(25 * Math.PI / 180), x = (i % 10 - 4.5) * 0.12 * h * 1.5, y = ((i / 10 | 0) - 4.5) * 0.15 * h, l = Math.hypot(x, y, 1); return [x / l, y / l, -1 / l]; };
export const eye = (t) => [Math.sin(t) * 120, 20, Math.cos(t) * 120];
export function knot(radius, tube, along, around, p, q) {
  const pos = [], nor = [], uv = [], ind = [], pt = (u) => { const w = q / p * u, c = Math.cos(w); return [radius * (2 + c) * 0.5 * Math.cos(u), radius * (2 + c) * Math.sin(u) * 0.5, radius * Math.sin(w) * 0.5]; };
  const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], unit = (a) => { const l = Math.hypot(...a); return a.map((x) => x / l); };
  for (let i = 0; i <= along; i++) {
    const u = i / along * p * Math.PI * 2, a = pt(u), c = pt(u + 0.01), t = c.map((x, k) => x - a[k]), b = unit(cross(t, c.map((x, k) => x + a[k]))), n = unit(cross(b, t));
    for (let j = 0; j <= around; j++) { const v = j / around * Math.PI * 2, x = -tube * Math.cos(v), y = tube * Math.sin(v), o = [0, 1, 2].map((k) => x * n[k] + y * b[k]); pos.push(...o.map((z, k) => z + a[k])); nor.push(...unit(o)); uv.push(i / along, j / around); }
  }
  for (let j = 1; j <= along; j++) for (let i = 1; i <= around; i++) { const r = around + 1, a = r * (j - 1) + i - 1, b = r * j + i - 1, c = r * j + i, d = r * (j - 1) + i; ind.push(a, b, d, b, c, d); }
  return { pos, nor, uv, ind };
}
