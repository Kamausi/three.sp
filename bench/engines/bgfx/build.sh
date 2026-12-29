#!/bin/bash
# bash build.sh FOLDER_OF_BGFX FOLDER_FOR_WHAT_IS_BUILT      (the first holds bgfx, bimg and bx, as the package bgfx-sys of crates.io does)
set -e; B=$1; O=$2; here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$O"
F="-O3 -march=native -std=c++20 -fno-exceptions -fno-rtti -fno-strict-aliasing -w -D__STDC_FORMAT_MACROS -DBX_CONFIG_DEBUG=0 -DBIMG_DECODE_ASTC=0 -DBGFX_CONFIG_MULTITHREADED=0 -DBGFX_CONFIG_RENDERER_NOOP=1 -DBGFX_CONFIG_RENDERER_VULKAN=0 -DBGFX_CONFIG_RENDERER_OPENGL=0 -DBGFX_CONFIG_RENDERER_OPENGLES=0 -DBGFX_CONFIG_RENDERER_WEBGPU=0 -I$B/bgfx/include -I$B/bgfx/3rdparty -I$B/bgfx/3rdparty/khronos -I$B/bx/include -I$B/bx/3rdparty -I$B/bimg/include -I$B/bimg/3rdparty -I$B/bimg/3rdparty/astc-encoder/include -I$B/bimg/3rdparty/tinyexr/deps/miniz"
[ -f "$O/bx.o" ] || clang++ $F -c "$B/bx/src/amalgamated.cpp" -o "$O/bx.o" &
[ -f "$O/bimg.o" ] || clang++ $F -c "$B/bimg/src/image.cpp" -o "$O/bimg.o" &
[ -f "$O/gnf.o" ] || clang++ $F -c "$B/bimg/src/image_gnf.cpp" -o "$O/gnf.o" &
[ -f "$O/bgfx.o" ] || clang++ $F -c "$B/bgfx/src/amalgamated.cpp" -o "$O/bgfx.o" &
wait
clang++ $F "$here/bench.cpp" "$O/bx.o" "$O/bimg.o" "$O/gnf.o" "$O/bgfx.o" -o "$O/bgfxbench" -lpthread -ldl
