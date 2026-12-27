#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
output=$(mktemp "${TMPDIR:-/tmp}/ncode-rates.XXXXXX")
trap 'rm -f "$output"' EXIT
xcrun --sdk macosx clang -arch x86_64 -mmacosx-version-min=10.13 -fobjc-arc -Wall -Werror=unguarded-availability-new -ISources/UI Sources/UI/NCodeRateBadge.m Tests/RateBadge/RateBadgeTests.m -framework Cocoa -o "$output"
"$output"
