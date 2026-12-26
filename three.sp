# three.sp: 3D scenes in Sprout, after the example of three.js.
# Copyright 2026 Kamausi; the shapes and the light follow three.js, copyright 2010-2026 three.js authors. SPDX-License-Identifier: MIT
#
#   import three
#
#   fn start() -> three.World {
#     let w = three.world()
#     three.eye(w, 0.0, 2.0, 6.0)
#     three.sun(w, 0xffffff, 3.0, 5.0, 10.0, 7.0)
#     three.mesh(w, three.sphere(w, 1.0, 32, 16), three.paint(w, 0xff6347))
#     w
#   }
#   fn frame(w: three.World, time: float, dt: float) { three.turn(w, 0, 0.0, time, 0.0) }
#
# `node build.js scene.sp` makes one HTML file of it. Things in a scene are known by their number: what
# mesh, group, sphere, paint and sun give back. Everything lies in long lists that go to the graphics
# card as they are, and things of the same shape and paint are drawn in one go.
# Colours are 0xRRGGBB, angles are in radians, y points up, and the camera looks along -z at first.

# ---- three numbers ----

struct V3 { x: float, y: float, z: float }
fn v3(x: float, y: float, z: float) -> V3 { V3 { x: x, y: y, z: z } }
fn add(a: V3, b: V3) -> V3 { v3(a.x + b.x, a.y + b.y, a.z + b.z) }
fn sub(a: V3, b: V3) -> V3 { v3(a.x - b.x, a.y - b.y, a.z - b.z) }
fn scale(a: V3, k: float) -> V3 { v3(a.x * k, a.y * k, a.z * k) }
fn dot(a: V3, b: V3) -> float { a.x * b.x + a.y * b.y + a.z * b.z }
fn cross(a: V3, b: V3) -> V3 { v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
fn length(a: V3) -> float { root(dot(a, a)) }
# The same direction, one long. Nothing stays nothing.
fn unit(a: V3) -> V3 { let d = length(a); if d == 0.0 { a } else { v3(a.x / d, a.y / d, a.z / d) } }
fn mix(a: V3, b: V3, t: float) -> V3 { v3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t) }

fn root(x: float) -> float { if x > 0.0 { sqrt(x) } else { 0.0 } }
fn over(a: float, b: float) -> float { if b == 0.0 { 0.0 } else { a / b } }
fn at(xs: [float], i: int) -> float { xs[i] or 0.0 }
fn put_at(xs: [float], i: int, x: float) { try { xs[i] = x } else { } }
fn at_least(n: int, low: int) -> int { if n < low { low } else { n } }
fn pi() -> float { 3.141592653589793 }

# A turn, as four numbers (a quaternion).
struct Turn { x: float, y: float, z: float, w: float }
fn no_turn() -> Turn { Turn { x: 0.0, y: 0.0, z: 0.0, w: 1.0 } }

# First round z, then y, then x: three.js's order "XYZ".
fn turn_of(x: float, y: float, z: float) -> Turn {
  let c1 = cos(x / 2.0)
  let c2 = cos(y / 2.0)
  let c3 = cos(z / 2.0)
  let s1 = sin(x / 2.0)
  let s2 = sin(y / 2.0)
  let s3 = sin(z / 2.0)
  Turn { x: s1 * c2 * c3 + c1 * s2 * s3, y: c1 * s2 * c3 - s1 * c2 * s3, z: c1 * c2 * s3 + s1 * s2 * c3, w: c1 * c2 * c3 - s1 * s2 * s3 }
}
fn turn_round(axis: V3, angle: float) -> Turn {
  let a = unit(axis)
  let s = sin(angle / 2.0)
  Turn { x: a.x * s, y: a.y * s, z: a.z * s, w: cos(angle / 2.0) }
}
# First b, then a.
fn both_turns(a: Turn, b: Turn) -> Turn {
  Turn {
    x: a.x * b.w + a.w * b.x + a.y * b.z - a.z * b.y, y: a.y * b.w + a.w * b.y + a.z * b.x - a.x * b.z,
    z: a.z * b.w + a.w * b.z + a.x * b.y - a.y * b.x, w: a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z }
}
fn turned(q: Turn, v: V3) -> V3 {
  let t = scale(cross(v3(q.x, q.y, q.z), v), 2.0)
  add(add(v, scale(t, q.w)), cross(v3(q.x, q.y, q.z), t))
}
# From turn a (t = 0) to turn b (t = 1), the short way round and at an even speed.
fn between(a: Turn, b: Turn, t: float) -> Turn {
  let d = a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w
  let c = if d < 0.0 { -d } else { d }
  var ka = 1.0 - t
  var kb = t
  if c < 0.9995 {
    let angle = atan2(root(1.0 - c * c), c)
    ka = sin((1.0 - t) * angle) / sin(angle)
    kb = sin(t * angle) / sin(angle)
  }
  if d < 0.0 { kb = -kb }
  let q = Turn { x: a.x * ka + b.x * kb, y: a.y * ka + b.y * kb, z: a.z * ka + b.z * kb, w: a.w * ka + b.w * kb }
  let n = root(q.x * q.x + q.y * q.y + q.z * q.z + q.w * q.w)
  if n == 0.0 { no_turn() } else { Turn { x: q.x / n, y: q.y / n, z: q.z / n, w: q.w / n } }
}

# ---- a scene ----

# Only lists, so that everything a function changes is changed for everybody who has the scene.
struct World {
  # things (meshes and groups), one after the other
  parent: [int], pos: [float], spin: [float], size: [float], tint: [float], kind: [int], shown: [int], stale: [int],
  matrix: [float],                       # 12 numbers each: three columns, then the place (all in the world, not in the group)
  order: [int], seen: [int],             # groups before what's in them; is it shown, with all the groups it's in
  # shapes: where its corners are in `tris`, how many, 0 triangles or 1 lines; and a ball round it
  verts: [float], tris: [int], shapes: [int], balls: [float],
  paints: [float], pictures: [int], pixels: [int],
  kinds: [int],                          # which shape and paint each kind of thing has
  first: [int], next: [int],             # the last kind made with each paint, and for each kind the one made before it with the same paint (or -1)
  lights: [float],
  camera: [float], view: [float], proj: [float], shade: [float], planes: [float],
  look: [float], flags: [int],
  mouse: [float], keys: [int],
  # what there is to draw this frame
  drawn: [float], runs: [int], counts: [int], starts: [int], clear: [int]
}

fn world() -> World {
  World {
    parent: [], pos: [], spin: [], size: [], tint: [], kind: [], shown: [], stale: [], matrix: [], order: [], seen: [],
    verts: [], tris: [], shapes: [], balls: [], paints: [], pictures: [], pixels: [], kinds: [], first: [], next: [], lights: [],
    # eye, what it looks at, which way is up, angle of view, near, far, height of a flat view (0: a view with depth), width / height, how much that has to be at least
    camera: [0.0, 0.0, 5.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 50.0, 0.1, 1000.0, 0.0, 1.0, 0.0],
    view: array(16, 0.0), proj: array(16, 0.0), shade: array(16, 0.0), planes: array(24, 0.0),
    # background, fog's colour, fog from, fog to, brightness, film look; sky above, at the horizon, ground; is there a sky; shadows reach
    look: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    flags: [0, 0],                         # does the order need working out; how many meshes were outside the view
    mouse: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0], keys: array(256, 0),
    drawn: [], runs: [], counts: [], starts: [], clear: []
  }
}

fn is_thing(w: World, id: int) -> bool <pure> { id >= 0 && id < len(w.parent) }

fn thing(w: World, kind: int) -> int {
  let id = len(w.parent)
  push(w.parent, -1)
  for i in 0..3 { push(w.pos, 0.0); push(w.size, 1.0); push(w.tint, 1.0); push(w.spin, 0.0) }
  push(w.spin, 1.0)
  for i in 0..12 { push(w.matrix, 0.0) }
  push(w.kind, kind); push(w.shown, 1); push(w.stale, 1); push(w.order, id); push(w.seen, 1)
  id
}

# Nothing to see by itself: what's put in it moves, turns and grows with it.
fn group(w: World) -> int { thing(w, -1) }

# A thing with a shape and a paint. Many things may share both, and should: they're drawn in one go.
fn mesh(w: World, shape: int, paint: int) -> int
  requires shape >= 0 && shape < len(w.shapes) / 3
  requires paint >= 0 && paint < len(w.paints) / 16
{ thing(w, kind_of(w, shape, paint)) }

