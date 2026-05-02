#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

echo "==> Building CodeReview (Debug)"
xcodebuild -project CodeReview.xcodeproj -scheme CodeReview -configuration Debug -quiet build

BUILT_PRODUCTS_DIR=$(xcodebuild -project CodeReview.xcodeproj -scheme CodeReview -configuration Debug -showBuildSettings 2>/dev/null \
  | grep -m1 'BUILT_PRODUCTS_DIR' \
  | sed 's/.*= //')

APP_PATH="$BUILT_PRODUCTS_DIR/CodeReview.app"

if [ ! -d "$APP_PATH" ]; then
  echo "==> Error: app not found at $APP_PATH" >&2
  exit 1
fi

echo "==> Opening $APP_PATH"
open "$APP_PATH"
