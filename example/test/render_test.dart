import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flashraw_benchmark/decoders.dart';
import 'package:flashraw_benchmark/main.dart';
import 'package:flutter_test/flutter_test.dart';

// Uploads real renders through the viewer's path; needs tool/download_samples.sh.
void main() {
  final sample = File('samples/Sony__DSC0009.ARW');
  final bytes = sample.existsSync() ? sample.readAsBytesSync() : null;

  testWidgets('float32 upload shows the same picture as 8-bit', (t) async {
    await t.runAsync(() async {
      Future<List<int>> pixels(bool float) async {
        final render = Decoder.flashraw.render(bytes!, float: float);
        expect(render.float, float);
        final image = await toImage(render);
        expect(image.width, 2048);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        return data!.buffer.asUint8List();
      }

      final u8 = await pixels(false);
      final f32 = await pixels(true);
      expect(f32.length, u8.length);
      var maxDiff = 0;
      for (var i = 0; i < u8.length; i += 101) {
        maxDiff = max(maxDiff, (u8[i] - f32[i]).abs());
      }
      expect(maxDiff, lessThanOrEqualTo(3)); // downscale + 8-bit rounding
      expect(f32.any((v) => v != 0 && v != 255), isTrue);
    });
  }, skip: bytes == null);
}
