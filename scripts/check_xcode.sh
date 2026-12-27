#!/bin/bash
# Compile for both device SDKs without signing, deploying or changing xcode-select.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && -x /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if ! xcrun --find xcodebuild >/dev/null 2>&1 || ! xcrun --sdk watchos --show-sdk-path; then
    echo "需要完整 Xcode 和 watchOS SDK。可通过 DEVELOPER_DIR 指定 Xcode。" >&2
    exit 1
fi
xcodebuild -version
swift test
for config in Debug Release; do
    for platform in watchOS iOS; do
        scheme=PaceTranscend
        if [[ "$platform" == watchOS ]]; then scheme="PaceTranscend Watch App"; fi
        xcodebuild -project PaceTranscend.xcodeproj -scheme "$scheme" -configuration "$config" \
            -destination "generic/platform=$platform" -derivedDataPath "$PWD/.build/xcode/$platform" \
            CODE_SIGNING_ALLOWED=NO build
    done
done
