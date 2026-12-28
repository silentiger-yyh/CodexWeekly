#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
renderer=src/macOS/Rendering
xcrun clang++ -std=c++17 -O3 -I"$renderer" "$renderer/OrbRenderer.cpp" \
    tests/Performance/OrbBenchmark.cpp -o "$tmp/benchmark"
"$tmp/benchmark"
