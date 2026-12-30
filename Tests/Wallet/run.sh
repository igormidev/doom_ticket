#!/bin/bash
set -eu
cd "$(dirname "$0")"
xcodegen generate
simulator="${1:?Supply an iPhone simulator ID}"
shift
xcodebuild -scheme WalletHost -project WalletTests.xcodeproj -derivedDataPath "${TMPDIR:-/tmp}/doom-wallet-test" -destination "id=$simulator" -parallel-testing-enabled NO "$@" test
