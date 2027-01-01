#!/bin/bash
# Run only inside a new, isolated copy of the sample project.
set -euo pipefail
base=$(cd "$(dirname "$0")/.." && pwd)
cli="$base/bin/gyeol"
work=$(mktemp -d /private/tmp/gyeol-smoke.XXXXXXXX)
printf '시험 폴더 %s\n' "$work"
cp "$base"/Tests/Tags/* "$work/"
cd "$work"
"$cli" --models
"$cli" --computer-status
printf '/분기 검토\n/목록\n/끝\n' | "$cli" --thread 원본 | grep '검토'
printf '/목록\n/끝\n' | "$cli" --thread 원본 | grep '검토'
if [[ "${1:-}" == "--generate" ]]; then
    "$cli" --yes --test 'node test.cjs' "$(cat PROMPT.md)"
    cmp test.cjs "$base/Tests/Tags/test.cjs"
    node test.cjs
fi
