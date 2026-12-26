// Every shape, matrix, view and tap must come out as in three.js. Needs three.js: `npm install three@0.188` beside this, or THREE=its folder.
import { createRequire } from 'module'; import fs from 'fs'; import path from 'path'; import { pathToFileURL, fileURLToPath } from 'url';
const require = createRequire(import.meta.url), here = path.dirname(fileURLToPath(import.meta.url)), root = path.join(here, '..');
const dir = process.env.THREE || path.join(root, 'node_modules', 'three'); if (!fs.existsSync(dir)) { console.error('three.js is not here: npm install three@0.188, or THREE=/its/folder'); process.exit(2); }
const T = await import(pathToFileURL(path.join(dir, 'build', 'three.module.js'))), S = require('../build.js').compiler();
let passed = 0, failed = 0; const ok = (name, bad) => { if (bad) { failed++; console.log('FAIL', name, bad); } else passed++; };
const near = (a, b, eps = 1e-6) => { if (a.length !== b.length) return `${a.length} numbers, not ${b.length}`; for (let i = 0; i < a.length; i++) if (!(Math.abs(a[i] - b[i]) <= eps * (1 + Math.abs(b[i])))) return `number ${i} is ${a[i]}, not ${b[i]}`; return ''; };

const shapes = [
  ['box(w,1.0,2.0,3.0)', new T.BoxGeometry(1, 2, 3)], ['box_of(w,1.5,0.5,2.0,2,3,4)', new T.BoxGeometry(1.5, 0.5, 2, 2, 3, 4)],
  ['plane(w,3.0,2.0,1,1)', new T.PlaneGeometry(3, 2)], ['plane(w,3.0,2.0,5,4)', new T.PlaneGeometry(3, 2, 5, 4)],
  ['sphere(w,1.0,32,16)', new T.SphereGeometry(1, 32, 16)], ['sphere(w,2.5,3,2)', new T.SphereGeometry(2.5, 3, 2)], ['circle(w,1.5,32)', new T.CircleGeometry(1.5, 32)], ['ring(w,0.5,1.0,32,3)', new T.RingGeometry(0.5, 1, 32, 3)],
  ['cylinder(w,1.0,1.0,1.0,32,1)', new T.CylinderGeometry(1, 1, 1, 32, 1)], ['cylinder(w,0.3,1.2,2.0,7,4)', new T.CylinderGeometry(0.3, 1.2, 2, 7, 4)], ['cone(w,1.0,2.0,12)', new T.ConeGeometry(1, 2, 12)], ['cylinder(w,1.0,0.0,2.0,9,3)', new T.CylinderGeometry(1, 0, 2, 9, 3)],
  ['capsule(w,0.5,1.5,4,8)', new T.CapsuleGeometry(0.5, 1.5, 4, 8)], ['capsule(w,1.0,1.0,8,24)', new T.CapsuleGeometry(1, 1, 8, 24)],
  ['torus(w,1.0,0.4,12,48)', new T.TorusGeometry(1, 0.4, 12, 48)], ['torus_knot(w,1.0,0.4,64,8,2,3)', new T.TorusKnotGeometry(1, 0.4, 64, 8, 2, 3)], ['torus_knot(w,0.7,0.2,50,5,3,5)', new T.TorusKnotGeometry(0.7, 0.2, 50, 5, 3, 5)],
  ['lathe(w,[0.0,0.0,1.0,0.5,0.6,1.5,0.2,2.0],12)', new T.LatheGeometry([[0, 0], [1, 0.5], [0.6, 1.5], [0.2, 2]].map((p) => new T.Vector2(...p)), 12)],
  ...[0, 1, 3].flatMap((d) => [['tetrahedron', T.TetrahedronGeometry], ['octahedron', T.OctahedronGeometry], ['dodecahedron', T.DodecahedronGeometry], ['icosahedron', T.IcosahedronGeometry]].map(([n, G]) => [`${n}(w,1.3,${d})`, new G(1.3, d)])),
];
const src = `import three
fn world() -> three.World { three.world() }
${shapes.map(([s], i) => `fn s${i}(w: three.World) -> int { three.${s} }`).join('\n')}
fn add(w: three.World, shape: int, into: int, v: [float]) -> int {
  if len(w.paints) == 0 { let p = three.paint(w, 0xffffff) }
  let id = three.mesh(w, shape, 0)
  if into >= 0 { three.put(w, into, id) }
  three.place(w, id, v[0] or 0.0, v[1] or 0.0, v[2] or 0.0); three.turn(w, id, v[3] or 0.0, v[4] or 0.0, v[5] or 0.0); three.size(w, id, v[6] or 0.0, v[7] or 0.0, v[8] or 0.0)
  id
}
fn put(w: three.World, into: int, id: int) { three.put(w, into, id) }
fn spin(w: three.World, id: int, x: float, y: float, z: float, a: float) { three.spin(w, id, three.v3(x, y, z), a) }
fn face(w: three.World, id: int, x: float, y: float, z: float) { three.face(w, id, x, y, z) }
fn between(a: [float], b: [float], t: float) -> [float] {
  let q = three.between(three.turn_of(a[0] or 0.0, a[1] or 0.0, a[2] or 0.0), three.turn_of(b[0] or 0.0, b[1] or 0.0, b[2] or 0.0), t)
  [q.x, q.y, q.z, q.w]
}
fn view(w: three.World, e: [float], t: [float], wide: float, flat: float, least: float) {
  three.wide(w, least)
  three.eye(w, e[0] or 0.0, e[1] or 0.0, e[2] or 0.0); three.look_at(w, t[0] or 0.0, t[1] or 0.0, t[2] or 0.0)
  if flat > 0.0 { three.flat_lens(w, flat, 0.1, 200.0) } else { three.lens(w, 50.0, 0.1, 200.0) }
  three.input(w, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, wide, 1.0])
  three.prepare(w)
}
fn pick(w: three.World, x: float, y: float) -> [float] { let h = three.pick(w, x, y); [float(h.thing), h.far, h.place.x, h.place.y, h.place.z, h.out.x, h.out.y, h.out.z] }
fn color(c: int) -> [float] { let v = three.color_of(c); [v.x, v.y, v.z] }
fn mesh(w: three.World, shape: int, paint: int) -> int { three.mesh(w, shape, paint) }
fn new_paint(w: three.World) -> int { three.paint(w, 0x123456) }
fn reshape(w: three.World, id: int, shape: int) { three.reshape(w, id, shape) }
fn repaint(w: three.World, id: int, paint: int) { three.repaint(w, id, paint) }
fn wheel(w: three.World, by: float, flat: float) -> [float] {
  three.eye(w, 3.0, 4.0, 12.0); three.look_at(w, 0.0, 0.0, 0.0)
  if flat > 0.0 { three.flat_lens(w, flat, 0.1, 200.0) } else { three.lens(w, 50.0, 0.1, 200.0) }
  three.input(w, [0.0, 0.0, 0.0, 0.0, 0.0, by, 0.0, 1.0, 1.0]); three.orbit(w)
  let e = three.eye_of(w)
  [e.x, e.y, e.z, w.camera[12] or 0.0]
}
`;
const modules = { three: fs.readFileSync(path.join(root, 'three.sp'), 'utf8') }, errors = S.compile(src, { modules, wasm: false }).errors;
if (errors.length) { console.log(errors.map((e) => S.report(src, e, 'test.sp', modules)).join('\n')); process.exit(1); }
const { fns, skipped } = await S.open(src, { modules }); if (skipped && skipped.length) { console.log(skipped); process.exit(1); }
const w = fns.world(), ids = [];
shapes.forEach(([name, g], i) => {
  const v0 = w.verts.length / 8, t0 = w.tris.length, id = ids[i] = Number(fns[`s${i}`](w)), v = w.verts.read().slice(v0 * 8), t = Array.from(w.tris.read().slice(t0), (x) => Number(x) - v0), n = v.length / 8;
  const want = []; for (let k = 0; k < g.attributes.position.count; k++) want.push(...['position', 'normal'].flatMap((a) => [0, 1, 2].map((j) => g.attributes[a].array[3 * k + j])), g.attributes.uv.array[2 * k], g.attributes.uv.array[2 * k + 1]);
  ok(`${name} corners`, near(v, want, 2e-6)); ok(`${name} triangles`, near(t, g.index ? [...g.index.array] : [...Array(n).keys()], 0));
  g.computeBoundingSphere(); const b = w.balls.read().slice(4 * id); ok(`${name} ball`, b[3] > g.boundingSphere.radius * 1.2 + 1e-6 ? `radius ${b[3]}, three.js has ${g.boundingSphere.radius}` : '');
});

