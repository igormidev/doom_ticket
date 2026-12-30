#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp="$(mktemp -d)"
trap 'rm -f "$tmp/icons" "$tmp/habits" "$tmp/insights" "$tmp/schedule" "$tmp/rewards" && rmdir "$tmp"' EXIT

xcrun --sdk macosx swiftc -target "$(uname -m)-apple-macos15" -swift-version 5 \
    Apple/Extensions/Shared/TicketClock.swift Apple/Shared/{Protocol,TicketMetal,TicketCard,Analytics}.swift \
    Apple/Extensions/Timer/IslandRing.swift \
    Tests/iOS/InsightsChecks.swift -o "$tmp/insights"
"$tmp/insights"

xcrun --sdk macosx swiftc -target "$(uname -m)-apple-macos15" -swift-version 5 \
    Apple/Shared/{Protocol,PlannerLayout,HabitProgress}.swift Tests/iOS/HabitHistoryChecks.swift -o "$tmp/habits"
"$tmp/habits"

xcrun --sdk macosx swiftc -target "$(uname -m)-apple-macos15" -swift-version 5 \
    Apple/Shared/{Protocol,GameState,RewardLibrary,RewardSound}.swift Tests/iOS/RewardChecks.swift -o "$tmp/rewards"
"$tmp/rewards"

node scripts/generate-icons.mjs --check
xcrun --sdk macosx swiftc -target "$(uname -m)-apple-macos15" -swift-version 5 \
    Apple/Shared/{Protocol,TicketCard,HabitIcons,HabitIconIndex}.swift Tests/iOS/HabitIconChecks.swift -o "$tmp/icons"
"$tmp/icons"

for target in Action Monitor Shield Report Timer; do
    info="Apple/Config/$target.plist"
    # App Store Connect requires a display name on every embedded extension.
    test -n "$(plutil -extract CFBundleDisplayName raw "$info")"
    for key in CFBundleShortVersionString CFBundleVersion; do
        test "$(plutil -extract "$key" raw "$info")" = "$(plutil -extract "$key" raw Apple/Config/Phone.plist)"
    done
    shared=(Apple/Extensions/Shared/*.swift)
    if [[ $target == Timer ]]; then
        shared=(-D TICKET_WIDGET Apple/Extensions/Shared/TicketActivity.swift Apple/Shared/TicketMetal.swift)
    fi
    xcrun --sdk iphonesimulator swiftc -swift-version 5 -parse-as-library -application-extension \
        -target "$(uname -m)-apple-ios18.0-simulator" -typecheck \
        "${shared[@]}" Apple/Extensions/"$target"/*.swift
    echo "$target typechecked"
done
plutil -lint Apple/Phone/PrivacyInfo.xcprivacy Apple/Extensions/*/PrivacyInfo.xcprivacy

# Optional check against the actual DeviceActivity framework in an already
# booted simulator. No Screen Time authorization or app installation is needed.
if [[ -n ${SIMULATOR_UDID:-} ]]; then
    xcrun --sdk iphonesimulator swiftc -swift-version 5 -target "$(uname -m)-apple-ios18.0-simulator" \
        Apple/Extensions/Shared/TicketClock.swift Tests/iOS/ScheduleChecks.swift -o "$tmp/schedule"
    xcrun simctl spawn "$SIMULATOR_UDID" "$tmp/schedule"
fi
