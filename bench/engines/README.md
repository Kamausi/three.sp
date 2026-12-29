# three.spr against other 3D engines

The eight kinds of work of [bench/](..), done by seventeen other 3D engines and frameworks, each the way its own handbook does it. What's timed is the processor's part of a frame: everything that the program and the engine do until it has all been handed to the graphics driver. What the graphics card does after that isn't in it, and this machine has none.

Many of them have two ways:

- **The engine keeps the things.** A thing is moved by its name or number, and the engine works out where everything is. That's what three.spr does.
- **By hand.** The program works out a matrix for every thing itself, and hands all of them over in one go (instancing). The engine knows nothing about them: it can't say what's under a finger, and leaves nothing out that isn't in view.

## In a browser

Milliseconds for the frame in the middle, 50,000 things, in Chromium. The page's own code and its WebGL calls:

The engine keeps the things:

| 50,000 things | three.spr | three.js | Babylon.js | PlayCanvas | Filament | deck.gl | CesiumJS |
|---|---:|---:|---:|---:|---:|---:|---:|
| every thing turns | **2.66** | 51.7 | 69.0 | 160 | 42.4 | 7.40 | 278 |
| every thing moves, four shapes | **1.29** | 47.9 | 69.4 | 147 | 36.6 | 4.46 | 94.5 |
| groups of 49 turn | **2.12** | 46.1 | 50.9 | 146 | 17.3 |  |  |
| only the camera moves | **0.37** | 75.2 | 35.2 | 95.8 | 24.2 | 0.91 | 244 |
| see-through, sorted by depth | **2.45** | 67.8 | 245 | 184 |  |  |  |
| a new scene | **2.53** | 147 | 604 | 1,074 | 104 | 6.75 |  |
| a knot and a ball, 80,000 corners | **1.27** | 19.4 | 21.9 | 25.4 |  |  |  |
| 100 rays, 1,000 knots | **0.22** | 51.6 | 27.0 |  |  |  |  |

