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
  # Things (meshes and groups), one after the other: which kind (see `kinds`; -1 is a group), its place in its group, and how far from there its corners can be
  # (below nothing: it isn't drawn). `kind` is as long as there are things; whatever else there is about them is made for 1024 at a time.
  kind: [int], px: [float], py: [float], pz: [float], reach: [float],
  rows: [bytes],                         # 64 bytes for each, just as the graphics card gets them: its matrix, its place (in the world) and its tint; 1024 things in each piece
  # For every 64 things: did one of them move since the last frame, or turn or get another size? How they're turned: 0 not at all, 1 by three angles,
  # 2 by the four numbers of a `Turn`.
  moved: [int], bent: [int], turns: [int],
  # These are empty until somebody turns a thing (three angles, or four numbers; and may be shorter than the others after that), gives it a size, hides one, or puts one
  # into another
  tx: [float], ty: [float], tz: [float], tw: [float], sx: [float], sy: [float], sz: [float], hidden: [int], parent: [int],
  # Things that hold others, the outermost first, from 1 on (0 is the world itself): which thing each is, where it is (see `frames`), and whether that's new.
  # For each thing: which of those holds it, its place in the world, and how far from there its corners can be. Things next to each other in the same
  # group: the first, how many, and who holds them
  holders: [int], hold: [float], stirred: [int], up: [int], wx: [float], wy: [float], wz: [float], wr: [float], parts: [int],
  # shapes: the rows of its corners and of its triangles or lines, see `corner` and `tri`; where these begin when those of all shapes are put one after the other,
  # how many numbers, 0 triangles or 1 lines, and the number of its first corner; a ball round it (its middle, and how large); and what a ray needs, see `sides_of`
  verts: [bytes], tris: [bytes], shapes: [int], balls: [float], faces: [[float]],
  paints: [float], pictures: [int], pixels: [int],
  kinds: [int], many: [int], far: [float],      # which shape and paint each kind of thing has, how many things there are of it, and how far from their places their corners can be
  first: [int], next: [int],             # the last kind made with each paint, and for each kind the one made before it with the same paint (or -1)
  lights: [float],
  camera: [float], view: [float], proj: [float], shade: [float], planes: [float],
  look: [float], flags: [int],
  mouse: [float], keys: [int],
  # what there is to draw this frame
  drawn: [bytes], runs: [int], spots: [int], clear: [int], near: [int], who: [int], near2: [int], who2: [int], ones: [float]
}

fn world() -> World {
  World {
    kind: [], px: [], py: [], pz: [], reach: [], rows: [], moved: [], bent: [], turns: [],
    tx: [], ty: [], tz: [], tw: [], sx: [], sy: [], sz: [], hidden: [], parent: [],
    holders: [], hold: [], stirred: [0], up: [], wx: [], wy: [], wz: [], wr: [], parts: [],
    verts: [], tris: [], shapes: [], balls: [], faces: [], paints: [], pictures: [], pixels: [], kinds: [], many: [], far: [], first: [], next: [], lights: [],
    # eye, what it looks at, which way is up, angle of view, near, far, height of a flat view (0: a view with depth), width / height, how much that has to be at least
    camera: [0.0, 0.0, 5.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 50.0, 0.1, 1000.0, 0.0, 1.0, 0.0],
    view: array(16, 0.0), proj: array(16, 0.0), shade: array(16, 0.0), planes: array(24, 0.0),
    # background, fog's colour, fog from, fog to, brightness, film look; sky above, at the horizon, ground; is there a sky; shadows reach
    look: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    flags: [0, 0, 0],                      # does who holds whom have to be worked out again; how many things there were when it was; is it new
    mouse: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0], keys: array(256, 0),
    drawn: [], runs: [], spots: [], clear: [], near: [], who: [], near2: [], who2: [], ones: array(1024, 1.0)
  }
}

fn is_thing(w: World, id: int) -> bool <pure> { id >= 0 && id < len(w.kind) }

fn thing(w: World, kind: int, reach: float) -> int {
  let id = len(w.kind)
  if id >= len(w.px) { more(w) }
  push(w.kind, kind)
  try { w.reach[id] = reach; w.moved[id >> 6] = 1 } else { }
  id
}
fn nothing() -> float { -1.0 / 0.0 }
fn fill(xs: [float], n: int, x: float) { for i in len(xs)..n { push(xs, x) } }
fn fill_ints(xs: [int], n: int, x: int) { for i in len(xs)..n { push(xs, x) } }
# Room for 1024 more things. A new one is where its group is, isn't turned, and is as large as its shape.
fn more(w: World) {
  let n = len(w.px) + 1024
  let b = n / 64
  fill(w.px, n, 0.0); fill(w.py, n, 0.0); fill(w.pz, n, 0.0); fill(w.reach, n, 0.0)
  fill_ints(w.moved, b, 0); fill_ints(w.bent, b, 0); fill_ints(w.turns, b, 0)
  let r = new_bytes(65536)
  for i in 0..1024 { try {
    let o = 64 * i
    write_f32(r, o, 1.0); write_f32(r, o + 16, 1.0); write_f32(r, o + 32, 1.0)
    write_f32(r, o + 48, 1.0); write_f32(r, o + 52, 1.0); write_f32(r, o + 56, 1.0)
  } else { } }
  push(w.rows, r)
  if len(w.sx) > 0 { room_for_sizes(w) }
  if len(w.hidden) > 0 { fill_ints(w.hidden, n, 0) }
  if len(w.parent) > 0 { room_for_groups(w) }
}
fn room_for_turns(w: World) { let n = len(w.px); fill(w.tx, n, 0.0); fill(w.ty, n, 0.0); fill(w.tz, n, 0.0) }
fn room_for_sizes(w: World) { let n = len(w.px); fill(w.sx, n, 1.0); fill(w.sy, n, 1.0); fill(w.sz, n, 1.0) }
fn room_for_groups(w: World) {
  let n = len(w.px)
  fill_ints(w.parent, n, -1); fill_ints(w.up, n, 0)
  fill(w.wx, n, 0.0); fill(w.wy, n, 0.0); fill(w.wz, n, 0.0); fill(w.wr, n, 0.0)
}

# Nothing to see by itself: what's put in it moves, turns and grows with it.
fn group(w: World) -> int { thing(w, -1, nothing()) }

# A thing with a shape and a paint. Many things may share both, and should: they're drawn in one go.
fn mesh(w: World, shape: int, paint: int) -> int
  requires is_shape(w, shape)
  requires paint >= 0 && paint < len(w.paints) / 16
{
  let k = kind_of(w, shape, paint)
  try { w.many[k] += 1 } else { }
  thing(w, k, at(w.far, k))
}

fn kind_of(w: World, shape: int, paint: int) -> int {
  let last = w.first[paint] or -1
  var k = last
  while k >= 0 { if (w.kinds[2 * k] or 0) == shape { return k }; k = w.next[k] or -1 }
  let n = len(w.kinds) / 2
  push(w.kinds, shape); push(w.kinds, paint); push(w.next, last); push(w.many, 0)
  push(w.far, length(ball_at(w, shape)) + at(w.balls, 4 * shape + 3))
  try { w.first[paint] = n } else { }
  n
}
fn ball_at(w: World, shape: int) -> V3 { point_at(w.balls, 4 * shape) }

# Another shape or paint for a mesh.
fn reshape(w: World, id: int, shape: int) requires is_thing(w, id) && is_shape(w, shape) {
  let k = w.kind[id] or 0
  if k >= 0 { become(w, id, k, kind_of(w, shape, w.kinds[2 * k + 1] or 0)) }
}
fn repaint(w: World, id: int, paint: int) requires is_thing(w, id) && paint >= 0 && paint < len(w.paints) / 16 {
  let k = w.kind[id] or 0
  if k >= 0 { become(w, id, k, kind_of(w, w.kinds[2 * k] or 0, paint)) }
}
fn become(w: World, id: int, was: int, k: int) {
  try { w.kind[id] = k; w.many[was] -= 1; w.many[k] += 1; w.reach[id] = reach_of(w, id); w.moved[id >> 6] = 1 } else { }
}
# How far from its place a thing's corners can be, in its group.
fn reach_of(w: World, id: int) -> float {
  let k = w.kind[id] or -1
  if k < 0 || (w.hidden[id] or 0) != 0 { nothing() } else { at(w.far, k) * largest(size_of(w, id)) }
}
fn largest(s: V3) -> float { max(abs(s.x), max(abs(s.y), abs(s.z))) }
fn size_of(w: World, id: int) -> V3 { if len(w.sx) == 0 { v3(1.0, 1.0, 1.0) } else { v3(at(w.sx, id), at(w.sy, id), at(w.sz, id)) } }

