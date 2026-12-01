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
/// background isolate. Throws [FormatException] for unreadable or unsupported
/// files.
RawImage decodeRaw(Uint8List bytes) {
  if (bytes.isEmpty) throw const FormatException('Empty RAW file');
  const errorLength = 512;
  // Copy to native memory: a leaf call over the Dart heap would block GC for
  // the whole isolate group while the (slow) decode runs.
  final input = malloc<Uint8>(bytes.length);
  final out = malloc<_Image>();
  final error = malloc<Uint8>(errorLength);
  try {
    input.asTypedList(bytes.length).setAll(0, bytes);
    if (_decode(input, bytes.length, out, error, errorLength) != 0) {
      throw FormatException(error.cast<Utf8>().toDartString());
    }
    final image = out.ref;
    return RawImage(
      image.width,
      image.height,
      image.rgba.asTypedList(
        image.width * image.height * 4,
        finalizer: _freeAddress.cast(),
      ),
    );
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
  Int32 Function(Pointer<Uint8>, Size, Pointer<_Image>, Pointer<Uint8>, Size)
>(symbol: 'flashraw_dart_decode')
external int _decode(
  Pointer<Uint8> data,
  int length,
  Pointer<_Image> out,
  Pointer<Uint8> error,
  int errorLength,
);

@Native<Void Function(Pointer<Uint8>)>(symbol: 'flashraw_dart_free')
external void _free(Pointer<Uint8> rgba);

final _freeAddress =
    Native.addressOf<NativeFunction<Void Function(Pointer<Uint8>)>>(_free);
