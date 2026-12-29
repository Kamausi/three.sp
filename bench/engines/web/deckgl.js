// deck.gl, which is for data on maps and in space. way 0: functions that say where every thing is, as its handbook does it. way 1: places written into a list by the page
await new Promise((ok) => { const s = document.createElement('script'); s.src = '/deck.gl/dist.min.js'; s.onload = ok; document.head.append(s); });
import { at, spot, eye } from './scenes.js';
const K = window.deck, canvas = document.getElementById('view'), p3 = [0, 0, 0], corner = [], normal = [], uv = [], side = [];
for (let a = 0; a < 3; a++) for (const s of [-1, 1]) { const k = corner.length / 3; for (const [u, v] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) { const x = [0, 0, 0]; x[a] = s / 2; x[(a + 1) % 3] = u * s / 2; x[(a + 2) % 3] = v / 2; corner.push(...x); const n = [0, 0, 0]; n[a] = s; normal.push(...n); uv.push((u + 1) / 2, (v + 1) / 2); } side.push(k, k + 1, k + 2, k, k + 2, k + 3); }
const cube = { attributes: { POSITION: { value: new Float32Array(corner), size: 3 }, NORMAL: { value: new Float32Array(normal), size: 3 }, TEXCOORD_0: { value: new Float32Array(uv), size: 2 } }, indices: { value: new Uint32Array(side), size: 1 }, topology: 'triangle-list' };
export let gl = null; let d = null;
const see = (x, y, z) => { const r = Math.hypot(x, y, z); return { target: [0, 0, 0], zoom: Math.log2(200 / (2 * r * Math.tan(25 * Math.PI / 180))), rotationOrbit: Math.atan2(x, z) * 180 / Math.PI, rotationX: Math.asin(y / r) * 180 / Math.PI }; };
const begin = (v) => new Promise((ok) => { d = new K.Deck({ canvas, width: 300, height: 200, views: new K.OrbitView({ orbitAxis: 'Y', fovy: 50, near: 0.1, far: 1000 }), viewState: v, layers: [], onLoad: () => { gl = canvas.getContext('webgl2'); ok(); } }); });
const layer = (o) => new K.SimpleMeshLayer({ id: 'things', mesh: cube, sizeScale: 1, getColor: [255, 255, 255], ...o }), draw = (props) => { d.setProps(props); d.layerManager.updateLayers(); d.redraw('frame'); };
export const ways = { turn: 1, wave: 2, groups: 0, look: 1, glass: 0, make: 2, shapes: 0, pick: 0 };
export async function start(kind, n, way) {
  await begin(kind === 'wave' ? see(0, 40, 90) : see(0, 0, 120)); const place = Array.from({ length: n }, (_, i) => at(i)), list = Array.from({ length: n }, (_, i) => i);
  if (kind === 'turn') return (t) => draw({ layers: [layer({ data: list, getPosition: (i) => place[i], getOrientation: (i) => [(t + i) * 57.29577951308232, t * 28.64788975654116, 0], updateTriggers: { getOrientation: t } })] });
  if (kind === 'wave') { const a = new Float32Array(3 * n), q = [0, 0, 0]; return way ? (t) => { const a = new Float32Array(3 * n); for (let i = 0; i < n; i++) { spot(i, t, p3); a[3 * i] = p3[0]; a[3 * i + 1] = p3[1]; a[3 * i + 2] = p3[2]; } draw({ layers: [layer({ data: { length: n, attributes: { getPosition: { value: a, size: 3 } } } })] }); }
    : (t) => draw({ layers: [layer({ data: list, getPosition: (i) => spot(i, t, q), updateTriggers: { getPosition: t } })] }); }
  if (kind === 'look') { const l = layer({ data: list, getPosition: (i) => place[i] }); draw({ layers: [l] }); return (t) => draw({ layers: [l], viewState: see(...eye(t)) }); }
  let k = 0; return { frame: () => { if (way) { const a = new Float32Array(3 * n); for (let i = 0; i < n; i++) { const p = at(i); a[3 * i] = p[0]; a[3 * i + 1] = p[1]; a[3 * i + 2] = p[2]; } draw({ layers: [layer({ id: 'new' + k++, data: { length: n, attributes: { getPosition: { value: a, size: 3 } } } })] }); } else draw({ layers: [layer({ id: 'new' + k++, data: list, getPosition: (i) => at(i) })] }); } };
}
