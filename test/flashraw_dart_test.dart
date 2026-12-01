import 'dart:io';
import 'dart:typed_data';

import 'package:flashraw_dart/flashraw_dart.dart';
import 'package:test/test.dart';

void main() {
  test('rejects non-RAW bytes', () {
    final jpeg = Uint8List.fromList([
      0xff,
      0xd8,
      0xff,
      0xe0,
      ...List.filled(60, 0),
    ]);
    expect(isRawImage(jpeg), isFalse);
    expect(() => decodeRaw(jpeg), throwsFormatException);
    expect(() => decodeRaw(Uint8List(0)), throwsFormatException);
  });

  // Set FLASHRAW_SAMPLE to a RAW file to exercise a real decode.
  final sample = Platform.environment['FLASHRAW_SAMPLE'];
  test('develops a RAW file to RGBA', () {
    final bytes = File(sample!).readAsBytesSync();
    expect(isRawImage(bytes), isTrue);
    final image = decodeRaw(bytes);
    expect(image.width, greaterThan(0));
    expect(image.height, greaterThan(0));
    expect(image.rgba.length, image.width * image.height * 4);
    expect(image.rgba.any((v) => v != 0 && v != 255), isTrue);
  }, skip: sample == null ? 'FLASHRAW_SAMPLE not set' : false);
}
