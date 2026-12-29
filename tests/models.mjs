// Models from files: what three.model makes of a .glb file against what three.js's GLTFLoader makes of the same one: places, corners, sides, paints, and what holds what.
// Files written by three.js's GLTFExporter, and some written here for whatever that one never does. node tests/models.mjs
import fs from 'fs'; import path from 'path'; import { createRequire } from 'module'; import { pathToFileURL, fileURLToPath } from 'url';
const root = process.env.TOP || path.join(path.dirname(fileURLToPath(import.meta.url)), '..'), require = createRequire(import.meta.url), S = require(path.join(process.env.SPROUT || path.join(root, '../Sprout'), 'src/load.js'));
const dir = process.env.THREE || path.join(root, 'node_modules/three'), T = await import(pathToFileURL(path.join(dir, 'build/three.module.js')));
globalThis.self ??= globalThis; globalThis.FileReader ??= class { readAsArrayBuffer(b) { b.arrayBuffer().then((x) => { this.result = x; this.onloadend(); }); } };
const hooks = `export async function resolve(s, c, next) { return s === 'three' ? { url: ${JSON.stringify(pathToFileURL(path.join(dir, 'build/three.module.js')).href)}, shortCircuit: true } : next(s, c); }`;
(await import('module')).register('data:text/javascript,' + encodeURIComponent(hooks));
const { GLTFLoader } = await import(pathToFileURL(path.join(dir, 'examples/jsm/loaders/GLTFLoader.js'))), { GLTFExporter } = await import(pathToFileURL(path.join(dir, 'examples/jsm/exporters/GLTFExporter.js')));
console.warn = () => {};      // (three.js wants to know the smallest and the largest of all corners, which it doesn't need)
let passed = 0, failed = 0; const ok = (what, wrong) => { if (wrong) { failed++; if (failed < 30) console.log(`FAIL ${what}: ${wrong}`); } else passed++; };
const near = (a, b, e = 1e-5) => { if (a.length !== b.length) return `${a.length} numbers, three.js has ${b.length}`; for (let i = 0; i < a.length; i++) if (!(Math.abs(a[i] - b[i]) <= e * Math.max(1, Math.abs(b[i])))) return `number ${i} is ${a[i]}, three.js has ${b[i]}`; return ''; };

// a .glb file out of its text part and lists of numbers
function glb(doc, lists) {
  const parts = []; let at = 0; doc.bufferViews = lists.map((l) => { const b = Buffer.from(l.buffer, l.byteOffset, l.byteLength), v = { buffer: 0, byteOffset: at, byteLength: b.length }; if (l.stride) v.byteStride = l.stride; parts.push(b, Buffer.alloc(-b.length & 3)); at += b.length + (-b.length & 3); return v; });
  doc.asset = { version: '2.0' }; doc.buffers = [{ byteLength: at }]; let text = Buffer.from(JSON.stringify(doc, null, doc.spaced ? 2 : 0)); text = Buffer.concat([text, Buffer.alloc(-text.length & 3, 32)]); const bin = Buffer.concat(parts), int = (...x) => Buffer.from(new Uint32Array(x).buffer);
  return Buffer.concat([int(0x46546c67, 2, 28 + text.length + bin.length, text.length, 0x4e4f534a), text, int(bin.length, 0x004e4942), bin]);
}
const exported = (o) => new Promise((yes, no) => new GLTFExporter().parse(o, (b) => yes(Buffer.from(b)), no, { binary: true }));

const src = `import three
fn begin() -> three.World { three.world() }
fn add(w: three.World, file: bytes) -> int { let id = three.model(w, file); three.prepare(w); id }
fn called(w: three.World, m: int, name: str) -> int { if three.has_part(w, m, name) { three.part(w, m, name) } else { -1 } }
fn frame(w: three.World, i: int) -> [float] { three.matrix_of(w, i) }
fn round_it(w: three.World, file: bytes) { three.panorama(w, file, 1.0) }
`;
const { fns, skipped } = await S.open(src, { modules: { three: fs.readFileSync(path.join(root, 'three.spr'), 'utf8') } }); if (skipped && skipped.length) { console.log(skipped); process.exit(1); }

