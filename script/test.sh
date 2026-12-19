#!/usr/bin/env bash
# Runs XCTest bundles directly with the arm64 xctest runner.
# Reason: on some macOS 27 / Xcode setups `swift test` launches an arm64e runner that cannot load arm64 test bundles.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
swift build --build-tests
BIN="$(swift build --show-bin-path)"
XCTEST="$(xcrun --find xctest)"
for t in TunnelCoreTests TunnelBarTests; do arch -arm64 "$XCTEST" "$BIN/$t.xctest"; done
