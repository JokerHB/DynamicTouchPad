#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcrun swiftc -module-cache-path .build/cache Sources/{Gesture,Playback,Trackpad,LoginItem}.swift Tests/main.swift -o .build/tests
.build/tests
