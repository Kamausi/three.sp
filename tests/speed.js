// How long the page's own code takes for one frame of many turning cubes: three.sp, three.js, and three.js with everything grouped by
// hand (InstancedMesh). What the graphics card then does isn't in it. node tests/speed.js [rounds]. Needs Playwright and three.js.
const fs = require('fs'), path = require('path'), http = require('http'), { chromium } = require('playwright'), { build } = require('../build.js');
const dir = process.env.THREE || path.join(__dirname, '..', 'node_modules', 'three'), rounds = +(process.argv[2] || 3);
const ours = (n) => build(`import three
fn start() -> three.World {
  let w = three.world()
  let cube = three.box(w, 1.0, 1.0, 1.0)
  let p = three.paint(w, 0xcc7744)
  let s = three.sun(w, 0xffffff, 3.0, 5.0, 8.0, 6.0)
  three.eye(w, 0.0, 0.0, 120.0)
  for i in 0..${n} { let id = three.mesh(w, cube, p); three.place(w, id, float(i % 100) * 2.0 - 100.0, float(i / 100 % 50) * 2.0 - 50.0, 0.0 - float(i / 5000) * 2.0) }
  w
}
fn frame(w: three.World, time: float, dt: float) { for i in 0..${n} { three.turn(w, i, time + float(i), time * 0.5, 0.0) } }`);
const theirs = (n, by) => `<!DOCTYPE html><canvas id=view width=300 height=200></canvas><script type=module>import * as T from '/three/three.module.js';
const R = new T.WebGLRenderer({ canvas: document.getElementById('view') }), scene = new T.Scene(), cam = new T.PerspectiveCamera(50, 1.5, 0.1, 1000), g = new T.BoxGeometry(1, 1, 1), m = new T.MeshStandardMaterial({ color: 0xcc7744 }), sun = new T.DirectionalLight(0xffffff, 3); R.setSize(300, 200, false); sun.position.set(5, 8, 6); scene.add(sun); cam.position.z = 120;
const at = (o, i) => o.position.set(i % 100 * 2 - 100, (i / 100 | 0) % 50 * 2 - 50, -(i / 5000 | 0) * 2); let time = 0;
${by ? `const all = new T.InstancedMesh(g, m, ${n}), o = new T.Object3D(); scene.add(all); window.step = () => { time += 0.016; for (let i = 0; i < ${n}; i++) { at(o, i); o.rotation.set(time + i, time * 0.5, 0); o.updateMatrix(); all.setMatrixAt(i, o.matrix); } all.instanceMatrix.needsUpdate = true; R.render(scene, cam); };`
    : `const all = []; for (let i = 0; i < ${n}; i++) { const o = new T.Mesh(g, m); at(o, i); scene.add(o); all.push(o); } window.step = () => { time += 0.016; for (let i = 0; i < ${n}; i++) all[i].rotation.set(time + i, time * 0.5, 0); R.render(scene, cam); };`}
window.gl = R.getContext();</script>`;
(async () => {
  const pages = {}, server = http.createServer((q, s) => { const f = q.url.startsWith('/three/') ? path.join(dir, 'build', path.basename(q.url)) : null; s.setHeader('content-type', f ? 'text/javascript' : 'text/html'); s.end(f ? fs.readFileSync(f) : pages[q.url.slice(1)] || ''); }).listen(0, '127.0.0.1'); await new Promise((r) => server.on('listening', r));
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), at = `http://127.0.0.1:${server.address().port}/`;
  for (const n of [1000, 10000, 50000]) {
    pages.sp = ours(n); pages.js = theirs(n, false); pages.by = theirs(n, true); const best = {};
    for (let k = 0; k < rounds; k++) for (const w of ['sp', 'js', 'by']) {
      const p = await b.newPage({ viewport: { width: 300, height: 200 } }); await p.goto(at + w + '#keep'); await p.waitForFunction('window.scene||window.step');
      const t = await p.evaluate(async (n) => { const f = window.step || (() => scene.step(0.016)), gl = window.gl || scene.gl, ts = [], px = new Uint8Array(4); for (let i = 0; i < (n > 10000 ? 12 : 25); i++) { const a = performance.now(); f(); ts.push(performance.now() - a); gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px); await new Promise((r) => setTimeout(r, 0)); } ts.splice(0, 4); return ts.sort((a, b) => a - b)[ts.length >> 1]; }, n);
      best[w] = Math.min(best[w] || 1e9, t); await p.close();
    }
    console.log(`${n} cubes: three.sp ${best.sp.toFixed(1)} ms, three.js ${best.js.toFixed(1)} ms, three.js grouped by hand ${best.by.toFixed(1)} ms`);
  }
  await b.close(); server.close();
})();
