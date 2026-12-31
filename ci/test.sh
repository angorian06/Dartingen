#!/bin/bash
set -euo pipefail
mkdir -p build
python3 ci/preflight.py
xcrun --sdk macosx swiftc -sdk "$(xcrun --sdk macosx --show-sdk-path)" Rules.swift Tests/main.swift -o build/rules
./build/rules
