// The same eight kinds of work for a 3D library, by three.spr and by the family of C: C, C++, Objective-C and C# as programs of their own,
// and C as WebAssembly, the way a web page would run it. Each written with care in its own language, one thread each.
//   node bench/run.js [things] [frames] [rounds] [kind,kind]       (alone on the machine; NATIVE=0 or WEB=0 leaves one half out)
// What isn't installed is left out: clang, gcc, clang++, g++, dotnet, gobjc, wasm-ld with wasi-libc. SPROUT= is the compiler's folder.
// C, C++ and Objective-C are built by every compiler here with -O2, -O3 and -Ofast, and the quickest counts, for each kind anew.
const fs = require('fs'), os = require('os'), path = require('path'), { spawnSync, spawn } = require('child_process');
const home = process.env.SPROUT || path.join(__dirname, '../../Sprout'), top = path.join(__dirname, '..'), out = process.env.OUT || fs.mkdtempSync(path.join(os.tmpdir(), 'three-bench-'));
const [, , things = '50000', frames = '200', rounds = '2', kinds = ''] = process.argv, KINDS = ['turn', 'wave', 'groups', 'look', 'glass', 'make', 'shapes', 'pick'].filter((k) => !kinds || kinds.split(',').includes(k));
const SAYS = { turn: 'every thing turns', wave: 'every thing moves, four shapes', groups: 'groups of 49 turn', look: 'only the camera moves', glass: 'see-through, sorted by depth', make: 'a new scene', shapes: 'a knot and a ball, 80,000 corners', pick: '100 rays, 1,000 knots' };
const has = (c) => !spawnSync(c, ['--version']).error, run = (cmd, args, o = {}) => new Promise((done) => { const p = spawn(cmd, args, { cwd: __dirname, ...o }); let text = ''; p.stdout.on('data', (d) => { text += d; }); p.stderr.on('data', (d) => { text += d; }); p.on('error', (e) => done({ code: 1, text: String(e) })); p.on('close', (code) => done({ code, text })); });
const native = process.env.NATIVE !== '0', web = process.env.WEB !== '0', all = [];
const add = (name, half, build, start) => all.push({ name, half, build, start, best: {}, mid: {}, said: {} });

for (const o of native ? ['O2', 'O3', 'Ofast'] : []) {
  for (const cc of ['clang', 'gcc'].filter(has)) add('C', 'native', [cc, [`-${o}`, '-march=native', '-o', `${out}/c_${cc}_${o}`, 'bench.c', '-lm']], [`${out}/c_${cc}_${o}`]);
  for (const cc of ['clang++', 'g++'].filter(has)) add('C++', 'native', [cc, ['-std=c++20', `-${o}`, '-march=native', '-o', `${out}/cpp_${cc}_${o}`, 'bench.cpp']], [`${out}/cpp_${cc}_${o}`]);
  if (has('gcc')) add('Objective-C', 'native', ['gcc', ['-std=gnu11', `-${o}`, '-march=native', '-o', `${out}/objc_${o}`, 'bench.m', '-lobjc', '-lm']], [`${out}/objc_${o}`]);
}
if (native && has('dotnet')) add('C#', 'native', ['dotnet', ['build', '-c', 'Release', '-o', `${out}/cs`, `--property:BaseIntermediateOutputPath=${out}/csobj/`], { cwd: path.join(__dirname, 'cs'), env: { ...process.env, DOTNET_CLI_TELEMETRY_OPTOUT: '1', DOTNET_NOLOGO: '1' } }], [`${out}/cs/cs`]);
for (const o of web && has('clang') ? ['O2', 'O3', 'Ofast'] : []) add('C', 'web', ['clang', ['--target=wasm32-wasi', `-${o}`, '-msimd128', '-mbulk-memory', '-Wl,-z,stack-size=1048576', '-o', `${out}/c_${o}.wasm`, 'bench.c', '-lm']], [process.execPath, '--no-warnings', path.join(__dirname, 'run_wasm.mjs'), `${out}/c_${o}.wasm`]);
if (native) {
  fs.mkdirSync(`${out}/sp`, { recursive: true }); for (const [f, from] of [['three.spr', top], ['bench.spr', __dirname]]) fs.copyFileSync(path.join(from, f), `${out}/sp/${f}`);
  add('three.spr', 'native', [process.execPath, [path.join(home, 'bin/sprout'), 'build', 'bench.spr', '-o', 'bench'], { cwd: `${out}/sp` }], null);
}
if (web) add('three.spr', 'web', null, [process.execPath, path.join(__dirname, 'run_web.js')]);

