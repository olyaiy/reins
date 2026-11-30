#!/bin/sh
# Builds a release binary and wraps it in build/Reins.app.
set -eu
cd "$(dirname "$0")/.."

# Keep every symbol: a hot-reloaded UI looks up ReinsCore and PiKit in the app.
swift build -c release --product Reins --disable-dead-strip
bin_dir=$(swift build -c release --show-bin-path)
source_root=$(pwd)

app=build/Reins.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$bin_dir/Reins" "$app/Contents/MacOS/Reins"

cat > "$app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Reins</string>
    <key>CFBundleIdentifier</key><string>local.reins</string>
    <key>CFBundleName</key><string>Reins</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>26.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>ReinsSourceRoot</key><string>SOURCE_ROOT</string>
    <key>ReinsBuildProducts</key><string>BUILD_PRODUCTS</string>
    <key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsInWebContent</key><true/><key>NSAllowsLocalNetworking</key><true/></dict>
</dict>
</plist>
EOF

# Where the live reloader finds the sources and the modules this build used.
/usr/bin/sed -i '' "s|SOURCE_ROOT|$source_root|; s|BUILD_PRODUCTS|$bin_dir|" "$app/Contents/Info.plist"

codesign --force --sign - "$app" >/dev/null 2>&1
echo "$app"
