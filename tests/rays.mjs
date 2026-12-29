// What a ray meets has to be what three.js's Raycaster finds: while every thing is still asked (the first 99 rays after a change), and from then on, when the things have boxes
// around them. Needs three.js, as numbers.mjs does. `node tests/rays.mjs [seed]`; PART=0/4 to 3/4 share it out (three.js takes its time), FIRST=1 stops at the first mistake.
import { createRequire } from 'module'; import fs from 'fs'; import path from 'path'; import { pathToFileURL, fileURLToPath } from 'url';
const require = createRequire(import.meta.url), root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const dir = process.env.THREE || path.join(root, 'node_modules', 'three'); if (!fs.existsSync(dir)) { console.error('three.js is not here: npm install three@0.188, or THREE=/its/folder'); process.exit(2); }
const T = await import(pathToFileURL(path.join(dir, 'build', 'three.module.js'))), S = require('../build.js').compiler();
let passed = 0, failed = 0; const ok = (name, bad) => { if (bad) { if (failed++ < 12) console.log('FAIL', name, bad); if (process.env.FIRST) process.exit(1); } else passed++; };
let seed = Number(process.argv[2] || 1); const rnd = () => { let x = seed = seed + 0x6D2B79F5 | 0; x = Math.imul(x ^ x >>> 15, x | 1); x ^= x + Math.imul(x ^ x >>> 7, x | 61); return ((x ^ x >>> 14) >>> 0) / 2 ** 32; }, r = (a, b) => a + (b - a) * rnd(), whole = (n) => Math.floor(rnd() * n);

const src = `import three
fn world() -> three.World { three.world() }
fn custom(w: three.World, points: [float], sides: [int]) -> int { three.custom(w, points, sides) }
fn lines(w: three.World, points: [float]) -> int { three.lines(w, points) }
fn paint(w: three.World, both: bool) -> int { let p = three.paint(w, 0xffffff); if both { three.both_sides(w, p) }; p }
fn mesh(w: three.World, shape: int, paint: int) -> int { three.mesh(w, shape, paint) }
fn group(w: three.World) -> int { three.group(w) }
fn change(w: three.World, what: int, i: int, v: [float]) {
  let x = v[0] or 0.0; let y = v[1] or 0.0; let z = v[2] or 0.0; let k = if what > 2 { floor(x) } else { 0 }
  if what == 0 { three.place(w, i, x, y, z) } else if what == 1 { three.turn(w, i, x, y, z) } else if what == 2 { three.size(w, i, x, y, z) } else if what == 3 { three.show(w, i, k == 1) }
  else if what == 4 { three.put(w, k, i) } else if what == 5 { three.reshape(w, i, k) } else { three.repaint(w, i, k) }
}
fn prepare(w: three.World) { three.prepare(w) }
# n rays, six numbers each: where they start and where they go. Eight numbers back for each
fn rays(w: three.World, n: int, v: [float]) -> [float] {
  let all: [float] = []
  for i in 0..n {
    let h = three.ray(w, three.point_at(v, 6 * i), three.point_at(v, 6 * i + 3))
    for x in [float(h.thing), h.far, h.place.x, h.place.y, h.place.z, h.out.x, h.out.y, h.out.z] { push(all, x) }
  }
  all
}
`;
const modules = { three: fs.readFileSync(path.join(root, 'three.spr'), 'utf8') }, errors = S.compile(src, { modules, wasm: false }).errors;
if (errors.length) { console.log(errors.map((e) => S.report(src, e, 'rays.spr', modules)).join('\n')); process.exit(1); }
const { fns, skipped } = await S.open(src, { modules }); if (skipped && skipped.length) { console.log(skipped); process.exit(1); }

const [part, parts] = (process.env.PART || '0/1').split('/').map(Number); let turn = 0; const mine = () => turn++ % parts === part;

