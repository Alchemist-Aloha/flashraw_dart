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

`decodeRawFloat` develops the same image as 32-bit float RGBA in `[0, 1]` with
16-bit precision (no 8-bit banding), for Flutter's `PixelFormat.rgbaFloat32`:

```dart
final image = decodeRawFloat(bytes);   // image.rgba is a Float32List
ui.decodeImageFromPixels(image.rgba.buffer.asUint8List(), image.width,
    image.height, ui.PixelFormat.rgbaFloat32, onDone);
```

It takes 16 bytes per pixel (about 400 MB for 24 MP) and roughly twice as long
as `decodeRaw`; downscale before display. The extra precision reaches the screen
on Apple devices with wide gamut enabled (`FLTEnableWideGamut`); elsewhere it is
mainly useful for further processing.

`rawExtensions` lists the file extensions for file pickers.

## Platforms

Android (arm64, arm, x64), iOS (device and simulator), macOS, Linux and Windows
(x64, arm64). The build hook downloads the prebuilt library for the target from
this repository's `native-v*` GitHub release and verifies its SHA-256 pin. On the
web `isRawImage` returns false and `decodeRaw` throws `UnsupportedError`.

Untrusted files are capped at 400 M samples (about 100 MP).

## Performance

Decode time from file bytes to RGBA in memory, against
[flutter_libraw](https://pub.dev/packages/flutter_libraw) 0.0.2 (LibRaw 0.21.2,
OpenMP, run as `dcraw_emu -w`). Linux x64, 20 threads, median of 3 runs, one
[CC0 sample](https://raw.pixls.us) per camera:

| Camera | MP | flashraw_dart | flutter_libraw | Speedup |
|---|---:|---:|---:|---:|
| Apple iPhone 12 Pro (DNG) | 12.2 | 47 ms | 634 ms | 13.4× |
| Canon EOS 5D Mark IV (CR2) | 30.4 | 79 ms | 1051 ms | 13.3× |
| Canon EOS R5 (CR3, C-RAW) | 44.7 | 153 ms | 860 ms | 5.6× |
| Fujifilm X-T3 (RAF) | 26.0 | 66 ms | 1933 ms | 29.2× |
| Leica M10 (DNG) | 23.9 | 63 ms | 812 ms | 13.0× |
| Nikon D850 (NEF) | 45.7 | 100 ms | 1333 ms | 13.4× |
| Olympus E-M1 Mark II (ORF) | 20.5 | 122 ms | 807 ms | 6.6× |
| Panasonic G9 (RW2, high-res) | 81.1 | 161 ms | 1402 ms | 8.7× |
| Pentax K-1 (PEF) | 36.4 | 85 ms | 1113 ms | 13.1× |
| Samsung NX1 (SRW) | 28.2 | 170 ms | 810 ms | 4.8× |
| Sony A7 III (ARW) | 24.2 | 43 ms | 563 ms | 13.2× |

Both produce the same geometry and orientation; flashraw's default tone curve is
brighter. The [example](example) runs this benchmark (`dart run bin/benchmark.dart`)
and shows both renders side by side in a Flutter app.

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
`tool/update_hashes.sh` and commit `lib/src/native_hashes.dart`.
