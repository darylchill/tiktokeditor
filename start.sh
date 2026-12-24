#!/bin/bash
# Builds tiktokeditor and runs it at http://localhost:7077
set -e
cd "$(dirname "$0")"
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
exec dart run bin/server.dart