By hand (three.spr's column is the same as above):

| 50,000 things | three.spr | three.js | Babylon.js | PlayCanvas | deck.gl | CesiumJS |
|---|---:|---:|---:|---:|---:|---:|
| every thing turns | **2.66** | 5.65 | 3.89 | 6.88 |  |  |
| every thing moves, four shapes | **1.29** | 3.38 | 3.42 | 3.87 | 3.08 |  |
| groups of 49 turn | **2.12** | 2.59 | 3.54 | 3.03 |  |  |
| only the camera moves | **0.37** | 9.24 | 0.42 | 0.43 |  | 0.63 |
| see-through, sorted by depth | **2.45** | 8.85 |  |  |  |  |
| a new scene | **2.53** | 7.41 | 18.4 | 5.43 | 3.99 | 432 |

## As programs of their own

Milliseconds for the frame in the middle, one thread of a 2.1 GHz Intel Xeon with AVX-512:

The engine keeps the things:

| 50,000 things | three.spr | Bevy | Stride | Godot | Kiss3d | PyVista | Open3D | Ursina | Blender |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| every thing turns | **0.79** | 2.61 | 2.25 | 16.2 | 230 | 91.6 |  | 246 | 482 |
| every thing moves, four shapes | **0.50** | 2.14 | 1.72 | 26.7 | 269 | 45.2 |  | 220 | 508 |
| groups of 49 turn | **0.62** | 1.69 | 0.89 | 12.0 | 226 |  |  | 19.7 | 255 |
| only the camera moves | **0.038** | 1.45 |  |  | 222 |  |  |  |  |
| a new scene | **1.01** | 26.3 | 79.9 | 148 | 1,797 | 48.4 |  |  | 7,503 |
| a knot and a ball, 80,000 corners | **0.67** | 2.62 |  | 29.8 | 3.09 | 7.66 | 6.91 |  | 1,420 |
| 100 rays, 1,000 knots | **0.027** | 1.82 |  | 0.22 |  | 0.66 | 0.031 |  | 13.4 |

By hand (three.spr's column is the same as above):

| 50,000 things | three.spr | raylib | bgfx | wgpu | Kiss3d |
|---|---:|---:|---:|---:|---:|
| every thing turns | **0.79** | 1.49 | 1.33 | 2.65 | 3.03 |
| every thing moves, four shapes | **0.50** | 0.64 | 1.62 | 0.92 | 1.74 |
| groups of 49 turn | **0.62** | 0.75 | 1.25 | 0.97 | 2.38 |
| only the camera moves | 0.038 | 0.32 | **0.0012** | 0.0032 | 0.017 |
| see-through, sorted by depth | **0.63** |  | 2.26 |  |  |
| a new scene | 1.01 | 1.71 | **0.15** | 2.86 | 2.81 |
| a knot and a ball, 80,000 corners | 0.67 |  |  | **0.47** |  |
| 100 rays, 1,000 knots | **0.027** | 4.05 |  |  |  |

## Where somebody is ahead

In a browser nobody is. Natively:

- **Only the camera moves**, by hand: bgfx, wgpu and Kiss3d hand over one drawing call with all 50,000 things, in view or not, and that takes them next to nothing (0.001 to 0.02 ms). three.spr works out what's in view and leaves out the rest, in 0.04 ms, which saves the graphics card work.
- **A new scene**, by hand: bgfx writes a matrix for each thing and is done, in 0.15 ms. Nothing can be moved, asked for or left out afterwards.
- **A knot and a ball**, by hand: a program for wgpu makes its corners in Rust with 32-bit numbers, straight into the memory that goes to the card, in 0.47 ms. three.spr takes 0.67 ms, a third of it for clearing memory that's written over at once: that's on the compiler's list.
- **Groups of 49 turn**: Stride with all four cores had a best frame of 0.41 ms, three.spr with its one core 0.58. The frame in the middle is Stride's 0.89 against 0.62.

## What isn't here

- **Unreal Engine** and **Unity** need an account and a licence, and **RealityKit** needs a device from Apple. They can't run on this machine, so nothing is claimed about them.
- **O3DE** has no package for this, and building it takes far more room than there is here.
- **D3**, **Chart.js** and **Leaflet** draw charts and maps in two dimensions. **Rapier** works out how things fall and collide, which three.spr doesn't do yet.
- **deck.gl** and **CesiumJS** are made for data and globes, **PyVista** and **Open3D** for looking at measurements, **wgpu** is only the layer below an engine. They can do only some of the eight kinds; an empty place in a table means that.

## To be fair

- Bevy, Stride and Godot can use several cores. Each was timed with one and with all four, and the quicker one counts. three.spr uses one.
- Bevy and Stride run without their renderers here, and Godot without a screen, so they don't sort anything or write it for a graphics card. That would come on top. three.spr's times have it in them.
- raylib, bgfx, wgpu and Kiss3d hand everything to a graphics driver that takes it and does nothing.
- In Ursina, Blender, PyVista and Open3D the program is Python, and a good part of the time is Python's own. Where such an engine takes many places in one list, that's what the program does. three.spr's scenes are written in Sprout, which is part of the point.
- Open3D finds what a ray hits with Embree, Intel's own library for that. It was asked for all 100 rays in one call.
- raylib's knot is one of its own, as large as ours and with as many triangles, so its rays give another answer. It can't make a ball with more than 65,535 corners, which is why the knot and the ball are missing.
- Slow engines were asked for fewer frames: a frame takes some of them more than a second. CesiumJS hadn't made its first new scene after ten minutes, so that place is empty.
- In a browser, `a new scene` has everything in it for three.spr up to handing the lists to the graphics card, but not the drawing call itself.
- The answers were compared where that's possible. Those that can say what a ray hits all say the same, to five digits.

## Which, and how

| | Version | How it was done |
|---|---|---|
| three.js | 0.188 | a `Mesh` for every thing; by hand `InstancedMesh` and `BatchedMesh` |
| Babylon.js | 9.40 | an instance for every thing; by hand thin instances |
| PlayCanvas | 2.25 | an `Entity` for every thing; by hand hardware instancing |
| Filament | 1.53, as WebAssembly | an entity for every thing, its matrix worked out in the page: it takes nothing else |
| deck.gl | 10.0 | functions that say where every thing is; by hand lists of places |
| CesiumJS | 1.148 | a `Primitive` for every thing; by hand all in one, which can't move any more |
| Bevy | 0.20 | an entity with a `Transform` for every thing |
| Godot | 4.8 | a node for every thing, moved by its own script language |
| Stride | 4.2.1 | an `Entity` for every thing |
| Kiss3d | 0.47 | a node for every thing; by hand one node with many instances |
| Blender | 5.0, as a Python module | an object for every thing, all turned in one call |
| PyVista | 0.49 | one shape put down at many points |
| Ursina | 8.3 | an `Entity` for every thing |
| Open3D | 0.20 | its shapes, and its scene for rays |
| raylib | 6.0 | a matrix for every thing, then `DrawMeshInstanced` |
| bgfx | the one in bgfx-sys 0.15 | a matrix for every thing straight into memory that it lends; see-through things one by one, because only then does it sort them |
| wgpu | 30 | a matrix for every thing straight into memory that it lends |

## Try it

In a browser. It needs Node.js, Playwright and the engines from npm:

```
npm install playwright three@0.188 babylonjs playcanvas filament deck.gl cesium
node bench/engines/web/run.js 50000 60 2                        # all of it takes an hour: engines that keep the things are slow
WAY=1 node bench/engines/web/run.js 50000 60 2                  # only by hand: some minutes
node bench/engines/web/run.js 10000 60 2 turn,make sprout,three # some kinds, some engines
```

Natively. `build.sh` builds raylib, bgfx, wgpu, Kiss3d, Bevy and Stride, which takes some ten minutes, and needs clang, Rust and .NET 8. For the others: [Godot](https://godotengine.org) 4.8, Python 3.12 with `pip install ursina pyvista open3d-cpu numpy`, and Python 3.11 with `pip install bpy==5.0.1 numpy`. What isn't there is left out.

```
bash bench/engines/build.sh built
BUILT=built GODOT=godot PYTHON=python3.12 PYTHON_BLENDER=python3.11 node bench/engines/native.js 50000 200 3
```
