#!/bin/bash
set -eu
cd "$(dirname "$0")"
xcodegen generate
xcodebuild -scheme WalletHost -project WalletTests.xcodeproj -derivedDataPath "${TMPDIR:-/tmp}/doom-wallet-test" -destination "id=${1:?Supply an iPhone simulator ID}" -parallel-testing-enabled NO test
