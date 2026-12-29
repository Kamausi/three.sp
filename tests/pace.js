// How many dots a picture gets (`pacer` in host.js), against made-up screens and graphics cards: hours of frames in a second. Needs nothing.
const fs = require('fs'), path = require('path'), text = fs.readFileSync(path.join(__dirname, '../host.js'), 'utf8'), from = text.indexOf('  const pacer = ');
const pacer = new Function(`${text.slice(from, text.indexOf('\n  };', from) + 5)} return pacer;`)();
let failed = 0, passed = 0; const ok = (name, good, what) => { if (good) passed++; else { failed++; console.log('FAIL', name, JSON.stringify(what)); } };
let seed = 7; const random = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; };

// `minutes` of a picture that moves all the time. `card(t)`: how long the graphics card needs for a picture with all of its dots, `mine(t)`: how long the program does, `beat`: the screen's, `even`: the card waits for the screen after every picture (or has the next one begun already), `more(t, n)`: what else happens in between.
const play = ({ minutes = 10, card = () => 5, mine = () => 2, beat = 1000 / 60, even = true, more = () => 0 }) => {
  const p = pacer(), seen = []; let t = 0, late = 0, changes = 0, dots = 1, ends = 0, n = 0;
  while (t < minutes * 60000) {
    const cost = Math.max(1 + (card(t, n) - 1) * p.dots() ** 2 * (0.95 + 0.1 * random()), mine(t)); let next;
    if (even) next = t + Math.max(1, Math.ceil(cost / beat - 0.001)) * beat; else { ends = Math.max(ends, t) + cost; next = Math.max(t + beat, Math.ceil((ends - beat) / beat) * beat); }
    next += more(t, n); const gap = next - t; t = next; n++; if (gap > 22) late++; p.judge(gap, mine(t)); if (p.dots() !== dots) { changes++; dots = p.dots(); } seen.push([t, dots]);
  }
  const share = (f, a = 0, b = t) => { const l = seen.filter(([x]) => x >= a && x <= b); return l.filter(([, d]) => f(d)).length / l.length; };
  return { late: late / n, changes, dots, share, seen };
};
for (const even of [true, false]) {
  const how = even ? 'waiting for the screen' : 'one picture ahead', o = { even };
  for (const c of [3, 10, 15]) { const r = play({ ...o, card: () => c }); ok(`a quick card, ${c} ms, ${how}`, r.changes === 0 && r.late === 0, r); }
  for (const [c, least] of [[20, 0.7], [30, 0.6], [45, 0.5]]) {
    const r = play({ ...o, card: () => c }); ok(`a slow card, ${c} ms, ${how}: smooth`, r.late < 0.06, [r.late, r.changes]); ok(`a slow card, ${c} ms, ${how}: no going back and forth`, r.changes <= 24, r.changes);
    ok(`a slow card, ${c} ms, ${how}: no fewer dots than it takes`, r.share((d) => d >= least) > 0.98, [least, r.share((d) => d >= least)]);
  }
  const far = play({ ...o, card: () => 200 }); ok(`a very slow card, ${how}`, far.share((d) => d === 0.5, 5000) === 1, far.seen.find(([, d]) => d === 0.5));
  const work = play({ ...o, mine: () => 25 }); ok(`the program itself is slow, ${how}`, work.changes === 0, work.changes);
  const gone = play({ ...o, card: (t) => (t < 60000 ? 30 : 5) }); ok(`a hard minute, then an easy one, ${how}`, gone.share((d) => d < 1, 10000, 60000) > 0.9 && gone.share((d) => d === 1, 240000) === 1, [gone.share((d) => d < 1, 10000, 60000), gone.share((d) => d === 1, 240000)]);
  const later = play({ ...o, card: (t) => (t < 300000 ? 5 : 40) }); ok(`hard after five easy minutes, ${how}`, later.share((d) => d < 0.8, 306000, 315000) === 1, later.share((d) => d < 0.8, 306000, 315000));
}
const saving = play({ beat: 1000 / 30 }); ok('a screen that shows only 30 pictures a second', saving.share((d) => d === 1) > 0.97, [saving.share((d) => d === 1), saving.changes]);
const slow50 = play({ beat: 20, card: () => 15 }); ok('a screen that shows 50', slow50.changes === 0, slow50.changes);
const fast = play({ beat: 1000 / 144, card: () => 12 }); ok('a screen that shows 144, and a card that makes 72', fast.changes === 0, fast.changes);
const now = (every, f) => (t, n) => (n % every < 1 ? f : 0), same = (name, o, changes = 0) => { const r = play(o); ok(name, r.changes === changes, r.changes); };
same('a hiccup every five seconds', { more: now(300, 200) });
same('three in a row every five seconds', { more: (t, n) => (n % 300 < 3 ? 50 : 0) });
same('a small one all the time', { more: now(40, 17) });
same('twelve small ones in a row every ten seconds', { more: (t, n) => (n % 600 < 12 ? 17 : 0) });
same('a page in the background', { more: (t) => (t > 60000 && t < 120000 ? 1100 : 0) });
same('every 15th picture takes twice as long', { card: (t, n) => (n % 15 ? 19 : 38) }, 1);
const again = play({ card: (t) => (t < 30000 || t > 90000 ? 200 : 3) }); ok('hopeless, then easy, then hopeless again', again.share((d) => d === 1, 85000, 90000) === 1 && again.share((d) => d === 0.5, 98000) === 1, [again.share((d) => d === 1, 85000, 90000), again.share((d) => d === 0.5, 98000)]);
console.log(`${passed} passed, ${failed} failed`); process.exit(failed ? 1 : 0);
