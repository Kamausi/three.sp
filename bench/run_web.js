// Times bench.spr as a web page would run it (the scene stays in WebAssembly's memory): node run_web.js [things] [frames] [which] [folder of three.spr]
const fs = require('fs'), path = require('path'), home = process.env.SPROUT || path.join(__dirname, '../../Sprout'), S = require(home + '/src/load.js');
const [, , things = 50000, frames = 200, only = '', from = path.join(__dirname, '..')] = process.argv, n = +things, all = +frames;
const text = fs.readFileSync(path.join(__dirname, 'bench.spr'), 'utf8'), src = text.slice(0, text.indexOf('\nlet asked = '));
(async () => {
  const { fns, skipped } = await S.open(src, { modules: { three: fs.readFileSync(path.join(from, 'three.spr'), 'utf8') } });
  if (skipped && skipped.length) console.error('not in WebAssembly:', skipped);
  const f = fns, still = (w) => { f.look_frame(w, 0); return w; };
  const work = { turn: [() => f.rows(n, 1), (w, t) => f.turn_frame(w, n, t)], wave: [() => f.wave_start(n), (w, t) => f.wave_frame(w, n, t)], groups: [() => f.groups_start(n), (w, t) => f.groups_frame(w, n, t)], look: [() => still(f.rows(n, 1)), (w, t) => f.look_frame(w, t)],
    glass: [() => still(f.rows(n, 0.5)), (w, t) => f.look_frame(w, t)], make: [() => null, () => { const w = f.rows(n, 1); f.settled(w); return w; }, 5], shapes: [() => null, () => f.shapes_frame(), 5], pick: [() => f.pick_start(), (w) => f.pick_frame(w), 5] };
  for (const [name, [start, frame, share = 1]] of Object.entries(work)) {
    if (only && only !== name) continue;
    let w = start(), answer, time = 0; const ms = [], many = Math.min(all, Math.floor(all / share) + (share > 1 ? 1 : 0));
    for (let k = 0; k < many; k++) { time += 0.016; const t = performance.now(); if (w && (name === 'make' || name === 'shapes')) w.free(); const got = frame(w, time); ms.push(performance.now() - t); if (name === 'make' || name === 'shapes') w = got; else if (name === 'pick') answer = got; }
    ms.sort((a, b) => a - b); if (name === 'shapes') answer = f.corners(w); else if (name !== 'pick') answer = f.drawn(w);
    console.log(name, ms[0].toFixed(4), ms[ms.length >> 1].toFixed(4), Number(answer).toPrecision(7));
  }
})();
