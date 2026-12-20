@Tags(['native'])
library;

import 'dart:ffi';
import 'dart:math' as math;

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The text of the layouts of the test.
const _text = 'Hello world';

/// Reads the pixels of a window.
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

/// How far a pixel stands from the pixel of the empty frame.
int _distance(int pixel, int empty) {
  var distance = 0;
  for (var shift = 0; shift < 32; shift += 8) {
    distance += (((pixel >> shift) & 0xFF) - ((empty >> shift) & 0xFF)).abs();
  }
  return distance;
}

void main() {
  test('the text with spans of its own colors fades with the layer', () async {
    final host = await SdlSkiaHost.initialize();
    final window = Window(width: 240, height: 60);
    try {
      await host.showWindow(window);
      window.updateLayout();
      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      List<int> draw(double opacity, {required bool withSpan}) {
        expect(
          bindings.windowBeginFrame(handle),
          1,
          reason: bindings.lastError,
        );
        using((arena) {
          final layout = bindings.textLayoutCreate(
            text: _text,
            fontSize: 20,
            maxWidth: 400,
            scale: 1,
            spans: [
              if (withSpan)
                const TextLayoutSpan(
                  start: 0,
                  end: 11,
                  color: Color(0xFFFF0000),
                ),
            ],
            arena: arena,
          );
          bindings.textLayoutDraw(handle, layout, 10, 10, 0xFF000000, opacity);
          bindings.textLayoutDestroy(layout);
        });
        expect(bindings.windowPresent(handle), 1, reason: bindings.lastError);
        return _readPixels(bindings, handle);
      }

      final empty = draw(0, withSpan: true);
      final opaque = draw(1, withSpan: true);
      final faded = draw(0.5, withSpan: true);
      final plain = draw(0.5, withSpan: false);

      // The text of a span with a color of its own is drawn, and it fades with
      // the layer: the strongest pixel of the faded text stands closer to the
      // empty frame than the strongest pixel of the opaque text.
      final opaqueStrength = [
        for (var index = 0; index < opaque.length; index++)
          _distance(opaque[index], empty[index]),
      ].reduce(math.max);
      final fadedStrength = [
        for (var index = 0; index < faded.length; index++)
          _distance(faded[index], empty[index]),
      ].reduce(math.max);
      expect(opaqueStrength, greaterThan(0));
      expect(fadedStrength, greaterThan(0));
      expect(fadedStrength, lessThan(opaqueStrength));

      // No pixel of the faded text stands farther from the empty frame than
      // the same pixel of the opaque text: the whole text fades, and not a
      // part of it.
      for (var index = 0; index < opaque.length; index++) {
        expect(
          _distance(faded[index], empty[index]),
          lessThanOrEqualTo(_distance(opaque[index], empty[index])),
        );
      }

      // The text without spans fades the same way.
      final plainStrength = [
        for (var index = 0; index < plain.length; index++)
          _distance(plain[index], empty[index]),
      ].reduce(math.max);
      expect(plainStrength, greaterThan(0));
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });
}
