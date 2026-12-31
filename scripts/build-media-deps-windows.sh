#!/usr/bin/env bash
# Builds the Windows x64 media dependencies (LAME 3.100 and FFmpeg 9.0.1) into
# vendor/ffmpeg/windows-x64. Run from an MSYS2 UCRT64 shell with the mingw-w64 toolchain:
#   pacman -S --needed make diffutils pkg-config mingw-w64-ucrt-x86_64-{gcc,nasm,binutils}
set -euo pipefail

readonly FFMPEG_RELEASE="n9.0.1"
readonly LAME_VERSION="3.100"
readonly LAME_SHA256="ddfe36cab873794038ae2c1210557ad34857a4b6bdc515785d1da9e175b1da1e"

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly FFMPEG_SOURCE_DIR="${PROJECT_DIR}/third_parties/FFmpeg"
readonly PREFIX="${PROJECT_DIR}/vendor/ffmpeg/windows-x64"
readonly CACHE_DIR="${TMPDIR:-/tmp}/mediaforge-source-cache"
readonly WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mediaforge-media-deps.XXXXXX")"

cleanup() {
  rm -rf "${WORK_DIR}"
}
trap cleanup EXIT

if [[ "${MSYSTEM:-}" != "UCRT64" ]]; then
  # Constraint: the UCRT64 toolchain targets the same C runtime as MSVC, so the DLLs it
  # produces load into the MSVC-built Flutter runner without a second CRT.
  echo "Run this script from an MSYS2 UCRT64 shell (MSYSTEM=UCRT64), found '${MSYSTEM:-none}'." >&2
  exit 1
fi

for tool in curl dlltool gcc git make nasm objdump pkg-config sha256sum tar; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "Missing required tool: ${tool}" >&2
    exit 1
  fi
done

if [[ ! -f "${FFMPEG_SOURCE_DIR}/configure" ]]; then
  echo "FFmpeg submodule is missing; run: git submodule update --init third_parties/FFmpeg" >&2
  exit 1
fi

readonly FFMPEG_COMMIT="$(git -C "${FFMPEG_SOURCE_DIR}" rev-parse HEAD)"
readonly FFMPEG_DESCRIBE="$(git -C "${FFMPEG_SOURCE_DIR}" describe --tags --exact-match HEAD 2>/dev/null || true)"
readonly BUILD_FINGERPRINT="ffmpeg-${FFMPEG_COMMIT}-lame-${LAME_VERSION}-${LAME_SHA256}-windows-recipe-1"

if [[ "${FFMPEG_DESCRIBE}" != "${FFMPEG_RELEASE}" ]]; then
  echo "Expected FFmpeg ${FFMPEG_RELEASE}, found ${FFMPEG_DESCRIBE:-an untagged commit}." >&2
  exit 1
fi
if [[ -n "$(git -C "${FFMPEG_SOURCE_DIR}" status --porcelain)" ]]; then
  echo "FFmpeg submodule must be clean before building dependencies." >&2
  exit 1
fi

readonly EXPECTED_LIBRARIES=(avcodec avfilter avformat avutil swresample swscale)

dependencies_are_current() {
  [[ -f "${PREFIX}/.build-fingerprint" ]] || return 1
  [[ "$(<"${PREFIX}/.build-fingerprint")" == "${BUILD_FINGERPRINT}" ]] || return 1
  for library in "${EXPECTED_LIBRARIES[@]}"; do
    [[ -f "${PREFIX}/lib/${library}.lib" ]] || return 1
    compgen -G "${PREFIX}/bin/${library}-*.dll" >/dev/null || return 1
  done
  compgen -G "${PREFIX}/bin/libmp3lame-*.dll" >/dev/null || return 1
}

# Contract: every shipped DLL may import only Windows system libraries and the vendored set, so
# the bundle never depends on a MinGW runtime DLL that is absent on a user's machine.
verify_dll_imports() {
  local failures=0
  local allowed='^(api-ms-win-.*|kernel32|user32|advapi32|bcrypt|ws2_32|ole32|oleaut32|shlwapi|secur32|crypt32|psapi|mfplat|mfuuid|mf|mfreadwrite|dxgi|d3d11|ntdll|msvcrt|ucrtbase|avcodec-[0-9]+|avfilter-[0-9]+|avformat-[0-9]+|avutil-[0-9]+|swresample-[0-9]+|swscale-[0-9]+|libmp3lame-[0-9]+)\.dll$'
  for dll in "${PREFIX}"/bin/*.dll; do
    while IFS= read -r import; do
      if ! [[ "${import,,}" =~ ${allowed} ]]; then
        echo "${dll##*/} imports unexpected DLL: ${import}" >&2
        failures=$((failures + 1))
      fi
    done < <(objdump -p "${dll}" | awk '/DLL Name:/ {print $3}')
  done
  (( failures == 0 ))
}

