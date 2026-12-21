#!/bin/bash
cd "$(dirname "$0")" || exit 1
xcrun --find swiftc >/dev/null 2>&1 || { xcode-select --install; echo "Finish installing the tools, then run this again."; exit 1; }
APP=DayReceipt.app
mkdir -p $APP/Contents/MacOS
swiftc -swift-version 5 -target "$(uname -m)-apple-macos13.0" main.swift -o $APP/Contents/MacOS/DayReceipt || exit 1
cat > $APP/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>DayReceipt</string>
<key>CFBundleIdentifier</key><string>local.dayreceipt</string>
<key>CFBundleName</key><string>DayReceipt</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force -s - $APP
open $APP
