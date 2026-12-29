# Things in groups: a moon goes round a planet that goes round a sun. Drag to look round.
import three

struct Sky { world: three.World, orbits: [int], planets: [int], speeds: [float] }

fn start() -> Sky {
  let w = three.world()
  three.background(w, 0x060913)
  three.film(w, 1.0)
  three.eye(w, 0.0, 9.0, 17.0)
  three.wide(w, 1.5)
  let ball = three.sphere(w, 1.0, 48, 24)
  let fire = three.unlit(w, 0xffc65c)
  let middle = three.mesh(w, ball, fire)
  three.size(w, middle, 1.7, 1.7, 1.7)
  let a = three.ambient(w, 0x8fa4ff, 0.25)
  let l = three.lamp(w, 0xffe2b0, 260.0, 0.0, 0.0, 0.0, 0.0)

  let orbits: [int] = []
  let planets: [int] = []
  let speeds: [float] = []
  let colors = [0xb5835a, 0x4f86c6, 0xc1440e, 0xd8b26e]
  for i in 0..4 {
    let far = 3.6 + float(i) * 2.1
    let big = [0.4, 0.65, 0.5, 1.0][i] or 0.5
    let line = three.mesh(w, circle(w, far), three.unlit(w, 0x2b3656))
    let orbit = three.group(w)
    let planet = three.group(w)                 # turns by itself; what's in it goes with it
    three.put(w, orbit, planet)
    three.place(w, planet, far, 0.0, 0.0)
    let body = three.mesh(w, ball, three.paint(w, colors[i] or 0))
    three.put(w, planet, body)
    three.size(w, body, big, big, big)
    if i == 1 {
      let moon = three.mesh(w, ball, three.paint(w, 0xbbbbbb))
      three.put(w, planet, moon)
      three.place(w, moon, 1.15, 0.2, 0.0)
      three.size(w, moon, 0.18, 0.18, 0.18)
    }
    if i == 3 {
      let p = three.paint(w, 0xcdb58a)
      three.both_sides(w, p)
      three.solid(w, p, 0.7)
      let rings = three.mesh(w, three.ring(w, 1.35, 2.0, 64, 1), p)
      three.put(w, planet, rings)
      three.turn(w, rings, 1.2, 0.0, 0.0)
    }
    push(orbits, orbit)
    push(planets, planet)
    push(speeds, 1.0 / float(i + 2))
  }
  Sky { world: w, orbits: orbits, planets: planets, speeds: speeds }
}

fn circle(w: three.World, r: float) -> int {
  let ps: [float] = []
  for i in 0..96 { for j in 0..2 { let a = float(i + j) / 96.0 * three.pi() * 2.0; push(ps, r * cos(a)); push(ps, 0.0); push(ps, r * sin(a)) } }
  three.lines(w, ps)
}

fn frame(s: Sky, time: float, dt: float) {
  three.orbit(s.world)
  for i in 0..len(s.orbits) {
    three.turn(s.world, s.orbits[i] or 0, 0.0, time * (s.speeds[i] or 0.0) + float(i) * 2.0, 0.0)
    three.turn(s.world, s.planets[i] or 0, 0.0, time * 1.5, 0.0)
  }
}
