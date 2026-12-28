// The README and docs/from-three.md must be true: their scenes run, every line on the right of the table compiles, every function that's named is there, and
// every function that a scene would use is named.
const fs = require('fs'), path = require('path'), { rehearse, build, compiler } = require('../build.js'), S = compiler(), read = (f) => fs.readFileSync(path.join(__dirname, '..', f), 'utf8');
let passed = 0, failed = 0; const ok = (name, good, what = '') => { if (good) passed++; else { failed++; console.log('FAIL', name, what); } };
const readme = read('README.md'), table = read('docs/from-three.md'), lib = read('three.sp');
const there = new Set([...lib.matchAll(/^fn (\w+)\(/gm)].map((m) => m[1]));
(async () => {
  for (const [, scene] of readme.matchAll(/```nim\n(import three\n[^]*?)```/g)) { let said = ''; try { build(scene); await rehearse(scene); } catch (e) { said = e.message; } ok('a scene in the README', !said, said); }
  const known = `w: three.World, m: int, g: int, paint: int, shape: int, color: int, above: int, below: int, x: float, y: float, z: float, high: float, points: [float], sides: [int], sun: int, reach: float, from: three.V3, to: three.V3, angle: float, soft: float, q: three.Turn, r: three.Turn, t: float`;
  const lines = table.split('\n').filter((l) => l.startsWith('| `')).flatMap((l) => [...l.split(' | ').pop().matchAll(/`([^`]*)`/g)].map((m) => m[1])).filter((c) => /^(let \w+ = )?three\.\w+\(/.test(c)); ok('the table', lines.length > 25, lines.length);
  for (const c of lines) { const e = S.compile(`import three\nfn f(${known}) { ${c.startsWith('let') ? c : `let it = ${c}`} }`.replace(/let it = (three\.(?:lens|flat_lens|eye|look_at|orbit|both_sides|solid|tint|put|place|turn|spin|size|show|face|shadows|film|matt)\()/, (all, call) => (call.includes('matt') ? all : call)), { modules: { three: lib }, wasm: false }).errors[0]; ok(`from-three.md: ${c}`, !e, e && e.message); }
  for (const [, n] of table.matchAll(/`three\.(\w+)/g)) ok(`from-three.md names ${n}`, there.has(n));
  const what = readme.slice(readme.indexOf('## What there is'), readme.indexOf('**More than a scene.**')), named = new Set([...what.matchAll(/`(\w+)`/g)].map((m) => m[1])); for (const n of named) ok(`the README names ${n}`, there.has(n) || n === '0xRRGGBB');
  // what the library uses inside itself, or only the page and build.js need
  const inside = new Set('root over at put_at at_least no_turn world is_thing thing nothing fill fill_ints more room_for_turns room_for_sizes room_for_groups kind_of ball_at become reach_of largest size_of turning turn_to four_numbers turn_from color_of light_of new_paint is_paint corner tri square corners shape is_shape ball sheet all_round sign side lid knot body point part round_y flat_side across upward in_range light is_light set3 input own_frame point_of along inside frame_of settle arrange holder empty frames stretch todo free_rows row_places row_sizes row_angles row_numbers held_rows as_the_group row_part row_held view_to right_of times aim point_at shine prepare choose room gather see sun_walls run glassy see_glass count_keys move_keys near_ray meets sides_of place_in lowest highest set_out close_ones first_side'.split(' '));
  for (const n of there) if (!named.has(n)) ok(`nothing in the README about ${n}`, inside.has(n));
  console.log(`${passed} passed, ${failed} failed`); process.exit(failed ? 1 : 0);
})();
