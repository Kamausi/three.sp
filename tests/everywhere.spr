# Uses nearly everything, and must print the same natively, as JavaScript and in Node: tests/everywhere.js
import three
let w = three.world()
let p = three.paint(w, 0xff6347)
let q = three.matt(w, 0x336699)
three.solid(w, q, 0.5)
let shapes = [three.box(w, 1.0, 2.0, 3.0), three.sphere(w, 1.0, 12, 8), three.torus_knot(w, 0.7, 0.2, 40, 6, 2, 3), three.icosahedron(w, 1.0, 2), three.capsule(w, 0.4, 1.0, 4, 8), three.lathe(w, [0.0, 0.0, 1.0, 0.5, 0.2, 2.0], 9), three.grid(w, 10.0, 5),
  three.custom(w, [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0], [0, 2, 1, 0, 1, 3, 0, 3, 2, 1, 2, 3])]
for i in 0..60 {
  let id = three.mesh(w, shapes[i % 8] or 0, if i % 5 == 0 { q } else { p })
  three.place(w, id, float(i % 7) - 3.0, float(i % 4) - 2.0, float(i % 5))
  three.turn(w, id, float(i), 0.5, 0.1)
  if i % 6 == 5 { three.put(w, i - 3, id) }
}
three.put(w, 40, 2)
three.shadows(w, three.sun(w, 0xffffff, 2.0, 1.0, 2.0, 3.0), 6.0)
three.eye(w, 6.0, 5.0, 9.0)
# (roots of cubes and angles may differ in their last digit from machine to machine)
fn short(x: float) -> float { if x > 1000000.0 { -1.0 } else { round(x * 1000000.0) / 1000000.0 } }
# all numbers of 32 bits in some bytes, as one
fn sum(b: bytes, many: int) -> float { var t = 0.0; for i in 0..many { t = t * 0.999 + (read_f32(b, 4 * i) or 0.0) }; t }
# how much of `drawn` is in use, in steps of 16 bytes: it has room for more
fn drawn(w: three.World) -> int { var most = 0; for i in 0..len(w.runs) / 8 { most = max(most, (w.runs[8 * i + 4] or 0) + (w.runs[8 * i + 5] or 0) * (w.runs[8 * i + 7] or 0)) }; most }
for k in 0..3 {
  three.spin(w, 40, three.v3(0.0, 1.0, 0.3), 0.4)
  three.prepare(w)
  print(w.runs, w.flags, drawn(w), short(sum(w.drawn[0] or new_bytes(0), 4 * drawn(w))))
  let h = three.pick(w, 0.05 * float(k), 0.0)
  print(h.thing, short(h.far), short(h.place.x), short(h.out.y))
}
var t = 0.0
for b in w.verts { t = t * 0.999 + sum(b, len(b) / 4) }
print(short(t), len(w.verts), w.shapes, len(w.tris))
# what many rays meet: the first 99 after a change ask every thing, those after that the boxes around them
three.both_sides(w, p)
for round in 0..2 {
  var things = 0
  var hits = 0
  var far = 0.0
  for i in 0..150 {
    let h = three.ray(w, three.v3(8.0 * sin(float(i)), 5.0 * cos(1.7 * float(i)), 9.0 * cos(float(i))), three.v3(-sin(float(i) * 1.01), -0.6 * cos(1.7 * float(i)), -cos(float(i) * 1.02)))
    if h.thing >= 0 { hits += 1; things += h.thing; far = far * 0.99 + h.far + h.out.x }
  }
  print(hits, things, short(far))
  for i in 0..20 { three.size(w, 3 * i, 2.0, 1.0, 0.5 + 0.1 * float(i)) }
}
# a model from a file
let mill = three.model(w, embed_bytes("windmill.glb"))
let sails = three.part(w, mill, "sails")
three.turn(w, sails, 0.0, 0.0, 0.5)
three.prepare(w)
let v = three.where(w, sails)
print(mill, sails, short(v.x), short(v.y), short(v.z), len(w.kind), w.names, w.pictures, len(w.scans), len(w.scans[0] or new_bytes(0)))
var u = 0.0
for i in 0..len(w.maps) { u = u * 0.99 + (w.maps[i] or 0.0) }
for b in w.verts { u = u * 0.999 + sum(b, len(b) / 4) }
print(short(u), len(w.maps), w.runs)
