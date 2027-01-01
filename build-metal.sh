#!/bin/bash
# SwiftPM CLI builds need the Metal library beside the executable.
set -euo pipefail
cd "$(dirname "$0")"
src="${MLX_SWIFT_DIR:-.build/checkouts/mlx-swift}/Source/Cmlx/mlx-generated/metal"
if [[ ! -d "$src" ]]; then
    echo 'MLX Swift 셰이더가 없습니다. swift package resolve를 먼저 실행해 주세요.' >&2
    exit 1
fi
toolchain=$(xcodebuild -showComponent MetalToolchain 2>/dev/null | sed -n 's/^Toolchain Identifier: //p' || true)
if [[ -n "$toolchain" ]]; then export TOOLCHAINS="$toolchain"; fi
if ! xcrun -sdk macosx metal --version; then
    echo 'xcodebuild -downloadComponent MetalToolchain을 실행해 주세요.' >&2
    exit 1
fi
mkdir -p .state/metal-work bin
work=$(mktemp -d "$PWD/.state/metal-work/build.XXXXXX")
export work
find "$src" -name '*.metal' -type f -print0 | xargs -0 -P 4 -n 1 /bin/bash -c '
    set -eu
    output="${1##*/}"
    xcrun -sdk macosx metal -c "$1" -o "$work/${output%.metal}.air"
' _
xcrun -sdk macosx metallib "$work"/*.air -o "$work/mlx.metallib"
test -s "$work/mlx.metallib"
mv "$work/mlx.metallib" bin/mlx.metallib
ls -lh bin/mlx.metallib
