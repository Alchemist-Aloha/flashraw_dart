import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flashraw_dart/flashraw_dart.dart' as flashraw;
import 'package:flutter_libraw/flutter_libraw.dart';

/// An RGBA render, plus how long the decode took. [float] renders hold
/// 32-bit float samples (`PixelFormat.rgbaFloat32`) in [rgba]'s bytes.
typedef Render = ({
  int width,
  int height,
  Uint8List rgba,
  bool float,
  Duration time,
});

enum Decoder {
  flashraw('flashraw_dart'),
  libraw('flutter_libraw');

  const Decoder(this.label);
  final String label;

  /// Decodes [bytes] to RGBA and times it (file I/O excluded). [float] asks
  /// flashraw for its float32 output; LibRaw always renders 8 bit.
  Render render(Uint8List bytes, {bool float = false}) {
    final watch = Stopwatch()..start();
    final (w, h, rgba) = switch (this) {
      flashraw when float => _flashrawFloat(bytes),
      flashraw => _flashraw(bytes),
      libraw => _libraw(bytes),
    };
    final isFloat = float && this == flashraw;
    return (
      width: w,
      height: h,
      rgba: rgba,
      float: isFloat,
      time: watch.elapsed,
    );
  }
}

(int, int, Uint8List) _flashraw(Uint8List bytes) {
  final image = flashraw.decodeRaw(bytes);
  return (image.width, image.height, image.rgba);
}

(int, int, Uint8List) _flashrawFloat(Uint8List bytes) {
  final image = flashraw.decodeRawFloat(bytes);
  return (image.width, image.height, image.rgba.buffer.asUint8List());
}

/// flutter_libraw ships LibRaw 0.21.2 next to its bindings but leaves loading
/// to the app. Looked up in order: LIBRAW_PATH (must be 0.21.x: the bindings
/// mirror that version's struct layout), the app bundle's `lib/` (the Linux
/// build copies it there), then the package itself (`dart run`).
final _lib = FlutterLibRawBindings(DynamicLibrary.open(_librawPath()));

String _librawPath() {
  if (Platform.environment['LIBRAW_PATH'] case final path?) return path;
  final name = determineLibraryName();
  final bundled = File.fromUri(
    File(Platform.resolvedExecutable).parent.uri.resolve('lib/$name'),
  );
  if (bundled.existsSync()) return bundled.path;
  final package = Isolate.resolvePackageUriSync(
    Uri.parse('package:flutter_libraw/flutter_libraw.dart'),
  );
  if (package == null) {
    throw StateError("Set LIBRAW_PATH to flutter_libraw's libraw/$name");
  }
  return package.resolve('../libraw/$name').toFilePath();
}

/// LibRaw's standard pipeline (AHD demosaic, sRGB, 8 bit, auto-bright) with
/// the as-shot white balance, i.e. `dcraw_emu -w`.
(int, int, Uint8List) _libraw(Uint8List bytes) {
  final raw = _lib.libraw_init(0);
  if (raw == nullptr) throw StateError('libraw_init failed');
  final input = malloc<Uint8>(bytes.length);
  final error = calloc<Int>();
  try {
    input.asTypedList(bytes.length).setAll(0, bytes);
    raw.ref.params.use_camera_wb = 1;
    _check(_lib.libraw_open_buffer(raw, input.cast(), bytes.length));
    _check(_lib.libraw_unpack(raw));
    _check(_lib.libraw_dcraw_process(raw));
    final image = _lib.libraw_dcraw_make_mem_image(raw, error);
    _check(error.value);
    try {
      final ref = image.ref;
      // `data` follows five 16/32-bit header fields: 16 bytes in.
      final rgb = Pointer<Uint8>.fromAddress(image.address + 16)
          .asTypedList(ref.data_size);
      final pixels = ref.width * ref.height;
      final rgba = Uint8List(pixels * 4);
      for (var i = 0, j = 0; i < pixels * 3; i += 3, j += 4) {
        rgba[j] = rgb[i];
        rgba[j + 1] = rgb[i + 1];
        rgba[j + 2] = rgb[i + 2];
        rgba[j + 3] = 255;
      }
      return (ref.width, ref.height, rgba);
    } finally {
      _lib.libraw_dcraw_clear_mem(image);
    }
  } finally {
    _lib.libraw_close(raw);
    malloc.free(input);
    calloc.free(error);
  }
}

void _check(int code) {
  if (code != 0) {
    throw FormatException(
      _lib.libraw_strerror(code).cast<Utf8>().toDartString(),
    );
  }
}
