#!/bin/sh
# One-time local setup. Only the public certificate fingerprint is used by builds.
set -eu
name="KlickyHaptics Local Signing"
keychain="$HOME/Library/Keychains/login.keychain-db"
if /usr/bin/security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
  echo "Existing certificate found. Reusing it without creating another key."
  exit 0
fi

umask 077
temp=$(mktemp -d)
trap 'rm -f "$temp/key.pem" "$temp/cert.pem" "$temp/identity.pem"; rmdir "$temp"' EXIT
/usr/bin/openssl req -x509 -newkey rsa:3072 -nodes -sha256 -days 3650 \
  -subj "/CN=$name" -addext "basicConstraints=critical,CA:FALSE" \
  -addext "keyUsage=critical,digitalSignature" -addext "extendedKeyUsage=critical,codeSigning" \
  -keyout "$temp/key.pem" -out "$temp/cert.pem"
cat "$temp/key.pem" "$temp/cert.pem" > "$temp/identity.pem"
/usr/bin/security import "$temp/identity.pem" -k "$keychain" -f pemseq -x -T /usr/bin/codesign
