@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The movement of the mouse of SDL.
final class _MouseMotionEvent extends Struct {
  @Uint32()
  external int type;
  @Uint32()
  external int reserved;
  @Uint64()
  external int timestamp;
  @Uint32()
  external int windowID;
  @Uint32()
  external int which;
  @Uint32()
  external int state;
  @Float()
  external double x;
  @Float()
  external double y;
  @Float()
  external double xrel;
  @Float()
  external double yrel;
  @Array(84)
  external Array<Uint8> rest;
}

/// The press of a button of the mouse of SDL.
final class _MouseButtonEvent extends Struct {
  @Uint32()
  external int type;
  @Uint32()
  external int reserved;
  @Uint64()
  external int timestamp;
  @Uint32()
  external int windowID;
  @Uint32()
  external int which;
  @Uint8()
  external int button;
  @Uint8()
  external int down;
  @Uint8()
  external int clicks;
  @Uint8()
  external int padding;
  @Float()
  external double x;
  @Float()
  external double y;
  @Array(92)
  external Array<Uint8> rest;
}

typedef _PushEventNative = Bool Function(Pointer<Void> event);
typedef _PushEventDart = bool Function(Pointer<Void> event);

typedef _WindowFromIdNative = Pointer<Void> Function(Uint32 id);
typedef _WindowFromIdDart = Pointer<Void> Function(int id);

typedef _WindowTitleNative = Pointer<Utf8> Function(Pointer<Void> window);
typedef _WindowTitleDart = Pointer<Utf8> Function(Pointer<Void> window);

/// The movement of the mouse in the ABI of SDL.
const int _mouseMotion = 0x400;

/// The press of a button of the mouse in the ABI of SDL.
const int _mouseButtonDown = 0x401;

/// The line of the window where the movements of the burst go.
///
/// The pointer of the system may lie over the window, and its movement comes
/// with the burst, so the movements of the burst are told apart by the line
/// they lie on.
const double _burstLine = 37;

void main() {
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('the events that wait are served in one round', () async {
    final library = DynamicLibrary.open(bindings.libraryPath);
    final pushEvent = _pushEvent(library);
    final windowFromId = _windowFromId(library);
    final windowTitle = _windowTitle(library);
    if (pushEvent == null || windowFromId == null || windowTitle == null) {
      // The library of the system does not export the events of SDL, so the
      // burst cannot be put into the queue of the system.
      markTestSkipped(
        'The library of the system does not push the events of the mouse.',
      );
      return;
    }

    final host = await SdlSkiaHost.initialize(diagnosticsEnabled: true);
    final target = Label(text: 'target');
    target.minWidth = 120;
    final window = Window(
      title: 'The burst of the pointer',
      width: 200,
      height: 100,
      content: target,
    );
    final moves = <Point>[];
    final presses = <Point>[];
    target.addHandler(
      UIElement.pointerMove,
      (_, args) => moves.add(args.position),
    );
    target.addHandler(
      UIElement.pointerDown,
      (_, args) => presses.add(args.position),
    );

    try {
      await host.showWindow(window);
      window.updateLayout();
      host.presentWindow(window);

      final windowId = _windowIdOf(windowTitle, windowFromId, window.title);
      expect(
        windowId,
        isNot(0),
        reason: 'the window of the system was not found',
      );

      final motion = calloc<_MouseMotionEvent>();
      final press = calloc<_MouseButtonEvent>();
      try {
        // A mouse that moves fast leaves a lot of events in the queue of the
        // system, and a press of the button follows them.
        for (var i = 0; i < 50; i++) {
          motion.ref
            ..type = _mouseMotion
            ..windowID = windowId
            ..x = 10.0 + i
            ..y = _burstLine;
          expect(pushEvent(motion.cast<Void>()), isTrue);
        }
        press.ref
          ..type = _mouseButtonDown
          ..windowID = windowId
          ..button = 1
          ..down = 1
          ..clicks = 1
          ..x = 10.0
          ..y = _burstLine;
        expect(pushEvent(press.cast<Void>()), isTrue);

        final before = host.diagnosticsFor(window)!;
        host.waitForEvent(window);
        host.presentWindow(window);
        final after = host.diagnosticsFor(window)!;

        expect(
          presses.length,
          1,
          reason: 'the round must serve every event that waits',
        );
        final burst = moves.where((point) => point.y == _burstLine).toList();
        expect(
          burst.length,
          1,
          reason: 'the movements of the pointer are joined into one',
        );
        expect(
          burst.single.x,
          closeTo(59.0, 0.001),
          reason: 'the joined movement is the last one',
        );
        expect(
          after.paintPassCount - before.paintPassCount,
          lessThanOrEqualTo(3),
          reason:
              'the burst of the pointer paints a few frames, not one for '
              'every movement',
        );
      } finally {
        calloc.free(motion);
        calloc.free(press);
      }
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });
}

/// The function of SDL that puts an event into the queue of the events.
///
/// The library of the system does not export the functions of SDL on every
/// platform, and the test is skipped where the events cannot be pushed.
_PushEventDart? _pushEvent(DynamicLibrary library) {
  try {
    return library.lookupFunction<_PushEventNative, _PushEventDart>(
      'SDL_PushEvent',
    );
  } on ArgumentError {
    return null;
  }
}

/// The function of SDL that finds the window of an id.
_WindowFromIdDart? _windowFromId(DynamicLibrary library) {
  try {
    return library.lookupFunction<_WindowFromIdNative, _WindowFromIdDart>(
      'SDL_GetWindowFromID',
    );
  } on ArgumentError {
    return null;
  }
}

/// The function of SDL that tells the title of the window.
_WindowTitleDart? _windowTitle(DynamicLibrary library) {
  try {
    return library.lookupFunction<_WindowTitleNative, _WindowTitleDart>(
      'SDL_GetWindowTitle',
    );
  } on ArgumentError {
    return null;
  }
}

/// The number of the window of the system that has the title.
///
/// The toolkit gives every window of the system the title of the window of the
/// program, so the title finds the window of the system among the others.
int _windowIdOf(
  _WindowTitleDart windowTitle,
  _WindowFromIdDart windowFromId,
  String title,
) {
  for (var id = 1; id < 4096; id++) {
    final systemWindow = windowFromId(id);
    if (systemWindow == nullptr) continue;
    final name = windowTitle(systemWindow).toDartString();
    if (name == title) return id;
  }
  return 0;
}
