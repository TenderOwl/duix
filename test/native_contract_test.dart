import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:test/test.dart';

void main() {
  test('Dart event layout matches the 64-bit C ABI', () {
    expect(sizeOf<DuiEventStruct>(), 80);
  });

  test('Dart window metrics layout matches the 64-bit C ABI', () {
    expect(sizeOf<DuiWindowMetricsStruct>(), 32);
  });

  test('Dart text layout options layout matches the 64-bit C ABI', () {
    expect(sizeOf<DuiTextLayoutOptionsStruct>(), 112);
  });

  test('Dart text span layout matches the 64-bit C ABI', () {
    expect(sizeOf<DuiTextSpanStruct>(), 20);
  });

  test('Dart text placeholder layout matches the 64-bit C ABI', () {
    expect(sizeOf<DuiTextPlaceholderStruct>(), 32);
  });

  test('native library candidates exist for the current desktop', () {
    expect(NativeBindings.defaultLibraryCandidates, isNotEmpty);
  });

  test('diagnostics snapshot contains sizes, scales and frame counters', () {
    const diagnostics = NativeWindowDiagnostics(
      gpu: true,
      displayScale: 1.5,
      pixelDensity: 2,
      logicalWidth: 800,
      logicalHeight: 600,
      physicalWidth: 1600,
      physicalHeight: 1200,
      scheduledFrameCount: 4,
      layoutPassCount: 4,
      paintPassCount: 4,
      presentCount: 4,
      framesPerSecond: 59.94,
    );

    expect(
      diagnostics.toString(),
      'Native diagnostics: path=gpu, displayScale=1.5, pixelDensity=2.0, '
      'logical=800.0x600.0, physical=1600x1200, '
      'scheduled=4, layout=4, painted=4, presented=4, fps=59.9',
    );
  });
}