print_summary() {
  local windows_prefix
  windows_prefix="$(cygpath -w "${PREFIX}")"
  echo "Media dependencies from FFmpeg ${FFMPEG_RELEASE} are in ${windows_prefix}"
  echo "Set FFMPEG_DIR=${windows_prefix} for cargo, or run scripts/build-flutter-windows.ps1."
}

if dependencies_are_current; then
  verify_dll_imports
  print_summary
  exit 0
fi

MEDIAFORGE_BUILD_JOBS="$(nproc 2>/dev/null || true)"
if [[ ! "${MEDIAFORGE_BUILD_JOBS}" =~ ^[1-9][0-9]*$ ]]; then
  MEDIAFORGE_BUILD_JOBS=4
fi

mkdir -p "${CACHE_DIR}"

download_and_verify() {
  local url="$1"
  local archive="$2"
  local checksum="$3"
  if [[ ! -f "${archive}" ]]; then
    curl -L --fail --retry 3 --output "${archive}" "${url}"
  fi
  printf '%s  %s\n' "${checksum}" "${archive}" | sha256sum -c -
}

readonly LAME_ARCHIVE="${CACHE_DIR}/lame-${LAME_VERSION}.tar.gz"
download_and_verify \
  "https://downloads.sourceforge.net/project/lame/lame/${LAME_VERSION}/lame-${LAME_VERSION}.tar.gz" \
  "${LAME_ARCHIVE}" \
  "${LAME_SHA256}"

rm -rf "${PREFIX}"
mkdir -p "${PREFIX}"
tar -xf "${LAME_ARCHIVE}" -C "${WORK_DIR}"

pushd "${WORK_DIR}/lame-${LAME_VERSION}" >/dev/null
# LAME 3.100 makes this legacy entry point private while its export list still names it;
# removing only that stale export lets libtool build the shared library.
sed -i '/^lame_init_old$/d' include/libmp3lame.sym
./configure \
  --prefix="${PREFIX}" \
  --host=x86_64-w64-mingw32 \
  --disable-static \
  --enable-shared \
  --disable-frontend \
  LDFLAGS="-static-libgcc"
make -j"${MEDIAFORGE_BUILD_JOBS}"
make install
popd >/dev/null

readonly FFMPEG_BUILD_DIR="${WORK_DIR}/ffmpeg-build"
mkdir -p "${FFMPEG_BUILD_DIR}"
pushd "${FFMPEG_BUILD_DIR}" >/dev/null
# Rationale: Win32 threads instead of pthreads and a static libgcc keep libwinpthread and
# libgcc_s out of the DLL import tables; Media Foundation supplies the H.264 encoder.
PKG_CONFIG_PATH="${PREFIX}/lib/pkgconfig" "${FFMPEG_SOURCE_DIR}/configure" \
  --prefix="${PREFIX}" \
  --arch=x86_64 \
  --target-os=mingw64 \
  --enable-shared \
  --disable-static \
  --disable-debug \
  --disable-doc \
  --disable-programs \
  --disable-avdevice \
  --disable-autodetect \
  --disable-gpl \
  --disable-nonfree \
  --disable-pthreads \
  --enable-w32threads \
  --enable-mediafoundation \
  --enable-libmp3lame \
  --extra-cflags="-I${PREFIX}/include" \
  --extra-ldflags="-L${PREFIX}/lib -static-libgcc"
make -j"${MEDIAFORGE_BUILD_JOBS}"
make install
popd >/dev/null

# Constraint: FFmpeg installs the dlltool import libraries beside the DLLs, but the MSVC Rust
# linker searches only FFMPEG_DIR/lib.
for library in "${EXPECTED_LIBRARIES[@]}"; do
  mv "${PREFIX}/bin/${library}.lib" "${PREFIX}/lib/${library}.lib"
done

mkdir -p "${PREFIX}/share/licenses/ffmpeg" "${PREFIX}/share/licenses/lame"
cp "${FFMPEG_SOURCE_DIR}/COPYING.LGPLv2.1" "${PREFIX}/share/licenses/ffmpeg/"
cp "${FFMPEG_SOURCE_DIR}/COPYING.LGPLv3" "${PREFIX}/share/licenses/ffmpeg/"
cp "${WORK_DIR}/lame-${LAME_VERSION}/COPYING" "${PREFIX}/share/licenses/lame/"

verify_dll_imports
printf '%s\n' "${BUILD_FINGERPRINT}" >"${PREFIX}/.build-fingerprint"
print_summary
