#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"/../..
tmp=$(mktemp -d)
trap 'if [[ -f "$tmp/check" ]]; then rm "$tmp/check"; fi; rmdir "$tmp"' EXIT
if [[ "${1:-}" == --cloud ]]; then
  swiftc -parse-as-library -warnings-as-errors Apple/Shared/Protocol.swift \
    Tests/ReviewQueue/Cloud.swift -o "$tmp/check"
  "$tmp/check"
  exit
fi
swiftc -swift-version 5 -warnings-as-errors -target "$(uname -m)-apple-macos15" \
  Apple/Shared/{Protocol,TicketCard,Capture,ReviewPhotos,WorkspaceMotion,MacReviewQueue}.swift \
  Tests/ReviewQueue/QueueTests.swift -o "$tmp/check"
"$tmp/check" -language pt-BR
