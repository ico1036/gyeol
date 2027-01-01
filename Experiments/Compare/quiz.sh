#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
work=.state/quiz
mkdir -p "$work"
if [[ ! -x "$work/quiz" || Experiments/Compare/Quiz.swift -nt "$work/quiz" || Sources/Gyeol/Engine.swift -nt "$work/quiz" ]]; then
  for resource in bin/mlx.metallib bin/*.bundle; do
    ln -sfn "$PWD/$resource" "$work/$(basename "$resource")"
  done
  sed '/^enum Engine/,$d' Sources/Gyeol/Engine.swift > "$work/Entry.swift"
  cat Experiments/Compare/Quiz.swift >> "$work/Entry.swift"
  source Experiments/compile.sh
  compile_experiment "$work/Entry.swift" -o "$work/quiz"
fi
if [[ $# -gt 0 ]]; then
  /usr/bin/sandbox-exec -p '(version 1)(allow default)(deny network*)(deny file-write*)' "$work/quiz" "$@"
fi
