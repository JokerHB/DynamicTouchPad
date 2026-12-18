#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcrun swiftc -module-cache-path .build/cache Sources/{Gesture,Playback,PlayerShortcuts,Trackpad,Levels,Dimming,Settings,LoginItem,Update,About}.swift Tests/main.swift -o .build/tests
.build/tests
