import 'dart:async';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../cursor.dart';
import '../drawable_image.dart';
import '../drawing.dart';
import '../events.dart';
import '../geometry.dart';
import '../path.dart';
import '../transform.dart';
import '../platform.dart';
import '../window.dart';
import 'accessibility.dart';
import 'file_reader.dart';
import 'native_bindings.dart';
import 'native_image.dart';
import 'native_text_layout.dart';

/// The event of the movement of the pointer in the ABI of the native part.
const int _pointerMoveEventType = 6;

final class _NativeWindowSession {
  _NativeWindowSession(this.pointer, this.id);

  static const _frameRateSampleMicros = 500000;

  final Pointer<DuiWindowOpaque> pointer;
  final int id;
  final Stopwatch frameRateStopwatch = Stopwatch()..start();
  bool open = true;
  int presentCount = 0;
  int frameRateWindowStart = 0;
  double? framesPerSecond;

  /// Whether the cache of the drawings is on in the native window. The window
  /// decides, and the native part is told only when the answer changes.
  bool? cacheEnabled;

  String get frameRateLabel {
    final value = framesPerSecond;
    return value == null ? '0.0 FPS' : '${value.toStringAsFixed(1)} FPS';
  }

  void sampleFrameRate() {
    final elapsed = frameRateStopwatch.elapsedMicroseconds;
    if (elapsed < _frameRateSampleMicros) return;
    final presented = presentCount + 1 - frameRateWindowStart;
    framesPerSecond = presented * Duration.microsecondsPerSecond / elapsed;
    frameRateWindowStart = presentCount + 1;
    frameRateStopwatch
      ..reset()
      ..start();
  }
}

final class NativeWindowDiagnostics {
  const NativeWindowDiagnostics({
    required this.gpu,
    required this.displayScale,
    required this.pixelDensity,
    required this.logicalWidth,
    required this.logicalHeight,
    required this.physicalWidth,
    required this.physicalHeight,
    required this.scheduledFrameCount,
    required this.layoutPassCount,
    required this.paintPassCount,
    required this.presentCount,
    required this.framesPerSecond,
  });

  /// Whether the window draws its frames with the GPU.
  ///
  /// The window draws on the raster path when this is false: the GPU path was
  /// turned off for the host, or the window could not draw with the GPU.
  final bool gpu;
  final double displayScale;
  final double pixelDensity;
  final double logicalWidth;
  final double logicalHeight;
  final int physicalWidth;
  final int physicalHeight;
  final int scheduledFrameCount;
  final int layoutPassCount;
  final int paintPassCount;
  final int presentCount;
  final double? framesPerSecond;

  int get renderFrameCount => paintPassCount;

  @override
  String toString() {
    return 'Native diagnostics: path=${gpu ? 'gpu' : 'raster'}, '
        'displayScale=$displayScale, '
        'pixelDensity=$pixelDensity, '
        'logical=${logicalWidth}x$logicalHeight, '
        'physical=${physicalWidth}x$physicalHeight, '
        'scheduled=$scheduledFrameCount, layout=$layoutPassCount, '
        'painted=$paintPassCount, presented=$presentCount, '
        'fps=${framesPerSecond?.toStringAsFixed(1) ?? '--'}';
  }
}

/// The time the host waits for an event of the system.
///
/// A frame that is waiting must not stop the events: the message queue of the
/// system has to be pumped every round, or the window of the system stops
/// answering while the toolkit paints every frame — a pulsing default button
/// keeps a frame waiting all the time. The wait is empty in that case: the
/// queue is pumped and the round goes on.
Duration eventWaitTime({
  required bool frameScheduled,
  required Duration timeout,
}) => frameScheduled ? Duration.zero : timeout;

