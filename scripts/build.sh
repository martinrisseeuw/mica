#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
CMAKE="$PWD/.tools/python/bin/cmake"
CEF_OVERRIDE="${DORA_CEF_ROOT:-${MICA_CEF_ROOT:-}}"
if [ -n "$CEF_OVERRIDE" ]; then
  CEF_DISTRIBUTION="$(python3 -c 'import pathlib, sys; print(pathlib.Path(sys.argv[1]).expanduser().resolve())' "$CEF_OVERRIDE")"
  if [ ! -f "$CEF_DISTRIBUTION/include/cef_version.h" ] || [ ! -d "$CEF_DISTRIBUTION/Release/Chromium Embedded Framework.framework" ]; then
    echo "DORA_CEF_ROOT must point to a complete CEF binary distribution." >&2
    exit 1
  fi
else
  CEF_DISTRIBUTION="$PWD/vendor/cef"
fi
if [ ! -x "$CMAKE" ] || [ ! -d "$CEF_DISTRIBUTION" ] || [ ! -d vendor/sparkle/Sparkle.framework ]; then
  python3 scripts/bootstrap.py
fi
python3 scripts/bootstrap_import.py
"$CMAKE" -S . -B build -DCMAKE_BUILD_TYPE=Release -DPROJECT_ARCH=arm64 -DCEF_ROOT="$CEF_DISTRIBUTION"
"$CMAKE" --build build -j 8
"$PWD/.tools/python/bin/ctest" --test-dir build --output-on-failure
python3 scripts/package.py
