#!/bin/sh
# Pass two builds with different contents, in update order.
set -eu
old=${1:?first app required}
new=${2:?updated app required}

for app in "$old" "$new"; do
  codesign --verify "$app"
done
requirement=$(codesign -d -r- "$old" 2>&1 | sed -n 's/^designated => //p')
case "$requirement" in
  *identifier*anchor*|*identifier*certificate*|*anchor*identifier*|*certificate*identifier*) ;;
  *) echo "Expected a certificate-bound application identity" >&2; exit 1 ;;
esac
hash() {
  codesign -dvvv "$1" 2>&1 | sed -n 's/^CDHash=//p'
}
if [ "$(hash "$old")" = "$(hash "$new")" ]; then
  echo "Use two distinct builds" >&2
  exit 1
fi
codesign --verify -R="$requirement" "$new"
echo "Updated build matches the original signing requirement"
