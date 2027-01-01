#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cli=${1:-"$root/bin/gyeol"}
work=$(mktemp -d /private/tmp/gyeol-permissions.XXXXXXXX)
cd "$work"
out=$(printf '/작업\n/팀\n/권한\n/끝\n' | "$cli" --lock)
[[ $(grep -c '읽기 전용으로 고정했습니다' <<< "$out") == 2 ]]
grep '모델 도구 읽기 전용 고정' <<< "$out"
out=$(printf '/권한\n/끝\n' | "$cli" --inspect --no-shell --rule '한국어로 답하세요')
grep '임의 셸 차단 · Mac 조회만' <<< "$out"
grep '한국어로 답하세요' <<< "$out"
reject() {
  if "$cli" "$@" </dev/null; then echo "옵션 충돌 감지 실패 $*"; exit 1; fi
}
reject --lock --test 'node check.cjs'
reject --yes --lock
reject --computer --inspect
reject --lock --computer
