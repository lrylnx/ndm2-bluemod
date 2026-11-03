#!/bin/bash
# Run against a backup/staging copy while NDM is stopped; install at the fixed path after validation.
set -euo pipefail
APP="${1:?用法: build_categories.sh /path/to/staging/NeatDownloadManager.app}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
IDENTITY=1DDCB3B175991894FC207A24F0B13D5C41F502B6
security find-identity -v -p codesigning | /usr/bin/grep -q "$IDENTITY" || { echo '固定签名身份缺失，停止构建。' >&2; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Contents/Info.plist")" == com.NeatDownloadManager ]]
clang -arch arm64 -arch x86_64 -dynamiclib -fobjc-arc -framework AppKit \
  -install_name @executable_path/../Frameworks/ndm_categories.dylib \
  -o "$APP/Contents/Frameworks/ndm_categories.dylib" "$SCRIPT_DIR/ndm_categories.m"
if ! otool -L "$APP/Contents/MacOS/NeatDownloadManager" | /usr/bin/grep -q '/ndm_categories.dylib'; then
  python3 "$SCRIPT_DIR/patch_inject_dylib.py" "$APP/Contents/MacOS/NeatDownloadManager" @executable_path/../Frameworks/ndm_categories.dylib
fi
bash "$SCRIPT_DIR/resign.sh" "$APP"
