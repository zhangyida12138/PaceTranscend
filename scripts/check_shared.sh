#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
temp=$(mktemp -d)
trap 'rm -f "$temp/store-check"; rmdir "$temp"' EXIT
cache="${TMPDIR:-/tmp}/pace-swift-module-cache"
swiftc -module-cache-path "$cache" Shared/Core/*.swift scripts/StoreRegression.swift -o "$temp/store-check"
"$temp/store-check"
swiftc -typecheck -module-cache-path "$cache" Shared/Core/*.swift Shared/Health/{CultivationSyncCoordinator,CultivationUserFacingMessage,HealthKit*}.swift Shared/Features/Adventure/*.swift Shared/Features/Tribulation/*.swift Shared/UI/{CultivationChrome,MountainJourneyView,RealmAppearance,RealmSealIconView,CultivationHomeSections,CultivationEntranceCeremony,DualToneProgressView,TribulationOutcomeOverlay,CultivationTribulationOverlay}.swift Shared/Weather/*.swift PaceTranscend/PracticeViews.swift
python3 scripts/check_assets.py
