#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
swift build -c release -j 6 --disable-automatic-resolution
dir=.build/out/Products/Release
if [[ ! -x "$dir/gyeol" ]]; then dir=$(swift build -c release --show-bin-path); fi
if [[ -f "$dir/mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib" ]]; then
    cp "$dir/mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib" bin/mlx.metallib
else
    bash build-metal.sh
fi
for bundle in "$dir"/swift-*.bundle; do
    if [[ -d "$bundle" ]]; then ditto "$bundle" "bin/$(basename "$bundle")"; fi
done
cp "$dir/gyeol" bin/.gyeol-new
strip -S bin/.gyeol-new
codesign -s - --force --identifier local.gyeol.cli bin/.gyeol-new
mv -f bin/.gyeol-new bin/gyeol
