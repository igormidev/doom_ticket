#!/bin/bash
# Install a signed local Release without silently changing the Mac's app identity.
set -euo pipefail
umask 077
source_app="${1:?Provide the path to the Release Doom Ticket.app}"
installed="/Applications/Doom Ticket.app"
backup_dir="$(cd "$(dirname "$0")/.." && pwd)/build"

fail() { echo "$1" >&2; exit 1; }
requirement() { codesign -dr- "$1" 2>&1 | sed -n 's/^designated => //p'; }
check_release() {
  codesign --verify --strict --deep "$1"
  local id
  id="$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist")"
  [[ "$id" == com.igormirandasouza.doomticket ]] || fail 'Unexpected bundle identifier.'
  codesign -v -R='anchor apple generic and identifier "com.igormirandasouza.doomticket"' "$1" ||
    fail 'Expected a Release signed with an Apple-issued identity.'
}

check_release "$source_app"
if pgrep -x "Doom Ticket" >/dev/null; then fail 'Quit Doom Ticket before replacing it.'; fi
stage="$(mktemp -d /Applications/.doom-ticket.XXXXXX)"
trap 'if [[ -d "$stage/previous" ]]; then
        if [[ -e "$installed" ]]; then echo "Backup kept in $stage" >&2; exit 1; fi
        mv "$stage/previous" "$installed"
      fi
      rm -rf "$stage"' EXIT
ditto "$source_app" "$stage/Doom Ticket.app"
check_release "$stage/Doom Ticket.app"

if [[ -e "$installed" ]]; then
  check_release "$installed"
  old="$(requirement "$installed")"
  new="$(requirement "$stage/Doom Ticket.app")"
  [[ -n "$old" && -n "$new" ]] || fail 'Missing signing requirements.'
  codesign -v -R="$old" "$stage/Doom Ticket.app" && codesign -v -R="$new" "$installed" ||
    fail 'Signature changed. The installed copy was left in place.'
  mkdir -p "$backup_dir"
  backup="$(mktemp -d "$backup_dir/mac-backup.XXXXXX")/Doom Ticket.zip"
  ditto -c -k --keepParent "$installed" "$backup"
  unzip -tq "$backup" >/dev/null
  echo "Previous version saved to $backup"
  mv "$installed" "$stage/previous"
fi
mv "$stage/Doom Ticket.app" "$installed"
if ! codesign --verify --strict --deep "$installed"; then
  mv "$installed" "$stage/invalid"
  fail 'Installation verification failed.'
fi
rm -rf "$stage/previous"
echo "Installed build $(plutil -extract CFBundleVersion raw "$installed/Contents/Info.plist")"
