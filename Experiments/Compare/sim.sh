#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
work=.state/sim
mkdir -p "$work"
for resource in bin/mlx.metallib bin/*.bundle; do
  ln -sfn "$PWD/$resource" "$work/$(basename "$resource")"
done
if [[ ${1:-} = --build ]]; then
  source Experiments/compile.sh
  compile_experiment Sources/Gyeol/{Engine,Experts,Toolbox,Tools,Computer,Commands,Tiny}.swift Experiments/Compare/Sim.swift -o "$work/check"
else
  /usr/bin/sandbox-exec -p '(version 1)(allow default)(deny network*)(deny file-write*)' "$work/check" "$@"
fi
