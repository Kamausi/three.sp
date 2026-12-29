// Babylon.js. way 0: an instance for every thing (createInstance), as its handbook does it. way 1: thin instances, whose matrices the page works out itself
import { at, inGroup, spot, inPick, eye, ray, knot } from './scenes.js';
await new Promise((ok) => { const s = document.createElement('script'); s.src = '/babylonjs/babylon.js'; s.onload = ok; document.head.append(s); });
const B = window.BABYLON, canvas = document.getElementById('view'), E = new B.Engine(canvas, false, { stencil: false }); E.setSize(300, 200); export const gl = E._gl;
const V = B.Vector3, p3 = [0, 0, 0]; let old = null;
function stage(x, y, z) { const s = new B.Scene(E); s.useRightHandedSystem = true; const c = new B.FreeCamera('c', new V(x, y, z), s); c.fov = 50 * Math.PI / 180; c.minZ = 0.1; c.maxZ = 1000; c.setTarget(V.Zero()); new B.DirectionalLight('l', new V(-5, -8, -6), s); s.skipPointerMovePicking = true; s.autoClear = true; return [s, c]; }
const paint = (s, a = 1) => { const m = new B.StandardMaterial('m', s); m.alpha = a; return m; }, cube = (s, w = 1, h = 1, d = 1) => B.MeshBuilder.CreateBox('b', { width: w, height: h, depth: d }, s), ball = (s, r, k) => B.MeshBuilder.CreateSphere('s', { diameter: 2 * r, segments: k }, s);
const many = (m, n) => { const b = new Float32Array(16 * n); m.thinInstanceSetBuffer('matrix', b, 16, false); m.alwaysSelectAsActiveMesh = true; return b; };
export const ways = { turn: 2, wave: 2, groups: 2, look: 2, glass: 1, make: 2, shapes: 1, pick: 1 };
export function start(kind, n, way) {
  if (kind === 'turn' || kind === 'look' || kind === 'glass' || kind === 'make') {
    const build = () => {
      const [s, c] = stage(0, 0, 120), m = cube(s), l = []; m.material = paint(s, kind === 'glass' ? 0.5 : 1); let b = null;
      if (way) { b = many(m, n); const x = new B.Matrix(); for (let i = 0; i < n; i++) { B.Matrix.TranslationToRef(...at(i), x); x.copyToArray(b, 16 * i); } m.thinInstanceBufferUpdated('matrix'); }
      else { m.isVisible = false; for (let i = 0; i < n; i++) { const x = kind === 'glass' ? m.clone('x') : m.createInstance('x'); if (kind === 'glass') x.isVisible = true; x.position.set(...at(i)); l.push(x); } }
      return [s, c, l, b, m];
    };
    if (kind === 'make') return () => { const [s] = build(); s.render(); if (old) old.dispose(); old = s; };
    const [s, c, l, b, m] = build(), place = Array.from({ length: n }, (_, i) => at(i)), x = new B.Matrix(), q = new B.Quaternion(), one = V.One(), v = new V();
    if (kind === 'turn') return way ? (t) => { for (let i = 0; i < n; i++) { const p = place[i]; B.Quaternion.RotationYawPitchRollToRef(t * 0.5, t + i, 0, q); v.set(p[0], p[1], p[2]); B.Matrix.ComposeToRef(one, q, v, x); x.copyToArray(b, 16 * i); } m.thinInstanceBufferUpdated('matrix'); s.render(); }
      : (t) => { for (let i = 0; i < n; i++) l[i].rotation.set(t + i, t * 0.5, 0); s.render(); };
    return (t) => { c.position.set(...eye(t)); c.setTarget(V.Zero()); s.render(); };
  }
  if (kind === 'wave') {
    const [s] = stage(0, 40, 90), m = [cube(s), ball(s, 0.5, 6), cube(s, 0.5, 2, 0.5), ball(s, 0.7, 3)], l = [], mat = paint(s); for (const x of m) x.material = mat;
    if (way) { const b = m.map((x) => many(x, Math.ceil(n / 4))), x = new B.Matrix(); return (t) => { for (let i = 0; i < n; i++) { spot(i, t, p3); B.Matrix.TranslationToRef(p3[0], p3[1], p3[2], x); x.copyToArray(b[i & 3], 16 * (i >> 2)); } for (const x of m) x.thinInstanceBufferUpdated('matrix'); s.render(); }; }
    for (const x of m) x.isVisible = false; for (let i = 0; i < n; i++) l.push(m[i & 3].createInstance('x')); return (t) => { for (let i = 0; i < n; i++) { spot(i, t, p3); l[i].position.set(p3[0], p3[1], p3[2]); } s.render(); };
  }
  if (kind === 'groups') {
    const [s] = stage(0, 0, 120), m = cube(s), g = [], count = Math.floor(n / 50); m.material = paint(s);
    if (way) {
      const b = many(m, n - count), inside = [], x = new B.Matrix(), y = new B.Matrix(), q = new B.Quaternion(), one = V.One(), v = new V(), place = Array.from({ length: count }, (_, i) => at(50 * i)); for (let i = 0; i < n; i++) if (i % 50) inside.push(B.Matrix.Translation(...inGroup(i)));
      return (t) => { let k = 0; for (let i = 0; i < count; i++) { const p = place[i]; B.Quaternion.RotationYawPitchRollToRef(t * 0.5, t + 50 * i, 0, q); v.set(p[0], p[1], p[2]); B.Matrix.ComposeToRef(one, q, v, x); for (let j = 0; j < 49; j++, k++) { inside[k].multiplyToRef(x, y); y.copyToArray(b, 16 * k); } } m.thinInstanceBufferUpdated('matrix'); s.render(); };
    }
    m.isVisible = false; for (let i = 0; i < n; i++) if (i % 50 === 0) { const x = new B.TransformNode('g', s); x.position.set(...at(i)); g.push(x); } else { const x = m.createInstance('x'); x.position.set(...inGroup(i)); x.parent = g[g.length - 1]; }
    return (t) => { for (let i = 0; i < g.length; i++) g[i].rotation.set(t + 50 * i, t * 0.5, 0); s.render(); };
  }
  if (kind === 'shapes') { const [s] = stage(0, 0, 5); let a, b; return () => { if (a) { a.dispose(); b.dispose(); } a = B.MeshBuilder.CreateTorusKnot('k', { radius: 1, tube: 0.3, radialSegments: 1024, tubularSegments: 64, p: 2, q: 3 }, s); b = B.MeshBuilder.CreateSphere('s', { diameter: 2, segments: 126 }, s); return a.getTotalVertices() + b.getTotalVertices(); }; }
  if (kind === 'pick') {
    const [s, c] = stage(0, 0, 25), k = new B.Mesh('k', s), g = knot(0.6, 0.2, 64, 8, 2, 3), d = new B.VertexData(); d.positions = g.pos; d.normals = g.nor; d.indices = g.ind; d.applyToMesh(k); k.material = paint(s); k.isVisible = false;
    for (let i = 0; i < 1000; i++) { const x = k.createInstance('x'); x.position.set(...inPick(i)); x.rotationQuaternion = B.Quaternion.RotationAxis(V.Right(), i).multiply(B.Quaternion.RotationAxis(V.Up(), i * 0.5)); x.metadata = i; } s.render(); const rays = Array.from({ length: 100 }, (_, i) => new B.Ray(new V(0, 0, 25), new V(...ray(i)), 1000));
    return () => { let a = 0; for (const r of rays) { const h = s.pickWithRay(r); if (h && h.hit) a += h.pickedMesh.metadata + h.distance; } return a; };
  }
}
