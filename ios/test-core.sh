#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM
swiftc Shared/SigningGroups.swift Shared/Models.swift Shared/ApexAPI.swift Shared/PublicRotation.swift Tests/CoreSmoke.swift -o "$tmp/krispy-core"
"$tmp/krispy-core"
