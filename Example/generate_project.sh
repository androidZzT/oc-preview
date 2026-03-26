#!/bin/bash
# generate_project.sh
# Generates OCPreviewExample.xcodeproj using XcodeGen.
#
# Prerequisites:
#   brew install xcodegen
#   brew install cocoapods (optional, for pod dependencies)
#
# Usage:
#   cd Example
#   ./generate_project.sh

set -e
cd "$(dirname "$0")"

# ── 1. Check xcodegen ────────────────────────────────────────────────────────
if ! command -v xcodegen &> /dev/null; then
    echo "❌  xcodegen not found. Install it with:"
    echo "    brew install xcodegen"
    exit 1
fi

echo "▶ Generating Xcode project…"
xcodegen generate --spec project.yml --project .

echo "✅  OCPreviewExample.xcodeproj generated."

# ── 2. Optional: pod install ─────────────────────────────────────────────────
if [ -f "Podfile" ] && command -v pod &> /dev/null; then
    echo "▶ Running pod install…"
    pod install
    echo "✅  Pods installed. Open OCPreviewExample.xcworkspace"
else
    echo "ℹ️   Open OCPreviewExample.xcodeproj (no CocoaPods workspace needed for direct source linking)"
fi