fn kind_of(w: World, shape: int, paint: int) -> int {
  let last = w.first[paint] or -1
  var k = last
  while k >= 0 { if (w.kinds[2 * k] or 0) == shape { return k }; k = w.next[k] or -1 }
  let n = len(w.kinds) / 2
  push(w.kinds, shape); push(w.kinds, paint); push(w.next, last)
  try { w.first[paint] = n } else { }
  n
}

# Another shape or paint for a mesh.
fn reshape(w: World, id: int, shape: int) requires is_thing(w, id) && shape >= 0 && shape < len(w.shapes) / 3 {
  let k = w.kind[id] or 0
  if k >= 0 { let n = kind_of(w, shape, w.kinds[2 * k + 1] or 0); try { w.kind[id] = n } else { } }
}
fn repaint(w: World, id: int, paint: int) requires is_thing(w, id) && paint >= 0 && paint < len(w.paints) / 16 {
  let k = w.kind[id] or 0
  if k >= 0 { let n = kind_of(w, w.kinds[2 * k] or 0, paint); try { w.kind[id] = n } else { } }
}

# Puts a thing in a group (or another thing). -1 takes it out again.
fn put(w: World, into: int, id: int)
  requires is_thing(w, id)
  requires into == -1 || is_thing(w, into)
  requires !is_in(w, into, id)          # nothing can be in itself
{ try { w.parent[id] = into; w.stale[id] = 1; w.flags[0] = 1 } else { } }

# Is `id` the thing `group`, or somewhere in it?
fn is_in(w: World, id: int, group: int) -> bool <pure> {
  var i = id
  for n in 0..len(w.parent) + 1 {
    if i == group { return true }
    if i < 0 { return false }
    i = w.parent[i] or -1
  }
  false
}

fn place(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) {
  try { w.pos[3 * id] = x; w.pos[3 * id + 1] = y; w.pos[3 * id + 2] = z; w.stale[id] = 1 } else { }
}
fn move(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) {
  try { w.pos[3 * id] += x; w.pos[3 * id + 1] += y; w.pos[3 * id + 2] += z; w.stale[id] = 1 } else { }
}
fn size(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) {
  try { w.size[3 * id] = x; w.size[3 * id + 1] = y; w.size[3 * id + 2] = z; w.stale[id] = 1 } else { }
}
# Turns a thing to these angles round x, y and z.
fn turn(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) { set_turn(w, id, turn_of(x, y, z)) }
# Turns it on by an angle, round an axis of its own.
fn spin(w: World, id: int, axis: V3, angle: float) requires is_thing(w, id) { set_turn(w, id, both_turns(get_turn(w, id), turn_round(axis, angle))) }
fn set_turn(w: World, id: int, q: Turn) requires is_thing(w, id) {
  try { w.spin[4 * id] = q.x; w.spin[4 * id + 1] = q.y; w.spin[4 * id + 2] = q.z; w.spin[4 * id + 3] = q.w; w.stale[id] = 1 } else { }
}
fn get_turn(w: World, id: int) -> Turn { Turn { x: at(w.spin, 4 * id), y: at(w.spin, 4 * id + 1), z: at(w.spin, 4 * id + 2), w: at(w.spin, 4 * id + 3) } }
# Its place in its group.
fn place_of(w: World, id: int) -> V3 requires is_thing(w, id) { v3(at(w.pos, 3 * id), at(w.pos, 3 * id + 1), at(w.pos, 3 * id + 2)) }
# Its place in the world, as it was last drawn (or after three.settle).
fn where(w: World, id: int) -> V3 requires is_thing(w, id) { v3(at(w.matrix, 12 * id + 9), at(w.matrix, 12 * id + 10), at(w.matrix, 12 * id + 11)) }
# Turns a thing so that its front (its +z side) looks at a place in its group.
fn face(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) {
  let f = unit(sub(v3(x, y, z), place_of(w, id)))
  if dot(f, f) > 0.0 {
    var r = cross(v3(0.0, 1.0, 0.0), f)
    if dot(r, r) < 0.000001 { r = v3(1.0, 0.0, 0.0) }
    r = unit(r)
    set_turn(w, id, turn_from(r, cross(f, r), f))
  }
}
# The turn that takes x, y and z to these three directions, which stand square on each other.
fn turn_from(a: V3, b: V3, c: V3) -> Turn {
  let t = a.x + b.y + c.z
  if t > 0.0 { let s = 0.5 / root(t + 1.0); Turn { w: 0.25 / s, x: (b.z - c.y) * s, y: (c.x - a.z) * s, z: (a.y - b.x) * s } }
  else if a.x > b.y && a.x > c.z { let s = 2.0 * root(1.0 + a.x - b.y - c.z); Turn { w: (b.z - c.y) / s, x: 0.25 * s, y: (b.x + a.y) / s, z: (c.x + a.z) / s } }
  else if b.y > c.z { let s = 2.0 * root(1.0 + b.y - a.x - c.z); Turn { w: (c.x - a.z) / s, x: (b.x + a.y) / s, y: 0.25 * s, z: (c.y + b.z) / s } }
  else { let s = 2.0 * root(1.0 + c.z - a.x - b.y); Turn { w: (a.y - b.x) / s, x: (c.x + a.z) / s, y: (c.y + b.z) / s, z: 0.25 * s } }
}
# Shows or hides a thing, and all that's in it.
fn show(w: World, id: int, on: bool) requires is_thing(w, id) { try { w.shown[id] = if on { 1 } else { 0 } } else { } }
# A colour for this thing alone: its paint's colour is multiplied by it. Things with different tints are still drawn in one go.
fn tint(w: World, id: int, color: int) requires is_thing(w, id) {
  let c = color_of(color)
  try { w.tint[3 * id] = c.x; w.tint[3 * id + 1] = c.y; w.tint[3 * id + 2] = c.z } else { }
}

# ---- colours and paints ----

# 0xRRGGBB as amounts of light, from 0.0 to 1.0.
fn color_of(c: int) -> V3 { v3(light_of((c >> 16) & 255), light_of((c >> 8) & 255), light_of(c & 255)) }
fn light_of(b: int) -> float { let x = float(b) / 255.0; if x <= 0.04045 { x / 12.92 } else { pow((x + 0.055) / 1.055, 2.4) } }

# 16 numbers each: colour, how solid; rough, metal, both sides, sort (0 real, 1 matt, 2 unlit); glow; picture; how often it repeats
fn new_paint(w: World, color: int, sort_: float) -> int {
  let c = color_of(color)
  for x in [c.x, c.y, c.z, 1.0, 1.0, 0.0, 0.0, sort_, 0.0, 0.0, 0.0, -1.0, 1.0, 1.0, 0.0, 0.0] { push(w.paints, x) }
  push(w.first, -1)
  len(w.paints) / 16 - 1
}
fn is_paint(w: World, p: int) -> bool <pure> { p >= 0 && p < len(w.paints) / 16 }
# A paint that takes light as real things do (three.js: MeshStandardMaterial).
fn paint(w: World, color: int) -> int { new_paint(w, color, 0.0) }
# Matt, and cheaper to draw (MeshLambertMaterial).
fn matt(w: World, color: int) -> int { new_paint(w, color, 1.0) }
# The colour as it is, whatever light there is (MeshBasicMaterial). For lines too.
fn unlit(w: World, color: int) -> int { new_paint(w, color, 2.0) }
fn recolor(w: World, p: int, color: int) requires is_paint(w, p) { let c = color_of(color); put_at(w.paints, 16 * p, c.x); put_at(w.paints, 16 * p + 1, c.y); put_at(w.paints, 16 * p + 2, c.z) }
# 0.0 is a mirror, 1.0 (as at first) is chalk.
fn rough(w: World, p: int, k: float) requires is_paint(w, p) { put_at(w.paints, 16 * p + 4, k) }
# 1.0 is bare metal. Metal shows what's round it: give the scene a sky.
fn metal(w: World, p: int, k: float) requires is_paint(w, p) { put_at(w.paints, 16 * p + 5, k) }
fn both_sides(w: World, p: int) requires is_paint(w, p) { put_at(w.paints, 16 * p + 6, 1.0) }
# How solid it is: below 1.0, what's behind it shows through.
fn solid(w: World, p: int, k: float) requires is_paint(w, p) { put_at(w.paints, 16 * p + 3, k) }
fn glow(w: World, p: int, color: int, strength: float) requires is_paint(w, p) {
  let c = scale(color_of(color), strength)
  put_at(w.paints, 16 * p + 8, c.x); put_at(w.paints, 16 * p + 9, c.y); put_at(w.paints, 16 * p + 10, c.z)
}
# A picture on a paint, this often across and up.
fn wrap(w: World, p: int, picture: int, across: float, up: float) requires is_paint(w, p) && picture >= 0 && picture < len(w.pictures) / 3 {
  put_at(w.paints, 16 * p + 11, float(picture)); put_at(w.paints, 16 * p + 12, across); put_at(w.paints, 16 * p + 13, up)
}
# A picture made of colours, 0xRRGGBB each, from the bottom row up.
fn picture(w: World, width: int, height: int, colors: [int]) -> int requires width > 0 && height > 0 && len(colors) == width * height {
  push(w.pictures, width); push(w.pictures, height); push(w.pictures, len(w.pixels))
  for c in colors { push(w.pixels, c) }
  len(w.pictures) / 3 - 1
}
# Two by two squares.
fn checks(w: World, a: int, b: int) -> int { picture(w, 2, 2, [a, b, b, a]) }

