import 'dart:io';
import 'dart:isolate';
import 'dart:math';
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
    expect(() => decodeRawFloat(jpeg), throwsFormatException);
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

  test('results survive the isolate that decoded them', () async {
    final image = await Isolate.run(
      () => decodeRawFloat(File(sample!).readAsBytesSync()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(image.rgba.every((v) => v >= 0 && v <= 1), isTrue);
    final rgba8 = await Isolate.run(
      () => decodeRaw(File(sample!).readAsBytesSync()).rgba,
    );
    expect(rgba8.sublist(0).length, rgba8.length);
  }, skip: sample == null ? 'FLASHRAW_SAMPLE not set' : false);

  test('develops a RAW file to float RGBA matching the 8-bit render', () {
    final bytes = File(sample!).readAsBytesSync();
    final image = decodeRaw(bytes);
    final float = decodeRawFloat(bytes);
    expect((float.width, float.height), (image.width, image.height));
    expect(float.rgba.length, image.width * image.height * 4);
    var maxDiff = 0.0;
    var fractional = false;
    for (var i = 0; i < float.rgba.length; i += 997) {
      final v = float.rgba[i];
      expect(v, inInclusiveRange(0, 1));
      maxDiff = max(maxDiff, (v * 255 - image.rgba[i]).abs());
      fractional |= (v * 255 - (v * 255).round()).abs() > 1e-3;
    }
    expect(maxDiff, lessThanOrEqualTo(2)); // same render, finer steps
    expect(fractional, isTrue); // more than 8 bits of precision
  }, skip: sample == null ? 'FLASHRAW_SAMPLE not set' : false);
}