final class SdlSkiaHost
    implements
        NativeHost,
        TextInputHandler,
        ClipboardHandler,
        FileDialogHandler,
        WindowFrameHandler {
  SdlSkiaHost._(this.bindings, {required this.diagnosticsEnabled})
    : _host = bindings.hostCreate() {
    if (_host == nullptr) {
      throw StateError('Could not create SDL host: ${bindings.lastError}');
    }
    _liveResizeCallable = NativeCallable<LiveResizeCallbackNative>.isolateLocal(
      _handleLiveResize,
    );
    if (bindings.hostSetLiveResizeCallback(
          _host,
          _liveResizeCallable.nativeFunction,
          nullptr,
        ) ==
        0) {
      final error = bindings.lastError;
      _liveResizeCallable.close();
      bindings.hostDestroy(_host);
      throw StateError('Could not register SDL resize callback: $error');
    }
  }

  final NativeBindings bindings;
  late final textLayoutFactory = NativeTextLayoutFactory(bindings);
  late final imageFactory = NativeImageFactory(bindings);
  final bool diagnosticsEnabled;
  final Pointer<DuiHostOpaque> _host;
  late final NativeCallable<LiveResizeCallbackNative> _liveResizeCallable;
  final _sessions = <Window, _NativeWindowSession>{};
  final _windowsById = <int, Window>{};
  Object? _nativeCallbackError;
  StackTrace? _nativeCallbackStack;
  bool _disposed = false;

  /// Creates the native host of the process.
  ///
  /// SDL has a single global event queue, so only one native host may exist
  /// per process: a second host, for example in another isolate, would steal
  /// the events of the first one. The host owns any number of windows, and it
  /// is released again by [dispose].
  ///
  /// The native library is looked up inside the installed package first, so an
  /// application that depends on the package finds it without building
  /// anything. A compiled executable keeps no package configuration, and the
  /// library has to sit next to the executable there; the `duix:setup_native`
  /// executable of the package copies it.
  static Future<SdlSkiaHost> initialize({
    String? libraryPath,
    bool diagnosticsEnabled = false,
  }) async {
    return SdlSkiaHost._(
      await NativeBindings.openAsync(libraryPath: libraryPath),
      diagnosticsEnabled: diagnosticsEnabled,
    );
  }

  bool isOpen(Window window) => _sessions[window]?.open ?? false;

  /// Whether the windows that are made from now on may draw with the GPU.
  ///
  /// The environment answers this question when the host is made: `DUIX_GPU=0`
  /// asks for the raster path. A caller may replace the answer, which lets an
  /// application or a test choose the path of a window. The windows that are
  /// already open keep the path they were made with, so the answer has to be
  /// set before the first window is shown.
  void setGpuEnabled({required bool enabled}) {
    _checkNotDisposed();
    if (bindings.hostSetGpuEnabled(_host, enabled ? 1 : 0) == 0) {
      throw StateError('Could not set the GPU path: ${bindings.lastError}');
    }
  }

  /// Whether the window draws its frames with the GPU.
  ///
  /// The answer is false for a window that draws on the raster path. A window
  /// whose GPU device is lost goes back to the raster path on its next frame,
  /// so the answer changes with that frame.
  bool isGpuWindow(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return false;
    return bindings.windowIsGpu(session.pointer) == 1;
  }

  /// Makes the window cover the display it stands on, or brings it back to
  /// the window with the size it had before.
  ///
  /// The size of the pixels of the window changes with the mode, so the next
  /// frame paints the whole window again. A window that is not open keeps its
  /// mode.
  void setFullscreen(Window window, {required bool enabled}) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    if (bindings.windowSetFullscreen(session.pointer, enabled ? 1 : 0) == 0) {
      throw StateError(
        'Could not change the fullscreen mode: ${bindings.lastError}',
      );
    }
  }

  /// Whether the window covers the display it stands on.
  bool isFullscreen(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return false;
    return bindings.windowIsFullscreen(session.pointer) == 1;
  }

  /// Moves the window to a place of the desktop.
  ///
  /// The place stands in the coordinates of the desktop, as [displayBounds]
  /// tells them. The system answers with an event when the window comes to
  /// another display, and the next frame paints the window for the scale of
  /// that display. A window that is not open keeps its place.
  void setPosition(Window window, {required int x, required int y}) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    bindings.moveWindow(session.pointer, x, y);
  }

  /// The place of the window in the coordinates of the desktop.
  (int, int) positionOf(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return (0, 0);
    return using((arena) => bindings.windowPosition(session.pointer, arena));
  }

  /// The index of the display the window stands on, or -1 when the window is
  /// not open.
  int displayOf(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return -1;
    return bindings.windowDisplayIndex(session.pointer);
  }

  /// The number of the displays of the system.
  int get displayCount {
    _checkNotDisposed();
    return bindings.displayCount(_host);
  }

  /// The bounds of a display in the coordinates of the desktop.
  Rect displayBounds(int index) {
    _checkNotDisposed();
    return using((arena) {
      final bounds = bindings.displayBounds(_host, index, arena);
      return Rect.fromLTWH(
        bounds.left,
        bounds.top,
        bounds.width,
        bounds.height,
      );
    });
  }

  /// Whether the window of the host is on the screen.
  ///
  /// A native window is created hidden and is shown together with its first
  /// frame, so the window of the system never appears without content.
  bool isOnScreen(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return false;
    return bindings.windowIsVisible(session.pointer) == 1;
  }

  /// The native handle of an open window.
  ///
  /// The handle gives access to the native state of the window, for example
  /// the published semantics tree.
  Pointer<DuiWindowOpaque> nativeHandle(Window window) {
    final session = _sessions[window];
    if (session == null) {
      throw StateError('The window is not open.');
    }
    return session.pointer;
  }

  NativeWindowDiagnostics? diagnosticsFor(Window window) {
    if (!diagnosticsEnabled) return null;
    final session = _sessions[window];
    if (session == null || !session.open) return null;
    return using((arena) {
      final metrics = bindings.windowMetrics(session.pointer, arena);
      return NativeWindowDiagnostics(
        gpu: bindings.windowIsGpu(session.pointer) == 1,
        displayScale: metrics.displayScale,
        pixelDensity: metrics.pixelDensity,
        logicalWidth: window.logicalSize.width,
        logicalHeight: window.logicalSize.height,
        physicalWidth: metrics.physicalWidth,
        physicalHeight: metrics.physicalHeight,
        scheduledFrameCount: window.scheduledFrameCount,
        layoutPassCount: window.layoutPassCount,
        paintPassCount: window.paintPassCount,
        presentCount: session.presentCount,
        framesPerSecond: session.framesPerSecond,
      );
    });
  }

  /// The counters of the cache of the drawings of the window.
  ///
  /// The counters tell how the backend keeps the drawings of the shapes: how
  /// many shapes it drew, how many of them took their drawing from the cache
  /// and how many it had to draw at once, because their drawing does not fit
  /// the cache. The counters are kept since the window was made, so a caller
  /// can watch the cache by taking the counters twice.
  NativeShapeCacheStats? shapeCacheStatsFor(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return null;
    return using((arena) => bindings.shapeCacheStats(session.pointer, arena));
  }

  @override
  Future<void> showWindow(Window window) async {
    _checkNotDisposed();
    if (isOpen(window)) return;
    window.textLayoutFactory = textLayoutFactory;
    window.imageFactory = imageFactory;
    window.fileReader = const IoFileReader();
    final title = window.title.toNativeUtf8();
    try {
      // A window with a parent is a child of it: the child stands above the
      // parent and goes away with it.
      final parent = window.parent;
      final parentSession = parent == null ? null : _sessions[parent];
      // A window without the frame of the system draws the frame of its own,
      // so it draws into a buffer that keeps the alpha of every pixel: the
      // corners of the window can be round and smooth, and the desktop shows
      // through them. The system of the window needs to know it when the
      // window is made, so the answer cannot change later.
      final transparent = window.wantsTransparentFrame;
      final pointer = parentSession != null && parentSession.open
          ? bindings.windowCreateChild(
              _host,
              parentSession.pointer,
              title,
              window.logicalSize.width.round(),
              window.logicalSize.height.round(),
              window.isModal ? 1 : 0,
              transparent ? 1 : 0,
            )
          : bindings.windowCreate(
              _host,
              title,
              window.logicalSize.width.round(),
              window.logicalSize.height.round(),
              transparent ? 1 : 0,
            );
      if (pointer == nullptr) {
        throw StateError('Could not create SDL window: ${bindings.lastError}');
      }
      final id = bindings.windowGetId(pointer);
      _sessions[window] = _NativeWindowSession(pointer, id);
      _windowsById[id] = window;
      window.textInputHandler = this;
      window.clipboardHandler = this;
      window.fileDialogHandler = this;
      window.frameHandler = this;
      window.platform = _platformFamily();
      // The window asks the system about every point of the pointer that
      // stands over it, so the regions of the drag and the border of the
      // resize work from the first frame.
      bindings.windowStartDrag(pointer);
      if (!window.hasSystemFrame) bindings.windowSetBordered(pointer, 0);
      // The corners of the window are cut by the alpha of the frame, so the
      // window hears about the radius of them even before its first frame.
      final radius = window.resolvedCornerRadius;
      if (radius > 0) bindings.setCornerRadius(pointer, radius);
      // The frame paints the background of the window, so it hears about the
      // smoothing of the corners as well.
      final smoothing = window.resolvedCornerSmoothing;
      if (smoothing > 0) bindings.setCornerSmoothing(pointer, smoothing);
      if (window.resizeBorder > 0) {
        bindings.windowSetResizeBorder(pointer, window.resizeBorder);
      }
      if (window.dragRegions.isNotEmpty) {
        _pushDragRegions(window, window.dragRegions);
      }
      window.cursorHandler = (cursor) => _setCursor(window, cursor);
      window.titleHandler = (title) => _setTitle(window, title);
      window.closeHandler = (target) => _closeSessionOf(target);
      window.setFrameRequestHandler(_wakeUp);
      await window.show();
      presentWindow(window);
    } finally {
      calloc.free(title);
    }
  }

  /// Shows the shape of the pointer of the mouse in the system.
  void _setCursor(Window window, Cursor cursor) {
    final session = _sessions[window];
    if (session == null) return;
    bindings.windowSetCursor(session.pointer, cursor.index);
  }

  /// Puts the title of the window into the system while the window stands.
  void _setTitle(Window window, String title) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    final text = title.toNativeUtf8();
    try {
      bindings.windowSetTitle(session.pointer, text);
    } finally {
      calloc.free(text);
    }
  }

  /// The family of the system the host runs on.
  PlatformFamily _platformFamily() => switch (bindings.platform()) {
    1 => PlatformFamily.macOS,
    2 => PlatformFamily.windows,
    3 => PlatformFamily.linux,
    _ => PlatformFamily.other,
  };

  @override
  void setWindowBordered(Window window, bool bordered) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    bindings.windowSetBordered(session.pointer, bordered ? 1 : 0);
  }

  @override
  void setWindowDragRegions(Window window, List<Rect> regions) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    _pushDragRegions(window, regions);
  }

  /// Tells the native part the regions of the window that the user may drag
  /// the window by.
  void _pushDragRegions(Window window, List<Rect> regions) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    if (regions.isEmpty) {
      bindings.windowSetDragRegions(session.pointer, nullptr, 0);
      return;
    }
    final rects = calloc<Double>(regions.length * 4);
    try {
      for (var index = 0; index < regions.length; index++) {
        final region = regions[index];
        rects[index * 4] = region.left;
        rects[index * 4 + 1] = region.top;
        rects[index * 4 + 2] = region.width;
        rects[index * 4 + 3] = region.height;
      }
      bindings.windowSetDragRegions(session.pointer, rects, regions.length);
    } finally {
      calloc.free(rects);
    }
  }

  @override
  void setWindowResizeBorder(Window window, double thickness) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    bindings.windowSetResizeBorder(session.pointer, thickness);
  }

  @override
  void setWindowCornerRadius(Window window, double radius) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    bindings.setCornerRadius(session.pointer, radius);
  }

  @override
  void setWindowCornerSmoothing(Window window, double smoothing) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    bindings.setCornerSmoothing(session.pointer, smoothing);
  }

  @override
  void minimizeWindow(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    bindings.windowMinimize(session.pointer);
  }

  @override
  void maximizeWindow(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    bindings.windowMaximize(session.pointer);
  }

  @override
  void restoreWindow(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    bindings.windowRestore(session.pointer);
  }

  @override
  bool isWindowMaximized(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return false;
    return bindings.windowIsMaximized(session.pointer) != 0;
  }

  @override
  Future<void> closeWindow(Window window) async {
    // The children of the window go away with it, so the program does not
    // leave a window of the system without a parent.
    _closeSession(window);
  }

  @override
  Future<void> runWindow(Window window) async {
    await showWindow(window);
    try {
      // The loop lives while any window of the host stands open: a child
      // window keeps the program alive after the main window is closed.
      while (_hasOpenWindow()) {
        waitForEvent(window);
        _presentOpenWindows();
        // The loop has to give the Dart event loop a chance to run, otherwise
        // a timer that invalidates the window would never fire.
        await Future<void>.delayed(Duration.zero);
      }
    } finally {
      await closeWindow(window);
    }
  }

  /// Whether any window of the host stands open.
  bool _hasOpenWindow() {
    for (final session in _sessions.values) {
      if (session.open) return true;
    }
    return false;
  }

  /// Whether any window of the host waits for a frame.
  bool _hasScheduledFrame() {
    for (final entry in _sessions.entries) {
      if (entry.value.open && entry.key.frameScheduled) return true;
    }
    return false;
  }

  /// Draws the frame of every window that stands open.
  void _presentOpenWindows() {
    for (final window in _sessions.keys.toList()) {
      presentWindow(window);
    }
  }

  @override
  void startTextInput(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    if (bindings.windowStartTextInput(session.pointer) == 0) {
      throw StateError('Could not start SDL text input: ${bindings.lastError}');
    }
  }

  @override
  void stopTextInput(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    if (bindings.windowStopTextInput(session.pointer) == 0) {
      throw StateError('Could not stop SDL text input: ${bindings.lastError}');
    }
  }

  bool isTextInputActive(Window window) {
    final session = _sessions[window];
    if (session == null || !session.open) return false;
    final result = bindings.windowTextInputActive(session.pointer);
    if (result < 0) {
      throw StateError('Could not query SDL text input: ${bindings.lastError}');
    }
    return result == 1;
  }

  @override
  void setTextInputArea(Window window, Rect area, double cursorX) {
    final session = _sessions[window];
    if (session == null || !session.open) return;
    if (bindings.windowSetTextInputArea(
          session.pointer,
          area.left,
          area.top,
          area.width,
          area.height,
          cursorX,
        ) ==
        0) {
      throw StateError(
        'Could not set SDL text input area: ${bindings.lastError}',
      );
    }
  }

  @override
  String? readClipboardText() => bindings.readClipboardText();

  @override
  bool writeClipboardText(String text) => bindings.writeClipboardText(text);

  @override
  bool hasClipboardData(String mimeType) => bindings.hasClipboardData(mimeType);

  @override
  Uint8List? readClipboardData(String mimeType) =>
      bindings.readClipboardData(mimeType);

  @override
  bool writeClipboardData(Map<String, List<int>> formats) =>
      bindings.writeClipboardData(formats);

  @override
  List<String> readClipboardMimeTypes() => bindings.readClipboardMimeTypes();

  @override
  bool clearClipboard() => bindings.clearClipboard();

  @override
  Future<String?> showOpenFileDialog(
    Window? parent, {
    String? title,
    String? initialDirectory,
    List<FileDialogFilter> filters = const [],
  }) async {
    final session = parent == null ? null : _sessions[parent];
    if (parent != null && (session == null || !session.open)) return null;
    return bindings.openFileDialog(
      session?.pointer ?? nullptr,
      title: title,
      initialDirectory: initialDirectory,
      filters: filters,
    );
  }

  @override
  Future<String?> showSaveFileDialog(
    Window? parent, {
    String? title,
    String? initialDirectory,
    String? defaultName,
    List<FileDialogFilter> filters = const [],
  }) async {
    final session = parent == null ? null : _sessions[parent];
    if (parent != null && (session == null || !session.open)) return null;
    return bindings.saveFileDialog(
      session?.pointer ?? nullptr,
      title: title,
      initialDirectory: initialDirectory,
      defaultName: defaultName,
      filters: filters,
    );
  }

  void pumpEvents() {
    _checkNotDisposed();
    _throwNativeCallbackError();
    using((arena) {
      while (true) {
        final event = bindings.nextEvent(_host, arena);
        if (event == null) break;
        _dispatchEvent(event);
      }
    });
    _throwNativeCallbackError();
  }

  /// Waits for SDL input while periodically returning control to Dart timers.
  ///
  /// The events of the system are served even when a frame is waiting: the
  /// message queue of the system has to be pumped every round, or the window
  /// of the system stops answering while the toolkit paints every frame.
  ///
  /// Every event that waits is served in one round. A mouse that moves fast
  /// leaves a hundred events in the queue of the system, and a round that
  /// serves them one by one paints a frame for every one of them. The window
  /// then falls behind the pointer, and the scroll and the drag of a slider
  /// come late.
  void waitForEvent(
    Window window, {
    Duration timeout = const Duration(milliseconds: 16),
  }) {
    _checkNotDisposed();
    _throwNativeCallbackError();
    if (!_hasOpenWindow()) return;
    final wait = eventWaitTime(
      frameScheduled: _hasScheduledFrame(),
      timeout: timeout,
    );
    final timeoutMs = wait.inMilliseconds;
    if (timeoutMs < -1) {
      throw ArgumentError.value(wait, 'timeout', 'Must be -1 or greater.');
    }
    using((arena) {
      final event = bindings.waitEvent(_host, arena, timeoutMs: timeoutMs);
      if (event == null) return;
      _serveEvents(arena, event);
    });
    _throwNativeCallbackError();
  }

  /// Serves an event of the system and every event that waits after it.
  ///
  /// The movements of the pointer are joined: only the last place of the
  /// pointer matters, and a pointer that moved while the toolkit was busy
  /// leaves one event instead of a hundred. Every other event keeps its place
  /// in the order, so a press that comes after a movement is still served
  /// after it.
  void _serveEvents(Arena arena, NativeEvent first) {
    NativeEvent? movement;
    var event = first;
    while (true) {
      if (event.type == _pointerMoveEventType) {
        movement = event;
      } else {
        if (movement != null) {
          _dispatchEvent(movement);
          movement = null;
        }
        _dispatchEvent(event);
      }
      final next = bindings.nextEvent(_host, arena);
      if (next == null) break;
      event = next;
    }
    if (movement != null) _dispatchEvent(movement);
  }

  void _wakeUp() {
    if (!_disposed) bindings.wakeUp(_host);
  }

  void presentWindow(Window window) {
    _checkNotDisposed();
    _throwNativeCallbackError();
    final session = _sessions[window];
    if (session == null ||
        !session.open ||
        !window.isVisible ||
        !window.frameScheduled) {
      return;
    }
    window.updateDevicePixelRatio(
      bindings.windowGetContentScale(session.pointer),
    );
    if (session.cacheEnabled != window.cacheEnabled) {
      final enabled = window.cacheEnabled;
      session.cacheEnabled = enabled;
      bindings.windowSetCacheEnabled(session.pointer, enabled ? 1 : 0);
    }
    bindings.windowSetBackground(
      session.pointer,
      window.resolvedBackground.value,
    );
    _setDamage(session.pointer, window);
    final begun = bindings.windowBeginFrame(session.pointer);
    if (begun == 0) {
      throw StateError('Could not begin native frame: ${bindings.lastError}');
    }
    if (begun == 2) {
      // The pixels of the window are gone, so the frame paints the whole
      // window and not only the region that changed.
      window.paintWholeWindow();
    }
    try {
      final context = NativeDrawingContext(bindings, session.pointer);
      window.renderFrame(context);
      publishAccessibilityTree(bindings, session.pointer, window.semanticsTree);
      if (diagnosticsEnabled) {
        session.sampleFrameRate();
        _drawFrameRateOverlay(window, session, context);
      }
    } finally {
      if (bindings.windowPresent(session.pointer) == 0) {
        throw StateError(
          'Could not present native frame: ${bindings.lastError}',
        );
      }
      session.presentCount++;
    }
  }

  /// Changes the size of the window of the system.
  ///
  /// The size stands in the units of the content of the window. The window of
  /// the system answers with a resize event, so the toolkit takes the new size
  /// and paints the window again. The method returns before the window of the
  /// system answers: the caller waits for the frame of the new size.
  void resizeWindow(Window window, double width, double height) {
    _checkNotDisposed();
    _throwNativeCallbackError();
    final session = _sessions[window];
    if (session == null || !session.open) {
      throw StateError('The window of the host is not open.');
    }
    final logicalWidth = width.round();
    final logicalHeight = height.round();
    if (logicalWidth <= 0 || logicalHeight <= 0) {
      throw ArgumentError('The size of the window must be greater than zero.');
    }
    if (bindings.windowSetSize(session.pointer, logicalWidth, logicalHeight) ==
        0) {
      throw StateError(
        'Could not resize the native window: ${bindings.lastError}',
      );
    }
  }

  /// Names the region of the window that the frame has to paint.
  ///
  /// The region stands in the pixels of the window. An empty region paints the
  /// whole window, so a window that has nothing to repaint stays whole.
  void _setDamage(Pointer<DuiWindowOpaque> pointer, Window window) {
    final damage = window.takePaintDamage();
    if (damage == null) {
      bindings.windowSetDamage(pointer, 0, 0, 0, 0);
      return;
    }
    final scale = window.devicePixelRatio;
    final left = (damage.left * scale).floor();
    final top = (damage.top * scale).floor();
    final right = (damage.right * scale).ceil();
    final bottom = (damage.bottom * scale).ceil();
    bindings.windowSetDamage(pointer, left, top, right, bottom);
  }

  void _drawFrameRateOverlay(
    Window window,
    _NativeWindowSession session,
    DrawingContext context,
  ) {
    final windowWidth = window.logicalSize.width;
    context.drawRect(
      Rect.fromLTWH(windowWidth - 104, 8, 96, 26),
      const Paint(Color(0xCC000000)),
    );
    context.drawText(
      session.frameRateLabel,
      Point(windowWidth - 16, 13),
      fontSize: 12,
      color: Color.white,
      alignment: TextAlignment.end,
    );
  }

  void _handleLiveResize(
    Pointer<Void> userData,
    int windowId,
    double width,
    double height,
  ) {
    if (_disposed) return;
    final window = _windowsById[windowId];
    if (window == null || !isOpen(window)) return;
    try {
      window.resize(width, height);
      // Live expose can repeat the current size but still requires a frame.
      window.requestFrame();
      presentWindow(window);
    } catch (error, stackTrace) {
      // Dart exceptions must not unwind through the SDL C callback.
      _nativeCallbackError ??= error;
      _nativeCallbackStack ??= stackTrace;
    }
  }

  void _throwNativeCallbackError() {
    final error = _nativeCallbackError;
    if (error == null) return;
    final stackTrace = _nativeCallbackStack ?? StackTrace.current;
    _nativeCallbackError = null;
    _nativeCallbackStack = null;
    Error.throwWithStackTrace(error, stackTrace);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    bindings.hostSetLiveResizeCallback(_host, nullptr, nullptr);
    for (final window in _sessions.keys.toList()) {
      // The host goes away, so the program cannot keep a window of it.
      window.onCloseRequested = null;
      _closeSession(window);
    }
    bindings.hostDestroy(_host);
    _liveResizeCallable.close();
  }

  void _dispatchEvent(NativeEvent event) {
    if (event.type == 1) {
      for (final window in _sessions.keys.toList()) {
        _closeSession(window);
      }
      return;
    }

    if (event.type == 11 && event.windowId == 0) {
      // A display of the system changed, so every window paints itself whole
      // for the scale of the display it stands on. The native part keeps the
      // size of the content of a window, so a window whose pixels change says
      // so with an event of a resize.
      for (final window in _sessions.keys.toList()) {
        if (isOpen(window)) window.requestFrame();
      }
      return;
    }

    final window = _windowsById[event.windowId];
    if (window == null || !isOpen(window)) return;
    switch (event.type) {
      case 2:
        _closeSession(window);
      case 3:
        window.resize(event.width, event.height);
      case 4:
        window.dispatchPointerDown(
          Point(event.x, event.y),
          button: _pointerButton(event.keyCode),
          shiftPressed: _shiftPressed(event.modifiers),
          controlPressed: _controlPressed(event.modifiers),
          metaPressed: _metaPressed(event.modifiers),
          altPressed: _altPressed(event.modifiers),
        );
      case 5:
        window.dispatchPointerUp(
          Point(event.x, event.y),
          button: _pointerButton(event.keyCode),
          shiftPressed: _shiftPressed(event.modifiers),
          controlPressed: _controlPressed(event.modifiers),
          metaPressed: _metaPressed(event.modifiers),
          altPressed: _altPressed(event.modifiers),
        );
      case 6:
        window.dispatchPointerMove(
          Point(event.x, event.y),
          shiftPressed: _shiftPressed(event.modifiers),
          controlPressed: _controlPressed(event.modifiers),
          metaPressed: _metaPressed(event.modifiers),
          altPressed: _altPressed(event.modifiers),
        );
      case 7:
        final text = event.text;
        if (text != null) window.dispatchTextInput(text);
      case 8:
        window.dispatchKeyDown(
          _keyName(event.keyCode),
          shiftPressed: _shiftPressed(event.modifiers),
          controlPressed: _controlPressed(event.modifiers),
          metaPressed: _metaPressed(event.modifiers),
          altPressed: _altPressed(event.modifiers),
          physicalKeyCode: event.scanCode,
          logicalKeyCode: event.keyCode,
        );
      case 9:
        final text = event.text;
        if (text != null) {
          window.dispatchTextEditing(
            text,
            compositionStart: event.compositionStart,
            compositionLength: event.compositionLength,
          );
        }
      case 10:
        window.dispatchMouseWheel(
          Point(event.x, event.y),
          deltaX: event.width,
          deltaY: event.height,
        );
      case 11:
        // The window stands on another display. The native part brings the
        // size of its pixels to the scale of that display, so the content
        // keeps the size it had, and the next frame paints the window whole.
        if (event.width > 0 && event.height > 0) {
          window.resize(event.width, event.height);
        }
        window.requestFrame();
    }
  }

  void _closeSession(Window window) {
    // The program can keep the window open, and then the session of the window
    // stays with it.
    if (!window.close()) return;
    _destroySession(window);
    // The children of the window go away with it.
    for (final child in _sessions.keys.toList()) {
      if (identical(child.parent, window)) _closeSession(child);
    }
    window.textInputHandler = null;
    window.clipboardHandler = null;
    window.fileDialogHandler = null;
    window.cursorHandler = null;
    window.titleHandler = null;
    window.setFrameRequestHandler(null);
  }

  /// Closes the session of the window that the program closed.
  ///
  /// The program has answered the question of the close already, so the
  /// session of the window goes away without asking again. The window of the
  /// system goes away with it, so the loop of the program ends instead of
  /// spinning on a window that is not there any more.
  void _closeSessionOf(Window window) {
    _destroySession(window);
    // The children of the window go away with it.
    for (final child in _sessions.keys.toList()) {
      if (identical(child.parent, window)) _closeSession(child);
    }
    window.textInputHandler = null;
    window.clipboardHandler = null;
    window.fileDialogHandler = null;
    window.cursorHandler = null;
    window.titleHandler = null;
    window.closeHandler = null;
    window.setFrameRequestHandler(null);
  }

  void _destroySession(Window window) {
    final session = _sessions.remove(window);
    if (session == null || !session.open) return;
    session.open = false;
    _windowsById.remove(session.id);
    bindings.windowDestroy(_host, session.pointer);
  }

  void _checkNotDisposed() {
    if (_disposed) throw StateError('The SDL host is disposed.');
  }
}

