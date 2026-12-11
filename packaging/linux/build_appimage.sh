#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

BUILD_DIR="${1:-${REPO_ROOT}/build}"
ARCH="${ARCH:-$(uname -m)}"

VERSION="${DOOM3DO_VERSION:-}"
if [ -z "${VERSION}" ]; then
    VERSION="$(awk '/VERSION[[:space:]]+[0-9]+\.[0-9]+\.[0-9]+/ { print $2; exit }' "${REPO_ROOT}/CMakeLists.txt")"
fi
VERSION="${VERSION:-2.0.0}"

OUTPUT_APPIMAGE="${2:-${BUILD_DIR}/DOOM3DO-${VERSION}-${ARCH}.AppImage}"
APPDIR="${BUILD_DIR}/AppDir"

rm -rf "${APPDIR}"
mkdir -p "${APPDIR}/usr"
APPDIR="$(cd "${APPDIR}" && pwd)"

echo "=== Installing BurgerDoom into ${APPDIR}/usr ==="
cmake --install "${BUILD_DIR}" --prefix "${APPDIR}/usr"

echo "=== Populating AppImage metadata ==="
install -m 0755 "${SCRIPT_DIR}/AppRun" "${APPDIR}/AppRun"
install -m 0644 "${SCRIPT_DIR}/doom3do.desktop" "${APPDIR}/doom3do.desktop"
install -m 0644 "${SCRIPT_DIR}/doom3do.png" "${APPDIR}/doom3do.png"
ln -sf "doom3do.png" "${APPDIR}/.DirIcon"

mkdir -p "${APPDIR}/usr/share/applications" "${APPDIR}/usr/share/icons/hicolor/256x256/apps"
install -m 0644 "${SCRIPT_DIR}/doom3do.desktop" "${APPDIR}/usr/share/applications/doom3do.desktop"
install -m 0644 "${SCRIPT_DIR}/doom3do.png" "${APPDIR}/usr/share/icons/hicolor/256x256/apps/doom3do.png"

echo "=== Verifying AppDir layout ==="
test -x "${APPDIR}/AppRun"
test -x "${APPDIR}/usr/bin/doom3do"
test -f "${APPDIR}/usr/bin/shaders/doom3do.vert"
test -f "${APPDIR}/usr/bin/shaders/doom3do.frag"
test -f "${APPDIR}/doom3do.desktop"
test -f "${APPDIR}/doom3do.png"

LIB_SEARCH=""
for d in "${APPDIR}/usr/lib" "${APPDIR}/usr/lib64" "${APPDIR}/usr/lib/x86_64-linux-gnu" "${APPDIR}/usr/lib/aarch64-linux-gnu"; do
    if [ -d "${d}" ]; then
        LIB_SEARCH="${LIB_SEARCH:+${LIB_SEARCH}:}${d}"
    fi
done

if [ -z "${LIB_SEARCH}" ]; then
    echo "ERROR: No bundled library directory found in ${APPDIR}/usr. Did you configure with -DDOOM3DO_BUNDLE_LINUX_DEPS=ON?" >&2
    exit 1
fi

find "${APPDIR}/usr" -name "libSDL3.so*" | grep -q . || {
    echo "ERROR: libSDL3.so* not found in ${APPDIR}/usr" >&2
    exit 1
}
find "${APPDIR}/usr" -name "libWildMidi.so*" | grep -q . || {
    echo "ERROR: libWildMidi.so* not found in ${APPDIR}/usr" >&2
    exit 1
}

echo "=== Checking shared library resolution ==="
LDD_OUT="$(LD_LIBRARY_PATH="${LIB_SEARCH}" ldd "${APPDIR}/usr/bin/doom3do")"
echo "${LDD_OUT}"
if echo "${LDD_OUT}" | grep -q "not found"; then
    echo "ERROR: Unresolved shared library dependencies in doom3do!" >&2
    exit 1
fi
echo "${LDD_OUT}" | grep "libSDL3" | grep -q "${APPDIR}" || {
    echo "ERROR: libSDL3 did not resolve to bundled AppDir copy!" >&2
    exit 1
}
echo "${LDD_OUT}" | grep "libWildMidi" | grep -q "${APPDIR}" || {
    echo "ERROR: libWildMidi did not resolve to bundled AppDir copy!" >&2
    exit 1
}

APPIMAGETOOL="${APPIMAGETOOL:-}"
if [ -z "${APPIMAGETOOL}" ]; then
    if command -v appimagetool >/dev/null 2>&1; then
        APPIMAGETOOL="$(command -v appimagetool)"
    else
        APPIMAGETOOL="${BUILD_DIR}/appimagetool-${ARCH}.AppImage"
        if [ ! -x "${APPIMAGETOOL}" ]; then
            echo "=== Downloading appimagetool (${ARCH}) ==="
            curl -fSL -o "${APPIMAGETOOL}" \
                "https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-${ARCH}.AppImage"
            chmod +x "${APPIMAGETOOL}"
        fi
    fi
fi

echo "=== Building AppImage: ${OUTPUT_APPIMAGE} ==="
rm -f "${OUTPUT_APPIMAGE}"
ARCH="${ARCH}" APPIMAGE_EXTRACT_AND_RUN=1 "${APPIMAGETOOL}" --no-appstream "${APPDIR}" "${OUTPUT_APPIMAGE}"
chmod +x "${OUTPUT_APPIMAGE}"

ls -lh "${OUTPUT_APPIMAGE}"
