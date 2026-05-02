#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DERIVED_DATA_DIR="$PROJECT_ROOT/build/DerivedData/Release"
RELEASE_DIR="$PROJECT_ROOT/build/release"
BUILT_APP_PATH="$DERIVED_DATA_DIR/Build/Products/Release/CodeReview.app"
RELEASE_APP_PATH="$RELEASE_DIR/CodeReview.app"
ZIP_PATH="$RELEASE_DIR/CodeReview.zip"

cd "$PROJECT_ROOT"

echo "==> Building CodeReview (Release)"
xcodebuild \
  -project CodeReview.xcodeproj \
  -scheme CodeReview \
  -configuration Release \
  -destination "generic/platform=macOS" \
  -derivedDataPath "$DERIVED_DATA_DIR" \
  CODE_SIGNING_ALLOWED=NO \
  -quiet \
  build

if [ ! -d "$BUILT_APP_PATH" ]; then
  echo "==> Error: app not found at $BUILT_APP_PATH" >&2
  exit 1
fi

mkdir -p "$RELEASE_DIR"
rm -rf "$RELEASE_APP_PATH" "$ZIP_PATH"

echo "==> Copying app to $RELEASE_APP_PATH"
ditto "$BUILT_APP_PATH" "$RELEASE_APP_PATH"

echo "==> Creating ZIP at $ZIP_PATH"
(
  cd "$RELEASE_DIR"
  ditto -c -k --keepParent --norsrc --noextattr --noqtn --noacl "CodeReview.app" "CodeReview.zip"
)

echo "==> Done"
echo "    App: $RELEASE_APP_PATH"
echo "    ZIP: $ZIP_PATH"
echo "    This is an unsigned internal build. macOS may require manual approval before opening it on another Mac."
