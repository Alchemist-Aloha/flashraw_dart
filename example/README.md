# flashraw benchmark

Renders camera RAW files with `flashraw_dart` and with
[`flutter_libraw`](https://pub.dev/packages/flutter_libraw) (the LibRaw 0.21.2
FFI package on pub.dev, run as `dcraw_emu -w`: AHD, as-shot white balance,
sRGB, 8 bit) and compares decode time. Times cover bytes → RGBA in memory, not
file reads or display.

```sh
tool/download_samples.sh                 # 11 CC0 files from raw.pixls.us, ~500 MB
dart run bin/benchmark.dart samples 3    # table: median of 3 runs after a warm-up
flutter run -d linux                     # side-by-side viewer
```

The viewer's *flashraw float32* switch renders flashraw with `decodeRawFloat`
and uploads it as `PixelFormat.rgbaFloat32` (LibRaw stays 8-bit);
`flutter test` checks that upload against the 8-bit one.

flashraw_dart's build hook downloads its prebuilt library; to test a local
`cargo build` instead, set the `local_library` user-define described in the
package README.

The Linux build copies `flutter_libraw`'s `libraw.so` into the app bundle; on
other desktops set `LIBRAW_PATH` to that package's `libraw/` library.
`flutter test integration_test -d linux` (with `RAW_SAMPLES=$PWD/samples`)
drives the viewer and saves screenshots to `build/shots`.

## Results

Linux x64, 20 threads, flashraw_dart 0.1.0 vs flutter_libraw 0.0.2:

| file | MP | flashraw_dart | flutter_libraw | speedup |
|---|---:|---:|---:|---:|
| Apple iPhone 12 Pro DNG | 12.2 | 47 ms | 634 ms | 13.4× |
| Canon 5D Mark IV CR2 | 30.4 | 79 ms | 1051 ms | 13.3× |
| Canon EOS R5 CR3 (CRAW) | 44.7 | 153 ms | 860 ms | 5.6× |
| Fujifilm X-T3 RAF | 26.0 | 66 ms | 1933 ms | 29.2× |
| Leica M10 DNG | 23.9 | 63 ms | 812 ms | 13.0× |
| Nikon D850 NEF | 45.7 | 100 ms | 1333 ms | 13.4× |
| Olympus E-M1 II ORF | 20.5 | 122 ms | 807 ms | 6.6× |
| Panasonic G9 RW2 (high-res) | 81.1 | 161 ms | 1402 ms | 8.7× |
| Pentax K-1 PEF | 36.4 | 85 ms | 1113 ms | 13.1× |
| Samsung NX1 SRW | 28.2 | 170 ms | 810 ms | 4.8× |
| Sony A7 III ARW | 24.2 | 43 ms | 563 ms | 13.2× |

The two renders match in geometry and orientation; flashraw's default tone
curve is brighter than LibRaw's.
