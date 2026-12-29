// three.js. way 0: a Mesh for every thing. way 1: what its handbook says about many things (InstancedMesh, or BatchedMesh where things have to be sorted, or left out when they aren't in view)
import * as T from '/three/build/three.module.js';
import { at, inGroup, spot, inPick, eye } from './scenes.js';
const canvas = document.getElementById('view'), R = new T.WebGLRenderer({ canvas }); R.setSize(300, 200, false); export const gl = R.getContext();
const o = new T.Object3D(), p3 = [0, 0, 0]; let old = null;
function stage(x, y, z) { const s = new T.Scene(), c = new T.PerspectiveCamera(50, 1.5, 0.1, 1000), l = new T.DirectionalLight(0xffffff, 3); l.position.set(5, 8, 6); s.add(l); c.position.set(x, y, z); c.lookAt(0, 0, 0); return [s, c]; }
const paint = new T.MeshStandardMaterial({ color: 0xffffff }), glassy = new T.MeshStandardMaterial({ color: 0xffffff, transparent: true, opacity: 0.5 }), cube = new T.BoxGeometry(1, 1, 1);
const batch = (n, shapes, m) => { const b = new T.BatchedMesh(n, shapes.reduce((a, g) => a + g.attributes.position.count, 0), shapes.reduce((a, g) => a + g.index.count, 0), m), ids = shapes.map((g) => b.addGeometry(g)); for (let i = 0; i < n; i++) b.addInstance(ids[i % ids.length]); return b; };
export const ways = { turn: 2, wave: 2, groups: 2, look: 2, glass: 2, make: 2, shapes: 1, pick: 1 };
export function start(kind, n, way) {
  if (kind === 'turn' || kind === 'look' || kind === 'glass' || kind === 'make') {
    const m = kind === 'glass' ? glassy : paint, build = () => {
      const [s, c] = stage(0, 0, 120), l = []; let all = null;
      if (!way) for (let i = 0; i < n; i++) { const x = new T.Mesh(cube, m); x.position.set(...at(i)); s.add(x); l.push(x); }
      else { all = kind === 'turn' || kind === 'make' ? new T.InstancedMesh(cube, m, n) : batch(n, [cube], m); for (let i = 0; i < n; i++) { o.position.set(...at(i)); o.rotation.set(0, 0, 0); o.updateMatrix(); all.setMatrixAt(i, o.matrix); } s.add(all); }
      return [s, c, l, all];
    };
    if (kind === 'make') return () => { if (old) { if (old.isInstancedMesh) old.dispose(); } const [s, c, , all] = build(); R.render(s, c); old = all; };
    const [s, c, l, all] = build(), place = Array.from({ length: n }, (_, i) => at(i));
    if (kind === 'turn') return way ? (t) => { for (let i = 0; i < n; i++) { const p = place[i]; o.position.set(p[0], p[1], p[2]); o.rotation.set(t + i, t * 0.5, 0); o.updateMatrix(); all.setMatrixAt(i, o.matrix); } all.instanceMatrix.needsUpdate = true; R.render(s, c); } : (t) => { for (let i = 0; i < n; i++) l[i].rotation.set(t + i, t * 0.5, 0); R.render(s, c); };
    return (t) => { c.position.set(...eye(t)); c.lookAt(0, 0, 0); R.render(s, c); };
  }
  if (kind === 'wave') {
    const [s, c] = stage(0, 40, 90), shapes = [cube, new T.SphereGeometry(0.5, 16, 8), new T.BoxGeometry(0.5, 2, 0.5), new T.SphereGeometry(0.7, 8, 6)], l = [];
    if (way) { const b = shapes.map((g) => new T.InstancedMesh(g, paint, Math.ceil(n / 4))); for (const x of b) { x.frustumCulled = false; s.add(x); } o.rotation.set(0, 0, 0); return (t) => { for (let i = 0; i < n; i++) { spot(i, t, p3); o.position.set(p3[0], p3[1], p3[2]); o.updateMatrix(); b[i & 3].setMatrixAt(i >> 2, o.matrix); } for (const x of b) x.instanceMatrix.needsUpdate = true; R.render(s, c); }; }
    for (let i = 0; i < n; i++) { const x = new T.Mesh(shapes[i & 3], paint); s.add(x); l.push(x); } return (t) => { for (let i = 0; i < n; i++) { spot(i, t, p3); l[i].position.set(p3[0], p3[1], p3[2]); } R.render(s, c); };
  }
  if (kind === 'groups') {
    const [s, c] = stage(0, 0, 120), g = [], l = [], count = Math.floor(n / 50);
    if (way) {      // (groups by hand: a matrix for each group, times the one of the thing in it)
      const all = new T.InstancedMesh(cube, paint, n - count), own = new T.Matrix4(), inside = []; for (let i = 0; i < n; i++) if (i % 50) inside.push(new T.Matrix4().makeTranslation(...inGroup(i))); s.add(all); const place = Array.from({ length: count }, (_, i) => at(50 * i));
      return (t) => { let k = 0; for (let i = 0; i < count; i++) { const p = place[i]; o.position.set(p[0], p[1], p[2]); o.rotation.set(t + 50 * i, t * 0.5, 0); o.updateMatrix(); for (let j = 0; j < 49; j++, k++) all.setMatrixAt(k, own.multiplyMatrices(o.matrix, inside[k])); } all.instanceMatrix.needsUpdate = true; R.render(s, c); };
    }
    for (let i = 0; i < n; i++) if (i % 50 === 0) { const x = new T.Group(); x.position.set(...at(i)); s.add(x); g.push(x); } else { const x = new T.Mesh(cube, paint); x.position.set(...inGroup(i)); g[g.length - 1].add(x); }
    return (t) => { for (let i = 0; i < g.length; i++) g[i].rotation.set(t + 50 * i, t * 0.5, 0); R.render(s, c); };
  }
  if (kind === 'shapes') return () => new T.TorusKnotGeometry(1, 0.3, 1024, 64, 2, 3).attributes.position.count + new T.SphereGeometry(1, 256, 128).attributes.position.count;
  if (kind === 'pick') {
    const [s, c] = stage(0, 0, 25), k = new T.TorusKnotGeometry(0.6, 0.2, 64, 8, 2, 3), r = new T.Raycaster(), v = new T.Vector2(); for (let i = 0; i < 1000; i++) { const x = new T.Mesh(k, paint); x.position.set(...inPick(i)); x.rotation.set(i, i * 0.5, 0); x.userData.i = i; s.add(x); } R.render(s, c);
    return () => { let a = 0; for (let i = 0; i < 100; i++) { v.set((i % 10 - 4.5) * 0.12, ((i / 10 | 0) - 4.5) * 0.15); r.setFromCamera(v, c); const h = r.intersectObjects(s.children, false)[0]; if (h) a += h.object.userData.i + h.point.distanceTo(c.position); } return a; };
  }
}
