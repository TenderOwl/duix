@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color of the element that is scaled.
const _scaled = 0xffff3355;

void main() {
  test('a scaled element takes more pixels in the native backend', () async {
    final host = await SdlSkiaHost.initialize();
    final element = _PaintedElement(const Color(_scaled));
    final canvas = Canvas(children: [element]);
    Canvas.put(element, left: 100, top: 100);
    final window = Window(width: 400, height: 300, content: canvas);
    window.theme = blueprintLightTheme;

    try {
      await host.showWindow(window);
      window.updateLayout();
      window.addFullDamage();
      host.presentWindow(window);

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);
      final before = _pixelsOfColor(bindings, handle, _scaled);

      // The element stands at (100, 100) and is 100 wide and 100 high, so the
      // change happens around its middle at (150, 150) and the element takes
      // four times as many pixels.
      element.renderTransform = const Transform(scaleX: 2, scaleY: 2);
      window.updateLayout();
      window.addFullDamage();
      host.presentWindow(window);

      final after = _pixelsOfColor(bindings, handle, _scaled);

      expect(before, greaterThan(0));
      expect(after, greaterThan(before * 3));
    } finally {
      host.dispose();
    }
  });

  test('a moved element changes its place in the native backend', () async {
    final host = await SdlSkiaHost.initialize();
    final element = _PaintedElement(const Color(_scaled));
    final canvas = Canvas(children: [element]);
    Canvas.put(element, left: 100, top: 100);
    final window = Window(width: 400, height: 300, content: canvas);
    window.theme = blueprintLightTheme;

    try {
      await host.showWindow(window);
      window.updateLayout();
      window.addFullDamage();
      host.presentWindow(window);

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      element.renderTransform = const Transform(offsetX: 40, offsetY: 20);
      window.updateLayout();
      window.addFullDamage();
      host.presentWindow(window);

      // The element stands 40 pixels to the right and 20 pixels down, so the
      // pixels left of its old place belong to the window now.
      expect(
        _pixelsOfColor(
          bindings,
          handle,
          _scaled,
          area: const Rect.fromLTWH(0, 0, 140, 120),
        ),
        0,
      );
    } finally {
      host.dispose();
    }
  });
}

/// How many pixels of the window have the color.
int _pixelsOfColor(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  int color, {
  Rect? area,
}) {
  final metrics = using((arena) => bindings.windowMetrics(window, arena));
  final width = metrics.physicalWidth;
  final height = metrics.physicalHeight;
  final scale = metrics.displayScale;
  final buffer = calloc<Uint32>(width * height);
  try {
    expect(
      bindings.windowReadPixels(window, 0, 0, width, height, buffer),
      1,
      reason: bindings.lastError,
    );
    var count = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (buffer[y * width + x] != color) continue;
        if (area != null) {
          final left = x / scale;
          final top = y / scale;
          if (left < area.left ||
              left >= area.right ||
              top < area.top ||
              top >= area.bottom) {
            continue;
          }
        }
        count++;
      }
    }
    return count;
  } finally {
    calloc.free(buffer);
  }
}

/// An element that paints a rectangle of its own color.
final class _PaintedElement extends UIElement {
  _PaintedElement(this.color);

  final Color color;

  @override
  Size measureCore(Size availableSize) => const Size(100, 100);

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, Paint(color));
  }
}
