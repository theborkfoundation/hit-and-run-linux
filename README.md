# The Simpsons Hit & Run: Linux/macOS port

<img width="2538" height="777" alt="Screenshot From 2026-11-02 18-21-11" src="https://github.com/user-attachments/assets/d17480cd-92df-433c-88dd-12667ec562f6" />

A native 64-bit Linux and macOS build of The Simpsons Hit & Run (2003): SDL2 and Vulkan 1.3, with OpenGL as a
fallback. X11 and Wayland, any resolution and aspect ratio, anti-aliasing, controllers, dynamic sun shadows and
optional post-processing shaders.

**Bring your own game.** No game data is included. You need your own copy of the PC game, the folder holding `art/`,
`scripts/` and the `.rcf` files.

> **AI disclaimer.** Aspects of this port are written with the help of an AI coding
> assistant (Claude). Builds are always manually playtested for bugs and crashes.

| Original (2003) | This project |
|---|---|
| Direct3D 8, fixed-function | Vulkan 1.3 (default) or OpenGL 3.3 core, shaders matching Direct3D 8's output |
| Blob shadows | Dynamic sun shadows (Vulkan): ray traced on RTX-class GPUs, shadow map on any other |
| DirectInput | SDL2: keyboard, mouse, any modern gamepad, rumble |
| DirectSound + EAX hardware reverb | Software 3D mixer with EAX-style reverb |
| Bink video | FFmpeg |
| 640x480 to 1600x1200, 4:3 | Any resolution, any aspect ratio, resizable window |

## Running

