#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "→ xcodegen not found. Installing via Homebrew…"
    if ! command -v brew >/dev/null 2>&1; then
        echo "✗ Homebrew not installed. Install from https://brew.sh and retry." >&2
        exit 1
    fi
    brew install xcodegen
fi

echo "→ Generating BinaryCam.xcodeproj…"
xcodegen generate

echo "✓ Done. Open with:"
echo "    open BinaryCam.xcodeproj"
