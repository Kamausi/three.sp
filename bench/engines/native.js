// The eight kinds of work of bench/, natively, by the engines that run here without a graphics card: how long an engine and the program on it need for a frame. See README.md for how to
// get and build each; what isn't there is left out.
//   BUILT=folder GODOT=godot PYTHON=python PYTHON_BLENDER=python SPROUT=folder node native.js [things] [frames] [rounds] [kind,kind] [engine,engine]       (alone on the machine; eight minutes)
const fs = require('fs'), os = require('os'), path = require('path'), { spawnSync } = require('child_process'), top = process.env.TOP || path.join(__dirname, '../..'), home = process.env.SPROUT || path.join(top, '../Sprout');
const [, , things = '50000', frames = '200', rounds = '3', kinds = '', only = ''] = process.argv, KINDS = ['turn', 'wave', 'groups', 'look', 'glass', 'make', 'shapes', 'pick'].filter((k) => !kinds || kinds.split(',').includes(k));
const SAYS = { turn: 'every thing turns', wave: 'every thing moves, four shapes', groups: 'groups of 49 turn', look: 'only the camera moves', glass: 'see-through, sorted by depth', make: 'a new scene', shapes: 'a knot and a ball, 80,000 corners', pick: '100 rays, 1,000 knots' };
const built = (f) => (process.env.BUILT && fs.existsSync(path.join(process.env.BUILT, f)) ? path.join(process.env.BUILT, f) : null), here = (f) => path.join(__dirname, f), cores = os.cpus().length;
const ours = fs.mkdtempSync(path.join(os.tmpdir(), 'three-engines-')); process.on('exit', () => fs.rmSync(ours, { recursive: true, force: true }));
// way 0: the engine keeps the things, and knows where they are. way 1: the program works out every matrix itself, and hands all of them over at once
const ALL = [
  { name: 'three.spr', run: (kind, way, n, f) => { fs.writeFileSync(`${ours}/bench.txt`, `${n} ${f} ${kind}\n`); return [`${ours}/bench`, [], { cwd: ours }]; }, kinds: KINDS, start() {
    for (const [f, from] of [['three.spr', top], ['bench.spr', path.join(top, 'bench')]]) fs.copyFileSync(path.join(from, f), `${ours}/${f}`); return spawnSync(process.execPath, [path.join(home, 'bin/sprout'), 'build', 'bench.spr', '-o', 'bench'], { cwd: ours }).status === 0; } },
  { name: 'Bevy', file: built('bevybench'), also: [1, cores], run: (kind, way, n, f, t) => [built('bevybench'), [n, f, kind, t]], kinds: ['turn', 'wave', 'groups', 'look', 'make', 'shapes', 'pick'] },
  { name: 'Godot', file: process.env.GODOT, run: (kind, way, n, f) => [process.env.GODOT, ['--headless', '--fixed-fps', '60', '--path', here('godot'), '--script', 'bench.gd', '--', n, f, kind, way]], kinds: ['turn', 'wave', 'groups', 'make', 'shapes', 'pick'], hand: ['turn'] },
  { name: 'Stride', file: built('stridebench.dll'), also: [1, cores], run: (kind, way, n, f, t) => ['dotnet', [built('stridebench.dll'), n, f, kind], { env: { ...process.env, DOTNET_PROCESSOR_COUNT: `${t}` } }], kinds: ['turn', 'wave', 'groups', 'make'] },
  { name: 'Kiss3d', file: built('kissbench'), most: 10, run: (kind, way, n, f) => [built('kissbench'), [n, f, kind, way]], kinds: ['turn', 'wave', 'groups', 'look', 'make', 'shapes'], hand: ['turn', 'wave', 'groups', 'look', 'make'] },
  ...[['Ursina', 'ursina_.py', 'PYTHON', ['turn', 'wave', 'groups', 'make'], 10], ['Blender', 'blender.py', 'PYTHON_BLENDER', ['turn', 'wave', 'groups', 'make', 'shapes', 'pick'], 10], ['PyVista', 'pyvista_.py', 'PYTHON', ['turn', 'wave', 'make', 'shapes', 'pick'], 20], ['Open3D', 'open3d_.py', 'PYTHON', ['shapes', 'pick'], 1000]]
    .map(([name, f, env, kinds, most]) => ({ name, file: process.env[env], most, run: (kind, way, n, fr) => [process.env[env], [here(`python/${f}`), n, fr, kind]], kinds })),
  { name: 'raylib', file: built('raybench'), hand: ['turn', 'wave', 'groups', 'look', 'make', 'pick'], kinds: [], run: (kind, way, n, f) => [built('raybench'), [n, f, kind]] },
  { name: 'bgfx', file: built('bgfxbench'), hand: ['turn', 'wave', 'groups', 'look', 'glass', 'make'], kinds: [], run: (kind, way, n, f) => [built('bgfxbench'), [n, f, kind, 1]] },
  { name: 'wgpu', file: built('wgpubench'), hand: ['turn', 'wave', 'groups', 'look', 'make', 'shapes'], kinds: [], run: (kind, way, n, f) => [built('wgpubench'), [n, f, kind]] },
].filter((e) => (!only || only.split(',').includes(e.name)) && (e.start ? e.start() || console.error(`${e.name} can't be built here`) : e.file));
const best = {}, mid = {}, said = {};
for (let r = 0; r < +rounds; r++) for (const kind of KINDS) for (const e of ALL) for (const way of [0, 1]) for (const t of e.also || [1]) {
  if (!(way ? e.hand || [] : e.kinds).includes(kind)) continue; const key = `${kind} ${e.name} ${way}`, f = way ? +frames : Math.min(+frames, e.most || 1e9);      // (fewer frames where one takes up to seconds)
  const [cmd, args, o = {}] = e.run(kind, way, things, f, t), p = spawnSync(cmd, args.map(String), { encoding: 'utf8', timeout: 120000, maxBuffer: 1e8, ...o }), m = `${p.stdout}`.match(new RegExp(`^${kind} ([\\d.]+) ([\\d.]+) ?(\\S*)`, 'm'));
  if (!m) { if (!r) console.error(`${key}: ${`${p.stderr || p.stdout || p.error}`.trim().split('\n').pop().slice(0, 200)}`); continue; }
  best[key] = Math.min(best[key] ?? 1e9, +m[1]); mid[key] = Math.min(mid[key] ?? 1e9, +m[2]); said[key] = m[3]; if (process.env.SHOW) console.log(key, e.also ? `${t} threads` : '', m[1], m[2], m[3]);
}
if (process.env.OUT) fs.writeFileSync(process.env.OUT, JSON.stringify({ things: +things, best, mid, said }));
const says = (x) => (x === undefined ? '' : x < 0.1 ? x.toFixed(3) : x < 10 ? x.toFixed(2) : x < 100 ? x.toFixed(1) : x.toFixed(0));
for (const [way, title] of [[0, 'The engine keeps the things'], [1, 'By hand: the program works out every matrix, and hands all of them over at once']]) {
  const l = ALL.filter((e) => e.name === 'three.spr' || KINDS.some((k) => mid[`${k} ${e.name} ${way}`] !== undefined)); if (l.length < 2) continue; const of = (k, e) => mid[`${k} ${e.name} ${e.name === 'three.spr' ? 0 : way}`];
  console.log(`\n${title} (the frame in the middle, ms)\n\n| ${Number(things).toLocaleString('en')} things | ${l.map((e) => e.name).join(' | ')} |\n|---|${l.map(() => '---:|').join('')}`);
  for (const k of KINDS) { const x = l.map((e) => of(k, e)); if (x.slice(1).every((y) => y === undefined)) continue; const least = Math.min(...x.filter((y) => y !== undefined)); console.log(`| ${SAYS[k]} | ${x.map((y) => (y === least ? `**${says(y)}**` : says(y))).join(' | ')} |`); }
}
