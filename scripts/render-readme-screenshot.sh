#!/usr/bin/env bash
# Renders docs/images/mediaforge-screenshot.svg to the PNG embedded in README.md.
set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
readonly MASTER="${PROJECT_DIR}/docs/images/mediaforge-screenshot.svg"
readonly OUTPUT="${PROJECT_DIR}/docs/images/mediaforge-screenshot.png"

if ! command -v rsvg-convert >/dev/null 2>&1; then
  echo "Missing required tool: rsvg-convert (install librsvg2-bin)" >&2
  exit 1
fi
# Constraint: the mockup is typeset in Inter like the application; without the font installed
# the renderer substitutes another face and the PNG no longer matches the window chrome.
if [[ "$(fc-match -f '%{family[0]}' Inter)" != "Inter" ]]; then
  echo "Missing font: Inter (install fonts-inter)" >&2
  exit 1
fi

# Rationale: twice the logical size keeps text crisp on high-density displays in GitHub's
# README view, which scales the image down to the column width.
rsvg-convert --zoom 2 "${MASTER}" --output "${OUTPUT}"
echo "Rendered ${OUTPUT}"
