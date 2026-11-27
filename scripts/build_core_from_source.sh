#!/usr/bin/env bash
set -euo pipefail

command -v flutter >/dev/null || { echo 'Flutter SDK is required.' >&2; exit 1; }
command -v go >/dev/null || { echo 'Go 1.25+ is required.' >&2; exit 1; }

flutter pub get
PLUGIN_ROOT="$(python3 - <<'PY'
import json
from pathlib import Path
from urllib.parse import urlparse, unquote
config = Path('.dart_tool/package_config.json').resolve()
data = json.loads(config.read_text())
for package in data.get('packages', []):
    if package.get('name') == 'sing_box':
        uri = package['rootUri']
        parsed = urlparse(uri)
        if parsed.scheme == 'file':
            print(unquote(parsed.path))
        else:
            print((config.parent / uri).resolve())
        break
else:
    raise SystemExit('sing_box package was not found; run flutter pub get first.')
PY
)"

if [[ ! -f "$PLUGIN_ROOT/scripts/build_libbox.sh" ]]; then
  echo "Core build script not found in $PLUGIN_ROOT" >&2
  exit 1
fi

cd "$PLUGIN_ROOT"
bash scripts/build_libbox.sh android --install
