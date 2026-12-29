# Eight kinds of work for a 3D library, with three.sp as a native program. Every program here does the same, and prints for each kind:
# its name, milliseconds (the best frame, and the one in the middle), and what came out. bench.txt says how many things, how many frames, and which kind.
import three

fn camera(w: three.World, x: float, y: float, z: float) { three.eye(w, x, y, z); try { w.camera[13] = 1.5 } else { } }

# boxes in rows, seen from the front
fn rows(n: int, solid: float) -> three.World {
  let w = three.world()
  let b = three.box(w, 1.0, 1.0, 1.0)
  let p = three.paint(w, 0xffffff)
  three.solid(w, p, solid)
  for i in 0..n { three.place(w, three.mesh(w, b, p), float(i % 100) * 2.0 - 100.0, float(i / 100 % 50) * 2.0 - 50.0, -float(i / 5000) * 2.0) }
  camera(w, 0.0, 0.0, 120.0)
  w
}
fn settled(w: three.World) { three.prepare(w) }
fn turn_frame(w: three.World, n: int, time: float) {
  for i in 0..n { three.turn(w, i, time + float(i), time * 0.5, 0.0) }
  three.prepare(w)
}

fn wave_start(n: int) -> three.World {
  let w = three.world()
  let shapes = [three.box(w, 1.0, 1.0, 1.0), three.sphere(w, 0.5, 16, 8), three.box(w, 0.5, 2.0, 0.5), three.sphere(w, 0.7, 8, 6)]
  let p = three.paint(w, 0xffffff)
  for i in 0..n { let id = three.mesh(w, shapes[i % 4] or 0, p) }
  camera(w, 0.0, 40.0, 90.0)
  w
}
fn wave_frame(w: three.World, n: int, time: float) {
  for i in 0..n {
    let x = float(i % 250) - 124.5
    let z = float(i / 250) - 99.5
    let far = sqrt(max(0.0, x * x + z * z))
    three.place(w, i, x, sin(far * 0.35 - time * 2.0) * 1.6, z)
  }
  three.prepare(w)
}

fn groups_start(n: int) -> three.World {
  let w = three.world()
  let b = three.box(w, 1.0, 1.0, 1.0)
  let p = three.paint(w, 0xffffff)
  var g = 0
  for i in 0..n {
    if i % 50 == 0 {
      g = three.group(w)
      three.place(w, g, float(i % 100) * 2.0 - 100.0, float(i / 100 % 50) * 2.0 - 50.0, -float(i / 5000) * 2.0)
    } else {
      let id = three.mesh(w, b, p)
      three.place(w, id, float(i % 7 - 3), float(i % 5 - 2), float(i % 3 - 1))
      three.put(w, g, id)
    }
  }
  camera(w, 0.0, 0.0, 120.0)
  w
}
fn groups_frame(w: three.World, n: int, time: float) {
  for g in 0..n / 50 { three.turn(w, 50 * g, time + float(50 * g), time * 0.5, 0.0) }
  three.prepare(w)
}

fn look_frame(w: three.World, time: float) {
  camera(w, sin(time) * 120.0, 20.0, cos(time) * 120.0)
  three.prepare(w)
}

fn shapes_frame() -> three.World {
  let w = three.world()
  let a = three.torus_knot(w, 1.0, 0.3, 1024, 64, 2, 3)
  let b = three.sphere(w, 1.0, 256, 128)
  w
}

fn pick_start() -> three.World {
  let w = three.world()
  let k = three.torus_knot(w, 0.6, 0.2, 64, 8, 2, 3)
  let p = three.paint(w, 0xffffff)
  for i in 0..1000 {
    let id = three.mesh(w, k, p)
    three.place(w, id, float(i % 10 * 2 - 9), float(i / 10 % 10 * 2 - 9), -float(i / 100 * 2))
    three.turn(w, id, float(i), float(i) * 0.5, 0.0)
  }
  camera(w, 0.0, 0.0, 25.0)
  three.prepare(w)
  w
}
fn pick_frame(w: three.World) -> float {
  var found = 0.0
  for i in 0..100 {
    let h = three.pick(w, (float(i % 10) - 4.5) * 0.12, (float(i / 10) - 4.5) * 0.15)
    if h.thing >= 0 { found += float(h.thing) + h.far }
  }
  found
}

# everything the graphics card would get, in the order it would get it: written anew, because rows of what's just gone out of view may still be there otherwise. (A thing
# that isn't turned has only its place there, the last three of four numbers; the rest of its row is the same for all of those)
fn drawn(w: three.World) -> float {
  try { w.flags[3] = 1 } else { }
  three.prepare(w)
  var s = 0.0
  for r in 0..len(w.runs) / 8 {
    let from = w.runs[8 * r + 4] or 0
    let many = w.runs[8 * r + 5] or 0
    let steps = w.runs[8 * r + 7] or 0
    for j in 0..many {
      var t = 0.0
      for k in 0..16 {
        let x = if steps == 4 { read_f32(w.drawn[0], 16 * from + 64 * j + 4 * k) or 0.0 }
          else if k >= 8 && k < 12 { read_f32(w.drawn[0], 16 * (from + j) + 4 * (k - 8)) or 0.0 }
          else { read_f32(w.bare, 4 * k) or 0.0 }
        t += x * float(k + 1)
      }
      s += t * float(1 + j % 7)
    }
  }
  s
}
fn corners(w: three.World) -> float {
  var s = 0.0
  for v in w.verts { for i in 0..len(v) / 4 { s += (read_f32(v, 4 * i) or 0.0) * float(i % 8 + 1) } }
  for t in w.tris { for i in 0..len(t) / 4 { s += float((read_i32(t, 4 * i) or 0) % 1000) } }
  s + (w.balls[3] or 0.0)
}

let asked = split(trim(text(read_file("bench.txt") or bytes_of("50000 200"))), " ")
let n = to_int(asked[0] or "") or 50000
let frames = to_int(asked[1] or "") or 200
let only = asked[2] or ""
for name in ["turn", "wave", "groups", "look", "glass", "make", "shapes", "pick"] {
  if only != "" && only != name { continue }
  var w = if name == "wave" { wave_start(n) } else if name == "groups" { groups_start(n) } else if name == "glass" { rows(n, 0.5) } else if name == "pick" { pick_start() } else { rows(n, 1.0) }
  let many = if name == "make" || name == "shapes" || name == "pick" { min(frames, frames / 5 + 1) } else { frames }
  let ms: [float] = []
  var time = 0.0
  var answer = 0.0
  for f in 0..many {
    time += 0.016
    let t = now()
    if name == "turn" { turn_frame(w, n, time) } else if name == "wave" { wave_frame(w, n, time) } else if name == "groups" { groups_frame(w, n, time) }
    else if name == "look" || name == "glass" { look_frame(w, time) }
    else if name == "make" { w = rows(n, 1.0); three.prepare(w) }
    else if name == "shapes" { w = shapes_frame() }
    else { answer = pick_frame(w) }
    push(ms, (now() - t) * 1000.0)
  }
  sort(ms)
  if name == "shapes" { answer = corners(w) } else if name != "pick" { answer = drawn(w) }
  print(name, ms[0] or 0.0, ms[many / 2] or 0.0, answer)
}
