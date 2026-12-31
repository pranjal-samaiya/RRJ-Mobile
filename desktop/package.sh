#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
out="$HOME/Applications/RRJ Showroom.app"
ditto desktop/runtime/Electron.app "$out"
dir="$out/Contents/Resources/app"
mkdir -p "$dir"
cp desktop/main.cjs "$dir/"
echo '{"name":"rrj-showroom","main":"main.cjs","version":"0.1.0"}' > "$dir/package.json"
ditto build/web "$dir/web"
plutil -replace CFBundleIdentifier -string in.rrj.showroom "$out/Contents/Info.plist"
plutil -replace CFBundleName -string 'RRJ Showroom' "$out/Contents/Info.plist"
xattr -cr "$out"
codesign --force --sign - "$out"
