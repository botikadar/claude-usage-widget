#!/bin/bash
# Builds "Claude Usage.app".
#   ./build.sh            build for this Mac, install into ~/Applications and start it
#   ./build.sh --package  build a universal app (Apple silicon + Intel, macOS 13+) and zip it
#                         into dist/ for a GitHub release; nothing is installed
# Needs Apple's command-line tools: xcode-select --install
set -e
cd "$(dirname "$0")"

VERSION="$(tr -d '[:space:]' < VERSION)"

# write_bundle <app path> <minimum macOS>: Info.plist and ad hoc signature
write_bundle() {
  cat > "$1/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>ClaudeUsage</string>
  <key>CFBundleIdentifier</key><string>local.claude-usage</string>
  <key>CFBundleName</key><string>Claude Usage</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>$2</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
EOF
  codesign --force --sign - "$1" >/dev/null 2>&1 || true
}

if [ "$1" = "--package" ]; then
  APP="dist/Claude Usage.app"
  ZIP="dist/ClaudeUsage-$VERSION-macOS.zip"
  rm -rf dist
  mkdir -p "$APP/Contents/MacOS" dist/build

  echo "Compiling Claude Usage $VERSION for Apple silicon and Intel…"
  for arch in arm64 x86_64; do
    swiftc -O -target "$arch-apple-macos13" -o "dist/build/ClaudeUsage-$arch" claude-usage.swift
  done
  lipo -create -output "$APP/Contents/MacOS/ClaudeUsage" dist/build/ClaudeUsage-arm64 dist/build/ClaudeUsage-x86_64
  rm -rf dist/build
  write_bundle "$APP" 13.0

  ditto -c -k --norsrc --noextattr --keepParent "$APP" "$ZIP"
  shasum -a 256 "$ZIP" | awk '{print $1}' > "$ZIP.sha256"
  echo "Done: $ZIP"
  echo "SHA-256: $(cat "$ZIP.sha256")"
  exit 0
fi

APP="$HOME/Applications/Claude Usage.app"
pkill -x ClaudeUsage 2>/dev/null || true
mkdir -p "$APP/Contents/MacOS"

echo "Compiling Claude Usage $VERSION…"
swiftc -O -o "$APP/Contents/MacOS/ClaudeUsage" claude-usage.swift
write_bundle "$APP" 12.0

open "$APP"
echo "Done: $APP ($VERSION) is running. Look for ✳ in the menu bar."
