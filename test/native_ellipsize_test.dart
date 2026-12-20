@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The text that is too long for the room.
const _longText = 'A very long text of the button';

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

void main() {
  test('the cut text fits the room and stands on one line', () async {
    final host = await SdlSkiaHost.initialize();
    final bindings = NativeBindings.open();
    try {
      final metrics = using((arena) {
        final layout = bindings.textLayoutCreate(
          text: _longText,
          fontSize: 14,
          maxWidth: 60,
          scale: 1,
          ellipsize: 3,
          arena: arena,
        );
        final result = bindings.textLayoutMeasure(layout, arena);
        bindings.textLayoutDestroy(layout);
        return result;
      });

      // The cut text fits the room, and it stands on one line.
      expect(metrics.width, lessThanOrEqualTo(60));
      expect(metrics.height, lessThan(30));
    } finally {
      host.dispose();
    }
  });

  test('the text without an ellipsis stands on several lines', () async {
    final host = await SdlSkiaHost.initialize();
    final bindings = NativeBindings.open();
    try {
      final metrics = using((arena) {
        final layout = bindings.textLayoutCreate(
          text: _longText,
          fontSize: 14,
          maxWidth: 60,
          scale: 1,
          arena: arena,
        );
        final result = bindings.textLayoutMeasure(layout, arena);
        bindings.textLayoutDestroy(layout);
        return result;
      });

      expect(metrics.height, greaterThan(30));
    } finally {
      host.dispose();
    }
  });

  test('the text that fits the room is not cut', () async {
    final host = await SdlSkiaHost.initialize();
    final bindings = NativeBindings.open();
    try {
      final widths = using((arena) {
        final plain = bindings.textLayoutCreate(
          text: _longText,
          fontSize: 14,
          maxWidth: 1000,
          scale: 1,
          arena: arena,
        );
        final plainWidth = bindings.textLayoutMeasure(plain, arena).width;
        bindings.textLayoutDestroy(plain);

        final cut = bindings.textLayoutCreate(
          text: _longText,
          fontSize: 14,
          maxWidth: 1000,
          scale: 1,
          ellipsize: 3,
          arena: arena,
        );
        final cutWidth = bindings.textLayoutMeasure(cut, arena).width;
        bindings.textLayoutDestroy(cut);
        return <double>[plainWidth, cutWidth];
      });

      // The text fits the room, so it loses nothing and takes no ellipsis.
      expect(widths[1], widths[0]);
    } finally {
      host.dispose();
    }
  });

  test('the cut of the middle does not take the text twice', () async {
    final host = await SdlSkiaHost.initialize();
    final bindings = NativeBindings.open();
    try {
      final metrics = using((arena) {
        final layout = bindings.textLayoutCreate(
          text: _longText,
          fontSize: 14,
          maxWidth: 120,
          scale: 1,
          ellipsize: 2,
          arena: arena,
        );
        final result = bindings.textLayoutMeasure(layout, arena);
        bindings.textLayoutDestroy(layout);
        return result;
      });

      // The head and the tail of the text share the room, and the part
      // between them is lost once.
      expect(metrics.width, lessThanOrEqualTo(120));
      expect(metrics.height, lessThan(30));
    } finally {
      host.dispose();
    }
  });

  test('the ways of the cut draw three different texts', () async {
    final host = await SdlSkiaHost.initialize();
    final window = Window(width: 200, height: 100);
    try {
      await host.showWindow(window);
      window.updateLayout();

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);
      final pictures = <int>[];

      for (final mode in [1, 2, 3]) {
        expect(
          bindings.windowBeginFrame(handle),
          1,
          reason: bindings.lastError,
        );
        using((arena) {
          final layout = bindings.textLayoutCreate(
            text: _longText,
            fontSize: 14,
            maxWidth: 120,
            scale: 1,
            ellipsize: mode,
            arena: arena,
          );
          bindings.textLayoutDraw(handle, layout, 10, 10, 0xff000000, 1);
          bindings.textLayoutDestroy(layout);
        });
        expect(bindings.windowPresent(handle), 1, reason: bindings.lastError);
        pictures.add(Object.hashAll(_readPixels(bindings, handle)));
      }

      // The ellipsis stands at the start of the text, in its middle and at its
      // end, so the three ways of the cut draw three different texts.
      expect(pictures.toSet(), hasLength(3));
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });
}
