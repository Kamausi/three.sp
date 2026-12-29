// Pictures from files: a model with every kind of picture on it, paints with photos, and scenes with a panorama or the studio round them, drawn by three.spr and by three.js (GLTFLoader, TextureLoader,
// HDRLoader, PMREMGenerator) and compared dot by dot.
// Needs Playwright and three.js (see numbers.mjs). A folder's name keeps the pictures.
const fs = require('fs'), path = require('path'), http = require('http'), zlib = require('zlib'), { chromium } = require('playwright'), { build } = require('../build.js');
const dir = process.env.THREE || path.join(__dirname, '..', 'node_modules', 'three'), keep = process.argv[2];

// a PNG file out of a function that says each dot's colour, from the top row down
function png(w, h, dot) {
  const rows = Buffer.alloc(h * (1 + 4 * w)); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) rows.set(dot((x + 0.5) / w, (y + 0.5) / h, x, y).map((c) => Math.max(0, Math.min(255, Math.round(c)))), y * (1 + 4 * w) + 1 + 4 * x);
  const table = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; }), sum = (b) => { let c = -1; for (const x of b) c = table[(c ^ x) & 255] ^ (c >>> 8); return ~c >>> 0; };
  const part = (name, b) => { const out = Buffer.alloc(12 + b.length); out.writeUInt32BE(b.length); out.write(name, 4); b.copy(out, 8); out.writeUInt32BE(sum(out.subarray(4, 8 + b.length)), 8 + b.length); return out; };
  const head = Buffer.alloc(13); head.writeUInt32BE(w); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 6; return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), part('IHDR', head), part('IDAT', zlib.deflateSync(rows)), part('IEND', Buffer.alloc(0))]);
}
const P = 2 * Math.PI, files = {
  'color.png': png(128, 128, (x, y) => [120 + 120 * Math.sin(P * x), 100 + 90 * Math.cos(P * 2 * y), 60 + 60 * Math.sin(P * (x + y)), 255]),
  'bumps.png': png(128, 128, (x, y) => { const a = 0.6 * Math.cos(P * 4 * x), b = 0.5 * Math.sin(P * 3 * y), k = 1 / Math.hypot(a, b, 1); return [127.5 + 127.5 * a * k, 127.5 + 127.5 * b * k, 127.5 + 127.5 * k, 255]; }),
  'made.png': png(64, 64, (x, y) => [255 * (0.5 + 0.5 * Math.cos(P * 2 * x)), 255 * (0.3 + 0.6 * y), x > 0.5 ? 255 : 30, 255]),      // shade, roughness, metal
  'glow.png': png(32, 32, (x, y) => (Math.hypot(x - 0.5, y - 0.5) < 0.2 ? [255, 160, 40, 255] : [0, 0, 10, 255])),
  'glass.png': png(64, 64, (x, y) => [200, 230, 255, 40 + 200 * y]), 'fence.png': png(64, 64, (x, y) => [180, 120, 60, 255 * (0.5 + 0.5 * Math.sin(P * 3 * x) * Math.sin(P * 3 * y))]),
  'signs.png': png(8, 8, (_x, _y, x, y) => [x * 32, y * 32, 128, 255]),
  'round.png': png(256, 128, (x, y) => [40 + 180 * (1 - y) + 30 * Math.sin(P * 3 * x), 60 + 120 * (1 - y), y < 0.5 ? 230 : 40, 255]),
};
// An .hdr file out of a function that says how much light comes from each direction, packed as most programs do, or not at all.
function hdr(w, h, light, packed) {
  const rows = [Buffer.from(`#?RADIANCE\n# made by a test\nFORMAT=32-bit_rle_rgbe\n\n-Y ${h} +X ${w}\n`)];
  for (let y = 0; y < h; y++) {
    const dots = Array.from({ length: w }, (_, x) => { const c = light((x + 0.5) / w, (y + 0.5) / h), m = Math.max(...c); if (m < 1e-30) return [0, 0, 0, 0]; const e = Math.floor(Math.log2(m)) + 1; return [...c.map((v) => Math.floor(v * 2 ** (8 - e))), e + 128]; });
    if (!packed) { rows.push(Buffer.from(dots.flat())); continue; } const out = [2, 2, w >> 8, w & 255];
    for (let k = 0; k < 4; k++) for (let x = 0; x < w;) { let n = 1; while (x + n < w && n < 127 && dots[x + n][k] === dots[x][k]) n++; if (n > 2) { out.push(128 + n, dots[x][k]); x += n; continue; } n = 1; while (x + n < w && n < 128 && !(x + n + 2 < w && dots[x + n][k] === dots[x + n + 1][k] && dots[x + n][k] === dots[x + n + 2][k])) n++; out.push(n, ...dots.slice(x, x + n).map((d) => d[k])); x += n; }
    rows.push(Buffer.from(out));
  }
  return Buffer.concat(rows);
}
// a sky with a sun in it, a lamp, and a ground
const light = (x, y) => { const a = P * (x - 0.5), b = Math.PI * (0.5 - y), d = [Math.cos(b) * Math.cos(a), Math.sin(b), Math.cos(b) * Math.sin(a)], to = (q, sharp) => Math.exp((d[0] * q[0] + d[1] * q[1] + d[2] * q[2] - 1) * sharp), sun = 60 * to([0.48, 0.6, 0.64], 900), lamp = 12 * to([-0.8, 0.1, 0.592], 120), up = Math.max(0, d[1]);
  return d[1] < 0 ? [0.18 + 0.1 * Math.sin(P * 8 * x) ** 2, 0.15, 0.1] : [0.5 - 0.3 * up + sun + lamp, 0.7 - 0.3 * up + 0.9 * sun + 0.4 * lamp, 1.1 - 0.2 * up + 0.7 * sun + 0.1 * lamp]; };
