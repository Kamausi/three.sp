# Every shape there is, turning. Drag to look round, tap one to colour it.
import three

fn start() -> three.World {
  let w = three.world()
  three.sky(w, 0x4a7fc1, 0xdfe9f2, 0x8a8478)
  three.film(w, 0.8)
  three.eye(w, 0.0, 5.0, 11.0)
  three.look_at(w, 0.0, 0.6, 0.0)
  three.wide(w, 1.05)
  let sun = three.sun(w, 0xfff1dd, 3.0, 5.0, 8.0, 4.0)
  three.shadows(w, sun, 9.0)

  # the 12 shapes come first, so their numbers are 0 to 11
  let vase = [0.0, -0.8, 0.5, -0.8, 0.7, -0.3, 0.3, 0.3, 0.35, 0.7, 0.5, 0.9]
  let shapes = [three.box(w, 1.2, 1.2, 1.2), three.sphere(w, 0.8, 32, 16), three.cylinder(w, 0.6, 0.6, 1.4, 32, 1), three.cone(w, 0.8, 1.5, 32),
    three.torus(w, 0.6, 0.25, 16, 48), three.torus_knot(w, 0.55, 0.18, 96, 12, 2, 3), three.capsule(w, 0.5, 0.8, 8, 24), three.lathe(w, vase, 32),
    three.tetrahedron(w, 0.95, 0), three.octahedron(w, 0.9, 0), three.dodecahedron(w, 0.85, 0), three.icosahedron(w, 0.85, 0)]
  let colors = [0xe4572e, 0xf3a712, 0x669bbc, 0x2e933c]
  for i in 0..len(shapes) {
    let p = three.paint(w, colors[i % 4] or 0xffffff)
    three.rough(w, p, 0.35)
    if i % 3 == 1 { three.metal(w, p, 1.0); three.rough(w, p, 0.2) }
    three.both_sides(w, p)
    let id = three.mesh(w, shapes[i] or 0, p)
    three.place(w, id, float(i % 4) * 2.2 - 3.3, 1.2, float(i / 4) * 2.4 - 2.4)
  }
  let floor = three.paint(w, 0xffffff)
  three.wrap(w, floor, three.checks(w, 0xcfc8bc, 0xb9b1a3), 12.0, 12.0)
  let f = three.mesh(w, three.circle(w, 9.0, 64), floor)
  three.turn(w, f, -three.pi() / 2.0, 0.0, 0.0)
  w
}

fn frame(w: three.World, time: float, dt: float) {
  three.orbit(w)
  for i in 0..12 { three.turn(w, i, time * 0.5, time * 0.7 + float(i), 0.0) }
  if three.tapped(w) {
    let hit = three.pick(w, three.mouse_x(w), three.mouse_y(w))
    if hit.thing >= 0 && hit.thing < 12 { three.tint(w, hit.thing, floor(random() * 16777216.0)) }
  }
}
