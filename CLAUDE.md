# three.sp

3D scenes in [Sprout](https://github.com/Kamausi/Sprout), after the example of three.js. Kamausi owns both. How Sprout itself works: `CLAUDE.md` and `docs/guide.md` there.

## What Kamausi wants

- A library like three.js, written in Sprout, that's as quick as it can be: quicker than the same work in C, C++, Objective-C and C# (`bench/`). Say honestly where three.js or C is ahead.
- One HTML file that runs on any device: nothing to install, nothing to download later, no dependencies, no build step for the library itself.
- Reports are read on a phone: short, plain words, the result first.

## How it fits together

| File | What it does |
|---|---|
| `three.sp` | All the thinking, in the order of its headings: numbers, the world, shapes, lights, camera, the person, a frame, taps. Runs without a page too, also natively |
| `host.js` | The page's half: WebGL 2, the shaders, the mouse, fingers and keys. Copied as text into every page, so it can use nothing from outside itself |
| `build.js` | One HTML file out of a scene: adds the functions that the page calls (`whole`), compiles, plays three frames to find mistakes (`rehearse`) and fills in `page.html` |
| `examples/` | Three scenes. `docs/*.png` are pictures of them (`tools/shot.js`) |
| `bench/` | Eight kinds of work for a 3D library, in Sprout, C, C++, Objective-C and C#; see its README |

A frame has three steps, and then `host.js` draws `runs`: one call for each kind of thing.

1. `settle`: whose place, turn or size changed? Their rows are written anew, 64 things at a time. A row is what the graphics card gets for a thing, 64 bytes, and stays as it is until something about the thing changes. `todo` says how much of it: only the places (`row_places`), or also how large and how it's turned (`row_sizes`, `row_angles`, `row_numbers`). Things in a group go through `held_rows`; `arrange` keeps who holds whom, and `frames` where the groups are.
2. `aim`: the camera, and the sun's view for shadows.
3. `choose`: `see` copies the rows of what's in view into `drawn`, sorted by kind. Glass goes from far to near (`glassy`).

A tap (`ray`) goes from near to far, and leaves out whatever begins behind the first hit. `sides_of` puts a shape's triangles together by 32, each with a ball round it.

## Rules

- **`World` holds only lists.** A struct is a value in Sprout: a number in it would change only in the copy that a function got.
- **The same numbers as three.js.** Shapes have the same corners in the same order, and light is worked out the same way. What's different on purpose is in the README.
- **What a function needs goes into `requires`**, not into an `if` that says nothing. Functions used there have to be `<pure>`.
- **Everything has to become WebAssembly.** Functions as values, maps as parameters or variables outside functions would keep a function on JavaScript, a hundred times slower. `build.js` refuses a scene whose `start` or `frame` can't, and `tests/numbers.mjs` stops if anything in the library can't.
- **One small `try` in every round** of a loop that writes to lists, not one around the loop: that would note every write for undoing.
- **What there is about things lies in lists of its own**: all x, all y, all z. A loop over those works on eight things at a time natively, and on two in a browser, as long as a round starts with nothing but sums, sines and conditions, and only then does what has to happen in order. So `see`, `row_angles`, `near_ray` and their like take plain lists and no `World`, and have no other loop in them that isn't over a fixed number.
- **Nothing that didn't change is worked out or written again**, and lists that a scene may not need are made when they're needed (`room_for_turns`, `room_for_sizes`, `room_for_groups`).
- The programs in `bench/` stay as they are while three.sp gets quicker. Only `drawn` and `corners` in `bench.sp`, which aren't timed, follow how three.sp keeps things.
- `host.js` copies a list's numbers before it calls into the program again: they're only there until then.

## Testing

`tests/numbers.mjs`, `tests/pixels.js` and `tests/speed.js` need three.js 0.188 (`THREE=` its folder), the last two and `tests/page.js` Playwright, `tests/everywhere.js` clang. Sprout's compiler is taken from `../Sprout`, or `SPROUT=folder`.

- `node tests/numbers.mjs` after any change to `three.sp` (15 seconds); add every new shape, and whatever three.js can say too. Its crowd of things that move, turn, grow, hide and change groups at random is what finds a row that wasn't written anew: a new way to change a thing belongs in there.
- `node tests/pixels.js [folder for pictures]` after a change to `host.js`, light or shadows. Look at the pictures too.
- `node tests/page.js` for whatever only a page can show.
- `node tests/docs.js` after a new function, or a change to the README or `docs/from-three.md`: it runs what's written there, and wants every function named.
- `node tests/speed.js` when nothing else runs; its table goes into the README.
- `node bench/run.js` after a change that could cost speed, also when nothing else runs (five minutes; `node bench/run.js 50000 100 2 make,look` for some of it). Its tables go into `bench/README.md` and the README.

## The demo page

https://claude.ai/artifact/3Y1pQx2MFtAC7qd7txHYbz, private to Kamausi: `node tools/demo.js out/index.html`, then update it with the artifact tools (nothing else can).

## Next

1. Models from files (glTF: Sprout's official package `gltf` reads them), and pictures.
2. Taking shapes, paints and things away again.
3. Shadows from lamps and spots; more than 8 lights.
4. Animation clips and bones.
5. WebGPU, for what the graphics card could work out itself.
