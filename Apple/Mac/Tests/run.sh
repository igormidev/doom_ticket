#!/bin/sh
set -eu
cd "$(dirname "$0")"/../../..
tmp="$(mktemp -d)"
trap 'rm "$tmp/check" 2>/dev/null || true; rmdir "$tmp"' EXIT
swiftc -swift-version 5 -warnings-as-errors Apple/Shared/Protocol.swift Apple/Mac/*.swift \
  Apple/Mac/Tests/MacFocusTests.swift -o "$tmp/check"
"$tmp/check"
swiftc -swift-version 5 -warnings-as-errors Apple/Mac/SidebarButton.swift Apple/Mac/WorkspaceWindow.swift \
  Apple/Mac/Tests/SidebarButtonTests.swift -o "$tmp/check"
"$tmp/check"
