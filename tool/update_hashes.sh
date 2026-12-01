#!/usr/bin/env bash
# Pin the checksums of a published native release into lib/src/native_hashes.dart.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/^version = "\(.*\)"/\1/p' native/Cargo.toml | head -1)
sums=$(gh release download "native-v$version" -R Alchemist-Aloha/flashraw_dart -p SHA256SUMS -O -)
{
  echo "// Generated from the SHA256SUMS of the native-v\$nativeVersion GitHub release"
  echo "// by tool/update_hashes.sh. Do not edit by hand."
  echo
  echo "const nativeVersion = '$version';"
  echo
  echo "const nativeHashes = <String, String>{"
  # Asset names are <target>_<library file>; targets never contain a dot.
  echo "$sums" | sed -E "s/^([0-9a-f]{64}) +\\*?([a-z0-9]+_[a-z0-9]+(_sim)?)_[a-z_]*\\.(so|dylib|dll)$/  '\\2': '\\1',/"
  echo "};"
} > lib/src/native_hashes.dart
dart format lib/src/native_hashes.dart
