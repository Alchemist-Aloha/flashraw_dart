import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flashraw_benchmark/main.dart' as app;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Drives the viewer on a desktop device and saves what it draws:
///
///   RAW_SAMPLES=$PWD/samples SHOTS=/tmp/shots \
///     flutter test integration_test -d linux
///
/// Each state is saved twice: Flutter's own frame (`*.frame.png`) and, on
/// Hyprland, a grim capture of the window as composited (`*.screen.png`).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final shots = Directory(Platform.environment['SHOTS'] ?? 'build/shots')
    ..createSync(recursive: true);

  Future<void> waitForRenders(WidgetTester t) async {
    for (var i = 0; i < 600; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await t.pump();
      if (find.text('Decoding…').evaluate().isEmpty) break;
    }
    // Both columns must show a timing caption, not an error.
    expect(find.textContaining(' ms, '), findsNWidgets(2));
  }

  Future<void> capture(WidgetTester t, String name) async {
    await t.pump(const Duration(milliseconds: 500));
    final view = t.binding.renderViews.first;
    final frame = await t.runAsync(
      () => (view.debugLayer! as OffsetLayer).toImage(Offset.zero & view.size),
    );
    final png = await t.runAsync(
      () => frame!.toByteData(format: ui.ImageByteFormat.png),
    );
    File('${shots.path}/$name.frame.png')
        .writeAsBytesSync(png!.buffer.asUint8List());
    // The compositor's view, when hyprctl can say where the window is.
    await t.runAsync(() async {
      final clients = await Process.run('hyprctl', ['clients', '-j']);
      if (clients.exitCode != 0) return;
      for (final c in jsonDecode(clients.stdout as String) as List) {
        if (c['pid'] != pid) continue;
        final [x, y] = c['at'] as List;
        final [w, h] = c['size'] as List;
        await Process.run('grim', [
          '-g',
          '$x,$y ${w}x$h',
          '${shots.path}/$name.screen.png',
        ]);
      }
    });
  }

  testWidgets('renders samples in 8-bit and float32', (t) async {
    app.main();
    await t.pumpAndSettle();
    for (final name in [
      'Sony__DSC0009.ARW',
      'Apple_IMG_1361.DNG',
      'Fujifilm_AFXT2720.RAF',
    ]) {
      await t.tap(find.text(name));
      await waitForRenders(t);
      await capture(t, '${name.split('.').first}.u8');
    }
    await t.tap(find.text('flashraw float32'));
    await waitForRenders(t);
    expect(find.textContaining('(float32)'), findsOneWidget);
    await capture(t, 'Fujifilm_AFXT2720.f32');
    await t.tap(find.text('Sony__DSC0009.ARW'));
    await waitForRenders(t);
    await capture(t, 'Sony__DSC0009.f32');
  });
}
