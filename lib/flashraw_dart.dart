/// Camera RAW (DNG, CR2, CR3, NEF, ARW, RAF, ...) decoding through the
/// flashraw Rust library. Native platforms only; on the web [isRawImage] is
/// always false.
library;

export 'src/raw_decoder_stub.dart' if (dart.library.ffi) 'src/raw_decoder.dart';
