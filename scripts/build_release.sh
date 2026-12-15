#!/usr/bin/env bash
# Release build with Dart code obfuscation.
#
#   ./scripts/build_release.sh          → APK   (build/app/outputs/flutter-apk/app-release.apk)
#   ./scripts/build_release.sh bundle   → AAB   (Play Store)
#
# Symbol files go to symbols/<version>/ – KEEP THEM (not in git): they're needed to read
# crash stack traces:  flutter symbolize -i <stack.txt> -d symbols/<version>/app.android-arm.symbols
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -f android/key.properties ]; then
  echo "android/key.properties is missing – can't sign the release build." >&2
  exit 1
fi

version=$(grep '^version:' pubspec.yaml | awk '{print $2}')
symbols="symbols/$version"
mkdir -p "$symbols"

target="${1:-apk}"
case "$target" in
  apk)    flutter build apk --release --obfuscate --split-debug-info="$symbols" ;;
  bundle) flutter build appbundle --release --obfuscate --split-debug-info="$symbols" ;;
  *) echo "usage: $0 [apk|bundle]" >&2; exit 1 ;;
esac

echo "Done. Debug symbols saved in $symbols – back them up."
