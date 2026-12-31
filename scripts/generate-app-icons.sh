#!/usr/bin/env bash
# Regenerates every platform application icon from packaging/icon/mediaforge-icon.svg.
set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly MASTER="${PROJECT_DIR}/packaging/icon/mediaforge-icon.svg"
readonly MACOS_ICONSET="${PROJECT_DIR}/app/macos/Runner/Assets.xcassets/AppIcon.appiconset"
readonly WINDOWS_ICON="${PROJECT_DIR}/app/windows/runner/resources/app_icon.ico"
readonly WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mediaforge-icons.XXXXXX")"

cleanup() {
  rm -rf "${WORK_DIR}"
}
trap cleanup EXIT

for tool in magick rsvg-convert; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "Missing required tool: ${tool} (install librsvg2-bin and ImageMagick 7)" >&2
    exit 1
  fi
done

render() {
  local size="$1"
  local output="$2"
  rsvg-convert --width "${size}" --height "${size}" "${MASTER}" --output "${output}"
}

# Contract: Contents.json in the appiconset names exactly these files; the 1024 render is the
# 512@2x slot, so Xcode never upscales.
for size in 16 32 64 128 256 512 1024; do
  render "${size}" "${MACOS_ICONSET}/app_icon_${size}.png"
done

# Rationale: Windows draws icons edge to edge, so the macOS grid margin around the rounded
# plate (100 px on a 1024 canvas) is cropped before the multi-resolution ICO is assembled.
render 1024 "${WORK_DIR}/full.png"
magick "${WORK_DIR}/full.png" -crop 824x824+100+100 +repage "${WORK_DIR}/plate.png"
magick "${WORK_DIR}/plate.png" -define icon:auto-resize=256,128,64,48,32,24,16 "${WINDOWS_ICON}"

echo "Regenerated macOS icon set in ${MACOS_ICONSET}"
echo "Regenerated Windows icon ${WINDOWS_ICON}"
