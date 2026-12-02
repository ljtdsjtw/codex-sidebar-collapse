#!/bin/sh
set -eu
cd "$(dirname "$0")"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
name="Codex Sidebar Collapse.app"
app="$stage/$name"
arch="$(uname -m)"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
archive="codex-sidebar-collapse-v$version-macos-$arch.zip"

mkdir -p "$app/Contents/MacOS" build
cp -X Info.plist "$app/Contents/Info.plist"
xcrun swiftc -O -target "$arch-apple-macosx15.0" Sources/Collapse.swift -o "$app/Contents/MacOS/CollapseProjects"
codesign --force --sign - "$app"

# Package outside synced folders so Finder metadata cannot enter the archive.
(cd "$stage" && /usr/bin/zip -Xqr "$archive" "$name")
/usr/bin/unzip -q "$stage/$archive" -d "$stage/verify"
codesign --verify --strict "$stage/verify/$name"
mv -f "$stage/$archive" "build/$archive"
printf 'Built %s\n' "build/$archive"
