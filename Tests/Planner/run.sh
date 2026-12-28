#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp="$(mktemp -d)"
trap 'rm -f "$tmp/layout" && rmdir "$tmp"' EXIT
xcrun --sdk macosx swiftc -target "$(uname -m)-apple-macos15" -swift-version 5 -O \
  Apple/Shared/PlannerLayout.swift Tests/Planner/PlannerLayoutChecks.swift -o "$tmp/layout"
"$tmp/layout"
