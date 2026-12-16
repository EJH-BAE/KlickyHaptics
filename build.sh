#!/bin/sh
set -eu
cd "$(dirname "$0")"
version=1.2.0
identity=${KLICKY_SIGNING_IDENTITY:-}
if [ -z "$identity" ]; then
  identity=$(/usr/bin/security find-certificate -Z -c "KlickyHaptics Local Signing" \
    "$HOME/Library/Keychains/login.keychain-db" | awk '/^SHA-1 hash:/ {print $3}')
fi
if [ -z "$identity" ] || [ "$identity" = "-" ]; then
  echo "Run sh setup-signing.sh once or set KLICKY_SIGNING_IDENTITY to a signing certificate." >&2
  exit 1
fi
stage=$(mktemp -d)
app="$stage/KlickyHaptics.app"
bundle="$app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources"
cp ThirdPartyNotices.txt "$bundle/Resources/"
icons="$stage/KlickyHaptics.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
  double=$((size * 2))
  sips -z "$size" "$size" AppIcon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
  sips -z "$double" "$double" AppIcon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil --convert icns --output "$bundle/Resources/KlickyHaptics.icns" "$icons"
cat > "$bundle/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>KlickyHaptics</string>
<key>CFBundleIdentifier</key><string>io.github.ejh-bae.KlickyHaptics</string>
<key>CFBundleName</key><string>KlickyHaptics</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>3</string>
<key>CFBundleIconFile</key><string>KlickyHaptics.icns</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
swiftc -O -target arm64-apple-macosx14.0 Sources/*.swift -o "$bundle/MacOS/KlickyHaptics"
codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"
if [ -d KlickyHaptics.app ]; then
  requirement=$(codesign -d -r- KlickyHaptics.app 2>&1 | sed -n 's/^designated => //p')
  if [ -z "$requirement" ] || ! codesign --verify -R="$requirement" "$app"; then
    echo "Signing identity changed. Build separately to avoid replacing the installed app." >&2
    exit 1
  fi
fi
ditto --norsrc --noextattr "$app" KlickyHaptics.app
ditto -c -k --norsrc --noextattr --keepParent "$app" "KlickyHaptics-arm64.zip"
if xattr KlickyHaptics.app | grep -qx com.apple.FinderInfo; then
  xattr -d com.apple.FinderInfo KlickyHaptics.app
fi
codesign --verify KlickyHaptics.app

# Package the exact signed bundle from the updater ZIP for manual installation.
installer="$stage/installer"
ditto -x -k KlickyHaptics-arm64.zip "$installer"
ln -s /Applications "$installer/Applications"
cp "$installer/KlickyHaptics.app/Contents/Resources/KlickyHaptics.icns" "$installer/.VolumeIcon.icns"
SetFile -a C "$installer"
image="$stage/KlickyHaptics-arm64.dmg"
if diskutil image create from --help >/dev/null 2>&1; then
  diskutil image create from --volumeName KlickyHaptics --format UDZO "$installer" "$image"
else
  hdiutil create -volname KlickyHaptics -srcfolder "$installer" -format UDZO "$image"
fi
sh Tests/dmg.sh "$image" "$installer/KlickyHaptics.app"
mv "$image" KlickyHaptics-arm64.dmg
