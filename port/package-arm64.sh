#!/bin/bash
# Package the arm64 (Zig cross) build for another machine: dist/shar-linux-arm64-<date>/ and a .tar.gz,
# holding srr2, every library it needs from the sysroot except the ones that must come from the target
# system (glibc, the OpenGL/EGL/Vulkan and X11/Wayland stack, which goes with the graphics driver --
# the Vulkan loader is dlopened, so it comes from the system too), the example shaders and a launcher
# (run.sh, generated from package.sh's template with the arch flag flipped).
# usage: SHAR_AARCH64_SYSROOT=/opt/aarch64-sysroot port/package-arm64.sh
# Requires: build-linux-arm64/srr2 (see port/toolchains/aarch64-linux-zig.cmake and README.md),
# an extracted Ubuntu arm64 sysroot, python3 and an aarch64-capable readelf (binutils-aarch64-linux-gnu).
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BUILD=${SHAR_ARM64_BUILD:-$ROOT/build-linux-arm64}
SYSROOT=${SHAR_AARCH64_SYSROOT:-/opt/aarch64-sysroot}
LIBDIR=$SYSROOT/usr/lib/aarch64-linux-gnu
READELF=${READELF:-$(command -v aarch64-linux-gnu-readelf || command -v readelf)}
NAME=shar-linux-arm64-$(date +%Y%m%d)
OUT=$ROOT/dist/$NAME

[ -x "$BUILD/srr2" ] || { echo "no arm64 build in $BUILD (see README.md: Linux arm64)" >&2; exit 1; }
[ -d "$LIBDIR" ] || { echo "no arm64 sysroot at $SYSROOT (see README.md: Linux arm64)" >&2; exit 1; }
[ -n "$READELF" ] && [ -x "$READELF" ] || { echo "no aarch64 readelf (install binutils-aarch64-linux-gnu)" >&2; exit 1; }

rm -rf "$OUT"
mkdir -p "$OUT/lib"
cp "$BUILD/srr2" "$OUT/srr2"
cp "$BUILD/libshar_glslang.so" "$OUT/lib/"
cp -r "$ROOT/shaders" "$OUT/shaders"

# Libraries: the DT_NEEDED closure of srr2 + libshar_glslang.so within the sysroot, except glibc and
# the graphics/windowing stack (same exclusion as port/package.sh).
python3 - "$BUILD/srr2" "$OUT/lib/libshar_glslang.so" "$LIBDIR" "$OUT/lib" "$READELF" <<'PYEOF'
import os, re, shutil, subprocess, sys

seeds = [sys.argv[1], sys.argv[2]]
libdir, outdir, readelf = sys.argv[3], sys.argv[4], sys.argv[5]
SYSTEM = re.compile(r'^(libc\.so|libm\.so|libmvec\.so|libresolv\.so|libpthread\.so|libdl\.so|librt\.so|'
                    r'ld-linux|linux-gate|libGL\.so|libGLX\.so|libGLdispatch\.so|libEGL\.so|libOpenGL\.so|'
                    r'libgbm\.so|libdrm\.so|libX|libxcb|libxkbcommon|libwayland|libdecor)')

def needed(path):
    out = subprocess.run([readelf, "-d", path], capture_output=True, text=True).stdout
    return re.findall(r'\(NEEDED\)\s+Shared library: \[([^\]]+)\]', out)

# soname -> file in the sysroot (shallowest match, e.g. pulseaudio/libpulsecommon-*.so)
index = {}
for dirpath, _dirs, files in os.walk(libdir):
    for f in files:
        p = os.path.join(dirpath, f)
        depth = dirpath.count(os.sep)
        if f not in index or depth < index[f][0]:
            index[f] = (depth, p)

seen, queue = set(), list(seeds)
while queue:
    path = queue.pop(0)
    if path in seen:
        continue
    seen.add(path)
    for soname in needed(path):
        if SYSTEM.match(soname):
            continue
        dest = os.path.join(outdir, soname)
        if not os.path.exists(dest):
            hit = index.get(soname)
            if not hit:
                sys.exit(f"package-arm64: {soname} (needed by {path}) not found in {libdir}")
            shutil.copyfile(hit[1], dest)
            print(f"bundled {soname}")
        queue.append(dest)
PYEOF

# Launcher: reuse package.sh's run.sh template; @X64@=0 selects non-x86-64 system libs in ldconfig -p
awk '/^cat > "\$OUT\/run.sh" <<.EOF.$/{f=1; next} /^EOF$/{f=0} f' "$ROOT/port/package.sh" > "$OUT/run.sh"
sed -i "s/@X64@/0/" "$OUT/run.sh"
chmod +x "$OUT/run.sh"

# The newest glibc anything in the package needs (the target system's must be at least this)
GLIBC=$("$READELF" -V "$OUT/srr2" "$OUT"/lib/* 2>/dev/null | grep -oE 'GLIBC_[0-9.]+' | sed 's/GLIBC_//' | sort -Vu | tail -1)
cat > "$OUT/README.txt" <<EOF
The Simpsons Hit & Run - Linux port, arm64 (test build)

Needs: a 64-bit ARM Linux as new as Ubuntu 24.04 (glibc $GLIBC) with a desktop
(its graphics driver and X11 / Wayland libraries, present on any desktop install;
the Vulkan loader and ICDs also come from the system -- Mesa panfrost or lavapipe
on ARM boards), and your own copy of the PC game's data. SDL2, FFmpeg and the
other runtime libraries are bundled in lib/; nothing needs to be installed.

1. On a minimal Ubuntu 24.04 arm64 system, the system libraries to have are:
     sudo apt install libgl1 libegl1 libx11-6 libxext6 libxcursor1 libxi6 libxrandr2 \\
         libxfixes3 libxkbcommon0 libwayland-client0 libwayland-cursor0 libwayland-egl1 \\
         libdecor-0-0 libxrender1 libxcb-shm0 libxcb-render0 libxcb-dri3-0 libgbm1 libdrm2 libvulkan1
2. Start it:  ./run.sh "/path/to/The Simpsons - Hit & Run"
   (afterwards just ./run.sh; options go after the path or on their own, e.g. ./run.sh skipfe)
   Or extract this package's contents into the game folder and run ./run.sh there.
   Mods (Mod Launcher .lmlm files or mod folders):  ./run.sh --mod MyMod.lmlm --mod OtherMod

Settings: run/simpsons.ini. Shaders: packs in shaders/ (M toggles them in game).
A crash or problem: send run/logs/last-session.log.
EOF

tar -C "$ROOT/dist" -czf "$ROOT/dist/$NAME.tar.gz" "$NAME"
echo "$OUT"
echo "$ROOT/dist/$NAME.tar.gz ($(du -h "$ROOT/dist/$NAME.tar.gz" | cut -f1)), $(ls "$OUT/lib" | wc -l) libraries, needs glibc $GLIBC"
