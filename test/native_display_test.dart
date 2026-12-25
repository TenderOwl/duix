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
      try {
        bindings.moveWindow(window, wantedX, wantedY);
      } on StateError catch (error) {
        // A system that places the window itself (Wayland) refuses the
        // request, so there is nothing to check here.
        print(
          'The system cannot place the window, so the test is skipped: $error',
        );
        return;
      }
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

      // The size of the content of the window, which the window keeps on
      // every display.
      (double, double) contentSize() {
        final metrics = using((arena) => bindings.windowMetrics(window, arena));
        return (
          metrics.physicalWidth / metrics.displayScale,
          metrics.physicalHeight / metrics.displayScale,
        );
      }

      final home = bindings.windowDisplayIndex(window);
      expect(home, greaterThanOrEqualTo(0), reason: bindings.lastError);
      drawFrame();
      expect(firstPixel(), _color);
      final (startWidth, startHeight) = contentSize();

      // Moves the window to the middle of a display, waits for the answer of
      // the system and draws frames until the window keeps the size of its
      // content there.
      void moveTo(int display) {
        final bounds = using(
          (arena) => bindings.displayBounds(host, display, arena),
        );
        final windowId = bindings.windowGetId(window);
        bindings.moveWindow(
          window,
          (bounds.left + bounds.width / 2).round(),
          (bounds.top + bounds.height / 2).round(),
        );
        using((arena) {
          final deadline = DateTime.now().add(const Duration(seconds: 4));
          var changed = false;
          while (DateTime.now().isBefore(deadline)) {
            final event = bindings.waitEvent(host, arena, timeoutMs: 50);
            // The queue of the system may still hold the events of a window
            // that is gone, so the event has to name this window.
            if (event != null &&
                event.type == _displayChanged &&
                event.windowId == windowId) {
              changed = true;
            }
            if (!changed) continue;
            // The scale of the new display may come a moment after the event,
            // so frames are drawn until the window keeps its content.
            drawFrame();
            final (width, height) = contentSize();
            if ((width - startWidth).abs() <= 1.5 &&
                (height - startHeight).abs() <= 1.5) {
              return;
            }
          }
        });
      }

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
      // The window keeps the size of its content, so it looks the same size on
      // a display with another scale.
      final (otherWidth, otherHeight) = contentSize();
      expect(otherWidth, closeTo(startWidth, 1.5));
      expect(otherHeight, closeTo(startHeight, 1.5));

      // The window comes back, and it still draws.
      moveTo(home);
      if (bindings.windowDisplayIndex(window) != home) {
        print('The system did not move the window back: the test is skipped.');
        return;
      }
      drawFrame();
      expect(firstPixel(), _color);
      expect(bindings.windowIsGpu(window), path, reason: bindings.lastError);
      final (backWidth, backHeight) = contentSize();
      expect(backWidth, closeTo(startWidth, 1.5));
      expect(backHeight, closeTo(startHeight, 1.5));
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('a window larger than a display keeps its content on every display', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      if (bindings.displayCount(host) < 2) {
        print('The system has one display: the test is skipped.');
        return;
      }

      window = bindings.windowCreate(host, 'Large'.toNativeUtf8(), 320, 240);
      expect(window, isNot(nullptr), reason: bindings.lastError);
      _fillPaint(paint, _color);
      final path = bindings.windowIsGpu(window);

      void drawFrame() {
        expect(
          bindings.windowBeginFrame(window),
          1,
          reason: bindings.lastError,
        );
        bindings.drawRect(window, 0, 0, 8000, 8000, paint);
        expect(bindings.windowPresent(window), 1, reason: bindings.lastError);
      }

      // The size of the content of the window, which the window keeps on
      // every display.
      (double, double) contentSize() {
        final metrics = using((arena) => bindings.windowMetrics(window, arena));
        return (
          metrics.physicalWidth / metrics.displayScale,
          metrics.physicalHeight / metrics.displayScale,
        );
      }

      // The window is stretched until it is larger than a display, so it
      // stands on both displays while it moves.
      const wantedWidth = 2200.0;
      const wantedHeight = 1300.0;
      final home = bindings.windowDisplayIndex(window);
      expect(home, greaterThanOrEqualTo(0), reason: bindings.lastError);
      bindings.windowSetSize(window, wantedWidth.round(), wantedHeight.round());
      using((arena) {
        final deadline = DateTime.now().add(const Duration(seconds: 2));
        while (DateTime.now().isBefore(deadline)) {
          bindings.waitEvent(host, arena, timeoutMs: 20);
          drawFrame();
          final (width, height) = contentSize();
          if ((width - wantedWidth).abs() <= 2 &&
              (height - wantedHeight).abs() <= 2) {
            break;
          }
        }
      });
      drawFrame();
      final (startWidth, startHeight) = contentSize();
      expect(startWidth, closeTo(wantedWidth, 2));
      expect(startHeight, closeTo(wantedHeight, 2));

      // Moves the window to the middle of a display and draws frames until
      // the window keeps the size of its content there. A window that is
      // larger than a display may stay on the display it came from, so the
      // size of the content is what tells that the window followed its
      // display.
      void moveTo(int display) {
        final bounds = using(
          (arena) => bindings.displayBounds(host, display, arena),
        );
        bindings.moveWindow(
          window,
          (bounds.left + bounds.width / 2).round(),
          (bounds.top + bounds.height / 2).round(),
        );
        using((arena) {
          final deadline = DateTime.now().add(const Duration(seconds: 3));
          while (DateTime.now().isBefore(deadline)) {
            bindings.waitEvent(host, arena, timeoutMs: 50);
            drawFrame();
            final (width, height) = contentSize();
            if ((width - wantedWidth).abs() <= 2 &&
                (height - wantedHeight).abs() <= 2) {
              return;
            }
          }
        });
      }

      // The window comes to the other display and comes back again and again,
      // and it keeps the size of its content every time: a window that is
      // larger than a display must not grow by following its own resize.
      final other = home == 0 ? 1 : 0;
      for (var round = 0; round < 3; round++) {
        for (final display in [other, home]) {
          moveTo(display);
          drawFrame();
          final (width, height) = contentSize();
          expect(width, closeTo(wantedWidth, 2), reason: 'round $round');
          expect(height, closeTo(wantedHeight, 2), reason: 'round $round');
          final metrics = using(
            (arena) => bindings.windowMetrics(window, arena),
          );
          expect(
            metrics.physicalWidth,
            lessThanOrEqualTo(wantedWidth * metrics.displayScale * 1.02),
            reason: 'round $round',
          );
          expect(
            metrics.physicalHeight,
            lessThanOrEqualTo(wantedHeight * metrics.displayScale * 1.02),
            reason: 'round $round',
          );
          expect(
            bindings.windowIsGpu(window),
            path,
            reason: bindings.lastError,
          );
        }
      }
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('a frame tells whether it has to paint the whole window', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      window = bindings.windowCreate(host, 'Whole'.toNativeUtf8(), 320, 240);
      expect(window, isNot(nullptr), reason: bindings.lastError);
      _fillPaint(paint, _color);

      // The first frame paints the whole window, and the caller knows that
      // already: the frame does not ask for anything.
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRect(window, 0, 0, 4000, 4000, paint);
      expect(bindings.windowPresent(window), 1, reason: bindings.lastError);

      // A frame that names a region paints only that region.
      expect(bindings.windowSetDamage(window, 10, 10, 60, 60), 1);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      bindings.drawRect(window, 0, 0, 4000, 4000, paint);
      expect(bindings.windowPresent(window), 1, reason: bindings.lastError);

      // A frame that names no region paints the whole window, and the caller
      // knows that already: the frame does not ask for anything.
      expect(bindings.windowSetDamage(window, 0, 0, 0, 0), 1);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      expect(bindings.windowPresent(window), 1, reason: bindings.lastError);

      // The window takes another size, so its surface is made again: the frame
      // has to paint the whole window although it named a region.
      expect(bindings.windowSetDamage(window, 10, 10, 60, 60), 1);
      final before = using((arena) => bindings.windowMetrics(window, arena));
      expect(bindings.windowSetSize(window, 400, 300), 1);
      var changed = false;
      using((arena) {
        final deadline = DateTime.now().add(const Duration(seconds: 3));
        while (DateTime.now().isBefore(deadline) && !changed) {
          bindings.waitEvent(host, arena, timeoutMs: 20);
          final metrics = bindings.windowMetrics(window, arena);
          changed =
              metrics.physicalWidth != before.physicalWidth ||
              metrics.physicalHeight != before.physicalHeight;
        }
      });
      if (!changed) {
        print('The system did not resize the window: the test is skipped.');
        return;
      }
      expect(bindings.windowBeginFrame(window), 2, reason: bindings.lastError);
      bindings.drawRect(window, 0, 0, 4000, 4000, paint);
      expect(bindings.windowPresent(window), 1, reason: bindings.lastError);
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });
}
