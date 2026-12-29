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
fn matrices(w: three.World) -> [float] { let all: [float] = []; for i in 0..len(w.kind) { for x in three.matrix_of(w, i) { push(all, x) } } all }
# one change to one thing
fn change(w: three.World, what: int, i: int, v: [float]) {
  let x = v[0] or 0.0; let y = v[1] or 0.0; let z = v[2] or 0.0; let k = floor(v[3] or 0.0)
  if what == 0 { three.place(w, i, x, y, z) } else if what == 1 { three.move(w, i, x, y, z) } else if what == 2 { three.size(w, i, x, y, z) } else if what == 3 { three.turn(w, i, x, y, z) }
  else if what == 4 { three.spin(w, i, three.v3(x, y, z), 0.7) } else if what == 5 { three.show(w, i, k == 1) } else if what == 6 { three.put(w, k, i) } else if what == 7 { three.tint(w, i, k) }
  else if what == 8 { three.reshape(w, i, k) } else { three.repaint(w, i, k) }
}
fn new_group(w: three.World) -> int { three.group(w) }
fn glass(w: three.World, p: int) { three.solid(w, p, 0.5) }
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
const modules = { three: fs.readFileSync(path.join(root, 'three.spr'), 'utf8') }, errors = S.compile(src, { modules, wasm: false }).errors;
if (errors.length) { console.log(errors.map((e) => S.report(src, e, 'test.spr', modules)).join('\n')); process.exit(1); }
const { fns, skipped } = await S.open(src, { modules }); if (skipped && skipped.length) { console.log(skipped); process.exit(1); }
// the numbers that go to the graphics card: 16 for each thing, of 32 bits, 1024 things in a piece. Twelve of them are its matrix. (A piece in which everything has only been
// placed has no rows: there's one for all of them, and each has 16 bytes with a 1 and its place)
const f32 = (b, at = 0, many = b.byteLength - at >> 2) => new Float32Array(b.buffer, b.byteOffset + at, many), bareAt = (w, i) => w.rows.at(i).length === 0;
const rowsOf = (w, many) => { const all = []; for (let i = 0; i < many; i++) { const k = i >> 10, j = i & 1023; if (bareAt(w, k)) all.push(...f32(w.bare.view(), 0, 8), ...f32(w.places.at(k).view(), 16 * j, 4)); else all.push(...f32(w.rows.at(k).view(), 64 * j, 12)); } return all; };
const w = fns.world(), ids = [];
shapes.forEach(([name, g], i) => {
  const id = ids[i] = Number(fns[`s${i}`](w)), v = Array.from(new Float32Array(w.verts.at(id).read().buffer)), n = v.length / 8, first = Number(w.shapes.read()[4 * id + 3]), t = Array.from(new Int32Array(w.tris.at(id).read().buffer), (x) => x - first);
  const want = []; for (let k = 0; k < g.attributes.position.count; k++) want.push(...['position', 'normal'].flatMap((a) => [0, 1, 2].map((j) => g.attributes[a].array[3 * k + j])), g.attributes.uv.array[2 * k], g.attributes.uv.array[2 * k + 1]);
  ok(`${name} corners`, near(v, want, 2e-6)); ok(`${name} triangles`, near(t, g.index ? [...g.index.array] : [...Array(n).keys()], 0));
  g.computeBoundingSphere(); const b = w.balls.read().slice(4 * id); let far = 0; for (let k = 0; k < v.length; k += 8) far = Math.max(far, Math.hypot(v[k] - b[0], v[k + 1] - b[1], v[k + 2] - b[2]));
  ok(`${name} is within its ball`, far > b[3] * (1 + 1e-7) + 1e-12 ? `${far} from its middle, ${b[3]} for the ball` : ''); ok(`${name} ball`, b[3] > g.boundingSphere.radius * 1.2 + 1e-6 ? `radius ${b[3]}, three.js has ${g.boundingSphere.radius}` : '');
});

// three.js asks first whether a ray meets a ball around the thing, and that ball is too small for what's sheared (turned, in a group that's wider than high):
// it overlooks some of those. Here it has to look at every triangle
for (const [, g] of shapes) g.boundingSphere.radius = Infinity;