async function compare(name, file) {
  const want = await new GLTFLoader().parseAsync(file.buffer.slice(file.byteOffset, file.byteOffset + file.length), ''); want.scene.updateMatrixWorld(true);
  const w = fns.begin(), top = Number(fns.add(w, new Uint8Array(file))), kind = Array.from(w.kind.read(), Number), kinds = Array.from(w.kinds.read(), Number), shapes = Array.from(w.shapes.read(), Number), paints = w.paints.read();
  const theirs = []; want.scene.traverse((o) => { if (o.isMesh || o.isLine) theirs.push(o); }); const ours = kind.flatMap((k, i) => (k < 0 ? [] : [i])); ok(`${name}: things`, ours.length !== theirs.length ? `${ours.length}, three.js has ${theirs.length}` : '');
  // the order may be another one: whatever is in the same place, with as many corners and the same colour, is the same thing
  const left = new Set(ours), of = (i) => { const s = kinds[2 * kind[i]], p = kinds[2 * kind[i] + 1], first = shapes[4 * s + 3]; return { m: Array.from(fns.frame(w, i).read()), v: new Float32Array(w.verts.at(s).read().buffer), t: Array.from(new Int32Array(w.tris.at(s).read().buffer), (x) => x - first), lines: shapes[4 * s + 2], p: Array.from(paints.slice(16 * p, 16 * p + 16)) }; };
  for (const o of theirs) {
    const g = o.geometry, pos = g.attributes.position, m = o.material, at = g.index ? Array.from(g.index.array) : [...Array(pos.count).keys()], flat = !g.attributes.normal && o.isMesh, sides = o.isLineSegments || o.isMesh ? at : at.slice(1).flatMap((x, i) => [at[i], x]).concat(o.isLineLoop ? [at.at(-1), at[0]] : []);
    const corners = (flat ? sides : [...Array(pos.count).keys()]).flatMap((k) => [pos.getX(k), pos.getY(k), pos.getZ(k)]); let best = null, why = 'nothing there';
    for (const i of left) { const x = of(i), a = near(x.m, o.matrixWorld.elements.filter((_, k) => k % 4 < 3), 2e-5), v = Array.from({ length: x.v.length / 8 }, (_, k) => [...x.v.slice(8 * k, 8 * k + 3)]).flat(), b = a || near(v, corners); if (!b) { best = [i, x]; break; } if (why === 'nothing there' || !a) why = b; }
    if (!best) { ok(`${name}: ${o.name}`, why); continue; } left.delete(best[0]); const x = best[1], n = x.v.length / 8, normal = Array.from({ length: n }, (_, k) => [...x.v.slice(8 * k + 3, 8 * k + 6)]).flat(), uv = Array.from({ length: n }, (_, k) => [...x.v.slice(8 * k + 6, 8 * k + 8)]).flat();
    ok(`${name}: ${o.name} sides`, near(x.t, flat ? sides.map((_, k) => k) : sides, 0)); ok(`${name}: ${o.name} lines or not`, (x.lines === 1) !== !o.isMesh ? `${x.lines}` : '');
    if (g.attributes.normal && o.isMesh) ok(`${name}: ${o.name} directions`, near(normal, Array.from({ length: n }, (_, k) => ['X', 'Y', 'Z'].map((c) => g.attributes.normal[`get${c}`](k))).flat()));
    if (g.attributes.uv && !flat) ok(`${name}: ${o.name} where the picture goes`, near(uv, Array.from({ length: n }, (_, k) => [g.attributes.uv.getX(k), g.attributes.uv.getY(k)]).flat()));
    if (o.isMesh) { const e = m.emissive ? m.emissive.toArray().map((c) => c * m.emissiveIntensity) : [0, 0, 0]; ok(`${name}: ${o.name} paint`, near([...x.p.slice(0, 4), x.p[6], x.p[7], ...x.p.slice(8, 11)], [...m.color.toArray(), m.transparent ? m.opacity : 1, m.side === T.DoubleSide ? 1 : 0, m.isMeshBasicMaterial ? 2 : 0, ...e]) || (m.isMeshBasicMaterial ? '' : near(x.p.slice(4, 6), [m.roughness, m.metalness]))); }
  }
  for (const i of [top]) ok(`${name}: what it gives back is a group`, kind[i] !== -1 ? `kind ${kind[i]}` : ''); w.free();
}

