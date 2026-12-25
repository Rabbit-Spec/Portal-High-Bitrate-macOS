#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
temp="$(mktemp -d)"
trap 'rm -f "$temp/PortalDiagEvaluatorTests"; rmdir "$temp"' EXIT
swiftc -swift-version 6 Sources/PortalHighBitrate/PortalDiagEvaluator.swift \
    Tests/PortalDiagEvaluatorTests.swift -o "$temp/PortalDiagEvaluatorTests"
"$temp/PortalDiagEvaluatorTests"
