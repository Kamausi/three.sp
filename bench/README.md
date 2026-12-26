# three.sp against the family of C

The same eight kinds of work for a 3D library, written with care in each language: C (`scene.h`, `bench.c`), C++ (`bench.cpp`), Objective-C (`bench.m`), C# (`cs/`) and Sprout with three.sp (`bench.sp`). C also as WebAssembly, the way a web page would run it. One thread each. Every frame ends with choosing what's in view and writing 16 numbers for each thing for the graphics card, and all of them have to say the same in the end.

`node bench/run.js` builds and times whatever is installed here (five minutes, on a machine that does nothing else). C, C++ and Objective-C are built by clang and gcc with `-O2`, `-O3` and `-Ofast`, always with `-march=native`, and the quickest counts, for each kind of work anew.

The programs in the other languages stay as they are while three.sp gets quicker. (Making one of them better is always welcome.)

## Before any of that work

Milliseconds for the frame in the middle, with 50,000 things. three.sp was behind everywhere:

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
