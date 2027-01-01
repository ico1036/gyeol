#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
swift build -c release -j 6 --disable-automatic-resolution
dir=.build/out/Products/Release
if [[ ! -x "$dir/moru-code" ]]; then dir=$(swift build -c release --show-bin-path); fi
if [[ -f "$dir/mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib" ]]; then
    cp "$dir/mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib" bin/mlx.metallib
else
    bash build-metal.sh
fi
for bundle in "$dir"/swift-*.bundle; do
    if [[ -d "$bundle" ]]; then ditto "$bundle" "bin/$(basename "$bundle")"; fi
done
cp "$dir/moru-code" bin/.moru-code-new
strip -S bin/.moru-code-new
codesign -s - --force --identifier local.moru.code bin/.moru-code-new
mv -f bin/.moru-code-new bin/moru-code
