#!/bin/bash
# Builds "Claude Usage.app" into ~/Applications and starts it.
# Needs Apple's command-line tools: xcode-select --install
set -e
cd "$(dirname "$0")"

APP="$HOME/Applications/Claude Usage.app"
VERSION="$(tr -d '[:space:]' < VERSION)"
pkill -x ClaudeUsage 2>/dev/null || true
mkdir -p "$APP/Contents/MacOS"

echo "Compiling Claude Usage $VERSION…"
swiftc -O -o "$APP/Contents/MacOS/ClaudeUsage" claude-usage.swift

cat > "$APP/Contents/Info.plist" <<EOF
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
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
EOF

codesign --force --sign - "$APP" >/dev/null 2>&1 || true
open "$APP"
echo "Done: $APP ($VERSION) is running. Look for ✳ in the menu bar."
