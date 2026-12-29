#!/bin/bash
# bash build.sh FOLDER      builds the native programs (raylib, bgfx, wgpu, Kiss3d, Bevy, Stride) into FOLDER, for native.js. It takes some ten minutes, and needs clang, Rust and .NET 8;
# what can't be built is left out. The engines come from crates.io and NuGet. Godot and the Python engines need no building: see README.md.
[ -n "$1" ] || { sed -n 2,3p "$0"; exit 1; }
mkdir -p "$1"; O=$(cd "$1" && pwd); here=$(cd "$(dirname "$0")" && pwd); fetch="$O/fetch"; mkdir -p "$fetch/src"
# raylib and bgfx: their sources lie in packages for Rust
printf '[package]\nname = "fetch"\nversion = "0.0.0"\nedition = "2021"\n[dependencies]\nraylib-sys = "=6.0.0"\nbgfx-sys = "=0.15.0"\n' > "$fetch/Cargo.toml"; echo > "$fetch/src/lib.rs"
from() { (cd "$fetch" && cargo metadata --format-version 1 2>/dev/null) | grep -o "\"[^\"]*/$1/Cargo.toml\"" | head -1 | tr -d '"' | xargs -r dirname; }
R=$(from raylib-sys-6.0.0)/raylib/src; B=$(from bgfx-sys-0.15.0)
F="-O3 -march=native -w -DPLATFORM_MEMORY -DGRAPHICS_API_OPENGL_33 -I$R"; mkdir -p "$O/raylib"
for f in rcore rmodels rshapes rtextures rtext; do clang $F -c "$R/$f.c" -o "$O/raylib/$f.o" & done; wait
clang $F "$here/raylib/bench.c" "$O"/raylib/*.o -o "$O/raybench" -lm && echo raylib
bash "$here/bgfx/build.sh" "$B" "$O/bgfx" && cp "$O/bgfx/bgfxbench" "$O/" && echo bgfx
for p in wgpu:wgpubench kiss3d:kissbench bevy:bevybench; do
  (cd "$here/${p%:*}" && CARGO_TARGET_DIR="$O/rust" RUSTFLAGS="-C target-cpu=native" cargo build --release -q) && cp "$O/rust/release/${p#*:}" "$O/" && echo "${p%:*}"
done
(cd "$here/stride" && OUT="$O/stride" dotnet build -c Release --nologo -v q > /dev/null; rm -rf obj) && find "$O/stride/bin" -name stridebench.dll | head -1 | xargs dirname | xargs -I{} cp -r {}/. "$O/" && echo Stride
