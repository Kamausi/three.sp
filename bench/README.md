# three.spr against the family of C

The same eight kinds of work for a 3D library, written with care in each language: C (`scene.h`, `bench.c`), C++ (`bench.cpp`), Objective-C (`bench.m`), C# (`cs/`) and Sprout with three.spr (`bench.spr`). C also as WebAssembly, the way a web page would run it. One thread each. Every frame ends with choosing what's in view and writing 16 numbers for each thing for the graphics card, and all of them have to say the same in the end.

`node bench/run.js` builds and times whatever is installed here (five minutes, on a machine that does nothing else). C, C++ and Objective-C are built by clang and gcc with `-O2`, `-O3` and `-Ofast`, always with `-march=native`, and the quickest counts, for each kind of work anew.

The programs in the other languages stay as they are while three.spr gets quicker. (Making one of them better is always welcome.)

## Now

Milliseconds for the frame in the middle, the least of six runs, on 29 December 2026 (one thread of a 2.1 GHz Intel Xeon with AVX-512; clang 18, gcc 13, .NET 8, Node 22):

| 50,000 things | three.spr | C | C++ | Objective-C | C# |
|---|---:|---:|---:|---:|---:|
| every thing turns | **0.78** | 1.25 | 1.20 | 1.47 | 2.44 |
| every thing moves, four shapes | **0.49** | 1.05 | 1.01 | 1.06 | 2.15 |
| groups of 49 turn | **0.62** | 0.86 | 0.94 | 1.06 | 1.96 |
| only the camera moves | **0.04** | 0.53 | 0.54 | 0.53 | 0.93 |
| see-through, sorted by depth | **0.62** | 0.91 | 0.95 | 0.90 | 1.36 |
| a new scene | **1.00** | 3.31 | 4.23 | 3.76 | 5.54 |
| a knot and a ball, 80,000 corners | **0.64** | 1.35 | 3.59 | 1.55 | 5.25 |
| 100 rays, 1,000 knots | **0.03** | 3.35 | 3.47 | 3.45 | 7.38 |

As WebAssembly, in Node:

| 50,000 things | three.spr | C |
|---|---:|---:|
| every thing turns | **1.37** | 2.35 |
| every thing moves, four shapes | **0.72** | 1.50 |
| groups of 49 turn | **0.87** | 1.22 |
| only the camera moves | **0.09** | 0.73 |
| see-through, sorted by depth | **0.98** | 1.35 |
| a new scene | **1.58** | 1.84 |
| a knot and a ball, 80,000 corners | **0.74** | 2.04 |
| 100 rays, 1,000 knots | **0.14** | 5.83 |

What makes the difference:

- **Turning and moving:** three.spr keeps every x in one list, every y in another. A loop over those does eight rounds at once natively and two in WebAssembly, sines included. The C programs keep a thing's x, y and z side by side, as is usual, and their compilers do one thing at a time there. A thing that's only placed, never turned or sized, needs 16 bytes on the graphics card with three.spr, not 64.
- **What didn't change stays where it is:** both sides work out only what moved, turned or grew. The C programs then choose what's in view and copy that, all of it in every frame. three.spr leaves every row in its place, and writes only those that are different. Of things that rest, it asks a box around 64 of them first whether they may be in view.
- **A new scene:** making a thing is only writing down what it is. Everything else happens when the frame begins, for all of them together.
- **A knot and a ball:** each ring's sines are worked out once, and how far the corners can be from the middle is plain from how the shape is made. The C programs go through all corners twice to find that out, as three.js does.
- **Rays:** three.spr puts boxes around things that are close together, and around triangles, and asks those first. The C programs ask a ball around every thing, then all of its triangles.

Rows that stay, boxes, and shapes that know how large they are: those are better methods, not a faster language. C could do the same.

To be fair:

- C laid out like three.spr and written by hand with vector instructions is quicker still: 0.46 to 0.68 ms for the first kind, depending on how much it may leave out, where three.spr needs 0.73 in its best frame.
- Every program gives back a scene's memory when it's done with it, inside the timed part. As WebAssembly three.spr does that with `free()`, C with its own.
- The answers are the same to 0.2 percent (C works with 32 bits); with see-through things to 5 percent, because those at the same depth may be sorted either way.

How three.spr compares with other 3D engines is in [engines/](engines/README.md).

## Before any of that work

three.spr as it was on 26 December 2026, behind everywhere:

| 50,000 things | three.spr | C | C++ | Objective-C | C# |
|---|---:|---:|---:|---:|---:|
| every thing turns | 3.94 | **1.44** | 1.49 | 1.77 | 2.94 |
| every thing moves, four shapes | 3.04 | **1.07** | 1.22 | 1.19 | 2.20 |
| groups of 49 turn | 2.97 | 1.04 | **0.93** | 1.05 | 2.23 |
| only the camera moves | 1.59 | **0.58** | 0.64 | 0.59 | 1.09 |
| see-through, sorted by depth | 21.66 | **1.20** | 1.32 | 1.33 | 1.72 |
| a new scene | 9.89 | **4.15** | 5.60 | 4.86 | 8.07 |
| a knot and a ball, 80,000 corners | 5.20 | **1.80** | 5.04 | 1.87 | 7.72 |
| 100 rays, 1,000 knots | 6.17 | 3.53 | 3.43 | **3.30** | 7.20 |

As WebAssembly, in Node:

| 50,000 things | three.spr | C |
|---|---:|---:|
| every thing turns | 10.52 | **2.85** |
| every thing moves, four shapes | 7.99 | **1.51** |
| groups of 49 turn | 10.40 | **1.25** |
| only the camera moves | 4.62 | **0.82** |
| see-through, sorted by depth | 20.17 | **1.65** |
| a new scene | 34.25 | **2.08** |
| a knot and a ball, 80,000 corners | 21.77 | **2.51** |
| 100 rays, 1,000 knots | 26.22 | **5.72** |
