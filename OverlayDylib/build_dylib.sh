#!/bin/bash

# Build script for OverlayDylib
# Usage: ./build_dylib.sh [output_name]
# Output: libOverlayDylib.dylib (or specified name)

set -euo pipefail

OUTPUT_NAME="${1:-libOverlayDylib.dylib}"
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OBJC_FILES="$SRC_DIR/OverlayDylib.m"
HEADER_FILES="$SRC_DIR/OverlayDylib.h"

# Compiler flags for a dynamic library
# -dynamiclib: produce a dylib
# -framework UIKit -framework Foundation -framework CoreGraphics
# -fobjc-arc: enable ARC
# -x objective-c: treat as objective-c
# -isysroot: we need to specify the iOS SDK? But we are building for injection into an iOS app, so we should use the iOS SDK.
# However, we are on macOS, so we can use the iPhoneOS SDK if available.

# We'll try to use the latest iOS SDK available.
IOSSDK=$(xcrun --sdk iphoneos --show-sdk-path 2>/dev/null || echo "")
if [[ -z "$IOSSDK" ]]; then
    echo "Warning: iOS SDK not found. Building for macOS (for testing only)."
    IOSSDK="/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
    if [[ ! -d "$IOSSDK" ]]; then
        echo "Error: macOS SDK not found either. Please install Xcode command line tools."
        exit 1
    fi
fi

# Architecture: we want to match the target iPoGo architecture (usually arm64 for modern devices)
# We'll build for arm64 and also x86_64 for simulator? But the dylib will be injected into a device app, so arm64.
# We'll build for arm64 only.

clang -dynamiclib \
    -arch arm64 \
    -isysroot "$IOSSDK" \
    -fobjc-arc \
    -framework UIKit \
    -framework Foundation \
    -framework CoreGraphics \
    "$OBJC_FILES" \
    -o "$OUTPUT_NAME"

echo "Built dylib: $OUTPUT_NAME"
echo "You can now use this dylib with the build_ipa.sh script."