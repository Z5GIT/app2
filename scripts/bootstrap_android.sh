#!/usr/bin/env bash
set -euo pipefail

if ! command -v flutter >/dev/null 2>&1; then
  echo 'Flutter SDK is required. Install Flutter 3.44 or newer.' >&2
  exit 1
fi

if [[ ! -d android ]]; then
  flutter create --platforms=android --org ir.gozarx --project-name gozarx .
fi

# sing_box requires Android API 24 or newer.
if [[ -f android/app/build.gradle.kts ]]; then
  sed -i 's/minSdk = flutter.minSdkVersion/minSdk = 24/' android/app/build.gradle.kts
  sed -i 's/android:label="gozarx"/android:label="گذرایکس"/' android/app/src/main/AndroidManifest.xml || true
elif [[ -f android/app/build.gradle ]]; then
  sed -i 's/minSdkVersion flutter.minSdkVersion/minSdkVersion 24/' android/app/build.gradle
  sed -i 's/android:label="gozarx"/android:label="گذرایکس"/' android/app/src/main/AndroidManifest.xml || true
fi

echo 'Android project scaffolding is ready.'