files['round.hdr'] = hdr(512, 256, light, true); files['flat.hdr'] = hdr(256, 128, light, false);

// a ball, a box and a sheet, as three.js makes them, for a model written here
const flat = (l) => Float32Array.from(l.flat());
function ball(r, m, n) { const p = [], d = [], u = [], t = []; for (let j = 0; j <= n; j++) for (let i = 0; i <= m; i++) { const a = P * i / m, b = Math.PI * j / n, q = [-Math.cos(a) * Math.sin(b), Math.cos(b), Math.sin(a) * Math.sin(b)]; p.push(q.map((x) => x * r)); d.push(q); u.push([i / m, j / n]); if (i < m && j < n) { const k = j * (m + 1) + i; if (j) t.push(k + 1, k, k + m + 2); if (j < n - 1) t.push(k, k + m + 1, k + m + 2); } } return { p, d, u, t }; }
const sheet = (s) => ({ p: [[-s, s, 0], [s, s, 0], [-s, -s, 0], [s, -s, 0]], d: [0, 0, 0, 0].map(() => [0, 0, 1]), u: [[0, 0], [2, 0], [0, 2], [2, 2]], t: [0, 2, 1, 2, 3, 1] });
function model() {
  const doc = { asset: { version: '2.0' }, scene: 0, scenes: [{ nodes: [] }], nodes: [], meshes: [], materials: [], accessors: [], bufferViews: [], images: [], textures: [], samplers: [{ wrapS: 33648, wrapT: 33071 }, { magFilter: 9728 }], extensionsUsed: ['KHR_texture_transform', 'KHR_materials_emissive_strength', 'KHR_materials_unlit'] }, parts = []; let at = 0;
  const view = (b) => { const x = Buffer.from(b.buffer, b.byteOffset, b.byteLength); doc.bufferViews.push({ buffer: 0, byteOffset: at, byteLength: x.length }); parts.push(x, Buffer.alloc(-x.length & 3)); at += x.length + (-x.length & 3); return doc.bufferViews.length - 1; };
  const read = (b, type, componentType, count, more = {}) => { doc.accessors.push({ bufferView: view(b), type, componentType, count, ...more }); return doc.accessors.length - 1; };
  const scan = {}, tex = (name, sampler) => { scan[name] ??= (doc.images.push({ bufferView: view(files[name]), mimeType: 'image/png' }), doc.images.length - 1); doc.textures.push({ source: scan[name], ...(sampler === undefined ? {} : { sampler }) }); return doc.textures.length - 1; };
  const thing = (g, material, x, y, more = {}) => {
    doc.materials.push(material); const p = flat(g.p), min = [0, 1, 2].map((k) => Math.min(...g.p.map((q) => q[k]))), max = [0, 1, 2].map((k) => Math.max(...g.p.map((q) => q[k])));
    doc.meshes.push({ primitives: [{ attributes: { POSITION: read(p, 'VEC3', 5126, g.p.length, { min, max }), NORMAL: read(flat(g.d), 'VEC3', 5126, g.p.length), TEXCOORD_0: read(flat(g.u), 'VEC2', 5126, g.p.length) }, indices: read(Uint16Array.from(g.t), 'SCALAR', 5123, g.t.length), material: doc.materials.length - 1 }] });
    doc.nodes.push({ mesh: doc.meshes.length - 1, translation: [x, y, 0], ...more }); doc.scenes[0].nodes.push(doc.nodes.length - 1);
  };
  const made = { index: tex('made.png') }, all = { pbrMetallicRoughness: { baseColorTexture: { index: tex('color.png') }, metallicRoughnessTexture: made }, normalTexture: { index: tex('bumps.png') }, occlusionTexture: made, emissiveTexture: { index: tex('glow.png') }, emissiveFactor: [1, 0.8, 0.6], extensions: { KHR_materials_emissive_strength: { emissiveStrength: 2 } } };
  thing(ball(1, 48, 24), all, -3.2, 1.6); thing(ball(1, 48, 24), { pbrMetallicRoughness: { baseColorFactor: [0.8, 0.8, 0.9, 1], metallicFactor: 0, roughnessFactor: 0.4 }, normalTexture: { index: tex('bumps.png'), scale: 1.7 }, occlusionTexture: { ...made, strength: 0.6 } }, -0.8, 1.6);
  thing(ball(1, 48, 24), { pbrMetallicRoughness: { baseColorTexture: { index: tex('glass.png') }, metallicFactor: 0, roughnessFactor: 0.2 }, alphaMode: 'BLEND' }, 1.6, 1.6); thing(sheet(1), { pbrMetallicRoughness: { baseColorTexture: { index: tex('fence.png') }, metallicFactor: 0 }, alphaMode: 'MASK', alphaCutoff: 0.4, doubleSided: true }, 3.8, 1.6, { rotation: [0, 0.9, 0, 0.43589] });
  const moved = { offset: [0.25, 0.1], rotation: 0.5, scale: [1.5, 1.5] }; thing(sheet(1), { pbrMetallicRoughness: { baseColorTexture: { index: tex('color.png', 0), extensions: { KHR_texture_transform: moved } }, metallicFactor: 0 } }, -3.2, -1.2); thing(sheet(1), { pbrMetallicRoughness: { baseColorTexture: { index: tex('signs.png', 1) }, metallicFactor: 0 } }, -0.8, -1.2);
  thing(sheet(1), { pbrMetallicRoughness: { baseColorTexture: { index: tex('fence.png') }, metallicFactor: 0 }, doubleSided: true, normalTexture: { index: tex('bumps.png') } }, 1.6, -1.2, { rotation: [0, 1, 0, 0] }); thing(sheet(1), { pbrMetallicRoughness: { baseColorTexture: { index: tex('color.png') }, baseColorFactor: [1, 0.5, 0.5, 1] }, extensions: { KHR_materials_unlit: {} } }, 4, -1.2);
  doc.buffers = [{ byteLength: at }]; let text = Buffer.from(JSON.stringify(doc)); text = Buffer.concat([text, Buffer.alloc(-text.length & 3, 32)]); const int = (...x) => Buffer.from(new Uint32Array(x).buffer), bin = Buffer.concat(parts);
  return Buffer.concat([int(0x46546c67, 2, 28 + text.length + bin.length, text.length, 0x4e4f534a), text, int(bin.length, 0x004e4942), bin]);
}
files['model.glb'] = model();

