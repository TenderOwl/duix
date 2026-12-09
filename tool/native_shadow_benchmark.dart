// The cost of the shadow of a shape in the native backend.
//
// The blur of a shadow is the most expensive part of the drawing of a shape,
// and the tool measures how much of the frame it takes: the card is drawn with
// a shadow and without it, and the frames are timed without the waiting of
// the vertical synchronisation.
//
//   dart run tool/native_shadow_benchmark.dart
import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';

/// The number of the frames of the measurement.
const _rounds = 15;

/// The place of the card of the measurement, in the units of the window.
const _left = 24.0;
const _top = 24.0;
const _width = 1232.0;
const _height = 150.0;

void main() {
  final bindings = NativeBindings.open();
  final host = bindings.hostCreate();
  var window = nullptr.cast<DuiWindowOpaque>();
  final paint = calloc<DuiPaintStruct>();
  try {
    window = bindings.windowCreate(
      host,
      'Shadow benchmark'.toNativeUtf8(),
      1280,
      840,
    );
    bindings.windowSetBackground(window, 0xFFFFFFFF);
    final metrics = using((arena) => bindings.windowMetrics(window, arena));
    print(
      'display scale: ${metrics.displayScale}, '
      'window: ${metrics.physicalWidth}x${metrics.physicalHeight}',
    );
    // The card of the theme of Blueprint: a white body with a thin shadow.
    paint.ref
      ..structSize = sizeOf<DuiPaintStruct>()
      ..rgba = 0xFFFFFFFF
      ..strokeWidth = 0
      ..opacity = 1
      ..blendMode = 0
      ..shadowRgba = 0x1A000000
      ..shadowBlur = 3
      ..shadowDx = 0
      ..shadowDy = 1
      ..glowRgba = 0
      ..glowBlur = 0
      ..glowWidth = 0
      ..gradientStopCount = 0
      ..gradientX0 = 0
      ..gradientY0 = 0
      ..gradientX1 = 0
      ..gradientY1 = 0;
    // The cache is off, so every frame draws the card with its shadow again.
    bindings.windowSetCacheEnabled(window, 0);
    print(
      'the card with a shadow: '
      '${_measure(bindings, window, paint)}',
    );
    // The same card without a shadow: the frame costs the body of the card.
    paint.ref.shadowRgba = 0;
    print(
      'the card without a shadow: '
      '${_measure(bindings, window, paint)}',
    );
  } finally {
    calloc.free(paint);
    bindings.windowDestroy(host, window);
    bindings.hostDestroy(host);
  }
}

/// The cost of the frames that draw the card.
String _measure(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  Pointer<DuiPaintStruct> paint,
) {
  final times = <int>[];
  for (var round = 0; round < _rounds; round++) {
    final watch = Stopwatch()..start();
    bindings.windowBeginFrame(window);
    bindings.drawRoundedRect(window, _left, _top, _width, _height, 4, 4, paint);
    watch.stop();
    bindings.windowPresent(window);
    times.add(watch.elapsedMicroseconds);
  }
  times.sort();
  return 'median=${times[times.length ~/ 2] / 1000} ms, '
      'min=${times.first / 1000} ms, max=${times.last / 1000} ms';
}