// a forest of things in each other
let seed = 7; const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648, r = (a, b) => a + (b - a) * rnd();
const scene = new T.Scene(), things = [], mat = new T.MeshBasicMaterial(), nothing = new Set([2, 3, 6, 7]);
for (let i = 0; i < 160; i++) {
  const s = Math.floor(rnd() * shapes.length), into = i && rnd() < 0.6 ? Math.floor(rnd() * i) : -1, v = [r(-6, 6), r(-6, 6), r(-6, 6), r(-3, 3), r(-3, 3), r(-3, 3), r(0.4, 1.4), r(0.4, 1.4), r(0.4, 1.4)], m = new T.Mesh(shapes[s][1], mat);
  m.position.set(...v.slice(0, 3)); m.rotation.set(...v.slice(3, 6)); m.scale.set(...v.slice(6)); (into < 0 ? scene : things[into]).add(m); things.push(m); ok(`thing ${i}`, Number(fns.add(w, ids[s], into, v)) !== i ? 'another number' : '');
}
for (let k = 0; k < 60; k++) {   // moved to another group, turned on, turned towards something
  const i = Math.floor(rnd() * 160), j = Math.floor(rnd() * 160), a = [r(-1, 1), r(-1, 1), r(-1, 1)];
  let up = things[j]; while (up && up !== things[i]) up = up.parent; if (!up) { things[j].add(things[i]); fns.put(w, j, i); }
  things[i].rotateOnAxis(new T.Vector3(...a).normalize(), 0.7); fns.spin(w, i, ...a, 0.7);
  if (k % 3 === 0) { const q = new T.Object3D(); q.position.copy(things[j].position); q.lookAt(1, 2, 3); things[j].quaternion.copy(q.quaternion); fns.face(w, j, 1, 2, 3); }
}
const views = [[[0, 3, 30], [0, 0, 0], 1.5, 0], [[12, -9, 4], [1, 2, 3], 0.6, 0], [[0, 25, 0.001], [0, 0, 0], 1, 0], [[20, 14, 9], [0, 1, 0], 1.8, 18], [[0, 3, 30], [0, 0, 0], 0.5, 0, 1.2], [[0, 3, 30], [0, 0, 0], 1.5, 0, 1.2], [[20, 14, 9], [0, 1, 0], 0.6, 18, 1.5]];
for (const [eye, to, wide, flat, least = 0] of views) {   // (least: what a narrow screen has to show at least, by a wider angle)
  const more = Math.max(1, least / wide), high = flat * more, angle = more === 1 ? 50 : Math.atan(Math.tan(25 * Math.PI / 180) * more) * 360 / Math.PI;
  const cam = flat ? new T.OrthographicCamera(-high * wide / 2, high * wide / 2, high / 2, -high / 2, 0.1, 200) : new T.PerspectiveCamera(angle, wide, 0.1, 200); cam.position.set(...eye); cam.lookAt(...to); cam.updateMatrixWorld(); scene.updateMatrixWorld(); fns.view(w, eye, to, wide, flat, least);
  const all = w.matrix.read(), want = things.flatMap((m) => { const e = m.matrixWorld.elements; return [e[0], e[1], e[2], e[4], e[5], e[6], e[8], e[9], e[10], e[12], e[13], e[14]]; });
  ok(`view from ${eye}: things`, near(all, want, 1e-9)); ok(`view from ${eye}: camera`, near(w.view.read(), cam.matrixWorldInverse.elements, 1e-9)); ok(`view from ${eye}: lens`, near(w.proj.read(), cam.projectionMatrix.elements, 1e-9));
  // nothing that three.js draws may be missing
  const f = new T.Frustum().setFromProjectionMatrix(new T.Matrix4().multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse)), runs = Array.from(w.runs.read(), Number); let drawn = 0; for (let i = 0; i < runs.length; i += 7) drawn += runs[i + 5];
  const v = new T.Vector3(), really = things.filter((m) => { const p = m.geometry.attributes.position; for (let i = 0; i < p.count; i++) if (f.containsPoint(v.fromBufferAttribute(p, i).applyMatrix4(m.matrixWorld))) return true; }).length;
  ok(`view from ${eye}: in view`, drawn < really || drawn > things.length ? `${drawn} drawn, ${really} have a corner in view` : '');
  const ray = new T.Raycaster(); let hits = 0;
  for (let k = 0; k < 150; k++) {
    const x = r(-0.7, 0.7), y = r(-0.7, 0.7); ray.setFromCamera(new T.Vector2(x, y), cam); if (flat) { ray.ray.origin.set(x, y, -1).unproject(cam); }
    const e = new T.Vector3(...eye), h = ray.intersectObject(scene, true)[0], g = fns.pick(w, x, y).read();
    if (!h) { ok(`tap ${k}`, g[0] !== -1 ? `hit ${g[0]}, three.js hits nothing` : ''); continue; }
    hits++; const n = h.face.normal.clone().applyNormalMatrix(new T.Matrix3().getNormalMatrix(h.object.matrixWorld)), far = flat ? h.point.clone().sub(e).dot(cam.getWorldDirection(new T.Vector3())) : h.point.distanceTo(e);
    ok(`tap ${k} from ${eye}`, near([...g], [things.indexOf(h.object), far, h.point.x, h.point.y, h.point.z, n.x, n.y, n.z], 1e-4));
  }
  ok(`view from ${eye}: taps`, hits < 20 ? `only ${hits} of 150 hit something` : '');
}
for (let k = 0; k < 50; k++) { const a = [r(-3, 3), r(-3, 3), r(-3, 3)], b = k % 5 ? [r(-3, 3), r(-3, 3), r(-3, 3)] : a.map((x) => x + 0.001), t = rnd(), q = (v) => new T.Quaternion().setFromEuler(new T.Euler(...v)); ok(`between ${k}`, near(fns.between(a, b, t).read(), q(a).slerp(q(b), t).toArray(), 1e-6)); }
// what's drawn in one go: things with the same shape and paint, whatever way they came to have them
const g = fns.world(), kinds = new Map(), has = [], kindOf = (s, p) => { const k = `${s} ${p}`; if (!kinds.has(k)) kinds.set(k, kinds.size); return kinds.get(k); }; for (const s of [0, 3, 6, 9]) fns[`s${s}`](g); for (let i = 0; i < 12; i++) fns.new_paint(g);
for (let i = 0; i < 300; i++) { const s = Math.floor(rnd() * 4), p = Math.floor(rnd() * rnd() * 12), id = Math.floor(rnd() * has.length), how = has.length < 9 ? 0 : i % 3; if (how === 0) { fns.mesh(g, s, p); has.push([s, p, kindOf(s, p)]); } else { fns[how === 1 ? 'reshape' : 'repaint'](g, id, how === 1 ? s : p); has[id][how - 1] = how === 1 ? s : p; has[id][2] = kindOf(...has[id]); } }
ok('kinds of things', near(Array.from(g.kind.read(), Number), has.map((h) => h[2]), 0)); ok('their shapes and paints', near(Array.from(g.kinds.read(), Number), [...kinds.keys()].flatMap((k) => k.split(' ').map(Number)), 0));
// the wheel: nearer, or in a flat view less of it
const further = Math.exp(0.3), away = [3, 4, 12]; ok('the wheel', near(fns.wheel(w, 300, 0).read(), [...away.map((x) => x * further), 0])); ok('the wheel in a flat view', near(fns.wheel(w, 300, 10).read(), [...away, 10 * further]));
for (const c of [0, 0xffffff, 0xff6347, 0x0a0b0c, 0x336699]) ok(`colour ${c}`, near(fns.color(c).read(), new T.Color(c).toArray(), 1e-6));
console.log(`${passed} passed, ${failed} failed`); process.exit(failed ? 1 : 0);