# Puts a thing in a group (or another thing). -1 takes it out again.
fn put(w: World, into: int, id: int)
  requires is_thing(w, id)
  requires into == -1 || is_thing(w, into)
  requires !is_in(w, into, id)          # nothing can be in itself
{
  if len(w.parent) == 0 { room_for_groups(w) }
  try { w.parent[id] = into; w.flags[0] = 1 } else { }
}

# Is `id` the thing `group`, or somewhere in it?
fn is_in(w: World, id: int, group: int) -> bool <pure> {
  var i = id
  for n in 0..len(w.kind) + 1 {
    if i == group { return true }
    if i < 0 { return false }
    i = w.parent[i] or -1
  }
  false
}

fn place(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) {
  try { w.px[id] = x; w.py[id] = y; w.pz[id] = z; w.moved[id >> 6] = 1 } else { }
}
fn move(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) {
  try { w.px[id] += x; w.py[id] += y; w.pz[id] += z; w.moved[id >> 6] = 1 } else { }
}
fn size(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) {
  if len(w.sx) == 0 { room_for_sizes(w) }
  try { w.sx[id] = x; w.sy[id] = y; w.sz[id] = z; w.reach[id] = reach_of(w, id); w.bent[id >> 6] = 1 } else { }
}
# Turns a thing to these angles round x, y and z.
fn turn(w: World, id: int, x: float, y: float, z: float) requires is_thing(w, id) {
  let b = id >> 6
  if (w.turns[b] or 0) != 1 { turning(w, id, x, y, z) }
  else { try { w.tx[id] = x; w.ty[id] = y; w.tz[id] = z; w.bent[b] = 1 } else { } }
}
fn turning(w: World, id: int, x: float, y: float, z: float) {
  let b = id >> 6
  if (w.turns[b] or 0) == 2 { turn_to(w, id, turn_of(x, y, z)); return }
  room_for_turns(w)
  try { w.turns[b] = 1; w.tx[id] = x; w.ty[id] = y; w.tz[id] = z; w.bent[b] = 1 } else { }
}
# Turns it on by an angle, round an axis of its own.
fn spin(w: World, id: int, axis: V3, angle: float) requires is_thing(w, id) { turn_to(w, id, both_turns(get_turn(w, id), turn_round(axis, angle))) }
fn set_turn(w: World, id: int, q: Turn) requires is_thing(w, id) { turn_to(w, id, q) }
fn turn_to(w: World, id: int, q: Turn) {
  let b = id >> 6
  if (w.turns[b] or 0) != 2 { four_numbers(w, b) }
  try { w.tx[id] = q.x; w.ty[id] = q.y; w.tz[id] = q.z; w.tw[id] = q.w; w.bent[b] = 1 } else { }
}
# From now on, these 64 things have four numbers each in place of three angles.
fn four_numbers(w: World, b: int) {
  room_for_turns(w); fill(w.tw, len(w.px), 1.0)
  for i in 64 * b..64 * b + 64 { let q = get_turn(w, i); try { w.tx[i] = q.x; w.ty[i] = q.y; w.tz[i] = q.z; w.tw[i] = q.w } else { } }
  try { w.turns[b] = 2 } else { }
}
fn get_turn(w: World, id: int) -> Turn {
  let how = w.turns[id >> 6] or 0
  if how == 0 { no_turn() } else if how == 1 { turn_of(at(w.tx, id), at(w.ty, id), at(w.tz, id)) } else { Turn { x: at(w.tx, id), y: at(w.ty, id), z: at(w.tz, id), w: at(w.tw, id) } }
}
# Its place in its group.
fn place_of(w: World, id: int) -> V3 requires is_thing(w, id) { v3(at(w.px, id), at(w.py, id), at(w.pz, id)) }
# Its place in the world.
fn where(w: World, id: int) -> V3 requires is_thing(w, id) { let f = frame_of(w, id); f.p }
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
fn show(w: World, id: int, on: bool) requires is_thing(w, id) {
  if len(w.hidden) == 0 { if on { return }; fill_ints(w.hidden, len(w.px), 0) }
  try { w.hidden[id] = if on { 0 } else { 1 }; w.reach[id] = reach_of(w, id); w.moved[id >> 6] = 1 } else { }
}
# A colour for this thing alone: its paint's colour is multiplied by it. Things with different tints are still drawn in one go.
fn tint(w: World, id: int, color: int) requires is_thing(w, id) {
  let c = color_of(color)
  try { let r = w.rows[id >> 10]; let o = 64 * (id & 1023) + 48; write_f32(r, o, c.x); write_f32(r, o + 4, c.y); write_f32(r, o + 8, c.z) } else { }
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
# The same corners, in the same order, as three.js makes. Both kinds of rows are written just as the graphics card gets them:
# for a corner 32 bytes (its place, the way out of the surface there, its place in a picture), and 4 for each corner of a triangle or end of a line: which one it is.

# Corner i of a shape: at p, where n points out.
fn corner(b: bytes, i: int, p: V3, n: V3, u: float, v: float) {
  try {
    let q = 32 * i
    write_f32(b, q, p.x); write_f32(b, q + 4, p.y); write_f32(b, q + 8, p.z); write_f32(b, q + 12, n.x); write_f32(b, q + 16, n.y); write_f32(b, q + 20, n.z); write_f32(b, q + 24, u); write_f32(b, q + 28, v)
  } else { }
}
# Triangle i.
fn tri(t: bytes, i: int, a: int, b: int, c: int) { try { let q = 12 * i; write_i32(t, q, a); write_i32(t, q + 4, b); write_i32(t, q + 8, c) } else { } }
# Two of them, a square: triangles 2 * i and 2 * i + 1.
fn square(t: bytes, i: int, a: int, b: int, c: int, d: int, e: int, f: int) {
  try { let q = 24 * i; write_i32(t, q, a); write_i32(t, q + 4, b); write_i32(t, q + 8, c); write_i32(t, q + 12, d); write_i32(t, q + 16, e); write_i32(t, q + 20, f) } else { }
}
# How many corners all shapes have so far. The next shape counts its own from there on.
fn corners(w: World) -> int { let k = len(w.verts) - 1; if k < 0 { 0 } else { (w.shapes[4 * k + 3] or 0) + len(w.verts[k] or new_bytes(0)) / 32 } }

# A shape of these corners, with these triangles or lines.
fn shape(w: World, v: bytes, t: bytes, lines: int) -> int {
  let k = len(w.verts)
  let from = if k == 0 { 0 } else { (w.shapes[4 * k - 4] or 0) + (w.shapes[4 * k - 3] or 0) }
  let first = corners(w)
  push(w.shapes, from); push(w.shapes, len(t) / 4); push(w.shapes, lines); push(w.shapes, first)
  push(w.verts, v)
  push(w.tris, t)
  push(w.faces, [])
  ball(w.balls, v, len(v) / 32)
  k
}
fn is_shape(w: World, s: int) -> bool <pure> { s >= 0 && s < len(w.verts) }
# A ball round n corners: its middle and how large it is.
fn ball(balls: [float], v: bytes, n: int) {
  var ax = 1.0 / 0.0; var ay = ax; var az = ax
  var bx = -ax; var by = bx; var bz = bx
  for i in 0..n {
    let x = read_f32(v, 32 * i) or 0.0
    let y = read_f32(v, 32 * i + 4) or 0.0
    let z = read_f32(v, 32 * i + 8) or 0.0
    ax = min(ax, x); ay = min(ay, y); az = min(az, z)
    bx = max(bx, x); by = max(by, y); bz = max(bz, z)
  }
  let c = if n == 0 { v3(0.0, 0.0, 0.0) } else { v3((ax + bx) * 0.5, (ay + by) * 0.5, (az + bz) * 0.5) }
  let cx = c.x; let cy = c.y; let cz = c.z
  var far = 0.0
  for i in 0..n {
    let x = (read_f32(v, 32 * i) or 0.0) - cx
    let y = (read_f32(v, 32 * i + 4) or 0.0) - cy
    let z = (read_f32(v, 32 * i + 8) or 0.0) - cz
    far = max(far, x * x + y * y + z * z)
  }
  push(balls, cx); push(balls, cy); push(balls, cz); push(balls, root(far))
}

# Squares between rows of corners: `across` squares in each of `up` rows, whose corners begin at `first`. The first one is number `from`.
fn sheet(t: bytes, from: int, first: int, across: int, up: int) {
  let row = across + 1
  for y in 0..up {
    let s = from + across * y
    let f = first + row * y
    for x in 0..across { let a = f + x; square(t, s + x, a, a + row, a + 1, a + row, a + row + 1, a + 1) }
  }
}
# The cosines and sines of n + 1 places round a circle: c, s, c, s, ...
fn all_round(n: int) -> [float] {
  let out = array(2 * n + 2, 0.0)
  for i in 0..n + 1 { let a = float(i) / float(n) * pi() * 2.0; try { out[2 * i] = cos(a); out[2 * i + 1] = sin(a) } else { } }
  out
}
fn sign(x: float) -> float { if x > 0.0 { 1.0 } else if x < 0.0 { -1.0 } else { 0.0 } }

fn box(w: World, wide: float, high: float, deep: float) -> int { box_of(w, wide, high, deep, 1, 1, 1) }
# With so many squares along each side.
fn box_of(w: World, wide: float, high: float, deep: float, nx: int, ny: int, nz: int) -> int {
  let first = corners(w)
  let x = at_least(nx, 1)
  let y = at_least(ny, 1)
  let z = at_least(nz, 1)
  let a = (z + 1) * (y + 1)
  let b = (x + 1) * (z + 1)
  let c = (x + 1) * (y + 1)
  let v = new_bytes(64 * (a + b + c))
  let t = new_bytes(48 * (z * y + x * z + x * y))
  side(v, t, first, 0, 0, v3(0.0, 0.0, -1.0), v3(0.0, -1.0, 0.0), v3(1.0, 0.0, 0.0), deep, high, wide, z, y)
  side(v, t, first, a, z * y, v3(0.0, 0.0, 1.0), v3(0.0, -1.0, 0.0), v3(-1.0, 0.0, 0.0), deep, high, wide, z, y)
  let k = 2 * z * y
  side(v, t, first, 2 * a, k, v3(1.0, 0.0, 0.0), v3(0.0, 0.0, 1.0), v3(0.0, 1.0, 0.0), wide, deep, high, x, z)
  side(v, t, first, 2 * a + b, k + x * z, v3(1.0, 0.0, 0.0), v3(0.0, 0.0, -1.0), v3(0.0, -1.0, 0.0), wide, deep, high, x, z)
  side(v, t, first, 2 * (a + b), k + 2 * x * z, v3(1.0, 0.0, 0.0), v3(0.0, -1.0, 0.0), v3(0.0, 0.0, 1.0), wide, high, deep, x, y)
  side(v, t, first, 2 * (a + b) + c, k + 2 * x * z + x * y, v3(-1.0, 0.0, 0.0), v3(0.0, -1.0, 0.0), v3(0.0, 0.0, -1.0), wide, high, deep, x, y)
  shape(w, v, t, 0)
}
# One side: u and v point along it, n out of it. Its corners begin at number `at`, its squares at number `from`.
fn side(b: bytes, t: bytes, first: int, at: int, from: int, u: V3, v: V3, n: V3, wide: float, high: float, deep: float, nu: int, nv: int) {
  for j in 0..nv + 1 {
    let m = add(scale(v, float(j) * (high / float(nv)) - high / 2.0), scale(n, deep / 2.0))
    let k = at + (nu + 1) * j
    for i in 0..nu + 1 { corner(b, k + i, add(scale(u, float(i) * (wide / float(nu)) - wide / 2.0), m), n, float(i) / float(nu), 1.0 - float(j) / float(nv)) }
  }
  sheet(t, from, first + at, nu, nv)
}

# Upright, facing +z. For a floor: three.turn(w, id, -three.pi() / 2.0, 0.0, 0.0)
fn plane(w: World, wide: float, high: float, nx: int, ny: int) -> int {
  let x = at_least(nx, 1)
  let y = at_least(ny, 1)
  let v = new_bytes(32 * (x + 1) * (y + 1))
  let t = new_bytes(24 * x * y)
  side(v, t, corners(w), 0, 0, v3(1.0, 0.0, 0.0), v3(0.0, -1.0, 0.0), v3(0.0, 0.0, 1.0), wide, high, 0.0, x, y)
  shape(w, v, t, 0)
}

fn sphere(w: World, radius: float, around: int, up: int) -> int {
  let first = corners(w)
  let n = at_least(around, 3)
  let m = at_least(up, 2)
  let row = n + 1
  let v = new_bytes(32 * row * (m + 1))
  let t = new_bytes(24 * n * (m - 1))
  let ring = all_round(n)
  let out = sign(radius)
  for j in 0..m + 1 {
    let y = cos(float(j) / float(m) * pi())
    let r = root(1.0 - y * y)
    let shift = if j == 0 { 0.5 / float(n) } else if j == m { -0.5 / float(n) } else { 0.0 }
    let up = 1.0 - float(j) / float(m)
    let k = row * j
    for i in 0..row {
      let p = v3(-r * (ring[2 * i] or 0.0), y, r * (ring[2 * i + 1] or 0.0))
      corner(v, k + i, scale(p, radius), scale(p, out), float(i) / float(n) + shift, up)
    }
  }
  # one triangle for each square at the poles, two everywhere else
  for i in 0..n { let a = first + i; tri(t, i, a, a + row, a + row + 1) }
  let last = first + row * (m - 1)
  for i in 0..n { let a = last + i; tri(t, n * (2 * m - 3) + i, a + 1, a, a + row + 1) }
  for j in 1..m - 1 {
    let f = first + row * j
    let k = 12 * n * (2 * j - 1)
    for i in 0..n {
      let a = f + i
      try { let q = k + 24 * i; write_i32(t, q, a + 1); write_i32(t, q + 4, a); write_i32(t, q + 8, a + row + 1); write_i32(t, q + 12, a); write_i32(t, q + 16, a + row); write_i32(t, q + 20, a + row + 1) } else { }
    }
  }
  shape(w, v, t, 0)
}

fn circle(w: World, radius: float, parts: int) -> int {
  let first = corners(w)
  let n = at_least(parts, 3)
  let v = new_bytes(32 * (n + 2))
  let t = new_bytes(12 * n)
  let z = v3(0.0, 0.0, 1.0)
  corner(v, 0, v3(0.0, 0.0, 0.0), z, 0.5, 0.5)
  for i in 0..n + 1 {
    let a = float(i) / float(n) * (pi() * 2.0)
    let x = radius * cos(a)
    let y = radius * sin(a)
    corner(v, i + 1, v3(x, y, 0.0), z, (over(x, radius) + 1.0) / 2.0, (over(y, radius) + 1.0) / 2.0)
  }
  for i in 0..n { tri(t, i, first + i + 1, first + i + 2, first) }
  shape(w, v, t, 0)
}

# A flat ring.
fn ring(w: World, inner: float, outer: float, parts: int, rows: int) -> int {
  let n = at_least(parts, 3)
  let m = at_least(rows, 1)
  let v = new_bytes(32 * (n + 1) * (m + 1))
  let t = new_bytes(24 * n * m)
  var r = inner
  for j in 0..m + 1 {
    for i in 0..n + 1 {
      let a = float(i) / float(n) * (pi() * 2.0)
      let x = r * cos(a)
      let y = r * sin(a)
      corner(v, (n + 1) * j + i, v3(x, y, 0.0), v3(0.0, 0.0, 1.0), (over(x, outer) + 1.0) / 2.0, (over(y, outer) + 1.0) / 2.0)
    }
    r += (outer - inner) / float(m)
  }
  sheet(t, 0, corners(w), n, m)
  shape(w, v, t, 0)
}

fn cone(w: World, radius: float, high: float, around: int) -> int { cylinder(w, 0.0, radius, high, around, 1) }

fn cylinder(w: World, top: float, bottom: float, high: float, around: int, up: int) -> int {
  let first = corners(w)
  let n = at_least(around, 3)
  let m = at_least(up, 1)
  let above = if top > 0.0 { 1 } else { 0 }          # is there a lid, and so two triangles for each square next to it?
  let below = if bottom > 0.0 { 1 } else { 0 }
  let body = (n + 1) * (m + 1)
  let sides = n * (2 * m - 2 + above + below)
  let v = new_bytes(32 * (body + (2 * n + 1) * (above + below)))
  let t = new_bytes(12 * (sides + n * (above + below)))
  let slope = over(bottom - top, high)
  let long = root(1.0 + slope * slope)
  for j in 0..m + 1 {
    let down = float(j) / float(m)
    let r = down * (bottom - top) + top
    let y = -down * high + high / 2.0
    for i in 0..n + 1 {
      let u = float(i) / float(n)
      let s = sin(u * (pi() * 2.0))
      let c = cos(u * (pi() * 2.0))
      corner(v, (n + 1) * j + i, v3(r * s, y, r * c), v3(s / long, slope / long, c / long), u, 1.0 - down)
    }
  }
  var k = 0
  for i in 0..n { for j in 0..m {
    let a = first + i + (n + 1) * j
    let b = a + n + 1
    if top > 0.0 || j != 0 { tri(t, k, a, b, a + 1); k += 1 }
    if bottom > 0.0 || j != m - 1 { tri(t, k, b, b + 1, a + 1); k += 1 }
  } }
  if top > 0.0 { lid(v, t, first, body, sides, top, high / 2.0, 1.0, n) }
  if bottom > 0.0 { lid(v, t, first, body + (2 * n + 1) * above, sides + n * above, bottom, high / 2.0, -1.0, n) }
  shape(w, v, t, 0)
}
fn lid(b: bytes, t: bytes, first: int, at: int, from: int, r: float, high: float, up: float, n: int) {
  let out = v3(0.0, up, 0.0)
  for i in 0..n { corner(b, at + i, v3(0.0, high * up, 0.0), out, 0.5, 0.5) }
  for i in 0..n + 1 {
    let a = float(i) / float(n) * (pi() * 2.0)
    corner(b, at + n + i, v3(r * sin(a), high * up, r * cos(a)), out, cos(a) * 0.5 + 0.5, sin(a) * 0.5 * up + 0.5)
  }
  let e = first + at + n
  for i in 0..n { if up > 0.0 { tri(t, from + i, e + i, e + i + 1, first + at + i) } else { tri(t, from + i, e + i + 1, e + i, first + at + i) } }
}

# A cylinder with round ends; `high` is the straight part.
fn capsule(w: World, radius: float, high: float, cap: int, around: int) -> int {
  let first = corners(w)
  let h = max(0.0, high)
  let c = at_least(cap, 1)
  let n = at_least(around, 3)
  let row = n + 1
  let v = new_bytes(32 * row * (2 * c + 2))
  let t = new_bytes(24 * n * (2 * c + 1))
  let arc = pi() / 2.0 * radius
  let ring = all_round(n)
  let out = sign(radius)
  for j in 0..2 * c + 2 {
    let low = j <= c
    let part = if low { float(j) / float(c) } else { float(j - c - 1) / float(c) }
    let a = part * pi() / 2.0
    let r = if low { sin(a) } else { cos(a) }
    let y = if low { -cos(a) } else { sin(a) }
    let middle = if low { -h / 2.0 } else { h / 2.0 }
    let up = max(0.0, min(1.0, over(if low { part * arc } else { arc + h + part * arc }, 2.0 * arc + h)))
    let shift = if j == 0 { -0.5 / float(n) } else if j == 2 * c + 1 { 0.5 / float(n) } else { 0.0 }
    for i in 0..row {
      let p = v3(-r * (ring[2 * i] or 0.0), y, r * (ring[2 * i + 1] or 0.0))
      corner(v, row * j + i, v3(p.x * radius, middle + p.y * radius, p.z * radius), scale(p, out), float(i) / float(n) + shift, up)
    }
  }
  for j in 0..2 * c + 1 { for i in 0..n { let a = first + i + row * j; square(t, n * j + i, a, a + 1, a + row, a + 1, a + row + 1, a + row) } }
  shape(w, v, t, 0)
}

# A ring as thick as `tube`: `around` parts round the tube, `along` parts along it.
fn torus(w: World, radius: float, tube: float, around: int, along: int) -> int {
  let first = corners(w)
  let m = at_least(around, 3)
  let n = at_least(along, 3)
  let row = n + 1
  let v = new_bytes(32 * row * (m + 1))
  let t = new_bytes(24 * n * m)
  let ring = all_round(n)
  let out = sign(tube)
  for j in 0..m + 1 {
    let a = float(j) / float(m) * (pi() * 2.0)
    let s = sin(a)
    let c = cos(a)
    let up = float(j) / float(m)
    for i in 0..row {
      let x = ring[2 * i] or 0.0
      let y = ring[2 * i + 1] or 0.0
      let r = radius + tube * c
      corner(v, row * j + i, v3(r * x, r * y, tube * s), v3(c * x * out, c * y * out, s * out), float(i) / float(n), up)
    }
  }
  for j in 0..m { for i in 0..n { let b = first + i + row * j; let a = b + row; square(t, n * j + i, a, b, a + 1, b, b + 1, a + 1) } }
  shape(w, v, t, 0)
}

# A tube tied in a knot: it winds p times round the middle and q times through it.
fn torus_knot(w: World, radius: float, tube: float, along: int, around: int, p: int, q: int) -> int {
  let n = at_least(along, 3)
  let m = at_least(around, 3)
  let row = m + 1
  let v = new_bytes(32 * row * (n + 1))
  let t = new_bytes(24 * n * m)
  let k = over(float(q), float(p))
  let ring = all_round(m)
  let out = sign(tube)
  for i in 0..n + 1 {
    let u = float(i) / float(n) * float(p) * pi() * 2.0
    let here = knot(u, k, radius)
    let there = knot(u + 0.01, k, radius)
    let ahead = sub(there, here)
    let b = cross(ahead, add(there, here))
    let nb = unit(b)
    let nn = unit(cross(b, ahead))
    let far = float(i) / float(n)
    let at = row * i
    for j in 0..row {
      let d = add(scale(nn, -(ring[2 * j] or 0.0)), scale(nb, ring[2 * j + 1] or 0.0))
      corner(v, at + j, add(here, scale(d, tube)), scale(d, out), far, float(j) / float(m))
    }
  }
  sheet(t, 0, corners(w), m, n)
  shape(w, v, t, 0)
}
fn knot(u: float, k: float, radius: float) -> V3 {
  let c = 2.0 + cos(k * u)
  v3(radius * c * 0.5 * cos(u), radius * c * sin(u) * 0.5, radius * sin(k * u) * 0.5)
}

# Turns a line round the y axis, as on a potter's wheel. points: x, y, x, y, ... from the bottom up.
fn lathe(w: World, points: [float], around: int) -> int requires len(points) >= 4 && len(points) % 2 == 0 {
  let first = corners(w)
  let n = at_least(around, 3)
  let m = len(points) / 2
  let v = new_bytes(32 * m * (n + 1))
  let t = new_bytes(24 * n * (m - 1))
  let out: [float] = []
  var was = v3(0.0, 0.0, 0.0)
  for j in 0..m {
    let now = if j < m - 1 { v3(at(points, 2 * j + 3) - at(points, 2 * j + 1), at(points, 2 * j) - at(points, 2 * j + 2), 0.0) } else { v3(0.0, 0.0, 0.0) }
    let d = unit(add(now, was))
    push(out, d.x); push(out, d.y)
    was = now
  }
  let ring = all_round(n)
  for i in 0..n + 1 {
    let c = at(ring, 2 * i)
    let s = at(ring, 2 * i + 1)
    let u = float(i) / float(n)
    for j in 0..m {
      let x = points[2 * j] or 0.0
      let y = out[2 * j] or 0.0
      corner(v, m * i + j, v3(x * s, points[2 * j + 1] or 0.0, x * c), v3(y * s, out[2 * j + 1] or 0.0, y * c), u, float(j) / float(m - 1))
    }
  }
  for i in 0..n { for j in 0..m - 1 { let a = first + j + i * m; square(t, (m - 1) * i + j, a, a + m, a + 1, a + m + 1, a + 1, a + m) } }
  shape(w, v, t, 0)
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
  let cols = at_least(detail, 0) + 1
  let many = len(sides) / 3 * cols * cols
  let v = new_bytes(96 * many)
  let t = new_bytes(12 * many)
  var n = 0
  for f in 0..len(sides) / 3 {
    let a = point(points, sides[3 * f] or 0)
    let b = point(points, sides[3 * f + 1] or 0)
    let c = point(points, sides[3 * f + 2] or 0)
    for i in 0..cols { for j in 0..2 * (cols - i) - 1 {
      let k = j / 2
      if j % 2 == 0 { flat_side(v, n, part(a, b, c, i, k + 1, cols), part(a, b, c, i + 1, k, cols), part(a, b, c, i, k, cols), radius, detail > 0) }
      else { flat_side(v, n, part(a, b, c, i, k + 1, cols), part(a, b, c, i + 1, k + 1, cols), part(a, b, c, i + 1, k, cols), radius, detail > 0) }
      tri(t, n / 3, first + n, first + n + 1, first + n + 2)
      n += 3
    } }
  }
  shape(w, v, t, 0)
}
fn point(points: [float], i: int) -> V3 { v3(at(points, 3 * i), at(points, 3 * i + 1), at(points, 3 * i + 2)) }
fn part(a: V3, b: V3, c: V3, i: int, j: int, cols: int) -> V3 {
  let t = float(i) / float(cols)
  if i == cols { mix(a, c, t) } else { mix(mix(a, c, t), mix(b, c, t), float(j) / float(cols - i)) }
}
fn round_y(p: V3) -> float { atan2(p.z, -p.x) }
fn flat_side(v: bytes, i: int, p: V3, q: V3, r: V3, radius: float, smooth: bool) {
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
  corner(v, i, a, if smooth { unit(a) } else { n }, ua, upward(a))
  corner(v, i + 1, b, if smooth { unit(b) } else { n }, ub, upward(b))
  corner(v, i + 2, c, if smooth { unit(c) } else { n }, uc, upward(c))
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
  let n = len(points) / 3
  let v = new_bytes(32 * n)
  let t = new_bytes(4 * len(sides))
  let ns = array(3 * n, 0.0)
  for f in 0..len(sides) / 3 {
    let ia = sides[3 * f] or 0
    let ib = sides[3 * f + 1] or 0
    let ic = sides[3 * f + 2] or 0
    let b = point(points, ib)
    let d = cross(sub(point(points, ic), b), sub(point(points, ia), b))
    for i in [ia, ib, ic] { put_at(ns, 3 * i, at(ns, 3 * i) + d.x); put_at(ns, 3 * i + 1, at(ns, 3 * i + 1) + d.y); put_at(ns, 3 * i + 2, at(ns, 3 * i + 2) + d.z) }
    tri(t, f, first + ia, first + ib, first + ic)
  }
  for i in 0..n { corner(v, i, point(points, i), unit(point(ns, i)), 0.0, 0.0) }
  shape(w, v, t, 0)
}
fn in_range(xs: [int], n: int) -> bool <pure> { for x in xs { if x < 0 || x >= n { return false } }; true }

# Lines from place to place, two and two: x, y, z, x, y, z, ... Give them an unlit paint.
fn lines(w: World, points: [float]) -> int requires len(points) % 6 == 0 {
  let first = corners(w)
  let n = len(points) / 3
  let v = new_bytes(32 * n)
  let t = new_bytes(4 * n)
  for i in 0..n { corner(v, i, point(points, i), v3(0.0, 1.0, 0.0), 0.0, 0.0); try { write_i32(t, 4 * i, first + i) } else { } }
  shape(w, v, t, 1)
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

struct Frame { a: V3, b: V3, c: V3, p: V3 }      # where a thing's own x, y and z point to (and how long one of them is), and its place

fn own_frame(w: World, id: int) -> Frame {
  let q = get_turn(w, id)
  let s = size_of(w, id)
  Frame {
    a: scale(v3(1.0 - 2.0 * (q.y * q.y + q.z * q.z), 2.0 * (q.x * q.y + q.w * q.z), 2.0 * (q.x * q.z - q.w * q.y)), s.x),
    b: scale(v3(2.0 * (q.x * q.y - q.w * q.z), 1.0 - 2.0 * (q.x * q.x + q.z * q.z), 2.0 * (q.y * q.z + q.w * q.x)), s.y),
    c: scale(v3(2.0 * (q.x * q.z + q.w * q.y), 2.0 * (q.y * q.z - q.w * q.x), 1.0 - 2.0 * (q.x * q.x + q.y * q.y)), s.z),
    p: point_of(w, id) }
}
fn point_of(w: World, id: int) -> V3 { v3(at(w.px, id), at(w.py, id), at(w.pz, id)) }
fn along(f: Frame, v: V3) -> V3 { add(add(scale(f.a, v.x), scale(f.b, v.y)), scale(f.c, v.z)) }
# What's g inside of f, as seen from outside.
fn inside(f: Frame, g: Frame) -> Frame { Frame { a: along(f, g.a), b: along(f, g.b), c: along(f, g.c), p: add(along(f, g.p), f.p) } }
# In the world.
fn frame_of(w: World, id: int) -> Frame {
  var f = own_frame(w, id)
  var up = w.parent[id] or -1
  while up >= 0 { f = inside(own_frame(w, up), f); up = w.parent[up] or -1 }
  f
}
# 12 numbers: where its x, y and z point to, and its place, all in the world.
fn matrix_of(w: World, id: int) -> [float] requires is_thing(w, id) {
  let f = frame_of(w, id)
  [f.a.x, f.a.y, f.a.z, f.b.x, f.b.y, f.b.z, f.c.x, f.c.y, f.c.z, f.p.x, f.p.y, f.p.z]
}

# Brings the rows of everything that has changed up to date, and for things in groups their places in the world.
fn settle(w: World) {
  let n = len(w.kind)
  if len(w.parent) == 0 {
    var a = 0
    while a < n { let m = min(1024, n - a); stretch(w, a, m, 0); a += m }
  } else {
    if (w.flags[0] or 0) != 0 || (w.flags[1] or 0) != n { arrange(w) }
    frames(w)
    for i in 0..len(w.parts) / 3 { stretch(w, w.parts[3 * i] or 0, w.parts[3 * i + 1] or 0, w.parts[3 * i + 2] or 0) }
  }
  for b in 0..len(w.moved) { try { w.moved[b] = 0; w.bent[b] = 0 } else { } }
}

# Works out who holds whom: the things that hold others, the outermost first, and which things next to each other are in the same one.
fn arrange(w: World) {
  let n = len(w.kind)
  let holds = array(n, 0)
  for i in 0..n { let up = w.parent[i] or -1; if up >= 0 { try { holds[up] = 1 } else { } } }
  let deep = array(n, -1)
  let trail: [int] = []
  var most = -1
  for i in 0..n { if (holds[i] or 0) != 0 {
    var j = i
    while j >= 0 && (deep[j] or 0) < 0 { push(trail, j); j = w.parent[j] or -1 }
    var d = if j < 0 { -1 } else { deep[j] or 0 }
    while len(trail) > 0 { d += 1; let k = pop(trail) or 0; try { deep[k] = d } else { } }
    most = max(most, d)
  } }
  let starts = array(most + 2, 0)
  try { starts[0] = 1 } else { }           # (number 0 is the world itself)
  for i in 0..n { let d = deep[i] or -1; if d >= 0 { try { starts[d + 1] += 1 } else { } } }
  for d in 0..most + 1 { try { starts[d + 1] += starts[d] } else { } }
  let many = starts[most + 1] or 1
  empty(w.holders); fill_ints(w.holders, many, -1)
  fill_ints(w.stirred, many, 1); fill(w.hold, 16 * many, 0.0)
  for i in 0..n { let d = deep[i] or -1; if d >= 0 { try { let q = starts[d]; w.holders[q] = i; holds[i] = q; starts[d] = q + 1 } else { } } }
  for x in [0, 4, 8, 12] { put_at(w.hold, x, 1.0) }
  empty(w.parts)
  var i = 0
  while i < n {
    let h = holder(w, holds, i)
    let stop = min(n, (i | 1023) + 1)
    var e = i
    while e < stop && holder(w, holds, e) == h { try { w.up[e] = holds[w.parent[e]] or 0; w.wr[e] = nothing() } else { }; e += 1 }
    if h >= 0 { push(w.parts, i); push(w.parts, e - i); push(w.parts, h) }
    i = max(e, i + 1)
  }
  try { w.flags[0] = 0; w.flags[1] = n; w.flags[2] = 1 } else { }
}
# Who holds it, as a number in `holders`; -1 for a group, which there's nothing to see of.
fn holder(w: World, holds: [int], i: int) -> int { if (w.kind[i] or 0) < 0 { -1 } else { holds[w.parent[i] or -1] or 0 } }
fn empty(xs: [int]) { try { while len(xs) > 0 { let x = pop(xs) } } else { } }

# Where the things are that hold others: 16 numbers each. How it's turned, its place, how much larger than its corners say something in it can be,
# and what's to be added to how far that reaches (hidden: less than nothing).
fn frames(w: World) {
  let h = w.hold
  let all = (w.flags[2] or 0) != 0
  try { w.stirred[0] = w.flags[2]; w.flags[2] = 0 } else { }
  for q in 1..len(w.holders) {
    let id = w.holders[q] or 0
    let b = id >> 6
    let up = w.up[id] or 0
    let new = all || (w.moved[b] or 0) != 0 || (w.bent[b] or 0) != 0 || (w.stirred[up] or 0) != 0
    if new {
      let o = 16 * up
      let f = inside(Frame { a: point_at(h, o), b: point_at(h, o + 3), c: point_at(h, o + 6), p: point_at(h, o + 9) }, own_frame(w, id))
      let t = 16 * q
      set3(h, t, f.a); set3(h, t + 3, f.b); set3(h, t + 6, f.c); set3(h, t + 9, f.p)
      put_at(h, t + 12, at(h, o + 12) * largest(size_of(w, id)))
      put_at(h, t + 13, if (w.hidden[id] or 0) != 0 { nothing() } else { at(h, o + 13) })
    }
    try { w.stirred[q] = if new { 1 } else { 0 } } else { }
  }
}

# Things next to each other, all in the same 1024 and held by the same one. What has to be done is the same for up to 64 of them.
fn stretch(w: World, a: int, n: int, h: int) {
  let stir = (w.stirred[h] or 0) != 0
  let last = (a + n - 1) >> 6
  var b = a >> 6
  while b <= last {
    let what = todo(w, b, stir)
    var e = b + 1
    while e <= last && todo(w, e, stir) == what { e += 1 }
    if what != 0 {
      let from = max(a, 64 * b)
      let m = min(a + n, 64 * e) - from
      if h == 0 { free_rows(w, what, from, m) } else { held_rows(w, from, m, h) }
    }
    b = e
  }
}
# 0 nothing, 1 only their places have changed, 2 everything, and none of them is turned, 3 by angles, 4 by four numbers
fn todo(w: World, b: int, stir: bool) -> int {
  if (w.bent[b] or 0) == 0 && !stir { return w.moved[b] or 0 }
  2 + (w.turns[b] or 0)
}
fn free_rows(w: World, what: int, a: int, n: int) {
  let o = a & 1023
  let sized = len(w.sx) > 0
  let s = if sized { a } else { 0 }
  let sx = if sized { w.sx } else { w.ones }
  let sy = if sized { w.sy } else { w.ones }
  let sz = if sized { w.sz } else { w.ones }
  if let r = w.rows[a >> 10] {
    if what == 1 { row_places(r, w.px, w.py, w.pz, a, o, n) }
    else if what == 4 { row_numbers(r, w.px, w.py, w.pz, w.tx, w.ty, w.tz, w.tw, sx, sy, sz, a, s, o, n) }
    else if what == 3 { row_angles(r, w.px, w.py, w.pz, w.tx, w.ty, w.tz, sx, sy, sz, a, s, o, n) }
    else { row_sizes(r, w.px, w.py, w.pz, sx, sy, sz, a, s, o, n) }
  }
  if len(w.parent) > 0 { for i in a..a + n { try { w.wx[i] = w.px[i]; w.wy[i] = w.py[i]; w.wz[i] = w.pz[i]; w.wr[i] = w.reach[i] } else { } } }
}
fn row_places(r: bytes, x: [float], y: [float], z: [float], a: int, o: int, n: int) {
  for j in 0..n { try {
    let q = 64 * (o + j)
    write_f32(r, q + 36, x[a + j]); write_f32(r, q + 40, y[a + j]); write_f32(r, q + 44, z[a + j])
  } else { } }
}
fn row_sizes(r: bytes, x: [float], y: [float], z: [float], sx: [float], sy: [float], sz: [float], a: int, s: int, o: int, n: int) {
  for j in 0..n { try {
    let q = 64 * (o + j)
    write_f32(r, q, sx[s + j]); write_f32(r, q + 4, 0.0); write_f32(r, q + 8, 0.0)
    write_f32(r, q + 12, 0.0); write_f32(r, q + 16, sy[s + j]); write_f32(r, q + 20, 0.0)
    write_f32(r, q + 24, 0.0); write_f32(r, q + 28, 0.0); write_f32(r, q + 32, sz[s + j])
    write_f32(r, q + 36, x[a + j]); write_f32(r, q + 40, y[a + j]); write_f32(r, q + 44, z[a + j])
  } else { } }
}
fn row_angles(r: bytes, x: [float], y: [float], z: [float], u: [float], v: [float], t: [float], sx: [float], sy: [float], sz: [float], a: int, s: int, o: int, n: int) {
  for j in 0..n { try {
    let q = 64 * (o + j)
    let su = sin(u[a + j]); let cu = cos(u[a + j])
    let sv = sin(v[a + j]); let cv = cos(v[a + j])
    let st = sin(t[a + j]); let ct = cos(t[a + j])
    let kx = sx[s + j]; let ky = sy[s + j]; let kz = sz[s + j]
    write_f32(r, q, cv * ct * kx); write_f32(r, q + 4, (cu * st + su * ct * sv) * kx); write_f32(r, q + 8, (su * st - cu * ct * sv) * kx)
    write_f32(r, q + 12, -cv * st * ky); write_f32(r, q + 16, (cu * ct - su * st * sv) * ky); write_f32(r, q + 20, (su * ct + cu * st * sv) * ky)
    write_f32(r, q + 24, sv * kz); write_f32(r, q + 28, -su * cv * kz); write_f32(r, q + 32, cu * cv * kz)
    write_f32(r, q + 36, x[a + j]); write_f32(r, q + 40, y[a + j]); write_f32(r, q + 44, z[a + j])
  } else { } }
}
fn row_numbers(r: bytes, x: [float], y: [float], z: [float], u: [float], v: [float], t: [float], k: [float], sx: [float], sy: [float], sz: [float], a: int, s: int, o: int, n: int) {
  for j in 0..n { try {
    let q = 64 * (o + j)
    let i = u[a + j]; let f = v[a + j]; let g = t[a + j]; let h = k[a + j]
    let kx = sx[s + j]; let ky = sy[s + j]; let kz = sz[s + j]
    write_f32(r, q, (1.0 - 2.0 * (f * f + g * g)) * kx); write_f32(r, q + 4, 2.0 * (i * f + h * g) * kx); write_f32(r, q + 8, 2.0 * (i * g - h * f) * kx)
    write_f32(r, q + 12, 2.0 * (i * f - h * g) * ky); write_f32(r, q + 16, (1.0 - 2.0 * (i * i + g * g)) * ky); write_f32(r, q + 20, 2.0 * (f * g + h * i) * ky)
    write_f32(r, q + 24, 2.0 * (i * g + h * f) * kz); write_f32(r, q + 28, 2.0 * (f * g - h * i) * kz); write_f32(r, q + 32, (1.0 - 2.0 * (i * i + f * f)) * kz)
    write_f32(r, q + 36, x[a + j]); write_f32(r, q + 40, y[a + j]); write_f32(r, q + 44, z[a + j])
  } else { } }
}
# Things in a group. Those that aren't turned and are as large as their shapes are turned as the group is.
fn held_rows(w: World, a: int, n: int, h: int) {
  let k = 16 * h
  if let r = w.rows[a >> 10] {
    if as_the_group(w, a, n) { row_held(r, w.px, w.py, w.pz, w.reach, w.wx, w.wy, w.wz, w.wr, w.hold, k, a, a & 1023, n); return }
    let g = Frame { a: point_at(w.hold, k), b: point_at(w.hold, k + 3), c: point_at(w.hold, k + 6), p: point_at(w.hold, k + 9) }
    for i in a..a + n {
      let f = inside(g, own_frame(w, i))
      let q = 64 * (i & 1023)
      row_part(r, q, f.a); row_part(r, q + 12, f.b); row_part(r, q + 24, f.c); row_part(r, q + 36, f.p)
      try { w.wx[i] = f.p.x; w.wy[i] = f.p.y; w.wz[i] = f.p.z; w.wr[i] = w.reach[i] * at(w.hold, k + 12) + at(w.hold, k + 13) } else { }
    }
  }
}
# None of them is turned or of another size than its shape. (Those 64 may have been marked for somebody else among them, such as the group itself.)
fn as_the_group(w: World, a: int, n: int) -> bool {
  if len(w.tx) > 0 { for i in a..a + n { if at(w.tx, i) != 0.0 || at(w.ty, i) != 0.0 || at(w.tz, i) != 0.0 { return false } } }
  if len(w.sx) > 0 { for i in a..a + n { if at(w.sx, i) != 1.0 || at(w.sy, i) != 1.0 || at(w.sz, i) != 1.0 { return false } } }
  true
}
fn row_part(r: bytes, q: int, v: V3) { try { write_f32(r, q, v.x); write_f32(r, q + 4, v.y); write_f32(r, q + 8, v.z) } else { } }
fn row_held(r: bytes, x: [float], y: [float], z: [float], reach: [float], wx: [float], wy: [float], wz: [float], wr: [float], h: [float], k: int, a: int, o: int, n: int) {
  let ax = at(h, k); let ay = at(h, k + 1); let az = at(h, k + 2)
  let bx = at(h, k + 3); let by = at(h, k + 4); let bz = at(h, k + 5)
  let cx = at(h, k + 6); let cy = at(h, k + 7); let cz = at(h, k + 8)
  let dx = at(h, k + 9); let dy = at(h, k + 10); let dz = at(h, k + 11)
  let larger = at(h, k + 12)
  let hidden = at(h, k + 13)
  for j in 0..n { try {
    let q = 64 * (o + j)
    let ix = x[a + j]; let iy = y[a + j]; let iz = z[a + j]
    let px = ax * ix + bx * iy + cx * iz + dx
    let py = ay * ix + by * iy + cy * iz + dy
    let pz = az * ix + bz * iy + cz * iz + dz
    write_f32(r, q, ax); write_f32(r, q + 4, ay); write_f32(r, q + 8, az); write_f32(r, q + 12, bx); write_f32(r, q + 16, by); write_f32(r, q + 20, bz)
    write_f32(r, q + 24, cx); write_f32(r, q + 28, cy); write_f32(r, q + 32, cz); write_f32(r, q + 36, px); write_f32(r, q + 40, py); write_f32(r, q + 44, pz)
    wx[a + j] = px; wy[a + j] = py; wz[a + j] = pz; wr[a + j] = reach[a + j] * larger + hidden
  } else { } }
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

# Everything there is to draw goes into `drawn`, 64 bytes for each thing (its matrix and its tint), and into `runs`:
# where its corners are, how many, lines or not, which paint, from which thing on, how many things,
# and when: 0 for the shadows, 1 first, 2 last because it's not solid.
fn prepare(w: World) { settle(w); aim(w); choose(w) }

fn choose(w: World) {
  let kinds = len(w.many)
  empty(w.runs); fill_ints(w.spots, kinds, 0); fill_ints(w.clear, kinds, 0)
  var solids = 0
  var glass = 0
  for k in 0..kinds {
    let many = w.many[k] or 0
    let through = at(w.paints, 16 * (w.kinds[2 * k + 1] or 0) + 3) < 1.0
    if through { glass += many } else { solids += many }
    try { w.clear[k] = if through { 1 } else { 0 } } else { }
  }
  let shadow = at(w.look, 20) > 0.0
  let all = solids + glass
  let first = if shadow { all } else { 0 }
  let then = if solids > 0 { first + all } else { first }
  room(w, then + glass)
  if let d = w.drawn[0] {
    if shadow { gather(w, d, sun_walls(w), 0, 0) }
    if solids > 0 { gather(w, d, w.planes, first, 1) }
    if glass > 0 { glassy(w, d, then) }
  }
}
fn room(w: World, n: int) {
  if len(w.drawn) == 0 { push(w.drawn, new_bytes(64 * n)) }
  else { try { let have = len(w.drawn[0]); if have < 64 * n { w.drawn[0] = new_bytes(max(64 * n, have + have / 2)) } } else { } }
}

# What's in view, by kind. Every kind has a part of the list to itself, as long as if all its things were in view.
# (Glass goes there too, if there's any, but isn't drawn from there.)
fn gather(w: World, d: bytes, walls: [float], from: int, when: int) {
  var to = from
  for k in 0..len(w.many) { try { w.spots[k] = to } else { }; to += w.many[k] or 0 }
  let held = len(w.parent) > 0
  let x = if held { w.wx } else { w.px }
  let y = if held { w.wy } else { w.py }
  let z = if held { w.wz } else { w.pz }
  let reach = if held { w.wr } else { w.reach }
  for i in 0..len(w.rows) { if let r = w.rows[i] { see(x, y, z, reach, walls, w.kind, w.spots, r, d, 1024 * i, min(1024, len(w.kind) - 1024 * i)) } }
  to = from
  for k in 0..len(w.many) {
    let n = (w.spots[k] or 0) - to
    let lines = (w.shapes[4 * (w.kinds[2 * k] or 0) + 2] or 0) == 1
    if n > 0 && (w.clear[k] or 0) == 0 && !(when == 0 && lines) { run(w, k, to, n, when) }
    to += w.many[k] or 0
  }
}
# A ball is out of view if all of it is on the outer side of one of six walls.
fn see(x: [float], y: [float], z: [float], reach: [float], p: [float], kind: [int], spots: [int], r: bytes, d: bytes, a: int, n: int) {
  for j in 0..n {
    let px = x[a + j] or 0.0
    let py = y[a + j] or 0.0
    let pz = z[a + j] or 0.0
    let out = 0.0 - (reach[a + j] or 0.0)
    if (p[0] or 0.0) * px + (p[1] or 0.0) * py + (p[2] or 0.0) * pz + (p[3] or 0.0) >= out && (p[4] or 0.0) * px + (p[5] or 0.0) * py + (p[6] or 0.0) * pz + (p[7] or 0.0) >= out
      && (p[8] or 0.0) * px + (p[9] or 0.0) * py + (p[10] or 0.0) * pz + (p[11] or 0.0) >= out && (p[12] or 0.0) * px + (p[13] or 0.0) * py + (p[14] or 0.0) * pz + (p[15] or 0.0) >= out
      && (p[16] or 0.0) * px + (p[17] or 0.0) * py + (p[18] or 0.0) * pz + (p[19] or 0.0) >= out && (p[20] or 0.0) * px + (p[21] or 0.0) * py + (p[22] or 0.0) * pz + (p[23] or 0.0) >= out {
        try { let k = kind[a + j]; let to = spots[k]; copy_bytes(d, 64 * to, r, 64 * j, 64); spots[k] = to + 1 } else { }
      }
  }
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
  let s = 4 * (w.kinds[2 * k] or 0)
  for x in [w.shapes[s] or 0, w.shapes[s + 1] or 0, w.shapes[s + 2] or 0, w.kinds[2 * k + 1] or 0, from, n, when] { push(w.runs, x) }
}

# What isn't solid comes last, the furthest first: how far each thing is, as a number of 24 bits, sorted in two rounds of 12 bits.
fn glassy(w: World, d: bytes, from: int) {
  let n = len(w.kind)
  for xs in [w.near, w.who, w.near2, w.who2] { fill_ints(xs, n, 0) }
  let held = len(w.parent) > 0
  let x = if held { w.wx } else { w.px }
  let y = if held { w.wy } else { w.py }
  let z = if held { w.wz } else { w.pz }
  let reach = if held { w.wr } else { w.reach }
  let m = see_glass(x, y, z, reach, w.planes, w.view, 1.0 / max(0.000001, at(w.camera, 11)), w.kind, w.clear, w.near, w.who, n)
  let low = array(4096, 0)
  let high = array(4096, 0)
  count_keys(w.near, low, high, m)
  move_keys(w.near, w.who, w.near2, w.who2, low, m, 0)
  move_keys(w.near2, w.who2, w.near, w.who, high, m, 12)
  var was = -1
  var start = from
  for j in 0..m {
    let i = w.who[j] or 0
    try { copy_bytes(d, 64 * (from + j), w.rows[i >> 10], 64 * (i & 1023), 64) } else { }
    let k = w.kind[i] or 0
    if k != was {
      if was >= 0 { run(w, was, start, from + j - start, 2) }
      was = k
      start = from + j
    }
  }
  if m > 0 { run(w, was, start, from + m - start, 2) }
}
fn see_glass(x: [float], y: [float], z: [float], reach: [float], p: [float], v: [float], far: float, kind: [int], clear: [int], near: [int], who: [int], n: int) -> int {
  var m = 0
  for i in 0..n {
    let px = x[i] or 0.0
    let py = y[i] or 0.0
    let pz = z[i] or 0.0
    let out = 0.0 - (reach[i] or 0.0)
    let deep = 0.0 - ((v[2] or 0.0) * px + (v[6] or 0.0) * py + (v[10] or 0.0) * pz + (v[14] or 0.0))
    let key = (1.0 - max(0.0, min(1.0, deep * far))) * 16777215.0
    if (p[0] or 0.0) * px + (p[1] or 0.0) * py + (p[2] or 0.0) * pz + (p[3] or 0.0) >= out && (p[4] or 0.0) * px + (p[5] or 0.0) * py + (p[6] or 0.0) * pz + (p[7] or 0.0) >= out
      && (p[8] or 0.0) * px + (p[9] or 0.0) * py + (p[10] or 0.0) * pz + (p[11] or 0.0) >= out && (p[12] or 0.0) * px + (p[13] or 0.0) * py + (p[14] or 0.0) * pz + (p[15] or 0.0) >= out
      && (p[16] or 0.0) * px + (p[17] or 0.0) * py + (p[18] or 0.0) * pz + (p[19] or 0.0) >= out && (p[20] or 0.0) * px + (p[21] or 0.0) * py + (p[22] or 0.0) * pz + (p[23] or 0.0) >= out {
        try { if clear[kind[i]] == 1 { near[m] = floor(key); who[m] = i; m += 1 } } else { }
      }
  }
  m
}
fn count_keys(near: [int], low: [int], high: [int], m: int) {
  for j in 0..m { try { let k = near[j]; low[k & 4095] += 1; high[(k >> 12) & 4095] += 1 } else { } }
  var l = 0
  var h = 0
  for i in 0..4096 { try { let a = low[i]; let b = high[i]; low[i] = l; high[i] = h; l += a; h += b } else { } }
}
fn move_keys(near: [int], who: [int], near2: [int], who2: [int], spots: [int], m: int, by: int) {
  for j in 0..m { try { let k = near[j]; let s = (k >> by) & 4095; let to = spots[s]; near2[to] = k; who2[to] = who[j]; spots[s] = to + 1 } else { } }
}

# ---- what's under the finger ----

struct Hit { thing: int, far: float, place: V3, out: V3 }     # thing is -1 if there was nothing; out points away from its surface

# What's at a place on the screen (-1.0 to 1.0, right and up), seen as the camera last did: three.pick(w, three.mouse_x(w), three.mouse_y(w))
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
  settle(w)
  # all things whose balls it goes through, and where it gets into those
  let met: [int] = []
  let begin: [float] = []
  if len(w.parent) > 0 { near_ray(w.wx, w.wy, w.wz, w.wr, from, d, met, begin, len(w.kind)) } else { near_ray(w.px, w.py, w.pz, w.reach, from, d, met, begin, len(w.kind)) }
  # the nearest first: most of the others are behind what's found there
  var k = 0
  for i in 1..len(begin) { if at(begin, i) < at(begin, k) { k = i } }
  let close: [int] = []
  for j in 0..len(met) {
    let i = if j == 0 { k } else if j == k { 0 } else { j }
    if at(begin, i) < best.far { best = meets(w, met[i] or 0, from, d, best, close) or best }
  }
  best
}
fn near_ray(x: [float], y: [float], z: [float], reach: [float], from: V3, d: V3, met: [int], begin: [float], n: int) {
  let fx = from.x; let fy = from.y; let fz = from.z
  let dx = d.x; let dy = d.y; let dz = d.z
  for i in 0..n {
    let r = reach[i] or 0.0
    let tx = (x[i] or 0.0) - fx
    let ty = (y[i] or 0.0) - fy
    let tz = (z[i] or 0.0) - fz
    let t = tx * dx + ty * dy + tz * dz
    let far = tx * tx + ty * ty + tz * tz
    let in_it = r * r * 1.000001 - (far - t * t)
    if r >= 0.0 && in_it >= 0.0 && (t >= 0.0 || far <= r * r) { push(met, i); push(begin, t - root(in_it)) }
  }
}
# Does it meet thing i before `best`? `close` is an empty list, and is empty again afterwards.
fn meets(w: World, i: int, from: V3, d: V3, best: Hit, close: [int]) -> Hit <fails> {
  let k = w.kind[i]
  let s = w.kinds[2 * k]
  if w.shapes[4 * s + 2] == 1 { fail }
  let g = frame_of(w, i)
  # the ray as the thing itself sees it
  let bc = cross(g.b, g.c)
  let ca = cross(g.c, g.a)
  let ab = cross(g.a, g.b)
  let det = dot(g.a, bc)
  if det == 0.0 { fail }
  let q = sub(from, g.p)
  let o = v3(dot(q, bc) / det, dot(q, ca) / det, dot(q, ab) / det)
  let e = v3(dot(d, bc) / det, dot(d, ca) / det, dot(d, ab) / det)
  if len(w.faces[s]) == 0 { w.faces[s] = sides_of(w, s) }
  let f = w.faces[s]
  let n = len(f) / 292
  close_ones(f, n, o, e, best.far, close)
  let both = w.paints[16 * w.kinds[2 * k + 1] + 6] > 0.0
  var near = best.far
  var which = -1
  while len(close) > 0 {
    let b = 4 * n + 288 * pop(close)
    let hit = first_side(f, b, o, e, both, near)
    if hit.far < near { near = hit.far; which = b + hit.which }
  }
  if which < 0 { fail }
  let t = cross(v3(f[which + 96], f[which + 128], f[which + 160]), v3(f[which + 192], f[which + 224], f[which + 256]))
  let out = add(add(scale(bc, t.x), scale(ca, t.y)), scale(ab, t.z))
  Hit { thing: i, far: near, place: add(from, scale(d, near)), out: unit(if det < 0.0 { scale(out, -1.0) } else { out }) }
}

# What a ray needs to know about a shape, made when the first one comes near. Its triangles, 32 at a time, each group with a ball round it, so that a ray only has to look
# at those that it comes close to: first the x of the middles of all balls, their y, their z and how large they are; then 288 numbers for each group:
# the x of the 32 first corners, the y, the z, then the same for the way from there to the second corner, and for the way to the third.
fn sides_of(w: World, s: int) -> [float] <fails> {
  let t = w.tris[s]
  let v = w.verts[s]
  let first = w.shapes[4 * s + 3]
  let many = len(t) / 12
  let n = (many + 31) / 32
  let out = array(292 * n, 0.0)
  for g in 0..n {
    let b = 4 * n + 288 * g
    var lo = v3(1.0 / 0.0, 1.0 / 0.0, 1.0 / 0.0)
    var hi = scale(lo, -1.0)
    for j in 0..min(32, many - 32 * g) {
      let q = 12 * (32 * g + j)
      let p0 = place_in(v, read_i32(t, q) - first)
      let p1 = place_in(v, read_i32(t, q + 4) - first)
      let p2 = place_in(v, read_i32(t, q + 8) - first)
      lo = lowest(lo, lowest(p0, lowest(p1, p2)))
      hi = highest(hi, highest(p0, highest(p1, p2)))
      set_out(out, b + j, p0); set_out(out, b + 96 + j, sub(p1, p0)); set_out(out, b + 192 + j, sub(p2, p0))
    }
    let c = scale(add(lo, hi), 0.5)
    var far = 0.0
    for j in 0..min(32, many - 32 * g) {
      let p = sub(v3(out[b + j], out[b + 32 + j], out[b + 64 + j]), c)
      let p1 = add(p, v3(out[b + 96 + j], out[b + 128 + j], out[b + 160 + j]))
      let p2 = add(p, v3(out[b + 192 + j], out[b + 224 + j], out[b + 256 + j]))
      far = max(far, max(dot(p, p), max(dot(p1, p1), dot(p2, p2))))
    }
    out[g] = c.x; out[n + g] = c.y; out[2 * n + g] = c.z; out[3 * n + g] = root(far) * 1.000001
  }
  out
}
fn place_in(v: bytes, i: int) -> V3 <fails> { v3(read_f32(v, 32 * i), read_f32(v, 32 * i + 4), read_f32(v, 32 * i + 8)) }
fn lowest(a: V3, b: V3) -> V3 { v3(min(a.x, b.x), min(a.y, b.y), min(a.z, b.z)) }
fn highest(a: V3, b: V3) -> V3 { v3(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z)) }
fn set_out(xs: [float], i: int, p: V3) <fails> { xs[i] = p.x; xs[i + 32] = p.y; xs[i + 64] = p.z }

# Which of the n groups does the ray come close to, before `near`?
fn close_ones(f: [float], n: int, o: V3, e: V3, near: float, close: [int]) {
  let ox = o.x; let oy = o.y; let oz = o.z
  let ex = e.x; let ey = e.y; let ez = e.z
  let ee = ex * ex + ey * ey + ez * ez
  let long = root(ee)
  for g in 0..n {
    let r = f[3 * n + g] or 0.0
    let x = (f[g] or 0.0) - ox
    let y = (f[n + g] or 0.0) - oy
    let z = (f[2 * n + g] or 0.0) - oz
    let t = x * ex + y * ey + z * ez
    let far = x * x + y * y + z * z
    if far * ee - t * t <= r * r * ee * 1.000001 && (t >= 0.0 || far <= r * r) && t - r * long <= near * ee { push(close, g) }
  }
}
struct Side { far: float, which: int }
# The first of the 32 triangles from b on that the ray meets before `near`, if there is one.
fn first_side(f: [float], b: int, o: V3, e: V3, both: bool, near: float) -> Side {
  let ox = o.x; let oy = o.y; let oz = o.z
  let ex = e.x; let ey = e.y; let ez = e.z
  var best = near
  var which = -1
  for j in 0..32 {
    let ux = f[b + 96 + j] or 0.0; let uy = f[b + 128 + j] or 0.0; let uz = f[b + 160 + j] or 0.0
    let vx = f[b + 192 + j] or 0.0; let vy = f[b + 224 + j] or 0.0; let vz = f[b + 256 + j] or 0.0
    let hx = ey * vz - ez * vy
    let hy = ez * vx - ex * vz
    let hz = ex * vy - ey * vx
    let g = ux * hx + uy * hy + uz * hz
    # from behind, everything is the other way round
    let s = if both && g < 0.0 { -1.0 } else { 1.0 }
    let x = (ox - (f[b + j] or 0.0)) * s
    let y = (oy - (f[b + 32 + j] or 0.0)) * s
    let z = (oz - (f[b + 64 + j] or 0.0)) * s
    let p = x * hx + y * hy + z * hz
    let yx = y * uz - z * uy
    let yy = z * ux - x * uz
    let yz = x * uy - y * ux
    let q = ex * yx + ey * yy + ez * yz
    let l = vx * yx + vy * yy + vz * yz
    if g * s > 0.0 && p >= 0.0 && q >= 0.0 && p + q <= g * s && l > 0.0 {
      let far = l / (g * s)
      if far < best { best = far; which = j }
    }
  }
  Side { far: best, which: which }
}
