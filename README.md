# flashraw_dart

Camera RAW decoding for Dart and Flutter, backed by the
[flashraw](https://github.com/ybouane/flashraw) Rust library: DNG, CR2, CR3, NEF, ARW,
RAF, RW2, ORF, PEF, X3F and more, developed to 8-bit sRGB with the camera orientation
applied.

```dart
import 'package:flashraw_dart/flashraw_dart.dart';

if (isRawImage(bytes)) {          // cheap header sniff
  final image = decodeRaw(bytes); // seconds for large sensors: use an isolate
  // image.width, image.height, image.rgba (RGBA, width * height * 4 bytes)
}
```

`rawExtensions` lists the file extensions for file pickers.

## Platforms

Android (arm64, arm, x64), iOS (device and simulator), macOS, Linux and Windows
(x64, arm64). The build hook downloads the prebuilt library for the target from
this repository's `native-v*` GitHub release and verifies its SHA-256 pin. On the
web `isRawImage` returns false and `decodeRaw` throws `UnsupportedError`.

Untrusted files are capped at 400 M samples (about 100 MP).

## Building the native library yourself

```sh
cd native && cargo build --release
```

and point the app at it in its `pubspec.yaml`:

```yaml
hooks:
  user_defines:
    flashraw_dart:
      local_library: path/to/native/target/release/libflashraw_dart.so
```

## Releasing native libraries

Bump `native/Cargo.toml`, push a `native-vX.Y.Z` tag, wait for the
`Native libraries` workflow to publish the release, then run
`tool/update_hashes.sh` and commit `hook/native_hashes.dart`.
