# Task runner recipes. Install: sudo apt install just  (then: just --list)
# Builds mirror README.md "Building from source"; minsize variants use CMakePresets.json.

# List recipes
default:
    just --list

# Native x86-64 Release build (build-linux/)
build:
    cmake -S . -B build-linux -G Ninja -DSHAR_64BIT=ON -DCMAKE_BUILD_TYPE=Release
    cmake --build build-linux -j

# Native x86-64 MinSizeRel build via preset (build-linux-minsize/)
build-minsize:
    cmake --preset linux-x64-minsize
    cmake --build --preset linux-x64-minsize -j

# Arm64 Release build via Zig cross toolchain (build-linux-arm64/)
arm64:
    #!/usr/bin/env bash
    set -euo pipefail
    export PATH=/opt/aarch64-sysroot/host-tools:$PATH
    cmake -S . -B build-linux-arm64 -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE=port/toolchains/aarch64-linux-zig.cmake \
        -DSHAR_AARCH64_SYSROOT=/opt/aarch64-sysroot \
        -DSHAR_64BIT=ON -DCMAKE_BUILD_TYPE=Release
    cmake --build build-linux-arm64 -j

# Arm64 MinSizeRel build via preset (build-linux-arm64-minsize/)
arm64-minsize:
    #!/usr/bin/env bash
    set -euo pipefail
    export PATH=/opt/aarch64-sysroot/host-tools:$PATH
    cmake --preset linux-arm64-zig-minsize
    cmake --build --preset linux-arm64-zig-minsize -j

# Run the game (native build) with your PC game data: just run [--data DIR [game args...]]
run args='--data ~/Downloads/ts-har':
    ./port/play.sh {{args}}

# Package the x86-64 build (dist/shar-linux-x86_64-<date>.tar.gz, all runtime libs bundled)
package:
    ./port/package.sh

# Package the arm64 build (dist/shar-linux-arm64-<date>.tar.gz, only libshar_glslang.so bundled)
package-arm64:
    ./port/package-arm64.sh

# Copy the newest arm64 tarball to the Orange Pi and unpack it to ~/hitnrun-arm64/bundle/
deploy-pi host='opiz3':
    #!/usr/bin/env bash
    set -euo pipefail
    tarball=$(ls -t dist/shar-linux-arm64-*.tar.gz | head -1)
    echo "deploying $tarball to {{host}}"
    scp -q "$tarball" {{host}}:hitnrun-arm64/
    ssh {{host}} 'cd ~/hitnrun-arm64 && rm -rf bundle && mkdir bundle && tar -xzf shar-linux-arm64-*.tar.gz -C bundle --strip-components=1 && ls bundle'

# Smoke-test the deployed bundle on the Pi under sway-vnc-kiosk (requires deploy-pi and ~/hitnrun-arm64/skeleton)
test-pi host='opiz3':
    ssh {{host}} 'cd ~/hitnrun-arm64/bundle && timeout --signal=TERM --kill-after=10 90 ~/.local/bin/sway-vnc-kiosk run -- env PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1 SHAR_NO_AUDIO=1 SHAR_QUIT_AT=30000 ./run.sh ~/hitnrun-arm64/skeleton; echo exit=$?; tail -n 15 run/logs/last-session.log'

# Remove local build directories and bundles
clean:
    rm -rf build-linux build-linux-minsize build-linux-arm64 build-linux-arm64-minsize
    rm -rf dist/shar-linux-x86_64-* dist/shar-linux-arm64-*
