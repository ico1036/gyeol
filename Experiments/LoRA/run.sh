#!/bin/bash
set -euo pipefail
case "${1:-}" in ""|--build-only|--check-data|--specialists) ;; *) exit 2 ;; esac
cd "$(dirname "$0")/../.."
work=Experiments/LoRA/.build
mkdir -p "$work"
for resource in bin/mlx.metallib bin/*.bundle; do
  ln -sfn "$PWD/$resource" "$work/$(basename "$resource")"
done
source Experiments/compile.sh
compile_experiment Experiments/LoRA/*.swift -o "$work/train"
if [[ "${1:-}" != --build-only ]]; then
  /usr/bin/sandbox-exec -D MODELS="$PWD/models" \
    -p '(version 1)(allow default)(deny network*)(deny file-write* (subpath (param "MODELS")))' \
    "$work/train" "$@"
fi