# ---- shapes ----
# The same corners, in the same order, as three.js makes.

fn corner(w: World, x: float, y: float, z: float, n: V3, u: float, v: float) {
  push(w.verts, x); push(w.verts, y); push(w.verts, z); push(w.verts, n.x); push(w.verts, n.y); push(w.verts, n.z); push(w.verts, u); push(w.verts, v)
}
fn corners(w: World) -> int { len(w.verts) / 8 }
fn tri(w: World, a: int, b: int, c: int) { push(w.tris, a); push(w.tris, b); push(w.tris, c) }

# A shape of all the corners since number `first` and all in `tris` since `from`.
fn shape(w: World, first: int, from: int, lines: int) -> int {
  push(w.shapes, from); push(w.shapes, len(w.tris) - from); push(w.shapes, lines)
  var lo = v3(1.0 / 0.0, 1.0 / 0.0, 1.0 / 0.0)
  var hi = v3(-1.0 / 0.0, -1.0 / 0.0, -1.0 / 0.0)
  let n = corners(w)
  for i in first..n {
    let p = v3(at(w.verts, 8 * i), at(w.verts, 8 * i + 1), at(w.verts, 8 * i + 2))
    lo = v3(min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z))
    hi = v3(max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z))
  }
  let c = if n == first { v3(0.0, 0.0, 0.0) } else { scale(add(lo, hi), 0.5) }
  var far = 0.0
  for i in first..n {
    let d = sub(v3(at(w.verts, 8 * i), at(w.verts, 8 * i + 1), at(w.verts, 8 * i + 2)), c)
    far = max(far, dot(d, d))
  }
  push(w.balls, c.x); push(w.balls, c.y); push(w.balls, c.z); push(w.balls, root(far))
  len(w.shapes) / 3 - 1
}

# Squares between rows of corners: `across` squares in each of `up` rows, whose corners begin at `first`.
fn sheet(w: World, first: int, across: int, up: int) {
  let row = across + 1
  for y in 0..up { for x in 0..across {
    let a = first + x + row * y
    tri(w, a, a + row, a + 1)
    tri(w, a + row, a + row + 1, a + 1)
  } }
}

fn box(w: World, wide: float, high: float, deep: float) -> int { box_of(w, wide, high, deep, 1, 1, 1) }
# With so many squares along each side.
fn box_of(w: World, wide: float, high: float, deep: float, nx: int, ny: int, nz: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let x = at_least(nx, 1)
  let y = at_least(ny, 1)
  let z = at_least(nz, 1)
  side(w, v3(0.0, 0.0, -1.0), v3(0.0, -1.0, 0.0), v3(1.0, 0.0, 0.0), deep, high, wide, z, y)
  side(w, v3(0.0, 0.0, 1.0), v3(0.0, -1.0, 0.0), v3(-1.0, 0.0, 0.0), deep, high, wide, z, y)
  side(w, v3(1.0, 0.0, 0.0), v3(0.0, 0.0, 1.0), v3(0.0, 1.0, 0.0), wide, deep, high, x, z)
  side(w, v3(1.0, 0.0, 0.0), v3(0.0, 0.0, -1.0), v3(0.0, -1.0, 0.0), wide, deep, high, x, z)
  side(w, v3(1.0, 0.0, 0.0), v3(0.0, -1.0, 0.0), v3(0.0, 0.0, 1.0), wide, high, deep, x, y)
  side(w, v3(-1.0, 0.0, 0.0), v3(0.0, -1.0, 0.0), v3(0.0, 0.0, -1.0), wide, high, deep, x, y)
  shape(w, first, from, 0)
}
# One side: u and v point along it, n out of it.
fn side(w: World, u: V3, v: V3, n: V3, wide: float, high: float, deep: float, nu: int, nv: int) {
  let first = corners(w)
  for j in 0..nv + 1 {
    let b = float(j) * (high / float(nv)) - high / 2.0
    for i in 0..nu + 1 {
      let a = float(i) * (wide / float(nu)) - wide / 2.0
      let p = add(add(scale(u, a), scale(v, b)), scale(n, deep / 2.0))
      corner(w, p.x, p.y, p.z, n, float(i) / float(nu), 1.0 - float(j) / float(nv))
    }
  }
  sheet(w, first, nu, nv)
}

# Upright, facing +z. For a floor: three.turn(w, id, -three.pi() / 2.0, 0.0, 0.0)
fn plane(w: World, wide: float, high: float, nx: int, ny: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  side(w, v3(1.0, 0.0, 0.0), v3(0.0, -1.0, 0.0), v3(0.0, 0.0, 1.0), wide, high, 0.0, at_least(nx, 1), at_least(ny, 1))
  shape(w, first, from, 0)
}

fn sphere(w: World, radius: float, around: int, up: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let n = at_least(around, 3)
  let m = at_least(up, 2)
  for j in 0..m + 1 {
    let v = float(j) / float(m)
    let y = radius * cos(v * pi())
    let ring = root(radius * radius - y * y)
    let shift = if j == 0 { 0.5 / float(n) } else if j == m { -0.5 / float(n) } else { 0.0 }
    for i in 0..n + 1 {
      let u = float(i) / float(n)
      let p = v3(-ring * cos(u * pi() * 2.0), y, ring * sin(u * pi() * 2.0))
      corner(w, p.x, p.y, p.z, unit(p), u + shift, 1.0 - v)
    }
  }
  for j in 0..m { for i in 0..n {
    let b = first + i + (n + 1) * j
    let c = b + n + 1
    if j != 0 { tri(w, b + 1, b, c + 1) }
    if j != m - 1 { tri(w, b, c, c + 1) }
  } }
  shape(w, first, from, 0)
}

fn circle(w: World, radius: float, parts: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let n = at_least(parts, 3)
  let z = v3(0.0, 0.0, 1.0)
  corner(w, 0.0, 0.0, 0.0, z, 0.5, 0.5)
  for i in 0..n + 1 {
    let a = float(i) / float(n) * (pi() * 2.0)
    let x = radius * cos(a)
    let y = radius * sin(a)
    corner(w, x, y, 0.0, z, (over(x, radius) + 1.0) / 2.0, (over(y, radius) + 1.0) / 2.0)
  }
  for i in 1..n + 1 { tri(w, first + i, first + i + 1, first) }
  shape(w, first, from, 0)
}

# A flat ring.
fn ring(w: World, inner: float, outer: float, parts: int, rows: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let n = at_least(parts, 3)
  let m = at_least(rows, 1)
  var r = inner
  for j in 0..m + 1 {
    for i in 0..n + 1 {
      let a = float(i) / float(n) * (pi() * 2.0)
      let x = r * cos(a)
      let y = r * sin(a)
      corner(w, x, y, 0.0, v3(0.0, 0.0, 1.0), (over(x, outer) + 1.0) / 2.0, (over(y, outer) + 1.0) / 2.0)
    }
    r += (outer - inner) / float(m)
  }
  sheet(w, first, n, m)
  shape(w, first, from, 0)
}

fn cone(w: World, radius: float, high: float, around: int) -> int { cylinder(w, 0.0, radius, high, around, 1) }

