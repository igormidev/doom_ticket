#!/usr/bin/env bash
# Live integration test. Uploads the two bundled desk images to Doom Ticket,
# requests one Codex review each and deletes its new temporary account.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
work="$(mktemp -d "${TMPDIR:-/tmp}/doom-cloud-review.XXXXXXXX")"
trap 'if [[ -f "$work/check" ]]; then rm "$work/check"; fi; rmdir "$work"' EXIT
unset OPENAI_API_KEY CODEX_API_KEY CODEX_HOME ANTHROPIC_API_KEY
swiftc -parse-as-library Apple/Shared/Protocol.swift Apple/Reviews/Reviewer.swift \
  Tests/CloudReview.swift -o "$work/check"
"$work/check"
