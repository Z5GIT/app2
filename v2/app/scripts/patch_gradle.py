#!/usr/bin/env python3
"""Patches the Flutter-generated app/build.gradle.kts for ZoomX.

- raises minSdk to 26 (ProcessBuilder.Redirect needs API 26 to hand the TUN
  descriptor to the tun2socks child process)
- keeps native libraries extracted so the bundled core binaries stay executable
"""
import sys


def main() -> int:
    path = sys.argv[1]
    with open(path, "r", encoding="utf-8") as handle:
        text = handle.read()

    if "minSdk = flutter.minSdkVersion" in text:
        text = text.replace("minSdk = flutter.minSdkVersion", "minSdk = 26", 1)
    elif "minSdk =" not in text:
        print("error: could not find minSdk in " + path, file=sys.stderr)
        return 1

    if "useLegacyPackaging" not in text:
        anchor = "android {"
        if anchor not in text:
            print("error: could not find android block in " + path, file=sys.stderr)
            return 1
        block = (
            "android {\n"
            "    packaging {\n"
            "        jniLibs {\n"
            "            useLegacyPackaging = true\n"
            "        }\n"
            "    }\n"
        )
        text = text.replace(anchor, block, 1)

    with open(path, "w", encoding="utf-8") as handle:
        handle.write(text)

    print("patched " + path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
