#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "$0")" && pwd)"
app="$project_dir/Memory Lens.app"
intermediates="$(mktemp -d "${TMPDIR:-/tmp}/memory-lens-build.XXXXXXXX")"
trap 'rm -rf "$intermediates"' EXIT

staged_app="$intermediates/Memory Lens.app"
mkdir -p "$staged_app/Contents/MacOS" "$staged_app/Contents/Resources"
cp "$project_dir/Assets/AppIcon.icns" "$staged_app/Contents/Resources/"
/usr/bin/swiftc -O -target arm64-apple-macosx13.0 \
  -module-cache-path "$intermediates/module-cache" \
  "$project_dir"/Sources/*.swift -o "$staged_app/Contents/MacOS/MemoryLens"
cp "$project_dir/Info.plist" "$staged_app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$staged_app"
mkdir -p "$app/Contents/MacOS"
cp -R "$staged_app/Contents/." "$app/Contents/"
/usr/bin/codesign --verify --strict "$app"
printf '%s\n' "$app"
