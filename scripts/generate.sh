#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

if ! command -v xcodegen &>/dev/null; then
  echo "==> Error: xcodegen not found. Install with: brew install xcodegen" >&2
  exit 1
fi

echo "==> Regenerating CodeReview.xcodeproj from project.yml"
xcodegen generate --quiet
echo "==> Done"
