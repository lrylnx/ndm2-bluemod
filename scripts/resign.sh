#!/bin/bash
set -euo pipefail
APP="${1:?用法: resign.sh /path/to/App.app}"
IDENTITY=1DDCB3B175991894FC207A24F0B13D5C41F502B6
BUNDLE_ID=com.NeatDownloadManager
REQ="identifier \"$BUNDLE_ID\" and certificate leaf = H\"$IDENTITY\""
security find-identity -v -p codesigning | /usr/bin/grep -q "$IDENTITY" || { echo '固定签名身份缺失，停止交付。' >&2; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Contents/Info.plist")" == "$BUNDLE_ID" ]] || { echo 'Bundle ID 不符，停止签名。' >&2; exit 1; }
while IFS= read -r -d '' lib; do
  codesign --force --timestamp=none --sign "$IDENTITY" "$lib"
done < <(find "$APP/Contents/Frameworks" -type f -name '*.dylib' -print0)
for ext in "$APP/Contents/PlugIns/"*.appex; do
  [[ -e "$ext" ]] || continue
  codesign --force --timestamp=none --sign "$IDENTITY" "$ext"
done
codesign --force --timestamp=none --sign "$IDENTITY" --requirements "=designated => $REQ" "$APP"
codesign --verify --deep --strict "$APP"
codesign --verify --strict -R="$REQ" "$APP"
codesign -d -r- "$APP" 2>&1
echo SIGN_OK
