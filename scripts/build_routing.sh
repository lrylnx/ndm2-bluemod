#!/bin/bash
set -euo pipefail
APP="${1:?用法: build_routing.sh /path/to/staging/NeatDownloadManager.app}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
IDENTITY=1DDCB3B175991894FC207A24F0B13D5C41F502B6
security find-identity -v -p codesigning | /usr/bin/grep -q "$IDENTITY" || { echo '固定签名身份缺失，停止构建。' >&2; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Contents/Info.plist")" == com.NeatDownloadManager ]]
python3 "$SCRIPT_DIR/verify_routing_target.py" "$APP/Contents/MacOS/NeatDownloadManager"
clang -arch arm64 -arch x86_64 -O1 -dynamiclib -fobjc-arc -framework AppKit \
  -install_name @executable_path/../Frameworks/ndm_routing.dylib \
  -o "$APP/Contents/Frameworks/ndm_routing.dylib" "$SCRIPT_DIR/ndm_routing.m"
cp "$SCRIPT_DIR/../config/folder-rules.json" "$APP/Contents/Resources/ndm_folder_rules.json"
if ! otool -L "$APP/Contents/MacOS/NeatDownloadManager" | /usr/bin/grep -q '/ndm_routing.dylib'; then
  python3 "$SCRIPT_DIR/patch_inject_dylib.py" "$APP/Contents/MacOS/NeatDownloadManager" @executable_path/../Frameworks/ndm_routing.dylib
fi
bash "$SCRIPT_DIR/resign.sh" "$APP"
