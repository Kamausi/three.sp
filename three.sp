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
  # What the graphics card gets of each, 64 bytes: its matrix, its place (in the world) and its tint; 1024 things in each piece. As long as nobody turns, sizes, tints or
  # groups anything in a piece, that's empty: then `bare` is the row of all of them, but for the 16 bytes from 32 on. Those are in `places`: a 1 and its place.
  rows: [bytes], places: [bytes], bare: bytes,
  # For every 64 things: did one of them move since the last frame, or turn or get another size? How they're turned: 0 not at all, 1 by three angles,
  # 2 by the four numbers of a `Turn`. And was something in their rows written anew since `drawn` was last brought up to date: 1, or 2 if that was a place?
  moved: [int], bent: [int], turns: [int], stale: [int],
  # These are empty until somebody turns a thing (three angles, or four numbers; and may be shorter than the others after that), gives it a size, hides one, or puts one
  # into another
  tx: [float], ty: [float], tz: [float], tw: [float], sx: [float], sy: [float], sz: [float], hidden: [int], parent: [int],
  # Things that hold others, the outermost first, from 1 on (0 is the world itself): which thing each is, where it is (see `frames`), and whether that's new.
  # For each thing: which of those holds it, its place in the world, and how far from there its corners can be. Things next to each other in the same
  # group: the first, how many, and who holds them
  holders: [int], hold: [float], stirred: [int], up: [int], wx: [float], wy: [float], wz: [float], wr: [float], parts: [int],
  # shapes: the rows of its corners and of its triangles or lines, see `corner` and `tri`; where these begin when those of all shapes are put one after the other,
  # how many numbers, 0 triangles or 1 lines, and the number of its first corner; a ball round it (its middle, and how large); and what a ray needs, see `sides_of`
  verts: [bytes], tris: [bytes], shapes: [int], balls: [float], faces: [[float]], nets: [int],
  paints: [float], pictures: [int], pixels: [int],
  # files with pictures, as they are; what else there is about paints, see `maps_of`; and which things have a name of their own, and which name
  scans: [bytes], maps: [float], named: [int], names: [str],
  kinds: [int], many: [int], far: [float],      # which shape and paint each kind of thing has, how many things there are of it, and how far from their places their corners can be
  first: [int], next: [int],             # the last kind made with each paint, and for each kind the one made before it with the same paint (or -1)
  lights: [float],
  camera: [float], view: [float], proj: [float], shade: [float], planes: [float],
  look: [float], flags: [int],
  mouse: [float], keys: [int],
  # What there is to draw, see `prepare`. Where each part of `drawn` begins. For the camera, and for the sun: where the row of each thing is (or -1), where the next one of
  # each kind goes, what was in view last time (six walls), and how long the rows have been there. For every 64 things: how many still have no row (64: nobody has looked),
  # the box around those (its middle, and how far it goes from there), and whether that's known (2). On which side of the walls each box is, and which things are in view
  drawn: [bytes], runs: [int], starts: [int],
  slots: [int], spots: [int], walls: [float], calm: [int], lack: [int], boxes: [float], known: [int],
  sun_slots: [int], sun_spots: [int], sun_walls: [float], sun_calm: [int], sun_lack: [int], sun_boxes: [float], sun_known: [int],
  sides: [int], here: [int],
  # what a page has to send to the graphics card, and room for sorting
  news: [int], sends: [int], clear: [int], near: [int], near2: [int], ones: [float],
  # For rays: what flags[8] was when the last one was sent, and how many there have been since something changed. Then the things in an order in which
  # those next to each other are close together, boxes around them, and what the world looks like from each; and what's ahead of a ray, see `ray`
  rays: [int], order: [int], crowd: [float], crowd_at: [int], backs: [float],
  some: [int], begin: [float], ahead: [float], whats: [int], ahead2: [float], whats2: [int]
}

fn world() -> World {
  let bare = new_bytes(64)
  row_ones(bare, 0)
  World {
    kind: [], px: [], py: [], pz: [], reach: [], rows: [], places: [], bare: bare, moved: [], bent: [], turns: [], stale: [],
    tx: [], ty: [], tz: [], tw: [], sx: [], sy: [], sz: [], hidden: [], parent: [],
    holders: [], hold: [], stirred: [0], up: [], wx: [], wy: [], wz: [], wr: [], parts: [],
    verts: [], tris: [], shapes: [], balls: [], faces: [], nets: [], paints: [], pictures: [], pixels: [], scans: [], maps: [], named: [], names: [], kinds: [], many: [], far: [], first: [], next: [], lights: [],
    # eye, what it looks at, which way is up, angle of view, near, far, height of a flat view (0: a view with depth), width / height, how much that has to be at least
    camera: [0.0, 0.0, 5.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 50.0, 0.1, 1000.0, 0.0, 1.0, 0.0],
    view: array(16, 0.0), proj: array(16, 0.0), shade: array(16, 0.0), planes: array(24, 0.0),
    # background, fog's colour, fog from, fog to, brightness, film look; sky above, at the horizon, ground; what's behind everything: 0 a colour, 1 the sky, 2 the panorama;
    # shadows reach; what shines from all round: 0 the sky if there is one, 1 the panorama, 2 the studio; how strongly, how far that's turned, how blurred the panorama is
    # behind things, and which picture it is
    look: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0],
    # does who holds whom have to be worked out again; how many things there were when it was; is it new. Has all of `drawn` to be written anew; how often something in it
    # was; was that all of it; has a thing come, or been shown again; and how often the shadows were.
    # How often anything at all was, and how many things have been counted (see `come`)
    flags: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    mouse: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0], keys: array(256, 0),
    drawn: [], runs: [], starts: [],
    slots: [], spots: [], walls: array(24, 0.0), calm: array(5, 0), lack: [], boxes: [], known: [],
    sun_slots: [], sun_spots: [], sun_walls: array(24, 0.0), sun_calm: array(5, 0), sun_lack: [], sun_boxes: [], sun_known: [],
    sides: [], here: array(1024, 0),
    news: [], sends: [], clear: [], near: [], near2: [], ones: array(1024, 1.0),
    rays: [0, 0], order: [], crowd: [], crowd_at: array(6, 0), backs: [], some: array(32, 0), begin: array(32, 0.0), ahead: [], whats: [], ahead2: [], whats2: []
  }
}

fn is_thing(w: World, id: int) -> bool <pure> { id >= 0 && id < len(w.kind) }

fn thing(w: World, kind: int, reach: float) -> int {
  let id = len(w.kind)
  if id >= len(w.px) { more(w) }
  push(w.kind, kind)
  put_at(w.reach, id, reach)
  id
}
# Things that have come since somebody last asked are counted here, and are as new as those that moved. So making one is no more work than writing down what it is.
fn come(w: World) {
  let n = len(w.kind)
  let from = w.flags[9] or 0
  if n == from { return }
  let last = (n - 1) >> 6
  let first = from >> 6
  for b in first..last + 1 { put_int(w.moved, b, 1) }
  count_kinds(w.kind, w.many, from, n)
  put_int(w.flags, 6, 1); put_int(w.flags, 9, n)
}
fn count_kinds(kind: [int], many: [int], from: int, n: int) {
  var was = -1
  var c = 0
  for i in from..n {
    let k = kind[i] or -1
    if k == was { c += 1 } else { add_int(many, was, c); was = k; c = 1 }
  }
  add_int(many, was, c)
}
fn add_int(xs: [int], i: int, x: int) { try { xs[i] += x } else { } }
fn nothing() -> float { -1.0 / 0.0 }
# (Eight numbers a round take less time than one.)
fn fill(xs: [float], n: int, x: float) {
  for i in 0..(n - len(xs)) / 8 { push(xs, x); push(xs, x); push(xs, x); push(xs, x); push(xs, x); push(xs, x); push(xs, x); push(xs, x) }
  for i in len(xs)..n { push(xs, x) }
}
fn fill_ints(xs: [int], n: int, x: int) {
  for i in 0..(n - len(xs)) / 8 { push(xs, x); push(xs, x); push(xs, x); push(xs, x); push(xs, x); push(xs, x); push(xs, x); push(xs, x) }
  for i in len(xs)..n { push(xs, x) }
}
# Room for 1024 more things. A new one is where its group is, isn't turned, and is as large as its shape.
fn more(w: World) {
  let n = len(w.px) + 1024
  let b = n / 64
  fill(w.px, n, 0.0); fill(w.py, n, 0.0); fill(w.pz, n, 0.0); fill(w.reach, n, 0.0)
  fill_ints(w.moved, b, 0); fill_ints(w.bent, b, 0); fill_ints(w.turns, b, 0); fill_ints(w.stale, b, 0)
  fill_ints(w.lack, b, 64); fill_ints(w.known, b, 0); fill_ints(w.sides, b, 0); fill(w.boxes, 6 * b, 0.0)
  fill_ints(w.sun_lack, b, 64); fill_ints(w.sun_known, b, 0); fill(w.sun_boxes, 6 * b, 0.0)
  push(w.rows, new_bytes(0)); push(w.places, new_bytes(16384))
  if len(w.sx) > 0 { room_for_sizes(w) }
  if len(w.hidden) > 0 { fill_ints(w.hidden, n, 0) }
  if len(w.parent) > 0 { room_for_groups(w) }
}
# The row of a thing that isn't turned, is as large as its shape, and has no tint of its own.
fn row_ones(r: bytes, q: int) {
  try { write_f32(r, q, 1.0); write_f32(r, q + 16, 1.0); write_f32(r, q + 32, 1.0); write_f32(r, q + 48, 1.0); write_f32(r, q + 52, 1.0); write_f32(r, q + 56, 1.0) } else { }
}
# From now on, the things of piece i have rows of their own.
fn make_rows(w: World, i: int) {
  let r = new_bytes(65536)
  for j in 0..1024 { row_ones(r, 64 * j) }
  try { w.rows[i] = r; w.places[i] = new_bytes(0) } else { }
  for b in 16 * i..16 * i + 16 { try { w.moved[b] = 1 } else { } }
  try { w.flags[3] = 1 } else { }
}
fn has_rows(w: World, i: int) -> bool { if let r = w.rows[i] { len(r) > 0 } else { false } }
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
  thing(w, k, at(w.far, k))
}

