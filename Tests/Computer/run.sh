#!/bin/bash
set -euo pipefail
umask 077
root=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d /private/tmp/gyeol-computer.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
cat "$root/Sources/Gyeol/Computer.swift" "$root/Tests/Computer/Probe.swift" > main.swift
swiftc -swift-version 5 "$root/Tests/Computer/Fixture.swift" -o fixture
swiftc -swift-version 5 main.swift -o probe
HOME=$work CFFIXED_USER_HOME=$work TMPDIR=$work /usr/bin/sandbox-exec -D "TEST=$work" \
  -p '(version 1)(allow default)(deny network*)(deny file-write*)(allow file-write* (subpath (param "TEST")) (literal "/dev/null"))' ./probe
