#!/bin/sh
set -eu
cd "$(dirname "$0")"/../../..
tmp="$(mktemp -d)"
trap 'rm "$tmp/check" 2>/dev/null || true; rmdir "$tmp"' EXIT
swiftc -swift-version 5 -warnings-as-errors Apple/Shared/Protocol.swift Apple/Shared/TicketMetal.swift Apple/Shared/TicketCard.swift Apple/Mac/*.swift \
  Apple/Guard/MenuCountdown.swift Apple/Mac/Tests/MacFocusTests.swift -o "$tmp/check"
"$tmp/check"
if [ "${DOOM_TICKET_TEST_MENU:-}" = 1 ]; then
  swiftc -swift-version 5 -warnings-as-errors -D TICKET_WIDGET Apple/Shared/Protocol.swift \
    Apple/Shared/TicketMetal.swift Apple/Mac/FocusPolicy.swift Apple/Guard/MenuCountdown.swift \
    Apple/Mac/Tests/MenuCountdownTests.swift -o "$tmp/check"
  "$tmp/check"
fi
swiftc -swift-version 5 -warnings-as-errors Apple/Mac/SidebarButton.swift Apple/Mac/WorkspaceWindow.swift \
  Apple/Mac/Tests/SidebarButtonTests.swift -o "$tmp/check"
"$tmp/check"
