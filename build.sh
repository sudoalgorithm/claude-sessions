#!/bin/sh
# Builds ClaudeSessions.app next to this script.
set -eu
cd "$(dirname "$0")"
swift build -c release
app="ClaudeSessions.app/Contents"
mkdir -p "$app/MacOS"
cp "$(swift build -c release --show-bin-path)/ClaudeSessions" "$app/MacOS/"
cat > "$app/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ClaudeSessions</string>
<key>CFBundleIdentifier</key><string>local.claude-sessions</string>
<key>CFBundleName</key><string>Claude Sessions</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
EOF
codesign --force --sign - ClaudeSessions.app
echo "Built $PWD/ClaudeSessions.app"
