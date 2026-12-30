#!/bin/sh
# Xem cách dùng ở đầu Tools/lam-skin.swift và trong SkinArt/huong-dan.md
set -e
cd "$(dirname "$0")/.."
bin="${TMPDIR:-/tmp}/lichviet-skin"
if [ -z "$(find "$bin" -newer Tools/lam-skin.swift 2>/dev/null)" ] || [ -n "$(find Shared -name '*.swift' -newer "$bin")" ]; then
  swiftc -O -parse-as-library -target "$(uname -m)-apple-macos15" -o "$bin" Tools/lam-skin.swift Shared/*.swift 2>&1 | grep error: || true
fi
exec "$bin" "$@"
