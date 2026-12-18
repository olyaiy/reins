#!/bin/sh
# Builds a release binary and installs it as ~/Applications/Reins.app, where
# Spotlight and Raycast find it. build/Reins.app links to it.
set -eu
cd "$(dirname "$0")/.."

# --dev builds an unoptimised, incremental build: a one-file change in app
# code rebuilds in 1-3 s instead of a whole-module release build's ~15 s.
# Restarts from the live reloader use it. Without it, an optimised release.
config=release
if [ "${1:-}" = "--dev" ]; then config=debug; fi

# Keep every symbol: a hot-reloaded UI looks up ReinsCore and PiKit in the app.
swift build -c "$config" --product Reins --disable-dead-strip
bin_dir=$(swift build -c "$config" --show-bin-path)
source_root=$(pwd)

# Assemble beside the live app, then swap it in at the end, so a running
# copy keeps its files until the new one is complete.
final="$HOME/Applications/Reins.app"
mkdir -p "$HOME/Applications" build
app="$HOME/Applications/.Reins.app.next"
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

# The live reloader compiles the UI against the exact modules this binary was
# linked with. Keep a copy inside the app: later builds rewrite .build, and a
# UI compiled against newer modules than the running app would crash it.
modules="$app/Contents/Resources/LiveModules"
mkdir -p "$modules"
for module in ReinsCore PiKit; do
    cp -R "$bin_dir/$module.swiftmodule" "$modules/"
done

# Where the live reloader finds the sources and those modules.
/usr/bin/sed -i '' "s|SOURCE_ROOT|$source_root|; s|BUILD_PRODUCTS|$final/Contents/Resources/LiveModules|" "$app/Contents/Info.plist"

# Both developer restarts and release builds must keep the same identity.
# A configured key must never silently fall back to ad-hoc signing.
identity_file="$HOME/Library/Application Support/Reins/signing-identity"
if [ -f "$identity_file" ]; then
    identity=$(cat "$identity_file")
    case "$identity" in
        *[!0-9a-fA-F]*|'') echo "error: Invalid Reins signing fingerprint" >&2; exit 1 ;;
    esac
    if [ "${#identity}" -ne 40 ]; then
        echo "error: Expected a 40-character signing fingerprint" >&2
        exit 1
    fi
    /usr/bin/codesign --force --sign "$identity" --timestamp=none "$app"
    /usr/bin/codesign --verify --strict -R "=identifier \"local.reins\" and certificate leaf = H\"$identity\"" "$app"
else
    # Preserve local builds on Macs that haven't set up a signing identity.
    /usr/bin/codesign --force --sign - "$app"
fi

old="$HOME/Applications/.Reins.app.old"
rm -rf "$old"
if [ -d "$final" ]; then mv "$final" "$old"; fi
mv "$app" "$final"
rm -rf "$old"

# The old location becomes a link, so scripts and restarts that open
# build/Reins.app still get this copy.
if [ -d build/Reins.app ] && [ ! -L build/Reins.app ]; then rm -rf build/Reins.app; fi
ln -sfn "$final" build/Reins.app

# Tell Launch Services now, so launchers list it without waiting for Spotlight.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$final" >/dev/null 2>&1 || true
echo "$final"
