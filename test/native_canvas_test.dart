@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color of the child of the canvas of the test.
const _child = 0xffff3355;

void main() {
  test('the canvas cuts the children that stand outside of it', () async {
    final host = await SdlSkiaHost.initialize();
    final child = _PaintedElement(const Color(_child));
    final canvas = Canvas(children: [child]);
    Canvas.put(child, left: 0, top: 60);
    // The canvas is lower than the child, so the child stands out of it.
    canvas.maxHeight = 100;

    // The label under the canvas shows that the child does not paint over it.
    final window = Window(
      width: 400,
      height: 300,
      content: StackPanel(
        spacing: 12,
        padding: const EdgeInsets.all(24),
        children: [
          canvas,
          Label(text: 'under the canvas'),
        ],
      ),
    );
    window.theme = blueprintLightTheme;

    try {
      await host.showWindow(window);
      window.updateLayout();
      window.addFullDamage();
      host.presentWindow(window);

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      // The child really stands out of the canvas.
      expect(child.bounds.bottom, greaterThan(canvas.bounds.bottom));

      // The canvas cuts the child by its edge, so the pixels of the child
      // stand inside the canvas only.
      final pixels = _pixelsOfTheChild(bindings, handle, canvas.bounds);
      expect(pixels.inside, greaterThan(0));
      expect(pixels.outside, 0);
    } finally {
      host.dispose();
    }
  });
}

/// How many pixels of the child stand inside the area and how many outside.
({int inside, int outside}) _pixelsOfTheChild(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  Rect area,
) {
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
    var inside = 0;
    var outside = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (buffer[y * width + x] != _child) continue;
        final left = x / scale;
        final top = y / scale;
        if (left >= area.left &&
            left < area.right &&
            top >= area.top &&
            top < area.bottom) {
          inside++;
        } else {
          outside++;
        }
      }
    }
    return (inside: inside, outside: outside);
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
