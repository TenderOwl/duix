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

  /// How many pixels carry the color of the intent.
  ///
  /// A frame of one pixel is antialiased, so the pixels of the frame hold a
  /// mix of the color of the intent and the color of the page. The raster
  /// path and the GPU path spread that mix over the pixels in their own way:
  /// the raster path lets a few pixels hold the color of the intent exactly,
  /// the GPU path spreads it over all of them. The test counts the pixels
  /// that carry the intent and not the pixels that hold it exactly.
  int countOfIntent() {
    var count = 0;
    for (final value in values) {
      final share = _shareOfIntent(value);
      if (share != null && share > 0.02) count++;
    }
    return count;
  }
}

/// The share of the color of the intent in a pixel.
///
/// The answer is null when the pixel is not a mix of the color of the page
/// and the color of the intent.
double? _shareOfIntent(int value) {
  final shares = <double>[];
  for (final shift in [16, 8, 0]) {
    final page = (_page >> shift) & 0xff;
    final intent = (_intentBlue >> shift) & 0xff;
    final at = (value >> shift) & 0xff;
    final share = (at - page) / (intent - page);
    // A pixel that lies outside the line between the page and the intent
    // holds a color of its own.
    if (share < -0.02 || share > 1.02) return null;
    shares.add(share);
  }
  // The channels of a mix agree: the same share of the intent is in each of
  // them. A pixel whose channels disagree is not a mix of the two colors.
  for (final share in shares) {
    if ((share - shares.first).abs() > 0.05) return null;
  }
  return shares.first;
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

/// The blue of the primary intent of the light theme.
const _intentBlue = 0xff2d72d2;

/// The page of the light theme.
const _page = 0xfff6f7f9;

void main() {
  test('the variants of the button paint the window', () async {
    final host = await SdlSkiaHost.initialize();
    final button = Button()..addCssClass('intent-primary');
    final window = Window(width: 200, height: 100, content: button);
    window.theme = blueprintLightTheme;
    try {
      await host.showWindow(window);
      window.updateLayout();
      host.presentWindow(window);

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      // The minimal button has neither the fill nor the frame, so the blue of
      // the intent is nowhere on the window.
      button.variant = ButtonVariant.minimal;
      window.addFullDamage();
      host.presentWindow(window);
      final minimal = _readPixels(bindings, handle);
      expect(minimal.countOfIntent(), 0);
      expect(minimal.count(_page), greaterThan(0));

      // The outline button keeps the frame of the intent, and the body of the
      // button is the page of the program.
      button.variant = ButtonVariant.outline;
      window.addFullDamage();
      host.presentWindow(window);
      final outline = _readPixels(bindings, handle);
      expect(outline.countOfIntent(), greaterThan(0));
      expect(outline.count(_page), greaterThan(0));

      // The solid button is filled with the color of the intent, so the blue
      // covers much more of the window than the frame of the outline button.
      button.variant = ButtonVariant.solid;
      window.addFullDamage();
      host.presentWindow(window);
      final solid = _readPixels(bindings, handle);
      expect(solid.countOfIntent(), greaterThan(outline.countOfIntent() * 2));
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });

  test('the text of the outline button is the color of the intent', () async {
    final host = await SdlSkiaHost.initialize();
    final button = Button(content: Label(text: 'Buy'))
      ..addCssClass('intent-primary');
    final window = Window(width: 200, height: 100, content: button);
    window.theme = blueprintLightTheme;
    try {
      await host.showWindow(window);
      window.updateLayout();
      host.presentWindow(window);

      final bindings = NativeBindings.open();
      final handle = host.nativeHandle(window);

      // The solid button of the intent has the white text of the intent.
      final solid = _readPixels(bindings, handle);
      expect(solid.count(0xffffffff), greaterThan(0));

      // The outline button has no fill, and its text is the blue of the
      // intent, so the white text is gone.
      button.variant = ButtonVariant.outline;
      window.addFullDamage();
      host.presentWindow(window);
      final outline = _readPixels(bindings, handle);
      expect(outline.countOfIntent(), greaterThan(0));
      expect(outline.count(0xffffffff), 0);
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });
}
