@DefaultAsset('package:flashraw_dart/src/raw_decoder.dart')
library;

import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'raw_image.dart';

export 'raw_image.dart';

/// Whether [bytes] look like a camera RAW file flashraw can decode.
///
/// Reads only the header, so it is cheap enough for the UI isolate.
bool isRawImage(Uint8List bytes) => _supports(bytes.address, bytes.length);

/// Develops a camera RAW file to 8-bit sRGB RGBA with flashraw.
///
/// Decoding takes up to a few seconds for large sensors; call it from a
/// background isolate (the result is plain Dart data, so `Isolate.run` hands
/// it back without copying). Throws [FormatException] for unreadable or
/// unsupported files.
RawImage decodeRaw(Uint8List bytes) {
  final (width, height, pixels) = _decodeTo(bytes, 0);
  try {
    final native = pixels.asTypedList(width * height * 4);
    return RawImage(width, height, Uint8List.fromList(native));
  } finally {
    _free(pixels);
  }
}

/// Develops a camera RAW file like [decodeRaw], as 32-bit float sRGB RGBA in
/// `[0, 1]` with 16-bit precision, ready for Flutter's
/// `PixelFormat.rgbaFloat32`.
///
/// Uses four times the memory of [decodeRaw] (16 bytes per pixel).
RawFloatImage decodeRawFloat(Uint8List bytes) {
  final (width, height, pixels) = _decodeTo(bytes, 1);
  try {
    final native = pixels.cast<Float>().asTypedList(width * height * 4);
    return RawFloatImage(width, height, Float32List.fromList(native));
  } finally {
    _free(pixels);
  }
}

/// Decodes to native `format` pixels the caller must free with [_free]. They
/// are copied to the Dart heap rather than handed out with a finalizer: an
/// isolate's native finalizers run when it exits, so a finalizer-backed list
/// returned from `Isolate.run` would point at freed memory.
(int, int, Pointer<Uint8>) _decodeTo(Uint8List bytes, int format) {
  if (bytes.isEmpty) throw const FormatException('Empty RAW file');
  const errorLength = 512;
  // Copy to native memory: a leaf call over the Dart heap would block GC for
  // the whole isolate group while the (slow) decode runs.
  final input = malloc<Uint8>(bytes.length);
  final out = malloc<_Image>();
  final error = malloc<Uint8>(errorLength);
  try {
    input.asTypedList(bytes.length).setAll(0, bytes);
    if (_decode(input, bytes.length, format, out, error, errorLength) != 0) {
      throw FormatException(error.cast<Utf8>().toDartString());
    }
    return (out.ref.width, out.ref.height, out.ref.rgba);
  } finally {
    malloc
      ..free(input)
      ..free(out)
      ..free(error);
  }
}

final class _Image extends Struct {
  @Uint32()
  external int width;
  @Uint32()
  external int height;
  external Pointer<Uint8> rgba;
}

@Native<Bool Function(Pointer<Uint8>, Size)>(
  symbol: 'flashraw_dart_supports',
  isLeaf: true,
)
external bool _supports(Pointer<Uint8> data, int length);

@Native<
  Int32 Function(
    Pointer<Uint8>,
    Size,
    Uint32,
    Pointer<_Image>,
    Pointer<Uint8>,
    Size,
  )
>(symbol: 'flashraw_dart_decode')
external int _decode(
  Pointer<Uint8> data,
  int length,
  int format,
  Pointer<_Image> out,
  Pointer<Uint8> error,
  int errorLength,
);

@Native<Void Function(Pointer<Uint8>)>(symbol: 'flashraw_dart_free')
external void _free(Pointer<Uint8> rgba);
