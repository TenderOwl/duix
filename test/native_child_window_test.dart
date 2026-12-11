@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// A child window belongs to its parent.
///
/// The child stands above the parent and goes away with it, so the window of
/// the system must know the parent of the child. The native part creates the
/// window with the parent of it and the modal flag, and the host of the
/// application asks the native part for a child when the window has a parent.
void main() {
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('a child window gets its own id', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    if (host == nullptr) return;

    var parent = nullptr.cast<DuiWindowOpaque>();
    var child = nullptr.cast<DuiWindowOpaque>();
    try {
      using((arena) {
        parent = bindings.windowCreate(
          host,
          'Parent window'.toNativeUtf8(allocator: arena),
          320,
          240,
        );
      });
      expect(parent, isNot(nullptr), reason: bindings.lastError);
      if (parent == nullptr) return;

      using((arena) {
        child = bindings.windowCreateChild(
          host,
          parent,
          'Child window'.toNativeUtf8(allocator: arena),
          200,
          160,
          0,
        );
      });
      expect(child, isNot(nullptr), reason: bindings.lastError);
      if (child == nullptr) return;

      expect(
        bindings.windowGetId(child),
        isNot(bindings.windowGetId(parent)),
        reason: 'The child window took the id of its parent.',
      );
    } finally {
      bindings.windowDestroy(host, child);
      bindings.windowDestroy(host, parent);
      bindings.hostDestroy(host);
    }
  });

  test('a child window draws its own frames', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    if (host == nullptr) return;

    var parent = nullptr.cast<DuiWindowOpaque>();
    var child = nullptr.cast<DuiWindowOpaque>();
    try {
      using((arena) {
        parent = bindings.windowCreate(
          host,
          'Parent window'.toNativeUtf8(allocator: arena),
          320,
          240,
        );
      });
      expect(parent, isNot(nullptr), reason: bindings.lastError);
      if (parent == nullptr) return;

      using((arena) {
        child = bindings.windowCreateChild(
          host,
          parent,
          'Child window'.toNativeUtf8(allocator: arena),
          200,
          160,
          1,
        );
      });
      expect(child, isNot(nullptr), reason: bindings.lastError);
      if (child == nullptr) return;

      // The parent stands on the screen first: the system keeps a child
      // hidden until the parent of it is on the screen.
      expect(bindings.windowBeginFrame(parent), 1, reason: bindings.lastError);
      expect(bindings.windowPresent(parent), 1, reason: bindings.lastError);
      expect(bindings.windowIsVisible(parent), 1);

      expect(bindings.windowBeginFrame(child), 1, reason: bindings.lastError);
      expect(bindings.windowPresent(child), 1, reason: bindings.lastError);
      expect(bindings.windowIsVisible(child), 1);
    } finally {
      bindings.windowDestroy(host, child);
      bindings.windowDestroy(host, parent);
      bindings.hostDestroy(host);
    }
  });

  test('a child window without a parent is refused', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    if (host == nullptr) return;

    try {
      using((arena) {
        final child = bindings.windowCreateChild(
          host,
          nullptr,
          'Child window'.toNativeUtf8(allocator: arena),
          200,
          160,
          0,
        );
        expect(child == nullptr, isTrue, reason: bindings.lastError);
      });
    } finally {
      bindings.hostDestroy(host);
    }
  });

  test('the host shows a window with a parent as a child of it', () async {
    final host = await SdlSkiaHost.initialize();
    final parent = Window(
      width: 320,
      height: 240,
      content: Label(text: 'Parent'),
    );
    final child = Window(
      width: 200,
      height: 160,
      content: Label(text: 'Child'),
    );
    try {
      await host.showWindow(parent);
      child.parent = parent;
      await host.showWindow(child);

      expect(parent.isOpen, isTrue);
      expect(child.isOpen, isTrue);
      expect(child.isChild, isTrue);
      expect(host.isOnScreen(parent), isTrue);
      expect(host.isOnScreen(child), isTrue);
    } finally {
      await host.closeWindow(child);
      await host.closeWindow(parent);
      host.dispose();
    }
  });

  test('a child window goes away with its parent', () async {
    final host = await SdlSkiaHost.initialize();
    final parent = Window(
      width: 320,
      height: 240,
      content: Label(text: 'Parent'),
    );
    final child = Window(
      width: 200,
      height: 160,
      content: Label(text: 'Child'),
    );
    try {
      await host.showWindow(parent);
      child.parent = parent;
      await host.showWindow(child);

      expect(child.isOpen, isTrue);

      await host.closeWindow(parent);

      expect(parent.isOpen, isFalse);
      expect(child.isOpen, isFalse);
      expect(host.isOnScreen(child), isFalse);
    } finally {
      await host.closeWindow(child);
      await host.closeWindow(parent);
      host.dispose();
    }
  });
}
