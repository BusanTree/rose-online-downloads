#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
: "${TARGET:=aarch64-apple-darwin}"
case "$TARGET" in
  aarch64-apple-darwin) arch=arm64 ;;
  x86_64-apple-darwin) arch=x86_64 ;;
  *) exit 2 ;;
esac
APP=dist/RoseOnline.app
BIN="$APP/Contents/MacOS/RoseOnline"
ZIP="dist/RoseOnline-macOS-$arch.zip"
plutil -lint "$APP/Contents/Info.plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")" = 0.2.1
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")" = 3
file "$BIN" | grep -F 'Mach-O 64-bit executable'
lipo "$BIN" -verify_arch "$arch"
otool -L "$BIN"
if otool -L "$BIN" | tail -n +2 | awk '{print $1}' | grep -Ev '^(/System/Library/|/usr/lib/)' ; then
  echo 'Unexpected non-system runtime dependency' >&2; exit 1
fi
if find "$APP" -type l | grep -q .; then echo 'Unexpected symlink' >&2; exit 1; fi
find "$APP" -type f | while IFS= read -r file; do
  case "$file" in
    "$BIN"|"$APP/Contents/Info.plist"|"$APP/Contents/Resources/"LICENSE*.txt|"$APP/Contents/Resources/NOTICE.txt"|"$APP/Contents/_CodeSignature/CodeResources") ;;
    *) echo "Unexpected app file: $file" >&2; exit 1 ;;
  esac
done
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict --verbose=2 "$APP"
if [ "$(uname -m)" = "$arch" ]; then
  "$BIN" --version | grep -Fx "RoseOnline 0.2.1 ${TARGET}"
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
codesign --verify --strict --verbose=2 "$roundtrip/RoseOnline.app"
# The source archive contains only this kit. Include it alongside every binary.
mkdir -p "$roundtrip/RoseOnline-source"
cp common.patch mac.patch rose-offline.patch egui.patch build.sh package.sh Info.plist LICENSE*.txt NOTICE.txt README.md client.toml.example "$roundtrip/RoseOnline-source/"
ditto -c -k --norsrc --keepParent "$roundtrip/RoseOnline-source" dist/RoseOnline-source.zip
(cd dist && shasum -a 256 "RoseOnline-macOS-$arch.zip" RoseOnline-source.zip | tee SHA256SUMS.txt)
