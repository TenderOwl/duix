@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The page of the light theme.
///
/// The pixels of a window hold their colors in the order of the channels of
/// the surface, so the color of the page is the same number in the pixels of
/// the window.
const _page = 0xfff6f7f9;

/// The number of the rows of the window that hold the button.
const _rowsOfButton = 40;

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

/// How many pixels of the top of the window hold something else than the page.
///
/// The button stands at the top of the window, so the pixels of the top tell
/// whether the button is on the screen. The pixels of the page are the only
/// ones that the window holds when the button is gone.
int _countOfButton(List<int> pixels, int width) {
  var count = 0;
  for (var index = 0; index < width * _rowsOfButton; index++) {
    if (pixels[index] != _page) count++;
  }
  return count;
}

void main() {
  test(
    'the pixels outside the region that changed survive an expose of the system',
    () async {
      final host = await SdlSkiaHost.initialize();
      final top = Button()..addCssClass('intent-primary');
      final bottom = Label(text: 'the bottom of the window');
      final window = Window(
        width: 240,
        height: 300,
        content: StackPanel(children: [top, Spacer(), bottom]),
      );
      window.theme = blueprintLightTheme;
      try {
        await host.showWindow(window);
        window.updateLayout();
        host.presentWindow(window);

        final bindings = NativeBindings.open();
        final handle = host.nativeHandle(window);
        final metrics = using((arena) => bindings.windowMetrics(handle, arena));
        final first = _readPixels(bindings, handle);
        expect(
          _countOfButton(first, metrics.physicalWidth),
          greaterThan(0),
          reason: 'the button at the top of the window must be painted',
        );

        // The system takes the pixels of a window away when the window comes
        // to the screen, so the surface of the window holds the pixels of an
        // earlier frame and not the ones of the screen. The events of the
        // system are pumped until the system has taken them away.
        for (var step = 0; step < 20; step++) {
          host.pumpEvents();
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }

        // Only the label at the bottom changes, so the frame paints only the
        // region of the label. The button at the top keeps its pixels.
        bottom.invalidatePaint();
        host.presentWindow(window);
        final second = _readPixels(bindings, handle);
        expect(
          _countOfButton(second, metrics.physicalWidth),
          greaterThan(0),
          reason: 'the button at the top of the window must keep its pixels',
        );
      } finally {
        await host.closeWindow(window);
        host.dispose();
      }
    },
  );
}
