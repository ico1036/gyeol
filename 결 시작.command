#!/bin/zsh
base=${0:A:h}
folder=$(osascript -e 'POSIX path of (choose folder with prompt "결로 작업할 프로젝트 폴더를 선택하세요")') || exit
cd "$folder" || exit 1
exec "$base/bin/gyeol"
