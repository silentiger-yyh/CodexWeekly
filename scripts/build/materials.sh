#!/bin/sh
# The live app, icon generator and offline timing harness share the same bundle layout.
set -eu
cd "$(dirname "$0")/../.."
materials=${1:?Supply the Materials resource directory}
mkdir -p "$materials"
cp src/macOS/Rendering/Material.metal "$materials/"
for source in themes/*/*.inc; do
    name=$(basename "$source" | LC_ALL=C tr '[:upper:]' '[:lower:]')
    cp "$source" "$materials/$name"
done
