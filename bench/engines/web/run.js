// The eight kinds of work of bench/, in a browser, by the engines that run there: how long the page's own code takes for a frame, WebGL calls included. What the graphics card then does isn't in it.
//   ENGINES=folder/node_modules THREE=folder/three SPROUT=folder node run.js [things] [frames] [rounds] [kind,kind] [engine,engine]       (WAY=1: only by hand, WAY=0: only the other way)
const fs = require('fs'), path = require('path'), http = require('http'), { chromium } = require('playwright');
const top = process.env.TOP || path.join(__dirname, '../../..'), mods = process.env.ENGINES || path.join(top, 'node_modules'), three = process.env.THREE || path.join(mods, 'three');
const [, , things = '50000', frames = '60', rounds = '2', kinds = '', engines = ''] = process.argv, n = +things, KINDS = ['turn', 'wave', 'groups', 'look', 'glass', 'make', 'shapes', 'pick'].filter((k) => !kinds || kinds.split(',').includes(k)), ALL = ['sprout', 'three', 'babylon', 'playcanvas', 'filament', 'deckgl', 'cesium'].filter((k) => !engines || engines.split(',').includes(k));
const NAMES = { sprout: 'three.spr', three: 'three.js', babylon: 'Babylon.js', playcanvas: 'PlayCanvas', filament: 'Filament', deckgl: 'deck.gl', cesium: 'CesiumJS' };
function ours(kind, n) {
  const { build } = require(path.join(top, 'build.js')), all = fs.readFileSync(path.join(top, 'bench/bench.spr'), 'utf8'), lib = all.slice(0, all.indexOf('\nlet asked = '));
  const s = { turn: [`rows(${n}, 1.0)`, `for i in 0..${n} { three.turn(w, i, time + float(i), time * 0.5, 0.0) }`], wave: [`wave_start(${n})`, fs.readFileSync(path.join(top, 'bench/bench.spr'), 'utf8').match(/fn wave_frame[^\n]*\n([\s\S]*?)  three\.prepare/)[1].replace(/0\.\.n/, `0..${n}`)], groups: [`groups_start(${n})`, `for g in 0..${n} / 50 { three.turn(w, 50 * g, time + float(50 * g), time * 0.5, 0.0) }`],
    look: [`rows(${n}, 1.0)`, 'camera(w, sin(time) * 120.0, 20.0, cos(time) * 120.0)'], glass: [`rows(${n}, 0.5)`, 'camera(w, sin(time) * 120.0, 20.0, cos(time) * 120.0)'], make: [`rows(${n}, 1.0)`, 'if time > 1.0e9 { camera(w, 0.0, 0.0, 0.0) }'], shapes: ['shapes_frame()', 'if time > 1.0e9 { camera(w, 0.0, 0.0, 0.0) }'], pick: ['pick_start()', 'if time > 1.0e9 { camera(w, 0.0, 0.0, 0.0) }'] }[kind];
  return build(`${lib}\nfn start() -> three.World {\n  let w = ${s[0]}\n  let s = three.sun(w, 0xffffff, 3.0, 5.0, 8.0, 6.0)\n  w\n}\nfn frame(w: three.World, time: float, dt: float) {\n${s[1]}\n}\n`, { name: 'bench.spr' });
}
(async () => {
  const built = new Map(), types = { '.js': 'text/javascript', '.mjs': 'text/javascript', '.wasm': 'application/wasm', '.html': 'text/html' };
  const server = http.createServer((q, s) => {
    const u = new URL(q.url, 'http://x'), p = u.pathname; s.setHeader('Cross-Origin-Opener-Policy', 'same-origin'); s.setHeader('Cross-Origin-Embedder-Policy', 'require-corp');      // (so that the clock isn't rounded to a tenth of a millisecond)
    if (p === '/page') { s.setHeader('content-type', 'text/html'); s.end('<!DOCTYPE html><body style="margin:0"><canvas id=view width=300 height=200 style="width:300px;height:200px"></canvas>'); return; }
    if (p === '/built') { const k = q.url; if (!built.has(k)) built.set(k, ours(u.searchParams.get('kind'), +u.searchParams.get('n')).replace('window.scene = scene;', 'scene.fns = fns; window.scene = scene;')); s.setHeader('content-type', 'text/html'); s.end(built.get(k)); return; }
    const f = p.startsWith('/three/') ? path.join(three, p.slice(7)) : /^\/(babylonjs|playcanvas|filament|deck\.gl|cesium)\//.test(p) ? path.join(mods, p) : path.join(__dirname, p); if (!fs.existsSync(f)) { s.statusCode = 404; s.end(); return; } s.setHeader('content-type', types[path.extname(f)] || 'application/octet-stream'); s.end(fs.readFileSync(f));
  }).listen(0, '127.0.0.1'); await new Promise((r) => server.on('listening', r)); const at = `http://127.0.0.1:${server.address().port}`;
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), best = {}, mid = {};
  for (let r = 0; r < +rounds; r++) for (const kind of KINDS) for (const e of ALL) for (let way = 0; way < 2; way++) {
    const key = `${kind} ${e} ${way}`; if (r && best[key] === undefined) continue; const p = await b.newPage({ viewport: { width: 300, height: 200 } }); let said = '', late = 0; p.on('pageerror', (x) => { said = said || x.message; });
    try {
      await p.goto(e === 'sprout' ? `${at}/built?kind=${kind}&n=${n}#keep` : `${at}/page`); const t = await Promise.race([p.evaluate(async ([e, kind, n, frames, way, only]) => {
        const m = await import(`/${e}.js`); if (way >= m.ways[kind] || (+way !== +only && only && e !== 'sprout')) return null; let f = await m.start(kind, n, way); if (typeof f === 'function') f = { frame: f }; const gl = () => m.gl, px = new Uint8Array(4), ms = []; let gone = 0; const few = ['make', 'shapes', 'pick'].includes(kind); let t = 0, said;
        const many = Math.min(few ? Math.ceil(frames / 4) : frames, f.most || 1e9), until = performance.now() + 9000;
        for (let i = 0; i < many + 8 && (i < 14 || performance.now() < until); i++) { await new Promise(requestAnimationFrame); t += 0.016; const a = performance.now(); said = f.frame(t); const z = performance.now() - a; if (said === 'skipped') { gone++; if (gone < 9 * many) i--; } else if (i > 7) ms.push(z); if (f.after) f.after(); const g = gl(); if (g) g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px); }
        ms.sort((a, b) => a - b); return [ms[0], ms[ms.length >> 1], typeof said === 'number' ? said : null];
      }, [e, kind, n, +frames, way, process.env.WAY || '']), new Promise((_, no) => { late = setTimeout(() => no(new Error('too long')), +(process.env.LIMIT || 120000)); })]);
      if (t && process.env.PIX && !r) await p.screenshot({ path: `${process.env.PIX}/${kind}-${e}-${way}.png` });
      if (t) { best[key] = Math.min(best[key] ?? 1e9, t[0]); mid[key] = Math.min(mid[key] ?? 1e9, t[1]); if (!r && process.env.SHOW) console.log(key, t[0].toFixed(2), t[1].toFixed(2), t[2] ?? ''); }
    } catch (x) { if (!r) console.log(`${key}: ${(said || x.message).split('\n')[0].slice(0, 200)}`); }
    clearTimeout(late); await p.close();
  }
  await b.close(); server.close(); const cols = ALL.flatMap((e) => [0, 1].map((w) => [e, w])).filter(([e, w]) => KINDS.some((k) => mid[`${k} ${e} ${w}`] !== undefined));
  console.log(`\n| ${n.toLocaleString('en')} things, middle frame in ms | ${cols.map(([e, w]) => NAMES[e] + (w ? ', by hand' : '')).join(' | ')} |\n|---|${cols.map(() => '---:|').join('')}`);
  for (const k of KINDS) { const l = cols.map(([e, w]) => mid[`${k} ${e} ${w}`]), least = Math.min(...l.filter((x) => x !== undefined)); console.log(`| ${k} | ${l.map((x) => (x === undefined ? '' : x === least ? `**${x.toFixed(2)}**` : x.toFixed(2))).join(' | ')} |`); }
  if (process.env.OUT) fs.writeFileSync(process.env.OUT, JSON.stringify({ n, best, mid }));
})();