fn cylinder(w: World, top: float, bottom: float, high: float, around: int, up: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let n = at_least(around, 3)
  let m = at_least(up, 1)
  let slope = over(bottom - top, high)
  for j in 0..m + 1 {
    let v = float(j) / float(m)
    let r = v * (bottom - top) + top
    for i in 0..n + 1 {
      let u = float(i) / float(n)
      let s = sin(u * (pi() * 2.0))
      let c = cos(u * (pi() * 2.0))
      corner(w, r * s, -v * high + high / 2.0, r * c, unit(v3(s, slope, c)), u, 1.0 - v)
    }
  }
  for i in 0..n { for j in 0..m {
    let a = first + i + (n + 1) * j
    let b = a + n + 1
    if top > 0.0 || j != 0 { tri(w, a, b, a + 1) }
    if bottom > 0.0 || j != m - 1 { tri(w, b, b + 1, a + 1) }
  } }
  if top > 0.0 { lid(w, top, high / 2.0, 1.0, n) }
  if bottom > 0.0 { lid(w, bottom, high / 2.0, -1.0, n) }
  shape(w, first, from, 0)
}
fn lid(w: World, r: float, high: float, up: float, n: int) {
  let middle = corners(w)
  for i in 0..n { corner(w, 0.0, high * up, 0.0, v3(0.0, up, 0.0), 0.5, 0.5) }
  for i in 0..n + 1 {
    let a = float(i) / float(n) * (pi() * 2.0)
    corner(w, r * sin(a), high * up, r * cos(a), v3(0.0, up, 0.0), cos(a) * 0.5 + 0.5, sin(a) * 0.5 * up + 0.5)
  }
  for i in 0..n { let e = middle + n + i; if up > 0.0 { tri(w, e, e + 1, middle + i) } else { tri(w, e + 1, e, middle + i) } }
}

# A cylinder with round ends; `high` is the straight part.
fn capsule(w: World, radius: float, high: float, cap: int, around: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let h = max(0.0, high)
  let c = at_least(cap, 1)
  let n = at_least(around, 3)
  let arc = pi() / 2.0 * radius
  for j in 0..2 * c + 2 {
    let low = j <= c
    let t = if low { float(j) / float(c) } else { float(j - c - 1) / float(c) }
    let a = t * pi() / 2.0
    let r = if low { radius * sin(a) } else { radius * cos(a) }
    let ny = if low { -radius * cos(a) } else { radius * sin(a) }
    let y = if low { -h / 2.0 - radius * cos(a) } else { h / 2.0 + radius * sin(a) }
    let v = over(if low { t * arc } else { arc + h + t * arc }, 2.0 * arc + h)
    let shift = if j == 0 { -0.5 / float(n) } else if j == 2 * c + 1 { 0.5 / float(n) } else { 0.0 }
    for i in 0..n + 1 {
      let u = float(i) / float(n)
      let x = -r * cos(u * pi() * 2.0)
      let z = r * sin(u * pi() * 2.0)
      corner(w, x, y, z, unit(v3(x, ny, z)), u + shift, max(0.0, min(1.0, v)))
    }
  }
  for j in 0..2 * c + 1 { for i in 0..n {
    let a = first + i + (n + 1) * j
    tri(w, a, a + 1, a + n + 1)
    tri(w, a + 1, a + n + 2, a + n + 1)
  } }
  shape(w, first, from, 0)
}

# A ring as thick as `tube`: `around` parts round the tube, `along` parts along it.
fn torus(w: World, radius: float, tube: float, around: int, along: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let m = at_least(around, 3)
  let n = at_least(along, 3)
  for j in 0..m + 1 { for i in 0..n + 1 {
    let v = float(j) / float(m) * (pi() * 2.0)
    let u = float(i) / float(n) * (pi() * 2.0)
    let r = radius + tube * cos(v)
    let p = v3(r * cos(u), r * sin(u), tube * sin(v))
    corner(w, p.x, p.y, p.z, unit(sub(p, v3(radius * cos(u), radius * sin(u), 0.0))), float(i) / float(n), float(j) / float(m))
  } }
  for j in 1..m + 1 { for i in 1..n + 1 {
    let a = first + (n + 1) * j + i - 1
    let b = a - n - 1
    tri(w, a, b, a + 1)
    tri(w, b, b + 1, a + 1)
  } }
  shape(w, first, from, 0)
}

# A tube tied in a knot: it winds p times round the middle and q times through it.
fn torus_knot(w: World, radius: float, tube: float, along: int, around: int, p: int, q: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let n = at_least(along, 3)
  let m = at_least(around, 3)
  let k = over(float(q), float(p))
  for i in 0..n + 1 {
    let u = float(i) / float(n) * float(p) * pi() * 2.0
    let here = knot(u, k, radius)
    let there = knot(u + 0.01, k, radius)
    let t = sub(there, here)
    let b = cross(t, add(there, here))
    let nb = unit(b)
    let nn = unit(cross(b, t))
    for j in 0..m + 1 {
      let v = float(j) / float(m) * pi() * 2.0
      let c = add(here, add(scale(nn, -tube * cos(v)), scale(nb, tube * sin(v))))
      corner(w, c.x, c.y, c.z, unit(sub(c, here)), float(i) / float(n), float(j) / float(m))
    }
  }
  sheet(w, first, m, n)
  shape(w, first, from, 0)
}
fn knot(u: float, k: float, radius: float) -> V3 {
  let c = 2.0 + cos(k * u)
  v3(radius * c * 0.5 * cos(u), radius * c * sin(u) * 0.5, radius * sin(k * u) * 0.5)
}

# Turns a line round the y axis, as on a potter's wheel. points: x, y, x, y, ... from the bottom up.
fn lathe(w: World, points: [float], around: int) -> int requires len(points) >= 4 && len(points) % 2 == 0 {
  let first = corners(w)
  let from = len(w.tris)
  let n = at_least(around, 3)
  let m = len(points) / 2
  let out: [float] = []
  var was = v3(0.0, 0.0, 0.0)
  for j in 0..m {
    let now = if j < m - 1 { v3(at(points, 2 * j + 3) - at(points, 2 * j + 1), at(points, 2 * j) - at(points, 2 * j + 2), 0.0) } else { v3(0.0, 0.0, 0.0) }
    let d = unit(add(now, was))
    push(out, d.x); push(out, d.y)
    was = now
  }
  for i in 0..n + 1 {
    let s = sin(float(i) / float(n) * (pi() * 2.0))
    let c = cos(float(i) / float(n) * (pi() * 2.0))
    for j in 0..m { corner(w, at(points, 2 * j) * s, at(points, 2 * j + 1), at(points, 2 * j) * c, v3(at(out, 2 * j) * s, at(out, 2 * j + 1), at(out, 2 * j) * c), float(i) / float(n), float(j) / float(m - 1)) }
  }
  for i in 0..n { for j in 0..m - 1 {
    let a = first + j + i * m
    tri(w, a, a + m, a + 1)
    tri(w, a + m + 1, a + 1, a + m)
  } }
  shape(w, first, from, 0)
}

# Bodies with flat sides. With a detail above 0 each side is split up and the body gets rounder.
fn tetrahedron(w: World, radius: float, detail: int) -> int {
  body(w, [1.0, 1.0, 1.0, -1.0, -1.0, 1.0, -1.0, 1.0, -1.0, 1.0, -1.0, -1.0], [2, 1, 0, 0, 3, 2, 1, 3, 0, 2, 3, 1], radius, detail)
}
fn octahedron(w: World, radius: float, detail: int) -> int {
  body(w, [1.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, -1.0],
    [0, 2, 4, 0, 4, 3, 0, 3, 5, 0, 5, 2, 1, 2, 5, 1, 5, 3, 1, 3, 4, 1, 4, 2], radius, detail)
}
fn icosahedron(w: World, radius: float, detail: int) -> int {
  let t = (1.0 + sqrt(5.0)) / 2.0
  let o = -1.0
  let s = -t
  body(w, [o, t, 0.0, 1.0, t, 0.0, o, s, 0.0, 1.0, s, 0.0, 0.0, o, t, 0.0, 1.0, t, 0.0, o, s, 0.0, 1.0, s, t, 0.0, o, t, 0.0, 1.0, s, 0.0, o, s, 0.0, 1.0],
    [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1], radius, detail)
}
fn dodecahedron(w: World, radius: float, detail: int) -> int {
  let t = (1.0 + sqrt(5.0)) / 2.0
  let r = 1.0 / t
  let o = -1.0
  let s = -t
  let q = -r
  body(w, [o, o, o, o, o, 1.0, o, 1.0, o, o, 1.0, 1.0, 1.0, o, o, 1.0, o, 1.0, 1.0, 1.0, o, 1.0, 1.0, 1.0, 0.0, q, s, 0.0, q, t, 0.0, r, s, 0.0, r, t, q, s, 0.0, q, t, 0.0, r, s, 0.0, r, t, 0.0, s, 0.0, q, t, 0.0, q, s, 0.0, r, t, 0.0, r],
    [3, 11, 7, 3, 7, 15, 3, 15, 13, 7, 19, 17, 7, 17, 6, 7, 6, 15, 17, 4, 8, 17, 8, 10, 17, 10, 6, 8, 0, 16, 8, 16, 2, 8, 2, 10, 0, 12, 1, 0, 1, 18, 0, 18, 16, 6, 10, 2, 6, 2, 13, 6, 13, 15,
      2, 16, 18, 2, 18, 3, 2, 3, 13, 18, 1, 9, 18, 9, 11, 18, 11, 3, 4, 14, 12, 4, 12, 0, 4, 0, 8, 11, 9, 5, 11, 5, 19, 11, 19, 7, 19, 5, 14, 19, 14, 4, 19, 4, 17, 1, 12, 14, 1, 14, 5, 1, 5, 9], radius, detail)
}

