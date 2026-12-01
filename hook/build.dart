import 'dart:io';
import 'dart:typed_data';

import 'package:code_assets/code_assets.dart';
import 'package:crypto/crypto.dart';
import 'package:hooks/hooks.dart';

import 'package:flashraw_dart/src/native_hashes.dart';

/// Bundles the flashraw_dart native library: the CI-built release binary for
/// the target (SHA-256 pinned in lib/src/native_hashes.dart), or a locally
/// built one named by the `local_library` user-define in the app's pubspec:
///
/// ```yaml
/// hooks:
///   user_defines:
///     flashraw_dart:
///       local_library: path/to/libflashraw_dart.so
/// ```
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final code = input.config.code;
    final os = code.targetOS;
    final simulator =
        os == OS.iOS && code.iOS.targetSdk == IOSSdk.iPhoneSimulator;
    final target =
        '${os.name}_${code.targetArchitecture.name}${simulator ? '_sim' : ''}';
    final fileName = os.dylibFileName('flashraw_dart');

    final Uri library;
    if (input.userDefines.path('local_library') case final local?) {
      library = local;
      output.dependencies.add(local);
    } else {
      final hash = nativeHashes[target];
      if (hash == null) {
        throw UnsupportedError(
          'flashraw_dart has no prebuilt library for $target. Build native/ '
          'with cargo and set the flashraw_dart local_library user-define.',
        );
      }
      final asset = '${target}_$fileName';
      // Keep the real file name: Apple builds name the framework after it.
      library = input.outputDirectoryShared.resolve(
        '$nativeVersion/$target/$fileName',
      );
      await _fetch(
        Uri.https(
          'github.com',
          '/Alchemist-Aloha/flashraw_dart/releases/download/'
              'native-v$nativeVersion/$asset',
        ),
        File.fromUri(library),
        hash,
      );
    }
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: 'src/raw_decoder.dart',
        linkMode: DynamicLoadingBundled(),
        file: library,
      ),
    );
  });
}

Future<void> _fetch(Uri url, File file, String sha256Hex) async {
  if (file.existsSync() && _matches(file.readAsBytesSync(), sha256Hex)) return;
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }
    final bytes = await response.fold<BytesBuilder>(
      BytesBuilder(copy: false),
      (b, chunk) => b..add(chunk),
    );
    final data = bytes.takeBytes();
    // The library is loaded into the app process: never accept unpinned bytes.
    if (!_matches(data, sha256Hex)) {
      throw StateError('Checksum mismatch for $url');
    }
    file.parent.createSync(recursive: true);
    final partial = File('${file.path}.part')..writeAsBytesSync(data);
    partial.renameSync(file.path);
  } finally {
    client.close();
  }
}

bool _matches(List<int> data, String sha256Hex) =>
    sha256.convert(data).toString() == sha256Hex;
