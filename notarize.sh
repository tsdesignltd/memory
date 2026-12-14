#!/bin/bash
set -euo pipefail

if [[ $# -ne 2 || -z "$1" || -z "$2" ]]; then
  printf 'Usage: bash notarize.sh "Developer ID Application: …" "notarytool keychain profile"\n' >&2
  exit 2
fi

signing_identity="$1"
notary_profile="$2"
identities="$(/usr/bin/security find-identity -v -p codesigning)"
if [[ "$identities" != *'"Developer ID Application: '* ]]; then
  printf 'No valid Developer ID Application signing identity is available in the keychain.\n' >&2
  exit 1
fi

project_dir="$(cd "$(dirname "$0")" && pwd)"
app="$project_dir/Memory Lens.app"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
archive="$project_dir/Memory-Lens-$version-universal-notarized.zip"
if [[ -e "$archive" ]]; then
  printf 'Archive already exists: %s\n' "$archive" >&2
  exit 1
fi

stage="$(mktemp -d "${TMPDIR:-/tmp}/memory-lens-notarize.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT

signed_app="$stage/Memory Lens.app"
/usr/bin/ditto --norsrc --noextattr "$app" "$signed_app"
/usr/bin/lipo "$signed_app/Contents/MacOS/MemoryLens" -verify_arch arm64 x86_64
/usr/bin/codesign --force --sign "$signing_identity" --timestamp --options runtime "$signed_app"
/usr/bin/codesign --verify --strict --all-architectures \
  -R 'anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$signed_app"

/usr/bin/ditto -c -k --keepParent "$signed_app" "$stage/submission.zip"
response="$stage/notarization.plist"
/usr/bin/xcrun notarytool submit "$stage/submission.zip" --keychain-profile "$notary_profile" \
  --wait --output-format plist > "$response"
/usr/bin/plutil -p "$response"
status="$(/usr/libexec/PlistBuddy -c 'Print :status' "$response")"
if [[ "$status" != Accepted ]]; then
  submission_id="$(/usr/libexec/PlistBuddy -c 'Print :id' "$response")"
  /usr/bin/xcrun notarytool log "$submission_id" --keychain-profile "$notary_profile" >&2
  exit 1
fi

/usr/bin/xcrun stapler staple "$signed_app"
/usr/bin/ditto -c -k --keepParent "$signed_app" "$stage/distribution.zip"
/usr/bin/ditto -x -k "$stage/distribution.zip" "$stage/verification"
verified_app="$stage/verification/Memory Lens.app"
/usr/bin/codesign --verify --strict --all-architectures "$verified_app"
/usr/bin/xcrun stapler validate "$verified_app"
/usr/sbin/spctl --assess --type execute --verbose=2 "$verified_app"
/bin/mv "$stage/distribution.zip" "$archive"
printf '%s\n' "$archive"
