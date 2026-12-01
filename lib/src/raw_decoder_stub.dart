import 'dart:typed_data';

import 'raw_image.dart';

export 'raw_image.dart';

/// Always false: RAW decoding needs `dart:ffi`, which the web does not have.
bool isRawImage(Uint8List bytes) => false;

/// Unsupported on the web.
RawImage decodeRaw(Uint8List bytes) =>
    throw UnsupportedError('RAW decoding is not available on this platform.');

/// Unsupported on the web.
RawFloatImage decodeRawFloat(Uint8List bytes) =>
    throw UnsupportedError('RAW decoding is not available on this platform.');
