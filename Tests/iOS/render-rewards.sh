#!/bin/bash
# Offline contact sheets made from the application's actual SwiftUI views.
# Never instantiates the app, its Account, a camera, a device or an API client.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=${1:-$(mktemp -d)}
mkdir -p "$out"
tmp="$(mktemp -d)"
trap 'rm -f "$tmp/render"; rmdir "$tmp"' EXIT
sources=()
for src in Apple/Shared/*.swift Apple/Shared/RollingNumbers/*.swift; do
  if [[ $src != Apple/Shared/Launch.swift ]]; then sources+=("$src"); fi
done
xcrun --sdk macosx swiftc -swift-version 5 -target "$(uname -m)-apple-macos15" -D DEBUG \
  "${sources[@]}" Apple/Mac/*.swift Apple/Mac/Narration/*.swift Apple/Guard/MenuCountdown.swift \
  Apple/Reviews/*.swift Tests/iOS/RewardRenders.swift -o "$tmp/render"
"$tmp/render" "$out"
