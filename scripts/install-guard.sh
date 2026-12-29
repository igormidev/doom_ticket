#!/bin/bash
# Run as the logged-in user. The per-user agent never runs as root.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd "$(dirname "$0")/.."
id=com.igormirandasouza.doomticket
base="/Library/Application Support/Doom Ticket Guard"
plist="/Library/LaunchDaemons/$id.guard.plist"
agent="$HOME/Library/LaunchAgents/$id.helium.plist"
app="Doom Ticket Guard.app"
uid=$(id -u)
mode="${1:-install}"
[[ $uid != 0 && $uid == "$(stat -f %u /dev/console)" ]] || { echo "Run as the logged-in desktop user." >&2; exit 1; }
case "$mode" in install|--network-only|--uninstall) ;; *) echo 'Expected install, --network-only or --uninstall.' >&2; exit 64 ;; esac
if [[ -e "$plist" ]]; then
    [[ $(plutil -extract ProgramArguments.1 raw "$plist") == "$uid" ]] || { echo "Another user owns this Guard." >&2; exit 1; }
fi
if [[ "$mode" = --uninstall ]]; then
    sudo -v
    if [[ -f "$agent" ]]; then
        launchctl bootout "gui/$uid/$id.helium" 2>/dev/null || true
        rm -f "$agent"
    fi
    # Remove the user's local pairing even when the main app is gone.
    if [[ -f "$base/$app/Contents/MacOS/GuardAgent" ]] &&
       [[ "$(plutil -extract CFBundleVersion raw "$base/$app/Contents/Info.plist")" != 1 ]]; then
        codesign --verify --strict --deep -R="anchor apple generic and identifier \"$id.helium\"" "$base/$app"
        "$base/$app/Contents/MacOS/GuardAgent" --clear-session
    fi
    sudo /bin/bash -es -- "$base" "$plist" "$app" "$id" <<'REMOVE'
base="$1"; plist="$2"; app="$3"; id="$4"
[[ ! -L "$base" && $(stat -f %u "$base") == 0 ]]
if launchctl print "system/$id.guard" >/dev/null 2>&1; then launchctl bootout "system/$id.guard"; fi
codesign -v -R="anchor apple generic and identifier \"$id.guard\"" "$base/GuardDaemon"
"$base/GuardDaemon" --remove-rules
rm -f "$plist" "$base/policy.json" "$base/GuardDaemon"
rm -rf "$base/$app"
rmdir "$base" || true
REMOVE
    echo 'Guard removed. Other host records and app preferences were preserved.'
    exit 0
fi

desktop="/Applications/Doom Ticket.app"
team=$(codesign -dv "$desktop" 2>&1 | sed -n 's/^TeamIdentifier=//p')
[[ "$team" =~ ^[A-Z0-9]{10}$ ]]
verify() {
    codesign --verify --strict --deep -R="anchor apple generic and certificate leaf[subject.OU] = \"$team\" and identifier \"$id$2\"" "$1"
}
verify "$desktop" ''
verify build/guard/GuardDaemon .guard
verify "build/guard/$app" .helium
sudo -v
sudo /bin/bash -es -- "$base" "$plist" "$app" "$id" "$team" "$uid" <<'INSTALL'
set -uo pipefail
base="$1"; plist="$2"; app="$3"; id="$4"; team="$5"; uid="$6"
[[ ! -L "$base" && ! -L "$plist" ]]
if [[ -e "$base" ]]; then [[ $(stat -f %u "$base") == 0 ]]; fi
install -d -o root -g wheel -m 755 "$base"
stage=$(mktemp -d "$base/.install.XXXXXX")
trap 'rm -rf "$stage"' EXIT
install -o root -g wheel -m 755 build/guard/GuardDaemon "$stage/GuardDaemon"
ditto "build/guard/$app" "$stage/$app"
chown -RP root:wheel "$stage/$app"
chmod -RP u+rwX,go+rX,go-w "$stage/$app"
codesign --verify --strict -R="anchor apple generic and certificate leaf[subject.OU] = \"$team\" and identifier \"$id.guard\"" "$stage/GuardDaemon"
codesign --verify --strict --deep -R="anchor apple generic and certificate leaf[subject.OU] = \"$team\" and identifier \"$id.helium\"" "$stage/$app"
cat >"$stage/guard.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Label</key><string>$id.guard</string>
<key>ProgramArguments</key><array><string>$base/GuardDaemon</string><string>$uid</string><string>$team</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>MachServices</key><dict><key>$id.guard</key><true/><key>$id.helium</key><true/></dict>
</dict></plist>
PLIST
plutil -lint "$stage/guard.plist"
chmod 644 "$stage/guard.plist"
if [[ -f "$plist" ]]; then cp -p "$plist" "$stage/previous.plist"; fi
if [[ -f "$base/GuardDaemon" ]]; then cp -p "$base/GuardDaemon" "$stage/previous"; fi
if launchctl print "system/$id.guard" >/dev/null 2>&1; then launchctl bootout "system/$id.guard"; fi
if [[ -e "$base/$app" ]]; then mv "$base/$app" "$stage/previous.app"; fi
rollback() {
    trap - ERR
    set +e
    launchctl bootout "system/$id.guard" 2>/dev/null
    rm -f "$plist" "$base/GuardDaemon"
    rm -rf "$base/$app"
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$base/$app"; fi
    if [[ -f "$stage/previous" ]]; then mv "$stage/previous" "$base/GuardDaemon"; fi
    if [[ -f "$stage/previous.plist" ]]; then
        mv "$stage/previous.plist" "$plist"
        launchctl bootstrap system "$plist"
    fi
    echo 'Could not activate Guard. Restored previous files.' >&2
    exit 1
}
trap rollback ERR
mv "$stage/$app" "$base/"
mv -f "$stage/GuardDaemon" "$base/GuardDaemon"
mv -f "$stage/guard.plist" "$plist"
launchctl bootstrap system "$plist"
launchctl print "system/$id.guard" >/dev/null
trap - ERR
INSTALL
if [[ -e "$agent" ]]; then
    launchctl bootout "gui/$uid/$id.helium" 2>/dev/null || true
    rm -f "$agent"
fi
if [[ "$mode" = install ]]; then
    mkdir -p "$HOME/Library/LaunchAgents"
    tmp=$(mktemp "$agent.XXXXXX")
    cat >"$tmp" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Label</key><string>$id.helium</string>
<key>ProgramArguments</key><array><string>$base/$app/Contents/MacOS/GuardAgent</string></array>
<key>MachServices</key><dict><key>$id.helium.pairing</key><true/></dict>
<key>LimitLoadToSessionType</key><string>Aqua</string>
<key>KeepAlive</key><true/>
<key>RunAtLoad</key><true/>
</dict></plist>
PLIST
    plutil -lint "$tmp"
    mv "$tmp" "$agent"
    launchctl bootstrap "gui/$uid" "$agent"
    launchctl print "gui/$uid/$id.helium" >/dev/null
fi
echo 'Guard installed. Open Doom Ticket to publish your site list.'
