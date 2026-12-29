# three.spr

3D scenes in [Sprout](https://github.com/Kamausi/Sprout), after the example of three.js. Kamausi owns both. How Sprout itself works: `CLAUDE.md` and `docs/guide.md` there.

## What Kamausi wants

- A library like three.js, written in Sprout, that's as quick as it can be: quicker than the same work in C, C++, Objective-C and C# (`bench/`), and quicker than every other 3D engine (`bench/engines/`). Say honestly where one of them is ahead.
- One HTML file that runs on any device: nothing to install, nothing to download later, no dependencies, no build step for the library itself.
- Reports are read on a phone: short, plain words, the result first.

## How it fits together

| File | What it does |
|---|---|
| `three.spr` | All the thinking, in the order of its headings: numbers, the world, shapes, lights, camera, the person, a frame, taps. Runs without a page too, also natively |
| `host.js` | The page's half: WebGL 2, the shaders, the mouse, fingers and keys. Copied as text into every page, so it can use nothing from outside itself |
| `build.js` | One HTML file out of a scene: adds the functions that the page calls (`whole`), compiles, plays three frames to find mistakes (`rehearse`) and fills in `page.html` |
| `examples/` | Four scenes. `docs/*.png` are pictures of them (`tools/shot.js`). `tools/windmill.py` made the model in one of them (Blender's own Python: `pip install bpy`) |
| `bench/` | Eight kinds of work for a 3D library, in Sprout, C, C++, Objective-C and C#; see its README |
| `bench/engines/` | The same for other engines, in a browser and natively |

`prepare` works out a frame, and then `host.js` draws `runs`: one call for each kind of thing.

`drawn` is what lies on the graphics card: a row of 64 bytes for each thing that has been in view, kind by kind. All of it stays from frame to frame. Only what's different is written again, and only that is sent (`sends`).

1. `groups`: things that are new since the last frame are counted (`come`; making one only writes down what it is, so nothing before that may trust `many` or `moved`). Then who holds whom (`arrange`), and where the groups are (`frames`), if there are any.
2. `aim`: the camera, and the sun's view for shadows.
3. `choose`: for the sun and then for the camera, `look` goes through all things, 1024 at a time (a piece).
   - `settle_piece`: whose place, turn or size changed? Their rows in `rows` are written anew, up to 64 things at a time. `todo` says how much of a row: only the place (`row_places`), or also how large and how it's turned (`row_sizes`, `row_angles`, `row_numbers`). Things in a group go through `held_rows`.
   - Right after that, while those rows are still at hand for the processor, they go into `drawn`, for things that have a row there (`renew_rows`, `renew_places`). Things that have come into view get one (`give_rows`, `give_places`). Of 64 things that have rested for a while, those without a row get a box around them (`box_up`), so that one look tells whether any of them may be in view.
   - A thing keeps its row when it goes out of view: the graphics card leaves it out quickly enough. `is_time` says when there are too many of those. Then everything gets a new place (`lay_out`) and is written anew.
   - Glass is written anew whenever anything is different, from far to near (`glassy`).
4. `tell`: which bytes of `drawn` have changed, 4096 at a time.

As long as nothing in a piece is turned, sized, tinted or in a group, it has no rows: `bare` is the row of all of them, but for 16 bytes that lie in `places`, and only those go into `drawn`. `wants_rows` says when that ends, and `make_rows` ends it: a new way to change what's in a row has to be known there.

A new shape ends with `shape`, which looks for the ball around its corners. If it's plain from how it's made how far they can be from the middle, it's `shape_within`: that saves going through all of them twice.

A tap (`ray`) asks every thing at first, the nearest ball first (`ask_all`). Once nothing has changed for a hundred rays, the things get boxes: 32 balls in each, 32 of those boxes in the next (`box_things`), and `search` goes through what's ahead, the nearest first. A shape has the same around its triangles from the first ray on that comes near it (`sides_of`). `flags[8]` counts changes, in `stretch`: that's how a ray knows that its boxes are old.

**Models from files** (`model`, at the end of `three.spr`): the text part of a `.glb` file is read once into lists (`json_of`), then every mesh becomes shapes, every material a paint, and the nodes of the scene become things and groups, each once. Whatever is wrong with a file, reading it must come to an end and may only stop for what `model` requires.

**Pictures**: `picture_of` says how each of them is to be read. One from a file stays as it is in `scans`; the browser reads it (`photo` in `host.js`), and until it has, its paint has no picture. `maps` has what only some paints need: pictures for bumps, roughness, glow and shade, and holes. Such a paint has a program of its own on the graphics card (`FRAG(true)`: the lines that begin with `MORE`), so that all others stay as quick as they are.

**Light from all round** (`panorama`, `studio`): `look[21]` says what shines, and `surround` in `host.js` makes a cube of half-float pictures of it, a blurred one for every roughness, the way three.js's `PMREMGenerator` does (`ROUND`: read the dots, sharp levels, rough levels, soften). That's done once, when the light changes. An `.hdr` file is read in Sprout (`hdr_in`, `unpack_hdr`), and keeps its four bytes a dot. The studio's boxes and lamps are three.js's `RoomEnvironment`, traced in the shader.

**A slow graphics card** (`pacer` in `host.js`): pictures that come too late mean fewer dots, down to half as many across; pictures that come in time for a while mean more again. `tests/pace.js` plays it against made-up cards and screens, hours of frames in a second. The rules come from optimize-three by Max Liebscher (MIT).

**What a page carries**: `build.js` leaves out of `host.js` its notes and indentation, the `MORE` lines if no paint of the scene can need them, and whatever is marked for something that the scene doesn't use: pictures from files (`//@photos`), light from all round (`//@round` and the lines that begin with `ROUND`), lacquer (`COAT`). `kept` in `hostFor` says what needs what. Of `three.spr`, the compiler takes only the functions that the scene reaches.

## Rules

- **`World` holds only lists.** A struct is a value in Sprout: a number in it would change only in the copy that a function got.
- **The same numbers as three.js.** Shapes have the same corners in the same order, and light is worked out the same way. What's different on purpose is in the README.
- **What a function needs goes into `requires`**, not into an `if` that says nothing. Functions used there have to be `<pure>`.
- **Everything has to become WebAssembly.** Functions as values, maps as parameters or variables outside functions would keep a function on JavaScript, a hundred times slower. `build.js` refuses a scene whose `start` or `frame` can't, and `tests/numbers.mjs` stops if anything in the library can't.
- **One small `try` in every round** of a loop that writes to lists, not one around the loop: that would note every write for undoing.
- **What there is about things lies in lists of its own**: all x, all y, all z. A loop over those works on eight things at a time natively, and on two in a browser, as long as a round starts with nothing but sums, sines and conditions, and only then does what has to happen in order. So `inside_walls`, `row_angles`, `near_ray` and their like take plain lists and no `World`, and have no other loop in them that isn't over a fixed number.
- **Nothing that didn't change is worked out or written again**, and lists that a scene may not need are made when they're needed (`room_for_turns`, `room_for_sizes`, `room_for_groups`).
- The programs in `bench/` stay as they are while three.spr gets quicker. Only `drawn` and `corners` in `bench.spr`, which aren't timed, follow how three.spr keeps things.
- `host.js` copies a list's numbers before it calls into the program again: they're only there until then.

## Testing

`tests/numbers.mjs`, `tests/rays.mjs`, `tests/models.mjs`, `tests/pixels.js`, `tests/photos.js` and `tests/speed.js` need three.js 0.188 (`THREE=` its folder), the last three and `tests/page.js` Playwright, `tests/everywhere.js` clang. Sprout's compiler is taken from `../Sprout`, or `SPROUT=folder`.

- `node tests/numbers.mjs [seed]` after any change to `three.spr` (15 seconds); add every new shape, and whatever three.js can say too. Its crowds of things that change at random are what finds a row that wasn't written anew: one where they move, turn, grow, hide and change groups, and a plain one where they're only placed, for the pieces without rows. A new way to change a thing belongs in there.
- `node tests/rays.mjs [seed]` after a change to what's under the finger, or to `stretch` (a minute; `PART=0/4` to `3/4` at once: 20 seconds). It compares 38,000 rays with three.js, before the things have boxes and after, with changes in between.
- `node tests/models.mjs [rounds]` after a change to what reads models (5 seconds): files by three.js's own exporter and files written there, and `rounds` broken ones.
- `node tests/pixels.js [folder for pictures]` and `node tests/photos.js [folder]` after a change to `host.js`, light or shadows. Look at the pictures too.
- `node tests/page.js` for whatever only a page can show.
- `node tests/pace.js` (one second) after a change to `pacer` in `host.js`: when a picture gets fewer dots.
- `node tests/docs.js` after a new function, or a change to the README or `docs/from-three.md`: it runs what's written there, and wants every function named.
- `node tests/speed.js` when nothing else runs; its table goes into the README.
- `node bench/run.js` after a change that could cost speed, also when nothing else runs (five minutes; `node bench/run.js 50000 100 2 make,look` for some of it). Its tables go into `bench/README.md` and the README.
- `bench/engines/`: the same work in other 3D engines. Its README says how to run them.

## The demo page

https://claude.ai/artifact/3Y1pQx2MFtAC7qd7txHYbz, private to Kamausi: `node tools/demo.js out/index.html`, then update it with the artifact tools (nothing else can).

## Next

The goal: three.spr can do whatever three.js can, and quicker. `docs/from-three.md` ends with what isn't there yet, in the order in which it comes: animation clips and bones first, each with a race against three.js. Besides that:

1. Taking shapes, paints and things away again.
2. Smaller pages: most of one is the program itself (450 functions in WebAssembly for the README's scene).
3. Memory that's written in full right away doesn't have to be cleared first: a third of what making a knot takes natively. That's a job for the compiler.
4. Physics, in a module of its own, after the example of Rapier, Jolt and cannon-es: boxes, balls and capsules first.
5. A camera that glides to where it's sent, one call that fits a thing into view, and moving sideways with two fingers.

### Where to look for ideas

All of these are open source (MIT). Whoever takes code from one, not only an idea, has to add its notice to the repository.

- **[RaySynapse](https://github.com/georgevibing/raysynapse)**, a renderer for games in C++ (Windows and WebGPU; three.spr runs on WebGL 2 too, so its compute passes don't fit). It says what it does and why in `docs/engineering/how-it-works.md`. Good for step 1 of the list: a character is driven by a few numbers (`docs/animation-graph.md`): standing, walking and running blend by speed and keep their feet in step, layers for parts of the body, marks for footsteps, two-bone legs that reach a point, a head that looks at something. For step 5: models that are simpler far away, the error measured in pixels (`docs/lod.md`), and rain and snow worked out from the time alone, so nothing has to be kept from picture to picture (`docs/rain-and-snow.md`). Its physics is Jolt, its paths are Recast's.
- **[camera-controls](https://github.com/yomotsu/camera-controls)**: point 5 above. **[optimize-three](https://github.com/maxliebscher/optimize-three)**: where `pacer` comes from.
- **Not Clay Engine**: its licence forbids using what one learns from it for something that competes with it. Don't install it, and take nothing from it.
