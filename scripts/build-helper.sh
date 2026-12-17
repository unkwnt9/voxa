#!/usr/bin/env bash
# Compiles the macOS native helper (global key listener + paste/copy/enter).
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Skipping macOS helper build (not on Darwin)"
  exit 0
fi
mkdir -p bin
swiftc -O -framework Cocoa -framework ApplicationServices helper/main.swift -o bin/voxa-keys
chmod +x bin/voxa-keys
echo "Built bin/voxa-keys"