PointerButton _pointerButton(int button) => switch (button) {
  2 => PointerButton.middle,
  3 => PointerButton.secondary,
  _ => PointerButton.primary,
};

/// Whether the Shift key was held down.
///
/// The bits are the ones of SDL_Keymod: the left and the right Shift.
bool _shiftPressed(int modifiers) => modifiers & 0x0003 != 0;

/// Whether the Control key was held down.
bool _controlPressed(int modifiers) => modifiers & 0x00C0 != 0;

/// Whether the Meta key was held down.
///
/// The Meta key is the Command key of Mac OS X and the Windows key.
bool _metaPressed(int modifiers) => modifiers & 0x0C00 != 0;

/// Whether the Alt key was held down.
///
/// The Alt key is the Option key of Mac OS X.
bool _altPressed(int modifiers) => modifiers & 0x0300 != 0;

/// The name of a key of SDL, the way the rest of the library names it.
///
/// The letters and the digits keep their own names, so a hotkey of `Ctrl+S`
/// finds the key of the letter. The named keys of SDL get their names here:
/// the letters of the names of the keys of the system are the names of the
/// keys of the library.
String _keyName(int keyCode) {
  if (keyCode >= 0x00000061 && keyCode <= 0x0000007A) {
    // The letters of the Latin keyboard.
    return String.fromCharCode(keyCode);
  }
  if (keyCode >= 0x00000030 && keyCode <= 0x00000039) {
    // The digits of the Latin keyboard.
    return String.fromCharCode(keyCode);
  }
  if (keyCode >= 0x4000003A && keyCode <= 0x40000045) {
    // The function keys.
    return 'f${keyCode - 0x4000003A + 1}';
  }
  return switch (keyCode) {
    0x00000008 => 'backspace',
    0x00000009 => 'tab',
    0x0000000C => 'clear',
    0x0000000D => 'enter',
    0x0000001B => 'escape',
    0x00000020 => 'space',
    0x00000021 => 'exclam',
    0x00000022 => 'quotedbl',
    0x00000023 => 'numbersign',
    0x00000024 => 'dollar',
    0x00000025 => 'percent',
    0x00000026 => 'ampersand',
    0x00000027 => 'quote',
    0x00000028 => 'leftparen',
    0x00000029 => 'rightparen',
    0x0000002A => 'asterisk',
    0x0000002B => 'plus',
    0x0000002C => 'comma',
    0x0000002D => 'minus',
    0x0000002E => 'period',
    0x0000002F => 'slash',
    0x0000003A => 'colon',
    0x0000003B => 'semicolon',
    0x0000003C => 'less',
    0x0000003D => 'equals',
    0x0000003E => 'greater',
    0x0000003F => 'question',
    0x00000040 => 'at',
    0x0000005B => 'leftbracket',
    0x0000005C => 'backslash',
    0x0000005D => 'rightbracket',
    0x0000005E => 'caret',
    0x0000005F => 'underscore',
    0x00000060 => 'backquote',
    0x0000007B => 'leftbrace',
    0x0000007C => 'pipe',
    0x0000007D => 'rightbrace',
    0x0000007E => 'asciitilde',
    0x0000007F => 'delete',
    0x40000046 => 'print',
    0x40000047 => 'scrolllock',
    0x40000048 => 'pause',
    0x40000049 => 'insert',
    0x4000004A => 'home',
    0x4000004B => 'pageup',
    0x4000004D => 'end',
    0x4000004E => 'pagedown',
    0x4000004F => 'right',
    0x40000050 => 'left',
    0x40000051 => 'down',
    0x40000052 => 'up',
    0x40000053 => 'numlockclear',
    0x40000054 => 'divide',
    0x40000055 => 'multiply',
    0x40000056 => 'kpminus',
    0x40000057 => 'kpplus',
    0x40000058 => 'kpenter',
    0x400000E0 => 'leftctrl',
    0x400000E1 => 'leftshift',
    0x400000E2 => 'leftalt',
    0x400000E3 => 'leftgui',
    0x400000E4 => 'rightctrl',
    0x400000E5 => 'rightshift',
    0x400000E6 => 'rightalt',
    0x400000E7 => 'rightgui',
    _ => keyCode.toString(),
  };
}

