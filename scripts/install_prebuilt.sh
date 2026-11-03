#!/bin/bash
# Install into an offline staging copy, then sign as the final mutation.
set -euo pipefail
APP="${1:?用法: install_prebuilt.sh /path/to/staging/App.app /path/to/unpacked/package}"
PACKAGE="${2:?请指定包含 lib/ 和 config/ 的编译补丁包目录}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
IDENTITY=1DDCB3B175991894FC207A24F0B13D5C41F502B6
security find-identity -v -p codesigning | /usr/bin/grep -q "$IDENTITY" || { echo '固定签名身份缺失，停止安装。' >&2; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$APP/Contents/Info.plist")" == com.NeatDownloadManager ]]
python3 "$SCRIPT_DIR/verify_routing_target.py" "$APP/Contents/MacOS/NeatDownloadManager"
for name in ndm_theme ndm_confirm ndm_statusicon ndm_categories ndm_routing; do
  [[ -f "$PACKAGE/lib/$name.dylib" ]] || { echo "缺少编译产物: $name" >&2; exit 1; }
  codesign --verify --strict "$PACKAGE/lib/$name.dylib"
done
[[ -f "$PACKAGE/config/folder-rules.json" ]]
for name in ndm_theme ndm_confirm ndm_statusicon ndm_categories ndm_routing; do
  cp "$PACKAGE/lib/$name.dylib" "$APP/Contents/Frameworks/$name.dylib"
  if ! otool -L "$APP/Contents/MacOS/NeatDownloadManager" | /usr/bin/grep -q "/$name.dylib"; then
    python3 "$SCRIPT_DIR/patch_inject_dylib.py" "$APP/Contents/MacOS/NeatDownloadManager" "@executable_path/../Frameworks/$name.dylib"
  fi
done
cp "$PACKAGE/config/folder-rules.json" "$APP/Contents/Resources/ndm_folder_rules.json"
bash "$SCRIPT_DIR/resign.sh" "$APP"
