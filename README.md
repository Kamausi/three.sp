# three.spr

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

## Try it

You need [Node](https://nodejs.org), and Sprout itself:

```
git clone https://github.com/Kamausi/Sprout
export PATH="$PATH:$PWD/Sprout/bin"
```

Then a scene takes four lines:

```
sprout new scene three     # a folder with a first scene in it
cd scene
sprout dev                 # shows the scene, and anew whenever you save
sprout build               # makes app.html: one file that runs in any browser with WebGL 2
```

The picture above is [examples/shapes.spr](examples/shapes.spr): in a copy of this repository, `sprout dev examples/shapes.spr` shows it.

## How it compares with three.js

**The same picture.** Six scenes (sun, lamp, spotlight, fog, film look, flat view) drawn by both are 0.03 to 0.06 out of 255 apart on average, a model from a file, with every kind of picture on it, 0.01 at most, and metal, plastic and lacquer in the light of a studio 0.05. All shapes have the same corners in the same order, and matrices, views and taps give the same numbers ([tests](tests)).

**Five to eighteen times faster, and from 10,000 things on faster than three.js grouped by hand, too.** Things that share a shape and a paint are drawn in one go by themselves. In three.js you have to do that yourself, with `InstancedMesh`. The page's own time for one frame in which every cube turns:

| Cubes | three.spr | three.js | three.js, grouped by hand |
|---|---|---|---|
| 1,000 | 0.2 ms | 1.0 ms | 0.2 ms |
| 10,000 | 0.8 ms | 7.8 ms | 1.2 ms |
| 50,000 | 2.7 ms | 50.8 ms | 4.9 ms |

What the graphics card does after that isn't in these times: they were taken on a machine without one. If only the camera moves, or only some things do, three.spr sends the graphics card only what's different. Try it: `node tests/speed.js`.

**Smaller.** The scene above is one file of 241 KB, or 78 KB zipped, with everything in it. The same scene with three.js, bundled and minified by esbuild, takes 572 KB, or 142 KB zipped.

**It does less.** three.js can do far more: animation clips and bones, effects over the whole picture, shadows from lamps, glass that bends light, your own shaders, VR and much else. [What isn't there yet, and in which order it's coming](docs/from-three.md#what-isnt-there-yet).

A browser without WebGL 2 shows a message instead of the scene.

**On slow devices** a scene stays smooth by itself: if the graphics card can't keep up, the picture gets fewer dots, a step at a time, and more again as soon as it can. A picture that stands still always has all of them, and costs nothing: as long as nothing changes, nothing is drawn.

## How it compares with other 3D engines

The same work in seventeen of them, each done as its own handbook does it: milliseconds of the processor for one frame, up to the graphics driver. Some can also be handed a finished list by a program that works out everything itself ("by hand"). The next best of each:

| 50,000 things, in a browser | three.spr | the next engine | the quickest by hand |
|---|---:|---:|---:|
| every thing turns | **2.66** | deck.gl 7.40 | Babylon.js 3.89 |
| every thing moves, four shapes | **1.29** | deck.gl 4.46 | deck.gl 3.08 |
| groups of 49 turn | **2.12** | Filament 17.3 | three.js 2.59 |
| only the camera moves | **0.37** | deck.gl 0.91 | Babylon.js 0.42 |
| see-through, sorted by depth | **2.45** | three.js 67.8 | three.js 8.85 |
| a new scene | **2.53** | deck.gl 6.75 | deck.gl 3.99 |
| a knot and a ball, 80,000 corners | **1.27** | three.js 19.4 |  |
| 100 rays, 1,000 knots | **0.22** | Babylon.js 27.0 |  |

| 50,000 things, natively | three.spr | the next engine | the quickest by hand |
|---|---:|---:|---:|
| every thing turns | **0.79** | Stride 2.25 | bgfx 1.33 |
| every thing moves, four shapes | **0.50** | Stride 1.72 | raylib 0.64 |
| groups of 49 turn | **0.62** | Stride 0.89 | raylib 0.75 |
| only the camera moves | 0.038 | Bevy 1.45 | bgfx **0.0012** |
| see-through, sorted by depth | **0.63** |  | bgfx 2.26 |
| a new scene | 1.01 | Bevy 26.3 | bgfx **0.15** |
| a knot and a ball, 80,000 corners | 0.67 | Bevy 2.62 | wgpu **0.47** |
| 100 rays, 1,000 knots | **0.027** | Open3D 0.031 | raylib 4.05 |

Among engines that keep track of the things, three.spr is ahead everywhere. By hand, natively, somebody is quicker at three of the eight. Also timed: PlayCanvas, CesiumJS, Godot, Kiss3d, PyVista, Ursina and Blender. Unreal, Unity, RealityKit and O3DE couldn't be, so nothing is claimed about them. [All of them, and what's fair about it and what isn't](bench/engines/README.md).

## How it compares with C

[bench/](bench) holds eight kinds of work for a 3D library, written with care in C, C++, Objective-C and C# as well. Milliseconds for the frame in the middle, 50,000 things, one thread. C is built by clang and gcc at three levels each, and the quickest counts. WebAssembly is what a browser runs; it was timed in Node, which has Chrome's engine:

| 50,000 things | three.spr | C | three.spr as WebAssembly | C as WebAssembly |
|---|---:|---:|---:|---:|
| every thing turns | **0.78** | 1.25 | **1.37** | 2.35 |
| every thing moves, four shapes | **0.49** | 1.05 | **0.72** | 1.50 |
| groups of 49 turn | **0.62** | 0.86 | **0.87** | 1.22 |
| only the camera moves | **0.04** | 0.53 | **0.09** | 0.73 |
| see-through, sorted by depth | **0.62** | 0.91 | **0.98** | 1.35 |
| a new scene | **1.00** | 3.31 | **1.58** | 1.84 |
| a knot and a ball, 80,000 corners | **0.64** | 1.35 | **0.74** | 2.04 |
| 100 rays, 1,000 knots | **0.03** | 3.35 | **0.14** | 5.83 |

three.spr is ahead in all of them, and of C++, Objective-C and C# too. Partly that's the language: every x lies in one list, every y in another, and Sprout works on eight things at once natively and on two in a browser, sines included. The C programs keep a thing's x, y and z side by side, as is usual. Partly it's the method: what didn't change stays on the graphics card, and boxes around many things are asked before the things themselves. C could do that too. C laid out like three.spr and written by hand with vector instructions is still quicker at the first kind: 0.5 to 0.7 ms. [All languages, and how it's measured](bench/README.md).

## What there is

If you know three.js, start with [the same things in both](docs/from-three.md).

Every thing in a scene has a number, which `mesh` and `group` give back. Colours are `0xRRGGBB`, angles are in radians, y points up.

| | |
|---|---|
| Shapes | `box` `box_of` `plane` `sphere` `circle` `ring` `cylinder` `cone` `capsule` `torus` `torus_knot` `lathe` `tetrahedron` `octahedron` `dodecahedron` `icosahedron` `custom` `lines` `grid` |
| Paints | `paint` (real), `matt`, `unlit`; `rough` `metal` `lacquer` `glow` `solid` `both_sides` `recolor` |
| Pictures | `photo` (from a file) `picture` `checks`; `wrap` `slide` (where they go); `bumps` `rough_by` `glow_by` `shade_by` `cut_out` |
| Models | `model` (from a file) `part` `has_part`; `is_model` `is_packed` |
| Things | `mesh` `group` `put` (in a group); `place` `move` `turn` `spin` `face` `size` `show` `tint` `reshape` `repaint`; `where` `place_of` `matrix_of` `get_turn` `set_turn` `is_in` |
| Lights | `ambient` `hemisphere` `sun` `lamp` `spot`; `move_light` `dim` `shadows` |
| Round the scene | `background` `sky` `fog` `film`; `panorama` `studio` `around` (light from real surroundings) |
| Camera | `eye` `look_at` `lens` `flat_lens` `wide` (for phones held upright) `orbit`; `eye_of` `target_of` |
| The person | `mouse_x` `mouse_y` `mouse_down` `tapped` `key`; `pick` (what's under the finger) `ray` |
| Numbers | `pi` `v3` `add` `sub` `scale` `dot` `cross` `length` `unit` `mix`; `turn_of` `turn_round` `both_turns` `turned` `between` |

What each one takes is written above it in [three.spr](three.spr).

Mistakes such as a number that no thing has, or a group put into itself, stop the program with a message instead of drawing something odd. `build.js` plays the first three frames before it writes the page, so most of them show up there.

The first line of a scene, if it's a comment, is what the page tells people who can't see it.

**More than a scene.** `start` may give back a struct of your own with a `world: three.World` in it; `frame` then gets that struct. Keep what changes in lists. [examples/planets.spr](examples/planets.spr) does this. Other `.spr` files beside the scene can be imported.

**Models and pictures from files.** `embed_bytes("windmill.glb")` puts a file that lies beside the scene into the page, and `three.model` puts what's in it into the scene: shapes, paints, pictures, and what holds what. Any 3D program can save a `.glb` file (glTF 2.0). Its parts keep their names, so they can be moved:

```
let mill = three.model(w, embed_bytes("windmill.glb"))
three.turn(w, three.part(w, mill, "sails"), 0.0, 0.0, time)
```

![A windmill of bricks on a hill](docs/windmill.png)

[examples/windmill.spr](examples/windmill.spr) is the whole scene. `three.photo(w, embed_bytes("wood.jpg"))` is a picture for a paint: `wrap` lays it on, `bumps` takes it for a picture of bumps.

**Light from real surroundings.** `three.panorama(w, embed_bytes("harbour.hdr"), 1.0)` takes a picture of everything round a place (an `.hdr` file; there are thousands of free ones), puts it behind the scene, and lights the scene with it: metal mirrors it, plastic shines with it, and what's rough gets its colours. `three.studio(w, 1.0)` does the same without a file, with the lamps of a photographer's studio.

![A sun with four planets](docs/planets.png)
![10,000 boxes moving in waves](docs/waves.png)

## How it works

- [three.spr](three.spr) does all the thinking: shapes, matrices, camera, what's in view, what goes together, what's under the finger. It's plain Sprout, so it also runs without a page, natively too.
- [host.js](host.js) hands the finished lists to the graphics card, and holds the shaders.
- [build.js](build.js) compiles a scene to WebAssembly and puts everything into [page.html](page.html).

## Tests

They need Playwright and three.js 0.188 (`npm install playwright three@0.188`, or `THREE=` its folder); the library itself needs neither.

```
node tests/numbers.mjs       # shapes, matrices, views and taps against three.js
node tests/rays.mjs          # what's under the finger: 38,000 rays against three.js
node tests/models.mjs        # models and .hdr files against three.js, and 400 broken files
node tests/pixels.js         # the same scenes, dot by dot against three.js
node tests/photos.js         # the same with models, pictures and surroundings from files
node tests/page.js           # dragging, tapping, keys, shadows, glass, a slow or lost graphics card
node tests/pace.js           # how many dots a picture gets, against made-up graphics cards (needs neither)
node tests/everywhere.js     # the same answers natively and as JavaScript (needs clang)
node tests/docs.js           # what's written here and in docs/ (needs neither)
node tests/speed.js          # the table above
```

MIT licence: see [LICENSE](LICENSE). The shapes and the light follow three.js, which comes under the same one: see [LICENSE-threejs.txt](LICENSE-threejs.txt).