final class NativeDrawingContext implements NativeTextDrawingContext {
  NativeDrawingContext(this.bindings, this.window);

  final NativeBindings bindings;
  @override
  final Pointer<DuiWindowOpaque> window;

  final _alphas = <double>[1];

  /// The transparency that stands right now.
  double get _alpha => _alphas.last;

  @override
  double get currentOpacity => _alpha;

  @override
  void pushClipRect(Rect rect) {
    bindings.pushClipRect(window, rect.left, rect.top, rect.width, rect.height);
  }

  @override
  void pushClipRRect(Rect rect, double radiusX, double radiusY) {
    bindings.pushClipRRect(
      window,
      rect.left,
      rect.top,
      rect.width,
      rect.height,
      radiusX,
      radiusY,
    );
  }

  @override
  void pushClipSquircle(
    Rect rect,
    double radiusX,
    double radiusY,
    double smoothing,
  ) {
    bindings.pushClipSquircle(
      window,
      rect.left,
      rect.top,
      rect.width,
      rect.height,
      radiusX,
      radiusY,
      smoothing,
    );
  }

  @override
  void popClip() => bindings.popClip(window);

  @override
  void pushOpacity(double opacity) {
    // The transparencies of the contexts that stand above each other multiply
    // each other, so the whole tree fades at once.
    _alphas.add(_alphas.last * opacity);
  }