(async () => {
  const todo = all.filter((p) => p.build), work = async () => { for (let p; (p = todo.shift());) { const r = await run(...p.build); if (r.code) { p.gone = true; console.error(`${p.name} (${p.build[0]}) can't be built here: ${r.text.split('\n').find((l) => /error|cannot|not found/i.test(l)) || r.text.slice(0, 200)}`); } } };
  await Promise.all([1, 2, 3, 4].slice(0, Math.max(1, os.cpus().length)).map(work));
  for (let k = 0; k < +rounds; k++) for (const p of all) for (const kind of p.gone ? [] : KINDS) {
    if (!p.start) fs.writeFileSync(`${out}/sp/bench.txt`, `${things} ${frames} ${kind}\n`);
    const [cmd, ...args] = p.start || [`${out}/sp/bench`], r = await run(cmd, p.start ? [...args, things, frames, kind] : [], p.start ? {} : { cwd: `${out}/sp` }), m = r.text.match(new RegExp(`^${kind}\\s+([\\d.]+)\\s+([\\d.]+)\\s+(\\S+)`, 'm'));
    if (!m) { console.error(`${p.name}, ${kind}: ${r.text.slice(0, 200)}`); process.exitCode = 1; continue; }
    p.best[kind] = Math.min(p.best[kind] ?? 1e9, +m[1]); p.mid[kind] = Math.min(p.mid[kind] ?? 1e9, +m[2]); p.said[kind] = +m[3];
  }
  // does everyone say the same? (near enough: some work with 32 bits, and with glass, things at the same depth may be sorted either way)
  for (const kind of KINDS) { const want = all.find((p) => p.said[kind] !== undefined).said[kind]; for (const p of all) if (p.said[kind] !== undefined && Math.abs(p.said[kind] - want) > Math.abs(want) * (kind === 'glass' ? 0.05 : 0.002)) { console.error(`${kind}: ${p.name} says ${p.said[kind]}, the first one ${want}`); process.exitCode = 1; } }
  const show = (half, title, at) => {
    const names = [...new Set(all.filter((p) => p.half === half && !p.gone).map((p) => p.name))].sort((a, b) => (b === 'three.spr') - (a === 'three.spr')), least = (n, k) => Math.min(...all.filter((p) => p.half === half && p.name === n && p[at][k] !== undefined).map((p) => p[at][k]));
    console.log(`\n${title}\n\n| ${Number(things).toLocaleString('en')} things | ${names.join(' | ')} |\n|---|${names.map(() => '---:|').join('')}`);
    for (const k of KINDS) { const t = names.map((n) => least(n, k)), low = Math.min(...t); console.log(`| ${SAYS[k]} | ${t.map((x) => (x === low ? `**${x.toFixed(2)}**` : x === 1e9 || !isFinite(x) ? '' : x.toFixed(2))).join(' | ')} |`); }
  };
  for (const [half, title] of [['native', 'As programs of their own'], ['web', 'In a browser\'s engine (WebAssembly)']]) if (all.some((p) => p.half === half && !p.gone)) for (const [at, what] of [['mid', 'the frame in the middle'], ['best', 'the best frame']]) show(half, `${title}, milliseconds for ${what}`, at);
  if (!process.env.OUT) fs.rmSync(out, { recursive: true, force: true });
})();
