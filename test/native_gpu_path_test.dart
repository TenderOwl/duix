@Tags(['native'])
library;

import 'dart:ffi';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The color of the background of the window of the tests.
const _background = 0xFFFFFFFF;

/// The colors of the two windows of the test of several windows.
const _parentColor = 0xFF3584E4;
const _childColor = 0xFFE4A035;

/// The size of the window of the tests, in the units of the window.
const _windowWidth = 400;
const _windowHeight = 300;

/// The damaged region of the frames of the tests, in the pixels of the window.
const _damageLeft = 20;
const _damageTop = 20;
const _damageRight = 60;
const _damageBottom = 60;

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

/// Reads the pixels of the window into a list of colors.
List<int> _readPixels(
  NativeBindings bindings,
  Pointer<DuiWindowOpaque> window,
  int width,
  int height,
) {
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
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('the switch of the host picks the path of the windows that follow', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var raster = nullptr.cast<DuiWindowOpaque>();
    var switched = nullptr.cast<DuiWindowOpaque>();
    try {
      // A window of a host that turned the GPU off draws on the raster path,
      // whatever the machine offers.
      expect(
        bindings.hostSetGpuEnabled(host, 0),
        1,
        reason: bindings.lastError,
      );
      raster = bindings.windowCreate(
        host,
        'Raster'.toNativeUtf8(),
        _windowWidth,
        _windowHeight,
      );
      expect(raster, isNot(nullptr), reason: bindings.lastError);
      expect(bindings.windowIsGpu(raster), 0, reason: bindings.lastError);

      // The window that is already open keeps the path it was made with.
      expect(
        bindings.hostSetGpuEnabled(host, 1),
        1,
        reason: bindings.lastError,
      );
      expect(bindings.windowIsGpu(raster), 0, reason: bindings.lastError);

      // The window that follows the switch may draw with the GPU, or may fall
      // back to the raster path when the machine cannot draw with it. Either
      // way the answer stays the same while the window is open.
      switched = bindings.windowCreate(
        host,
        'Switched'.toNativeUtf8(),
        _windowWidth,
        _windowHeight,
      );
      expect(switched, isNot(nullptr), reason: bindings.lastError);
      final path = bindings.windowIsGpu(switched);
      expect(path, anyOf(0, 1), reason: bindings.lastError);
      expect(
        bindings.windowBeginFrame(switched),
        1,
        reason: bindings.lastError,
      );
      expect(bindings.windowPresent(switched), 1, reason: bindings.lastError);
      expect(bindings.windowIsGpu(switched), path, reason: bindings.lastError);
      print(
        'The window that follows the switch draws on the '
        '${path == 1 ? 'GPU' : 'raster'} path.',
      );
    } finally {
      bindings.windowDestroy(host, raster);
      bindings.windowDestroy(host, switched);
      bindings.hostDestroy(host);
    }
  });

  test('a frame with a damaged region stays inside the region on the GPU', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    final shape = calloc<DuiPaintStruct>();
    final veil = calloc<DuiPaintStruct>();
    var window = nullptr.cast<DuiWindowOpaque>();
    try {
      expect(
        bindings.hostSetGpuEnabled(host, 1),
        1,
        reason: bindings.lastError,
      );
      window = bindings.windowCreate(
        host,
        'Damage'.toNativeUtf8(),
        _windowWidth,
        _windowHeight,
      );
      expect(window, isNot(nullptr), reason: bindings.lastError);
      if (bindings.windowIsGpu(window) != 1) {
        // The machine has no GPU path for the window: the library was built
        // without Vulkan, or the machine has no device the window can use. The
        // raster path copies only the damaged region into the window, so there
        // is nothing to check here.
        print('The window draws on the raster path: the GPU frame is skipped.');
        return;
      }
      bindings.windowSetBackground(window, _background);

      // The frame draws a shape with a shadow and a translucent veil over the
      // whole window, the way a window of a theme does.
      _fillPaint(shape, 0xFF3584E4);
      shape.ref
        ..shadowRgba = 0x40000000
        ..shadowBlur = 8
        ..shadowDx = 0
        ..shadowDy = 4;
      _fillPaint(veil, 0x3380CFFF);

      void drawFrame() {
        bindings.drawRoundedRect(window, 40, 40, 200, 120, 10, 10, shape);
        bindings.drawRect(
          window,
          0,
          0,
          _windowWidth.toDouble(),
          _windowHeight.toDouble(),
          veil,
        );
      }

      final metrics = using((arena) => bindings.windowMetrics(window, arena));
      final width = metrics.physicalWidth;
      final height = metrics.physicalHeight;

      // The whole window is painted once.
      expect(bindings.windowSetDamage(window, 0, 0, 0, 0), 1);
      expect(bindings.windowBeginFrame(window), 1, reason: bindings.lastError);
      drawFrame();
      expect(bindings.windowPresent(window), 1, reason: bindings.lastError);
      final first = _readPixels(bindings, window, width, height);

      // The frames that follow name a small region as damaged and draw the
      // same frame again. The GPU path presents the whole surface of the
      // window, so a frame that left the region would paint the veil over the
      // pixels of the earlier frames again and again, and the window would get
      // lighter with every frame.
      for (var frame = 0; frame < 6; frame++) {
        expect(
          bindings.windowSetDamage(
            window,
            _damageLeft,
            _damageTop,
            _damageRight,
            _damageBottom,
          ),
          1,
        );
        expect(
          bindings.windowBeginFrame(window),
          1,
          reason: bindings.lastError,
        );
        drawFrame();
        expect(bindings.windowPresent(window), 1, reason: bindings.lastError);
      }
      final last = _readPixels(bindings, window, width, height);

      var changedInside = 0;
      var changedOutside = 0;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final index = y * width + x;
          if (first[index] == last[index]) continue;
          final inside =
              x >= _damageLeft &&
              x < _damageRight &&
              y >= _damageTop &&
              y < _damageBottom;
          if (inside) {
            changedInside++;
          } else {
            changedOutside++;
          }
        }
      }

      // The frame painted the window: the veil stands over the background.
      final middle = (height ~/ 2) * width + (width ~/ 2);
      expect(first[middle], isNot(_background));

      // The region is painted from the background again, so it looks the way
      // the first frame left it, and the rest of the window was not touched.
      expect(changedInside, 0);
      expect(changedOutside, 0);
    } finally {
      calloc.free(shape);
      calloc.free(veil);
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('two windows of one host draw on one device', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var parent = nullptr.cast<DuiWindowOpaque>();
    var child = nullptr.cast<DuiWindowOpaque>();
    final paint = calloc<DuiPaintStruct>();
    try {
      expect(
        bindings.hostSetGpuEnabled(host, 1),
        1,
        reason: bindings.lastError,
      );
      parent = bindings.windowCreate(
        host,
        'Parent'.toNativeUtf8(),
        _windowWidth,
        _windowHeight,
      );
      expect(parent, isNot(nullptr), reason: bindings.lastError);
      child = bindings.windowCreateChild(
        host,
        parent,
        'Child'.toNativeUtf8(),
        200,
        150,
        0,
      );
      expect(child, isNot(nullptr), reason: bindings.lastError);
      if (bindings.windowIsGpu(parent) != 1) {
        // The machine has no GPU path for the windows, so there is nothing to
        // check here.
        print('The windows draw on the raster path: the GPU frame is skipped.');
        return;
      }
      // The child window shares the device of the parent, and it draws with
      // the GPU as well.
      expect(bindings.windowIsGpu(child), 1, reason: bindings.lastError);

      _fillPaint(paint, _parentColor);
      expect(bindings.windowBeginFrame(parent), 1, reason: bindings.lastError);
      bindings.drawRect(
        parent,
        0,
        0,
        _windowWidth.toDouble(),
        _windowHeight.toDouble(),
        paint,
      );
      expect(bindings.windowPresent(parent), 1, reason: bindings.lastError);

      _fillPaint(paint, _childColor);
      expect(bindings.windowBeginFrame(child), 1, reason: bindings.lastError);
      bindings.drawRect(child, 0, 0, 200, 150, paint);
      expect(bindings.windowPresent(child), 1, reason: bindings.lastError);

      final parentMetrics = using(
        (arena) => bindings.windowMetrics(parent, arena),
      );
      final childMetrics = using(
        (arena) => bindings.windowMetrics(child, arena),
      );
      final parentPixels = _readPixels(
        bindings,
        parent,
        parentMetrics.physicalWidth,
        parentMetrics.physicalHeight,
      );
      final childPixels = _readPixels(
        bindings,
        child,
        childMetrics.physicalWidth,
        childMetrics.physicalHeight,
      );

      // Every window shows its own color: the windows keep their own surface
      // and their own swapchain on the device they share.
      expect(parentPixels[0], _parentColor);
      expect(childPixels[0], _childColor);
    } finally {
      calloc.free(paint);
      bindings.windowDestroy(host, child);
      bindings.windowDestroy(host, parent);
      bindings.hostDestroy(host);
    }
  });
}
