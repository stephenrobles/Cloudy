#!/bin/zsh
# Builds the probe twice: a plain tool (no sandbox) and a sandboxed app that is only allowed into
# folders it is handed, exactly like a Mac App Store app after the person picks a folder.
#
#   Prototype/build.sh
#   Prototype/build/cloudy-probe test "$HOME/Library/Mobile Documents/com~apple~CloudDocs"
#   open -a Prototype/build/CloudyProbe.app "$HOME/Library/Mobile Documents/com~apple~CloudDocs"
#   log show --last 10m --predicate 'subsystem == "fm.beard.CloudyProbe"' --style compact
set -euo pipefail
cd "$(dirname "$0")"
OUT="build"
rm -rf "$OUT"; mkdir -p "$OUT"

swiftc -O -swift-version 5 probe.swift -o "$OUT/cloudy-probe"

APP="$OUT/CloudyProbe.app"
mkdir -p "$APP/Contents/MacOS"
swiftc -O -swift-version 5 probe.swift -o "$APP/Contents/MacOS/CloudyProbe"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key><string>fm.beard.CloudyProbe</string>
	<key>CFBundleName</key><string>CloudyProbe</string>
	<key>CFBundleExecutable</key><string>CloudyProbe</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>1.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>LSUIElement</key><true/>
	<key>CFBundleDocumentTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeName</key><string>Folder</string>
			<key>CFBundleTypeRole</key><string>Editor</string>
			<key>LSHandlerRank</key><string>None</string>
			<key>LSItemContentTypes</key><array><string>public.folder</string></array>
		</dict>
	</array>
</dict>
</plist>
PLIST
cat > "$OUT/probe.entitlements" <<'ENT'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>com.apple.security.app-sandbox</key><true/>
	<key>com.apple.security.files.user-selected.read-write</key><true/>
	<key>com.apple.security.files.bookmarks.app-scope</key><true/>
</dict>
</plist>
ENT
codesign --force --sign - --entitlements "$OUT/probe.entitlements" "$APP"
codesign -d --entitlements - "$APP" 2>/dev/null | grep -c app-sandbox >/dev/null && echo "built: $OUT/cloudy-probe and $APP (sandboxed)"
