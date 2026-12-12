@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color of the parts of the text.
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

  test('the native cut text keeps the span of the part that stayed', () {
    final bindings = NativeBindings.open();
    using((arena) {
      final layout = bindings.textLayoutCreate(
        text: 'A very long text of the button',
        fontSize: 14,
        maxWidth: 60,
        scale: 1,
        ellipsize: 3,
        spans: const [
          TextLayoutSpan(start: 0, end: 5),
          TextLayoutSpan(start: 20, end: 29),
        ],
        arena: arena,
      );
      try {
        final caret = bindings.textLayoutCaretRect(layout, 0, arena);
        final found = <int>{};
        for (var x = 0.0; x < 60; x += 1) {
          found.add(
            bindings.textLayoutSpanAt(
              layout,
              x,
              caret.top + caret.height / 2,
              arena,
            ),
          );
        }

        // The head of the text stayed, so its span stands under the pointer.
        expect(found, contains(0));
        // The tail was cut away, so its span is nowhere on the screen.
        expect(found, everyElement(isNot(1)));
      } finally {
        bindings.textLayoutDestroy(layout);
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

  test('the native text draws the italic and the underlined parts', () async {
    final host = await SdlSkiaHost.initialize();
    final upright = RichText(
      span: const TextSpan(text: 'MMMM', color: Color(_part)),
      fontSize: 40,
    );
    final italic = RichText(
      span: const TextSpan(text: 'MMMM', italic: true, color: Color(_part)),
      fontSize: 40,
    );
    final underlined = RichText(
      span: const TextSpan(text: 'MMMM', underline: true, color: Color(_part)),
      fontSize: 40,
    );
    final window = Window(
      width: 400,
      height: 260,
      content: Box(
        spacing: 24,
        margins: const EdgeInsets.all(12),
        children: [upright, italic, underlined],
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
      final plainRegion = _region(bindings, handle, upright.bounds);
      final italicRegion = _region(bindings, handle, italic.bounds);
      final underlinedRegion = _region(bindings, handle, underlined.bounds);

      // The italic part of the text is slanted, so its pixels differ from the
      // pixels of the same text without the slant.
      var different = 0;
      for (var index = 0; index < plainRegion.pixels.length; index++) {
        if (plainRegion.pixels[index] != italicRegion.pixels[index]) {
          different++;
        }
      }
      expect(different, greaterThan(20));

      // The underline of the text stands below the line of the text, so the
      // red pixels of the underlined text reach lower than the red pixels of
      // the text without the underline.
      expect(underlinedRegion.lowestRow, greaterThan(plainRegion.lowestRow));
    } finally {
      host.dispose();
    }
  });
  test('the native text draws the line through the text', () async {
    final host = await SdlSkiaHost.initialize();
    final plain = RichText(
      span: const TextSpan(text: 'MMMM', color: Color(_part)),
      fontSize: 40,
    );
    final struck = RichText(
      span: const TextSpan(
        text: 'MMMM',
        strikethrough: true,
        color: Color(_part),
      ),
      fontSize: 40,
    );
    final window = Window(
      width: 400,
      height: 180,
      content: Box(
        spacing: 24,
        margins: const EdgeInsets.all(12),
        children: [plain, struck],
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
      final plainRegion = _region(bindings, handle, plain.bounds);
      final struckRegion = _region(bindings, handle, struck.bounds);

      // The line through the text is a line of pixels of its own, so the
      // struck text has more pixels of the color than the plain text.
      expect(
        _redPixels(struckRegion),
        greaterThan(_redPixels(plainRegion) + 50),
      );
    } finally {
      host.dispose();
    }
  });

  test('the native field of text draws the bold part of the text', () async {
    final host = await SdlSkiaHost.initialize();
    final plain = TextArea(fontSize: 40, color: Color(_part));
    plain.text = 'MMMM';
    final bold = TextArea(fontSize: 40, color: Color(_part));
    bold.text = 'MMMM';
    bold.buffer.moveCaret(0);
    bold.buffer.moveCaret(4, extendSelection: true);
    bold.toggleBold();
    final window = Window(
      width: 400,
      height: 180,
      content: Box(
        spacing: 24,
        margins: const EdgeInsets.all(12),
        children: [plain, bold],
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
      final plainRegion = _region(bindings, handle, plain.bounds);
      final boldRegion = _region(bindings, handle, bold.bounds);

      // The bold letters are wider than the plain ones, so the pixels of the
      // two texts differ.
      var different = 0;
      final count = plainRegion.pixels.length < boldRegion.pixels.length
          ? plainRegion.pixels.length
          : boldRegion.pixels.length;
      for (var index = 0; index < count; index++) {
        if (plainRegion.pixels[index] != boldRegion.pixels[index]) {
          different++;
        }
      }
      expect(different, greaterThan(20));
    } finally {
      host.dispose();
    }
  });
}

/// The number of the pixels of the color of the parts of the text.
int _redPixels(_Region region) =>
    region.pixels.where((pixel) => pixel == _part).length;

/// The pixels of the window inside the area.
///
/// The answer holds the pixels of the area, its width and the lowest row of
/// the pixels of the color of the parts of the text.
final class _Region {
  const _Region(this.pixels, this.width, this.lowestRow);

  final List<int> pixels;
  final int width;

  /// The lowest row of the pixels of the color, -1 when there are none.
  final int lowestRow;
}

/// Reads the pixels of the window inside the area.
_Region _region(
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
    final left = (area.left * scale).round().clamp(0, width);
    final top = (area.top * scale).round().clamp(0, height);
    final right = (area.right * scale).round().clamp(0, width);
    final bottom = (area.bottom * scale).round().clamp(0, height);
    final pixels = <int>[];
    var lowestRow = -1;
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final value = buffer[y * width + x];
        pixels.add(value);
        if (value == _part) lowestRow = y - top;
      }
    }
    return _Region(pixels, right - left, lowestRow);
  } finally {
    calloc.free(buffer);
  }
}

/// How many pixels of the window have the given color.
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