  @override
  void pushTransform(Transform transform, {Point origin = Point.zero}) {
    bindings.pushTransform(window, transform.matrixAbout(origin));
  }

  @override
  void popTransform() {
    bindings.popTransform(window);
  }

  @override
  void popOpacity() {
    if (_alphas.length > 1) _alphas.removeLast();
  }

  @override
  void drawRect(Rect rect, Paint paint) {
    final nativePaint = calloc<DuiPaintStruct>();
    try {
      _fillPaint(nativePaint.ref, paint);
      bindings.drawRect(
        window,
        rect.left,
        rect.top,
        rect.width,
        rect.height,
        nativePaint,
      );
    } finally {
      calloc.free(nativePaint);
    }
  }

  @override
  void drawRoundedRect(Rect rect, double radiusX, double radiusY, Paint paint) {
    final nativePaint = calloc<DuiPaintStruct>();
    try {
      _fillPaint(nativePaint.ref, paint);
      bindings.drawRoundedRect(
        window,
        rect.left,
        rect.top,
        rect.width,
        rect.height,
        radiusX,
        radiusY,
        nativePaint,
      );
    } finally {
      calloc.free(nativePaint);
    }
  }

  @override
  void drawSquircleRect(
    Rect rect,
    double radiusX,
    double radiusY,
    double smoothing,
    Paint paint,
  ) {
    final nativePaint = calloc<DuiPaintStruct>();
    try {
      _fillPaint(nativePaint.ref, paint);
      bindings.drawSquircleRect(
        window,
        rect.left,
        rect.top,
        rect.width,
        rect.height,
        radiusX,
        radiusY,
        smoothing,
        nativePaint,
      );
    } finally {
      calloc.free(nativePaint);
    }
  }

