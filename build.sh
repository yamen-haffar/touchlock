#!/bin/bash
# Builds TouchLock.app into ~/Applications and launches it.
set -euo pipefail
cd "$(dirname "$0")"
APP="$HOME/Applications/TouchLock.app"

pkill -x TouchLock 2>/dev/null || true
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

swiftc -O -o "$APP/Contents/MacOS/TouchLock" TouchLock.swift

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>TouchLock</string>
  <key>CFBundleIdentifier</key><string>com.yamenhaffar.touchlock</string>
  <key>CFBundleExecutable</key><string>TouchLock</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"
open "$APP"
echo "Built and launched $APP"
