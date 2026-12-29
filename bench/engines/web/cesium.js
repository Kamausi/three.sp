// CesiumJS, an engine for globes: no scene that holds things in groups, and nothing for many moving shapes. way 0: a Primitive for every thing, with a matrix of its own (its handbook's
// way for things that move one by one). way 1: all things in one Primitive, which can't move any more. The scene lies 1000 km above the ground, without a globe.
import { at, spot, eye } from './scenes.js';
window.CESIUM_BASE_URL = '/cesium/Build/Cesium/';
await new Promise((ok) => { const s = document.createElement('script'); s.src = '/cesium/Build/Cesium/Cesium.js'; s.onload = ok; document.head.append(s); });
const C = window.Cesium, V = C.Cartesian3, M = C.Matrix4, canvas = document.getElementById('view'), there = C.Transforms.eastNorthUpToFixedFrame(V.fromDegrees(0, 0, 1e6)); export let gl = null;
const point = (p) => M.multiplyByPoint(there, new V(...p), new V()), way3 = (p) => M.multiplyByPointAsVector(there, new V(...p), new V());
function stage(from) {
  const s = new C.Scene({ canvas, scene3DOnly: true, msaaSamples: 1, contextOptions: { webgl: { antialias: false } } }), c = s.camera; gl = s.context._gl; s.backgroundColor = C.Color.BLACK; s.fog.enabled = false; s.highDynamicRange = false;
  c.frustum = new C.PerspectiveFrustum({ fov: 2 * Math.atan(1.5 * Math.tan(25 * Math.PI / 180)), aspectRatio: 1.5, near: 0.1, far: 1000 }); see(c, from); return s;
}
function see(c, from) {      // looks at the middle, y is up
  const l = Math.hypot(...from), f = from.map((x) => -x / l), r = [-f[2], 0, f[0]], k = Math.hypot(...r), right = r.map((x) => x / k), up = [right[1] * f[2] - right[2] * f[1], right[2] * f[0] - right[0] * f[2], right[0] * f[1] - right[1] * f[0]];
  c.position = point(from); c.direction = way3(f); c.up = way3(up); c.right = way3(right);
}
const look = new C.PerInstanceColorAppearance({ translucent: false, closed: true }), white = { color: C.ColorGeometryInstanceAttribute.fromColor(C.Color.WHITE) }, box = (x, y, z) => C.BoxGeometry.fromDimensions({ vertexFormat: C.PerInstanceColorAppearance.VERTEX_FORMAT, dimensions: new V(x, y, z) });
const ball = (r, a, b) => new C.EllipsoidGeometry({ vertexFormat: C.PerInstanceColorAppearance.VERTEX_FORMAT, radii: new V(r, r, r), slicePartitions: a, stackPartitions: b });
const moved = (p) => M.multiplyByTranslation(there, new V(...p), new M()), one = (geometry, p) => new C.Primitive({ geometryInstances: new C.GeometryInstance({ geometry, attributes: white }), appearance: look, asynchronous: false, modelMatrix: moved(p) });
const each = (s, n, shape, place) => { const all = s.primitives.add(new C.PrimitiveCollection()), l = []; for (let i = 0; i < n; i++) l.push(all.add(one(shape(i), place(i)))); return l; };
const together = (s, n) => { const geometry = box(1, 1, 1); return s.primitives.add(new C.Primitive({ geometryInstances: Array.from({ length: n }, (_, i) => new C.GeometryInstance({ geometry, attributes: white, modelMatrix: moved(at(i)) })), appearance: look, asynchronous: false })); };
export const ways = { turn: 1, wave: 1, groups: 0, look: 2, glass: 0, make: 2, shapes: 0, pick: 0 };
export function start(kind, n, way) {
  const s = stage(kind === 'wave' ? [0, 40, 90] : [0, 0, 120]), draw = () => { s.initializeFrame(); s.render(C.JulianDate.now()); }, b = box(1, 1, 1);
  if (kind === 'make') return () => { s.primitives.removeAll(); if (way) together(s, n); else each(s, n, () => b, at); draw(); };
  if (kind === 'wave') { const g = [b, ball(0.5, 16, 8), box(0.5, 2, 0.5), ball(0.7, 8, 6)], l = each(s, n, (i) => g[i & 3], () => [0, 0, 0]), p = [0, 0, 0], v = new V(); return (t) => { for (let i = 0; i < n; i++) { spot(i, t, p); V.fromElements(p[0], p[1], p[2], v); M.multiplyByTranslation(there, v, l[i].modelMatrix); } draw(); }; }
  const l = way ? [together(s, n)] : each(s, n, () => b, at); if (kind === 'look') return (t) => { see(s.camera, eye(t)); draw(); };
  const a = new C.Matrix3(), c = new C.Matrix3(), place = Array.from({ length: n }, (_, i) => new V(...at(i))), m = new M();
  return (t) => { C.Matrix3.fromRotationY(t * 0.5, c); for (let i = 0; i < n; i++) { C.Matrix3.fromRotationX(t + i, a); C.Matrix3.multiply(a, c, a); M.fromRotationTranslation(a, place[i], m); M.multiplyTransformation(there, m, l[i].modelMatrix); } draw(); };
}
