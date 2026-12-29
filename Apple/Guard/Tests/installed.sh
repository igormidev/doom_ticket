#!/bin/bash
# Read-only check for the local Release and both launchd jobs. No UI, no sudo.
set -euo pipefail
cd "$(dirname "$0")/../../.."
id=com.igormirandasouza.doomticket
release=${1:-"build/mac/Build/Products/Release/Doom Ticket.app"}
desktop="/Applications/Doom Ticket.app"
base="/Library/Application Support/Doom Ticket Guard"
agent="Doom Ticket Guard.app"

fail() { echo "FAIL: $*" >&2; exit 1; }
same_file() {
    [[ -f "$1" ]] || fail "Missing build artifact: $1"
    cmp -s "$1" "$2" || fail "Missing or outdated installation: $2"
}
running() {
    local job pid
    job=$(launchctl print "$1" 2>/dev/null) || fail "Job is not registered: $1"
    pid=$(awk '$1 == "pid" && $2 == "=" {print $3; exit}' <<< "$job")
    [[ "$pid" =~ ^[0-9]+$ && "$(ps -p "$pid" -o comm=)" == "$2" ]] ||
        fail "Expected a running process at $2"
}

same_file "$release/Contents/MacOS/Doom Ticket" "$desktop/Contents/MacOS/Doom Ticket"
same_file build/guard/GuardDaemon "$base/GuardDaemon"
same_file "build/guard/$agent/Contents/MacOS/GuardAgent" "$base/$agent/Contents/MacOS/GuardAgent"
for asset in ticket.html ticket.css ticket.js; do
    same_file "Apple/Mac/Browser/$asset" "$base/$agent/Contents/Resources/Browser/$asset"
done
for product in "$desktop" "$base/GuardDaemon" "$base/$agent"; do
    codesign --verify --strict --deep "$product"
done
running "system/$id.guard" "$base/GuardDaemon"
running "gui/$(id -u)/$id.helium" "$base/$agent/Contents/MacOS/GuardAgent"
echo "PASS: installed Release, Guard binaries, wallet assets and both running services."
echo "Check the actual tab in Helium separately with Doom Ticket quit."
