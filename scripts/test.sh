#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
mkdir -p .build/cache
swiftc -target "$(uname -m)-apple-macos14.0" -module-cache-path "$PWD/.build/cache" Sources/Catalog.swift Sources/Library.swift Tests/Tests.swift -o .build/tests
.build/tests
plutil -lint Resources/Info.plist Resources/Release.entitlements
