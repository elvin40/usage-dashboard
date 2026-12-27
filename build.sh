#!/bin/sh
set -e
cd "$(dirname "$0")"
A="Usage Dashboard.app/Contents"
mkdir -p "$A/MacOS" "$A/Resources"
cp AppIcon.icns usage "$A/Resources/"
rm -rf "$A/Resources/tools"; cp -Rp tools "$A/Resources/"
cat > "$A/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.usage-dashboard</string>
<key>CFBundleName</key><string>Usage Dashboard</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleExecutable</key><string>Usage</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSMultipleInstancesProhibited</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos15.0" -parse-as-library Main.swift -o "$A/MacOS/Usage"
codesign -f -s - "Usage Dashboard.app"