// ---- shapes ----
const custom = (points, sides) => { const g = new T.BufferGeometry(); g.setAttribute('position', new T.BufferAttribute(new Float32Array(points), 3)); g.setIndex(sides); return g; };
const mixed = (g) => { const i = [...g.index.array], n = i.length / 3, order = [...Array(n).keys()]; for (let k = n - 1; k > 0; k--) { const j = whole(k + 1); [order[k], order[j]] = [order[j], order[k]]; } return custom([...g.attributes.position.array], order.flatMap((k) => i.slice(3 * k, 3 * k + 3))); };
const soup = (n) => custom(Array.from({ length: 9 * n }, () => r(-1, 1)), [...Array(3 * n).keys()]);
const flat = [0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1, 0, 2, 2, 0, 0.5, 0.5, 0], shapes = {
  box: new T.BoxGeometry(1, 1, 1), 'large ball': new T.SphereGeometry(0.7, 48, 32), 'knot, 1024 triangles': new T.TorusKnotGeometry(0.6, 0.2, 64, 8), 'knot, 8000 triangles in no order': mixed(new T.TorusKnotGeometry(0.6, 0.15, 200, 20)),
  plane: new T.PlaneGeometry(1.4, 1.4), 'one triangle': custom([-1, -1, 0, 1, -1, 0, 0, 1, 0.3], [0, 1, 2]), '33 triangles': soup(33), 'some of no size': custom(flat, [0, 1, 2, 0, 3, 4, 1, 1, 2, 1, 3, 2, 5, 5, 5]),
};
const names = Object.keys(shapes), geometries = Object.values(shapes);
// (three.js asks first whether the ray meets a ball around the thing. For what's sheared, turned in a group that's wider than high, that ball can be too small by up to the root of 3)
for (const g of geometries) { g.computeBoundingSphere(); g.boundingSphere.radius *= 1.74; }

