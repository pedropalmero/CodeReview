#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

echo "==> Checking required tools"

if ! command -v xcodegen &>/dev/null; then
  echo "    xcodegen not found. Install with: brew install xcodegen"
  read -rp "    Install now? [y/N] " ans
  if [[ "$ans" =~ ^[Yy]$ ]]; then
    brew install xcodegen
  else
    echo "    Skipping xcodegen install." >&2
    exit 1
  fi
else
  echo "    xcodegen $(xcodegen --version 2>/dev/null | head -1) ✓"
fi

if ! command -v swiftlint &>/dev/null; then
  echo "    swiftlint not found."
  echo "    Install with: brew install swiftlint  OR  mint install realm/SwiftLint"
  read -rp "    Install via brew now? [y/N] " ans
  if [[ "$ans" =~ ^[Yy]$ ]]; then
    brew install swiftlint
  else
    echo "    Skipping swiftlint install." >&2
    exit 1
  fi
else
  echo "    swiftlint $(swiftlint version) ✓"
fi

if ! xcrun --find swift-format &>/dev/null; then
  echo "    swift-format not found." >&2
  echo "    It ships with Xcode 16+. Make sure Xcode is installed and selected via:" >&2
  echo "      sudo xcode-select --switch /Applications/Xcode.app" >&2
  exit 1
else
  echo "    swift-format ($(xcrun --find swift-format)) ✓"
fi

echo "==> Generating Xcode project"
xcodegen generate --quiet
echo "==> Done — open CodeReview.xcodeproj or run scripts/checks.sh"
