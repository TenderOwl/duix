@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The type of a mouse wheel event in the native ABI.
const _mouseWheelEvent = 10;

/// The scroll direction of SDL that tells that the value of the wheel is
/// opposite to the physical turn of the device.
const _flippedScroll = 1;

/// The scroll direction of SDL that tells that the value of the wheel follows
/// the physical turn of the device.
const _normalScroll = 0;

/// The function of SDL that finds the window of an id.
typedef _WindowFromIdNative = Pointer<Void> Function(Uint32 id);
typedef _WindowFromIdDart = Pointer<Void> Function(int id);

/// The function of SDL that puts a wheel event into the queue of the events.
typedef _SendMouseWheelNative =
    Void Function(
      Uint64 timestamp,
      Pointer<Void> window,
      Uint32 mouseId,
      Float x,
      Float y,
      Int32 direction,
    );
typedef _SendMouseWheelDart =
    void Function(
      int timestamp,
      Pointer<Void> window,
      int mouseId,
      double x,
      double y,
      int direction,
    );

void main() {
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('the wheel of the system keeps the direction of the platform', () {
    final library = DynamicLibrary.open(bindings.libraryPath);
    final windowFromId = _windowFromId(library);
    final sendMouseWheel = _sendMouseWheel(library);
    if (windowFromId == null || sendMouseWheel == null) {
      markTestSkipped('The library of the system does not send wheel events.');
      return;
    }
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    if (host == nullptr) return;
    var window = nullptr.cast<DuiWindowOpaque>();
    try {
      using((arena) {
        window = bindings.windowCreate(
          host,
          'Wheel'.toNativeUtf8(allocator: arena),
          160,
          80,
        );
        expect(window, isNot(nullptr), reason: bindings.lastError);
        if (window == nullptr) return;
        final windowId = bindings.windowGetId(window);
        expect(windowId, isNot(0));
        final systemWindow = windowFromId(windowId);
        expect(systemWindow, isNot(nullptr));

        // The desktop turns the wheel of the device the way the system asks,
        // and it tells the program that the value of the wheel is opposite to
        // the physical turn of the device. The value has to reach the window
        // as it is, or the scroll of the window turns it back and the
        // setting of the system is ignored.
        expect(
          _wheelDelta(
            bindings,
            host,
            sendMouseWheel,
            systemWindow,
            1,
            _flippedScroll,
          ),
          1,
          reason: 'the wheel of the system must keep the sign of the platform',
        );
        expect(
          _wheelDelta(
            bindings,
            host,
            sendMouseWheel,
            systemWindow,
            -2.5,
            _flippedScroll,
          ),
          -2.5,
          reason: 'the wheel of the system must keep the sign of the platform',
        );
        expect(
          _wheelDelta(
            bindings,
            host,
            sendMouseWheel,
            systemWindow,
            1,
            _normalScroll,
          ),
          1,
          reason: 'the wheel of the system must keep the sign of the platform',
        );
      });
    } finally {
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });
}

/// The function of SDL that finds the window of an id, or nothing when the
/// library of the system does not have it.
_WindowFromIdDart? _windowFromId(DynamicLibrary library) {
  try {
    return library.lookupFunction<_WindowFromIdNative, _WindowFromIdDart>(
      'SDL_GetWindowFromID',
    );
  } on ArgumentError {
    return null;
  }
}

/// The function of SDL that puts a wheel event into the queue of the events,
/// or nothing when the library of the system does not have it.
_SendMouseWheelDart? _sendMouseWheel(DynamicLibrary library) {
  try {
    return library.lookupFunction<_SendMouseWheelNative, _SendMouseWheelDart>(
      'SDL_SendMouseWheel',
    );
  } on ArgumentError {
    return null;
  }
}

/// The delta of the wheel that the window of the test receives.
double? _wheelDelta(
  NativeBindings bindings,
  Pointer<DuiHostOpaque> host,
  _SendMouseWheelDart sendMouseWheel,
  Pointer<Void> systemWindow,
  double value,
  int direction,
) {
  sendMouseWheel(0, systemWindow, 0, 0, value, direction);
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  while (DateTime.now().isBefore(deadline)) {
    double? delta;
    using((arena) {
      final event = bindings.nextEvent(host, arena);
      if (event != null && event.type == _mouseWheelEvent) {
        delta = event.height;
      }
    });
    if (delta != null) return delta;
  }
  return null;
}
