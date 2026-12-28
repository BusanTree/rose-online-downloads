#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
: "${TARGET:=aarch64-apple-darwin}"
case "$TARGET" in
  aarch64-apple-darwin) arch=arm64 ;;
  *) exit 2 ;;
esac
APP=dist/RoseOnline.app
BIN="$APP/Contents/MacOS/RoseOnline"
HELPER="$APP/Contents/MacOS/RoseUpdate"
ZIP="dist/RoseOnline-macOS-$arch.zip"
plutil -lint "$APP/Contents/Info.plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$APP/Contents/Info.plist")" = RoseGarden.icns
test -s "$APP/Contents/Resources/RoseGarden.icns"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")" = 0.2.2
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")" = 4
file "$BIN" | grep -F 'Mach-O 64-bit executable'
lipo "$BIN" -verify_arch "$arch"
lipo "$HELPER" -verify_arch "$arch"
for binary in "$BIN" "$HELPER"; do
  deps=$(otool -L "$binary")
  printf '%s\n' "$deps"
  if printf '%s\n' "$deps" | tail -n +2 | grep -vE '^[[:space:]]+(/usr/lib/|/System/Library/)'; then
    echo "Unexpected non-system runtime dependency in $binary" >&2
    exit 1
  fi
done
if find "$APP" -type l | grep -q .; then echo 'Unexpected symlink' >&2; exit 1; fi
find "$APP" -type f | while IFS= read -r file; do
  case "$file" in
    "$HELPER"|"$BIN"|"$APP/Contents/Info.plist"|"$APP/Contents/Resources/"LICENSE*.txt|"$APP/Contents/Resources/NOTICE.txt"|"$APP/Contents/Resources/THIRD-PARTY-LICENSES.txt"|"$APP/Contents/Resources/SOURCE.txt"|"$APP/Contents/Resources/RoseGarden.icns"|"$APP/Contents/_CodeSignature/CodeResources") ;;
    *) echo "Unexpected app file: $file" >&2; exit 1 ;;
  esac
done
codesign --force --sign - --timestamp=none "$HELPER"
codesign --verify --strict "$HELPER"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict --verbose=2 "$APP"
if [ "$(uname -m)" = "$arch" ]; then
  "$HELPER" --self-test
  "$BIN" --version | grep -Fx "RoseOnline 0.2.2 ${TARGET}"
  "$BIN" --mac-smoke-test
  if ! "$BIN" --mac-metal-probe; then echo 'Metal unavailable on this runner; no rendering claim.'; fi
else
  echo "Cross-target $arch: checked architecture and signature, NOT executed."
fi
ditto -c -k --norsrc --keepParent "$APP" "$ZIP"
roundtrip=$(mktemp -d)
trap 'rm -rf "$roundtrip"' EXIT
ditto -x -k "$ZIP" "$roundtrip"
test -x "$roundtrip/RoseOnline.app/Contents/MacOS/RoseOnline"
test -x "$roundtrip/RoseOnline.app/Contents/MacOS/RoseUpdate"
test -s "$roundtrip/RoseOnline.app/Contents/Resources/RoseGarden.icns"
codesign --verify --strict "$roundtrip/RoseOnline.app/Contents/MacOS/RoseUpdate"
codesign --verify --strict --verbose=2 "$roundtrip/RoseOnline.app"
# The source archive contains only this kit. Include it alongside every binary.
mkdir -p "$roundtrip/RoseOnline-source"
cp common.patch mac.patch rose-offline.patch egui.patch winit.patch RoseDock.m RoseUpdate.swift RoseGarden.png build.sh package.sh Info.plist LICENSE*.txt NOTICE.txt README.md client.toml.example "$roundtrip/RoseOnline-source/"
ditto -c -k --norsrc --keepParent "$roundtrip/RoseOnline-source" dist/RoseOnline-source.zip
printf 'ZIP bytes: '; stat -f %z "$ZIP"
SEALED="$roundtrip/RoseOnline.app/Contents/MacOS/RoseOnline"
cmp "$BIN" "$SEALED"
cmp "$HELPER" "$roundtrip/RoseOnline.app/Contents/MacOS/RoseUpdate"
printf 'EXE bytes: '; stat -f %z "$SEALED"
shasum -a 256 "$SEALED"
(cd dist && shasum -a 256 "RoseOnline-macOS-$arch.zip" RoseOnline-source.zip | tee SHA256SUMS.txt)
