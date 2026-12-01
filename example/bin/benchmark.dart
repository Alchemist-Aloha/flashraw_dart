// ignore_for_file: avoid_print

import 'dart:io';

import 'package:flashraw_benchmark/decoders.dart';

/// dart run bin/benchmark.dart [samples dir] [runs]
///
/// Times each decoder on every file (median of `runs`, after one warm-up).
void main(List<String> args) {
  final dir = Directory(args.firstOrNull ?? 'samples');
  final runs = args.length > 1 ? int.parse(args[1]) : 3;
  final files = dir.listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) {
    stderr.writeln('No files in ${dir.path}: run tool/download_samples.sh');
    exit(1);
  }

  print(
    '${'file'.padRight(52)} ${'MP'.padLeft(5)}'
    '${Decoder.values.map((d) => d.label.padLeft(16)).join()}  speedup',
  );
  for (final file in files) {
    final bytes = file.readAsBytesSync();
    final cells = <String>[];
    final medians = <double>[];
    var megapixels = '';
    for (final decoder in Decoder.values) {
      try {
        final times = <double>[];
        for (var i = 0; i <= runs; i++) {
          final render = decoder.render(bytes);
          if (i > 0) times.add(render.time.inMicroseconds / 1000);
          megapixels = (render.width * render.height / 1e6).toStringAsFixed(1);
        }
        times.sort();
        medians.add(times[times.length ~/ 2]);
        cells.add('${medians.last.toStringAsFixed(0)} ms'.padLeft(16));
      } on Object catch (e) {
        medians.add(double.nan);
        cells.add('failed'.padLeft(16));
        stderr.writeln('${decoder.label} ${file.path}: $e');
      }
    }
    final speedup = medians[1] / medians[0];
    print(
      '${file.uri.pathSegments.last.padRight(52)} ${megapixels.padLeft(5)}'
      '${cells.join()}  ${speedup.isNaN ? '-' : '${speedup.toStringAsFixed(1)}x'}',
    );
  }
}
