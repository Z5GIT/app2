#!/usr/bin/env bash
# Downloads sing-box and Xray release binaries for every Android ABI and builds
# the tun2socks bridge from source, placing them in jniLibs as executables.
set -euo pipefail
cd "$(dirname "$0")/.."

SING_BOX_VERSION="${SING_BOX_VERSION:-1.14.6}"
XRAY_VERSION="${XRAY_VERSION:-v26.11.9}"
TUN2SOCKS_VERSION="${TUN2SOCKS_VERSION:-v2.7.0}"

ABIS=(arm64-v8a armeabi-v7a x86_64)
DEST="android/app/src/main/jniLibs"
WORK="$(mktemp -d)"

sing_box_arch() {
  case "$1" in
    arm64-v8a) echo arm64 ;;
    armeabi-v7a) echo arm ;;
    x86_64) echo amd64 ;;
  esac
}

xray_arch() {
  case "$1" in
    arm64-v8a) echo arm64-v8a ;;
    x86_64) echo amd64 ;;
    *) echo "" ;;
  esac
}

go_arch() {
  case "$1" in
    arm64-v8a) echo arm64 ;;
    armeabi-v7a) echo arm ;;
    x86_64) echo amd64 ;;
  esac
}

# GOOS=android needs cgo for 32-bit/amd64 targets, so all bridge binaries are
# built as fully static GOOS=linux executables: they carry no libc dependency
# and run unchanged on Android's linker.
go_os() {
  echo linux
}

fetch() {
  curl -fsSL --retry 3 --retry-delay 2 -o "$2" "$1"
}

for abi in "${ABIS[@]}"; do
  mkdir -p "$DEST/$abi"
  archive="sing-box-${SING_BOX_VERSION}-android-$(sing_box_arch "$abi").tar.gz"
  url="https://github.com/SagerNet/sing-box/releases/download/v${SING_BOX_VERSION}/${archive}"
  echo "sing-box: $abi"
  fetch "$url" "$WORK/$archive"
  mkdir -p "$WORK/singbox-$abi"
  tar xzf "$WORK/$archive" -C "$WORK/singbox-$abi"
  binary="$(find "$WORK/singbox-$abi" -type f -name sing-box | head -n 1)"
  test -n "$binary"
  install -m 0755 "$binary" "$DEST/$abi/libsingbox.so"

  arch="$(xray_arch "$abi")"
  if [ -n "$arch" ]; then
    echo "xray: $abi"
    zip="Xray-android-${arch}.zip"
    fetch "https://github.com/XTLS/Xray-core/releases/download/${XRAY_VERSION}/${zip}" "$WORK/$zip"
    mkdir -p "$WORK/xray-$abi"
    unzip -o -q "$WORK/$zip" xray -d "$WORK/xray-$abi"
    install -m 0755 "$WORK/xray-$abi/xray" "$DEST/$abi/libxray.so"
  else
    echo "xray: $abi (no upstream Android build, sing-box only)"
  fi
done

# sing-box rule-sets are bundled instead of downloaded at runtime: the core
# needs them before it starts and a filtered network kills the download.
RULESET_DIR="assets/rulesets"
mkdir -p "$RULESET_DIR"
fetch_rule_set() {
  curl -fsSL --retry 3 --retry-delay 2 -o "$RULESET_DIR/$1.srs" \
    "https://raw.githubusercontent.com/SagerNet/$2/rule-set/$3.srs"
}
echo "rule-set: geoip-ir"
fetch_rule_set geoip-ir sing-geoip geoip-ir
echo "rule-set: geosite-ir"
fetch_rule_set geosite-ir sing-geosite geosite-category-ir
echo "rule-set: geosite-category-ads-all"
fetch_rule_set geosite-category-ads-all sing-geosite geosite-category-ads-all

echo "tun2socks: building $TUN2SOCKS_VERSION from source"
git clone --depth 1 --branch "$TUN2SOCKS_VERSION" https://github.com/xjasonlyu/tun2socks "$WORK/tun2socks" >/dev/null
for abi in "${ABIS[@]}"; do
  echo "tun2socks: $abi"
  (
    cd "$WORK/tun2socks"
    CGO_ENABLED=0 GOOS="$(go_os "$abi")" GOARCH="$(go_arch "$abi")" GOARM=7 \
      go build -trimpath -ldflags="-s -w" -o "$OLDPWD/$DEST/$abi/libtun2socks.so" ./
  )
done

rm -rf "$WORK"
echo "Bundled cores:"
find "$DEST" -type f -name '*.so' -printf '%p %k KB\n' | sort
