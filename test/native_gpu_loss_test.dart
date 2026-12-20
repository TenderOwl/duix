@Tags(['native'])
library;

import 'dart:ffi';
import 'dart:io';

import 'package:duix/src/native/native_bindings.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// The colors of the two windows of the test.
const _parentColor = 0xFF3584E4;
const _childColor = 0xFFE4A035;

/// The number of the frames that the test draws.
///
/// The device is lost on purpose after the frames that DUIX_GPU_FAKE_LOSS
/// names, so the frames that follow have to bring the windows back to the GPU.
const _frames = 8;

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
  final fakeLoss = Platform.environment['DUIX_GPU_FAKE_LOSS'];

  test(
    'the windows come back to the GPU after the device was lost',
    () {
      final bindings = NativeBindings.open();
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
        parent = bindings.windowCreate(host, 'Parent'.toNativeUtf8(), 320, 240);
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
          // The machine has no GPU path for the windows, so the device cannot
          // be lost and there is nothing to check here.
          print('The windows draw on the raster path: the test is skipped.');
          return;
        }

        // The frames go on after the device is lost: the frame that follows
        // the loss brings the windows of the host back to the GPU.
        for (var frame = 0; frame < _frames; frame++) {
          _fillPaint(paint, _parentColor);
          expect(
            bindings.windowBeginFrame(parent),
            1,
            reason: bindings.lastError,
          );
          bindings.drawRect(parent, 0, 0, 320, 240, paint);
          expect(bindings.windowPresent(parent), 1, reason: bindings.lastError);

          _fillPaint(paint, _childColor);
          expect(
            bindings.windowBeginFrame(child),
            1,
            reason: bindings.lastError,
          );
          bindings.drawRect(child, 0, 0, 200, 150, paint);
          expect(bindings.windowPresent(child), 1, reason: bindings.lastError);
        }

        // Both windows draw with the GPU again: the device was thrown away
        // and made anew, and every window bound to it.
        expect(bindings.windowIsGpu(parent), 1, reason: bindings.lastError);
        expect(bindings.windowIsGpu(child), 1, reason: bindings.lastError);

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

        // The windows show what the last frame drew, so the new device draws
        // the frames the way the lost one did.
        expect(parentPixels[0], _parentColor);
        expect(childPixels[0], _childColor);
      } finally {
        calloc.free(paint);
        bindings.windowDestroy(host, child);
        bindings.windowDestroy(host, parent);
        bindings.hostDestroy(host);
      }
    },
    skip: fakeLoss == null || fakeLoss.isEmpty
        ? 'set DUIX_GPU_FAKE_LOSS=<frames> to lose the device on purpose'
        : false,
  );
}
