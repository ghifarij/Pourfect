#!/bin/sh
# Renders every pattern's display art (Pourfect/Gallery/PatternArt.swift) to PNGs.
#
#   scripts/render_pattern_art.sh <outDir>
#
# Compiles the app's pattern files together with scripts/render_pattern_art.swift and runs it.
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
out="${1:-$PWD/pattern-art}"
bin="${TMPDIR:-/tmp}/render_pattern_art.$$"
xcrun swiftc -O -parse-as-library \
  "$root/Pourfect/Recognition/Pattern.swift" \
  "$root/Pourfect/Gallery/PatternArt.swift" \
  "$root/scripts/render_pattern_art.swift" \
  -o "$bin"
"$bin" "$out"
rm -f "$bin"
