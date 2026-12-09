@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color of the background of the window of the tests.
const _background = 0xFFFFFFFF;

/// The place of the shape of the tests, in the units of the window.
const _left = 40.0;
const _top = 40.0;
const _width = 120.0;
const _height = 60.0;

/// The color of the body of the shape of the tests.
const _body = 0xFF3584E4;

/// Reads the pixels of the window into a list of colors.
List<int> _readPixels(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
) {
  final metrics = using((arena) => bindings.windowMetrics(window, arena));
  final width = metrics.physicalWidth;
  final height = metrics.physicalHeight;
  final buffer = calloc<Uint32>(width * height);
  try {
    expect(
      bindings.windowReadPixels(window, 0, 0, width, height, buffer),
      1,
      reason: bindings.lastError,
    );
    return List<int>.generate(width * height, (index) => buffer[index]);
  } finally {
    calloc.free(buffer);
  }
}

/// The red channel of a color.
int _red(int color) => (color >> 16) & 0xFF;

/// Fills a native paint with the body of the shape and a shadow.
void _fillPaint(
  Pointer<DuiPaintStruct> paint, {
  required double opacity,
  required bool withShadow,
}) {
  paint.ref
    ..structSize = sizeOf<DuiPaintStruct>()
    ..rgba = _body
    ..strokeWidth = 0
    ..opacity = opacity
    ..blendMode = 0
    ..shadowRgba = withShadow ? 0x40000000 : 0
    ..shadowBlur = withShadow ? 6 : 0
    ..shadowDx = 0
    ..shadowDy = 2
    ..glowRgba = 0
    ..glowBlur = 0
    ..glowWidth = 0
    ..gradientStopCount = 0
    ..gradientX0 = 0
    ..gradientY0 = 0
    ..gradientX1 = 0
    ..gradientY1 = 0;
}

/// Draws the shape of the tests into a window and reads the pixels.
({List<int> pixels, int width, double scale}) _drawShape(
  NativeBindings bindings,
  Pointer<DuiHostOpaque> host, {
  required double opacity,
  required bool withShadow,
  double radius = 4,
}) {
  var window = nullptr.cast<DuiWindowOpaque>();
  final paint = calloc<DuiPaintStruct>();
  try {
    window = bindings.windowCreate(host, 'Shadow'.toNativeUtf8(), 240, 160);
    expect(window, isNot(nullptr), reason: bindings.lastError);
    bindings.windowSetBackground(window, _background);
    _fillPaint(paint, opacity: opacity, withShadow: withShadow);
    expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
    bindings.drawRoundedRect(
      window,
      _left,
      _top,
      _width,
      _height,
      radius,
      radius,
      paint,
    );
    final metrics = using((arena) => bindings.windowMetrics(window, arena));
    return (
      pixels: _readPixels(bindings, window),
      width: metrics.physicalWidth,
      scale: metrics.displayScale,
    );
  } finally {
    calloc.free(paint);
    bindings.windowDestroy(host, window);
  }
}

void main() {
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('the shadow of a shape stands around the shape', () {
    final host = bindings.hostCreate();
    try {
      final drawing = _drawShape(bindings, host, opacity: 1, withShadow: true);
      final pixels = drawing.pixels;
      final width = drawing.width;
      final scale = drawing.scale;

      // The pixels beside the shape are darker than the background: the shadow
      // of the shape stands around it.
      final row = ((_top + _height / 2) * scale).floor();
      final beside = pixels[row * width + (_left * scale).floor() - 1];
      expect(_red(beside), lessThan(_red(_background)));

      // The pixels far from the shape are the background.
      expect(pixels[2 * width + 2], equals(_background));

      // The middle of the shape is the body of the shape.
      final middle =
          pixels[row * width + ((_left + _width / 2) * scale).floor()];
      expect(_red(middle), equals(_red(_body)));
    } finally {
      bindings.hostDestroy(host);
    }
  });

  test('the shadow of a rounded shape reaches its corners', () {
    final host = bindings.hostCreate();
    try {
      final drawing = _drawShape(
        bindings,
        host,
        opacity: 1,
        withShadow: true,
        radius: _height / 2,
      );
      final pixels = drawing.pixels;
      final width = drawing.width;
      final scale = drawing.scale;

      // The shape is a capsule: it curves away from the corner of its box,
      // and the shadow is seen between the curve and the corner. The pixels of
      // the corner that lie outside the curve are darker than the background.
      final radius = _height / 2;
      final centerX = (_left + radius) * scale;
      final centerY = (_top + radius) * scale;
      // The pixels of the corner that stand outside the curve of the capsule
      // and outside the smooth edge of the shape.
      final reach = radius * scale + 2;
      var darker = 0;
      for (var y = (_top * scale).floor(); y < centerY; y++) {
        for (var x = (_left * scale).floor(); x < centerX; x++) {
          final dx = x + 0.5 - centerX;
          final dy = y + 0.5 - centerY;
          if (dx * dx + dy * dy > reach * reach) {
            if (_red(pixels[y * width + x]) < _red(_background)) darker++;
          }
        }
      }
      expect(darker, greaterThan(0));

      // The pixels far from the shape are the background.
      expect(pixels[2 * width + 2], equals(_background));
    } finally {
      bindings.hostDestroy(host);
    }
  });

  test(
    'the shadow of a shape that lets the pixels under it through is under it',
    () {
      final host = bindings.hostCreate();
      try {
        final shadowed = _drawShape(
          bindings,
          host,
          opacity: 0.5,
          withShadow: true,
        );
        final plain = _drawShape(
          bindings,
          host,
          opacity: 0.5,
          withShadow: false,
        );
        final row = ((_top + _height / 2) * shadowed.scale).floor();
        final index =
            row * shadowed.width +
            ((_left + _width / 2) * shadowed.scale).floor();

        // The shape lets the pixels under it through, so the shadow under the
        // shape shows through the body of the shape.
        expect(
          _red(shadowed.pixels[index]),
          lessThan(_red(plain.pixels[index])),
        );
      } finally {
        bindings.hostDestroy(host);
      }
    },
  );
}