const START = `import three
fn start() -> three.World {
  let w = three.world()
  three.background(w, 0x223344)
  three.eye(w, 0.0, 0.5, 9.0)
  three.look_at(w, 0.0, 0.2, 0.0)
  let a = three.ambient(w, 0x8899aa, 0.6)
  let h = three.hemisphere(w, 0x88aaff, 0x554433, 1.5)
  let s = three.sun(w, 0xffffff, 2.5, -4.0, 6.0, 8.0)
`, JS = `const scene = new T.Scene(); scene.background = new T.Color(0x223344); const R = new T.WebGLRenderer({ canvas: view, antialias: true, preserveDrawingBuffer: true }); R.setSize(600, 400, false); const cam = new T.PerspectiveCamera(50, 1.5, 0.1, 1000); cam.position.set(0, 0.5, 9); cam.lookAt(0, 0.2, 0);
scene.add(new T.AmbientLight(0x8899aa, 0.6)); scene.add(new T.HemisphereLight(0x88aaff, 0x554433, 1.5)); const sun = new T.DirectionalLight(0xffffff, 2.5); sun.position.set(-4, 6, 8); scene.add(sun);
`, END = '}\nfn frame(w: three.World, time: float, dt: float) { }';
// Balls, ever rougher from left to right: metal, a plain paint, and one with lacquer; and three things of other kinds.
const BALLS = `  let ball = three.sphere(w, 0.62, 48, 24)
  let bumpy = three.photo(w, embed_bytes("bumps.png"))
  let made = three.photo(w, embed_bytes("made.png"))
  for i in 0..21 {
    let p = if i == 20 { three.matt(w, 0xccddee) } else { three.paint(w, if i < 6 { 0xffd080 } else if i < 12 { 0xc03020 } else { 0x204080 }) }
    three.rough(w, p, float(i % 6) / 5.0)
    if i < 6 { three.metal(w, p, 1.0) }
    if i >= 12 && i < 20 { three.lacquer(w, p, if i == 13 { 0.4 } else { 1.0 }, if i == 14 { 0.5 } else { 0.03 }) }
    if i >= 18 && i < 20 { three.rough(w, p, 0.6); three.bumps(w, p, bumpy, 1.0) }
    if i == 19 { three.metal(w, p, 1.0); three.rough_by(w, p, made); three.shade_by(w, p, made, 1.0) }
    three.place(w, three.mesh(w, ball, p), if i < 18 { float(i % 6) * 1.5 - 3.75 } else { float(i - 18) * 1.5 - 1.5 }, 2.6 - 1.45 * float(i / 6), 0.0)
  }
  w
`, JSBALLS = `const ball = new T.SphereGeometry(0.62, 48, 24), pic = (f) => new Promise((yes) => new T.TextureLoader().load('/files/' + f, (x) => { x.wrapS = x.wrapT = T.RepeatWrapping; x.anisotropy = 8; yes(x); })), bumpy = await pic('bumps.png'), made = await pic('made.png');
for (let i = 0; i < 21; i++) {
  const o = { color: i === 20 ? 0xccddee : i < 6 ? 0xffd080 : i < 12 ? 0xc03020 : 0x204080, roughness: i % 6 / 5 }; if (i < 6) o.metalness = 1; if (i >= 12 && i < 20) { o.clearcoat = i === 13 ? 0.4 : 1; o.clearcoatRoughness = i === 14 ? 0.5 : 0.03; }
  if (i === 18 || i === 19) { o.roughness = 0.6; o.normalMap = bumpy; } if (i === 19) { o.metalness = 1; o.roughnessMap = o.metalnessMap = o.aoMap = made; }
  if (i === 20) delete o.roughness; const m = new T.Mesh(ball, i === 20 ? new T.MeshLambertMaterial(o) : i >= 12 ? new T.MeshPhysicalMaterial(o) : new T.MeshStandardMaterial(o)); m.position.set(i < 18 ? i % 6 * 1.5 - 3.75 : (i - 18) * 1.5 - 1.5, 2.6 - 1.45 * Math.floor(i / 6), 0); scene.add(m);
}`, PLAIN = (more) => `import three
fn start() -> three.World {
  let w = three.world()
  three.background(w, 0x223344)
  three.eye(w, 0.0, 0.5, 9.0)
  three.look_at(w, 0.0, 0.2, 0.0)
${more}${BALLS}${END}`, JSPLAIN = JS.split('\n')[0] + '\n';
const scenes = {
  panorama: [PLAIN(`  three.panorama(w, embed_bytes("round.hdr"), 1.0)\n  three.film(w, 0.9)\n`), `${JSPLAIN}R.toneMapping = T.ACESFilmicToneMapping; R.toneMappingExposure = 0.9; const e = await new HDRLoader().loadAsync('/files/round.hdr'); e.mapping = T.EquirectangularReflectionMapping; scene.environment = scene.background = e; ${JSBALLS}`],
  turned: [PLAIN(`  three.panorama(w, embed_bytes("round.png"), 1.4)\n  three.background(w, 0x334455)\n  three.around(w, 0.8, 0.0)\n  let s = three.sun(w, 0xffffff, 1.5, -4.0, 6.0, 8.0)\n`), `${JSPLAIN}scene.background = new T.Color(0x334455); const e = await new T.TextureLoader().loadAsync('/files/round.png'); e.colorSpace = T.SRGBColorSpace; e.mapping = T.EquirectangularReflectionMapping; scene.environment = e; scene.environmentIntensity = 1.4; scene.environmentRotation.y = 0.8; const s = new T.DirectionalLight(0xffffff, 1.5); s.position.set(-4, 6, 8); scene.add(s); ${JSBALLS}`],
  small: [PLAIN(`  three.panorama(w, embed_bytes("flat.hdr"), 1.0)\n  three.around(w, -1.0, 0.0)\n`), `${JSPLAIN}const e = await new HDRLoader().loadAsync('/files/flat.hdr'); e.mapping = T.EquirectangularReflectionMapping; scene.environment = scene.background = e; scene.environmentRotation.y = scene.backgroundRotation.y = -1; ${JSBALLS}`],
  studio: [PLAIN(`  three.studio(w, 1.0)\n  three.film(w, 1.0)\n`), `${JSPLAIN}R.toneMapping = T.ACESFilmicToneMapping; scene.environment = new T.PMREMGenerator(R).fromScene(new RoomEnvironment(), 0.04).texture; ${JSBALLS}`],
  lacquer: [PLAIN(`  let a = three.ambient(w, 0x8899aa, 0.6)\n  let h = three.hemisphere(w, 0x88aaff, 0x554433, 1.5)\n  let s = three.sun(w, 0xffffff, 2.5, -4.0, 6.0, 8.0)\n  let l = three.lamp(w, 0xffaa66, 60.0, 3.0, 1.0, 4.0, 0.0)\n`), `${JS}const l = new T.PointLight(0xffaa66, 60); l.position.set(3, 1, 4); scene.add(l); ${JSBALLS}`],
  model: [`${START}  let m = three.model(w, embed_bytes("model.glb"))\n  w\n${END}`, `${JS}const g = await new GLTFLoader().loadAsync('/files/model.glb'); g.scene.traverse((o) => { for (const x of Object.values(o.material || {})) if (x && x.isTexture && x.magFilter === T.LinearFilter) x.anisotropy = 8; }); scene.add(g.scene);`],
  photos: [`${START}
  let wood = three.photo(w, embed_bytes("color.png"))
  let bumpy = three.photo(w, embed_bytes("bumps.png"))
  let made = three.photo(w, embed_bytes("made.png"))
  let fence = three.photo(w, embed_bytes("fence.png"))
  let ball = three.sphere(w, 1.0, 48, 24)
  let knot = three.torus_knot(w, 0.7, 0.25, 96, 16, 2, 3)
  let square = three.plane(w, 2.0, 2.0, 1, 1)
  for i in 0..8 {
    let p = if i == 6 { three.matt(w, 0xccddee) } else if i == 7 { three.unlit(w, 0xffffff) } else { three.paint(w, 0xffeedd) }
    if i != 1 { three.wrap(w, p, if i == 4 { fence } else { wood }, if i == 2 { 3.0 } else { 1.0 }, if i == 2 { 2.0 } else { 1.0 }) }
    if i == 0 || i == 1 || i == 5 || i == 6 { three.bumps(w, p, bumpy, if i == 1 { 1.5 } else { 0.8 }) }
    if i == 0 || i == 2 { three.rough_by(w, p, made); three.metal(w, p, 1.0) }
    if i == 0 || i == 3 || i == 6 { three.shade_by(w, p, made, 0.9) }
    if i == 3 { three.glow(w, p, 0xffffff, 0.7); three.glow_by(w, p, three.photo(w, embed_bytes("glow.png"))) }
    if i == 2 { three.slide(w, p, 0.3, 0.1, 0.0) }
    if i == 5 { three.slide(w, p, 0.2, 0.0, 0.7) }
    if i == 4 { three.cut_out(w, p, 0.5); three.both_sides(w, p) }
    let id = three.mesh(w, if i == 4 || i == 5 { square } else if i == 1 { knot } else { ball }, p)
    three.place(w, id, float(i % 4) * 2.5 - 3.75, 1.6 - 2.6 * float(i / 4), 0.0)
    three.turn(w, id, 0.2, float(i) * 0.3, 0.1)
  }
  w
${END}`, `${JS}const load = (f, more = {}) => new Promise((yes) => new T.TextureLoader().load('/files/' + f, (x) => { x.wrapS = x.wrapT = T.RepeatWrapping; x.anisotropy = 8; Object.assign(x, more); yes(x); })), color = { colorSpace: T.SRGBColorSpace };
const wood = () => load('color.png', color), ball = new T.SphereGeometry(1, 48, 24), knot = new T.TorusKnotGeometry(0.7, 0.25, 96, 16, 2, 3), square = new T.PlaneGeometry(2, 2), made = await load('made.png'), two = (a, b) => new T.Vector2(a, b);
for (let i = 0; i < 8; i++) {
  const o = { color: i === 6 ? 0xccddee : i === 7 ? 0xffffff : 0xffeedd }; let map = i === 1 ? null : i === 4 ? await load('fence.png', color) : await wood(); if (map) o.map = map; const all = [map];
  if ([0, 1, 5, 6].includes(i)) { o.normalMap = await load('bumps.png'); o.normalScale = i === 1 ? two(1.5, 1.5) : two(0.8, 0.8); all.push(o.normalMap); }
  if (i === 0 || i === 2) { o.roughnessMap = o.metalnessMap = await load('made.png'); o.metalness = 1; all.push(o.roughnessMap); } if ([0, 3, 6].includes(i)) { o.aoMap = await load('made.png'); o.aoMapIntensity = 0.9; all.push(o.aoMap); }
  if (i === 3) { o.emissive = 0xffffff; o.emissiveIntensity = 0.7; o.emissiveMap = await load('glow.png', color); } if (i === 4) { o.alphaTest = 0.5; o.side = T.DoubleSide; }
  for (const x of all) if (x) { if (i === 2) { x.repeat.set(3, 2); x.offset.set(0.3, 0.1); } if (i === 5) { x.offset.set(0.2, 0); x.rotation = 0.7; } }
  const m = new T.Mesh(i === 4 || i === 5 ? square : i === 1 ? knot : ball, i === 6 ? new T.MeshLambertMaterial(o) : i === 7 ? new T.MeshBasicMaterial(o) : new T.MeshStandardMaterial(o)); m.position.set(i % 4 * 2.5 - 3.75, 1.6 - 2.6 * (i >> 2), 0); m.rotation.set(0.2, i * 0.3, 0.1); scene.add(m);
}`],
};
(async () => {
  const pages = {}, server = http.createServer((q, s) => {
    const f = q.url.startsWith('/three/') ? path.join(dir, path.normalize(q.url.slice(7))) : null, own = q.url.startsWith('/files/') && files[q.url.slice(7)]; s.setHeader('content-type', f ? 'text/javascript' : own ? (q.url.endsWith('png') ? 'image/png' : q.url.endsWith('hdr') ? 'application/octet-stream' : 'model/gltf-binary') : 'text/html'); s.end(f ? fs.readFileSync(f) : own || pages[q.url.slice(1)] || '');
  }).listen(0, '127.0.0.1'); await new Promise((r) => server.on('listening', r));
  const at = `http://127.0.0.1:${server.address().port}/`, b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }); let failed = 0;
  const shot = async (name) => {
    const p = await b.newPage({ viewport: { width: 600, height: 400 } }), said = (m) => { failed++; console.log(`${name}: ${m}`); }; p.on('pageerror', (e) => said(e.message)); p.on('console', (m) => { if (m.type() === 'error' || /WebGL|GL_/.test(m.text()) && !/Performance/.test(m.text())) said(m.text()); }); await p.goto(`${at}${name}#keep`); await p.waitForFunction('window.scene||window.done');
    const r = await p.evaluate(async () => { if (window.scene) { await scene.all(); scene.step(0); } const c = document.createElement('canvas'); c.width = 600; c.height = 400; const x = c.getContext('2d', { willReadFrequently: true }); x.drawImage(document.querySelector('canvas'), 0, 0, 600, 400); return [...x.getImageData(0, 0, 600, 400).data]; });
    if (keep) { fs.mkdirSync(keep, { recursive: true }); await p.screenshot({ path: path.join(keep, name + '.png') }); } await p.close(); return r;
  };
  const some = new RegExp(process.env.ONLY || '');      // (ONLY='studio|lacquer' draws only those)
  await Promise.all(Object.entries(scenes).filter(([name]) => some.test(name)).map(async ([name, [sp, js]]) => {
    pages[name + '-ours'] = build(sp, { readFile: (f) => (files[f] ? new Uint8Array(files[f]) : null) });
    pages[name + '-three'] = `<!DOCTYPE html><body style="margin:0"><canvas id=view width=600 height=400 style="display:block"></canvas><script type=importmap>{"imports":{"three":"/three/build/three.module.js"}}</script><script type=module>import * as T from 'three'; import { GLTFLoader } from '/three/examples/jsm/loaders/GLTFLoader.js'; import { HDRLoader } from '/three/examples/jsm/loaders/HDRLoader.js'; import { RoomEnvironment } from '/three/examples/jsm/environments/RoomEnvironment.js'; const view = document.getElementById('view'); ${js} R.render(scene, cam); window.done = 1;</script>`;
    const [x, y] = await Promise.all([shot(name + '-ours'), shot(name + '-three')]); let sum = 0, off = 0, light = 0; for (let i = 0; i < x.length; i += 4) { const d = Math.max(...[0, 1, 2].map((k) => Math.abs(x[i + k] - y[i + k]))); sum += d; if (d > 8) off++; light += y[i]; }
    const n = x.length / 4, bad = off / n > (/^(?:panorama|small)$/.test(name) ? 0.02 : 0.005) || light / n < 10; if (bad) failed++; console.log(`${bad ? 'FAIL ' : 'ok   '}${name}: ${(sum / n).toFixed(2)} of 255 apart on average, ${(off / n * 100).toFixed(2)}% of the dots more than 8`);      // (a panorama is sharper here: three.js puts it onto a cube first)
  }));
  await b.close(); server.close(); process.exit(failed ? 1 : 0);
})();
