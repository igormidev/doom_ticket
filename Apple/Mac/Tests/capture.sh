#!/bin/sh
set -eu
cd "$(dirname "$0")"/../../..
tmp="$(mktemp -d)"
trap 'rm "$tmp/check" 2>/dev/null || true; rmdir "$tmp"' EXIT
capture=Apple/Shared/Capture.swift
swiftc -swift-version 5 -warnings-as-errors -target "$(uname -m)-apple-ios18.0-simulator" \
  -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -typecheck Apple/Shared/Protocol.swift "$capture"
swiftc -swift-version 5 -warnings-as-errors Apple/Shared/Protocol.swift "$capture" \
  Apple/Mac/Tests/CaptureTests.swift -o "$tmp/check"
"$tmp/check"
