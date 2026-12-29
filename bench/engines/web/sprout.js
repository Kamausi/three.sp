// three.spr: the page that build.js writes for the scenes of bench/bench.spr (run.js has it made and opens it, so this only starts what's in it)
export const ways = { turn: 1, wave: 1, groups: 1, look: 1, glass: 1, make: 1, shapes: 1, pick: 1 };
export let gl = null;
export async function start(kind) {
  await new Promise((ok) => { const w = () => (window.scene ? ok() : setTimeout(w, 5)); w(); });
  const s = window.scene, f = s.fns; gl = s.gl; let last = 0, old = null;
  if (kind === 'make') {      // (with everything that a page does with a new scene: the frame, and handing it to the graphics card)
    const g = gl.createBuffer();
    return { frame: () => { const w = f.start(); f.three_frame_(w, 0, 0, [0, 0, 0, 0, 0, 0, 0, 300, 200]); gl.bindBuffer(gl.ARRAY_BUFFER, g); gl.bufferData(gl.ARRAY_BUFFER, w.drawn.at(0).view(), gl.DYNAMIC_DRAW); if (old) old.free(); old = w; } };
  }
  if (kind === 'shapes') return () => { if (old) old.free(); old = f.shapes_frame(); };
  if (kind === 'pick') { s.step(0); return () => f.pick_frame(s.world); }
  return (t) => { s.step(t - last); last = t; };
}