function build(N, { wide, grouped = 0, plain = false, pool = names.map((_, i) => i) }) {
  const w = fns.world(), scene = new T.Scene(), all = [], front = new T.MeshBasicMaterial(), both = new T.MeshBasicMaterial({ side: T.DoubleSide }), paints = [front, both];
  const ids = geometries.map((g) => Number(fns.custom(w, [...g.attributes.position.array], [...g.index.array]))), line = Number(fns.lines(w, [-1, 0, 0, 1, 0, 0])); fns.paint(w, false); fns.paint(w, true);
  const add = () => {
    const i = all.length, group = rnd() < grouped, s = pool[whole(pool.length)], isLine = !group && rnd() < 0.03, p = rnd() < 0.3 ? 1 : 0, m = group || isLine ? new T.Object3D() : new T.Mesh(geometries[s], paints[p]); scene.add(m); all.push({ m, group, line: isLine });
    const id = Number(group ? fns.group(w) : fns.mesh(w, isLine ? line : ids[s], p)); if (id !== i) throw new Error('another number');
    change(0, i); if (!plain) { if (rnd() < 0.8) change(1, i); if (rnd() < 0.5) change(2, i); if (grouped) change(4, i); }
  };
  const set = (what, i, v) => fns.change(w, what, i, v), change = (what, i) => {
    const q = all[i], m = q.m;
    if (what === 0) { const v = [r(-wide, wide), r(-wide, wide), r(-wide, wide)]; m.position.set(...v); set(0, i, v); } else if (what === 1) { const v = [r(-3, 3), r(-3, 3), r(-3, 3)]; m.rotation.set(...v); set(1, i, v); }
    else if (what === 2) { const a = r(0.4, 1.8), v = rnd() < 0.4 ? [a, a, a] : [r(0.3, 1.8), rnd() < 0.2 ? -0.8 : r(0.3, 1.8), r(0.3, 1.8)]; m.scale.set(...v); set(2, i, v); } else if (what === 3) { m.visible = rnd() < 0.5; set(3, i, [m.visible ? 1 : 0, 0, 0]); }
    else if (what === 4) { const into = rnd() < 0.2 ? -1 : whole(all.length); let up = into < 0 ? null : all[into].m, deep = 0; while (up && up !== m) { up = up.parent; deep++; } if (up || deep > 5) return; (into < 0 ? scene : all[into].m).add(m); set(4, i, [into, 0, 0]); }
    else if (q.group || q.line) return; else if (what === 5) { const s = pool[whole(pool.length)]; m.geometry = geometries[s]; set(5, i, [ids[s], 0, 0]); } else { const p = whole(2); m.material = paints[p]; set(6, i, [p, 0, 0]); }
  };
  for (let i = 0; i < N; i++) add(); return { w, scene, all, add, change, wide };
}
const caster = new T.Raycaster(), shown = (m) => { for (; m; m = m.parent) if (!m.visible) return false; return true; };
function theirs({ scene, all }, v) {
  caster.ray.origin.set(...v.slice(0, 3)); caster.ray.direction.set(...v.slice(3)).normalize(); const h = caster.intersectObject(scene, true).find((x) => shown(x.object) && x.distance > 0); if (!h) return null;
  const n = h.face.normal.clone().applyNormalMatrix(new T.Matrix3().getNormalMatrix(h.object.matrixWorld)); return [all.findIndex((q) => q.m === h.object), h.distance, h.point.x, h.point.y, h.point.z, n.x, n.y, n.z];
}
const near = (a, b, eps) => a.findIndex((x, i) => !(Math.abs(x - b[i]) <= eps * (1 + Math.abs(b[i]))));
let hits = 0, asked = 0;
function shoot(name, world, n, edges = false) {
  const { w, scene, wide } = world, list = []; scene.updateMatrixWorld();
  for (let k = 0; k < n; k++) {
    const from = [r(-1, 1), r(-1, 1), r(-1, 1)].map((x) => x * wide * (k % 4 ? 2.5 : 0.8)), to = [r(-1, 1), r(-1, 1), r(-1, 1)].map((x) => x * wide), long = 10 ** r(-3, 3);      // (every fourth starts among the things)
    let along = to.map((x, i) => (x - from[i]) * long); if (k % 7 === 3) { const axis = whole(3), way = rnd() < 0.5 ? -1 : 1; along = along.map((_, i) => (i === axis ? way : 0)); from[axis] = -way * wide * r(0, 3); for (const i of [0, 1, 2]) if (i !== axis) from[i] = to[i]; }
    if (k % 11 === 5) { from.forEach((x, i) => { from[i] = to[i] + (x - to[i]) * 200; }); along = to.map((x, i) => x - from[i]); } list.push(...from, ...along);
  }
  const again = Math.min(20, n), got = fns.rays(w, n + again, [...list, ...list.slice(0, 6 * again)]).read();
  for (let k = 0; k < n; k++) {
    const v = list.slice(6 * k, 6 * k + 6), h = theirs(world, v), g = [...got.slice(8 * k, 8 * k + 8)]; asked++; if (h) hits++;
    if (!h) { ok(`${name}, ray ${k}`, g[0] !== -1 ? `meets ${g[0]} after ${g[1]}, but nothing for three.js (${v})` : ''); continue; }
    const bad = near(g, h, 1e-6); ok(`${name}, ray ${k}`, bad >= 0 ? `number ${bad}: ${g} instead of ${h} (${v})` : '');
  }
  if (n > 99) for (let k = 0; k < again; k++) { const [a, b] = [k, n + k].map((j) => [...got.slice(8 * j, 8 * j + 8)]), bad = near(a, b, 1e-12); ok(`${name}, ray ${k} once more`, bad >= 0 && a[0] !== b[0] | a[0] >= 0 ? `number ${bad}: ${b}, before that ${a}` : ''); }
}

