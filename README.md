# three.sp

3D scenes in [Sprout](https://github.com/Kamausi/Sprout), after the example of [three.js](https://threejs.org). You write a scene, and get one HTML file that runs in any browser with WebGL 2: nothing to install, nothing to download later.

![Twelve shapes on a chequered floor, with shadows](docs/shapes.png)

```nim
import three

fn start() -> three.World {
  let w = three.world()
  three.sky(w, 0x4a7fc1, 0xdfe9f2, 0x8a8478)
  three.film(w, 0.8)
  three.eye(w, 0.0, 2.0, 6.0)
  let sun = three.sun(w, 0xffffff, 3.0, 5.0, 10.0, 7.0)
  three.mesh(w, three.torus_knot(w, 1.0, 0.3, 128, 16, 2, 3), three.paint(w, 0xff6347))
  w
}

fn frame(w: three.World, time: float, dt: float) {
  three.orbit(w)                       # drag to look round
  three.turn(w, 0, 0.0, time, 0.0)     # thing number 0
}
```

```
git clone https://github.com/Kamausi/Sprout
git clone https://github.com/Kamausi/three.sp
cd three.sp
node build.js examples/shapes.sp                  # makes shapes.html: open it
```

Making a page takes [Node.js](https://nodejs.org). Looking at it takes only a browser.

## How it compares with three.js

**The same picture.** Six scenes (sun, lamp, spotlight, fog, film look, flat view) drawn by both are 0.03 to 0.06 out of 255 apart on average. All shapes have the same corners in the same order, and matrices, views and taps give the same numbers ([tests](tests)).

**Four to eighteen times faster, and not slower than three.js grouped by hand.** Things that share a shape and a paint are drawn in one go by themselves. In three.js you have to do that yourself, with `InstancedMesh`. The page's own time for one frame in which every cube turns:

| Cubes | three.sp | three.js | three.js, grouped by hand |
|---|---|---|---|
| 1,000 | 0.3 ms | 1.2 ms | 0.3 ms |
| 10,000 | 1.0 ms | 10.4 ms | 1.5 ms |
| 50,000 | 3.3 ms | 58.8 ms | 6.3 ms |

What the graphics card does after that isn't in these times: they were taken on a machine without one. three.sp also leaves out what's outside the view, which the hand-grouped one doesn't. Try it: `node tests/speed.js`.

**Smaller.** The scene above is one file of 183 KB, or 60 KB zipped, with everything in it. The same scene with three.js, bundled and minified by esbuild, takes 572 KB, or 142 KB zipped.

**It does less.** three.js can do far more. This isn't there yet:

- models and pictures from files (glTF, PNG, ...); pictures can be made in Sprout, dot by dot
- animation clips, bones, morphing
- shadows from lamps and spotlights: one sun throws them
- more than 8 lights at once
- bump, roughness and other maps; glass that bends light; effects over the whole picture; your own shaders
- WebGPU, VR, sound, text

A browser without WebGL 2 shows a message instead of the scene.

## How it compares with C

[bench/](bench) holds eight kinds of work for a 3D library, written with care in C, C++, Objective-C and C# as well. Milliseconds for the frame in the middle, 50,000 things, one thread. C is built by clang and gcc at three levels each, and the quickest counts. WebAssembly is what a browser runs; it was timed in Node, which has Chrome's engine:

| 50,000 things | three.sp | C | three.sp as WebAssembly | C as WebAssembly |
|---|---:|---:|---:|---:|
| every thing turns | **1.07** | 1.39 | **1.69** | 2.87 |
| every thing moves, four shapes | **1.08** | **1.08** | **1.17** | 1.54 |
| groups of 49 turn | **0.77** | 0.87 | **0.92** | 1.49 |
| only the camera moves | **0.35** | 0.57 | **0.36** | 0.80 |
| see-through, sorted by depth | **0.92** | 1.19 | **1.63** | 1.70 |
| a new scene | **1.87** | 3.89 | 2.62 | **2.09** |
| a knot and a ball, 80,000 corners | 2.13 | **1.47** | **1.50** | 2.52 |
| 100 rays, 1,000 knots | **0.34** | 3.50 | **0.55** | 6.41 |

Not ahead yet: natively, things that move are level with C, and making a knot and a ball anew takes longer. As WebAssembly, a whole new scene does.

That's only partly the language. three.sp keeps every x in one list, every y in another and so on, so Sprout works on eight things at once (two in WebAssembly), sines and what's in view included. The C programs keep a thing's x, y and z side by side, as is usual. And some of it is the method: a tap asks a ball round every 32 triangles before the triangles. C written by hand with vector instructions is quicker still: it needs 0.5 to 0.7 ms for the first kind. [All languages, and how it's measured](bench/README.md).

## What there is

If you know three.js, start with [the same things in both](docs/from-three.md).

Every thing in a scene has a number, which `mesh` and `group` give back. Colours are `0xRRGGBB`, angles are in radians, y points up.

| | |
|---|---|
| Shapes | `box` `box_of` `plane` `sphere` `circle` `ring` `cylinder` `cone` `capsule` `torus` `torus_knot` `lathe` `tetrahedron` `octahedron` `dodecahedron` `icosahedron` `custom` `lines` `grid` |
| Paints | `paint` (real), `matt`, `unlit`; `rough` `metal` `glow` `solid` `both_sides` `recolor`; `picture` `checks` `wrap` |
| Things | `mesh` `group` `put` (in a group); `place` `move` `turn` `spin` `face` `size` `show` `tint` `reshape` `repaint`; `where` `place_of` `matrix_of` `get_turn` `set_turn` `is_in` |
| Lights | `ambient` `hemisphere` `sun` `lamp` `spot`; `move_light` `dim` `shadows` |
| Round the scene | `background` `sky` `fog` `film` |
| Camera | `eye` `look_at` `lens` `flat_lens` `wide` (for phones held upright) `orbit`; `eye_of` `target_of` |
| The person | `mouse_x` `mouse_y` `mouse_down` `tapped` `key`; `pick` (what's under the finger) `ray` |
| Numbers | `pi` `v3` `add` `sub` `scale` `dot` `cross` `length` `unit` `mix`; `turn_of` `turn_round` `both_turns` `turned` `between` |

What each one takes is written above it in [three.sp](three.sp).

Mistakes such as a number that no thing has, or a group put into itself, stop the program with a message instead of drawing something odd. `build.js` plays the first three frames before it writes the page, so most of them show up there.

The first line of a scene, if it's a comment, is what the page tells people who can't see it.

**More than a scene.** `start` may give back a struct of your own with a `world: three.World` in it; `frame` then gets that struct. Keep what changes in lists. [examples/planets.sp](examples/planets.sp) does this. Other `.sp` files beside the scene can be imported.

![A sun with four planets](docs/planets.png)
![10,000 boxes moving in waves](docs/waves.png)

## How it works

- [three.sp](three.sp) does all the thinking: shapes, matrices, camera, what's in view, what goes together, what's under the finger. It's plain Sprout, so it also runs without a page, natively too.
- [host.js](host.js) hands the finished lists to the graphics card, and holds the shaders.
- [build.js](build.js) compiles a scene to WebAssembly and puts everything into [page.html](page.html).

## Tests

They need Playwright and three.js 0.188 (`npm install playwright three@0.188`, or `THREE=` its folder); the library itself needs neither.

```
node tests/numbers.mjs       # shapes, matrices, views and taps against three.js
node tests/pixels.js         # the same scenes, dot by dot against three.js
node tests/page.js           # dragging, tapping, keys, shadows, glass, a lost graphics card
node tests/everywhere.js     # the same answers natively and as JavaScript (needs clang)
node tests/docs.js           # what's written here and in docs/ (needs neither)
node tests/speed.js          # the table above
```

MIT licence: see [LICENSE](LICENSE). The shapes and the light follow three.js, which comes under the same one: see [LICENSE-threejs.txt](LICENSE-threejs.txt).
