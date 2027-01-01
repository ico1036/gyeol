#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=Experiments/LoRA/.build
mkdir -p "$work"
for resource in bin/mlx.metallib bin/*.bundle; do
  ln -sfn "$PWD/$resource" "$work/$(basename "$resource")"
done
swiftc -parse-as-library -O -target arm64-apple-macosx15.0 \
  -I .build/release -I .build/checkouts/mlx-swift/Source/Cmlx/include \
  -I .build/checkouts/swift-numerics/Sources/_NumericsShims/include \
  -Xcc -fmodule-map-file=.build/out/Intermediates.noindex/GeneratedModuleMaps/yyjson.modulemap \
  -module-cache-path "$work/cache" -lc++ -framework Accelerate -framework Metal \
  .build/release/*.o Experiments/LoRA/Train.swift -o "$work/train"
if [[ "${1:-}" != --build-only ]]; then
  /usr/bin/sandbox-exec -D MODELS="$PWD/models" \
    -p '(version 1)(allow default)(deny network*)(deny file-write* (subpath (param "MODELS")))' \
    "$work/train"
fi
