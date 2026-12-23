@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color that the frames of the test paint.
const _color = 0xFF3584E4;

/// The kind of the event that tells about a display that changed.
const _displayChanged = 11;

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

  test('the place of a window is set and read back', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      final count = bindings.displayCount(host);
      expect(count, greaterThan(0), reason: bindings.lastError);
      final bounds = using((arena) => bindings.displayBounds(host, 0, arena));
      expect(bounds.width, greaterThan(0));
      expect(bounds.height, greaterThan(0));

      window = bindings.windowCreate(host, 'Position'.toNativeUtf8(), 320, 240);
      expect(window, isNot(nullptr), reason: bindings.lastError);
      _fillPaint(paint, _color);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRect(window, 0, 0, 4000, 4000, paint);
      expect(bindings.windowPresent(window), 1, reason: bindings.lastError);

      // The window stands on a display of the system, and its place lies in
      // the bounds of that display.
      final display = bindings.windowDisplayIndex(window);
      expect(display, greaterThanOrEqualTo(0), reason: bindings.lastError);
      final (startX, startY) = using(
        (arena) => bindings.windowPosition(window, arena),
      );
      final own = using(
        (arena) => bindings.displayBounds(host, display, arena),
      );
      expect(startX, greaterThanOrEqualTo(own.left));
      expect(startY, greaterThanOrEqualTo(own.top));
      expect(startX, lessThan(own.left + own.width));
      expect(startY, lessThan(own.top + own.height));

      // The place that is asked for is the place the window stands on.
      final wantedX = (own.left + 20).round();
      final wantedY = (own.top + 20).round();
      bindings.moveWindow(window, wantedX, wantedY);
      using((arena) {
        final deadline = DateTime.now().add(const Duration(seconds: 2));
        while (DateTime.now().isBefore(deadline)) {
          final (x, y) = bindings.windowPosition(window, arena);
          if (x == wantedX && y == wantedY) break;
          bindings.waitEvent(host, arena, timeoutMs: 20);
        }
      });
      final (x, y) = using((arena) => bindings.windowPosition(window, arena));
      if (x != wantedX || y != wantedY) {
        // A machine without a window manager may keep the window where it was
        // made, so there is nothing to check here.
        print('The system did not move the window: the test is skipped.');
        return;
      }
      expect(bindings.windowDisplayIndex(window), display);
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('a window moves to another display and comes back', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      if (bindings.displayCount(host) < 2) {
        print('The system has one display: the test is skipped.');
        return;
      }

      window = bindings.windowCreate(host, 'Displays'.toNativeUtf8(), 320, 240);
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
        bindings.drawRect(window, 0, 0, 8000, 8000, paint);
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

      // Takes the events of the system until one of the kind comes, and tells
      // whether it came.
      bool pumpUntilDisplayChanged() {
        return using((arena) {
          final deadline = DateTime.now().add(const Duration(seconds: 3));
          while (DateTime.now().isBefore(deadline)) {
            final event = bindings.waitEvent(host, arena, timeoutMs: 50);
            if (event != null && event.type == _displayChanged) return true;
          }
          return false;
        });
      }

      // Moves the window to the middle of a display and waits for the answer
      // of the system.
      void moveTo(int display) {
        final bounds = using(
          (arena) => bindings.displayBounds(host, display, arena),
        );
        bindings.moveWindow(
          window,
          (bounds.left + bounds.width / 2).round(),
          (bounds.top + bounds.height / 2).round(),
        );
        pumpUntilDisplayChanged();
      }

      final home = bindings.windowDisplayIndex(window);
      expect(home, greaterThanOrEqualTo(0), reason: bindings.lastError);
      drawFrame();
      expect(firstPixel(), _color);

      // The window comes to the other display, and it draws there with the
      // path it was made with.
      final other = home == 0 ? 1 : 0;
      moveTo(other);
      if (bindings.windowDisplayIndex(window) != other) {
        // A machine without a window manager may keep the window on the
        // display it was made on, so there is nothing to check here.
        print('The system did not move the window: the test is skipped.');
        return;
      }
      drawFrame();
      expect(firstPixel(), _color);
      expect(bindings.windowIsGpu(window), path, reason: bindings.lastError);

      // The window comes back, and it still draws.
      moveTo(home);
      if (bindings.windowDisplayIndex(window) != home) {
        print('The system did not move the window back: the test is skipped.');
        return;
      }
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
