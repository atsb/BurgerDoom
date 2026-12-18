#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p deps
cd deps
if [[ ! -d SDL ]]; then
  git clone --depth 1 --branch release-3.4.16 https://github.com/libsdl-org/SDL.git SDL
fi
patch="$PWD/../sensor.patch"
if ! git -C SDL apply --reverse --check "$patch" 2>/dev/null; then
  git -C SDL apply "$patch"
fi
if [[ ! -d wildmidi ]]; then
  git clone --depth 1 --branch "${WILDMIDI_TAG:-wildmidi-0.5.0}" https://github.com/Mindwerks/wildmidi.git wildmidi
fi
sdk="${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK directory}"
export PATH="$sdk/cmake/3.22.1/bin:$PATH"
for abi in arm64-v8a x86_64; do
  out="$PWD/midi/$abi"
  cmake -S wildmidi -B "build-$abi" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$sdk/ndk/28.2.13676358/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$abi" -DANDROID_PLATFORM=android-26 -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$out" -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DWANT_PLAYER=OFF -DWANT_STATIC=ON -DBUILD_SHARED_LIBS=OFF
  cmake --build "build-$abi" --parallel
  cmake --install "build-$abi"
  archive=$(find "$out" "build-$abi" -iname '*wildmidi*.a' -print -quit)
  test -n "$archive"
  mkdir -p "$out/lib"
  if [[ "$archive" != "$out/lib/libWildMidi.a" ]]; then
    cp "$archive" "$out/lib/libWildMidi.a"
  fi
  test -f "$out/include/wildmidi_lib.h"
done