// ---- files by three.js ----
const mat = (o) => new T.MeshStandardMaterial(o), scene = (...l) => { const s = new T.Scene(); s.add(...l); return s; }, named = (o, name) => { o.name = name; return o; };
{
  const a = named(new T.Mesh(new T.TorusKnotGeometry(1, 0.3, 64, 8), mat({ color: 0xff6347, roughness: 0.3, metalness: 0.7 })), 'knot'), b = named(new T.Mesh(new T.BoxGeometry(1, 2, 3), mat({ color: 0x336699, emissive: 0x112233, transparent: true, opacity: 0.4, side: T.DoubleSide })), 'box'), g = named(new T.Group(), 'arm'), c = named(new T.Mesh(b.geometry, new T.MeshBasicMaterial({ color: 0x00ff80 })), 'plain');
  a.position.set(1, 2, 3); a.rotation.set(0.3, 0.7, -1.1); b.scale.set(2, 0.5, -1); g.position.set(-4, 0, 1); g.rotation.set(1, 0, 0); g.scale.setScalar(1.5); c.position.set(0, 3, 0); g.add(b); b.add(c); await compare('things in things', await exported(scene(a, g)));
  const two = new T.BoxGeometry(2, 2, 2), m = named(new T.Mesh(two, [0, 1, 2, 3, 4, 5].map((i) => mat({ color: 0x111111 * (i + 1) }))), 'dice'); m.position.x = 5; const kid = named(new T.Mesh(new T.SphereGeometry(0.5, 12, 8), mat({ color: 0xffffff })), 'ball'); kid.position.y = 2; m.add(kid); await compare('six paints on one box', await exported(scene(m)));
  const line = named(new T.LineSegments(new T.BufferGeometry().setAttribute('position', new T.BufferAttribute(new Float32Array([0, 0, 0, 1, 0, 0, 1, 1, 0, 1, 1, 5]), 3)), new T.LineBasicMaterial({ color: 0xffff00 })), 'pieces'), on = named(new T.Line(line.geometry.clone(), new T.LineBasicMaterial()), 'on and on'), round = named(new T.LineLoop(line.geometry.clone(), new T.LineBasicMaterial()), 'round'); on.position.x = 3; round.position.x = 6; await compare('lines', await exported(scene(line, on, round)));
  const many = Array.from({ length: 300 }, (_, i) => { const x = named(new T.Mesh(i % 3 ? a.geometry : kid.geometry, i % 2 ? a.material : kid.material), `t${i}`); x.position.set(i % 17, i % 13, i / 7); x.rotation.set(i, i * 2, i * 3); return x; }); await compare('300 things of two shapes', await exported(scene(...many)));
}
// ---- files written here ----
const P = (l) => Object.assign(new Float32Array(l), { type: 5126 }), tri = [0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1, 0.5, 2, 0, 1, 2, 1, 0], acc = (i, type, componentType, count, more = {}) => ({ bufferView: i, type, componentType, count, ...more });
{
  const one = (prim, reads, lists, node = {}, more = {}) => glb({ scene: 0, scenes: [{ nodes: [0] }], nodes: [{ mesh: 0, name: 'it', ...node }], meshes: [{ primitives: [prim] }], accessors: reads, ...more }, lists);
  await compare('no directions, no sides', one({ attributes: { POSITION: 0 } }, [acc(0, 'VEC3', 5126, 6)], [P(tri)]));
  await compare('no directions, but sides', one({ attributes: { POSITION: 0 }, indices: 1 }, [acc(0, 'VEC3', 5126, 6), acc(1, 'SCALAR', 5121, 9)], [P(tri), new Uint8Array([0, 1, 2, 2, 1, 3, 3, 1, 4])]));
  const nor = Array.from({ length: 6 }, (_, i) => [Math.sin(i), Math.cos(i), 0]).flat();
  for (const [name, type, list] of [['8 bits', 5121, new Uint8Array([0, 1, 2, 2, 1, 3])], ['16 bits', 5123, new Uint16Array([0, 1, 2, 2, 1, 5])], ['32 bits', 5125, new Uint32Array([5, 4, 3, 2, 1, 0])]]) await compare(`sides in ${name}`, one({ attributes: { POSITION: 0, NORMAL: 1 }, indices: 2 }, [acc(0, 'VEC3', 5126, 6), acc(1, 'VEC3', 5126, 6), acc(2, 'SCALAR', type, 6)], [P(tri), P(nor), list]));
  // corners side by side with their directions and places in the picture, which are whole numbers that stand for 0 to 1
  const side = new ArrayBuffer(6 * 20), f = new Float32Array(side), b = new Int8Array(side), u = new Uint16Array(side); for (let i = 0; i < 6; i++) { f.set(tri.slice(3 * i, 3 * i + 3), 5 * i); b.set([0, 0, 127], 20 * i + 12); u.set([i * 13107, 65535 - i * 13107], 10 * i + 8); }
  await compare('all side by side', one({ attributes: { POSITION: 0, NORMAL: 1, TEXCOORD_0: 2 } }, [acc(0, 'VEC3', 5126, 6), acc(0, 'VEC3', 5120, 6, { byteOffset: 12, normalized: true }), acc(0, 'VEC2', 5123, 6, { byteOffset: 16, normalized: true })], [Object.assign(new Uint8Array(side), { stride: 20 })]));
  for (const [mode, name] of [[1, 'pieces'], [3, 'a line that goes on'], [2, 'a line round']]) await compare(name, one({ attributes: { POSITION: 0 }, mode }, [acc(0, 'VEC3', 5126, 6)], [P(tri)]));
  await compare('sixteen numbers', one({ attributes: { POSITION: 0, NORMAL: 1 } }, [acc(0, 'VEC3', 5126, 6), acc(1, 'VEC3', 5126, 6)], [P(tri), P(nor)], { matrix: new T.Matrix4().compose(new T.Vector3(1, 2, 3), new T.Quaternion().setFromEuler(new T.Euler(1, 2, 3)), new T.Vector3(2, 3, 0.5)).toArray() }));
  await compare('sixteen numbers, inside out', one({ attributes: { POSITION: 0, NORMAL: 1 } }, [acc(0, 'VEC3', 5126, 6), acc(1, 'VEC3', 5126, 6)], [P(tri), P(nor)], { matrix: new T.Matrix4().compose(new T.Vector3(1, 2, 3), new T.Quaternion().setFromEuler(new T.Euler(0.1, 2, -3)), new T.Vector3(2, -3, 0.5)).toArray() }));
  const paint = (m) => one({ attributes: { POSITION: 0, NORMAL: 1 }, material: 0 }, [acc(0, 'VEC3', 5126, 6), acc(1, 'VEC3', 5126, 6)], [P(tri), P(nor)], {}, { materials: [m], spaced: true, extensionsUsed: Object.keys(m.extensions || {}) });
  await compare('a paint that says nothing', paint({})); await compare('a paint', paint({ pbrMetallicRoughness: { baseColorFactor: [0.25, 0.5, 0.75, 0.5], roughnessFactor: 0.4, metallicFactor: 0 }, emissiveFactor: [0.1, 0.2, 0.3], alphaMode: 'BLEND', doubleSided: true, name: 'a "name" with \\ and é' }));
  await compare('see-through only if it says so', paint({ pbrMetallicRoughness: { baseColorFactor: [1e-1, 5E-1, 0.75, 0.5] } })); await compare('unlit', paint({ pbrMetallicRoughness: { baseColorFactor: [0.2, 0.3, 0.4, 1] }, extensions: { KHR_materials_unlit: {} } })); await compare('very bright', paint({ emissiveFactor: [1, 0.5, 0.25], extensions: { KHR_materials_emissive_strength: { emissiveStrength: 7.5 } } }));
}
// ---- names, and what belongs to the scene ----
const things = (file) => { const w = fns.begin(), top = Number(fns.add(w, new Uint8Array(file))); return { w, top, kind: Array.from(w.kind.read(), Number), parent: Array.from(w.parent.read(), Number) }; };
const small = (nodes, more = {}) => glb({ scene: 0, scenes: [{ nodes: [0] }], nodes, meshes: [{ primitives: [{ attributes: { POSITION: 0 } }] }], accessors: [acc(0, 'VEC3', 5126, 6)], ...more }, [P(tri)]);
{
  const names = ['wheel', 'a "name" with \\ and /', 'été', '🚀 up', 'two\nlines', ''], text = small(names.map((name, i) => ({ mesh: 0, name, ...(i ? {} : { children: [1, 2, 3, 4, 5] }) })));
  const said = Buffer.from(text.toString('latin1').replace('\xc3\xa9t\xc3\xa9', '\\u00e9t\\u00E9').replace('\xf0\x9f\x9a\x80 up', '\\ud83d\\uDE80 up').replace('"scene":0', ' '.repeat(0) + '"scene":0'), 'latin1');      // (the same names, written as other programs write them)
  const grown = said.length - text.length, pad = -(text.readUInt32LE(12) + grown) & 3, long = text.readUInt32LE(12) + grown, other = Buffer.concat([said.subarray(0, 20 + long), Buffer.alloc(pad, 32), said.subarray(20 + long)]); other.writeUInt32LE(other.length, 8); other.writeUInt32LE(long + pad, 12);
  for (const [how, file] of [['', text], [' (written another way)', other]]) { const { w, top } = things(file); names.forEach((name, i) => ok(`the part "${name}"${how}`, Number(fns.called(w, top, name)) !== top + 1 + i ? `${fns.called(w, top, name)}, not ${top + 1 + i}` : '')); ok(`a name that isn't there${how}`, Number(fns.called(w, top, 'whee')) !== -1 ? 'found' : ''); w.free(); }
  const w = fns.begin(), a = Number(fns.add(w, new Uint8Array(text))), b = Number(fns.add(w, new Uint8Array(text))); ok('the same name in two models', Number(fns.called(w, a, 'wheel')) !== a + 1 || Number(fns.called(w, b, 'wheel')) !== b + 1 ? 'mixed up' : ''); w.free();
}
for (const [what, nodes, more, want] of [
  ['a node that is in no scene', [{ mesh: 0 }, { mesh: 0 }], {}, [-1, 0]], ['a ring', [{ mesh: 0, children: [1] }, { mesh: 0, children: [0, 1] }], {}, [-1, 0, 1]], ['one thing in two others', [{ children: [1, 2] }, { children: [3] }, { children: [3] }, { mesh: 0 }], {}, [-1, 0, 1, 1, 2]],
  ['children that do not exist', [{ mesh: 0, children: [7, -1, 1] }, {}], {}, [-1, 0, 1]], ['no scenes', [{ mesh: 0, children: [1] }, { mesh: 0 }, { mesh: 0 }], { scenes: undefined, scene: undefined }, [-1, 0, 0, 1]], ['the second scene', [{ mesh: 0 }, {}], { scene: 1, scenes: [{ nodes: [0] }, { nodes: [1] }] }, [-1, 0]],
]) { const { w, kind, parent } = things(small(nodes, more)); parent.length = kind.length; ok(what, JSON.stringify(parent) !== JSON.stringify(want) ? `${JSON.stringify(parent)}, not ${JSON.stringify(want)}` : ''); w.free(); }
// ---- pictures ----
{
  const bin = [P(tri), new Uint8Array([1, 2, 3, 4, 5]), new Uint8Array([9, 8, 7])], tex = (index, more = {}) => ({ index, ...more });
  const file = glb({ scene: 0, scenes: [{ nodes: [0] }], nodes: [{ mesh: 0 }], meshes: [{ primitives: [0, 1, 2].map((material) => ({ attributes: { POSITION: 0 }, material })) }], accessors: [acc(0, 'VEC3', 5126, 6)], images: [{ bufferView: 1 }, { bufferView: 2 }, { uri: 'elsewhere.png' }],
    samplers: [{ wrapS: 33071, wrapT: 33648, magFilter: 9728 }, {}], textures: [{ source: 0 }, { source: 1, sampler: 0 }, { source: 0, sampler: 1 }, { source: 2 }, { extensions: { EXT_texture_webp: { source: 1 } } }], materials: [
      { pbrMetallicRoughness: { baseColorTexture: tex(0), metallicRoughnessTexture: tex(0) }, occlusionTexture: tex(2, { strength: 0.25 }), normalTexture: tex(1, { scale: 0.5 }), emissiveTexture: tex(2), alphaMode: 'MASK', alphaCutoff: 0.2 },
      { pbrMetallicRoughness: { baseColorTexture: tex(4, { extensions: { KHR_texture_transform: { offset: [1, 2], scale: [3, 4], rotation: 5 } } }), metallicRoughnessTexture: tex(0, { texCoord: 1 }) }, alphaMode: 'BLEND' }, { pbrMetallicRoughness: { baseColorTexture: tex(3) }, normalTexture: tex(9) }] }, bin), { w } = things(file);
  const list = (l) => JSON.stringify(Array.from(l.read(), Number)); ok('the files in it', w.scans.length !== 2 || w.scans.at(0).read().join() !== '1,2,3,4,5' || w.scans.at(1).read().join() !== '9,8,7' ? 'not those two' : '');
  ok('how they are read', list(w.pictures) !== JSON.stringify([0, 0, 0, 2, 0, 0, 1, 2 + 1 + 4 + 32 + 64, 0, 0, 0, 3, 0, 0, 1, 2]) ? list(w.pictures) : ''); const p = Array.from(w.paints.read()), m = Array.from(w.maps.read());
  ok('where they go', near([p[11], ...m.slice(0, 12)], [0, 1, 0.5, -0.5, 2, 0, 2, 0.25, 0.2, 0, 0, 0, 0])); ok('and how they lie', near([p[3 + 16], ...p.slice(27, 32), ...m.slice(12, 24)], [0.99999, 3, 3, 4, 1, 2, -1, 1, 1, -1, -1, -1, 1, 0, 5, 1, 0, 0])); ok('no file, no picture', p[32 + 11] !== -1 || m.length > 24 ? `${p[43]}` : ''); w.free();
}
// ---- .hdr files: the dots that three.js's HDRLoader reads ----
const HDR = new (await import(pathToFileURL(path.join(dir, 'examples/jsm/loaders/HDRLoader.js')))).HDRLoader().setDataType(T.FloatType), any = (n) => Math.floor(Math.random() * n);
function hdr(w, h, packed, head = '#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n') {      // dots by chance, in runs of any length
  const rows = [Buffer.from(`${head}-Y ${h} +X ${w}\n`)];
  for (let y = 0; y < h; y++) {
    if (!packed) { rows.push(Buffer.from(Array.from({ length: 4 * w }, (_, i) => (i % 4 === 3 ? 100 + any(50) : y || i > 3 ? any(256) : 7)))); continue; }
    const out = [2, 2, w >> 8, w & 255]; for (let k = 0; k < 4; k++) for (let x = 0; x < w;) { const same = any(2), n = Math.min(w - x, 1 + any(same ? 127 : 128)), c = () => (k === 3 ? 100 + any(50) : any(256)); x += n; if (same) out.push(128 + n, c()); else { out.push(n); for (let j = 0; j < n; j++) out.push(c()); } } rows.push(Buffer.from(out));
  }
  return Buffer.concat(rows);
}
for (const [w, h, packed, head] of [[8, 4, true], [300, 7, true], [1024, 3, true], [2, 1, false], [7, 5, false], [64, 32, false], [40, 20, true, '#?RGBE\n# -Y is a sign, too\nEXPOSURE=2\nFORMAT=32-bit_rle_rgbe\nVIEW= -vtv -vh 90\n\n']]) {
  const file = hdr(w, h, packed, head), want = HDR.parse(file.buffer.slice(file.byteOffset, file.byteOffset + file.length)), world = fns.begin(); fns.round_it(world, new Uint8Array(file)); const at = Array.from(world.pictures.read(), Number), dots = world.scans.at(0).read(), got = [], theirs = [];
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const o = 4 * ((h - 1 - y) * w + x), k = 2 ** (dots[o + 3] - 128) / 255; got.push(dots[o] * k, dots[o + 1] * k, dots[o + 2] * k); const q = 4 * (y * w + x); theirs.push(...want.data.slice(q, q + 3)); }
  ok(`${w} x ${h} .hdr${packed ? ', packed' : ''}`, String(at) !== `${w},${h},0,128` ? String(at) : near(got, theirs, 1e-6)); world.free();
}
// ---- files that are no good ----
const slow = (await S.load(src, { wasm: false, modules: { three: fs.readFileSync(path.join(root, 'three.spr'), 'utf8') } })).fns, why = (file) => { try { slow.add(slow.begin(), new Uint8Array(file)); return 'nothing'; } catch (e) { return e.message; } };      // (only JavaScript says what's wrong)
for (const [what, file, say] of [['no model', Buffer.from('this is a text'), 'is_model'], ['nothing', Buffer.alloc(0), 'is_model'], ['a packed one', small([{ mesh: 0 }], { extensionsRequired: ['KHR_draco_mesh_compression'] }), 'is_packed']]) { const said = why(file); ok(what, !said.includes(say) ? `it says ${said}` : ''); }
{
  // whatever is wrong with a file: it comes to an end, and stops only for a reason of three.model's own
  const good = [await exported(scene(new T.Mesh(new T.SphereGeometry(1, 8, 6), mat({ color: 0xff0000 })), named(new T.Mesh(new T.BoxGeometry()), 'b'))), small([{ mesh: 0, name: 'a', children: [1] }, { mesh: 0, matrix: Array(16).fill(1) }])], rounds = Number(process.argv[2] ?? 400), of = (n) => Math.floor(Math.random() * n); let bad = 0;
  for (let r = 0; r < rounds; r++) {
    let f = Buffer.from(good[r % 2]); const long = f.readUInt32LE(12); for (let k = 1 + of(6); k--;) { const i = of(4) ? 20 + of(long) : of(f.length); f[i] = of(3) ? 48 + of(10) : of(256); } if (!of(8)) f = f.subarray(0, of(f.length)); if (!of(8)) f.writeUInt32LE(of(2 ** 32), Math.min(12, Math.max(0, f.length - 4)));
    const w = fns.begin(); try { fns.add(w, new Uint8Array(f)); w.free(); } catch { const said = why(f); if (!/requires (?:is_model|!is_packed)/.test(said)) { bad++; if (bad < 4) { console.log(`a broken file: ${said}`); fs.writeFileSync(path.join(process.env.TMPDIR || '/tmp', `three-broken-${bad}.glb`), f); } } }
  }
  ok('broken files', bad ? `${bad} of ${rounds} stop the program` : '');
  const no = (file) => { try { slow.round_it(slow.begin(), new Uint8Array(file)); return 'nothing'; } catch (e) { return e.message; } }, fine = [hdr(200, 6, true), hdr(20, 10, false)]; bad = 0;
  for (const [what, file, say] of [['nothing at all', Buffer.alloc(0), 'len(file) > 0'], ['an .hdr file that ends too soon', fine[1].subarray(0, 200), 'hdr_in(file).wide > 0'], ['one that says nothing', Buffer.from('#?RADIANCE\n\n'), 'hdr_in'], ['one with its rows from the bottom up', Buffer.from(fine[1].toString('latin1').replace('-Y', '+Y'), 'latin1'), 'hdr_in']]) ok(what, !no(file).includes(say) ? `it says ${no(file)}` : '');
  for (let r = 0; r < rounds; r++) {
    let f = Buffer.from(fine[r % 2]); for (let k = 1 + of(6); k--;) f[of(3) ? of(60) : of(f.length)] = of(2) ? 48 + of(10) : of(256); if (!of(4)) f = f.subarray(0, of(f.length));
    const w = fns.begin(); try { fns.round_it(w, new Uint8Array(f)); w.free(); } catch { const said = no(f); if (!/requires (?:len\(file\) > 0|!is_hdr)/.test(said)) { bad++; if (bad < 4) { console.log(`a broken .hdr file: ${said}`); fs.writeFileSync(path.join(process.env.TMPDIR || '/tmp', `three-broken-${bad}.hdr`), f); } } }
  }
  ok('broken .hdr files', bad ? `${bad} of ${rounds} stop the program` : '');
}
console.log(`${passed} passed, ${failed} failed`); process.exit(failed ? 1 : 0);
