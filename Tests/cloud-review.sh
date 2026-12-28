#!/usr/bin/env bash
# Live integration test, one temporary account per run. The default requests
# two Codex reviews using the bundled desk images. --planner requests six
# reviews using generated text and a synthetic activity record.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
work="$(mktemp -d "${TMPDIR:-/tmp}/doom-cloud-review.XXXXXXXX")"
trap 'if [[ -f "$work/check" ]]; then rm "$work/check"; fi; rmdir "$work"' EXIT
unset OPENAI_API_KEY CODEX_API_KEY CODEX_HOME ANTHROPIC_API_KEY
swiftc -parse-as-library Apple/Shared/{Protocol,PlannerLayout}.swift Apple/Reviews/Reviewer.swift \
  Tests/CloudReview.swift -o "$work/check"
"$work/check" "$@"
