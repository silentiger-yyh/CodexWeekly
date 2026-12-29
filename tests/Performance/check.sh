#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
renderer=src/macOS/Rendering
xcrun clang++ -std=c++17 -O3 -I"$renderer" "$renderer/OrbRenderer.cpp" \
    tests/Performance/OrbBenchmark.cpp -o "$tmp/benchmark"
"$tmp/benchmark"

sh scripts/build/materials.sh "$tmp/Materials"
xcrun swiftc -parse-as-library -swift-version 5 -target "$(uname -m)-apple-macosx13.0" -O -whole-module-optimization \
    src/macOS/Core/WeeklyQuota.swift "$renderer/MaterialRenderer.swift" \
    tests/Performance/MaterialBenchmark.swift tests/Performance/MaterialLoad.swift -o "$tmp/materials-test"
"$tmp/materials-test" themes/catalog.json "$@"
