#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
mkdir -p .build/cache
swiftc -module-cache-path "$PWD/.build/cache" Sources/Catalog.swift Tests/Tests.swift -o .build/tests
.build/tests
plutil -lint Resources/Info.plist Resources/Release.entitlements
