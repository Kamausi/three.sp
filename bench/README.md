# three.sp against the family of C

The same eight kinds of work for a 3D library, written with care in each language: C (`scene.h`, `bench.c`), C++ (`bench.cpp`), Objective-C (`bench.m`), C# (`cs/`) and Sprout with three.sp (`bench.sp`). C also as WebAssembly, the way a web page would run it. One thread each. Every frame ends with choosing what's in view and writing 16 numbers for each thing for the graphics card, and all of them have to say the same in the end.

`node bench/run.js` builds and times whatever is installed here (five minutes, on a machine that does nothing else). C, C++ and Objective-C are built by clang and gcc with `-O2`, `-O3` and `-Ofast`, always with `-march=native`, and the quickest counts, for each kind of work anew.

The programs in the other languages stay as they are while three.sp gets quicker. (Making one of them better is always welcome.)

## Now

Milliseconds for the frame in the middle, the least of six runs, on 28 December 2026 (one thread of a 2.1 GHz Intel Xeon with AVX-512; clang 18, gcc 13, .NET 8, Node 22):

| 50,000 things | three.sp | C | C++ | Objective-C | C# |
|---|---:|---:|---:|---:|---:|
| every thing turns | **1.07** | 1.39 | 1.35 | 1.67 | 3.02 |
| every thing moves, four shapes | **1.08** | **1.08** | 1.13 | 1.24 | 2.18 |
| groups of 49 turn | **0.77** | 0.87 | 0.94 | 1.13 | 1.95 |
| only the camera moves | **0.35** | 0.57 | 0.60 | 0.54 | 0.97 |
| see-through, sorted by depth | **0.92** | 1.19 | 1.29 | 1.17 | 1.65 |
| a new scene | **1.87** | 3.89 | 4.96 | 4.40 | 6.36 |
| a knot and a ball, 80,000 corners | 2.13 | **1.47** | 4.16 | 1.74 | 6.07 |
| 100 rays, 1,000 knots | **0.34** | 3.50 | 3.96 | 3.51 | 7.51 |

As WebAssembly, in Node:

| 50,000 things | three.sp | C |
|---|---:|---:|
| every thing turns | **1.69** | 2.87 |
| every thing moves, four shapes | **1.17** | 1.54 |
| groups of 49 turn | **0.92** | 1.49 |
| only the camera moves | **0.36** | 0.80 |
| see-through, sorted by depth | **1.63** | 1.70 |
| a new scene | 2.62 | **2.09** |
| a knot and a ball, 80,000 corners | **1.50** | 2.52 |
| 100 rays, 1,000 knots | **0.55** | 6.41 |

Not ahead yet: natively, things that move are level with C. Making a knot and a ball anew takes longer in most frames, though not in the best one (1.28 against 1.39 ms): memory is given back to the system and asked for again each time. As WebAssembly, a whole new scene takes longer.

What makes the difference:

- **Turning and moving:** three.sp keeps every x in one list, every y in another. A loop over those starts eight rounds at once natively and two in WebAssembly, sines and "is it in view?" included, and puts the numbers in their places one thing after the other. The C programs keep a thing's x, y and z side by side, as is usual, and their compilers do one thing at a time there.
- **What didn't change stays:** both sides work out only what moved, turned or grew. three.sp also keeps the finished 16 numbers of each thing, so a frame in which only the camera moves is choosing and copying.
- **A knot and a ball:** three.sp works out each ring's sines once.
- **Rays:** three.sp keeps a ball round every 32 triangles and asks that first. That's a better method, not a faster language. C could do the same.

To be fair:

- C laid out like three.sp and written by hand with vector instructions is quicker still: 0.46 to 0.68 ms for the first kind, depending on how much it may leave out, where three.sp needs 0.9 in its best frame.
- Every program gives back a scene's memory when it's done with it, inside the timed part. As WebAssembly three.sp does that with `free()`, C with its own.
- The answers are the same to 0.2 percent (C works with 32 bits); with see-through things to 5 percent, because those at the same depth may be sorted either way.

## Before any of that work

three.sp as it was on 26 December 2026, behind everywhere:

| 50,000 things | three.sp | C | C++ | Objective-C | C# |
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

| 50,000 things | three.sp | C |
|---|---:|---:|
| every thing turns | 10.52 | **2.85** |
| every thing moves, four shapes | 7.99 | **1.51** |
| groups of 49 turn | 10.40 | **1.25** |
| only the camera moves | 4.62 | **0.82** |
| see-through, sorted by depth | 20.17 | **1.65** |
| a new scene | 34.25 | **2.08** |
| a knot and a ball, 80,000 corners | 21.77 | **2.51** |
| 100 rays, 1,000 knots | 26.22 | **5.72** |
