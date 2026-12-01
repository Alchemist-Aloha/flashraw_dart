import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'decoders.dart';

/// Shows each sample rendered by both decoders side by side, with timings.
/// Samples come from `samples/` (tool/download_samples.sh) or the
/// RAW_SAMPLES environment variable.
void main() => runApp(
  const MaterialApp(title: 'flashraw benchmark', home: BenchmarkPage()),
);

class BenchmarkPage extends StatefulWidget {
  const BenchmarkPage({super.key});

  @override
  State<BenchmarkPage> createState() => _BenchmarkPageState();
}

typedef _Shown = ({ui.Image? image, String caption});

class _BenchmarkPageState extends State<BenchmarkPage> {
  final _files =
      Directory(Platform.environment['RAW_SAMPLES'] ?? 'samples')
          .listSync()
          .whereType<File>()
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  File? _selected;
  bool _float = false;
  Map<Decoder, _Shown> _shown = {};

  Future<void> _open(File file) async {
    setState(() {
      _selected = file;
      _shown = {};
    });
    // One decoder at a time, so they do not compete for cores.
    final float = _float;
    for (final decoder in Decoder.values) {
      _Shown shown;
      try {
        final render = await _renderInIsolate(decoder, file.path, float);
        shown = (
          image: await toImage(render),
          caption:
              '${decoder.label}${render.float ? ' (float32)' : ''}: '
              '${render.time.inMilliseconds} ms, '
              '${render.width}×${render.height}',
        );
      } on Object catch (e) {
        shown = (image: null, caption: '${decoder.label}: $e');
      }
      if (!mounted || _selected != file || _float != float) return;
      setState(() => _shown = {..._shown, decoder: shown});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Row(
      children: [
        SizedBox(
          width: 320,
          child: _files.isEmpty
              ? const Center(
                  child: Text('No samples: run tool/download_samples.sh'),
                )
              : ListView(
                  children: [
                    SwitchListTile(
                      title: const Text('flashraw float32'),
                      subtitle: const Text('16-bit precision, rgbaFloat32'),
                      value: _float,
                      onChanged: (value) {
                        setState(() => _float = value);
                        if (_selected case final file?) _open(file);
                      },
                    ),
                    const Divider(height: 1),
                    for (final file in _files)
                      ListTile(
                        dense: true,
                        selected: file == _selected,
                        title: Text(file.uri.pathSegments.last),
                        onTap: () => _open(file),
                      ),
                  ],
                ),
        ),
        const VerticalDivider(width: 1),
        for (final decoder in Decoder.values)
          Expanded(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    _shown[decoder]?.caption ??
                        (_selected == null ? decoder.label : 'Decoding…'),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: switch (_shown[decoder]?.image) {
                    final image? => RawImage(image: image, fit: BoxFit.contain),
                    _ => const SizedBox.expand(),
                  },
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Top level so the isolate closure captures only its arguments: a closure in
/// a State method shares a context with ones that capture `this`.
Future<Render> _renderInIsolate(Decoder decoder, String path, bool float) =>
    Isolate.run(
      () => decoder.render(File(path).readAsBytesSync(), float: float),
    );

/// Uploads the render downscaled to at most 2048 px wide.
Future<ui.Image> toImage(Render render) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(render.rgba);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: render.width,
    height: render.height,
    pixelFormat: render.float
        ? ui.PixelFormat.rgbaFloat32
        : ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec(
    targetWidth: render.width > 2048 ? 2048 : null,
  );
  return (await codec.getNextFrame()).image;
}
