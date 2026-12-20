@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The pixels of a window.
class _Pixels {
  _Pixels(this.values);

  final List<int> values;

  /// How many pixels hold the color.
  int count(int color) => values.where((value) => value == color).length;
}

/// Reads the pixels of a window.
_Pixels _readPixels(NativeBindings bindings, Pointer<DuiWindowOpaque> window) {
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
    return _Pixels(
      List<int>.generate(width * height, (index) => buffer[index]),
    );
  } finally {
    calloc.free(buffer);
  }
}

void main() {
  test('the theme change repaints the text of the window', () async {
    final host = await SdlSkiaHost.initialize();
    final label = Label(text: 'Text');
    final window = Window(width: 200, height: 100, content: label);
    window.theme = blueprintLightTheme;
    try {
      await host.showWindow(window);
      window.updateLayout();
      host.presentWindow(window);

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      // The text of the light theme is the darkest gray of the palette, and the
      // page of the program is the light gray of the palette.
      final light = _readPixels(bindings, handle);
      expect(light.count(0xff1c2127), greaterThan(0));
      expect(light.count(0xfff6f7f9), greaterThan(0));

      final width = label.bounds.width;
      final height = label.bounds.height;

      window.theme = blueprintDarkTheme;
      host.presentWindow(window);

      // The text of the dark theme is the light gray of the palette, and the
      // dark text of the light theme is gone. The blob of a paragraph keeps the
      // color it was built with, so the text needs a paragraph of its own.
      final dark = _readPixels(bindings, handle);
      expect(dark.count(0xfff6f7f9), greaterThan(0));
      expect(dark.count(0xff1c2127), 0);
      expect(dark.count(0xff111418), greaterThan(0));

      // The metrics of the text stay the same: only the color changed.
      expect(label.bounds.width, width);
      expect(label.bounds.height, height);

      // The light theme comes back, and the text takes its color again.
      window.theme = blueprintLightTheme;
      host.presentWindow(window);

      final back = _readPixels(bindings, handle);
      expect(back.count(0xff1c2127), greaterThan(0));
      expect(back.count(0xfff6f7f9), greaterThan(0));
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });

  test('the theme change repaints the button and its text', () async {
    final host = await SdlSkiaHost.initialize();
    final button = Button(content: Label(text: 'Buy'));
    final window = Window(width: 200, height: 100, content: button);
    window.theme = blueprintLightTheme;
    try {
      await host.showWindow(window);
      window.updateLayout();
      host.presentWindow(window);

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      // The button of the default intent is the fill of the palette, and the
      // text of the button is the text of the program.
      final light = _readPixels(bindings, handle);
      expect(light.count(0xfff7f8f8), greaterThan(0));
      expect(light.count(0xff1c2127), greaterThan(0));

      window.theme = blueprintDarkTheme;
      host.presentWindow(window);

      // The button takes the fill of the dark palette, and its text takes the
      // text of the dark palette. The fill of the light palette and the text
      // of the light palette are gone.
      final dark = _readPixels(bindings, handle);
      expect(dark.count(0xff303740), greaterThan(0));
      expect(dark.count(0xfff6f7f9), greaterThan(0));
      expect(dark.count(0xfff7f8f8), 0);
      expect(dark.count(0xff1c2127), 0);
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });

  test('the theme change repaints the field and its text', () async {
    final host = await SdlSkiaHost.initialize();
    final field = TextBox(text: 'Hello');
    final window = Window(width: 200, height: 100, content: field);
    window.theme = blueprintLightTheme;
    try {
      await host.showWindow(window);
      window.updateLayout();
      host.presentWindow(window);

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      // The field of the light theme is a white box with the text of the
      // program.
      final light = _readPixels(bindings, handle);
      expect(light.count(0xffffffff), greaterThan(0));
      expect(light.count(0xff1c2127), greaterThan(0));

      window.theme = blueprintDarkTheme;
      host.presentWindow(window);

      // The text of the field takes the text of the dark theme, and the white
      // body of the field is gone.
      final dark = _readPixels(bindings, handle);
      expect(dark.count(0xfff6f7f9), greaterThan(0));
      expect(dark.count(0xff1c2127), 0);
      expect(dark.count(0xffffffff), 0);
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });

  test(
    'the metrics of the text stay the same when the color changes',
    () async {
      final host = await SdlSkiaHost.initialize();
      final window = Window(width: 200, height: 100);
      try {
        await host.showWindow(window);
        window.updateLayout();

        final bindings = NativeBindings.open();
        final handle = host.nativeHandle(window);
        final layout = using(
          (arena) => bindings.textLayoutCreate(
            text: 'Text',
            fontSize: 14,
            maxWidth: 200,
            scale: 1,
            arena: arena,
          ),
        );
        try {
          final before = using(
            (arena) => bindings.textLayoutMeasure(layout, arena),
          );

          expect(
            bindings.windowBeginFrame(handle),
            1,
            reason: bindings.lastError,
          );
          bindings.textLayoutDraw(handle, layout, 10, 10, 0xffff0000, 1);
          expect(bindings.windowPresent(handle), 1, reason: bindings.lastError);

          final painted = using(
            (arena) => bindings.textLayoutMeasure(layout, arena),
          );
          expect(painted.width, before.width);
          expect(painted.height, before.height);
          expect(painted.baseline, before.baseline);

          // The paragraph is built again with the new color, and the metrics of
          // the text stay the same.
          expect(
            bindings.windowBeginFrame(handle),
            1,
            reason: bindings.lastError,
          );
          bindings.textLayoutDraw(handle, layout, 10, 10, 0xff00ff00, 1);
          expect(bindings.windowPresent(handle), 1, reason: bindings.lastError);

          final after = using(
            (arena) => bindings.textLayoutMeasure(layout, arena),
          );
          expect(after.width, before.width);
          expect(after.height, before.height);
          expect(after.baseline, before.baseline);
        } finally {
          bindings.textLayoutDestroy(layout);
        }
      } finally {
        await host.closeWindow(window);
        host.dispose();
      }
    },
  );

  test('the text of the plain path takes the color of the draw', () async {
    final host = await SdlSkiaHost.initialize();
    final window = Window(width: 200, height: 100);
    try {
      await host.showWindow(window);
      window.updateLayout();

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);
      final context = NativeDrawingContext(bindings, handle);

      expect(bindings.windowBeginFrame(handle), 1, reason: bindings.lastError);
      context.drawText(
        'Text',
        const Point(10, 10),
        fontSize: 14,
        color: const Color(0xffff0000),
      );
      expect(bindings.windowPresent(handle), 1, reason: bindings.lastError);

      final red = _readPixels(bindings, handle);
      expect(red.count(0xffff0000), greaterThan(0));

      expect(bindings.windowBeginFrame(handle), 1, reason: bindings.lastError);
      context.drawText(
        'Text',
        const Point(10, 10),
        fontSize: 14,
        color: const Color(0xff00ff00),
      );
      expect(bindings.windowPresent(handle), 1, reason: bindings.lastError);

      // The paragraph of the plain path keeps its color as well, so the green
      // text replaces the red one.
      final green = _readPixels(bindings, handle);
      expect(green.count(0xff00ff00), greaterThan(0));
      expect(green.count(0xffff0000), 0);
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });
}
