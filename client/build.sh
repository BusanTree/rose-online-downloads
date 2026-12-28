#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
: "${TARGET:=aarch64-apple-darwin}"
case "$TARGET" in aarch64-apple-darwin) ;; *) exit 2;; esac
export MACOSX_DEPLOYMENT_TARGET=12.0
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_DEBUG=0 CARGO_PROFILE_RELEASE_STRIP=symbols
export CARGO_TARGET_DIR="$ROOT/out/target"
export RUSTFLAGS="--cap-lints warn"
export CARGO_NET_RETRY=5
rustup toolchain install 1.85.1 --profile minimal --target "$TARGET" --no-self-update
export RUSTUP_TOOLCHAIN=1.85.1
mkdir -p out dist
# Fetch pinned, sparse source trees. Never fetch game releases, client-data or user files.
checkout() {
  local dest=$1 repo=$2 sha=$3
  shift 3
  if [ ! -d "out/$dest/.git" ]; then
    git init -q "out/$dest"
    git -C "out/$dest" remote add origin "https://github.com/$repo.git"
    git -C "out/$dest" config remote.origin.promisor true
    git -C "out/$dest" config remote.origin.partialclonefilter blob:none
  fi
  (
    cd "out/$dest"
    if [ ! -f .git/shallow ]; then git fetch --no-tags --depth=1 --filter=blob:none origin "$sha"; fi
    git sparse-checkout set --no-cone -- "$@"
    git checkout --detach --force "$sha"
    if [ "$dest" = client ]; then
      rm -f src/mac_app.rs src/app_icon.rs src/text_input/glyph_upload.rs src/localization/{mod.rs,ko.tsv,free_chat.rs,free_chat.tsv,platform_font.rs} src/systems/connection_recovery_system.rs src/text_input/{mod,composition,character_name,limited_text}.rs
    fi
    test "$(git rev-parse HEAD)" = "$sha"
    if [ "$dest" = client ]; then set -- common mac; else set -- "$dest"; fi
    for overlay in "$@"; do
      git apply -p1 --check "$ROOT/$overlay.patch"
      git apply -p1 "$ROOT/$overlay.patch"
    done
  )
}
checkout client shid0x/rose-offline-client b6430a24252ee258cbaac19c7fba01864b9f5505 '/Cargo.toml' '/Cargo.lock' '/LICENSE' '/src/' '!/src/fonts/'
checkout rose-offline shid0x/rose-offline f9804ae0d7f8fefc3018900430ee77faa0ce9dc6 '/Cargo.toml' '/LICENSE' '/rose-*/Cargo.toml' '/rose-offline-tools/*/Cargo.toml' '/rose-data*/src/' '/rose-network-*/src/' '/rose-game-*/src/' '/rose-file-readers/src/'
checkout egui exjam/egui cc52964889bf41d3268a553836515f7e17fc6e48 '/Cargo.toml' '/LICENSE-*' '/crates/' '/examples/*/Cargo.toml'
checkout winit exjam/winit 5c5519c5c192e1eb6eda5f3420d467131d3273bb '/Cargo.toml' '/LICENSE' '/build.rs' '/README.md' '/src/' '/wayland_protocols/' '/run-wasm/Cargo.toml' '/run-wasm/src/'
xcrun clang -arch arm64 -mmacosx-version-min=12.0 -fobjc-arc -fblocks -c RoseDock.m -o out/RoseDock.o
xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -O RoseUpdate.swift -o out/RoseUpdate
cd out/client
cargo rustc --release --locked --target "$TARGET" --bin rose-offline-client -- \
  -C "link-arg=$ROOT/out/RoseDock.o" -C link-arg=-framework -C link-arg=AppKit \
  -C link-arg=-framework -C link-arg=ImageIO -C link-arg=-framework -C link-arg=CoreGraphics \
  -C link-arg=-lobjc
cd "$ROOT"
APP=dist/RoseOnline.app/Contents
mkdir -p "$APP/MacOS" "$APP/Resources"
install -m 755 "$CARGO_TARGET_DIR/$TARGET/release/rose-offline-client" "$APP/MacOS/RoseOnline"
install -m 755 out/RoseUpdate "$APP/MacOS/RoseUpdate"
# Build a standard Finder/Dock icon from the project-owned Rose Garden mark.
ICONSET=out/RoseGarden.iconset
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  /usr/bin/sips -z "$size" "$size" RoseGarden.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  factor=$((size * 2))
  /usr/bin/sips -z "$factor" "$factor" RoseGarden.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns "$ICONSET" -o "$APP/Resources/RoseGarden.icns"
test -s "$APP/Resources/RoseGarden.icns"
cp Info.plist "$APP/Info.plist"
cp LICENSE* NOTICE* "$APP/Resources/"