fn body(w: World, points: [float], sides: [int], radius: float, detail: int) -> int {
  let first = corners(w)
  let from = len(w.tris)
  let cols = at_least(detail, 0) + 1
  for f in 0..len(sides) / 3 {
    let a = point(points, sides[3 * f] or 0)
    let b = point(points, sides[3 * f + 1] or 0)
    let c = point(points, sides[3 * f + 2] or 0)
    for i in 0..cols { for j in 0..2 * (cols - i) - 1 {
      let k = j / 2
      if j % 2 == 0 { flat_side(w, part(a, b, c, i, k + 1, cols), part(a, b, c, i + 1, k, cols), part(a, b, c, i, k, cols), radius, detail > 0) }
      else { flat_side(w, part(a, b, c, i, k + 1, cols), part(a, b, c, i + 1, k + 1, cols), part(a, b, c, i + 1, k, cols), radius, detail > 0) }
    } }
  }
  shape(w, first, from, 0)
}
fn point(points: [float], i: int) -> V3 { v3(at(points, 3 * i), at(points, 3 * i + 1), at(points, 3 * i + 2)) }
fn part(a: V3, b: V3, c: V3, i: int, j: int, cols: int) -> V3 {
  let t = float(i) / float(cols)
  if i == cols { mix(a, c, t) } else { mix(mix(a, c, t), mix(b, c, t), float(j) / float(cols - i)) }
}
fn round_y(p: V3) -> float { atan2(p.z, -p.x) }
fn flat_side(w: World, p: V3, q: V3, r: V3, radius: float, smooth: bool) {
  let a = scale(unit(p), radius)
  let b = scale(unit(q), radius)
  let c = scale(unit(r), radius)
  let n = unit(cross(sub(c, b), sub(a, b)))
  let m = round_y(add(add(a, b), c))
  var ua = across(a, m)
  var ub = across(b, m)
  var uc = across(c, m)
  # a side that lies over the seam of the picture
  if max(ua, max(ub, uc)) > 0.9 && min(ua, min(ub, uc)) < 0.1 {
    if ua < 0.2 { ua += 1.0 }
    if ub < 0.2 { ub += 1.0 }
    if uc < 0.2 { uc += 1.0 }
  }
  let i = corners(w)
  corner(w, a.x, a.y, a.z, if smooth { unit(a) } else { n }, ua, upward(a))
  corner(w, b.x, b.y, b.z, if smooth { unit(b) } else { n }, ub, upward(b))
  corner(w, c.x, c.y, c.z, if smooth { unit(c) } else { n }, uc, upward(c))
  tri(w, i, i + 1, i + 2)
}
fn across(p: V3, middle: float) -> float {
  if p.x == 0.0 && p.z == 0.0 { return middle / 2.0 / pi() + 0.5 }
  let u = round_y(p) / 2.0 / pi() + 0.5
  if middle < 0.0 && u == 1.0 { 0.0 } else { u }
}
fn upward(p: V3) -> float { 1.0 - (atan2(-p.y, root(p.x * p.x + p.z * p.z)) / pi() + 0.5) }

# Your own shape: x, y, z of each corner, and three corners for each triangle, anticlockwise seen from outside.
# Corners that sides share are smooth; for a sharp edge, give them twice.
fn custom(w: World, points: [float], sides: [int]) -> int
  requires len(points) % 3 == 0 && len(sides) % 3 == 0
  requires in_range(sides, len(points) / 3)
{
  let first = corners(w)
  let from = len(w.tris)
  let n = len(points) / 3
  let ns = array(3 * n, 0.0)
  for f in 0..len(sides) / 3 {
    let ia = sides[3 * f] or 0
    let ib = sides[3 * f + 1] or 0
    let ic = sides[3 * f + 2] or 0
    let b = point(points, ib)
    let d = cross(sub(point(points, ic), b), sub(point(points, ia), b))
    for i in [ia, ib, ic] { put_at(ns, 3 * i, at(ns, 3 * i) + d.x); put_at(ns, 3 * i + 1, at(ns, 3 * i + 1) + d.y); put_at(ns, 3 * i + 2, at(ns, 3 * i + 2) + d.z) }
    tri(w, first + ia, first + ib, first + ic)
  }
  for i in 0..n { let p = point(points, i); corner(w, p.x, p.y, p.z, unit(point(ns, i)), 0.0, 0.0) }
  shape(w, first, from, 0)
}
fn in_range(xs: [int], n: int) -> bool <pure> { for x in xs { if x < 0 || x >= n { return false } }; true }

# Lines from place to place, two and two: x, y, z, x, y, z, ... Give them an unlit paint.
fn lines(w: World, points: [float]) -> int requires len(points) % 6 == 0 {
  let first = corners(w)
  let from = len(w.tris)
  for i in 0..len(points) / 3 { let p = point(points, i); corner(w, p.x, p.y, p.z, v3(0.0, 1.0, 0.0), 0.0, 0.0); push(w.tris, first + i) }
  shape(w, first, from, 1)
}
# Squares on the floor, `parts` of them each way.
fn grid(w: World, wide: float, parts: int) -> int {
  let n = at_least(parts, 1)
  let h = wide / 2.0
  let ps: [float] = []
  for i in 0..n + 1 {
    let k = float(i) * (wide / float(n)) - h
    for x in [-h, 0.0, k, h, 0.0, k, k, 0.0, -h, k, 0.0, h] { push(ps, x) }
  }
  lines(w, ps)
}

# ---- lights ----
# 16 numbers each: sort (0 from everywhere, 1 sky and ground, 2 sun, 3 lamp, 4 spot), colour, place, reach, target or the ground's colour,
# how much of the cone is bright, half its angle, does it throw shadows, two to spare

fn light(w: World, sort_: float, color: int, strength: float, p: V3, reach: float, q: V3, inner: float, outer: float) -> int {
  let c = scale(color_of(color), strength)
  for x in [sort_, c.x, c.y, c.z, p.x, p.y, p.z, reach, q.x, q.y, q.z, inner, outer, 0.0, 0.0, 0.0] { push(w.lights, x) }
  len(w.lights) / 16 - 1
}
fn is_light(w: World, id: int) -> bool <pure> { id >= 0 && id < len(w.lights) / 16 }
# The same light from everywhere.
fn ambient(w: World, color: int, strength: float) -> int { light(w, 0.0, color, strength, v3(0.0, 0.0, 0.0), 0.0, v3(0.0, 0.0, 0.0), 0.0, 0.0) }
# One colour from above, another from below.
fn hemisphere(w: World, above: int, below: int, strength: float) -> int { light(w, 1.0, above, strength, v3(0.0, 1.0, 0.0), 0.0, scale(color_of(below), strength), 0.0, 0.0) }
# Light from far away, coming from this direction.
fn sun(w: World, color: int, strength: float, x: float, y: float, z: float) -> int { light(w, 2.0, color, strength, v3(x, y, z), 0.0, v3(0.0, 0.0, 0.0), 0.0, 0.0) }
# A lamp that shines all round, as far as `reach` (0.0: there's no end to it).
fn lamp(w: World, color: int, strength: float, x: float, y: float, z: float, reach: float) -> int { light(w, 3.0, color, strength, v3(x, y, z), reach, v3(0.0, 0.0, 0.0), 0.0, 0.0) }
# A cone of light from one place to another. angle: half as wide as the cone; soft: from 0.0, a sharp edge, to 1.0.
fn spot(w: World, color: int, strength: float, from: V3, to: V3, angle: float, soft: float) -> int { light(w, 4.0, color, strength, from, 0.0, to, cos(angle * (1.0 - soft)), cos(angle)) }
fn move_light(w: World, id: int, x: float, y: float, z: float) requires is_light(w, id) { put_at(w.lights, 16 * id + 4, x); put_at(w.lights, 16 * id + 5, y); put_at(w.lights, 16 * id + 6, z) }
fn dim(w: World, id: int, color: int, strength: float) requires is_light(w, id) {
  let c = scale(color_of(color), strength)
  put_at(w.lights, 16 * id + 1, c.x); put_at(w.lights, 16 * id + 2, c.y); put_at(w.lights, 16 * id + 3, c.z)
}
# One sun throws shadows, up to `reach` away from what the camera looks at. The smaller, the sharper.
fn shadows(w: World, id: int, reach: float) requires is_light(w, id) && reach > 0.0 {
  for i in 0..len(w.lights) / 16 { put_at(w.lights, 16 * i + 13, if i == id && at(w.lights, 16 * i) == 2.0 { 1.0 } else { 0.0 }) }
  put_at(w.look, 20, if at(w.lights, 16 * id) == 2.0 { reach } else { 0.0 })
}

