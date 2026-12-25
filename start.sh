#!/bin/bash
# Builds tiktokeditor and runs it at http://localhost:7077
set -e
cd "$(dirname "$0")"
# Building takes a while, so it is skipped when nothing changed since the last one.
built=build/.web-built
if [ ! -e "$built" ] || [ ! -e build/web/index.html ] ||
  [ -n "$(find lib web pubspec.yaml pubspec.lock -newer "$built" | head -1)" ]; then
  mkdir -p build
  rm -f "$built"
  # Marked from before the build, so a change made during it is not missed.
  touch build/.web-started
  flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
  mv build/.web-started "$built"
fi
exec dart run bin/server.dart
