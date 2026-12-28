#!/bin/bash
set -euo pipefail
umask 077

usage() {
  cat <<'HELP'
Tests/iOS/Hosted/run.sh
    Compile for a generic iPhone simulator. No signing, installation or tests.
Tests/iOS/Hosted/run.sh --replace-app [--cloud]
    Run hosted XCTest on a dedicated physical test phone. This temporarily
    replaces Doom Ticket. Reinstall the normal signed build over the host
    afterward, including after a failed run. Do not uninstall it first.

Device mode reads DEVICE_UDID, DEVELOPMENT_TEAM and the names of six
installed iOS development profiles from PHONE_PROFILE, ACTION_PROFILE,
MONITOR_PROFILE, REPORT_PROFILE, SHIELD_PROFILE and TIMER_PROFILE.
No provisioning updates are requested. The optional --cloud flag creates
and removes a disposable account on the configured Doom Ticket Cloud server.
HELP
}

mode=compile
cloud=
if [[ $# -gt 0 ]]; then
  case "$1" in
    --help|-h) usage; exit 0 ;;
    --replace-app) mode=device; shift ;;
    *) usage >&2; exit 64 ;;
  esac
  if [[ $# -eq 1 && $1 == --cloud ]]; then cloud=HOSTED_CLOUD; shift; fi
  if [[ $# -ne 0 ]]; then usage >&2; exit 64; fi
fi

cd "$(dirname "$0")/../../.."
suite=Tests/iOS/Hosted
if [[ $mode == device ]]; then
  : "${DEVICE_UDID:?See --help}" "${DEVELOPMENT_TEAM:?See --help}"
  : "${PHONE_PROFILE:?See --help}" "${ACTION_PROFILE:?See --help}"
  : "${MONITOR_PROFILE:?See --help}" "${REPORT_PROFILE:?See --help}"
  : "${SHIELD_PROFILE:?See --help}" "${TIMER_PROFILE:?See --help}"
fi

scratch=$(mktemp -d)
cleanup() {
  rm -rf "$scratch"
}
trap cleanup EXIT
if [[ -n $(find Apple -type l -print -quit) ]]; then
  echo "Unexpected source symlink. Check the Apple directory." >&2
  exit 1
fi
cp -R Apple "$scratch/"
cp project.yml "$scratch/base.yml"
cp "$suite/project.yml" "$suite/DeviceChecks.swift" "$scratch/"
cp "$suite/Launch.swift" "$scratch/Apple/Shared/Launch.swift"
mkdir -p "$scratch/Tests/Native"
cd "$scratch"

# Adapt only the temporary source. Fail closed if the isolation rules drift.
python3 -I - <<'PY'
from pathlib import Path
import re

path = Path('Apple/Shared/Account.swift')
code = path.read_text()
for attribute, field, original in [('Service', 'service', 'service'), ('Account', 'account', '"device"')]:
    pattern = r'kSecAttr' + attribute + r' as String: ' + re.escape(original) + r'(?=,)'
    value = 'kSecAttr' + attribute + ' as String: HostedKeychain.' + field
    code, n = re.subn(pattern, value, code)
    if n != 1:
        raise SystemExit('Check the hosted Keychain isolation rule for ' + attribute)
if code.count('PhoneControls.shared') != 5:
    raise SystemExit('Review changes to Account and the hosted device controls')
code = code.replace('PhoneControls.shared', 'HostedControls.shared')
if 'PhoneControls' in code:
    raise SystemExit('Unexpected production controls in the test account')
path.write_text(code)
PY

xcodegen generate
build=(xcodebuild -project HostedChecks.xcodeproj -scheme HostedChecks -configuration Debug
       -disableAutomaticPackageResolution -skipPackageUpdates -derivedDataPath "$scratch/DerivedData"
       -parallel-testing-enabled NO)
if [[ $mode == compile ]]; then
  "${build[@]}" -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM= \
    HOSTED_NETWORK_TESTS= -quiet build-for-testing
  test -d "$scratch/DerivedData/Build/Products/Debug-iphonesimulator/Doom Ticket.app/PlugIns/DeviceChecks.xctest"
  echo "Hosted XCTest compiled for iOS Simulator."
  exit 0
fi

result="$(mktemp -d)/HostedChecks.xcresult"
echo "Restore the normal signed build over this host after the test."
echo "XCTest results are saved to $result"
"${build[@]}" -sdk iphoneos -destination "platform=iOS,id=$DEVICE_UDID" \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Apple Development" \
  PHONE_PROFILE="$PHONE_PROFILE" ACTION_PROFILE="$ACTION_PROFILE" \
  MONITOR_PROFILE="$MONITOR_PROFILE" REPORT_PROFILE="$REPORT_PROFILE" \
  SHIELD_PROFILE="$SHIELD_PROFILE" TIMER_PROFILE="$TIMER_PROFILE" \
  HOSTED_NETWORK_TESTS="$cloud" -resultBundlePath "$result" \
  -only-testing:DeviceChecks/DeviceChecks test
