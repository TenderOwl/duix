@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color of the rectangle that the test paints.
const _color = 0xFF3584E4;

/// The size of the window of the test in logical pixels.
const _width = 320;
const _height = 200;

/// The size of the rectangle that the test paints in logical pixels.
const _rect = 100;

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

  test('the pixels of the window follow the scale of the display', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    final window = bindings.windowCreate(
      host,
      'Scale'.toNativeUtf8(),
      _width,
      _height,
    );
    expect(window, isNot(nullptr), reason: bindings.lastError);
    final paint = calloc<DuiPaintStruct>();
    try {
      final metrics = using((arena) => bindings.windowMetrics(window, arena));
      // The scale of the content of the window is the larger of the density
      // of its pixels and the scale of the display it stands on: a system
      // that scales the buffer of the window itself tells the density, and a
      // system that leaves the buffer alone tells the scale of the display.
      final scale = metrics.displayScale;
      expect(scale, greaterThan(0));
      expect(scale, greaterThanOrEqualTo(metrics.pixelDensity));

      // The window of the system takes the size of the content of the window
      // in the units of the system, so the pixels of the window are the
      // logical pixels of the content times the scale. A display that shows
      // every logical pixel as two pixels has twice as many pixels in the
      // window.
      expect(metrics.physicalWidth, (_width * scale).round());
      expect(metrics.physicalHeight, (_height * scale).round());

      // The content of the window is drawn with the scale of the display.
      expect(bindings.windowGetContentScale(window), scale);

      // The rectangle of the test covers a hundred logical pixels, so it
      // covers a hundred pixels of the screen on a display that shows every
      // logical pixel as one pixel, and twice as many on a display that shows
      // every logical pixel as two.
      _fillPaint(paint, _color);
      bindings.windowSetBackground(window, 0xFF000000);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRect(
        window,
        0,
        0,
        _rect.toDouble(),
        _rect.toDouble(),
        paint,
      );
      expect(bindings.windowPresent(window), 1, reason: bindings.lastError);

      final pixels = calloc<Uint32>(metrics.physicalWidth);
      try {
        expect(
          bindings.windowReadPixels(
            window,
            0,
            0,
            metrics.physicalWidth,
            1,
            pixels,
          ),
          1,
          reason: bindings.lastError,
        );
        var painted = 0;
        for (var index = 0; index < metrics.physicalWidth; index++) {
          if (pixels[index] == _color) painted++;
        }
        expect(painted, (_rect * scale).round());
      } finally {
        calloc.free(pixels);
      }
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });
}
