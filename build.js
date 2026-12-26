#!/usr/bin/env node
// Makes one HTML file of a scene:  node build.js scene.sp [page.html]
// The scene has `fn start() -> three.World` (or a struct of your own with a `world: three.World` in it), and, if
// things move, `fn frame(w: three.World, time: float, dt: float)`. Needs Sprout's compiler: in a folder next to this
// one, or wherever SPROUT says.
'use strict';
const fs = require('fs'), path = require('path');
function compiler() {
  const tried = [process.env.SPROUT, path.join(__dirname, '..', 'Sprout'), path.join(__dirname, '..', 'sprout'), path.join(__dirname, 'node_modules', 'sprout')].filter(Boolean);
  for (const d of tried) if (fs.existsSync(path.join(d, 'src', 'load.js'))) return require(path.join(path.resolve(d), 'src', 'load.js'));
  throw new Error(`Sprout isn't here. Get it next to this folder:\n  git clone https://github.com/Kamausi/Sprout ${path.join(__dirname, '..', 'Sprout')}\nor say where it is: SPROUT=/some/folder node build.js ...`);
}
const read = (f) => fs.readFileSync(path.join(__dirname, f), 'utf8');

// The scene with the few functions that the page calls written under it, so that line numbers stay right.
function whole(src, name = 'scene.sp') {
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
function build(src, { name = 'scene.sp', title = 'three.sp', S = compiler(), modules = {} } = {}) {
  const all = { three: read('three.sp'), ...modules }, code = whole(src, name), w = S.webModule(code, { modules: all, name });
  if (w.errors && w.errors.length) throw new Error(w.errors.map((e) => S.report(code, e, name, all)).join('\n\n'));
  const lost = (w.skipped || []).filter((s) => /^(?:start|frame|three_\w+_)$/.test(s.name));
  if (lost.length) throw new Error(lost.map((s) => `${name}: ${s.name} (line ${s.line}) can't be made into WebAssembly: ${s.reason}`).join('\n'));
  const program = w.text.replace('export default function open(', 'function openScene('), safe = (s) => s.replace(/<\/(script)/gi, '<\\/$1').replace(/<!--/g, '<\\!--');
  return read('page.html').replace('/*TITLE*/', () => title.replace(/[&<]/g, (c) => ({ '&': '&amp;', '<': '&lt;' })[c])).replace('/*PROGRAM*/', () => safe(program)).replace('/*HOST*/', () => safe(read('host.js')));
}
module.exports = { build, whole, compiler };

if (require.main === module) {
  const [file, out] = process.argv.slice(2);
  if (!file) { console.error('node build.js scene.sp [page.html]'); process.exit(1); }
  try {
    const dir = path.dirname(path.resolve(file)), base = path.basename(file, '.sp'), modules = {};
    for (const f of fs.readdirSync(dir)) if (f.endsWith('.sp') && f !== path.basename(file) && f !== 'three.sp') modules[f.slice(0, -3)] = fs.readFileSync(path.join(dir, f), 'utf8');
    const to = out || base + '.html', html = build(fs.readFileSync(file, 'utf8'), { name: path.basename(file), title: base, modules });
    fs.writeFileSync(to, html); console.log(`built ${to} (${Math.round(html.length / 1024)} KB)`);
  } catch (e) { console.error(e.message); process.exit(1); }
}
