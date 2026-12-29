#!/usr/bin/env node
// Makes one HTML file of a scene:  node build.js scene.spr [page.html]
// The scene has `fn start() -> three.World` (or a struct of your own with a `world: three.World` in it), and, if
// things move, `fn frame(w: three.World, time: float, dt: float)`. If its first line is a comment, that's what the page
// tells people who can't see it. Needs Sprout's compiler: in a folder next to this one, or wherever SPROUT says.
'use strict';
const fs = require('fs'), path = require('path');
function compiler() {
  const tried = [process.env.SPROUT, path.join(__dirname, '..', 'Sprout'), path.join(__dirname, '..', 'sprout'), path.join(__dirname, 'node_modules', 'sprout')].filter(Boolean);
  for (const d of tried) if (fs.existsSync(path.join(d, 'src', 'load.js'))) return require(path.join(path.resolve(d), 'src', 'load.js'));
  throw new Error(`Sprout isn't here. Get it next to this folder:\n  git clone https://github.com/Kamausi/Sprout ${path.join(__dirname, '..', 'Sprout')}\nor say where it is: SPROUT=/some/folder node build.js ...`);
}
const read = (f) => fs.readFileSync(path.join(__dirname, f), 'utf8');

// The scene with the few functions that the page calls written under it, so that line numbers stay right.
function whole(src, name = 'scene.spr') {
  const start = /^fn start\(\)\s*->\s*([\w.]+)/m.exec(src); if (!start) throw new Error(`${name} needs a function \`fn start() -> three.World\` that makes the scene`);
  const type = start[1], own = type !== 'three.World', world = own ? 's.world' : 's', frame = /^fn frame\(([^)]*)\)/m.exec(src);
  if (frame && frame[1].split(',').length !== 3) throw new Error(`${name}: frame takes three things: \`fn frame(${own ? `s: ${type}` : 'w: three.World'}, time: float, dt: float)\``);
  return `${src}
fn three_key_(s: ${type}, k: int, on: int) { let ks = ${world}.keys; try { ks[k] = on } else { } }
fn three_frame_(s: ${type}, time: float, dt: float, mouse: [float]) {
  three.input(${world}, mouse)
  ${frame ? 'frame(s, time, dt)' : `three.orbit(${world})`}
  three.prepare(${world})
}
`;
}
// Plays the first three frames without a page. A mistake that only shows while a scene runs, such as a number that no thing has, is found here, not by whoever opens the page.
// (What it says about three.spr's own functions: which file the line is in, and not what's in the whole world.)
async function rehearse(src, { name = 'scene.spr', S = compiler(), modules = {}, readFile } = {}) {
  const lib = read('three.spr').split('\n'), clear = (m) => m.replace(/ of '(\w+)' \(line (\d+)\)/, (all, fn, n) => (lib.slice(Math.max(0, n - 6), n).some((l) => l.startsWith(`fn ${fn}(`)) ? ` of 'three.${fn}' (line ${n} of three.spr)` : all)).replace(/w = World\{[^}]*\}(?:, )?/, '');
  const { fns } = await S.load(whole(src, name), { wasm: false, modules: { three: read('three.spr'), ...modules }, readFile, out: () => {} });
  try { const s = fns.start(); for (const t of [0, 1 / 60, 2 / 60]) fns.three_frame_(s, t, 1 / 60, [0, 0, 0, 0, 0, 0, 0, 1280, 720]); } catch (e) { throw new Error(`${name}: ${clear(e.message)}`); }
}
// The page's own code without its notes and indentation, and without what this scene doesn't use. In host.js, a line that ends in //@photos is only for pictures from files, one that ends in //@round,
// or lies between `//@round from here` and `//@round to here`, only for a panorama or the studio; and so is, in a shader, one that begins with ROUND. MORE: only for paints with more pictures
// than one. COAT: only for lacquer.
function hostFor(fns) {
  const has = (...names) => !fns || names.some((n) => fns.includes(n) || fns.includes('three.' + n)), round = has('panorama', 'studio');
  const kept = { photos: has('picture_in', 'photo', 'panorama'), round, ROUND: round, MORE: has('map_at'), COAT: has('lacquer') }; let out = false;
  return read('host.js').split('\n').map((l) => l.trim()).filter((l) => {
    const part = /^\/\/@(\w+) (from|to) here$/.exec(l); if (part) { out = part[2] === 'from' && !kept[part[1]]; return false; }
    if (out || !l || (l.startsWith('//') && !l.startsWith('// @license'))) return false; const end = /\/\/@(\w+)$/.exec(l), tags = /^(?:(?:MORE|ROUND|COAT) )+/.exec(l);
    return !(end && !kept[end[1]]) && !(tags && tags[0].trim().split(' ').some((t) => !kept[t]));
  }).map((l) => l.replace(/ {2,}\/\/(?: |@).*$/, '')).join('\n');
}
function build(src, { name = 'scene.spr', title = 'three.spr', S = compiler(), modules = {}, readFile } = {}) {
  const all = { three: read('three.spr'), ...modules }, code = whole(src, name), w = S.webModule(code, { modules: all, name, readFile });
  if (w.errors && w.errors.length) throw new Error(w.errors.map((e) => S.report(code, e, name, all)).join('\n\n'));
  const lost = (w.skipped || []).filter((s) => /^(?:start|frame|three_\w+_)$/.test(s.name));
  if (lost.length) throw new Error(lost.map((s) => `${name}: ${s.name} (line ${s.line}) can't be made into WebAssembly: ${s.reason}`).join('\n'));
  const program = w.text.replace('export default function open(', 'function openScene('), safe = (s) => s.replace(/<\/(script)/gi, '<\\/$1').replace(/<!--/g, '<\\!--');
  const plain = (s) => s.replace(/[&<"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '"': '&quot;' })[c]), about = /^#\s*(\S.*)/.exec(src);
  return read('page.html').replace('/*TITLE*/', () => plain(title)).replace('/*ABOUT*/', () => plain(about ? about[1].trim() : 'A 3D scene')).replace('/*PROGRAM*/', () => safe(program)).replace('/*HOST*/', () => safe(hostFor(w.fns)));
}
module.exports = { build, page: build, rehearse, check: rehearse, whole, compiler };      // (`page` and `check` are what `sprout dev` and `sprout build` ask for: see sprout.json)

if (require.main === module) (async () => {
  const [file, out] = process.argv.slice(2);
  if (!file) { console.error('node build.js scene.spr [page.html]'); process.exit(1); }
  try {
    const dir = path.dirname(path.resolve(file)), base = path.basename(file).replace(/\.spr?$/, ''), modules = {};
    for (const end of ['.sp', '.spr']) for (const f of fs.readdirSync(dir)) if (f.endsWith(end) && f !== path.basename(file) && f !== 'three' + end) modules[f.slice(0, -end.length)] = fs.readFileSync(path.join(dir, f), 'utf8');      // (they ended in .sp once)
    // (files that the scene takes along, as with embed_bytes("car.glb"), are looked for beside it)
    const readFile = (f) => { try { return new Uint8Array(fs.readFileSync(path.resolve(dir, f))); } catch { return null; } };
    const to = out || base + '.html', src = fs.readFileSync(file, 'utf8'), o = { name: path.basename(file), title: base, modules, readFile }, html = build(src, o); await rehearse(src, o);
    fs.writeFileSync(to, html); console.log(`built ${to} (${Math.round(Buffer.byteLength(html) / 1000)} KB)`);
  } catch (e) { console.error(e.message); process.exit(1); }
})();