// one shape each, near enough that most rays meet it
names.forEach((name, s) => { if (!mine()) return; const one = build(1, { wide: 0.4, plain: true, pool: [s] }); shoot(`only a ${name}`, one, 230); for (const what of [1, 2, 6, 6, 3, 3, 3]) { one.change(what, 0); shoot(`only a ${name}, changed (${what})`, one, 130); } });
// crowds, with something changing between the rays: one thing, a few, or a new one. (32, 1024 and 32768 are where the boxes get another row)
const crowds = [[31, 2], [32, 2], [33, 2], [100, 4], [700, 7], [1100, 8], [2500, 11]];
for (const [N, wide] of crowds) for (const [how, o] of Object.entries({ 'only placed': { plain: true }, turned: {}, 'in groups': { grouped: 0.2 } })) {
  if (!mine()) continue; const c = build(N, { wide, ...o, pool: N > 1000 ? [0, 0, 0, 0, 2, 4, 5, 6, 7] : undefined }), name = `${N} things, ${how}`; shoot(name, c, N > 1000 ? 160 : 230);
  for (let k = 0; k < (N > 1000 ? 7 : 12); k++) {
    const what = k % 8; if (what === 7) c.add(); else for (let j = k % 3 ? 1 : 5; j > 0; j--) c.change(o.plain && what !== 3 && what < 5 ? 0 : what === 4 && !o.grouped ? 1 : what, whole(c.all.length)); if (k % 5 === 1) fns.prepare(c.w);      // (drawing a frame in between)
    shoot(`${name}, change ${k} (${what})`, c, k % 3 === 2 ? 40 : 110);
  }
}
// a thing that its group pulls out of shape: its sides look equally long from the inside, but they aren't at right angles
if (mine()) for (const s of [0, 2]) {
  const c = build(0, { wide: 0.5 }), up = new T.Object3D(), m = new T.Mesh(geometries[s], new T.MeshBasicMaterial()), put = (what, i, o, name, v) => { o[name].set(...v); fns.change(c.w, what, i, v); };
  c.scene.add(up); up.add(m); c.all.push({ m: up }, { m }); fns.group(c.w); fns.mesh(c.w, s, 0); fns.change(c.w, 4, 1, [0, 0, 0]);
  put(0, 0, up, 'position', [0.1, 0.2, -0.1]); put(2, 0, up, 'scale', [2, 1, 1]); put(1, 1, m, 'rotation', [0, 0, Math.PI / 4]); put(2, 1, m, 'scale', [1, 1, Math.sqrt(1.6)]); shoot(`pulled out of shape, ${names[s]}`, c, 260);
}
// boxes on a grid, and rays along it: through edges, corners and the middle of diagonals
if (mine()) { const g = build(0, { wide: 1 }), v = []; let i = 0; for (let x = 0; x < 6; x++) for (let y = 0; y < 6; y++) for (let z = 0; z < 6; z += 2) { const m = new T.Mesh(geometries[0], new T.MeshBasicMaterial()); m.position.set(x * 2, y * 2, z); g.scene.add(m); g.all.push({ m }); fns.mesh(g.w, 0, 0); fns.change(g.w, 0, i++, [x * 2, y * 2, z]); }
  g.scene.updateMatrixWorld(); for (let k = 0; k < 400; k++) { const axis = k % 3, way = k % 2 ? 1 : -1, p = [0, 1, 2].map(() => whole(48) / 4 - 0.5), d = [0, 0, 0]; p[axis] = -way * 30; d[axis] = way; v.push(...p, ...d); }
  const got = fns.rays(g.w, 400, v).read(); for (let k = 0; k < 400; k++) { const h = theirs(g, v.slice(6 * k, 6 * k + 6)), a = [...got.slice(8 * k, 8 * k + 2)]; asked++; if (h) hits++; ok(`along the grid, ray ${k}`, h ? (near([a[1]], [h[1]], 1e-9) >= 0 ? `${a} instead of ${h.slice(0, 2)} (${v.slice(6 * k, 6 * k + 6)})` : '') : a[0] !== -1 ? `meets ${a}, but nothing for three.js (${v.slice(6 * k, 6 * k + 6)})` : ''); } }
// rays that go nowhere, and things that are nowhere
if (mine()) { const c = build(40, { wide: 2 }); fns.change(c.w, 0, 3, [NaN, 0, 0]); fns.change(c.w, 0, 4, [Infinity, 0, 0]); fns.change(c.w, 0, 5, [1e301, 0, 0]); fns.change(c.w, 2, 6, [0, 0, 0]); fns.change(c.w, 2, 7, [1, 0, 1]); for (const i of [3, 4, 5, 6, 7]) c.all[i].m.visible = false; shoot('some of them nowhere', c, 230);
  const odd = [0, 0, 0, 0, 0, 0, NaN, 0, 0, 1, 0, 0, 0, 0, 0, NaN, 0, 0, Infinity, 0, 0, 1, 0, 0], got = fns.rays(c.w, 4, odd).read(); for (let k = 0; k < 4; k++) ok(`a ray that goes nowhere (${odd.slice(6 * k, 6 * k + 6)})`, got[8 * k] !== -1 ? `meets ${got[8 * k]}` : ''); }
ok('enough hits', hits < asked / 4 || hits > asked * 0.95 ? `${hits} of ${asked} rays` : '');
console.log(`${passed} passed, ${failed} failed (${hits} of ${asked} rays met something)`); process.exit(failed ? 1 : 0);
