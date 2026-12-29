// The library without a page: run by Sprout, as a native program (needs clang) and as one JavaScript file must all print the same.
const fs = require('fs'), os = require('os'), path = require('path'), { execFileSync } = require('child_process'), root = path.join(__dirname, '..');
const sprout = path.join([process.env.SPROUT, path.join(root, '..', 'Sprout'), path.join(root, '..', 'sprout')].find((d) => d && fs.existsSync(path.join(d, 'bin', 'sprout'))), 'bin', 'sprout');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'three-')), at = (f) => path.join(dir, f), run = (c, ...a) => execFileSync(c, a, { cwd: dir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
for (const f of ['three.spr', 'tests/everywhere.spr', 'examples/windmill.glb']) fs.copyFileSync(path.join(root, f), at(path.basename(f)));
const want = run(process.execPath, sprout, 'run', 'everywhere.spr'); let bad = want.split('\n').length < 8;
run(process.execPath, sprout, 'build', '--js', 'everywhere.spr', '-o', 'e.js'); if (run(process.execPath, at('e.js')) !== want) { bad = true; console.log('FAIL as JavaScript'); }
run(process.execPath, sprout, 'build', 'everywhere.spr', '-o', 'e'); const got = run(at('e')); if (got !== want) { bad = true; console.log(`FAIL natively\n${want}\n${got}`); }
fs.rmSync(dir, { recursive: true }); console.log(bad ? 'failed' : 'the same everywhere'); process.exit(bad ? 1 : 0);
