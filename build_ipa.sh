#!/bin/bash

# build_ipa.sh
# Automated script to inject a custom dylib into an iPoGo IPA and re-sign it.

# Usage: ./build_ipa.sh <input_ipa> <dylib_path> [output_ipa] [bundle_id_suffix] [codesign_identity]
# Example: ./build_ipa.sh iPoGo.ipa ./inject.dylib iPoGoMod.ipa com.pgo.mod "Apple Development: Yeo Kheng Meng (TEAMID)"

set -euo pipefail

if [[ $# -lt 2 ]]; then
    echo "Usage: $0 <input_ipa> <dylib_path> [output_ipa] [bundle_id_suffix] [codesign_identity]"
    echo "  input_ipa:      Path to the decrypted iPoGo IPA"
    echo "  dylib_path:     Path to the custom .dylib to inject"
    echo "  output_ipa:     Output IPA filename (default: iPoGoMod.ipa)"
    echo "  bundle_id_suffix: Suffix to append to bundle ID for side-by-side install (default: mod)"
    echo "  codesign_identity: Codesign identity to use (e.g., \"Apple Development: ...\"). If omitted, attempts to use existing signature (may fail)."
    exit 1
fi

INPUT_IPA="$1"
DYLIB_PATH="$2"
OUTPUT_IPA="${3:-iPoGoMod.ipa}"
BUNDLE_ID_SUFFIX="${4:-mod}"
CODESIGN_IDENTITY="${5:-}"

# Check if input files exist
if [[ ! -f "$INPUT_IPA" ]]; then
    echo "Error: Input IPA not found: $INPUT_IPA"
    exit 1
fi

if [[ ! -f "$DYLIB_PATH" ]]; then
    echo "Error: Dylib not found: $DYLIB_PATH"
    exit 1
fi

# Create a temporary workspace
WORK_DIR=$(mktemp -d)
echo "Working in: $WORK_DIR"

# Cleanup on exit
trap 'rm -rf "$WORK_DIR"' EXIT

# Step 1: Unzip the IPA
echo "Unzipping IPA..."
unzip -q "$INPUT_IPA" -d "$WORK_DIR"

# The IPA should have a Payload directory containing the .app
PAYLOAD_DIR="$WORK_DIR/Payload"
if [[ ! -d "$PAYLOAD_DIR" ]]; then
    echo "Error: Payload directory not found in IPA."
    exit 1
fi

# Assume there is only one .app inside Payload
APP_DIR=$(find "$PAYLOAD_DIR" -name "*.app" -type d | head -n 1)
if [[ -z "$APP_DIR" ]]; then
    echo "Error: .app bundle not found in Payload."
    exit 1
fi

echo "App bundle found at: $APP_DIR"

# Step 2: Prepare the dylib for injection
# Copy the dylib into the app bundle's Frameworks directory
FRAMEWORKS_DIR="$APP_DIR/Frameworks"
mkdir -p "$FRAMEWORKS_DIR"
DYLIB_FILENAME=$(basename "$DYLIB_PATH")
cp "$DYLIB_PATH" "$FRAMEWORKS_DIR/"
echo "Copied dylib to: $FRAMEWORKS_DIR/$DYLIB_FILENAME"

# Step 3: Inject dylib into the main executable
# Find the main executable (usually the same as the app bundle name without .app)
EXECUTABLE_NAME=$(basename "$APP_DIR" .app)
EXECUTABLE_PATH="$APP_DIR/$EXECUTABLE_NAME"

if [[ ! -f "$EXECUTABLE_PATH" ]]; then
    echo "Error: Main executable not found: $EXECUTABLE_PATH"
    exit 1
fi

echo "Injecting dylib into: $EXECUTABLE_PATH"
echo "  Load command will point to: @executable_path/Frameworks/$DYLIB_FILENAME"

# We'll use insert_dylib if available, otherwise optool.
if command -v insert_dylib &> /dev/null; then
    echo "Using insert_dylib to inject dylib..."
    insert_dylib "@executable_path/Frameworks/$DYLIB_FILENAME" "$EXECUTABLE_PATH" --all-yes
elif command -v optool &> /dev/null; then
    echo "Using optool to inject dylib..."
    optool install -c load -p "@executable_path/Frameworks/$DYLIB_FILENAME" -t "$EXECUTABLE_PATH"
else
    echo "Error: Neither insert_dylib nor optool found. Please install one of them."
    echo "You can install insert_dylib from: https://github.com/Tyilo/insert_dylib"
    exit 1
fi

# Step 4: Optionally update the Info.plist bundle identifier
INFO_PLIST="$APP_DIR/Info.plist"
if [[ -f "$INFO_PLIST" ]]; then
    echo "Updating bundle identifier in Info.plist..."
    # PlistBuddy is available on macOS
    if command -v /usr/libexec/PlistBuddy &> /dev/null; then
        CURRENT_BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$INFO_PLIST" 2>/dev/null || echo "")
        if [[ -n "$CURRENT_BUNDLE_ID" ]]; then
            NEW_BUNDLE_ID="${CURRENT_BUNDLE_ID}.${BUNDLE_ID_SUFFIX}"
            /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $NEW_BUNDLE_ID" "$INFO_PLIST"
            echo "Changed bundle identifier from $CURRENT_BUNDLE_ID to $NEW_BUNDLE_ID"
        else
            echo "Warning: Could not read CFBundleIdentifier from Info.plist"
        fi
    else
        echo "Warning: PlistBuddy not found, skipping bundle identifier update."
    fi
fi

# Step 5: Recursively re-sign everything
# We need to sign the dylib we copied, the executable, and any frameworks.
# We'll use codesign with the --deep flag if a valid identity is provided.
if [[ -n "$CODESIGN_IDENTITY" ]]; then
    echo "Signing with identity: $CODESIGN_IDENTITY"
    # First, sign the dylib we copied (though --deep will cover it)
    # We'll sign the entire app bundle with --deep
    codesign -s "$CODESIGN_IDENTITY" -f --deep "$APP_DIR"
    echo "Signing complete."
else
    echo "Warning: No codesign identity provided. Skipping signing. The resulting IPA may not install."
    echo "To sign, provide a codesign identity as the 5th argument."
fi

# Step 6: Repack the IPA
echo "Repacking IPA..."
cd "$WORK_DIR"
# Remove any existing output IPA
rm -f "$OUTPUT_IPA"
zip -qr "$OUTPUT_IPA" .
# Move the output IPA to the current directory (outside work dir)
mv "$OUTPUT_IPA" "${PWD}/${OUTPUT_IPA}"
echo "Output IPA saved to: ${PWD}/${OUTPUT_IPA}"

echo "All done!"