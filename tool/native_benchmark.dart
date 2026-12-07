import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';

/// Measures the parts of a frame of the native layer.
///
/// The benchmark drives the native layer directly, without the toolkit, so the
/// cost of the drawing of the shapes, the cost of the copy of the pixels into
/// the texture of the window and the cost of a new surface of the window are
/// seen apart. The flags choose the case:
///
/// - `--shapes N` — the number of the shapes of a frame, 40 by default;
/// - `--no-cache` — the cache of the drawings is off;
/// - `--resize` — the window changes its size before every frame.
void main(List<String> args) {
  final shapes = _shapes(args);
  final withCache = !args.contains('--no-cache');
  final resize = args.contains('--resize');
  final frames = 30;

  final bindings = NativeBindings.open();
  final host = bindings.hostCreate();
  if (host == nullptr) {
    throw StateError('Could not create the host: ${bindings.lastError}');
  }
  final window = bindings.windowCreate(
    host,
    'Native benchmark'.toNativeUtf8(),
    960,
    640,
  );
  if (window == nullptr) {
    bindings.hostDestroy(host);
    throw StateError('Could not create the window: ${bindings.lastError}');
  }
  final paint = calloc<DuiPaintStruct>();
  try {
    bindings.windowSetBackground(window, 0xFF6F7B8C);
    bindings.windowSetCacheEnabled(window, withCache ? 1 : 0);
    _fillPaint(paint);

    // The first frame makes the surface of the window and the cache of the
    // drawings, so the frames after it measure the steady state.
    _frame(bindings, window, shapes, paint);

    var begin = 0;
    var draws = 0;
    var present = 0;
    for (var frame = 0; frame < frames; frame++) {
      if (resize) {
        _resize(bindings, host, window, frame);
      }
      final watch = Stopwatch()..start();
      if (bindings.windowBeginFrame(window) == 0) {
        throw StateError('Could not begin the frame: ${bindings.lastError}');
      }
      begin += watch.elapsedMicroseconds;
      final drawWatch = Stopwatch()..start();
      _drawShapes(bindings, window, shapes, paint);
      draws += drawWatch.elapsedMicroseconds;
      final presentWatch = Stopwatch()..start();
      if (bindings.windowPresent(window) == 0) {
        throw StateError('Could not present the frame: ${bindings.lastError}');
      }
      present += presentWatch.elapsedMicroseconds;
    }

    print(
      'Native benchmark (shapes: $shapes, cache: '
      '${withCache ? 'on' : 'off'}, resize: ${resize ? 'on' : 'off'}):',
    );
    print(
      '  begin frame: ${_microseconds(begin / frames)} '
      '(the surface of the window)',
    );
    print('  drawings: ${_microseconds(draws / frames)} (the raster)');
    print(
      '  present: ${_microseconds(present / frames)} '
      '(the copy of the pixels and the picture)',
    );
    print('  frame: ${_microseconds((begin + draws + present) / frames)}');
  } finally {
    calloc.free(paint);
    bindings.windowDestroy(host, window);
    bindings.hostDestroy(host);
  }
}

/// Fills a native paint with a shadow.
void _fillPaint(Pointer<DuiPaintStruct> paint) {
  paint.ref
    ..structSize = sizeOf<DuiPaintStruct>()
    ..rgba = 0xFF3584E4
    ..strokeWidth = 0
    ..opacity = 1
    ..blendMode = 0
    ..shadowRgba = 0x40000000
    ..shadowBlur = 6
    ..shadowDx = 0
    ..shadowDy = 2
    ..glowRgba = 0
    ..glowBlur = 0
    ..glowWidth = 0
    ..gradientStopCount = 0;
}

/// Draws the shapes of a frame.
void _drawShapes(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  int shapes,
  Pointer<DuiPaintStruct> paint,
) {
  for (var index = 0; index < shapes; index++) {
    final top = 24.0 + index * 22.0;
    bindings.drawRoundedRect(window, 24, top, 180, 18, 4, 4, paint);
  }
}

/// Draws one frame of the window.
void _frame(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  int shapes,
  Pointer<DuiPaintStruct> paint,
) {
  if (bindings.windowBeginFrame(window) == 0) {
    throw StateError('Could not begin the frame: ${bindings.lastError}');
  }
  _drawShapes(bindings, window, shapes, paint);
  if (bindings.windowPresent(window) == 0) {
    throw StateError('Could not present the frame: ${bindings.lastError}');
  }
}

/// Changes the size of the window and waits for the system to answer.
void _resize(
  NativeBindings bindings,
  Pointer<DuiHostOpaque> host,
  Pointer<DuiWindowOpaque> window,
  int frame,
) {
  final grow = frame.isEven;
  bindings.windowSetSize(window, grow ? 960 : 984, grow ? 640 : 664);
  using((arena) {
    final event = arena<DuiEventStruct>();
    for (var round = 0; round < 50; round++) {
      if (bindings.hostWaitEvent(host, event, 16) == 0) return;
    }
  });
}

/// The number of the shapes of a frame.
int _shapes(List<String> args) {
  for (var index = 0; index < args.length - 1; index++) {
    if (args[index] != '--shapes') continue;
    final value = int.tryParse(args[index + 1]);
    if (value != null && value > 0) return value;
  }
  return 40;
}

String _microseconds(double value) => '${value.toStringAsFixed(1)} us';
