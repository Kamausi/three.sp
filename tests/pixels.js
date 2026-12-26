// One scene drawn by three.sp and by three.js, compared dot by dot. Needs Playwright and three.js (see numbers.mjs). A folder's name keeps the pictures.
const fs = require('fs'), path = require('path'), http = require('http'), { chromium } = require('playwright'), { build } = require('../build.js');
const dir = process.env.THREE || path.join(__dirname, '..', 'node_modules', 'three'), keep = process.argv[2];
const scene = (light, film, flat) => ({
  sp: `import three
fn start() -> three.World {
  let w = three.world()
  three.background(w, 0x223344)
  ${film ? 'three.film(w, 1.2)' : ''}
  three.eye(w, 3.0, 4.0, 9.0)
  three.look_at(w, 0.0, 0.5, 0.0)
  ${flat ? 'three.flat_lens(w, 9.0, 0.1, 100.0)' : ''}
  ${light[0]}
  let shapes = [three.sphere(w, 1.0, 48, 24), three.box(w, 1.6, 1.6, 1.6), three.torus_knot(w, 0.7, 0.25, 96, 16, 2, 3), three.icosahedron(w, 1.1, 0)]
  for i in 0..12 {
    let p = if i < 8 { three.paint(w, 0xcc7744 + i * 4000) } else if i < 10 { three.matt(w, 0x44aa88) } else { three.unlit(w, 0xaa4488) }
    three.rough(w, p, 0.15 + float(i) * 0.1)
    if i % 2 == 1 { three.metal(w, p, 0.8) }
    if i == 4 { three.glow(w, p, 0x2244ff, 0.5) }
    if i == 5 || i == 10 { three.solid(w, p, 0.5) }
    let id = three.mesh(w, shapes[i % 4] or 0, p)
    three.place(w, id, float(i % 4) * 2.4 - 3.6, float(i / 4) * 2.4 - 1.4, 0.0 - float(i / 4))
    three.turn(w, id, 0.4, float(i) * 0.5, 0.1)
    three.size(w, id, 1.0, 1.0 + float(i % 3) * 0.2, 1.0)
  }
  let floor = three.paint(w, 0xffffff)
  three.wrap(w, floor, three.checks(w, 0xeeeeee, 0x777777), 8.0, 8.0)
  let f = three.mesh(w, three.plane(w, 30.0, 30.0, 1, 1), floor)
  three.place(w, f, 0.0, 0.0 - 3.0, 0.0)
  three.turn(w, f, 0.0 - three.pi() / 2.0, 0.0, 0.0)
  w
}
fn frame(w: three.World, time: float, dt: float) { }`,
  js: `const scene = new T.Scene(); scene.background = new T.Color(0x223344); const R = new T.WebGLRenderer({ canvas: view, antialias: true, preserveDrawingBuffer: true }); R.setSize(600, 400, false);
${film ? 'R.toneMapping = T.ACESFilmicToneMapping; R.toneMappingExposure = 1.2;' : ''}
const cam = ${flat ? 'new T.OrthographicCamera(-6.75, 6.75, 4.5, -4.5, 0.1, 100)' : 'new T.PerspectiveCamera(50, 1.5, 0.1, 1000)'}; cam.position.set(3, 4, 9); cam.lookAt(0, 0.5, 0); const add = (x) => { scene.add(x); return x; };
${light[1]}
const shapes = [new T.SphereGeometry(1, 48, 24), new T.BoxGeometry(1.6, 1.6, 1.6), new T.TorusKnotGeometry(0.7, 0.25, 96, 16, 2, 3), new T.IcosahedronGeometry(1.1, 0)];
for (let i = 0; i < 12; i++) {
  const p = i < 8 ? new T.MeshStandardMaterial({ color: 0xcc7744 + i * 4000, roughness: 0.15 + i * 0.1, metalness: i % 2 ? 0.8 : 0 }) : i < 10 ? new T.MeshLambertMaterial({ color: 0x44aa88 }) : new T.MeshBasicMaterial({ color: 0xaa4488 });
  if (i === 4) { p.emissive.set(0x2244ff); p.emissiveIntensity = 0.5; } if (i === 5 || i === 10) { p.transparent = true; p.opacity = 0.5; }
  const m = add(new T.Mesh(shapes[i % 4], p)); m.position.set(i % 4 * 2.4 - 3.6, (i >> 2) * 2.4 - 1.4, -(i >> 2)); m.rotation.set(0.4, i * 0.5, 0.1); m.scale.set(1, 1 + i % 3 * 0.2, 1);
}
const x = new T.DataTexture(new Uint8Array([238,238,238,255,119,119,119,255,119,119,119,255,238,238,238,255]), 2, 2); x.colorSpace = T.SRGBColorSpace; x.wrapS = x.wrapT = T.RepeatWrapping; x.repeat.set(8, 8); x.magFilter = T.NearestFilter; x.minFilter = T.LinearMipmapLinearFilter; x.generateMipmaps = true; x.needsUpdate = true;
const f = add(new T.Mesh(new T.PlaneGeometry(30, 30), new T.MeshStandardMaterial({ map: x }))); f.position.y = -3; f.rotation.x = -Math.PI / 2; R.render(scene, cam);` });
const LIGHTS = {
  sun: ['let s = three.sun(w, 0xfff0dd, 3.0, 5.0, 8.0, 6.0)', 'add(new T.DirectionalLight(0xfff0dd, 3)).position.set(5, 8, 6);'],
  lamp: ['let l = three.lamp(w, 0xffddaa, 90.0, 0.0, 4.0, 4.0, 14.0)', 'add(new T.PointLight(0xffddaa, 90, 14)).position.set(0, 4, 4);'],
  spot: ['let l = three.spot(w, 0xffffff, 400.0, three.v3(4.0, 7.0, 6.0), three.v3(0.0, 0.0, 0.0), 0.4, 0.5)', 'add(new T.SpotLight(0xffffff, 400, 0, 0.4, 0.5)).position.set(4, 7, 6);'],
  all: ['let a = three.ambient(w, 0x8899aa, 0.6)\n  let h = three.hemisphere(w, 0x88aaff, 0x554433, 1.5)\n  let s = three.sun(w, 0xffffff, 2.0, 0.0 - 4.0, 6.0, 2.0)\n  three.fog(w, 0x223344, 6.0, 20.0)', 'add(new T.AmbientLight(0x8899aa, 0.6)); add(new T.HemisphereLight(0x88aaff, 0x554433, 1.5)); add(new T.DirectionalLight(0xffffff, 2)).position.set(-4, 6, 2); scene.fog = new T.Fog(0x223344, 6, 20);'],
};
(async () => {
  const pages = {}, server = http.createServer((q, s) => { const f = q.url.startsWith('/three/') ? path.join(dir, 'build', path.basename(q.url)) : null; s.setHeader('content-type', f ? 'text/javascript' : 'text/html'); s.end(f ? fs.readFileSync(f) : pages[q.url.slice(1)] || ''); }).listen(0, '127.0.0.1'); await new Promise((r) => server.on('listening', r));
  const at = `http://127.0.0.1:${server.address().port}/`, b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }); let failed = 0;
  const shot = async (name) => { const p = await b.newPage({ viewport: { width: 600, height: 400 } }); p.on('pageerror', (e) => { failed++; console.log(name, e.message); }); await p.goto(`${at}${name}#keep`); await p.waitForFunction('window.scene||window.done'); const r = await p.evaluate(() => { if (window.scene) scene.step(0); const c = document.createElement('canvas'); c.width = 600; c.height = 400; const x = c.getContext('2d'); x.drawImage(document.getElementById('view'), 0, 0); return [...x.getImageData(0, 0, 600, 400).data]; }); if (keep) await p.screenshot({ path: path.join(keep, name + '.png') }); await p.close(); return r; };
  await Promise.all([['sun', LIGHTS.sun], ['lamp', LIGHTS.lamp], ['spot', LIGHTS.spot], ['all', LIGHTS.all], ['film', LIGHTS.sun, true], ['flat', LIGHTS.sun, false, true]].map(async ([name, light, film, flat]) => {
    const s = scene(light, film, flat); pages[name + '-ours'] = build(s.sp); pages[name + '-three'] = `<!DOCTYPE html><body style="margin:0"><canvas id=view width=600 height=400 style="display:block"></canvas><script type=module>import * as T from '/three/three.module.js'; const view = document.getElementById('view'); ${s.js} window.done = 1;</script>`;
    const [x, y] = await Promise.all([shot(name + '-ours'), shot(name + '-three')]); let sum = 0, off = 0, light_ = 0; for (let i = 0; i < x.length; i += 4) { const d = Math.max(...[0, 1, 2].map((k) => Math.abs(x[i + k] - y[i + k]))); sum += d; if (d > 8) off++; light_ += y[i]; }
    const n = x.length / 4, bad = off / n > 0.005 || light_ / n < 10; if (bad) failed++; console.log(`${bad ? 'FAIL ' : 'ok   '}${name}: ${(sum / n).toFixed(2)} of 255 apart on average, ${(off / n * 100).toFixed(2)}% of the dots more than 8`);
  }));
  await b.close(); server.close(); process.exit(failed ? 1 : 0);
})();