# ---- round the scene ----

fn set3(xs: [float], i: int, c: V3) { put_at(xs, i, c.x); put_at(xs, i + 1, c.y); put_at(xs, i + 2, c.z) }
fn background(w: World, color: int) { set3(w.look, 0, color_of(color)); put_at(w.look, 19, 0.0) }
# Things fade into this colour, from `near` to `far` away.
fn fog(w: World, color: int, near: float, far: float) { set3(w.look, 3, color_of(color)); put_at(w.look, 6, near); put_at(w.look, 7, far) }
# A sky behind everything, that also shines on things and shows in metal.
fn sky(w: World, above: int, horizon: int, ground: int) { set3(w.look, 10, color_of(above)); set3(w.look, 13, color_of(horizon)); set3(w.look, 16, color_of(ground)); put_at(w.look, 19, 1.0) }
# Very bright places lose their colour softly, as on film (three.js: ACESFilmicToneMapping). 1.0 is neither brighter nor darker.
fn film(w: World, brightness: float) { put_at(w.look, 8, brightness); put_at(w.look, 9, 1.0) }

# ---- the camera ----

fn eye(w: World, x: float, y: float, z: float) { set3(w.camera, 0, v3(x, y, z)) }
fn look_at(w: World, x: float, y: float, z: float) { set3(w.camera, 3, v3(x, y, z)) }
fn eye_of(w: World) -> V3 { point(w.camera, 0) }
fn target_of(w: World) -> V3 { point(w.camera, 1) }
# angle: how much it sees from top to bottom, in degrees. Nothing nearer than `near` or further than `far` is drawn.
fn lens(w: World, angle: float, near: float, far: float) requires angle > 0.0 && angle < 180.0 && near > 0.0 && far > near {
  set3(w.camera, 9, v3(angle, near, far)); put_at(w.camera, 12, 0.0)
}
# A view without depth, as in a plan: `high` is how much fits from top to bottom.
fn flat_lens(w: World, high: float, near: float, far: float) requires high > 0.0 && far > near { set3(w.camera, 9, v3(50.0, near, far)); put_at(w.camera, 12, high) }

# How wide a view the scene needs, for its height: 1.5 is a photo, 1.0 a square. A screen that's narrower, such as a phone held upright, then shows
# more above and below instead of less at the sides. Without this it's as in three.js: a narrow screen cuts off the sides.
fn wide(w: World, least: float) requires least >= 0.0 { put_at(w.camera, 14, least) }

# Dragging goes round what the camera looks at, the wheel or two fingers go nearer (in a flat view: show less of it). Call it in every frame.
fn orbit(w: World) {
  let t = target_of(w)
  let d = sub(eye_of(w), t)
  let far = length(d)
  if far > 0.0 {
    let k = 2.0 * pi() / max(1.0, at(w.mouse, 8))
    let turn = atan2(d.x, d.z) - at(w.mouse, 3) * k
    let up = atan2(d.y, root(d.x * d.x + d.z * d.z)) + at(w.mouse, 4) * k
    let u = max(-1.55, min(1.55, up))
    let nearer = exp(at(w.mouse, 5) * 0.001)
    let high = at(w.camera, 12)
    if high > 0.0 { put_at(w.camera, 12, max(0.0001, high * nearer)) }      # in a flat view going nearer changes nothing: less of it fits instead
    let r = if high > 0.0 { far } else { max(at(w.camera, 10) * 2.0, min(at(w.camera, 11) * 0.9, far * nearer)) }
    eye(w, t.x + r * cos(u) * sin(turn), t.y + r * sin(u), t.z + r * cos(u) * cos(turn))
  }
}

# ---- the person ----

# What the page says about the person since the last frame: x, y, down, dragged x and y, wheel, tapped, width, height.
fn input(w: World, now: [float]) {
  for i in 0..9 { put_at(w.mouse, i, at(now, i)) }
  put_at(w.camera, 13, over(at(now, 7), max(1.0, at(now, 8))))
}
# Where the mouse or finger is: -1.0 to 1.0, right and up.
fn mouse_x(w: World) -> float { at(w.mouse, 0) }
fn mouse_y(w: World) -> float { at(w.mouse, 1) }
fn mouse_down(w: World) -> bool { at(w.mouse, 2) > 0.0 }
# Whether there was a tap or click (not a drag) since the last frame.
fn tapped(w: World) -> bool { at(w.mouse, 6) > 0.0 }
# Whether a key is held down: "a", "7", "left", "right", "up", "down", "space", "enter", "shift"
fn key(w: World, name: str) -> bool {
  let k = if name == "left" { 37 } else if name == "up" { 38 } else if name == "right" { 39 } else if name == "down" { 40 }
    else if name == "space" { 32 } else if name == "enter" { 13 } else if name == "shift" { 16 } else if len(name) == 1 { code(upper(name)) or 0 } else { 0 }
  (w.keys[k] or 0) != 0
}

# ---- a frame ----

# Works out where everything is, in the world.
fn settle(w: World) { try { arrange(w) } else { }; matrices(w) }

# Groups before what's in them.
fn arrange(w: World) <fails> {
  if w.flags[0] == 0 { return }
  let n = len(w.parent)
  let deep = array(n, -1)
  var most = 0
  let trail: [int] = []
  for i in 0..n {
    var j = i
    while j >= 0 && (deep[j] or 0) < 0 { push(trail, j); j = w.parent[j] }
    var d = if j < 0 { -1 } else { deep[j] }
    while len(trail) > 0 { d += 1; let k = pop(trail); deep[k] = d }
    if d > most { most = d }
  }
  let starts = array(most + 2, 0)
  for i in 0..n { starts[deep[i] + 1] += 1 }
  for d in 0..most + 1 { starts[d + 1] += starts[d] }
  for i in 0..n { let d = deep[i]; let k = starts[d]; w.order[k] = i; starts[d] = k + 1 }
  w.flags[0] = 0
}

fn matrices(w: World) {
  let m = w.matrix
  let pos = w.pos
  let spin = w.spin
  let size = w.size
  let stale = w.stale
  let parent = w.parent
  let shown = w.shown
  let seen = w.seen
  # (one small `try` for each thing: then nothing has to be noted down for undoing)
  for i in w.order {
    let up = parent[i] or -1
    let see = if up < 0 { shown[i] or 0 } else { (shown[i] or 0) * ((seen[up] or 0) & 1) }
    try { seen[i] = see } else { }
    # (2: it moved in this frame, so what's in it has to move too)
    if (stale[i] or 0) == 0 && (up < 0 || (stale[up] or 0) == 0) { continue }
    try {
      stale[i] = 2
      let x = spin[4 * i]
      let y = spin[4 * i + 1]
      let z = spin[4 * i + 2]
      let q = spin[4 * i + 3]
      let sx = size[3 * i]
      let sy = size[3 * i + 1]
      let sz = size[3 * i + 2]
      let px = pos[3 * i]
      let py = pos[3 * i + 1]
      let pz = pos[3 * i + 2]
      let o = 12 * i
      m[o] = (1.0 - 2.0 * (y * y + z * z)) * sx
      m[o + 1] = 2.0 * (x * y + q * z) * sx
      m[o + 2] = 2.0 * (x * z - q * y) * sx
      m[o + 3] = 2.0 * (x * y - q * z) * sy
      m[o + 4] = (1.0 - 2.0 * (x * x + z * z)) * sy
      m[o + 5] = 2.0 * (y * z + q * x) * sy
      m[o + 6] = 2.0 * (x * z + q * y) * sz
      m[o + 7] = 2.0 * (y * z - q * x) * sz
      m[o + 8] = (1.0 - 2.0 * (x * x + y * y)) * sz
      m[o + 9] = px
      m[o + 10] = py
      m[o + 11] = pz
    } else { }
    if up >= 0 { within(m, i, up) }
  }
  for i in 0..len(stale) { try { stale[i] = 0 } else { } }
}
# From a place in the group to one in the world.
fn within(m: [float], i: int, up: int) {
  let a = point_at(m, 12 * up)
  let b = point_at(m, 12 * up + 3)
  let c = point_at(m, 12 * up + 6)
  let d = point_at(m, 12 * up + 9)
  for k in 0..4 {
    let v = point_at(m, 12 * i + 3 * k)
    let t = add(add(scale(a, v.x), scale(b, v.y)), scale(c, v.z))
    set3(m, 12 * i + 3 * k, if k == 3 { add(t, d) } else { t })
  }
}

