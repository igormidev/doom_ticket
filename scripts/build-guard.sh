#!/bin/bash
# Build outside the main bundle, so moving Doom Ticket.app to the Trash
# cannot remove the component responsible for an already running timer.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/build/guard"
id=com.igormirandasouza.doomticket
identity="${CODE_SIGN_IDENTITY:-Apple Development}"
app="$out/Doom Ticket Guard.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Browser"
cp Apple/Mac/Browser/ticket.{html,css,js} "$app/Contents/Resources/Browser/"
cat >"$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$id.helium</string>
<key>CFBundleDisplayName</key><string>Doom Ticket Guard</string>
<key>CFBundleName</key><string>Doom Ticket Guard</string>
<key>CFBundleExecutable</key><string>GuardAgent</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSUIElement</key><true/>
<key>NSAppleEventsUsageDescription</key><string>Mostrar seus bilhetes na aba bloqueada do Helium. O Guard consulta endereços de abas localmente e não guarda o histórico.</string>
</dict></plist>
PLIST
cat >"$out/automation.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>com.apple.security.automation.apple-events</key><true/>
</dict></plist>
PLIST
export MACOSX_DEPLOYMENT_TARGET=15.0
shared=(-swift-version 5 -O -warnings-as-errors Apple/Mac/{BrowserPolicy,FocusPolicy,GuardIPC}.swift Apple/Guard/Enforcement.swift)
swiftc "${shared[@]}" Apple/Guard/{Daemon,Hosts}.swift -o "$out/GuardDaemon"
swiftc "${shared[@]}" -D TICKET_WIDGET Apple/Shared/{Protocol,TicketMetal}.swift Apple/Guard/{Agent,WalletServer,WalletClient,WalletSessionStore,MenuCountdown,Helium}.swift -o "$app/Contents/MacOS/GuardAgent"
codesign --force --options runtime --sign "$identity" --identifier "$id.guard" "$out/GuardDaemon"
codesign --force --options runtime --sign "$identity" --entitlements "$out/automation.plist" "$app"
codesign --verify --strict "$out/GuardDaemon"
codesign --verify --strict --deep "$app"
