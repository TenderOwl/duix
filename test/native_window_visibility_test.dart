@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The window of the system must not appear before the first frame.
///
/// An empty window of the system shows its own background and its own size,
/// so the user sees a flash of it before the content of the application
/// arrives. The native window is created hidden and is shown together with
/// its first frame.
void main() {
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('a native window stays hidden until its first frame is presented', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    if (host == nullptr) return;

    var window = nullptr.cast<DuiWindowOpaque>();
    try {
      using((arena) {
        window = bindings.windowCreate(
          host,
          'Hidden window'.toNativeUtf8(allocator: arena),
          160,
          90,
        );
      });
      expect(window, isNot(nullptr), reason: bindings.lastError);
      if (window == nullptr) return;

      expect(bindings.windowIsVisible(window), 0);

      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      expect(bindings.windowPresent(window), 1, reason: bindings.lastError);

      expect(bindings.windowIsVisible(window), 1);
    } finally {
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('the host shows the window of the application', () async {
    final host = await SdlSkiaHost.initialize();
    final window = Window(
      width: 200,
      height: 100,
      content: Label(text: 'Hello'),
    );
    try {
      expect(host.isOnScreen(window), isFalse);

      await host.showWindow(window);

      expect(host.isOnScreen(window), isTrue);
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });
}