// a forest of things in each other
let seed = Number(process.argv[2] || 7); const rnd = () => { let x = seed = seed + 0x6D2B79F5 | 0; x = Math.imul(x ^ x >>> 15, x | 1); x ^= x + Math.imul(x ^ x >>> 7, x | 61); return ((x ^ x >>> 14) >>> 0) / 2 ** 32; }, r = (a, b) => a + (b - a) * rnd();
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
  const all = fns.matrices(w).read(), want = things.flatMap((m) => { const e = m.matrixWorld.elements; return [e[0], e[1], e[2], e[4], e[5], e[6], e[8], e[9], e[10], e[12], e[13], e[14]]; });
  ok(`view from ${eye}: things`, near(all, want, 1e-9)); ok(`view from ${eye}: what's drawn`, near(rowsOf(w, things.length), want, 2e-6)); ok(`view from ${eye}: camera`, near(w.view.read(), cam.matrixWorldInverse.elements, 1e-9)); ok(`view from ${eye}: lens`, near(w.proj.read(), cam.projectionMatrix.elements, 1e-9));
  // nothing that three.js draws may be missing
  const f = new T.Frustum().setFromProjectionMatrix(new T.Matrix4().multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse)), runs = Array.from(w.runs.read(), Number); let drawn = 0; for (let i = 0; i < runs.length; i += 8) drawn += runs[i + 5];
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
  ok(`view from ${eye}: taps`, hits < 10 ? `only ${hits} of 150 hit something` : '');
}
for (let k = 0; k < 50; k++) { const a = [r(-3, 3), r(-3, 3), r(-3, 3)], b = k % 5 ? [r(-3, 3), r(-3, 3), r(-3, 3)] : a.map((x) => x + 0.001), t = rnd(), q = (v) => new T.Quaternion().setFromEuler(new T.Euler(...v)); ok(`between ${k}`, near(fns.between(a, b, t).read(), q(a).slerp(q(b), t).toArray(), 1e-6)); }
// what's drawn in one go: things with the same shape and paint, whatever way they came to have them
const g = fns.world(), kinds = new Map(), has = [], kindOf = (s, p) => { const k = `${s} ${p}`; if (!kinds.has(k)) kinds.set(k, kinds.size); return kinds.get(k); }; for (const s of [0, 3, 6, 9]) fns[`s${s}`](g); for (let i = 0; i < 12; i++) fns.new_paint(g);
for (let i = 0; i < 300; i++) { const s = Math.floor(rnd() * 4), p = Math.floor(rnd() * rnd() * 12), id = Math.floor(rnd() * has.length), how = has.length < 9 ? 0 : i % 3; if (how === 0) { fns.mesh(g, s, p); has.push([s, p, kindOf(s, p)]); } else { fns[how === 1 ? 'reshape' : 'repaint'](g, id, how === 1 ? s : p); has[id][how - 1] = how === 1 ? s : p; has[id][2] = kindOf(...has[id]); } }
ok('kinds of things', near(Array.from(g.kind.read(), Number), has.map((h) => h[2]), 0)); ok('their shapes and paints', near(Array.from(g.kinds.read(), Number), [...kinds.keys()].flatMap((k) => k.split(' ').map(Number)), 0));
// What the graphics card has, if it only gets what the lists say has changed, just as `send` in host.js does it.
const newCard = () => ({ has: new Uint8Array(0), seen: undefined, whole: 0, parts: 0, bytes: 0, quiet: 0 }), feed = (card, w) => {
  const flags = Array.from(w.flags.read(), Number), drawn = w.drawn.at(0).view(), part = (from, to) => { card.has.set(drawn.subarray(from, to), from); card.bytes += Math.min(to, drawn.length) - from; };
  if (card.has.length !== drawn.length || flags[5] || flags[4] > card.seen + 1) { card.has = new Uint8Array(drawn.length).fill(0xcd); const r = Array.from(w.runs.read(), Number); for (let i = 0; i < r.length; i += 8) part(16 * r[i + 4], 16 * (r[i + 4] + r[i + 5] * r[i + 7])); card.whole++; }
  else if (flags[4] !== card.seen) { const l = Array.from(w.sends.read(), Number); for (let i = 0; i < l.length; i += 2) part(l[i], l[i + 1]); card.parts++; } else card.quiet++;
  card.seen = flags[4]; return f32(card.has);
};
// The 16 numbers of a row, where a thing that only has a place is as its shape is.
const rowAt = (d, runs, k, j) => { const at = 4 * (runs[k + 4] + runs[k + 7] * j); return runs[k + 7] === 4 ? d.slice(at, at + 16) : [1, 0, 0, 0, 1, 0, 0, 0, 1, d[at + 1], d[at + 2], d[at + 3], 1, 1, 1, 0]; };
// a crowd that changes from frame to frame: 3000 things, many of them in groups. Every row for the graphics card, what's drawn, and in which order. And a plain one, where things
// are only placed: a piece of 1024 gets rows of its own once something in it is turned, sized or tinted, and all of them do once anything is in a group
for (const plain of [false, true]) {
  const name = plain ? 'plain crowd' : 'crowd', c = fns.world(), scene = new T.Scene(), all = [], N = 3000, used = [0, 3, 6, 10, 16], colors = new Map(), light = new Map([...Array(256).keys()].map((b) => [Math.fround(b / 255 <= 0.04045 ? b / 255 / 12.92 : Math.pow((b / 255 + 0.055) / 1.055, 2.4)), b]));
  for (const s of used) fns[`s${s}`](c); for (let i = 0; i < 6; i++) { fns.new_paint(c); if (i > 3) fns.glass(c, i); }
  const paintColor = (i, col) => { if (all[i].color !== undefined) colors.delete(all[i].color); all[i].color = col; colors.set(col, i); fns.change(c, 7, i, [0, 0, 0, col]); }; let nextColor = 1;
  const add = () => {
    const i = all.length, group = !plain && rnd() < 0.06, m = new T.Object3D(), s = Math.floor(rnd() * used.length), p = Math.floor(rnd() * 6); scene.add(m); all.push({ m, group, s, p, size: [1, 1, 1] }); if (Number(group ? fns.new_group(c) : fns.mesh(c, s, p)) !== i) throw new Error('another number'); if (!group && !plain) paintColor(i, nextColor++);
    const v = [r(-40, 40), r(-12, 12), r(-40, 40)]; m.position.set(...v); fns.change(c, 0, i, [...v, 0]); if (plain || i < N / 3) return; if (rnd() < 0.4) change(3, i); if (rnd() < 0.3) change(2, i); if (rnd() < 0.5) change(6, i);
  };
  const change = (what, i) => {
    const q = all[i], m = q.m; let v = [r(-3, 3), r(-3, 3), r(-3, 3), 0];
    if (what === 0) m.position.set(...v); else if (what === 1) m.position.add(new T.Vector3(...v)); else if (what === 2) { v = [r(0.3, 1.8), r(0.3, 1.8), rnd() < 0.1 ? -1.2 : r(0.3, 1.8), 0]; if (rnd() < 0.2) v = [1, 1, v[2], 0]; m.scale.set(...v); q.size = v.slice(0, 3); } else if (what === 3) m.rotation.set(v[0], v[1], v[2]);
    else if (what === 4) m.rotateOnAxis(new T.Vector3(...v).normalize(), 0.7); else if (what === 5) { v[3] = rnd() < 0.7 ? 1 : 0; m.visible = v[3] === 1; }
    else if (what === 6) { let into = rnd() < 0.2 ? -1 : Math.floor(rnd() * all.length); for (let k = 0; into >= 0 && !all[into].group && k < 40; k++) into = (into + 1) % all.length; let up = into < 0 ? null : all[into].m, deep = 0; while (up && up !== m) { up = up.parent; deep++; } if (up || deep > 6) return; (into < 0 ? scene : all[into].m).add(m); v[3] = into; }
    else if (what === 7) { if (!q.group) paintColor(i, nextColor++); return; } else if (what === 8) { if (q.group) return; q.s = v[3] = Math.floor(rnd() * used.length); } else { if (q.group) return; q.p = v[3] = Math.floor(rnd() * 6); }
    fns.change(c, what, i, v);
  };
  for (let i = 0; i < N / 2; i++) add(); const need = used.map((s) => { const p = shapes[s][1].attributes.position; let far = 0; for (let k = 0; k < p.count; k++) far = Math.max(far, Math.hypot(p.getX(k), p.getY(k), p.getZ(k))); return far; });      // (how far a thing's corners are from its place)
  const far = used.map((s, k) => { const g = shapes[s][1]; g.computeBoundingSphere(); const b = g.boundingSphere; return Math.max(need[k], b.center.length() + b.radius) * 1.0001; });      // (and what three.js takes that for)
  let drawnAtAll = 0, seen = new Set(), own = [], beyond = 0; const card = newCard();      // (own: the pieces that need rows)
  for (let frame = 0; frame < 52; frame++) {      // (the last twelve: nothing changes any more, not even the camera)
    const rest = frame >= 40, strict = frame > 50; if (frame === 13) { const i = all.length, m = new T.Object3D(); all.push({ m, group: false, s: 0, p: 0 }); (all.find((q) => q.group && q.m.visible) || {}).m; scene.add(m); fns.mesh(c, 0, 0); m.position.set(1, 2, 3); fns.change(c, 0, i, [1, 2, 3, 0]); if (!plain) paintColor(i, nextColor++); }      // only one new thing, and nobody's put anywhere
    if (frame === 3 || frame === 20) while (all.length < (frame === 3 ? N * 0.8 : N)) add(); const what = plain ? [0, 1, 1, 5, 8, 9, 0, 1, 5, 9][frame % 10] : frame % 10, groups = all.flatMap((q, i) => (q.group ? [i] : []));
    for (let k = rest || frame % 7 === 4 ? 0 : what > 7 ? 400 : 60; k > 0; k--) change(k % 6 === 0 && !plain ? Math.floor(rnd() * 10) : what, k % 3 || plain ? Math.floor(rnd() * all.length) : groups[Math.floor(rnd() * groups.length)]);      // now and then nothing changes at all
    if (plain) {
      if (frame === 8) { change(3, 1100); own = [1]; } if (frame === 11) { change(2, 1023); own = [0, 1]; } if (frame === 24) { paintColor(2048, nextColor++); own = [0, 1, 2]; }
      if (frame === 30) { while (all.length < 5000) add(); } if (frame === 34) { const i = all.length, m = new T.Object3D(); scene.add(m); all.push({ m, group: true, s: 0, p: 0 }); fns.new_group(c); all[4200].m.removeFromParent(); m.add(all[4200].m); fns.change(c, 6, 4200, [0, 0, 0, i]); change(0, i); own = [0, 1, 2, 3, 4]; }
    }
    const turn = Math.min(frame, 40) * 0.4, cam = new T.PerspectiveCamera(50, 1.6, 0.1, 200), away = frame % 3 || rest ? 30 : 150, eye = [away * Math.sin(turn), 6, away * Math.cos(turn)]; cam.position.set(...eye); cam.lookAt(0, 0, 0); cam.updateMatrixWorld(); scene.updateMatrixWorld(); fns.view(c, eye, [0, 0, 0], 1.6, 0, 0);
    const isShown = ({ m }) => { for (; m !== scene; m = m.parent) if (!m.visible) return false; return true; }, FAR = Math.fround(1e30);      // (what's hidden is far away)
    const want = all.flatMap((q) => { const e = q.m.matrixWorld.elements, x = isShown(q) ? [e[12], e[13], e[14]] : [FAR, FAR, FAR]; return q.group ? [] : [e[0], e[1], e[2], e[4], e[5], e[6], e[8], e[9], e[10], ...x]; }), rows = rowsOf(c, all.length), have = all.flatMap(({ group }, i) => (group ? [] : rows.slice(12 * i, 12 * i + 12))); ok(`${name}, frame ${frame}: rows`, near(have, want, 4e-6));
    if (plain) ok(`${name}, frame ${frame}: which pieces have rows`, near([0, 1, 2, 3, 4].filter((i) => i < c.rows.length && !bareAt(c, i)), own, 0));
    const byPlace = new Map(plain ? all.flatMap(({ group }, i) => (group ? [] : [[rows.slice(12 * i + 9, 12 * i + 12).join(), i]])) : []);
    const f = new T.Frustum().setFromProjectionMatrix(new T.Matrix4().multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse)), runs = Array.from(c.runs.read(), Number), d = feed(card, c), drawn = new Map(), place = new T.Vector3(); let wrong = '', deep = Infinity;
    for (let k = 0; k < runs.length; k += 8) for (let j = 0; j < runs[k + 5]; j++) {
      const e = rowAt(d, runs, k, j), gone = e[9] === FAR, [cr, cg, cb] = [12, 13, 14].map((x) => light.get(e[x])); if (gone && plain) { if (!all.some((q) => !isShown(q))) wrong = 'something is far away, but nothing is hidden'; continue; }
      const i = plain ? byPlace.get(e.slice(9, 12).join()) : colors.get(cr * 65536 + cg * 256 + cb); if (i === undefined) { wrong = `a row with a colour or a place that nothing has: ${e.slice(9, 15)}`; continue; }
      if (plain && (cr * 65536 + cg * 256 + cb) !== (all[i].color === undefined ? 0xffffff : all[i].color)) wrong = `thing ${i} has another tint`;
      if (drawn.has(i)) wrong = `thing ${i} twice`; drawn.set(i, 1); const q = all[i]; if (near(e.slice(0, 12), rows.slice(12 * i, 12 * i + 12), 0)) wrong = `thing ${i} isn't where its row says`; if (runs[k + 3] !== q.p) wrong = `thing ${i} with paint ${runs[k + 3]}, not ${q.p}`; if (runs[k + 1] !== (shapes[used[q.s]][1].index || shapes[used[q.s]][1].attributes.position).count) wrong = `thing ${i} has another shape`;
      if ((runs[k + 6] === 2) !== (q.p > 3)) wrong = `thing ${i}: glass comes last`; if (runs[k + 6] === 2) { const z = Math.min(200, Math.max(0, -place.set(e[9], e[10], e[11]).applyMatrix4(cam.matrixWorldInverse).z)); if (z > deep + 1e-3) wrong = `glass that's ${z} away after some that's ${deep} away`; deep = z; }
    }
    all.forEach((q, i) => {      // which have to be drawn, and which must not be
      if (q.group) return; let shown = true, large = 1; for (let m = q.m; m !== scene; m = m.parent) { shown = shown && m.visible; large *= Math.max(...m.scale.toArray().map(Math.abs)); } if (!shown) { if (drawn.has(i) && (strict || rows[12 * i + 9] !== FAR)) wrong = `thing ${i} is hidden, but drawn`; return; }
      place.setFromMatrixPosition(q.m.matrixWorld); const out = Math.min(...f.planes.map((p) => p.distanceToPoint(place))), reach = far[q.s] * large; if (out > 0 && !drawn.has(i)) wrong = `thing ${i} is in view, but not drawn`; if (out < -reach && drawn.has(i)) { beyond++; if (strict) wrong = `thing ${i} is out of view, but drawn`; } if (out < 0 && out > -need[q.s] * large && !drawn.has(i)) wrong = `thing ${i} reaches into view, but isn't drawn`;
    });
    ok(`${name}, frame ${frame}: what's drawn`, wrong); drawnAtAll += drawn.size; for (let k = 0; k < runs.length; k += 8) seen.add(runs[k + 6]);
  }
  ok(`${name}: enough to see`, drawnAtAll < 20000 || !seen.has(1) || !seen.has(2) ? `${drawnAtAll} drawn` : ''); if (process.env.SHOW) console.log(name, { drawnAtAll, beyond, ...card, has: card.has.length });
  ok(`${name}: some of it sent in parts, and nothing when nothing changes`, beyond < 100 || card.whole < 3 || card.parts < 3 || card.quiet < 3 ? JSON.stringify({ beyond, ...card, has: 0 }) : '');
}
// the wheel: nearer, or in a flat view less of it
const further = Math.exp(0.3), away = [3, 4, 12]; ok('the wheel', near(fns.wheel(w, 300, 0).read(), [...away.map((x) => x * further), 0])); ok('the wheel in a flat view', near(fns.wheel(w, 300, 10).read(), [...away, 10 * further]));
for (const c of [0, 0xffffff, 0xff6347, 0x0a0b0c, 0x336699]) ok(`colour ${c}`, near(fns.color(c).read(), new T.Color(c).toArray(), 1e-6));
console.log(`${passed} passed, ${failed} failed`); process.exit(failed ? 1 : 0);
