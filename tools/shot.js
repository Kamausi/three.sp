// A picture of a built page: node tools/shot.js page.html out.png [seconds] [width] [height]. Needs Playwright.
const { chromium } = require('playwright'), path = require('path');
(async () => {
  const [page_, out, secs = '1', w = '900', h = '600'] = process.argv.slice(2), b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: +w, height: +h } }); p.on('console', (m) => { if (!/Performance/.test(m.text())) console.log(m.text()); }); p.on('pageerror', (e) => console.log('ERROR', e.message));
  await p.goto('file://' + path.resolve(page_) + '#keep'); await p.waitForTimeout(300);
  console.log(await p.evaluate(async (s) => { if (!window.scene) return document.getElementById('oops').textContent; await scene.all(); scene.step(0); scene.step(+s); return `${scene.stats.calls} calls, ${scene.world.runs.length / 8} runs, gl error ${scene.gl.getError()}, think ${(scene.stats.think / 2).toFixed(2)} ms`; }, secs));
  await p.screenshot({ path: out }); await b.close();
})();
