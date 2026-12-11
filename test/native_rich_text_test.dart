@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color of the second part of the text.
const _part = 0xffff0000;

void main() {
  test('the native text finds the span under the pointer', () {
    final bindings = NativeBindings.open();
    using((arena) {
      final layout = bindings.textLayoutCreate(
        text: 'Hello world',
        fontSize: 16,
        maxWidth: 240,
        scale: 1,
        spans: const [TextLayoutSpan(start: 6, end: 11)],
        arena: arena,
      );
      try {
        final caret = bindings.textLayoutCaretRect(layout, 6, arena);
        expect(
          bindings.textLayoutSpanAt(
            layout,
            caret.left + 3,
            caret.top + caret.height / 2,
            arena,
          ),
          0,
        );
        expect(
          bindings.textLayoutSpanAt(
            layout,
            1,
            caret.top + caret.height / 2,
            arena,
          ),
          -1,
        );
      } finally {
        bindings.textLayoutDestroy(layout);
      }
    });
  });

  test('the native text makes the bold part of the text wider', () {
    final bindings = NativeBindings.open();
    using((arena) {
      final plain = bindings.textLayoutCreate(
        text: 'MMMMM',
        fontSize: 32,
        maxWidth: 400,
        scale: 1,
        arena: arena,
      );
      final bold = bindings.textLayoutCreate(
        text: 'MMMMM',
        fontSize: 32,
        maxWidth: 400,
        scale: 1,
        spans: const [TextLayoutSpan(start: 0, end: 5, bold: true)],
        arena: arena,
      );
      try {
        final plainWidth = bindings.textLayoutMeasure(plain, arena).width;
        final boldWidth = bindings.textLayoutMeasure(bold, arena).width;
        expect(boldWidth, greaterThan(plainWidth));
      } finally {
        bindings.textLayoutDestroy(plain);
        bindings.textLayoutDestroy(bold);
      }
    });
  });

  test(
    'the native text draws the parts of the text with their colors',
    () async {
      final host = await SdlSkiaHost.initialize();
      final text = RichText(
        span: const TextSpan(
          text: 'MMMM',
          children: [TextSpan(text: 'MMMM', color: Color(_part))],
        ),
        fontSize: 40,
      );
      final window = Window(width: 400, height: 120, content: text);
      window.theme = blueprintLightTheme;

      try {
        await host.showWindow(window);
        window.updateLayout();
        window.addFullDamage();
        host.presentWindow(window);

        final bindings = NativeBindings.open();
        final handle = host.nativeHandle(window);
        final pixels = _pixelsOfColors(bindings, handle, const [
          0xff000000,
          _part,
        ]);

        // The first part of the text is black and the second one is red, so the
        // red pixels are the proof that the span reached the screen.
        expect(pixels[_part]!.count, greaterThan(20));
        expect(pixels[0xff000000]!.count, greaterThan(20));
        expect(pixels[_part]!.left, greaterThan(pixels[0xff000000]!.left));
      } finally {
        host.dispose();
      }
    },
  );
}

/// The pixels of the window that have the given color.
///
/// The answer holds the number of the pixels of every color and the leftmost
/// and the rightmost pixel of them.
Map<int, ({int count, int left, int right})> _pixelsOfColors(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  List<int> colors,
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
    final found = <int, ({int count, int left, int right})>{};
    for (final color in colors) {
      found[color] = (count: 0, left: width, right: -1);
    }
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final value = buffer[y * width + x];
        final current = found[value];
        if (current == null) continue;
        found[value] = (
          count: current.count + 1,
          left: current.left < x ? current.left : x,
          right: current.right > x ? current.right : x,
        );
      }
    }
    return found;
  } finally {
    calloc.free(buffer);
  }
}