[![Latest release](https://img.shields.io/github/v/release/zeropaulsy/hit-and-run-linux?label=latest%20release)](https://github.com/zeropaulsy/hit-and-run-linux/releases/latest)

**[Download the latest release](https://github.com/zeropaulsy/hit-and-run-linux/releases/latest)**: a
Linux tarball and AppImage, and a macOS app (prerelease). The release notes explain how to start it; older builds
are on the [Releases](https://github.com/zeropaulsy/hit-and-run-linux/releases) page.

- **Linux:** x86-64, Ubuntu 24.04 / Linux Mint 22 or newer (glibc 2.38+), a Vulkan 1.3 driver (NVIDIA, or Mesa for
  AMD / Intel) or OpenGL 3.3. High shadows need ray tracing (`VK_KHR_ray_query`).
- **macOS:** Apple silicon on macOS 26 Tahoe or newer; Vulkan through MoltenVK, or OpenGL 4.1.

To build it yourself, install the dependencies, then let `play.sh` build and start the game:
```bash
# Debian / Ubuntu
sudo apt install cmake ninja-build python3 build-essential \
    libsdl2-dev libgl-dev libvulkan-dev libopenal-dev \
    libavformat-dev libavcodec-dev libswscale-dev libswresample-dev libavutil-dev
# macOS (Xcode Command Line Tools and Homebrew)
brew install cmake ninja pkgconf sdl2 ffmpeg openal-soft molten-vk vulkan-loader vulkan-headers vulkan-tools

port/play.sh --data "/path/to/The Simpsons - Hit & Run"
```
The first run builds the game, creates `run/` with links to your game data and its own `simpsons.ini` and saves,
then starts it. Your original install is never written to. Add `--no-build` to skip the build, `--mod X` to load a
mod, or game options such as `skipfe` (straight into Level 1), `bonus` (Bonus Game unlocked) or `console`
(developer console on the ` key; type `help`).

## Building from source

Two verified recipes: native Linux x86-64, and Linux arm64 cross-compiled with Zig.
Both produce `srr2` plus `libshar_glslang.so` (the GLSL→SPIR-V helper the Vulkan renderer
loads); the runtime libraries (SDL2, GL, FFmpeg) and your own PC game data are still needed
to run the result — see [Running](#running), `port/package.sh` for the x86-64 portable bundle
(all runtime libraries included) and `port/package-arm64.sh` for arm64 (only
`libshar_glslang.so` bundled; SDL2/FFmpeg/GL come from the OS).

### Linux x86-64 (native)

Tested on Ubuntu 24.04 with GCC 13:

```bash
sudo apt install cmake ninja-build python3 build-essential \
    libsdl2-dev libgl-dev libvulkan-dev libopenal-dev \
    libavformat-dev libavcodec-dev libswscale-dev \
    libswresample-dev libavutil-dev

cmake -S . -B build-linux -G Ninja -DSHAR_64BIT=ON -DCMAKE_BUILD_TYPE=Release
ninja -C build-linux -j"$(nproc)"
# → build-linux/srr2 (+ build-linux/libshar_glslang.so)

port/play.sh --data "/path/to/The Simpsons - Hit & Run" --no-build   # run it
./port/package.sh                                                     # → dist/shar-linux-x86_64-<date>.tar.gz
```

`port/play.sh` without `--no-build` runs the same cmake+ninja steps itself before starting.
GNU Make works too (`-G "Unix Makefiles"`, `make -j`), but the helper scripts above assume Ninja.

### Linux arm64 (Zig cross-compile)

Tested with Zig 0.17.1 (ziglang.org tarball in `/opt`, `zig` on `PATH`). The cross compiler is
`zig cc`/`zig c++` (`port/toolchains/aarch64-linux-zig.cmake`), targeting
`aarch64-linux-gnu.2.39` with zig's bundled libc++.

First prepare an arm64 sysroot — download the Ubuntu arm64 packages and extract them, do **not**
install `:arm64` packages on the x86-64 host (some, like `python3.12-minimal`, clobber host files):

```bash
sudo apt install binutils-aarch64-linux-gnu   # aarch64-capable objcopy for the pddigl rename step
sudo dpkg --add-architecture arm64
# Ubuntu's main archive is amd64-only; arm64 lives on the ports archive. Add
# /etc/apt/sources.list.d/arm64-ports.sources (deb822):
#   Types: deb / URIs: http://ports.ubuntu.com/ubuntu-ports/
#   Suites: noble noble-updates noble-security
#   Components: main restricted universe multiverse / Architectures: arm64
#   Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
sudo apt-get update

mkdir -p arm64-debs
sudo apt-get install -y --download-only -o Dir::Cache::archives=$PWD/arm64-debs \
    libc6-dev:arm64 libstdc++-13-dev:arm64 libsdl2-dev:arm64 libgl-dev:arm64 \
    libegl-dev:arm64 libvulkan-dev:arm64 libopenal-dev:arm64 libavformat-dev:arm64 \
    libavcodec-dev:arm64 libswscale-dev:arm64 libswresample-dev:arm64 libavutil-dev:arm64

sudo mkdir -p /opt/aarch64-sysroot
for f in arm64-debs/*.deb; do sudo dpkg -x "$f" /opt/aarch64-sysroot; done
sudo rm -rf /opt/aarch64-sysroot/lib && sudo ln -s usr/lib /opt/aarch64-sysroot/lib
sudo mkdir -p /opt/aarch64-sysroot/host-tools
sudo ln -sf /usr/bin/aarch64-linux-gnu-objcopy /opt/aarch64-sysroot/host-tools/objcopy
```

Then build (`host-tools` first on `PATH` so the pddigl `objcopy` step uses the arm64-capable one):

```bash
PATH=/opt/aarch64-sysroot/host-tools:$PATH \
cmake -S . -B build-linux-arm64 -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE=port/toolchains/aarch64-linux-zig.cmake \
    -DSHAR_AARCH64_SYSROOT=/opt/aarch64-sysroot \
    -DSHAR_64BIT=ON -DCMAKE_BUILD_TYPE=Release
ninja -C build-linux-arm64 -j"$(nproc)"
# → build-linux-arm64/srr2 (ARM aarch64) (+ build-linux-arm64/libshar_glslang.so)
file build-linux-arm64/srr2
```

Notes: zig's linker (lld) rejects `-Wl,--exclude-libs,ALL`, so the toolchain sets
`SHAR_NO_EXCLUDE_LIBS=ON` (the version scripts still localize the game's `operator new` and
glslang's exports). The arm64 build is compile-verified, smoke-tested under
`qemu-aarch64-static -L /opt/aarch64-sysroot`, and run on a real board (Orange Pi Zero 3,
sway/Wayland, panvk/Mali-G31 through the dynamic-rendering extensions). Package it with
`port/package-arm64.sh`: the bundle's `lib/` holds only `libshar_glslang.so`; SDL2, FFmpeg,
GL/EGL and the Vulkan loader/ICDs come from the target OS (runtime packages listed in the
bundle's `README.txt`), and the target needs glibc ≥ 2.39.

#### Minimum-size presets

`CMakePresets.json` carries MinSizeRel presets for both recipes above (`-Os`, `NDEBUG`, and no
debug info — the presets add `-g0` to override the project's unconditional `-g`; the arm64 preset
also strips at link time with `-s` because zig cc keeps debug info from a bare `-g` despite `-g0`):

```bash
cmake --preset linux-x64-minsize
cmake --build --preset linux-x64-minsize          # → build-linux-minsize/srr2 (6.9 MB)

PATH=/opt/aarch64-sysroot/host-tools:$PATH cmake --preset linux-arm64-zig-minsize
PATH=/opt/aarch64-sysroot/host-tools:$PATH cmake --build --preset linux-arm64-zig-minsize
# → build-linux-arm64-minsize/srr2 (4.3 MB, stripped)
```

The x86-64 binary keeps its symbol table (no `.debug_*` sections, so crash backtraces still
resolve); the arm64 binary is fully stripped. Both are otherwise the same release configuration
as the recipes above.

With [just](https://github.com/casey/just) installed (`sudo apt install just`), the `justfile`
wraps all of the above: `just build`, `just build-minsize`, `just arm64`, `just arm64-minsize`,
`just run`, `just package`, `just package-arm64`, `just deploy-pi`, `just test-pi`, `just clean`
(`just --list` shows them all).

Other distributions, Intel Macs, build options and debug switches: see the README on the
[`dev` branch](https://github.com/zeropaulsy/hit-and-run-linux/tree/dev), where development happens.

## Settings

Options > Graphics (front end or pause menu) holds the port's own settings, saved in `simpsons.ini`:

| Setting | Values | ini key |
|---|---|---|
| Renderer | Vulkan (default), OpenGL; applies at the next start | `renderer=vulkan\|opengl` |
| Anti-aliasing | Off, 2x, 4x (default), 8x | `antialiasing=` |
| Shaders | Off, or a pack from `shaders/`: `vanilla-pack`, `soft-pack`, `toon-pack` or [your own](shaders/README.md) | `shaders=` |
| Shadows | Off, Low (default), High; Vulkan only. **F9** cycles them in game | `shadows=off\|low\|high` |
| Wide HUD | Off (default), On: HUD at the window edges on wide and tall windows | `widehud=yes` |

Sun shadows follow the sun or moon painted in each level's sky. **Low** bakes the world's shadow into a map on any
Vulkan GPU, and cars and characters keep blob shadows. **High** ray traces cars and characters too, and takes the sun
off covered places such as tunnels. OpenGL draws the original blob shadows. On macOS, High runs as Low.

**Language:** `language=english` (default), `french`, `german` or `spanish` in `simpsons.ini` sets the text, loading
screens, speech and localized movies. Speech needs that language's voice file in your game folder (`dialogf.rcf`,
`dialogg.rcf` or `dialogs.rcf`); without it you get English voices with translated text.

## Mods (work in progress)

Mods for Lucas' Simpsons Hit & Run Mod Launcher load without the launcher, as a `.lmlm` package or an extracted mod
folder (the one holding `Meta.ini`). Back up your saves first.

```bash
port/play.sh --data DIR --mod ~/mods/SomeMod.lmlm --mod ~/mods/AnotherModFolder
```
On macOS, drag mods onto the app's icon. Repeat `--mod` to load several; if two replace the same file, the first
wins. Mods load only for that run. Nearly every launcher hack works, including Lua scripting; the log
(`run/logs/last-session.log`) lists each mod loaded and any hack it uses that isn't supported yet. When reporting a
mod problem, include the mod's name and version and that log.

## Platforms

| Platform | Status |
|---|---|
| Linux x86-64 | **Fully playtested**: game completed to 100% |
| Linux x86 (32-bit, legacy) | Playable, tested through Levels 1-7 |
| macOS Apple silicon / Intel | **Prerelease.** Runs end to end on an Apple M2 (MoltenVK) and Intel Big Sur (OpenGL); no long play session yet |
| Windows x64 | Planned |

Vulkan is tested on NVIDIA, AMD (Mesa RADV) and Mesa's lavapipe; Intel hardware not yet.

## Credits

- [Donut Team](https://donutteam.com/), for Lucas' Simpsons Hit & Run Mod Launcher and their years of work on
  modding tools, documentation and research into the game. The mod support in this port follows the format and
  hacks their launcher defined. [Support them on Ko-fi](https://ko-fi.com/donutteam).
- [The Mod Bakery](https://modbakery.donutteam.com/), and the modders who publish there, for hosting and keeping
  the game's mods available over the years.

## License

The port's own work is licensed under the [Mozilla Public License 2.0](LICENSE): everything under `port/`
(except `port/third_party/`), `shaders/` and `mod/`, and the files the port adds elsewhere.

The MPL does not cover the original game. Its source in `code/`, `libs/` and `build/` is © Radical Entertainment
(see the notices in those files), and the port's changes to those files do not change their copyright. No game
data is included. Third-party code in `port/third_party/` (Lua, glslang, stb, DejaVu) keeps its own license, found
next to it.