# A view from a place along f, with r to the right and u up, as the graphics card wants it.
fn view_to(m: [float], from: V3, r: V3, u: V3, f: V3) {
  set3(m, 0, v3(r.x, u.x, -f.x)); set3(m, 4, v3(r.y, u.y, -f.y)); set3(m, 8, v3(r.z, u.z, -f.z))
  set3(m, 12, v3(-dot(r, from), -dot(u, from), dot(f, from)))
  put_at(m, 15, 1.0)
}
# Which way is to the right when looking along f.
fn right_of(f: V3, up: V3) -> V3 { let r = cross(f, up); if dot(r, r) < 0.0000000001 { unit(cross(f, v3(0.0001, up.y, -1.0))) } else { unit(r) } }
fn times(a: [float], b: [float]) -> [float] {
  let m = array(16, 0.0)
  for c in 0..4 { for r in 0..4 { put_at(m, 4 * c + r, at(a, r) * at(b, 4 * c) + at(a, 4 + r) * at(b, 4 * c + 1) + at(a, 8 + r) * at(b, 4 * c + 2) + at(a, 12 + r) * at(b, 4 * c + 3)) } }
  m
}

fn aim(w: World) {
  let c = w.camera
  let from = eye_of(w)
  let f0 = unit(sub(target_of(w), from))
  let f = if dot(f0, f0) == 0.0 { v3(0.0, 0.0, -1.0) } else { f0 }
  let r = right_of(f, point(c, 2))
  view_to(w.view, from, r, cross(r, f), f)
  let near = at(c, 10)
  let far = at(c, 11)
  let aspect = max(0.0001, at(c, 13))
  let more = max(1.0, at(c, 14) / aspect)      # (see `wide`)
  let flat = at(c, 12) * more
  for i in 0..16 { put_at(w.proj, i, 0.0) }
  if flat > 0.0 {
    put_at(w.proj, 0, 2.0 / (flat * aspect)); put_at(w.proj, 5, 2.0 / flat); put_at(w.proj, 10, -2.0 / (far - near)); put_at(w.proj, 14, -(far + near) / (far - near)); put_at(w.proj, 15, 1.0)
  } else {
    let half = at(c, 9) * pi() / 360.0
    let t = cos(half) / sin(half) / more
    put_at(w.proj, 0, t / aspect); put_at(w.proj, 5, t); put_at(w.proj, 10, -(far + near) / (far - near)); put_at(w.proj, 11, -1.0); put_at(w.proj, 14, -2.0 * far * near / (far - near))
  }
  # the six sides of what the camera sees
  let m = times(w.proj, w.view)
  for p in 0..6 {
    let k = p / 2
    let s = if p % 2 == 0 { 1.0 } else { -1.0 }
    let x = at(m, 3) + s * at(m, k)
    let y = at(m, 7) + s * at(m, 4 + k)
    let z = at(m, 11) + s * at(m, 8 + k)
    let d = root(x * x + y * y + z * z)
    set3(w.planes, 4 * p, v3(over(x, d), over(y, d), over(z, d))); put_at(w.planes, 4 * p + 3, over(at(m, 15) + s * at(m, 12 + k), d))
  }
  let reach = at(w.look, 20)
  if reach > 0.0 { for i in 0..len(w.lights) / 16 { if at(w.lights, 16 * i + 13) > 0.0 { shine(w, unit(point_at(w.lights, 16 * i + 4)), reach) } } }
}
fn point_at(xs: [float], i: int) -> V3 { v3(at(xs, i), at(xs, i + 1), at(xs, i + 2)) }
# The view from the sun, with the numbers from 0.0 to 1.0. It moves in steps of one dot, so that the edges of shadows don't crawl.
fn shine(w: World, to: V3, reach: float) {
  let f = scale(to, -1.0)
  let r = right_of(f, v3(0.0, 1.0, 0.0))
  let u = cross(r, f)
  let t = target_of(w)
  let dot_ = 2.0 * reach / 2048.0
  let a = round(dot(r, t) / dot_) * dot_
  let b = round(dot(u, t) / dot_) * dot_
  let k = 0.5 / reach
  let m = w.shade
  let deep = 1.0 / (6.0 * reach)
  set3(m, 0, v3(r.x * k, u.x * k, f.x * deep)); set3(m, 4, v3(r.y * k, u.y * k, f.y * deep)); set3(m, 8, v3(r.z * k, u.z * k, f.z * deep))
  set3(m, 12, v3(0.5 - a * k, 0.5 - b * k, 0.5 - dot(f, t) * deep))
  put_at(m, 15, 1.0)
}

# Everything there is to draw goes into `drawn`, 16 numbers for each thing (its matrix and its tint), and into `runs`:
# where its corners are, how many, lines or not, which paint, from which thing on, how many things,
# and when: 0 for the shadows, 1 first, 2 last because it's not solid.
fn prepare(w: World) { settle(w); aim(w); choose(w) }

fn choose(w: World) {
  let kinds = len(w.kinds) / 2
  try {
    while len(w.runs) > 0 { pop(w.runs) }
    while len(w.clear) > 0 { pop(w.clear) }
    while len(w.counts) < kinds { push(w.counts, 0); push(w.starts, 0) }
    w.flags[1] = 0
  } else { }
  var n = 0
  if at(w.look, 20) > 0.0 { n = gather(w, n, true) }
  n = gather(w, n, false)
  try { glassy(w, n) } else { }
}