# Most often it's the kind that was made last with this paint.
fn kind_of(w: World, shape: int, paint: int) -> int {
  let k = w.first[paint] or -1
  if k >= 0 && (w.kinds[2 * k] or 0) == shape { k } else { other_kind(w, shape, paint) }
}
fn other_kind(w: World, shape: int, paint: int) -> int {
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
  if id < (w.flags[9] or 0) { add_int(w.many, was, -1); add_int(w.many, k, 1) }
  try { w.kind[id] = k; w.reach[id] = reach_of(w, id); w.moved[id >> 6] = 1; w.flags[3] = 1 } else { }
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
  try { w.parent[id] = into; w.flags[0] = 1; w.flags[6] = 1 } else { }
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
  try { w.sx[id] = x; w.sy[id] = y; w.sz[id] = z; w.reach[id] = reach_of(w, id); w.moved[id >> 6] = 1; w.bent[id >> 6] = 1 } else { }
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
  try { w.hidden[id] = if on { 0 } else { 1 }; w.reach[id] = reach_of(w, id); w.moved[id >> 6] = 1; w.flags[6] = 1 } else { }
}
# A colour for this thing alone: its paint's colour is multiplied by it. Things with different tints are still drawn in one go.
fn tint(w: World, id: int, color: int) requires is_thing(w, id) {
  let c = color_of(color)
  if !has_rows(w, id >> 10) { make_rows(w, id >> 10) }
  try { let r = w.rows[id >> 10]; let o = 64 * (id & 1023) + 48; write_f32(r, o, c.x); write_f32(r, o + 4, c.y); write_f32(r, o + 8, c.z); if w.stale[id >> 6] == 0 { w.stale[id >> 6] = 1 } } else { }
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
fn wrap(w: World, p: int, picture: int, across: float, up: float) requires is_paint(w, p) && is_picture(w, picture) {
  put_at(w.paints, 16 * p + 11, float(picture)); put_at(w.paints, 16 * p + 12, across); put_at(w.paints, 16 * p + 13, up)
}
# Moves all pictures on a paint, by parts of a picture, and turns them.
fn slide(w: World, p: int, across: float, up: float, angle: float) requires is_paint(w, p) {
  put_at(w.paints, 16 * p + 14, across); put_at(w.paints, 16 * p + 15, up)
  if angle != 0.0 || len(w.maps) >= 12 * p + 12 { map_at(w, p, 8, angle) }
}
# A picture made of colours, 0xRRGGBB each, from the bottom row up.
fn picture(w: World, width: int, height: int, colors: [int]) -> int requires width > 0 && height > 0 && len(colors) == width * height {
  let i = picture_of(w, width, height, len(w.pixels), 0)
  for c in colors { push(w.pixels, c) }
  i
}
# A picture from a file: PNG, JPEG, WebP, or whatever else a browser can show. `embed_bytes("wood.jpg")` puts a file into the program.
fn photo(w: World, file: bytes) -> int requires len(file) > 0 { push(w.scans, file); picture_of(w, 0, 0, len(w.scans) - 1, 0) }
fn is_picture(w: World, i: int) -> bool <pure> { i >= 0 && i < len(w.pictures) / 4 }
# Four numbers for each picture. How wide and how high it is, and its first dot in `pixels`; or 0, 0, and which of `scans` it is. Then how to read it: 1 if its colours stand for plain
# numbers, 2 if the row at the top comes first; 4 if it ends at its sides (or else it begins again), 8 if every other one is a mirror image; 16 and 32, the same for its top and bottom;
# 64 if its dots stay dots from close up.
fn picture_of(w: World, wide: int, high: int, from: int, how: int) -> int {
  for i in 0..len(w.pictures) / 4 { if (w.pictures[4 * i] or 0) == wide && (w.pictures[4 * i + 1] or 0) == high && (w.pictures[4 * i + 2] or 0) == from && (w.pictures[4 * i + 3] or 0) == how { return i } }
  push(w.pictures, wide); push(w.pictures, high); push(w.pictures, from); push(w.pictures, how)
  len(w.pictures) / 4 - 1
}
# The same picture as plain numbers.
fn numbers_of(w: World, i: int) -> int { picture_of(w, w.pictures[4 * i] or 0, w.pictures[4 * i + 1] or 0, w.pictures[4 * i + 2] or 0, (w.pictures[4 * i + 3] or 0) | 1) }

# Twelve numbers for each paint, once one of them has more pictures than that with its colour (-1: it hasn't): which one says how it's bumpy, how strongly across and up; which one how rough
# and how much like metal it is; where it glows; how dark its corners are, and how strongly; below which solidness there's nothing at all; how far its pictures are turned; 1.0: it
# doesn't hide what's drawn after it, although that lies behind it; how much lacquer is on it, and how rough that is.
fn map_at(w: World, p: int, k: int, x: float) {
  for i in len(w.maps) / 12..p + 1 { for y in [-1.0, 1.0, 1.0, -1.0, -1.0, -1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0] { push(w.maps, y) } }
  put_at(w.maps, 12 * p + k, x)
}
# Bumps, scratches, bricks: a picture that says for each dot which way the surface points there (three.js: normalMap).
fn bumps(w: World, p: int, picture: int, strength: float) requires is_paint(w, p) && is_picture(w, picture) {
  map_at(w, p, 0, float(numbers_of(w, picture))); map_at(w, p, 1, strength); map_at(w, p, 2, strength)
}
# The more green a dot has, the rougher it is there, and the more blue, the more it's metal: that much of what `rough` and `metal` say.
fn rough_by(w: World, p: int, picture: int) requires is_paint(w, p) && is_picture(w, picture) { map_at(w, p, 3, float(numbers_of(w, picture))) }
# Where it glows, and in which colours: that much of what `glow` says.
fn glow_by(w: World, p: int, picture: int) requires is_paint(w, p) && is_picture(w, picture) { map_at(w, p, 4, float(picture)) }
# How much light from all round comes to a place: the less red, the darker it is there. For nooks and corners.
fn shade_by(w: World, p: int, picture: int, strength: float) requires is_paint(w, p) && is_picture(w, picture) { map_at(w, p, 5, float(numbers_of(w, picture))); map_at(w, p, 6, strength) }
# Leaves, fences: where its picture is less solid than that, there's nothing.
fn cut_out(w: World, p: int, below: float) requires is_paint(w, p) { map_at(w, p, 7, below) }
# A clear lacquer over the paint, as on a car or a piano: `much` from 0.0 to 1.0, `rough_` as in `rough`, for the lacquer alone (three.js: clearcoat).
fn lacquer(w: World, p: int, much: float, rough_: float) requires is_paint(w, p) { map_at(w, p, 10, much); map_at(w, p, 11, rough_) }
# Two by two squares.
fn checks(w: World, a: int, b: int) -> int { picture(w, 2, 2, [a, b, b, a]) }

# An .hdr file (Radiance): some lines of text, one with how high and how wide it is, and then a row of dots after the other, the one at the top first. Four bytes for each dot: red, green, blue,
# and how often that's doubled. Where its dots begin, how many there are, and whether they're packed; wide is 0 if the file isn't long enough for so many.
struct Scan { at: int, wide: int, high: int, packed: bool }
fn is_hdr(file: bytes) -> bool <pure> { byte_at(file, 0) == 35 && byte_at(file, 1) == 63 }
fn past(b: bytes, from: int, what: int) -> int <pure> { var i = from; while i < len(b) && byte_at(b, i) != what { i += 1 }; i + 1 }
fn digits_at(b: bytes, from: int) -> int <pure> { var x = 0; var i = from; while x < 100000 && byte_at(b, i) >= 48 && byte_at(b, i) <= 57 { x = 10 * x + byte_at(b, i) - 48; i += 1 }; x }
fn hdr_in(file: bytes) -> Scan <pure> {
  var i = past(file, 0, 10)
  while i < len(file) && i < 10000 && (byte_at(file, i) != 45 || byte_at(file, i + 1) != 89) { i = past(file, i, 10) }      # -Y 512 +X 1024
  let x = past(file, i + 3, 32)
  let wide = digits_at(file, x + 3)
  let high = digits_at(file, i + 3)
  let from = past(file, x, 10)
  let packed = wide >= 8 && byte_at(file, from) == 2 && byte_at(file, from + 1) == 2 && 256 * byte_at(file, from + 2) + byte_at(file, from + 3) == wide
  let least = high * (if packed { 4 + 8 * ((wide + 126) / 127) } else { 4 * wide })      # (what a file has to have for that, however well it's packed)
  let fine = byte_at(file, x) == 43 && byte_at(file, x + 1) == 88 && wide < 32768 && least > 0 && from + least <= len(file)
  Scan { at: from, wide: if fine { wide } else { 0 }, high: high, packed: packed }
}
# Its dots, the bottom row first. Most files are packed: in every row first all of the red, then all of the green and so on, and a number beyond 128 says how often the next one comes.
fn hdr(w: World, file: bytes) -> int {
  let s = hdr_in(file)
  let dots = new_bytes(4 * s.wide * s.high)
  if s.packed { unpack_hdr(file, s.at, s.wide, s.high, dots) } else { for y in 0..s.high { try { copy_bytes(dots, 4 * s.wide * (s.high - 1 - y), file, s.at + 4 * s.wide * y, 4 * s.wide) } else { } } }
  push(w.scans, dots)
  picture_of(w, s.wide, s.high, len(w.scans) - 1, 128)
}
fn unpack_hdr(file: bytes, from: int, wide: int, high: int, dots: bytes) {
  var i = from
  for y in 0..high {
    i += 4
    for k in 0..4 {
      var to = 4 * wide * (high - 1 - y) + k
      let end = to + 4 * wide
      while to < end {
        let c = byte_at(file, i)
        if c > 128 {
          let n = min(c - 128, (end - to) / 4)
          let x = byte_at(file, i + 1)
          for j in 0..n { try { dots[to + 4 * j] = x } else { } }
          to += 4 * n; i += 2
        } else {
          let n = min(max(c, 1), (end - to) / 4)
          for j in 0..n { try { dots[to + 4 * j] = file[i + 1 + j] } else { } }
          to += 4 * n; i += 1 + n
        }
      }
    }
  }
}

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
fn shape(w: World, v: bytes, t: bytes, lines: int) -> int { ball(w.balls, v, len(v) / 32); new_shape(w, v, t, lines) }
# The same for triangles, if it's plain from how it's made that no corner is further than that from its middle. That's quicker than to go through all of them.
fn shape_within(w: World, far: float, v: bytes, t: bytes) -> int {
  for x in [0.0, 0.0, 0.0, far * 1.000001] { push(w.balls, x) }
  new_shape(w, v, t, 0)
}
fn new_shape(w: World, v: bytes, t: bytes, lines: int) -> int {
  let k = len(w.verts)
  let from = if k == 0 { 0 } else { (w.shapes[4 * k - 4] or 0) + (w.shapes[4 * k - 3] or 0) }
  let first = corners(w)
  push(w.shapes, from); push(w.shapes, len(t) / 4); push(w.shapes, lines); push(w.shapes, first)
  push(w.verts, v)
  push(w.tris, t)
  push(w.faces, []); for x in [-1, 0, 0, 0, 0, 0] { push(w.nets, x) }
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
  shape_within(w, abs(radius), v, t)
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
  shape_within(w, abs(radius) + abs(tube), v, t)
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
  shape_within(w, 1.5 * abs(radius) + abs(tube), v, t)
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
      if j % 2 == 0 { flat_side(v, n, grid_at(a, b, c, i, k + 1, cols), grid_at(a, b, c, i + 1, k, cols), grid_at(a, b, c, i, k, cols), radius, detail > 0) }
      else { flat_side(v, n, grid_at(a, b, c, i, k + 1, cols), grid_at(a, b, c, i + 1, k + 1, cols), grid_at(a, b, c, i + 1, k, cols), radius, detail > 0) }
      tri(t, n / 3, first + n, first + n + 1, first + n + 2)
      n += 3
    } }
  }
  shape(w, v, t, 0)
}
fn point(points: [float], i: int) -> V3 { v3(at(points, 3 * i), at(points, 3 * i + 1), at(points, 3 * i + 2)) }
fn grid_at(a: V3, b: V3, c: V3, i: int, j: int, cols: int) -> V3 {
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
fn sky(w: World, above: int, horizon: int, ground: int) { set3(w.look, 10, color_of(above)); set3(w.look, 13, color_of(horizon)); set3(w.look, 16, color_of(ground)); put_at(w.look, 19, 1.0); put_at(w.look, 21, 0.0) }
# Real surroundings: a picture that goes all the way round, twice as wide as it's high. It stands behind everything, shines on things, and shows in whatever is smooth. In an .hdr file
# the sun is as bright as the sun is, and that's what looks real; other pictures will do too. `background` after it: only its light. (three.js: scene.environment and scene.background)
fn panorama(w: World, file: bytes, strength: float)
  requires len(file) > 0
  requires !is_hdr(file) || hdr_in(file).wide > 0      # an .hdr file that's whole, with its first row at the top
{
  let p = if is_hdr(file) { hdr(w, file) } else { push(w.scans, file); picture_of(w, 0, 0, len(w.scans) - 1, 16) }
  put_at(w.look, 19, 2.0); put_at(w.look, 21, 1.0); put_at(w.look, 22, strength); put_at(w.look, 25, float(p))
}
# Light from all round as a photographer has it: a room with lamps, which only shows in things that are smooth. Metal and lacquer look real in it, and it needs no file (three.js: RoomEnvironment).
fn studio(w: World, strength: float) { put_at(w.look, 21, 2.0); put_at(w.look, 22, strength); if at(w.look, 19) == 2.0 { put_at(w.look, 19, 0.0) } }
# Turns the panorama, or the studio, round the scene, and blurs the panorama behind things: 0.0 is sharp, 1.0 is nothing but colours.
fn around(w: World, angle: float, blur: float) { put_at(w.look, 23, angle); put_at(w.look, 24, min(max(blur, 0.0), 1.0)) }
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
  groups(w)
  var part = 0
  for i in 0..len(w.rows) { part = settle_piece(w, i, part) }
  settled(w)
}
fn groups(w: World) {
  come(w)
  for i in 0..len(w.rows) { if !has_rows(w, i) && wants_rows(w, i) { make_rows(w, i) } }
  if len(w.parent) == 0 { return }
  if (w.flags[0] or 0) != 0 || (w.flags[1] or 0) != len(w.kind) { arrange(w) }
  frames(w)
}
# The rows of piece i: 1024 things, or what there is. `part`: the first of `parts` that isn't done yet; the next one is given back.
fn settle_piece(w: World, i: int, part: int) -> int {
  if len(w.parent) == 0 { stretch(w, 1024 * i, min(1024, len(w.kind) - 1024 * i), 0); return part }
  var p = part
  while (w.parts[3 * p] or 1024 * i + 1024) < 1024 * i + 1024 { stretch(w, w.parts[3 * p] or 0, w.parts[3 * p + 1] or 0, w.parts[3 * p + 2] or 0); p += 1 }
  p
}
fn wants_rows(w: World, i: int) -> bool {
  if len(w.parent) > 0 { return true }
  for b in 16 * i..16 * i + 16 { if (w.bent[b] or 0) != 0 { return true } }
  false
}
fn settled(w: World) { for b in 0..len(w.moved) { try { w.moved[b] = 0; w.bent[b] = 0 } else { } } }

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
      put_int(w.flags, 8, (w.flags[8] or 0) + 1)
      for k in b..e { try { w.stale[k] = if stir || w.moved[k] != 0 { 2 } else { max(w.stale[k], 1) } } else { } }
      let from = max(a, 64 * b)
      let m = min(a + n, 64 * e) - from
      if h == 0 { free_rows(w, what, from, m) } else { held_rows(w, from, m, h) }
      if len(w.hidden) > 0 { hide(w, from, m) }
    }
    b = e
  }
}
# What's hidden goes so far away that all its corners are in the same place: it may have a row in `drawn` already.
fn hide(w: World, a: int, n: int) {
  let reach = if len(w.parent) > 0 { w.wr } else { w.reach }
  for i in a..a + n { if at(reach, i) < 0.0 {
    let out = v3(1.0e30, 1.0e30, 1.0e30)
    if let r = w.rows[i >> 10] { if len(r) > 0 { row_part(r, 64 * (i & 1023) + 36, out) } else { row_part(w.places[i >> 10] or r, 16 * (i & 1023) + 4, out) } }
  } }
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
    if len(r) == 0 { bare_places(w.places[a >> 10] or r, w.px, w.py, w.pz, a, o, n) }
    else if what == 1 { row_places(r, w.px, w.py, w.pz, a, o, n) }
    else if what == 4 { row_numbers(r, w.px, w.py, w.pz, w.tx, w.ty, w.tz, w.tw, sx, sy, sz, a, s, o, n) }
    else if what == 3 { row_angles(r, w.px, w.py, w.pz, w.tx, w.ty, w.tz, sx, sy, sz, a, s, o, n) }
    else { row_sizes(r, w.px, w.py, w.pz, sx, sy, sz, a, s, o, n) }
  }
  if len(w.parent) > 0 { for i in a..a + n { try { w.wx[i] = w.px[i]; w.wy[i] = w.py[i]; w.wz[i] = w.pz[i]; w.wr[i] = w.reach[i] } else { } } }
}
fn bare_places(r: bytes, x: [float], y: [float], z: [float], a: int, o: int, n: int) {
  for j in 0..n { try {
    let q = 16 * (o + j)
    write_f32(r, q, 1.0); write_f32(r, q + 4, x[a + j]); write_f32(r, q + 8, y[a + j]); write_f32(r, q + 12, z[a + j])
  } else { } }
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

# What there is to draw. `drawn` holds a row for each thing, just as the graphics card gets it, and `runs` says what to do with them, eight numbers for each call: where the
# corners are, how many, lines or not, which paint, where the rows begin (in steps of 16 bytes), how many rows, when (0 for the shadows, 1 first, 2 last because it's not solid),
# and how many steps a row has: 4 (a matrix, a place and a tint) or 1 (just a place: such a thing is as its shape is).
# All of that stays from frame to frame, and only what's different is written again: a thing that comes into view gets a row, and keeps it when it goes out of view, because
# the graphics card leaves it out quickly enough. Now and then all rows are written anew, so that there aren't too many of those.
# `sends` says which bytes have changed, from and to, or flags[5] says that all have. flags[4] counts the frames in which there was anything to send, and flags[7] those in which
# there was something new for the sun to see.
fn prepare(w: World) { groups(w); aim(w); choose(w); settled(w) }

fn choose(w: World) {
  let shadow = at(w.look, 20) > 0.0
  let glass = lay_out(w, shadow)
  let kinds = len(w.many)
  let last = w.starts[4 * kinds] or 0           # (where glass begins)
  let solid = last > (w.starts[2 * kinds] or 0)
  let bare = !any_rows(w)
  room(w, last + (if bare { 1 } else { 4 }) * glass)
  let all = (w.flags[3] or 0) != 0
  if (w.flags[6] or 0) != 0 { for b in 0..len(w.lack) { put_int(w.lack, b, 64); put_int(w.sun_lack, b, 64) } }
  let sun = if shadow { sun_walls(w) } else { w.sun_walls }
  let sun_moved = !same(w.sun_walls, sun)
  let moved = !same(w.walls, w.planes)
  let blocks = len(w.known)
  if !shadow { put_int(w.sun_calm, 2, 1) }      # (nobody looks after its rows now)
  let sun_anew = all || shadow && is_time(w.sun_calm, sun_moved, blocks)
  let anew = all || solid && is_time(w.calm, moved, blocks)
  # (when most things change, all of it is sent: then there's no need to know which)
  let most = all || anew || sun_anew || 2 * (w.calm[4] or 0) > blocks || 2 * (w.sun_calm[4] or 0) > blocks
  if let d = w.drawn[0] {
    if shadow { look(w, d, sun, 0, sun_moved, sun_anew, true, !most) }
    if solid { look(w, d, w.planes, 1, moved, anew, !shadow, !most) }
    if !shadow && !solid { var part = 0; for i in 0..len(w.rows) { part = settle_piece(w, i, part) } }
    if moved || sun_moved || anew || sun_anew || any(w.stale) {
      empty(w.runs)
      if shadow { runs_of(w, 0, w.sun_spots, w.sun_calm); if sun_moved || sun_anew || any(w.stale) { put_int(w.flags, 7, (w.flags[7] or 0) + 1) } }
      if solid { runs_of(w, 1, w.spots, w.calm) }
      if glass > 0 { glassy(w, d, last, bare) }
    }
  }
  for i in 0..24 { put_at(w.walls, i, at(w.planes, i)); put_at(w.sun_walls, i, at(sun, i)) }
  for b in 0..blocks { put_int(w.stale, b, 0) }
  put_int(w.flags, 3, 0); put_int(w.flags, 6, 0)
  tell(w, most)
}
fn put_int(xs: [int], i: int, x: int) { try { xs[i] = x } else { } }
fn any(xs: [int]) -> bool { for i in 0..len(xs) { if (xs[i] or 0) != 0 { return true } }; false }
fn same(a: [float], b: [float]) -> bool { for i in 0..len(a) { if at(a, i) != at(b, i) { return false } }; true }
fn any_rows(w: World) -> bool { for r in w.rows { if len(r) > 0 { return true } }; false }

# Where everything goes in `drawn`: what the sun sees, then what the camera sees. First the things that have rows of their own, kind by kind, then those that only have a place.
# After all that comes whatever isn't solid: how many of those there are is given back. Later on, every kind gets room for some more than it has;
# once that isn't enough, all of it is laid out, and written, anew.
fn lay_out(w: World, shadow: bool) -> int {
  let kinds = len(w.many)
  var own = 0
  for r in w.rows { if len(r) > 0 { own += 1 } }
  let bare = len(w.rows) - own
  var glass = 0
  var fits = len(w.starts) == 4 * kinds + 1
  let need: [int] = []
  for v in 0..2 { for f in 0..2 { for k in 0..kinds {
    let clear = at(w.paints, 16 * (w.kinds[2 * k + 1] or 0) + 3) < 1.0
    let lines = (w.shapes[4 * (w.kinds[2 * k] or 0) + 2] or 0) == 1
    let many = if v == 0 && (lines || !shadow) || v == 1 && clear { 0 } else { min(w.many[k] or 0, 1024 * (if f == 0 { own } else { bare })) }
    let steps = if f == 0 { 4 * many } else { many }
    let i = len(need)
    if steps > (w.starts[i + 1] or 0) - (w.starts[i] or 0) { fits = false }
    push(need, steps)
    if v + f == 0 {
      if clear { glass += w.many[k] or 0 }
      let was = w.clear[k] or -1
      let now = if clear { 1 } else { 0 }
      if was != now { fits = false; if was < 0 { push(w.clear, now) } else { put_int(w.clear, k, now) } }
    }
  } } }
  if !fits {
    let more = len(w.starts) > 0
    empty(w.starts)
    var to = 0
    for n in need { push(w.starts, to); to += if n > 0 && more { (n + n / 8 + 256) / 4 * 4 } else { (n + 3) / 4 * 4 } }
    push(w.starts, to)
    put_int(w.flags, 3, 1)
  }
  glass
}
fn room(w: World, n: int) {
  if len(w.drawn) == 0 { push(w.drawn, new_bytes(16 * n)) }
  else { try { let have = len(w.drawn[0]); if have < 16 * n { w.drawn[0] = new_bytes(max(16 * n, have + have / 2)); w.flags[3] = 1 } } else { } }
  fill_ints(w.news, len(w.drawn[0] or w.bare) / 4096 + 1, 0)
}

# Is it time to write all rows anew? A thing that has a row keeps it when it goes out of view, so in the end too many have one. `calm`: how many times 64 things may have done
# that since then, how many frames there was hardly any of it, whether half as many again have a row now, how many there were, and how many times 64 have changed last time.
fn is_time(calm: [int], moved: bool, blocks: int) -> bool {
  let last = calm[4] or 0
  let work = (calm[0] or 0) + last + (if moved { blocks } else { 0 })
  let rested = if moved || last > blocks / 16 { 0 } else { (calm[1] or 0) + 1 }
  put_int(calm, 0, work); put_int(calm, 1, rested)
  work >= 60 * blocks || rested >= 8 && work > blocks / 8 || (calm[2] or 0) != 0
}

# Brings the rows of what's in view within six walls up to date (or writes all of them, if `anew`), for the sun (v is 0) or the camera (1).
# new: the pieces have to be settled before. mark: notes in `news` what was written.
fn look(w: World, d: bytes, walls: [float], v: int, moved: bool, anew: bool, new: bool, mark: bool) {
  let kinds = len(w.many)
  let slots = if v == 0 { w.sun_slots } else { w.slots }
  let spots = if v == 0 { w.sun_spots } else { w.spots }
  let lack = if v == 0 { w.sun_lack } else { w.lack }
  let known = if v == 0 { w.sun_known } else { w.known }
  let boxes = if v == 0 { w.sun_boxes } else { w.boxes }
  let calm = if v == 0 { w.sun_calm } else { w.calm }
  let turned = moved || anew
  if anew {
    for i in 0..len(slots) { try { slots[i] = -1 } else { } }
    for b in 0..len(lack) { try { lack[b] = 64; known[b] = 0 } else { } }
    empty(spots); empty(calm)
    for i in 2 * kinds * v..2 * kinds * (v + 1) { let from = w.starts[i] or 0; push(spots, if from < (w.starts[i + 1] or 0) { from } else { -1 }) }
    for x in [0, 0, 0, -1, 0] { push(calm, x) }
  }
  fill_ints(slots, len(w.px), -1)
  let held = len(w.parent) > 0
  let x = if held { w.wx } else { w.px }
  let y = if held { w.wy } else { w.py }
  let z = if held { w.wz } else { w.pz }
  let reach = if held { w.wr } else { w.reach }
  if turned { box_up(w, x, y, z, reach, slots, lack, known, boxes); which_side(boxes, walls, w.sides, len(known)) }
  var part = 0
  var changes = 0
  for i in 0..len(w.rows) {
    if new { part = settle_piece(w, i, part) }
    if let r = w.rows[i] { if let q = w.places[i] {
      let own = len(r) > 0
      let end = min(16 * i + 16, len(known))
      var b = 16 * i
      while b < end {      # those that have a row and have changed
        let yes = only_renew(w, lack, b)
        var e = b + 1
        while e < end && only_renew(w, lack, e) == yes { e += 1 }
        if yes {
          let a = 64 * b
          let n = min(64 * e, len(w.kind)) - a
          if own { renew_rows(slots, r, d, a, a & 1023, n) } else { renew_places(slots, q, d, a, a & 1023, n) }
          if mark { note(slots, w.news, a, n) }
        }
        b = e
      }
      for b in 16 * i..end {      # those that have none, and may be in view now
        let fresh = (w.stale[b] or 0) == 2
        if fresh { changes += 1; put_int(known, b, 0) }
        let some = lack[b] or 0
        if some > 0 && (turned || fresh) {
          let side = if (known[b] or 0) == 2 { w.sides[b] or 0 } else { 0 }
          if side >= 0 {
            let a = 64 * b
            let n = min(64, len(w.kind) - a)
            if side == 1 { fill_up(w.here, n) } else { inside_walls(x, y, z, reach, walls, w.here, a, n) }
            let left = if own { give_rows(w.here, reach, w.kind, spots, slots, w.news, fresh, r, d, a, a & 1023, n) }
              else { give_places(w.here, reach, w.kind, spots, slots, w.news, kinds, fresh, q, d, a, a & 1023, n) }
            if left != some { put_int(lack, b, left); put_int(known, b, min(known[b] or 0, 1)) }
          }
        }
      }
    } }
  }
  put_int(calm, 4, changes)
}
# Have these 64 things changed in such a way that there's nothing to do but to write the rows anew that they have?
fn only_renew(w: World, lack: [int], b: int) -> bool { let fresh = w.stale[b] or 0; fresh == 1 || fresh == 2 && (lack[b] or 0) == 0 }
fn fill_up(here: [int], n: int) { for j in 0..n { try { here[j] = 1 } else { } } }
# Of every 64 things that have rested for a while, those without a row get a box around them, so that one look tells whether any of them may be in view.
fn box_up(w: World, x: [float], y: [float], z: [float], reach: [float], slots: [int], lack: [int], known: [int], boxes: [float]) {
  for b in 0..len(known) {
    let know = known[b] or 2
    if know < 2 && (lack[b] or 0) > 0 && (w.stale[b] or 0) != 2 && (w.moved[b] or 0) == 0 {
      put_int(known, b, know + 1)
      if know == 1 { box_around(boxes, 6 * b, x, y, z, reach, slots, 64 * b, min(64 * b + 64, len(w.kind))) }
    }
  }
}
# (What's hidden reaches less far than nothing: it doesn't count.)
fn box_around(out: [float], q: int, x: [float], y: [float], z: [float], reach: [float], slots: [int], a: int, e: int) {
  var x0 = 1.0e300; var y0 = 1.0e300; var z0 = 1.0e300
  var x1 = -1.0e300; var y1 = -1.0e300; var z1 = -1.0e300
  for i in a..e { if (slots[i] or 0) < 0 {
    let r = at(reach, i)
    let px = at(x, i); let py = at(y, i); let pz = at(z, i)
    x0 = min(x0, px - r); y0 = min(y0, py - r); z0 = min(z0, pz - r)
    x1 = max(x1, px + r); y1 = max(y1, py + r); z1 = max(z1, pz + r)
  } }
  set3(out, q, v3(0.5 * (x0 + x1), 0.5 * (y0 + y1), 0.5 * (z0 + z1)))
  set3(out, q + 3, v3(0.5 * (x1 - x0), 0.5 * (y1 - y0), 0.5 * (z1 - z0)))
}
# On which side of six walls each box is: 1 inside, -1 outside of one of them, 0 neither.
fn which_side(q: [float], p: [float], out: [int], n: int) {
  for b in 0..n {
    let x = at(q, 6 * b); let y = at(q, 6 * b + 1); let z = at(q, 6 * b + 2)
    let u = at(q, 6 * b + 3); let v = at(q, 6 * b + 4); let t = at(q, 6 * b + 5)
    var side = 1
    for k in 0..6 {
      let far = at(p, 4 * k) * x + at(p, 4 * k + 1) * y + at(p, 4 * k + 2) * z + at(p, 4 * k + 3)
      let wide = abs(at(p, 4 * k)) * u + abs(at(p, 4 * k + 1)) * v + abs(at(p, 4 * k + 2)) * t
      if far + wide < 0.0 { side = -1 } else if far - wide < 0.0 && side == 1 { side = 0 }
    }
    put_int(out, b, side)
  }
}
# Writes to `here` which of these things are in view: 1 or 0.
# A ball is out of view if all of it is on the outer side of one of six walls.
fn inside_walls(x: [float], y: [float], z: [float], reach: [float], p: [float], here: [int], a: int, n: int) {
  for j in 0..n {
    let px = x[a + j] or 0.0
    let py = y[a + j] or 0.0
    let pz = z[a + j] or 0.0
    let out = 0.0 - (reach[a + j] or 0.0)
    let yes = (p[0] or 0.0) * px + (p[1] or 0.0) * py + (p[2] or 0.0) * pz + (p[3] or 0.0) >= out && (p[4] or 0.0) * px + (p[5] or 0.0) * py + (p[6] or 0.0) * pz + (p[7] or 0.0) >= out
      && (p[8] or 0.0) * px + (p[9] or 0.0) * py + (p[10] or 0.0) * pz + (p[11] or 0.0) >= out && (p[12] or 0.0) * px + (p[13] or 0.0) * py + (p[14] or 0.0) * pz + (p[15] or 0.0) >= out
      && (p[16] or 0.0) * px + (p[17] or 0.0) * py + (p[18] or 0.0) * pz + (p[19] or 0.0) >= out && (p[20] or 0.0) * px + (p[21] or 0.0) * py + (p[22] or 0.0) * pz + (p[23] or 0.0) >= out
    try { here[j] = if yes { 1 } else { 0 } } else { }
  }
}
# Things that have a row in `drawn` get it anew.
fn renew_rows(slots: [int], r: bytes, d: bytes, a: int, o: int, n: int) {
  for j in 0..n { try { let to = slots[a + j]; if to >= 0 { copy_bytes(d, 16 * to, r, 64 * (o + j), 64) } } else { } }
}
fn renew_places(slots: [int], r: bytes, d: bytes, a: int, o: int, n: int) {
  for j in 0..n { try { let to = slots[a + j]; if to >= 0 { copy_bytes(d, 16 * to, r, 16 * (o + j), 16) } } else { } }
}
fn note(slots: [int], news: [int], a: int, n: int) { for j in 0..n { try { let to = slots[a + j]; if to >= 0 { news[to >> 8] = 1 } } else { } } }
# Things that are here and have no row in `drawn` yet get one; if `new`, those that have one get it anew. How many still have none, though they aren't hidden, is given back.
# (Places are looked up before anything is written: then nothing can fail halfway.)
fn give_rows(here: [int], reach: [float], kind: [int], spots: [int], slots: [int], news: [int], new: bool, r: bytes, d: bytes, a: int, o: int, n: int) -> int {
  var left = 0
  for j in 0..n {
    let was = slots[a + j] or 0
    if was >= 0 { if new { try {
      let page = news[was >> 8]
      copy_bytes(d, 16 * was, r, 64 * (o + j), 64)
      news[was >> 8] = 1
    } else { } } }
    else if (here[j] or 0) != 0 { try {
      let k = kind[a + j]
      let to = spots[k]
      let page = news[to >> 8]
      copy_bytes(d, 16 * to, r, 64 * (o + j), 64)
      news[to >> 8] = 1; spots[k] = to + 4; slots[a + j] = to
    } else { } }
    else if (reach[a + j] or 0.0) >= 0.0 { left += 1 }
  }
  left
}
# The same for things that only have a place. kinds: how many there are, their parts come after those for rows.
fn give_places(here: [int], reach: [float], kind: [int], spots: [int], slots: [int], news: [int], kinds: int, new: bool, r: bytes, d: bytes, a: int, o: int, n: int) -> int {
  var left = 0
  for j in 0..n {
    let was = slots[a + j] or 0
    if was >= 0 { if new { try {
      let page = news[was >> 8]
      copy_bytes(d, 16 * was, r, 16 * (o + j), 16)
      news[was >> 8] = 1
    } else { } } }
    else if (here[j] or 0) != 0 { try {
      let k = kinds + kind[a + j]
      let to = spots[k]
      let page = news[to >> 8]
      copy_bytes(d, 16 * to, r, 16 * (o + j), 16)
      news[to >> 8] = 1; spots[k] = to + 1; slots[a + j] = to
    } else { } }
    else if (reach[a + j] or 0.0) >= 0.0 { left += 1 }
  }
  left
}
# One call for each part of `drawn` that has rows, for the sun (v is 0) or the camera (1).
fn runs_of(w: World, v: int, spots: [int], calm: [int]) {
  let kinds = len(w.many)
  var rows = 0
  for i in 0..2 * kinds {
    let from = w.starts[2 * kinds * v + i] or 0
    let steps = (spots[i] or 0) - from
    let n = if i < kinds { steps / 4 } else { steps }
    if n > 0 { run(w, if i < kinds { i } else { i - kinds }, from, n, v, if i < kinds { 4 } else { 1 }); rows += n }
  }
  let then = calm[3] or 0
  if then < 0 { put_int(calm, 3, rows) } else if rows > then + then / 2 + 1024 { put_int(calm, 2, 1) }
}
# Which bytes of `drawn` were written, 4096 at a time. What lies close together goes in one go.
fn tell(w: World, all: bool) {
  let n = len(w.news)
  empty(w.sends)
  var i = 0
  while i < n && !all {
    if (w.news[i] or 0) == 0 { i += 1 }
    else {
      let from = i
      var last = i
      while i < n && i <= last + 4 { if (w.news[i] or 0) != 0 { last = i }; i += 1 }
      push(w.sends, 4096 * from); push(w.sends, 4096 * (last + 1))
      i = last + 1
    }
  }
  for k in 0..n { put_int(w.news, k, 0) }
  if all || len(w.sends) > 0 { put_int(w.flags, 4, (w.flags[4] or 0) + 1) }
  put_int(w.flags, 5, if all { 1 } else { 0 })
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
fn run(w: World, k: int, from: int, n: int, when: int, steps: int) {
  let s = 4 * (w.kinds[2 * k] or 0)
  for x in [w.shapes[s] or 0, w.shapes[s + 1] or 0, w.shapes[s + 2] or 0, w.kinds[2 * k + 1] or 0, from, n, when, steps] { push(w.runs, x) }
}

# What isn't solid comes last, the furthest first: how far each thing is, as a number of 24 bits, sorted in two rounds of 12 bits.
# bare: none of them has a row of its own, just a place.
fn glassy(w: World, d: bytes, from: int, bare: bool) {
  let n = len(w.kind)
  fill_ints(w.near, n, 0); fill_ints(w.near2, n, 0)
  let held = len(w.parent) > 0
  let x = if held { w.wx } else { w.px }
  let y = if held { w.wy } else { w.py }
  let z = if held { w.wz } else { w.pz }
  let reach = if held { w.wr } else { w.reach }
  var m = 0
  for i in 0..len(w.rows) {      # how near each thing is that's in view and not solid, with its number
    let a = 1024 * i
    let many = min(1024, n - a)
    inside_walls(x, y, z, reach, w.planes, w.here, a, many)
    m = keys(x, y, z, w.here, w.view, 1.0 / max(0.000001, at(w.camera, 11)), w.kind, w.clear, w.near, a, many, m)
  }
  let low = array(4096, 0)
  let high = array(4096, 0)
  count_keys(w.near, low, high, m)
  move_keys(w.near, w.near2, low, m, 0)
  move_keys(w.near2, w.near, high, m, 12)
  let steps = if bare { 1 } else { 4 }
  var was = -1
  var start = 0
  for j in 0..m {
    let i = (w.near[j] or 0) / 16777216
    let s = w.places[i >> 10] or w.bare
    if bare { try { copy_bytes(d, 16 * (from + j), s, 16 * (i & 1023), 16) } else { } }
    else if let r = w.rows[i >> 10] {
      if len(r) > 0 { one_row(d, 16 * from + 64 * j, r, 64 * (i & 1023), r, 64 * (i & 1023) + 32) } else { one_row(d, 16 * from + 64 * j, w.bare, 0, s, 16 * (i & 1023)) }
    }
    let k = w.kind[i] or 0
    if k != was {
      if was >= 0 { run(w, was, from + steps * start, j - start, 2, steps) }
      was = k
      start = j
    }
  }
  if m > 0 { run(w, was, from + steps * start, m - start, 2, steps) }
  let end = (from + steps * m + 255) / 256
  for b in from / 256..end { put_int(w.news, b, 1) }
}
fn one_row(d: bytes, to: int, r: bytes, q: int, s: bytes, p: int) { try { copy_bytes(d, to, r, q, 64); copy_bytes(d, to + 32, s, p, 16) } else { } }
fn keys(x: [float], y: [float], z: [float], here: [int], v: [float], far: float, kind: [int], clear: [int], near: [int], a: int, n: int, from: int) -> int {
  var m = from
  for j in 0..n {
    let deep = 0.0 - ((v[2] or 0.0) * (x[a + j] or 0.0) + (v[6] or 0.0) * (y[a + j] or 0.0) + (v[10] or 0.0) * (z[a + j] or 0.0) + (v[14] or 0.0))
    let key = (1.0 - max(0.0, min(1.0, deep * far))) * 16777215.0
    if (here[j] or 0) != 0 { try { if clear[kind[a + j]] == 1 { near[m] = (a + j) * 16777216 + floor(key); m += 1 } } else { } }
  }
  m
}
fn count_keys(near: [int], low: [int], high: [int], m: int) {
  for j in 0..m { try { let k = near[j]; low[k & 4095] += 1; high[(k >> 12) & 4095] += 1 } else { } }
  var l = 0
  var h = 0
  for i in 0..4096 { try { let a = low[i]; let b = high[i]; low[i] = l; high[i] = h; l += a; h += b } else { } }
}
fn move_keys(near: [int], near2: [int], spots: [int], m: int, by: int) {
  for j in 0..m { try { let k = near[j]; let s = (k >> by) & 4095; let to = spots[s]; near2[to] = k; spots[s] = to + 1 } else { } }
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

# The first thing that a ray from a place in a direction meets. The things get boxes around them (see `Boxes` below) once nothing has changed for a while; before that, every thing is asked.
fn ray(w: World, from: V3, along: V3) -> Hit {
  let d = unit(along)
  if is_new(w) { settle(w) }
  let found = if in_boxes(w) { search(w, w.order, w.crowd, w.crowd_at, w.ahead, w.whats, w.some, w.begin, from, d) } else { ask_all(w, from, d) }
  if found.thing < 0 { return Hit { thing: -1, far: found.far, place: from, out: v3(0.0, 0.0, 0.0) } }
  let b = seen_from(w, found.thing)
  let s = found.side
  let t = if let f = w.faces[shape_of(w, found.thing)] { v3(at(f, s + 288), at(f, s + 320), at(f, s + 352)) } else { v3(0.0, 0.0, 0.0) }
  Hit { thing: found.thing, far: found.far, place: add(from, scale(d, found.far)), out: unit(add(add(scale(b.a, t.x), scale(b.b, t.y)), scale(b.c, t.z))) }
}
struct Found { far: float, thing: int, side: int }
fn shape_of(w: World, id: int) -> int { w.kinds[2 * (w.kind[id] or 0)] or 0 }
# Has anything changed that `settle` has to see to?
fn is_new(w: World) -> bool { (w.flags[9] or 0) != len(w.kind) || any(w.moved) || any(w.bent) || len(w.parent) > 0 && ((w.flags[0] or 0) != 0 || (w.flags[1] or 0) != len(w.kind)) }

# Goes through what's ahead, the nearest first, until that begins behind what the ray has met already. What's ahead stands in `ahead`, the nearest last, and `whats` says what each is.
fn search(w: World, order: [int], f: [float], rows: [int], ahead: [float], whats: [int], some: [int], begin: [float], from: V3, d: V3) -> Found {
  var near = 1.0 / 0.0
  var thing = -1
  var side = 0
  var k = look_into(f, rows, 0, rows[0] or 0, 0, from, d, near, some, begin, ahead, whats, 0)
  while k > 0 {
    k -= 1
    let c = whats[k] or 0
    if at(ahead, k) >= near { k = 0 }
    else if c & 7 != 0 { k = look_into(f, rows, 0, (c & 7) - 1, c >> 3, from, d, near, some, begin, ahead, whats, k) }
    else {
      let i = order[c >> 3] or 0
      let hit = meets(w, i, from, d, near)
      if hit.which >= 0 && hit.far < near { near = hit.far; side = hit.which; thing = i }
    }
  }
  Found { far: near, thing: thing, side: side }
}
# Asks every thing whose ball the ray goes through: the nearest first, because most of the others are behind what's found there.
fn ask_all(w: World, from: V3, d: V3) -> Found {
  let met: [int] = []
  let begin: [float] = []
  if len(w.parent) > 0 { near_ray(w.wx, w.wy, w.wz, w.wr, from, d, met, begin, len(w.kind)) } else { near_ray(w.px, w.py, w.pz, w.reach, from, d, met, begin, len(w.kind)) }
  var k = 0
  for i in 1..len(begin) { if at(begin, i) < at(begin, k) { k = i } }
  var near = 1.0 / 0.0
  var thing = -1
  var side = 0
  for j in 0..len(met) {
    let i = if j == 0 { k } else if j == k { 0 } else { j }
    if at(begin, i) < near {
      let hit = meets(w, met[i] or 0, from, d, near)
      if hit.which >= 0 && hit.far < near { near = hit.far; side = hit.which; thing = met[i] or 0 }
    }
  }
  Found { far: near, thing: thing, side: side }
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
    if r >= 0.0 && t + r >= 0.0 && tx * tx + ty * ty + tz * tz - t * t <= r * r * 1.000001 { push(met, i); push(begin, t - r) }
  }
}

# Where the ray meets thing i, if that's before `near`, and which triangle that is: -1 if it doesn't.
struct Side { far: float, which: int }
fn meets(w: World, i: int, from: V3, d: V3, near: float) -> Side {
  let s = shape_of(w, i)
  if (w.shapes[4 * s + 2] or 0) == 1 { return Side { far: near, which: -1 } }
  if (w.nets[6 * s] or 0) < 0 { sides_of(w, s) }
  # the ray as the thing itself sees it
  let b = seen_from(w, i)
  let q = sub(from, b.p)
  let o = v3(dot(q, b.a), dot(q, b.b), dot(q, b.c))
  let e = v3(dot(d, b.a), dot(d, b.b), dot(d, b.c))
  let same = at(w.backs, 14 * i + 12)
  let long = if same > 0.0 { same } else { length(e) }
  if !(long > 0.0) { return Side { far: near, which: -1 } }
  let short = if same > 0.0 { at(w.backs, 14 * i + 13) } else { 1.0 / long }
  let both = at(w.paints, 16 * (w.kinds[2 * (w.kind[i] or 0) + 1] or 0) + 6) > 0.0
  let hit = if let f = w.faces[s] { search_sides(f, w.nets, 6 * s, w.ahead2, w.whats2, w.some, w.begin, o, scale(e, short), both, near * long) } else { Side { far: near, which: -1 } }
  Side { far: hit.far * short, which: hit.which }
}
# The same as `search`, for the triangles of a shape.
fn search_sides(f: [float], rows: [int], first: int, ahead: [float], whats: [int], some: [int], begin: [float], o: V3, d: V3, both: bool, near: float) -> Side {
  var best = near
  var which = -1
  var k = look_into(f, rows, first, rows[first] or 0, 0, o, d, best, some, begin, ahead, whats, 0)
  while k > 0 {
    k -= 1
    let c = whats[k] or 0
    if at(ahead, k) >= best { k = 0 }
    else if c & 7 != 0 { k = look_into(f, rows, first, (c & 7) - 1, c >> 3, o, d, best, some, begin, ahead, whats, k) }
    else {
      let hit = first_side(f, 384 * (c >> 3), o, d, 1.0, best)
      if hit.far < best { best = hit.far; which = hit.which }
      if both {
        let back = first_side(f, 384 * (c >> 3), o, scale(d, -1.0), -1.0, best)
        if back.far < best { best = back.far; which = back.which }
      }
    }
  }
  Side { far: best, which: which }
}
# What turns a place in the world into one as thing i sees it: how far it is from p along a, b and c. Remembered as long as nothing changes, once the things have boxes: 14 numbers
# for each, the last two for things that are as large one way as any other. They say how much longer every way is in there, and the same the other way round.
fn seen_from(w: World, i: int) -> Frame {
  let q = 14 * i
  let f = w.backs
  if at(f, q) != 0.0 || at(f, q + 1) != 0.0 || at(f, q + 2) != 0.0 { return Frame { a: point_at(f, q), b: point_at(f, q + 3), c: point_at(f, q + 6), p: point_at(f, q + 9) } }
  let g = frame_of(w, i)
  let bc = cross(g.b, g.c)
  let det = dot(g.a, bc)
  let b = Frame { a: scale(bc, 1.0 / det), b: scale(cross(g.c, g.a), 1.0 / det), c: scale(cross(g.a, g.b), 1.0 / det), p: g.p }
  if q < len(f) {
    set3(f, q, b.a); set3(f, q + 3, b.b); set3(f, q + 6, b.c); set3(f, q + 9, b.p)
    let long = length(b.a)
    let less = 1.0e-13 * long
    if abs(length(b.b) - long) <= less && abs(length(b.c) - long) <= less && abs(dot(b.a, b.b)) <= less * long && abs(dot(b.b, b.c)) <= less * long && abs(dot(b.c, b.a)) <= less * long { put_at(f, q + 12, long); put_at(f, q + 13, 1.0 / long) }
  }
  b
}

# Boxes for rays. Of many balls, 32 that are next to each other have a box around them, 32 of those boxes one around them, and so on, until there are no more than 32.
# `f` holds the balls, 32 at a time: the x of their middles, the y, the z, and how large they are. Then the boxes, 32 at a time: where they begin in x, y and z, and where they end.
# `rows` has six numbers for that, from `first` on: how many rows of boxes there are, then where in f the balls begin, the boxes around them, the boxes around those, and so on.
# This looks at 32 of them, number b in that row, and puts whatever the ray enters before `near` into `ahead`, the nearest last. `whats` says what it is: 0 for a ball,
# 1 for a box around balls, 2 for a box around those, and 8 times its number. There are k in `ahead`, and it gives back how many there are then.
fn look_into(f: [float], rows: [int], first: int, row: int, b: int, o: V3, d: V3, near: float, some: [int], begin: [float], ahead: [float], whats: [int], k: int) -> int {
  let from = rows[first + 1 + row] or 0
  let m = if row == 0 { balls_ahead(f, from + 160 * b, o, d, near, some, begin) } else { boxes_ahead(f, from + 192 * b, o, d, near, some, begin) }
  line_up(ahead, whats, k, some, begin, m, row + 256 * b)
}
fn line_up(ahead: [float], whats: [int], k: int, some: [int], begin: [float], m: int, first: int) -> int {
  if len(ahead) < k + m { fill(ahead, k + 64, 0.0); fill_ints(whats, k + 64, 0) }
  var e = k
  for i in 0..m {
    let t = at(begin, i)
    var j = e
    while j > 0 && at(ahead, j - 1) < t { put_at(ahead, j, at(ahead, j - 1)); put_int(whats, j, whats[j - 1] or 0); j -= 1 }
    put_at(ahead, j, t); put_int(whats, j, first + 8 * (some[i] or 0))
    e += 1
  }
  e
}
fn balls_ahead(f: [float], a: int, o: V3, d: V3, near: float, some: [int], begin: [float]) -> int {
  let ox = o.x; let oy = o.y; let oz = o.z
  let dx = d.x; let dy = d.y; let dz = d.z
  var m = 0
  for j in 0..32 {
    let r = f[a + 96 + j] or 0.0
    let x = (f[a + j] or 0.0) - ox
    let y = (f[a + 32 + j] or 0.0) - oy
    let z = (f[a + 64 + j] or 0.0) - oz
    let t = x * dx + y * dy + z * dz
    let c = (f[a + 128 + j] or 0.0) - (x * x + y * y + z * z - t * t)
    if c >= 0.0 && t + r >= 0.0 && t - r < near { let g = t - root(c); if g < near { try { some[m] = j; begin[m] = g; m += 1 } else { } } }
  }
  m
}
fn boxes_ahead(f: [float], a: int, o: V3, d: V3, near: float, some: [int], begin: [float]) -> int {
  let ox = o.x; let oy = o.y; let oz = o.z
  let dx = slowness(d.x); let dy = slowness(d.y); let dz = slowness(d.z)
  # where it gets in, and where it gets out again: that depends on which way it goes
  let x0 = if dx < 0.0 { a + 96 } else { a }
  let y0 = if dy < 0.0 { a + 128 } else { a + 32 }
  let z0 = if dz < 0.0 { a + 160 } else { a + 64 }
  let x1 = 2 * a + 96 - x0
  let y1 = 2 * a + 160 - y0
  let z1 = 2 * a + 224 - z0
  var m = 0
  for j in 0..32 {
    let ax = ((f[x0 + j] or 0.0) - ox) * dx
    let ay = ((f[y0 + j] or 0.0) - oy) * dy
    let az = ((f[z0 + j] or 0.0) - oz) * dz
    let bx = ((f[x1 + j] or 0.0) - ox) * dx
    let by = ((f[y1 + j] or 0.0) - oy) * dy
    let bz = ((f[z1 + j] or 0.0) - oz) * dz
    let axy = if ax > ay { ax } else { ay }
    let into = if axy > az { axy } else { az }
    let bxy = if bx < by { bx } else { by }
    let out = if bxy < bz { bxy } else { bz }
    if into <= out && out >= 0.0 && into < near { try { some[m] = j; begin[m] = into; m += 1 } else { } }
  }
  m
}
# How long it takes to get one further.
fn slowness(d: float) -> float { if abs(d) < 1.0e-200 { 1.0e200 } else { 1.0 / d } }

# The boxes around n balls, which stand in f from `at_` on
fn boxes_around(f: [float], rows: [int], first: int, at_: int, n: int) {
  put_int(rows, first + 1, at_)
  var many = n
  var row = 0
  while many > 32 {
    let from = rows[first + 1 + row] or 0
    many = (many + 31) / 32
    let to = new_boxes(f, many)
    for b in 0..many {
      var lo = v3(1.0 / 0.0, 1.0 / 0.0, 1.0 / 0.0)
      var hi = scale(lo, -1.0)
      for j in 0..32 {
        if row == 0 {
          let q = from + 160 * b + j
          let r = at(f, q + 96)
          if r >= 0.0 {
            let p = v3(at(f, q), at(f, q + 32), at(f, q + 64))
            lo = lower(lo, sub(p, v3(r, r, r))); hi = higher(hi, add(p, v3(r, r, r)))
          }
        } else {
          let q = from + 192 * b + j
          lo = lower(lo, v3(at(f, q), at(f, q + 32), at(f, q + 64))); hi = higher(hi, v3(at(f, q + 96), at(f, q + 128), at(f, q + 160)))
        }
      }
      put_box(f, to, b, lo, hi)
    }
    row += 1
    put_int(rows, first + 1 + row, to)
  }
  put_int(rows, first, row)
}
# Room for so many boxes at the end of f, 32 at a time, all of them empty: they end before they begin. Gives back where they are.
fn new_boxes(f: [float], many: int) -> int {
  let to = len(f)
  for i in 0..192 * ((many + 31) / 32) { push(f, if i / 96 % 2 == 0 { 1.0 / 0.0 } else { -1.0 / 0.0 }) }
  to
}
# (a little larger than it has to be: the sums that ask for it aren't exact)
fn put_box(f: [float], from: int, i: int, lo: V3, hi: V3) {
  let more = 0.000001 * (abs(lo.x) + abs(hi.x) + abs(lo.y) + abs(hi.y) + abs(lo.z) + abs(hi.z))
  let q = from + 192 * (i / 32) + i % 32
  put32(f, q, sub(lo, v3(more, more, more))); put32(f, q + 96, add(hi, v3(more, more, more)))
}
fn put32(xs: [float], i: int, p: V3) { put_at(xs, i, p.x); put_at(xs, i + 32, p.y); put_at(xs, i + 64, p.z) }
# (what's no number changes nothing)
fn lower(a: V3, p: V3) -> V3 { v3(if p.x < a.x { p.x } else { a.x }, if p.y < a.y { p.y } else { a.y }, if p.z < a.z { p.z } else { a.z }) }
fn higher(a: V3, p: V3) -> V3 { v3(if p.x > a.x { p.x } else { a.x }, if p.y > a.y { p.y } else { a.y }, if p.z > a.z { p.z } else { a.z }) }

# Do the things have boxes around them that are still right? They get some when nothing has changed for a hundred rays: until then it's quicker to ask every thing.
fn in_boxes(w: World) -> bool {
  let now = w.flags[8] or 0
  if (w.rays[0] or 0) != now { put_int(w.rays, 0, now); put_int(w.rays, 1, 0); if len(w.backs) > 0 { empty_floats(w.backs) } }
  let many = (w.rays[1] or 0) + 1
  put_int(w.rays, 1, many)
  if many == 100 { box_things(w) }
  many >= 100
}
fn empty_floats(xs: [float]) { try { while len(xs) > 0 { let x = pop(xs) } } else { } }
fn box_things(w: World) {
  let held = len(w.parent) > 0
  let x = if held { w.wx } else { w.px }
  let y = if held { w.wy } else { w.py }
  let z = if held { w.wz } else { w.pz }
  let reach = if held { w.wr } else { w.reach }
  let ids: [int] = []
  for i in 0..len(w.kind) { if at(reach, i) >= 0.0 && abs(at(x, i)) + abs(at(y, i)) + abs(at(z, i)) < 1.0e300 { push(ids, i) } }
  by_place(x, y, z, ids)
  empty(w.order)
  for i in ids { push(w.order, i) }
  empty_floats(w.crowd)
  let n = len(ids)
  for b in 0..(n + 31) / 32 {
    for j in 0..32 { push(w.crowd, if let i = ids[32 * b + j] { at(x, i) } else { 1.0e300 }) }
    for j in 0..32 { push(w.crowd, if let i = ids[32 * b + j] { at(y, i) } else { 1.0e300 }) }
    for j in 0..32 { push(w.crowd, if let i = ids[32 * b + j] { at(z, i) } else { 1.0e300 }) }
    for j in 0..32 { push(w.crowd, if let i = ids[32 * b + j] { at(reach, i) } else { -1.0 }) }
    for j in 0..32 { push(w.crowd, if let i = ids[32 * b + j] { at(reach, i) * at(reach, i) * 1.000001 } else { -1.0 }) }
  }
  boxes_around(w.crowd, w.crowd_at, 0, 0, n)
  fill(w.backs, 14 * len(w.kind), 0.0)
}
# Puts them into an order in which 32 next to each other are close together: by x into slices, each slice by y into rows, and each row by z.
fn by_place(x: [float], y: [float], z: [float], ids: [int]) {
  let cells = (len(ids) + 31) / 32
  var slices = 1
  while slices * slices * slices < cells { slices += 1 }
  let slice = (cells + slices - 1) / slices or 1
  var rows = 1
  while rows * rows < slice { rows += 1 }
  let row = (slice + rows - 1) / rows or 1
  sort_parts(x, ids, 32 * cells, 32 * cells)
  sort_parts(y, ids, 32 * slice, 32 * slice)
  sort_parts(z, ids, 32 * slice, 32 * row)
}
# Sorts them by x, but each row of each slice by itself.
fn sort_parts(x: [float], ids: [int], slice: int, row: int) {
  var lo = 1.0 / 0.0
  var hi = -1.0 / 0.0
  for i in ids { lo = min(lo, at(x, i)); hi = max(hi, at(x, i)) }
  let f = over(32767.0, hi - lo)
  let keys: [int] = []
  let more = (slice + row - 1) / row or 1
  for j in 0..len(ids) {
    let i = ids[j] or 0
    let part = j / slice * more + j % slice / row or 0
    push(keys, part * 274877906944 + floor((at(x, i) - lo) * f) * 8388608 + i)
  }
  sort(keys)
  for j in 0..len(ids) { put_int(ids, j, (keys[j] or 0) & 8388607) }
}

# What a ray needs to know about a shape, made when the first one comes near. Its triangles, 32 at a time, 384 numbers each: the x of the 32 first corners, the y, the z, then the same
# for the way from there to the second corner, for the way to the third, and for what stands upright on both (`cross`). Then the balls that such groups fit into, and boxes around those.
fn sides_of(w: World, s: int) {
  let t = w.tris[s] or w.bare
  let v = w.verts[s] or w.bare
  let first = w.shapes[4 * s + 3] or 0
  let many = len(t) / 12
  let n = (many + 31) / 32
  let balls = 384 * n
  let out = array(balls + 160 * ((n + 31) / 32), 0.0)
  for g in n..32 * ((n + 31) / 32) { put_ball(out, balls, g, v3(1.0e300, 1.0e300, 1.0e300), -1.0) }
  for g in 0..n {
    let b = 384 * g
    let m = min(32, many - 32 * g)
    var lo = v3(1.0 / 0.0, 1.0 / 0.0, 1.0 / 0.0)
    var hi = scale(lo, -1.0)
    for j in 0..m {
      let p0 = corner_of(v, t, 3 * (32 * g + j), first)
      let p1 = corner_of(v, t, 3 * (32 * g + j) + 1, first)
      let p2 = corner_of(v, t, 3 * (32 * g + j) + 2, first)
      lo = lower(lower(lower(lo, p0), p1), p2)
      hi = higher(higher(higher(hi, p0), p1), p2)
      put32(out, b + j, p0); put32(out, b + 96 + j, sub(p1, p0)); put32(out, b + 192 + j, sub(p2, p0)); put32(out, b + 288 + j, cross(sub(p1, p0), sub(p2, p0)))
    }
    let c = scale(add(lo, hi), 0.5)
    var far = 0.0
    for j in 0..m {
      let p = sub(v3(at(out, b + j), at(out, b + 32 + j), at(out, b + 64 + j)), c)
      let p1 = add(p, v3(at(out, b + 96 + j), at(out, b + 128 + j), at(out, b + 160 + j)))
      let p2 = add(p, v3(at(out, b + 192 + j), at(out, b + 224 + j), at(out, b + 256 + j)))
      for x in [dot(p, p), dot(p1, p1), dot(p2, p2)] { if x > far { far = x } }
    }
    put_ball(out, balls, g, c, root(far) * 1.000001)
  }
  boxes_around(out, w.nets, 6 * s, balls, n)
  try { w.faces[s] = out } else { }
}
fn put_ball(f: [float], from: int, i: int, p: V3, r: float) { let q = from + 160 * (i / 32) + i % 32; put32(f, q, p); put_at(f, q + 96, r); put_at(f, q + 128, r * abs(r) * 1.000001) }
fn corner_of(v: bytes, t: bytes, i: int, first: int) -> V3 { let k = 32 * ((read_i32(t, 4 * i) or first) - first); v3(read_f32(v, k) or 0.0, read_f32(v, k + 4) or 0.0, read_f32(v, k + 8) or 0.0) }

# The first of the 32 triangles from b on that the ray meets before `near`, if there is one. It sees only those that turn to it; with `way` -1.0 and e the other way round, only those that turn away.
fn first_side(f: [float], b: int, o: V3, e: V3, way: float, near: float) -> Side {
  let ox = o.x; let oy = o.y; let oz = o.z
  let ex = e.x; let ey = e.y; let ez = e.z
  var best = near
  var which = -1
  for j in 0..32 {
    let x = ox - (f[b + j] or 0.0)
    let y = oy - (f[b + 32 + j] or 0.0)
    let z = oz - (f[b + 64 + j] or 0.0)
    let nx = f[b + 288 + j] or 0.0; let ny = f[b + 320 + j] or 0.0; let nz = f[b + 352 + j] or 0.0
    let g = nx * ex + ny * ey + nz * ez
    let hx = y * ez - z * ey
    let hy = z * ex - x * ez
    let hz = x * ey - y * ex
    let p = (f[b + 192 + j] or 0.0) * hx + (f[b + 224 + j] or 0.0) * hy + (f[b + 256 + j] or 0.0) * hz
    let q = (f[b + 96 + j] or 0.0) * hx + (f[b + 128 + j] or 0.0) * hy + (f[b + 160 + j] or 0.0) * hz
    if g < 0.0 && p >= 0.0 && q <= 0.0 && q - p >= g {
      let far = -way * (x * nx + y * ny + z * nz) / g
      if far > 0.0 && far < best { best = far; which = b + j }
    }
  }
  Side { far: best, which: which }
}

# ---- models from files ----

# JSON, read once into lists: for each value what it is (0 object, 1 list, 2 text, 3 number, 4 yes, 5 no, 6 nothing), where it stands in the text, and which value comes after it and
# everything in it. An object holds a text, its value, a text, its value and so on.
struct Json { text: bytes, sort: [int], from: [int], to: [int], next: [int] }

fn blank(b: bytes, at: int) -> int { var i = at; while i < len(b) && (b[i] or 0) <= 32 { i += 1 }; i }
fn json_value(d: Json, at: int) -> int <fails> {
  let b = d.text
  let i = blank(b, at)
  let c = b[i]
  let me = len(d.sort)
  push(d.sort, 6); push(d.from, i); push(d.to, i); push(d.next, me)
  var e = i + 1
  if c == 123 || c == 91 {
    let close = c + 2
    d.sort[me] = if c == 123 { 0 } else { 1 }
    e = blank(b, e)
    if b[e] != close {
      while true {
        if c == 123 { e = json_value(d, e); e = blank(b, e); if b[e] != 58 { fail }; e += 1 }
        e = blank(b, json_value(d, e))
        if b[e] == close { break }
        if b[e] != 44 { fail }
        e += 1
      }
    }
    e += 1
  } else if c == 34 {
    d.sort[me] = 2
    while (b[e] or 34) != 34 { e += if b[e] == 92 { 2 } else { 1 } }
    if e >= len(b) { fail }
    e += 1
  } else {
    d.sort[me] = if c == 116 { 4 } else if c == 102 { 5 } else if c == 110 { 6 } else { 3 }
    while !ends_value(b[e] or 0) { e += 1 }
  }
  d.to[me] = e
  d.next[me] = len(d.sort)
  e
}
fn ends_value(c: int) -> bool { c <= 32 || c == 44 || c == 93 || c == 125 }
fn json_of(text: bytes) -> Json { let d = Json { text: text, sort: [], from: [], to: [], next: [] }; try { let end = json_value(d, 0) } else { }; d }
# What stands under a name in an object, or -1.
fn field(d: Json, i: int, name: str) -> int {
  if i < 0 || (d.sort[i] or 1) != 0 { return -1 }
  let want = bytes_of(name)
  let end = d.next[i] or 0
  var k = i + 1
  while k < end {
    if same_name(d, k, want) { return k + 1 }
    k = d.next[k + 1] or end
  }
  -1
}
fn same_name(d: Json, k: int, want: bytes) -> bool {
  let from = (d.from[k] or 0) + 1
  if (d.to[k] or 0) - 1 - from != len(want) { return false }
  for i in 0..len(want) { if (d.text[from + i] or 0) != (want[i] or 1) { return false } }
  true
}
# Where everything in a list stands.
fn items(d: Json, i: int) -> [int] {
  let out: [int] = []
  if i < 0 || (d.sort[i] or 0) != 1 { return out }
  let end = d.next[i] or 0
  var k = i + 1
  while k < end { push(out, k); k = d.next[k] or end }
  out
}
fn number(d: Json, i: int, if_none: float) -> float {
  if i < 0 || (d.sort[i] or 0) != 3 { return if_none }
  to_float(text(slice(d.text, d.from[i] or 0, d.to[i] or 0) or new_bytes(0))) or if_none
}
fn whole(d: Json, i: int, if_none: int) -> int { let x = number(d, i, float(if_none)); if abs(x) < 1.0e15 { floor(x) } else { if_none } }
fn yes(d: Json, i: int) -> bool { i >= 0 && (d.sort[i] or 5) == 4 }
fn word(d: Json, i: int) -> str { if i < 0 || (d.sort[i] or 0) != 2 { "" } else { plainly(text(slice(d.text, (d.from[i] or 0) + 1, (d.to[i] or 1) - 1) or new_bytes(0))) } }
# Some signs are written in another way: \" and \\, and \u00e9 for é.
fn plainly(s: str) -> str {
  let parts = split(s, "\\")
  var out = parts[0] or ""
  var i = 1
  while i < len(parts) {
    let part = parts[i] or ""
    let c = slice(part, 0, 1) or ""
    if c == "" { out += "\\"; i += 1; out += parts[i] or "" }      # (two of them in a row stand for one)
    else if c == "u" {
      let a = hex_of(part)
      let b = if a >= 0xd800 && a < 0xdc00 { hex_of(parts[i + 1] or "") } else { 0 }
      if b >= 0xdc00 { i += 1; out += char(0x10000 + (a - 0xd800) * 1024 + b - 0xdc00) } else { out += char(a) }      # (signs beyond 65535 are written as two)
      let rest = parts[i] or ""
      out += slice(rest, 5, len(rest)) or ""
    } else {
      out += if c == "n" { "\n" } else if c == "t" { "\t" } else if c == "r" || c == "b" || c == "f" { "" } else { c }
      out += slice(part, 1, len(part)) or ""
    }
    i += 1
  }
  out
}
fn hex_of(part: str) -> int {
  let b = bytes_of(part)
  var x = 0
  for k in 1..5 { let c = b[k] or 48; x = 16 * x + (if c <= 57 { c - 48 } else { (c | 32) - 87 }) }
  x
}

# A .glb file: its text part, its numbers, and where each of the things that the text lists stands in it.
struct Glb { doc: Json, bin: bytes, views: [int], reads: [int], meshes: [int], nodes: [int], paints: [int], textures: [int], images: [int], samplers: [int], scans: [int] }
fn is_model(file: bytes) -> bool <pure> { (read_i32(file, 0) or 0) == 0x46546c67 && (read_i32(file, 4) or 0) == 2 && (read_i32(file, 16) or 0) == 0x4e4f534a }
fn is_packed(file: bytes) -> bool <pure> {
  let s = text(slice(file, 20, 20 + (read_i32(file, 12) or 0)) or new_bytes(0))
  let from = find(s, "\"extensionsRequired\"") or len(s)
  let end = from + (find(slice(s, from, len(s)) or "", "]") or 0)
  let needs = slice(s, from, end) or ""
  for name in ["draco", "meshopt", "basisu"] { if (find(needs, name) or -1) >= 0 { return true } }
  false
}
fn open_glb(file: bytes) -> Glb {
  let long = read_i32(file, 12) or 0
  let d = json_of(slice(file, 20, 20 + long) or new_bytes(0))
  let at = 20 + long
  let bin = if (read_i32(file, at + 4) or 0) == 0x004e4942 { slice(file, at + 8, at + 8 + (read_i32(file, at) or 0)) or new_bytes(0) } else { new_bytes(0) }
  let images = items(d, field(d, 0, "images"))
  Glb {
    doc: d, bin: bin, views: items(d, field(d, 0, "bufferViews")), reads: items(d, field(d, 0, "accessors")), meshes: items(d, field(d, 0, "meshes")), nodes: items(d, field(d, 0, "nodes")),
    paints: items(d, field(d, 0, "materials")), textures: items(d, field(d, 0, "textures")), images: images, samplers: items(d, field(d, 0, "samplers")), scans: array(len(images), -1)
  }
}

# Numbers in a file: `many` rows of `wide` numbers each, a row every `step` bytes from `at` on. `sort` is how a number is written; `even`: a whole number stands for one between 0 (or -1) and 1.
struct Row { at: int, step: int, many: int, wide: int, sort: int, even: bool }
fn no_row() -> Row { Row { at: 0, step: 0, many: 0, wide: 0, sort: 0, even: false } }
fn long_of(sort_: int) -> int { if sort_ == 5120 || sort_ == 5121 { 1 } else if sort_ == 5122 || sort_ == 5123 { 2 } else { 4 } }
fn row_of(g: Glb, i: int) -> Row {
  let a = g.reads[i] or -1
  let v = g.views[whole(g.doc, field(g.doc, a, "bufferView"), -1)] or -1
  if a < 0 || v < 0 { return no_row() }
  let kind = word(g.doc, field(g.doc, a, "type"))
  let wide = if kind == "SCALAR" { 1 } else if kind == "VEC2" { 2 } else if kind == "VEC3" { 3 } else if kind == "VEC4" { 4 } else { 16 }
  let sort_ = whole(g.doc, field(g.doc, a, "componentType"), 5126)
  let row = Row {
    at: whole(g.doc, field(g.doc, v, "byteOffset"), 0) + whole(g.doc, field(g.doc, a, "byteOffset"), 0), step: whole(g.doc, field(g.doc, v, "byteStride"), wide * long_of(sort_)),
    many: whole(g.doc, field(g.doc, a, "count"), 0), wide: wide, sort: sort_, even: yes(g.doc, field(g.doc, a, "normalized"))
  }
  # (a row that goes on beyond the end of the file counts for nothing)
  if row.at < 0 || row.step <= 0 || row.many < 0 || row.many > len(g.bin) || row.at + row.step * (row.many - 1) + wide * long_of(sort_) > len(g.bin) { no_row() } else { row }
}
fn byte_at(b: bytes, i: int) -> int <pure> { b[i] or 0 }
fn whole_at(b: bytes, i: int, sort_: int) -> int {
  if sort_ == 5125 { (read_i32(b, i) or 0) & 0xffffffff }
  else if sort_ == 5123 { byte_at(b, i) + 256 * byte_at(b, i + 1) }
  else if sort_ == 5122 { let x = byte_at(b, i) + 256 * byte_at(b, i + 1); if x > 32767 { x - 65536 } else { x } }
  else if sort_ == 5121 { byte_at(b, i) }
  else { let x = byte_at(b, i); if x > 127 { x - 256 } else { x } }
}
fn largest_of(sort_: int) -> float { if sort_ == 5121 { 255.0 } else if sort_ == 5123 { 65535.0 } else if sort_ == 5120 { 127.0 } else { 32767.0 } }
fn read_at(b: bytes, r: Row, i: int, k: int) -> float {
  if i >= r.many || k >= r.wide { return 0.0 }
  let at = r.at + r.step * i + k * long_of(r.sort)
  if r.sort == 5126 { read_f32(b, at) or 0.0 } else { let x = float(whole_at(b, at, r.sort)); if r.even { max(x / largest_of(r.sort), -1.0) } else { x } }
}
fn read3(b: bytes, r: Row, i: int) -> V3 { v3(read_at(b, r, i, 0), read_at(b, r, i, 1), read_at(b, r, i, 2)) }

# The corners that a triangle, or a line, is between: number k of all of them.
fn sides_in(g: Glb, prim: int, n: int) -> [int] {
  let out: [int] = []
  let i = whole(g.doc, field(g.doc, prim, "indices"), -1)
  if i < 0 { for k in 0..n { push(out, k) }; return out }
  let r = row_of(g, i)
  for k in 0..r.many { let x = whole_at(g.bin, r.at + r.step * k, r.sort); push(out, if x >= 0 && x < n { x } else { 0 }) }
  out
}
# Strips and fans become triangles of their own, lines that go on become pieces.
fn single_sides(at: [int], mode: int) -> [int] {
  let n = len(at)
  let out: [int] = []
  if mode == 5 { for i in 0..n - 2 { let odd = i % 2; for k in [i, i + 1 + odd, i + 2 - odd] { push(out, at[k] or 0) } } }
  else if mode == 6 { for i in 0..n - 2 { for k in [i + 1, i + 2, 0] { push(out, at[k] or 0) } } }
  else if mode == 3 || mode == 2 { for i in 0..n - 1 { push(out, at[i] or 0); push(out, at[i + 1] or 0) }; if mode == 2 && n > 1 { push(out, at[n - 1] or 0); push(out, at[0] or 0) } }
  else { for i in 0..(if mode == 1 { n / 2 * 2 } else { n / 3 * 3 }) { push(out, at[i] or 0) } }
  out
}
# One part of a mesh as a shape. Without directions of its own, every side is flat.
fn shape_in(w: World, g: Glb, prim: int) -> int {
  let its = field(g.doc, prim, "attributes")
  let p = row_of(g, whole(g.doc, field(g.doc, its, "POSITION"), -1))
  let q = row_of(g, whole(g.doc, field(g.doc, its, "NORMAL"), -1))
  let u = row_of(g, whole(g.doc, field(g.doc, its, "TEXCOORD_0"), -1))
  let mode = whole(g.doc, field(g.doc, prim, "mode"), 4)
  let at = single_sides(sides_in(g, prim, p.many), mode)
  let lined = mode >= 1 && mode <= 3
  let n = len(at)
  let first = corners(w)
  let flat = q.many == 0 && !lined
  let many = if flat { n } else { p.many }
  let v = new_bytes(32 * many)
  let t = new_bytes(4 * n)
  if flat {
    for i in 0..n / 3 {
      let a = read3(g.bin, p, at[3 * i] or 0); let b = read3(g.bin, p, at[3 * i + 1] or 0); let c = read3(g.bin, p, at[3 * i + 2] or 0)
      let d = unit(cross(sub(c, b), sub(a, b)))
      for k in 0..3 { let j = at[3 * i + k] or 0; corner(v, 3 * i + k, if k == 0 { a } else if k == 1 { b } else { c }, d, read_at(g.bin, u, j, 0), read_at(g.bin, u, j, 1)) }
      tri(t, i, first + 3 * i, first + 3 * i + 1, first + 3 * i + 2)
    }
  } else {
    for i in 0..many { corner(v, i, read3(g.bin, p, i), read3(g.bin, q, i), read_at(g.bin, u, i, 0), read_at(g.bin, u, i, 1)) }
    for i in 0..n { try { write_i32(t, 4 * i, first + at[i]) } else { } }
  }
  shape(w, v, t, if lined { 1 } else { 0 })
}

# The picture that a part of a paint names (-1: none), as the file says it should be read; plain: 1 if it stands for numbers. Places in a picture other than the first ones that a
# corner has don't count.
fn picture_in(w: World, g: Glb, part: int, plain: int) -> int {
  let d = g.doc
  let moved = field(d, field(d, part, "extensions"), "KHR_texture_transform")
  if part < 0 || whole(d, field(d, moved, "texCoord"), whole(d, field(d, part, "texCoord"), 0)) != 0 { return -1 }
  let t = g.textures[whole(d, field(d, part, "index"), -1)] or -1
  let more = field(d, t, "extensions")
  let i = whole(d, field(d, t, "source"), whole(d, field(d, field(d, more, "EXT_texture_webp"), "source"), whole(d, field(d, field(d, more, "EXT_texture_avif"), "source"), -1)))
  if i < 0 || i >= len(g.images) { return -1 }
  if (g.scans[i] or -1) < 0 {
    let v = g.views[whole(d, field(d, g.images[i] or -1, "bufferView"), -1)] or -1
    let from = whole(d, field(d, v, "byteOffset"), 0)
    let file = slice(g.bin, from, from + whole(d, field(d, v, "byteLength"), 0)) or new_bytes(0)
    if v < 0 || len(file) == 0 { return -1 }
    put_int(g.scans, i, len(w.scans))
    push(w.scans, file)
  }
  let s = g.samplers[whole(d, field(d, t, "sampler"), -1)] or -1
  let ends = whole(d, field(d, s, "wrapS"), 10497)
  let ends_up = whole(d, field(d, s, "wrapT"), 10497)
  let how = 2 + plain + (if ends == 33071 { 4 } else if ends == 33648 { 8 } else { 0 }) + (if ends_up == 33071 { 16 } else if ends_up == 33648 { 32 } else { 0 })
  picture_of(w, 0, 0, g.scans[i] or 0, how + (if whole(d, field(d, s, "magFilter"), 9729) == 9728 { 64 } else { 0 }))
}
# Where its pictures lie on a paint, if the file says so.
fn lay_in(w: World, d: Json, p: int, part: int) {
  let moved = field(d, field(d, part, "extensions"), "KHR_texture_transform")
  if moved < 0 { return }
  let by = field(d, moved, "offset")
  let size_ = field(d, moved, "scale")
  put_at(w.paints, 16 * p + 12, number(d, nth(d, size_, 0), 1.0)); put_at(w.paints, 16 * p + 13, number(d, nth(d, size_, 1), 1.0))
  slide(w, p, number(d, nth(d, by, 0), 0.0), number(d, nth(d, by, 1), 0.0), number(d, field(d, moved, "rotation"), 0.0))
}

# The paint that number i of the file's list stands for. (-1: what a mesh without one gets.) Colours in there are light, not 0xRRGGBB.
fn paint_in(w: World, g: Glb, i: int) -> int {
  let p = paint(w, 0xffffff)
  let d = g.doc
  let m = g.paints[i] or -1
  if m < 0 { metal(w, p, 1.0); return p }
  let real = field(d, m, "pbrMetallicRoughness")
  let color = field(d, real, "baseColorFactor")
  set3(w.paints, 16 * p, three_in(d, color, 1.0))
  let way = word(d, field(d, m, "alphaMode"))
  let k = number(d, nth(d, color, 3), 1.0)
  if way == "BLEND" { solid(w, p, min(k, 0.99999)); map_at(w, p, 9, 1.0) }      # (never quite solid: its picture may not be, either)
  if way == "MASK" { cut_out(w, p, over(number(d, field(d, m, "alphaCutoff"), 0.5), k)) }
  rough(w, p, number(d, field(d, real, "roughnessFactor"), 1.0))
  metal(w, p, number(d, field(d, real, "metallicFactor"), 1.0))
  let more = field(d, m, "extensions")
  set3(w.paints, 16 * p + 8, scale(three_in(d, field(d, m, "emissiveFactor"), 0.0), number(d, field(d, field(d, more, "KHR_materials_emissive_strength"), "emissiveStrength"), 1.0)))
  if field(d, more, "KHR_materials_unlit") >= 0 { put_at(w.paints, 16 * p + 7, 2.0) }
  let coat = field(d, more, "KHR_materials_clearcoat")
  if number(d, field(d, coat, "clearcoatFactor"), 0.0) > 0.0 { lacquer(w, p, number(d, field(d, coat, "clearcoatFactor"), 0.0), number(d, field(d, coat, "clearcoatRoughnessFactor"), 0.0)) }
  if yes(d, field(d, m, "doubleSided")) { both_sides(w, p) }
  # its pictures
  let parts = [field(d, real, "baseColorTexture"), field(d, m, "normalTexture"), field(d, real, "metallicRoughnessTexture"), field(d, m, "emissiveTexture"), field(d, m, "occlusionTexture")]
  for j in 0..5 {
    let part = parts[j] or -1
    let x = picture_in(w, g, part, if j == 0 || j == 3 { 0 } else { 1 })
    if x >= 0 {
      if j == 0 { put_at(w.paints, 16 * p + 11, float(x)) }
      if j == 1 { let s = number(d, field(d, part, "scale"), 1.0); map_at(w, p, 0, float(x)); map_at(w, p, 1, s); map_at(w, p, 2, -s) }      # (in these pictures, down is up)
      if j == 2 { map_at(w, p, 3, float(x)) }
      if j == 3 { map_at(w, p, 4, float(x)) }
      if j == 4 { map_at(w, p, 5, float(x)); map_at(w, p, 6, number(d, field(d, part, "strength"), 1.0)) }
    }
  }
  for j in 0..5 { if (parts[j] or -1) >= 0 { lay_in(w, d, p, parts[j] or -1); return p } }
  p
}
fn nth(d: Json, i: int, k: int) -> int { items(d, i)[k] or -1 }
fn three_in(d: Json, i: int, if_none: float) -> V3 { let l = items(d, i); v3(number(d, l[0] or -1, if_none), number(d, l[1] or -1, if_none), number(d, l[2] or -1, if_none)) }

# Puts a thing where a node says: a place, a turn and a size, or sixteen numbers with all of that in them.
fn put_as(w: World, d: Json, node: int, id: int) {
  let all = items(d, field(d, node, "matrix"))
  if len(all) == 16 {
    let a = v3(number(d, all[0] or -1, 1.0), number(d, all[1] or -1, 0.0), number(d, all[2] or -1, 0.0))
    let b = v3(number(d, all[4] or -1, 0.0), number(d, all[5] or -1, 1.0), number(d, all[6] or -1, 0.0))
    let c = v3(number(d, all[8] or -1, 0.0), number(d, all[9] or -1, 0.0), number(d, all[10] or -1, 1.0))
    let one = if dot(cross(a, b), c) < 0.0 { -length(a) } else { length(a) }      # (turned inside out: one of the sizes is below 0)
    place(w, id, number(d, all[12] or -1, 0.0), number(d, all[13] or -1, 0.0), number(d, all[14] or -1, 0.0))
    if one != 1.0 || length(b) != 1.0 || length(c) != 1.0 { size(w, id, one, length(b), length(c)) }
    set_turn(w, id, turn_from(scale(a, over(1.0, one)), unit(b), unit(c)))
    return
  }
  let p = three_in(d, field(d, node, "translation"), 0.0)
  if p.x != 0.0 || p.y != 0.0 || p.z != 0.0 { place(w, id, p.x, p.y, p.z) }
  let q = items(d, field(d, node, "rotation"))
  if len(q) == 4 { set_turn(w, id, Turn { x: number(d, q[0] or -1, 0.0), y: number(d, q[1] or -1, 0.0), z: number(d, q[2] or -1, 0.0), w: number(d, q[3] or -1, 1.0) }) }
  let s = three_in(d, field(d, node, "scale"), 1.0)
  if s.x != 1.0 || s.y != 1.0 || s.z != 1.0 { size(w, id, s.x, s.y, s.z) }
}

# Puts what's in a .glb file into the scene (glTF 2.0: any 3D program can write it). Gives back a group with everything in it.
fn model(w: World, file: bytes) -> int
  requires is_model(file)
  requires !is_packed(file)      # save it without compression (Draco, meshopt, KTX2): what's packed like that can't be read here
{
  let g = open_glb(file)
  let d = g.doc
  let top = group(w)
  # a shape and a paint for each part of each mesh, however often it's used; parts[starts[i]] is the first of mesh i
  let starts: [int] = []
  let parts: [int] = []
  let paints = array(len(g.paints) + 1, -1)
  for m in g.meshes {
    push(starts, len(parts))
    for prim in items(d, field(d, m, "primitives")) {
      let i = whole(d, field(d, prim, "material"), len(g.paints))
      let k = if i < 0 || i > len(g.paints) { len(g.paints) } else { i }
      if (paints[k] or -1) < 0 { put_int(paints, k, paint_in(w, g, if k == len(g.paints) { -1 } else { k })) }
      if (whole(d, field(d, prim, "mode"), 4)) != 0 { push(parts, shape_in(w, g, prim)); push(parts, paints[k] or 0) }
    }
  }
  push(starts, len(parts))
  # the nodes of the scene, and what's in them: each is a thing if it has a shape, or else a group. What else its mesh has goes into it
  let held = array(len(g.nodes), 0)      # 1: something else holds it
  for n in g.nodes { for c in items(d, field(d, n, "children")) { put_int(held, whole(d, c, -1), 1) } }
  let todo: [int] = []
  let into: [int] = []
  let scenes = items(d, field(d, 0, "scenes"))
  if len(scenes) > 0 { for n in items(d, field(d, scenes[whole(d, field(d, 0, "scene"), 0)] or -1, "nodes")) { push(todo, whole(d, n, -1)); push(into, top) } }
  else { for i in 0..len(held) { if (held[i] or 1) == 0 { push(todo, i); push(into, top) } } }
  var next = 0
  while next < len(todo) {
    let i = todo[next] or -1
    let up = into[next] or top
    next += 1
    if (held[i] or 2) == 2 { continue }      # (there's no such node, or it's been here before)
    put_int(held, i, 2)
    let n = g.nodes[i] or -1
    let m = whole(d, field(d, n, "mesh"), -1)
    let a = starts[m] or 0
    let e = if m < 0 { a } else { starts[m + 1] or a }
    let id = if e > a { mesh(w, parts[a] or 0, parts[a + 1] or 0) } else { group(w) }
    put_as(w, d, n, id)
    put(w, up, id)
    let called = field(d, n, "name")
    if called >= 0 { push(w.named, id); push(w.names, word(d, called)) }
    for k in 1..(e - a) / 2 { put(w, id, mesh(w, parts[a + 2 * k] or 0, parts[a + 2 * k + 1] or 0)) }
    for c in items(d, field(d, n, "children")) { push(todo, whole(d, c, -1)); push(into, id) }
  }
  top
}
# A part of a model, by the name that it has in the program that made it.
fn part(w: World, model: int, name: str) -> int requires is_thing(w, model) && has_part(w, model, name) { find_part(w, model, name) }
fn has_part(w: World, model: int, name: str) -> bool <pure> { find_part(w, model, name) >= 0 }
fn find_part(w: World, model: int, name: str) -> int <pure> {
  for i in 0..len(w.named) {
    let id = w.named[i] or -1
    if (w.names[i] or "") == name && (id == model || is_in(w, id, model)) { return id }
  }
  -1
}
