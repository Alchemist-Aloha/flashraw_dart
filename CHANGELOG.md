## 0.4.0

- Native libraries 0.4.0 update FlashRAW to 0.7.0 while keeping bilinear
  demosaicing. DNGs with required lens corrections now apply them automatically;
  decoding fails if a required DNG operation cannot be applied.

## 0.3.0

- `decodeRawFloat`: the same render as `decodeRaw` as 32-bit float RGBA in
  `[0, 1]` with 16-bit precision, for Flutter's `PixelFormat.rgbaFloat32`.
- Fix: images returned from a background isolate (`Isolate.run`) pointed at
  freed memory and crashed when read. Pixels are now plain Dart typed data.
- Native libraries 0.2.0 (the decode entry point takes an output format).
- Example: benchmark against `flutter_libraw` and a side-by-side Flutter viewer
  with a float32 toggle.

## 0.1.0

- Initial release: `isRawImage` and `decodeRaw` over flashraw 0.5.3, with prebuilt
  libraries for Android, iOS, macOS, Linux and Windows.
