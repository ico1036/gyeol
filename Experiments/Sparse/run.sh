#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
lib=.build/release
checkouts=.build/checkouts
cat Sources/Gyeol/Tiny.swift Experiments/Sparse/Benchmark.swift > "$work/main.swift"
swiftc -O -target arm64-apple-macosx15.0 -I "$lib" -I "$checkouts/mlx-swift/Source/Cmlx/include" \
    -I "$checkouts/swift-numerics/Sources/_NumericsShims/include" "$work/main.swift" \
    "$lib"/{Cmlx,MLX,ComplexModule,Numerics,RealModule,_NumericsShims}.o \
    -lc++ -framework Metal -framework Accelerate -framework Foundation -o "$work/bench"
ln -s "$PWD/bin/mlx.metallib" "$work/mlx.metallib"
"$work/bench"
