#!/bin/bash
# Package the arm64 (Zig cross) build for another machine: dist/shar-linux-arm64-<date>/ and a .tar.gz,
# holding srr2, lib/ with libshar_glslang.so only (the one library no distro ships; everything else --
# SDL2, FFmpeg, GL/EGL, the Vulkan loader, X11/Wayland -- comes from the target OS, see README.txt),
# the example shaders and a launcher (run.sh, generated from package.sh's template with the arch flag flipped).
# usage: port/package-arm64.sh
# Requires: build-linux-arm64/srr2 (see port/toolchains/aarch64-linux-zig.cmake and README.md)
# and an aarch64-capable readelf (binutils-aarch64-linux-gnu) for the glibc floor in README.txt.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BUILD=${SHAR_ARM64_BUILD:-$ROOT/build-linux-arm64}
READELF=${READELF:-$(command -v aarch64-linux-gnu-readelf || command -v readelf)}
NAME=shar-linux-arm64-$(date +%Y%m%d)
OUT=$ROOT/dist/$NAME

[ -x "$BUILD/srr2" ] || { echo "no arm64 build in $BUILD (see README.md: Linux arm64)" >&2; exit 1; }
[ -x "$BUILD/libshar_glslang.so" ] || { echo "no libshar_glslang.so in $BUILD (see README.md: Linux arm64)" >&2; exit 1; }
[ -n "$READELF" ] && [ -x "$READELF" ] || { echo "no aarch64 readelf (install binutils-aarch64-linux-gnu)" >&2; exit 1; }

rm -rf "$OUT"
mkdir -p "$OUT/lib"
cp "$BUILD/srr2" "$OUT/srr2"
cp "$BUILD/libshar_glslang.so" "$OUT/lib/"
cp -r "$ROOT/shaders" "$OUT/shaders"

# Launcher: reuse package.sh's run.sh template; @X64@=0 selects non-x86-64 system libs in ldconfig -p
awk '/^cat > "\$OUT\/run.sh" <<.EOF.$/{f=1; next} /^EOF$/{f=0} f' "$ROOT/port/package.sh" > "$OUT/run.sh"
sed -i "s/@X64@/0/" "$OUT/run.sh"
chmod +x "$OUT/run.sh"

# The newest glibc anything in the package needs (the target system's must be at least this)
GLIBC=$("$READELF" -V "$OUT/srr2" "$OUT"/lib/* 2>/dev/null | grep -oE 'GLIBC_[0-9.]+' | sed 's/GLIBC_//' | sort -Vu | tail -1)
cat > "$OUT/README.txt" <<EOF
The Simpsons Hit & Run - Linux port, arm64 (test build)

Needs: a 64-bit ARM Linux as new as Ubuntu 24.04 (glibc $GLIBC) with a desktop
graphics driver (Mesa panfrost or lavapipe on ARM boards), the runtime libraries
below installed from the OS, and your own copy of the PC game's data.
lib/ contains only libshar_glslang.so, which no distro ships; everything else
comes from the system.

1. Install the runtime libraries (Debian / Ubuntu, arm64):
     sudo apt install libsdl2-2.0-0 libgl1 libegl1 libvulkan1 \\
         libavformat60 libavcodec60 libswscale7 libswresample4 libavutil58 \\
         libx11-6 libxext6 libxcursor1 libxi6 libxrandr2 libxfixes3 libxkbcommon0 \\
         libwayland-client0 libwayland-cursor0 libwayland-egl1 libdecor-0-0 \\
         libxrender1 libxcb-shm0 libxcb-render0 libxcb-dri3-0 libgbm1 libdrm2
   (the X11/Wayland libraries are pulled in by libsdl2-2.0-0 on a desktop install;
   the Vulkan loader and ICDs come from the system too.)
2. Start it:  ./run.sh "/path/to/The Simpsons - Hit & Run"
   (afterwards just ./run.sh; options go after the path or on their own, e.g. ./run.sh skipfe)
   Or extract this package's contents into the game folder and run ./run.sh there.
   Mods (Mod Launcher .lmlm files or mod folders):  ./run.sh --mod MyMod.lmlm --mod OtherMod

Settings: run/simpsons.ini. Shaders: packs in shaders/ (M toggles them in game).
A crash or problem: send run/logs/last-session.log.
EOF

tar -C "$ROOT/dist" -czf "$ROOT/dist/$NAME.tar.gz" "$NAME"
echo "$OUT"
echo "$ROOT/dist/$NAME.tar.gz ($(du -h "$ROOT/dist/$NAME.tar.gz" | cut -f1)), $(ls "$OUT/lib" | wc -l) library in lib/, needs glibc $GLIBC"
