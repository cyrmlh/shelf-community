#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
app=".build/Shelf Community.app"
bin="$app/Contents/MacOS/ShelfCommunity"
mkdir -p .build/cache "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/"
cp Resources/Shelf.icns "$app/Contents/Resources/"
archs="$(uname -m)"
if [[ "${1:-}" == universal ]]; then archs="arm64 x86_64"; fi
files=()
for arch in $archs; do
  swiftc -swift-version 5 -target "$arch-apple-macos14.0" -module-cache-path "$PWD/.build/cache" \
    -Osize -whole-module-optimization -file-prefix-map "$PWD"=. Sources/*.swift -o ".build/Shelf-$arch"
  files+=(".build/Shelf-$arch")
done
lipo -create "${files[@]}" -output "$bin"
strip -x "$bin"
sign="${SIGN_IDENTITY:--}"
args=()
if [[ "$sign" != "-" ]]; then
  [[ "$sign" == "Developer ID Application: "* ]] || exit 2
  args+=(--timestamp)
fi
codesign --force --options runtime --sign "$sign" ${args[@]+"${args[@]}"} --entitlements Resources/Release.entitlements "$app"
codesign --verify --deep --strict --verbose=2 "$app"
lipo -archs "$bin"
