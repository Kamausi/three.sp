# 10,000 boxes that all move in every frame, and are still drawn in one go.
import three

fn start() -> three.World {
  let w = three.world()
  three.background(w, 0x10151f)
  three.fog(w, 0x10151f, 40.0, 95.0)
  three.eye(w, 34.0, 24.0, 34.0)
  three.wide(w, 1.1)
  let h = three.hemisphere(w, 0xbfd4ff, 0x40352a, 1.2)
  let s = three.sun(w, 0xfff0d8, 2.6, 4.0, 7.0, 2.0)
  let bar = three.box(w, 0.8, 3.0, 0.8)
  let p = three.paint(w, 0xffffff)
  three.rough(w, p, 0.5)
  for i in 0..10000 {
    let id = three.mesh(w, bar, p)
    let d = float(i % 100) / 100.0
    three.tint(w, id, (floor(70.0 + 170.0 * d) * 65536) + (floor(110.0 + 60.0 * float(i / 100) / 100.0) * 256) + floor(230.0 - 150.0 * d))
  }
  w
}

fn frame(w: three.World, time: float, dt: float) {
  three.orbit(w)
  for i in 0..10000 {
    let x = float(i % 100) - 49.5
    let z = float(i / 100) - 49.5
    let far = sqrt(max(0.0, x * x + z * z))
    three.place(w, i, x, sin(far * 0.35 - time * 2.0) * 1.6, z)
  }
}
