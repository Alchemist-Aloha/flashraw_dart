import 'dart:typed_data';

/// A developed RAW photo: 8-bit sRGB RGBA with the camera orientation applied.
final class RawImage {
  const RawImage(this.width, this.height, this.rgba);

  final int width, height;

  /// `width * height * 4` bytes, row-major RGBA.
  final Uint8List rgba;
}

/// A developed RAW photo as 32-bit float sRGB RGBA in `[0, 1]`, orientation
/// applied (Flutter's `PixelFormat.rgbaFloat32` layout).
final class RawFloatImage {
  const RawFloatImage(this.width, this.height, this.rgba);

  final int width, height;

  /// `width * height * 4` floats, row-major RGBA.
  final Float32List rgba;
}

/// File extensions of the camera RAW formats flashraw decodes, lowercase and
/// without the dot (for file pickers).
const rawExtensions = [
  'dng', 'cr2', 'cr3', 'nef', 'nrw', 'arw', 'srf', 'sr2', 'raf', 'rw2', //
  'orf', 'pef', 'x3f', 'srw', '3fr', 'fff', 'iiq', 'mos', 'mef', 'mrw',
  'kdc', 'erf', 'raw',
];