# Puts the solid things in order by kind (counting them first), so that each kind is one run. Returns how many there are by now.
fn gather(w: World, from: int, shadow: bool) -> int {
  let kinds = len(w.kinds) / 2
  let counts = w.counts
  let starts = w.starts
  let seen = w.seen
  let kind = w.kind
  let m = w.matrix
  # what each kind is: the ball round its shape, and 0 for one that isn't drawn now, 1 for a solid one, 2 for glass
  let balls: [float] = []
  let sorts: [int] = []
  for k in 0..kinds {
    let s = w.kinds[2 * k] or 0
    let glass = at(w.paints, 16 * (w.kinds[2 * k + 1] or 0) + 3) < 1.0
    for j in 0..4 { push(balls, at(w.balls, 4 * s + j)) }
    push(sorts, if shadow && (glass || (w.shapes[3 * s + 2] or 0) == 1) { 0 } else if glass { 2 } else { 1 })
    try { counts[k] = 0 } else { }
  }
  # Is the ball at least partly on the inner side of these six walls? For the shadows they're those of what the sun looks at.
  let p = if shadow { sun_walls(w) } else { w.planes }
  var out = 0
  for i in 0..len(kind) {
    let k = kind[i] or -1
    if k < 0 || ((seen[i] or 0) & 1) == 0 { continue }
    let sort_ = sorts[k] or 0
    var now = 1                              # (3: it's in this run)
    if sort_ != 0 {
      let near = try {
        let o = 12 * i
        let bx = balls[4 * k]
        let by = balls[4 * k + 1]
        let bz = balls[4 * k + 2]
        let r = balls[4 * k + 3]
        let ax = m[o]
        let ay = m[o + 1]
        let az = m[o + 2]
        let cx = m[o + 3]
        let cy = m[o + 4]
        let cz = m[o + 5]
        let dx = m[o + 6]
        let dy = m[o + 7]
        let dz = m[o + 8]
        let x = ax * bx + cx * by + dx * bz + m[o + 9]
        let y = ay * bx + cy * by + dy * bz + m[o + 10]
        let z = az * bx + cz * by + dz * bz + m[o + 11]
        let least = min(min(min(p[0] * x + p[1] * y + p[2] * z + p[3], p[4] * x + p[5] * y + p[6] * z + p[7]), min(p[8] * x + p[9] * y + p[10] * z + p[11], p[12] * x + p[13] * y + p[14] * z + p[15])), min(p[16] * x + p[17] * y + p[18] * z + p[19], p[20] * x + p[21] * y + p[22] * z + p[23]))
        least >= 0.0 || least * least <= r * r * max(ax * ax + ay * ay + az * az, max(cx * cx + cy * cy + cz * cz, dx * dx + dy * dy + dz * dz))
      } else { true }
      if !near { out += 1 } else if sort_ == 2 { push(w.clear, i) } else { now = 3; try { counts[k] += 1 } else { } }
    }
    try { seen[i] = now } else { }
  }
  if !shadow { try { w.flags[1] = out } else { } }
  var n = from
  for k in 0..kinds {
    let c = counts[k] or 0
    try { starts[k] = n } else { }
    if c > 0 { run(w, k, n, c, if shadow { 0 } else { 1 }) }
    n += c
  }
  room(w, n)
  for i in 0..len(kind) {
    if (seen[i] or 0) != 3 { continue }
    let k = kind[i] or 0
    let to = starts[k] or 0
    try { starts[k] = to + 1 } else { }
    record(w.drawn, w.matrix, w.tint, i, to)
  }
  n
}
# The four sides of what the sun looks at (above and below, everything counts).
fn sun_walls(w: World) -> [float] {
  let l = w.shade
  let out: [float] = []
  for c in 0..2 { for s in [1.0, -1.0] {
    let v = v3(at(l, c) * s, at(l, 4 + c) * s, at(l, 8 + c) * s)
    let d = max(0.000000001, length(v))
    push(out, v.x / d); push(out, v.y / d); push(out, v.z / d)
    push(out, (at(l, 12 + c) * s + (if s > 0.0 { 0.0 } else { 1.0 })) / d)
  } }
  for i in 0..2 { push(out, 0.0); push(out, 0.0); push(out, 0.0); push(out, 1.0) }
  out
}
fn run(w: World, k: int, from: int, n: int, when: int) {
  let s = 3 * (w.kinds[2 * k] or 0)
  for x in [w.shapes[s] or 0, w.shapes[s + 1] or 0, w.shapes[s + 2] or 0, w.kinds[2 * k + 1] or 0, from, n, when] { push(w.runs, x) }
}
fn room(w: World, n: int) { while len(w.drawn) < 16 * n { push(w.drawn, 0.0) } }
fn record(d: [float], m: [float], t: [float], i: int, to: int) {
  try {
    let a = 16 * to
    let o = 12 * i
    d[a] = m[o]; d[a + 1] = m[o + 1]; d[a + 2] = m[o + 2]; d[a + 3] = m[o + 3]; d[a + 4] = m[o + 4]; d[a + 5] = m[o + 5]
    d[a + 6] = m[o + 6]; d[a + 7] = m[o + 7]; d[a + 8] = m[o + 8]; d[a + 9] = m[o + 9]; d[a + 10] = m[o + 10]; d[a + 11] = m[o + 11]
    d[a + 12] = t[3 * i]; d[a + 13] = t[3 * i + 1]; d[a + 14] = t[3 * i + 2]; d[a + 15] = 0.0
  } else { }
}
# What isn't solid comes last, the furthest first.
fn glassy(w: World, from: int) <fails> {
  let n = len(w.clear)
  if n == 0 { return }
  let far = max(0.000001, w.camera[11])
  let keys: [int] = []
  for i in w.clear {
    let p = point_at(w.matrix, 12 * i + 9)
    let deep = -(at(w.view, 2) * p.x + at(w.view, 6) * p.y + at(w.view, 10) * p.z + at(w.view, 14))
    push(keys, floor((1.0 - max(0.0, min(1.0, deep / far))) * 1000000.0) * 4194304 + i)
  }
  sort(keys)
  room(w, from + n)
  var was = -1
  var start = from
  for j in 0..n {
    let i = keys[j] % 4194304
    record(w.drawn, w.matrix, w.tint, i, from + j)
    let k = w.kind[i]
    if k != was {
      if was >= 0 { run(w, was, start, from + j - start, 2) }
      was = k
      start = from + j
    }
  }
  run(w, was, start, from + n - start, 2)
}

# ---- what's under the finger ----

struct Hit { thing: int, far: float, place: V3, out: V3 }     # thing is -1 if there was nothing; out points away from its surface

# What's at a place on the screen (-1.0 to 1.0, right and up), as the scene was last drawn: three.pick(w, three.mouse_x(w), three.mouse_y(w))
fn pick(w: World, x: float, y: float) -> Hit {
  let c = w.camera
  let r = v3(at(w.view, 0), at(w.view, 4), at(w.view, 8))
  let u = v3(at(w.view, 1), at(w.view, 5), at(w.view, 9))
  let f = v3(-at(w.view, 2), -at(w.view, 6), -at(w.view, 10))
  let across = scale(r, over(x, at(w.proj, 0)))
  let up = scale(u, over(y, at(w.proj, 5)))
  if at(c, 12) > 0.0 { return ray(w, add(eye_of(w), add(across, up)), f) }
  ray(w, eye_of(w), add(f, add(across, up)))
}
# The first thing that a ray from a place in a direction meets.
fn ray(w: World, from: V3, along: V3) -> Hit {
  let d = unit(along)
  var best = Hit { thing: -1, far: 1.0 / 0.0, place: from, out: v3(0.0, 0.0, 0.0) }
  for i in 0..len(w.kind) {
    if (w.kind[i] or -1) < 0 || (w.seen[i] or 0) == 0 { continue }
    let h = meets(w, i, from, d, best.far) or best
    if h.far < best.far { best = h }
  }
  best
}
fn meets(w: World, i: int, from: V3, d: V3, before: float) -> Hit <fails> {
  let k = w.kind[i]
  let s = w.kinds[2 * k]
  if w.shapes[3 * s + 2] == 1 { fail }
  let a = point_at(w.matrix, 12 * i)
  let b = point_at(w.matrix, 12 * i + 3)
  let c = point_at(w.matrix, 12 * i + 6)
  let p = point_at(w.matrix, 12 * i + 9)
  # does it come near the ball round it at all?
  let ball = add(add(scale(a, w.balls[4 * s]), scale(b, w.balls[4 * s + 1])), add(scale(c, w.balls[4 * s + 2]), p))
  let r2 = w.balls[4 * s + 3] * w.balls[4 * s + 3] * max(dot(a, a), max(dot(b, b), dot(c, c)))
  let to = sub(ball, from)
  let t = dot(to, d)
  if dot(to, to) - t * t > r2 * 1.000001 || (t < 0.0 && dot(to, to) > r2) { fail }
  # the ray as the thing itself sees it
  let bc = cross(b, c)
  let ca = cross(c, a)
  let ab = cross(a, b)
  let det = dot(a, bc)
  if det == 0.0 { fail }
  let q = sub(from, p)
  let o = v3(dot(q, bc) / det, dot(q, ca) / det, dot(q, ab) / det)
  let e = v3(dot(d, bc) / det, dot(d, ca) / det, dot(d, ab) / det)
  let both = w.paints[16 * w.kinds[2 * k + 1] + 6] > 0.0
  var near = before
  var n = v3(0.0, 0.0, 0.0)
  let first = w.shapes[3 * s]
  let vs = w.verts
  for f in 0..w.shapes[3 * s + 1] / 3 {
    let v0 = point_at(vs, 8 * w.tris[first + 3 * f])
    let e1 = sub(point_at(vs, 8 * w.tris[first + 3 * f + 1]), v0)
    let e2 = sub(point_at(vs, 8 * w.tris[first + 3 * f + 2]), v0)
    let h = cross(e, e2)
    let g = dot(e1, h)
    if g == 0.0 || (g < 0.0 && !both) { continue }
    let z = sub(o, v0)
    let u = dot(z, h) / g
    if u < 0.0 || u > 1.0 { continue }
    let y = cross(z, e1)
    let v = dot(e, y) / g
    if v < 0.0 || u + v > 1.0 { continue }
    let l = dot(e2, y) / g
    if l > 0.0 && l < near { near = l; n = cross(e1, e2) }
  }
  if near == before { fail }
  let out = add(add(scale(bc, n.x), scale(ca, n.y)), scale(ab, n.z))
  Hit { thing: i, far: near, place: add(from, scale(d, near)), out: unit(if det < 0.0 { scale(out, -1.0) } else { out }) }
}
