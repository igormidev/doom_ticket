#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
compile=(swiftc -swift-version 5 -warnings-as-errors Apple/Mac/FocusPolicy.swift)
shared=(Apple/Mac/{GuardIPC,BrowserPolicy}.swift Apple/Guard/Enforcement.swift)
"${compile[@]}" "${shared[@]}" Apple/Guard/Tests/EnforcementTests.swift -o "$tmp/state"
"$tmp/state"
for suite in Hosts Helium; do
    "${compile[@]}" "Apple/Guard/$suite.swift" "Apple/Guard/Tests/${suite}Tests.swift" -o "$tmp/$suite"
    "$tmp/$suite"
done
"${compile[@]}" "${shared[@]}" Apple/Shared/Protocol.swift Apple/Guard/{WalletServer,WalletClient,Tests/WalletLedgerTests}.swift -o "$tmp/ledger"
"$tmp/ledger"
if [[ "${DOOM_GUARD_CLOUD:-}" == 1 ]]; then
    "${compile[@]}" "${shared[@]}" -DGUARD_TESTING Apple/Shared/Protocol.swift Apple/Guard/{Daemon,Hosts,WalletServer,WalletClient,Tests/Cloud}.swift -o "$tmp/cloud"
    "$tmp/cloud"
fi
"${compile[@]}" -DGUARD_TESTING "${shared[@]}" Apple/Guard/{Daemon,Hosts,Tests/Integration}.swift -o "$tmp/xpc"
"$tmp/xpc"
