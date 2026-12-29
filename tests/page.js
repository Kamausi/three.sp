// What only a page can show: dragging, tapping, keys, shadows, what's behind glass, and a graphics card that forgets everything. Needs Playwright.
const { chromium } = require('playwright'), fs = require('fs'), os = require('os'), path = require('path'), { build, rehearse } = require('../build.js');
const src = `import three
struct Mine { world: three.World, count: [int], dt: [float] }
fn start() -> Mine {
  let w = three.world()
  three.background(w, 0x000000)
  three.eye(w, 0.0, 6.0, 8.0)
  let white = three.matt(w, 0xffffff)
  let floor = three.mesh(w, three.plane(w, 20.0, 20.0, 1, 1), white)
  three.turn(w, floor, -three.pi() / 2.0, 0.0, 0.0)
  let box = three.mesh(w, three.box(w, 2.0, 2.0, 2.0), three.unlit(w, 0xff0000))
  three.place(w, box, 0.0, 1.0, 0.0)
  let sun = three.sun(w, 0xffffff, 3.0, 5.0, 5.0, 0.0)
  three.shadows(w, sun, 8.0)
  let green = three.unlit(w, 0x00ff00)
  let blue = three.unlit(w, 0x0000ff)
  three.solid(w, green, 0.5)
  three.solid(w, blue, 0.5)
  let pane = three.plane(w, 1.0, 1.0, 1, 1)
  # the nearer one is made first, so only sorting gets them right
  for i in 0..2 { let g = three.mesh(w, pane, if i == 0 { green } else { blue }); three.place(w, g, 5.0, 1.0, 1.0 - float(i)) }
  Mine { world: w, count: [0, 0, -1], dt: [0.0] }
}
fn frame(m: Mine, time: float, dt: float) {
  let w = m.world
  three.orbit(w)
  try { m.dt[0] = dt } else { }
  if three.key(w, "left") || three.key(w, "a") { try { m.count[0] += 1 } else { } }
  if three.tapped(w) { try { m.count[1] += 1; m.count[2] = three.pick(w, three.mouse_x(w), three.mouse_y(w)).thing } else { } }
}`;
let failed = 0, passed = 0; const ok = (name, good, what) => { if (good) passed++; else { failed++; console.log('FAIL', name, what === undefined ? '' : JSON.stringify(what)); } };
(async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'three-')), file = path.join(dir, 'p.html'); fs.writeFileSync(file, build(src));
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), p = await b.newPage({ viewport: { width: 600, height: 400 }, hasTouch: true }); const wrong = []; p.on('pageerror', (e) => wrong.push(e.message));
  await p.goto('file://' + file + '#keep'); await p.waitForFunction('window.scene');
  const dot = (x, y) => p.evaluate(([x, y]) => { const px = new Uint8Array(4); scene.step(0.01); scene.gl.readPixels(x, 400 - y, 1, 1, scene.gl.RGBA, scene.gl.UNSIGNED_BYTE, px); return [...px].slice(0, 3); }, [x, y]);
  const at = (x, y, z) => p.evaluate((q) => { const v = scene.world.view.read(), m = scene.world.proj.read(), e = [0, 1, 2].map((r) => v[r] * q[0] + v[4 + r] * q[1] + v[8 + r] * q[2] + v[12 + r]); return [Math.round((m[0] * e[0] / -e[2] + 1) * 300), Math.round((1 - m[5] * e[1] / -e[2]) * 200)]; }, [x, y, z]);
  await dot(0, 0);
  const red = await dot(...await at(0, 1.5, 1)), light = await dot(...await at(3, 0, 3)), dark = await dot(...await at(-2, 0, 0)), glass = await dot(...await at(5, 1, 1));
  ok('the box', red[0] > 250 && red[1] < 5, red); ok('the floor in the sun', light[0] > 200, light); ok('the shadow, away from the sun', dark[0] < 10, dark); ok('no shadow on the other side', (await dot(...await at(2, 0, 0)))[0] > 200);
  ok('green glass in front of blue', glass[1] > glass[2] * 1.2 && glass[2] > 40, glass);
  const eye = () => p.evaluate(() => [...scene.world.camera.read()].slice(0, 3)), e0 = await eye();
  const [bx, by] = await at(0, 1.5, 1); await p.mouse.click(bx, by); await p.evaluate(() => scene.step(0.01)); const c1 = await p.evaluate(() => scene.state.count.read().map(Number)); ok('a tap hits the box', c1[1] === 1 && c1[2] === 1, [...c1]); ok('a tap does not turn', JSON.stringify(await eye()) === JSON.stringify(e0));
  await p.mouse.move(300, 200); await p.mouse.down(); await p.mouse.move(400, 230, { steps: 5 }); await p.mouse.up(); await p.evaluate(() => scene.step(0.01)); const e1 = await eye(), len = (v) => Math.hypot(...v);
  ok('dragging goes round', Math.abs(e1[0]) > 2 && Math.abs(len(e1) - len(e0)) < 1e-6, e1); ok('dragging is not a tap', Number(await p.evaluate(() => scene.state.count.at(1))) === 1);
  await p.mouse.wheel(0, 500); await p.waitForTimeout(100); await p.evaluate(() => scene.step(0.01)); ok('the wheel goes away', len(await eye()) > len(e1) * 1.2);
  await p.keyboard.down('ArrowLeft'); await p.evaluate(() => { scene.step(0.01); scene.step(0.01); }); await p.keyboard.up('ArrowLeft'); await p.evaluate(() => scene.step(0.01)); await p.keyboard.down('a'); await p.evaluate(() => scene.step(0.01)); await p.keyboard.up('a'); await p.evaluate(() => scene.step(0.01)); ok('keys', Number(await p.evaluate(() => scene.state.count.at(0))) === 3);
  const back = await p.evaluate(async () => { const x = scene.gl.getExtension('WEBGL_lose_context'), c = scene.gl.canvas; x.loseContext(); await new Promise((r) => setTimeout(r, 100)); scene.step(0.01); const again = new Promise((r) => c.addEventListener('webglcontextrestored', () => setTimeout(r, 0))); x.restoreContext(); await again; scene.step(0.01); const px = new Uint8Array(4); scene.gl.readPixels(300, 200, 1, 1, scene.gl.RGBA, scene.gl.UNSIGNED_BYTE, px); return [...px]; });
  ok('drawn again after the graphics card lost everything', back[0] > 30, back);
  await p.setViewportSize({ width: 300, height: 500 }); await p.evaluate(() => scene.step(0.01)); ok('another size', await p.evaluate(() => scene.gl.canvas.width === 300 && scene.gl.canvas.height === 500 && Math.abs(scene.world.camera.at(13) - 0.6) < 1e-9));
  ok('no errors', !wrong.length && await p.evaluate(() => scene.gl.getError()) === 0, wrong);
  // the page by itself, frame after frame
  const q = await b.newPage(); await q.goto('file://' + file); await q.waitForFunction('window.scene&&scene.stats.frames>5'); ok('runs by itself', await q.evaluate(() => document.getElementById('oops').hidden)); await q.close();
  // a graphics card that can't keep up: fewer dots while something moves, all of them as soon as nothing does. The frames come when this test says so: `card` is how many
  // milliseconds the card needs for a picture with all of its dots, and the screen takes a new one 60 times a second at most
  const slow = path.join(dir, 'slow.html'); fs.writeFileSync(slow, build('import three\nfn start() -> three.World { let w = three.world(); three.mesh(w, three.box(w, 1.0, 1.0, 1.0), three.matt(w, 0xffffff)); w }\nfn frame(w: three.World, t: float, dt: float) { if three.key(w, "m") { three.turn(w, 0, t, 0.0, 0.0) } }'));
  const r = await b.newPage({ viewport: { width: 600, height: 400 } }); await r.addInitScript(() => { let t = 0; window.card = 80; window.requestAnimationFrame = (f) => setTimeout(() => f(t += Math.max(1000 / 60, window.scene ? window.card * (scene.gl.canvas.width / 600) ** 2 : 0)), 0); }); await r.goto('file://' + slow); await r.waitForFunction('window.scene&&scene.stats.frames>200');
  const wide = (test) => r.waitForFunction(`(${test})(scene.gl.canvas.width)`, null, { timeout: 30000, polling: 50 })      // (not at every frame: that would make this clock go faster)
    .then(() => true, () => false);
  ok('a picture that stands still has all of its dots', await wide('(w) => w === 600')); await r.keyboard.down('m'); ok('fewer dots if the card is slow', await wide('(w) => w === 300')); await r.keyboard.up('m'); ok('all of them again when nothing moves', await wide('(w) => w === 600'));
  await r.evaluate('window.card = 3'); await r.keyboard.down('m'); ok('fewer again when it moves again', await wide('(w) => w < 600')); ok('and all of them once the card is quick enough', await wide('(w) => w === 600')); await r.close();
  const bad = (s) => { try { build(s); return ''; } catch (e) { return e.message; } };
  ok('mistakes are shown with their line', /scene\.spr:3/.test(bad('import three\nfn start() -> three.World { three.world() }\nfn frame(w: three.World, t: float, dt: float) { nothing(w) }')), bad('import three\nfn start() -> three.World { three.world() }\nfn frame(w: three.World, t: float, dt: float) { nothing(w) }')); ok('a scene without start', /start/.test(bad('import three')));
  const played = await rehearse('import three\nfn start() -> three.World { let w = three.world(); three.place(w, 7, 1.0, 2.0, 3.0); w }').then(() => 'fine', (e) => e.message); ok('mistakes that only show while it runs', /^scene\.spr: contract broken: requires is_thing\(w, id\) of 'three\.place' \(line \d+ of three\.spr\) with id = 7, x = 1/.test(played), played);
  const said = (s) => /aria-label="([^"]*)"/.exec(build(s))[1], plain = 'import three\nfn start() -> three.World { three.world() }'; ok('what it says to those who cannot see it', said(plain) === 'A 3D scene' && said('#   Boxes & "balls"\n' + plain) === 'Boxes &amp; &quot;balls&quot;', [said(plain), said('# Boxes\n' + plain)]);
  await b.close(); fs.rmSync(dir, { recursive: true }); console.log(`${passed} passed, ${failed} failed`); process.exit(failed ? 1 : 0);
})();
