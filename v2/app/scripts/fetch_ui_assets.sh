#!/usr/bin/env bash
# Downloads the fonts and icons that make up the ZoomX interface.
# Everything is pinned (Vazirmatn v33.003, Lucide 1.83.0) and the binaries are
# checked against SHA-256, so every release ships exactly the same assets.
set -euo pipefail
cd "$(dirname "$0")/.."

VAZIR_TAG="v33.003"
VAZIR="https://raw.githubusercontent.com/rastikerdar/vazirmatn/${VAZIR_TAG}"
LUCIDE_TAG="1.83.0"
LUCIDE="https://raw.githubusercontent.com/lucide-icons/lucide/${LUCIDE_TAG}"

fetch() {
  local url="$1" dest="$2" want="${3:-}"
  mkdir -p "$(dirname "$dest")"
  if [ -n "$want" ] && [ -f "$dest" ] &&
    [ "$(sha256sum "$dest" | cut -d' ' -f1)" = "$want" ]; then
    return 0
  fi
  curl -fsSL --retry 3 --retry-delay 2 -o "${dest}.part" "$url"
  if [ -n "$want" ] && [ "$(sha256sum "${dest}.part" | cut -d' ' -f1)" != "$want" ]; then
    echo "checksum mismatch for ${dest}" >&2
    exit 1
  fi
  mv "${dest}.part" "$dest"
}

fetch "$VAZIR/fonts/ttf/Vazirmatn-Regular.ttf" assets/fonts/Vazirmatn-Regular.ttf \
  b69fd4c680b8f3f225feabcc655a2c585d97627b8f5f5c0f9985e894069f3a56
fetch "$VAZIR/fonts/ttf/Vazirmatn-SemiBold.ttf" assets/fonts/Vazirmatn-SemiBold.ttf \
  3f239d8364c14ee32c46b6839fa197c28958358b82a9673d2c6acc8506d78bc5
fetch "$VAZIR/fonts/ttf/Vazirmatn-Black.ttf" assets/fonts/Vazirmatn-Black.ttf \
  df4e257be9de1574d11ba2970c69228a7db24174913ff7f776bbf00a9aa5dc1b
fetch "$VAZIR/OFL.txt" assets/fonts/OFL.txt \
  17e355067c8284f47743a1ee3b1ef7ff684ff0601eda357f9353b10b3016ab31
fetch "$LUCIDE/LICENSE" assets/icons/LICENSE \
  b495047bd93a9b06913511076f504daba17d5bbeb3e0650f3bb53a4220329c57

for name in activity arrow-right check chevron-down chevron-left clock copy cpu \
  crosshair download eye gauge globe house info layers lock map-pin map \
  memory-stick network pencil plus power radar radio refresh-cw route save \
  scroll-text search server settings shield-check shield signal \
  sliders-horizontal sparkles timer trash upload user-round waypoints wifi x \
  zap; do
  fetch "$LUCIDE/icons/${name}.svg" "assets/icons/${name}.svg"
done

echo "UI assets ready."
