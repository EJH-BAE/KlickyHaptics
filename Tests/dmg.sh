#!/bin/sh
# Verify the disk image against the signed app used for the ZIP.
set -eu
image=${1:?disk image required}
original=${2:?original app required}
hdiutil verify -quiet "$image"
mount=$(mktemp -d)
if ! hdiutil attach -quiet -readonly -noautoopen -mountpoint "$mount" "$image"; then
  rmdir "$mount"
  exit 1
fi
cleanup() {
  hdiutil detach -quiet "$mount"
  if [ -d "$mount" ]; then rmdir "$mount"; fi
}
trap cleanup EXIT
test "$(readlink "$mount/Applications")" = /Applications
app="$mount/KlickyHaptics.app"
codesign --verify --strict "$app"
diff -qr "$original/Contents" "$app/Contents"
echo "DMG checksum, Applications link, app contents and signature verified"
