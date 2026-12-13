#!/bin/sh
set -eu
cd "$(dirname "$0")"
version=1.0.0
stage=$(mktemp -d)
app="$stage/KlickyHaptics.app"
bundle="$app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources"
cp ThirdPartyNotices.txt "$bundle/Resources/"
cat > "$bundle/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>KlickyHaptics</string>
<key>CFBundleIdentifier</key><string>io.github.ejh-bae.KlickyHaptics</string>
<key>CFBundleName</key><string>KlickyHaptics</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
swiftc -O -target arm64-apple-macosx14.0 Sources/*.swift -o "$bundle/MacOS/KlickyHaptics"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto --norsrc --noextattr "$app" KlickyHaptics.app
ditto -c -k --norsrc --noextattr --keepParent "$app" "KlickyHaptics-v$version-arm64.zip"
if xattr KlickyHaptics.app | grep -qx com.apple.FinderInfo; then
  xattr -d com.apple.FinderInfo KlickyHaptics.app
fi
codesign --verify KlickyHaptics.app
