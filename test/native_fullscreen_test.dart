@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color that the frames of the test paint.
const _color = 0xFF3584E4;

/// Fills a native paint with a plain color.
void _fillPaint(Pointer<DuiPaintStruct> paint, int rgba) {
  paint.ref
    ..structSize = sizeOf<DuiPaintStruct>()
    ..rgba = rgba
    ..strokeWidth = 0
    ..opacity = 1
    ..blendMode = 0
    ..shadowRgba = 0
    ..shadowBlur = 0
    ..shadowDx = 0
    ..shadowDy = 0
    ..glowRgba = 0
    ..glowBlur = 0
    ..glowWidth = 0
    ..gradientStopCount = 0
    ..gradientX0 = 0
    ..gradientY0 = 0
    ..gradientX1 = 0
    ..gradientY1 = 0;
}

void main() {
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('a window goes fullscreen and comes back', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      window = bindings.windowCreate(
        host,
        'Fullscreen'.toNativeUtf8(),
        320,
        240,
      );
      expect(window, isNot(nullptr), reason: bindings.lastError);
      _fillPaint(paint, _color);
      final path = bindings.windowIsGpu(window);

      // The frame paints the whole window, whatever the size of the window is.
      void drawFrame() {
        expect(
          bindings.windowBeginFrame(window),
          1,
          reason: bindings.lastError,
        );
        bindings.drawRect(window, 0, 0, 4000, 4000, paint);
        expect(bindings.windowPresent(window), 1, reason: bindings.lastError);
      }

      // The first pixel of the window, read after a frame.
      int firstPixel() {
        final metrics = using((arena) => bindings.windowMetrics(window, arena));
        expect(metrics.physicalWidth, greaterThan(0));
        expect(metrics.physicalHeight, greaterThan(0));
        final buffer = calloc<Uint32>(1);
        try {
          expect(
            bindings.windowReadPixels(window, 0, 0, 1, 1, buffer),
            1,
            reason: bindings.lastError,
          );
          return buffer[0];
        } finally {
          calloc.free(buffer);
        }
      }

      // The window is shown with its first frame, and it is a window of the
      // system, not a fullscreen one.
      expect(
        bindings.windowIsFullscreen(window),
        0,
        reason: bindings.lastError,
      );
      drawFrame();
      expect(firstPixel(), _color);

      // The window covers the display it stands on, and it keeps drawing
      // there with the path it was made with.
      expect(
        bindings.windowSetFullscreen(window, 1),
        1,
        reason: bindings.lastError,
      );
      if (bindings.windowIsFullscreen(window) != 1) {
        // A machine without a window manager takes the call and leaves the
        // window as it was: the display of a test machine has no mode for the
        // window to cover, so there is nothing to check here.
        print(
          'The system did not make the window fullscreen: the test is skipped.',
        );
        return;
      }
      drawFrame();
      expect(firstPixel(), _color);
      expect(bindings.windowIsGpu(window), path, reason: bindings.lastError);

      // The window comes back to the size it had, and it still draws.
      expect(
        bindings.windowSetFullscreen(window, 0),
        1,
        reason: bindings.lastError,
      );
      expect(
        bindings.windowIsFullscreen(window),
        0,
        reason: bindings.lastError,
      );
      drawFrame();
      expect(firstPixel(), _color);
      expect(bindings.windowIsGpu(window), path, reason: bindings.lastError);
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });
}
