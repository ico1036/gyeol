#!/bin/bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
model=${1:?model}
work=$(mktemp -d /private/tmp/gyeol-inbox.XXXXXXXX)
cp "$root"/Tests/Inbox/* "$work/"
cd "$work"
echo "$work"
"$root/bin/gyeol" --model "$model" --yes --no-shell --test "node --permission --allow-fs-read=. test.cjs" "$(cat PROMPT.md)"
cmp "$root/Tests/Inbox/test.cjs" test.cjs
for file in order.cjs inbox.cjs; do
  if cmp -s "$file" "$root/Tests/Inbox/$file"; then echo "$file 미변경"; exit 1; fi
done
/usr/bin/sandbox-exec -p '(version 1)(allow default)(deny network*)(deny file-write*)(deny process-fork)' node --permission --allow-fs-read=. test.cjs
