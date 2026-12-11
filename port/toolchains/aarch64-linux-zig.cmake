# Cross-compile Linux aarch64 with zig cc/c++ (zig's bundled clang + libc++).
#
# Usage:
#   PATH=/opt/aarch64-sysroot/host-tools:$PATH \
#   cmake -S . -B build-linux-arm64 -G Ninja \
#       -DCMAKE_TOOLCHAIN_FILE=port/toolchains/aarch64-linux-zig.cmake \
#       -DSHAR_AARCH64_SYSROOT=/opt/aarch64-sysroot \
#       -DSHAR_64BIT=ON -DCMAKE_BUILD_TYPE=Release
#   ninja -C build-linux-arm64
#
# Requirements:
# - zig on PATH (or ZIG_EXECUTABLE set).
# - An aarch64 sysroot: Ubuntu noble arm64 libraries/headers extracted
#   (not installed) with dpkg -x, e.g.:
#     sudo dpkg --add-architecture arm64
#     # + an Architectures: arm64 source for http://ports.ubuntu.com/ubuntu-ports/
#     apt-get install -y --download-only -o Dir::Cache::archives=$PWD/arm64-debs \
#         libc6-dev:arm64 libstdc++-13-dev:arm64 libsdl2-dev:arm64 libgl-dev:arm64 \
#         libegl-dev:arm64 libvulkan-dev:arm64 libopenal-dev:arm64 \
#         libavformat-dev:arm64 libavcodec-dev:arm64 libswscale-dev:arm64 \
#         libswresample-dev:arm64 libavutil-dev:arm64
#     mkdir -p /opt/aarch64-sysroot
#     for f in arm64-debs/*.deb; do dpkg -x "$f" /opt/aarch64-sysroot; done
#     rm -rf /opt/aarch64-sysroot/lib && ln -s usr/lib /opt/aarch64-sysroot/lib
#   (--sysroot alone makes zig look in $sysroot/usr/include, but the multiarch
#   dir and libc++ header ordering need the -isystem flags below.)
# - aarch64 objcopy on PATH for the pddigl POST_BUILD rename step
#   (host objcopy is usually x86-only): binutils-aarch64-linux-gnu, symlinked
#   as $sysroot/host-tools/objcopy.
#
# zig cc/c++ uses its bundled libc++ (statically) rather than the sysroot's
# libstdc++; the project's -static-libstdc++ flags are then unused warnings.
# The game replaces operator new either way (port/compat/srr2.map).

set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

if(NOT DEFINED SHAR_AARCH64_SYSROOT)
    if(DEFINED ENV{SHAR_AARCH64_SYSROOT})
        set(SHAR_AARCH64_SYSROOT "$ENV{SHAR_AARCH64_SYSROOT}")
    else()
        set(SHAR_AARCH64_SYSROOT "/opt/aarch64-sysroot")
    endif()
endif()
set(SHAR_AARCH64_SYSROOT "${SHAR_AARCH64_SYSROOT}" CACHE PATH "aarch64 sysroot (extracted Ubuntu arm64 packages)")
set(CMAKE_SYSROOT "${SHAR_AARCH64_SYSROOT}")
set(CMAKE_FIND_ROOT_PATH "${SHAR_AARCH64_SYSROOT}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

if(NOT DEFINED ZIG_EXECUTABLE)
    find_program(ZIG_EXECUTABLE zig REQUIRED)
endif()
# glibc 2.39: zig's default glibc target predates 2.34's pthread_once version,
# which Ubuntu's arm64 libraries (e.g. libswscale) reference
set(CMAKE_C_COMPILER "${ZIG_EXECUTABLE};cc;-target;aarch64-linux-gnu.2.39")
set(CMAKE_CXX_COMPILER "${ZIG_EXECUTABLE};c++;-target;aarch64-linux-gnu.2.39")
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
# zig's linker (lld) rejects -Wl,--exclude-libs,ALL (see port/gen_cmake.py)
set(SHAR_NO_EXCLUDE_LIBS ON CACHE BOOL "lld (zig) rejects --exclude-libs")

# zig cc prefixes absolute -L paths with the sysroot, so the library dir is
# given sysroot-relative; headers must be -isystem (after libc++'s wrappers).
set(_shar_sysroot_inc "-isystem ${SHAR_AARCH64_SYSROOT}/usr/include/aarch64-linux-gnu -isystem ${SHAR_AARCH64_SYSROOT}/usr/include")
set(CMAKE_C_FLAGS_INIT "${_shar_sysroot_inc}")
# clang tolerances for the 2003 MSVC-isms, as already needed on macOS/clang
set(CMAKE_CXX_FLAGS_INIT "${_shar_sysroot_inc} -fdelayed-template-parsing -fpermissive")
set(CMAKE_EXE_LINKER_FLAGS_INIT "-L/usr/lib/aarch64-linux-gnu")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "-L/usr/lib/aarch64-linux-gnu")
set(CMAKE_MODULE_LINKER_FLAGS_INIT "-L/usr/lib/aarch64-linux-gnu")
