#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR"

export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PROJECT_DIR/.build/module-cache}"
export SWIFTPM_MODULECACHE_OVERRIDE="${SWIFTPM_MODULECACHE_OVERRIDE:-$PROJECT_DIR/.build/module-cache}"
SWIFTPM_OPTIONS=(--disable-xctest --cache-path "$PROJECT_DIR/.build/cache" --config-path "$PROJECT_DIR/.build/config" --security-path "$PROJECT_DIR/.build/security")
if [[ "${WHITESCREEN_RESTRICTED_BUILD:-0}" == "1" ]]; then
    SWIFTPM_OPTIONS+=(--disable-sandbox)
fi

# Some Command Line Tools releases need their Swift Testing macro loaded explicitly.
SWIFTC_PATH="$(xcrun --find swiftc)"
TESTING_MACROS="$(dirname "$SWIFTC_PATH")/../lib/swift/host/plugins/testing/libTestingMacros.dylib"
if [[ -f "$TESTING_MACROS" ]]; then
    SWIFTPM_OPTIONS+=(-Xswiftc -load-plugin-library -Xswiftc "$TESTING_MACROS")
fi

swift test "${SWIFTPM_OPTIONS[@]}" "$@"
