#!/usr/bin/env bash
# Generates the Android platform folder from Flutter's scaffold, then drops in
# ZoomX's own manifest, Kotlin sources and gradle tweaks.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d android ]; then
  scaffold="$(mktemp -d)"
  flutter create --platforms=android --org ir.zoomx --project-name zoomx "$scaffold" >/dev/null
  cp -r "$scaffold/android" ./android
  rm -rf "$scaffold"
fi

rm -rf android/app/src/main/kotlin
mkdir -p android/app/src/main/kotlin
cp -r android_src/kotlin/ir android/app/src/main/kotlin/
cp android_src/AndroidManifest.xml android/app/src/main/AndroidManifest.xml

python3 scripts/patch_gradle.py android/app/build.gradle.kts

# The launcher mark is generated instead of committed as a binary so the repo
# stays text-only.
mkdir -p assets
if [ ! -f assets/zoomx_mark.png ]; then
  python3 scripts/make_icon.py assets/zoomx_mark.png
fi

echo 'Android project prepared.'