  @override
  void drawLine(Point from, Point to, Paint paint) {
    final nativePaint = calloc<DuiPaintStruct>();
    try {
      _fillPaint(nativePaint.ref, paint);
      bindings.drawLine(window, from.x, from.y, to.x, to.y, nativePaint);
    } finally {
      calloc.free(nativePaint);
    }
  }

  @override
  void drawPath(Path path, Paint paint) {
    final commands = path.commands;
    if (commands.isEmpty) return;
    final nativeCommands = calloc<DuiPathCommandStruct>(commands.length);
    final nativePaint = calloc<DuiPaintStruct>();
    try {
      for (var index = 0; index < commands.length; index++) {
        final command = commands[index];
        final target = nativeCommands[index];
        target
          ..operation = command.type.index
          ..x1 = command.x1
          ..y1 = command.y1
          ..x2 = command.x2
          ..y2 = command.y2
          ..x3 = command.x3
          ..y3 = command.y3;
      }
      _fillPaint(nativePaint.ref, paint);
      bindings.drawPath(window, nativeCommands, commands.length, nativePaint);
    } finally {
      calloc.free(nativeCommands);
      calloc.free(nativePaint);
    }
  }

  /// Fills the native paint with the properties of the paint.
  void _fillPaint(DuiPaintStruct target, Paint paint) {
    final shadow = paint.shadow;
    final glow = paint.glow;
    final gradient = paint.gradient;
    target
      ..structSize = sizeOf<DuiPaintStruct>()
      ..rgba = paint.color.value
      ..strokeWidth = paint.strokeWidth
      ..opacity = paint.opacity * _alpha
      ..blendMode = paint.blendMode.index
      ..shadowRgba = shadow?.color.value ?? 0
      ..shadowBlur = shadow?.blurRadius ?? 0
      ..shadowDx = shadow?.offsetX ?? 0
      ..shadowDy = shadow?.offsetY ?? 0
      ..glowRgba = glow?.color.value ?? 0
      ..glowBlur = glow?.blurRadius ?? 0
      ..glowWidth = glow?.width ?? 0
      ..gradientStopCount = 0;
    if (gradient == null) return;
    // The native paint holds four stops at most, so a longer gradient keeps
    // its first four colors.
    final count = gradient.colors.length < 4 ? gradient.colors.length : 4;
    final stops = gradient.stops;
    target
      ..gradientStopCount = count
      ..gradientX0 = gradient.from.x
      ..gradientY0 = gradient.from.y
      ..gradientX1 = gradient.to.x
      ..gradientY1 = gradient.to.y;
    for (var index = 0; index < count; index++) {
      target.gradientPositions[index] = stops != null
          ? stops[index]
          : (count == 1 ? 0.0 : index / (count - 1));
      target.gradientColors[index] = gradient.colors[index].value;
    }
  }

  @override
  void drawImage(DrawableImage image, Rect rect, Paint paint) {
    if (image is! NativeImage) {
      throw ArgumentError.value(
        image,
        'image',
        'The native context needs an image of the native backend.',
      );
    }
    final nativePaint = calloc<DuiPaintStruct>();
    try {
      _fillPaint(nativePaint.ref, paint);
      bindings.drawImage(
        window,
        image.handle,
        rect.left,
        rect.top,
        rect.width,
        rect.height,
        nativePaint,
      );
    } finally {
      calloc.free(nativePaint);
    }
  }

  @override
  void drawText(
    String text,
    Point position, {
    required double fontSize,
    required Color color,
    TextAlignment alignment = TextAlignment.start,
  }) {
    final nativeText = text.toNativeUtf8();
    try {
      bindings.drawText(
        window,
        nativeText,
        position.x,
        position.y,
        fontSize,
        fadedColor(color, _alpha).value,
        alignment.index,
      );
    } finally {
      calloc.free(nativeText);
    }
  }
}
