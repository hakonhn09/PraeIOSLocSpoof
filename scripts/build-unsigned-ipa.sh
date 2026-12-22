#!/usr/bin/env bash
set -euo pipefail

# Builds the unsigned Locus IPA locally. Needs macOS, Xcode 27 (or the newest
# Xcode with the iOS 27 SDK), and XcodeGen.
#
#   brew install xcodegen
#   bash scripts/build-unsigned-ipa.sh
#
# The resulting file is written to dist/PraeSpoof-2.0.0-unsigned.ipa.

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen is missing. Run: brew install xcodegen" >&2
  exit 1
fi

mkdir -p Vendor/idevice
if [ ! -s Vendor/idevice/libidevice_ffi.a ]; then
  curl -L --fail --retry 3 -o Vendor/idevice/libidevice_ffi.a \
    https://raw.githubusercontent.com/ChrisMack32/Locus/bd0c1c39509ddc76ffe2c295624df903132b556f/Vendor/idevice/libidevice_ffi.a
fi
test -s Vendor/idevice/libidevice_ffi.a

rm -rf build dist
xcodegen generate

xcodebuild archive \
  -project PraeSpoof.xcodeproj \
  -scheme PraeSpoof \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/PraeSpoof.xcarchive \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY=""

APP="build/PraeSpoof.xcarchive/Products/Applications/PraeSpoof.app"
test -d "$APP"
test -d "$APP/PlugIns/LocusTunnel.appex"

mkdir -p dist/Payload
ditto "$APP" "dist/Payload/PraeSpoof.app"
(cd dist && ditto -c -k --norsrc --keepParent Payload ../PraeSpoof-2.0.0-unsigned.ipa)

ls -lh dist/PraeSpoof-2.0.0-unsigned.ipa
shasum -a 256 dist/PraeSpoof-2.0.0-unsigned.ipa
