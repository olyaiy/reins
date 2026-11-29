#!/bin/sh
# Builds a release binary and wraps it in build/Harness.app.
set -eu
cd "$(dirname "$0")/.."

swift build -c release --product Harness
bin_dir=$(swift build -c release --show-bin-path)

app=build/Harness.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$bin_dir/Harness" "$app/Contents/MacOS/Harness"

cat > "$app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Harness</string>
    <key>CFBundleIdentifier</key><string>local.harness</string>
    <key>CFBundleName</key><string>Harness</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>26.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsInWebContent</key><true/><key>NSAllowsLocalNetworking</key><true/></dict>
</dict>
</plist>
EOF

codesign --force --sign - "$app" >/dev/null 2>&1
echo "$app"
