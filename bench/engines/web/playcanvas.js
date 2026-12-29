// PlayCanvas. way 0: an entity for every thing. way 1: hardware instancing, whose matrices the page works out itself, as its handbook does it for many things
import * as pc from '/playcanvas/build/playcanvas.min.mjs';
import { at, inGroup, spot, eye, knot } from './scenes.js';
const canvas = document.getElementById('view'), app = new pc.Application(canvas, { graphicsDeviceOptions: { antialias: false } }), D = app.graphicsDevice; app.autoRender = false; app.setCanvasFillMode(pc.FILLMODE_NONE, 300, 200); app.setCanvasResolution(pc.RESOLUTION_FIXED, 300, 200); app.start(); export const gl = D.gl; const p3 = [0, 0, 0];
const mesh = (g) => pc.Mesh.fromGeometry(D, g), box = (x, y, z) => mesh(new pc.BoxGeometry({ halfExtents: new pc.Vec3(x / 2, y / 2, z / 2) })), ball = (r, a, b) => mesh(new pc.SphereGeometry({ radius: r, longitudeBands: a, latitudeBands: b }));
const paint = (a = 1) => { const m = new pc.StandardMaterial(); if (a < 1) { m.opacity = a; m.blendType = pc.BLEND_NORMAL; } m.update(); return m; };
function stage(x, y, z) { const c = new pc.Entity('c'); c.addComponent('camera', { fov: 50, nearClip: 0.1, farClip: 1000 }); c.setPosition(x, y, z); c.lookAt(0, 0, 0); const l = new pc.Entity('l'); l.addComponent('light', { type: 'directional' }); l.setEulerAngles(45, 30, 0); app.root.addChild(c); app.root.addChild(l); return c; }
const thing = (m, paint) => { const e = new pc.Entity(); e.addComponent('render', { meshInstances: [new pc.MeshInstance(m, paint)], castShadows: false, receiveShadows: false }); return e; };
const many = (m, paint, n) => { const e = thing(m, paint), data = new Float32Array(16 * n), vb = new pc.VertexBuffer(D, pc.VertexFormat.getDefaultInstancingFormat(D), n, { usage: pc.BUFFER_DYNAMIC, data: data }); e.render.meshInstances[0].setInstancing(vb); app.root.addChild(e); return [data, vb]; };
export const ways = { turn: 2, wave: 2, groups: 2, look: 2, glass: 1, make: 2, shapes: 1, pick: 0 };
export function start(kind, n, way) {
  if (kind === 'turn' || kind === 'look' || kind === 'glass' || kind === 'make') {
    const c = stage(0, 0, 120), b = box(1, 1, 1), m = paint(kind === 'glass' ? 0.5 : 1), x = new pc.Mat4(), q = new pc.Quat(), v = new pc.Vec3();
    const build = () => { const l = []; if (way) { const [data, vb] = many(b, m, n); for (let i = 0; i < n; i++) { v.set(...at(i)); x.setTRS(v, pc.Quat.IDENTITY, pc.Vec3.ONE); data.set(x.data, 16 * i); } vb.setData(data.buffer); return [l, data, vb]; } const top = new pc.Entity(); for (let i = 0; i < n; i++) { const e = thing(b, m); e.setLocalPosition(...at(i)); top.addChild(e); l.push(e); } app.root.addChild(top); return [l]; };
    if (kind === 'make') b.incRefCount();      // (or the cube would go with the first scene)
    if (kind === 'make') return { frame: () => { build(); app.render(); }, after: () => { const l = app.root.children; l[l.length - 1].destroy(); } };
    const [l, data, vb] = build(), place = Array.from({ length: n }, (_, i) => at(i)), D2 = 180 / Math.PI;
    if (kind === 'turn') return way ? (t) => { for (let i = 0; i < n; i++) { const p = place[i]; v.set(p[0], p[1], p[2]); q.setFromEulerAngles((t + i) * D2, t * 0.5 * D2, 0); x.setTRS(v, q, pc.Vec3.ONE); data.set(x.data, 16 * i); } vb.setData(data.buffer); app.render(); }
      : (t) => { for (let i = 0; i < n; i++) l[i].setLocalEulerAngles((t + i) * D2, t * 0.5 * D2, 0); app.render(); };
    return (t) => { c.setPosition(...eye(t)); c.lookAt(0, 0, 0); app.render(); };
  }
  if (kind === 'wave') {
    stage(0, 40, 90); const s = [box(1, 1, 1), ball(0.5, 16, 8), box(0.5, 2, 0.5), ball(0.7, 8, 6)], m = paint(), l = [], x = new pc.Mat4(), v = new pc.Vec3();
    if (way) { const b = s.map((g) => many(g, m, Math.ceil(n / 4))); return (t) => { for (let i = 0; i < n; i++) { spot(i, t, p3); v.set(p3[0], p3[1], p3[2]); x.setTranslate(p3[0], p3[1], p3[2]); b[i & 3][0].set(x.data, 16 * (i >> 2)); } for (const [d, vb] of b) vb.setData(d.buffer); app.render(); }; }
    for (let i = 0; i < n; i++) { const e = thing(s[i & 3], m); app.root.addChild(e); l.push(e); } return (t) => { for (let i = 0; i < n; i++) { spot(i, t, p3); l[i].setLocalPosition(p3[0], p3[1], p3[2]); } app.render(); };
  }
  if (kind === 'groups') {
    stage(0, 0, 120); const b = box(1, 1, 1), m = paint(), g = [], count = Math.floor(n / 50), D2 = 180 / Math.PI;
    if (way) { const [data, vb] = many(b, m, n - count), inside = [], x = new pc.Mat4(), y = new pc.Mat4(), q = new pc.Quat(), v = new pc.Vec3(), place = Array.from({ length: count }, (_, i) => at(50 * i)); for (let i = 0; i < n; i++) if (i % 50) inside.push(new pc.Mat4().setTranslate(...inGroup(i)));
      return (t) => { let k = 0; for (let i = 0; i < count; i++) { const p = place[i]; v.set(p[0], p[1], p[2]); q.setFromEulerAngles((t + 50 * i) * D2, t * 0.5 * D2, 0); x.setTRS(v, q, pc.Vec3.ONE); for (let j = 0; j < 49; j++, k++) { y.mulAffine2(x, inside[k]); data.set(y.data, 16 * k); } } vb.setData(data.buffer); app.render(); }; }
    for (let i = 0; i < n; i++) if (i % 50 === 0) { const e = new pc.Entity(); e.setLocalPosition(...at(i)); app.root.addChild(e); g.push(e); } else { const e = thing(b, m); e.setLocalPosition(...inGroup(i)); g[g.length - 1].addChild(e); }
    return (t) => { for (let i = 0; i < g.length; i++) g[i].setLocalEulerAngles((t + 50 * i) * D2, t * 0.5 * D2, 0); app.render(); };
  }
  if (kind === 'shapes') { let a, b; return { frame: () => { const k = knot(1, 0.3, 1024, 64, 2, 3), g = new pc.Geometry(); g.positions = k.pos; g.normals = k.nor; g.uvs = k.uv; g.indices = k.ind; a = mesh(g); b = ball(1, 256, 128); return a.vertexBuffer.numVertices + b.vertexBuffer.numVertices; }, after: () => { a.destroy(); b.destroy(); } }; }
}
