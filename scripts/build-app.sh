#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

CONFIG="${1:-release}"
APP_DIR="$ROOT_DIR/build/Cashflow.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
if [ -z "${VERSION:-}" ]; then
  TAG_VERSION="$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)"
  if [[ "$TAG_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$ ]]; then
    VERSION="$TAG_VERSION"
  else
    VERSION="1.1.0"
  fi
fi
UNIVERSAL="${UNIVERSAL:-0}"

if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$ ]]; then
  echo "Invalid VERSION: $VERSION" >&2
  exit 1
fi

BUILD_ARGS=(-c "$CONFIG")
if [ "$UNIVERSAL" = "1" ]; then
  BUILD_ARGS+=(--arch arm64 --arch x86_64)
fi

echo "Building Cashflow ($CONFIG)..."
swift build "${BUILD_ARGS[@]}"

BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"
BIN_PATH="$BIN_DIR/Cashflow"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/Cashflow"

if [ -d "$ROOT_DIR/Sources/Cashflow/Resources/Logos" ]; then
  cp -R "$ROOT_DIR/Sources/Cashflow/Resources/Logos" "$RESOURCES_DIR/Logos"
fi

if [ -d "$BIN_DIR/Cashflow_Cashflow.bundle" ]; then
  cp -R "$BIN_DIR/Cashflow_Cashflow.bundle" "$RESOURCES_DIR/Cashflow_Cashflow.bundle"
fi

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleLocalizations</key>
  <array>
    <string>zh-Hans</string>
    <string>en</string>
  </array>
  <key>CFBundleExecutable</key>
  <string>Cashflow</string>
  <key>CFBundleIdentifier</key>
  <string>dev.cashflow.app</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Cashflow</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>10</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

echo "Ad-hoc signing $APP_DIR..."
codesign --force --deep --sign - "$APP_DIR"

echo "Done: $APP_DIR"
