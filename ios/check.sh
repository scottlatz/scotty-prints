#!/bin/sh
set -eu
cd "$(dirname "$0")"
tempdir=$(mktemp -d)
trap 'rm -rf "$tempdir"' EXIT
xcrun swiftc App/BoardCheck.swift Tests/main.swift -o "$tempdir/check"
"$tempdir/check"
xcodegen generate
xcodebuild -project LittlePrint.xcodeproj -scheme LittlePrint -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
