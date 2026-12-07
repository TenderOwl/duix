@Tags(['native'])
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:duix/dui.dart';
import 'package:duix/src/native/native_bindings.dart';
import 'package:duix/src/native/native_image.dart';
import 'package:duix/src/native/sdl_skia_host.dart';
import 'package:ffi/ffi.dart';
import 'package:test/test.dart';

/// A 4x3 PNG image with a gradient.
final _png = base64.decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAQAAAADCAIAAAA7ljmRAAAAKklEQVR4nA3HMQEAMAzDMAM'
  'riMDpaSgBUYCbPgEOLh5CnLjx8lOnbr36AOO3DflsbMvSAAAAAElFTkSuQmCC',
);

void main() {
  late NativeBindings bindings;

  setUpAll(() {
    bindings = NativeBindings.open();
  });

  test('a PNG image is decoded with its pixel size', () {
    final image = NativeImageFactory(bindings).decodePng(_png);

    expect(image.width, 4);
    expect(image.height, 3);
    expect(image.isDisposed, isFalse);

    image.dispose();
    expect(image.isDisposed, isTrue);
    expect(() => image.width, throwsStateError);
  });

  test('bytes that are not a PNG are rejected', () {
    final factory = NativeImageFactory(bindings);

    expect(
      () => factory.decodePng(Uint8List.fromList([1, 2, 3, 4])),
      throwsStateError,
    );
    expect(() => factory.decodePng(Uint8List(0)), throwsStateError);
  });

  test('an image is drawn into a frame', () {
    final host = bindings.hostCreate();
    expect(host, isNot(nullptr), reason: bindings.lastError);
    var window = nullptr.cast<DuiWindowOpaque>();
    try {
      window = bindings.windowCreate(host, 'Image ABI'.toNativeUtf8(), 160, 80);
      expect(window, isNot(nullptr), reason: bindings.lastError);
      final image = NativeImageFactory(bindings).decodePng(_png) as NativeImage;
      final paint = calloc<DuiPaintStruct>();
      paint.ref
        ..structSize = sizeOf<DuiPaintStruct>()
        ..rgba = 0xFFFFFFFF
        ..opacity = 1;
      try {
        expect(
          bindings.windowBeginFrame(window),
          1,
          reason: bindings.lastError,
        );
        bindings.drawImage(window, image.handle, 4, 4, 0, 0, paint);
        bindings.drawImage(window, image.handle, 8, 8, 32, 24, paint);
        expect(bindings.windowPresent(window), 1, reason: bindings.lastError);
      } finally {
        calloc.free(paint);
        image.dispose();
      }
    } finally {
      bindings.windowDestroy(host, window);
      bindings.hostDestroy(host);
    }
  });

  test('an image control shows a PNG in a native window', () async {
    final host = await SdlSkiaHost.initialize();
    final image = Image(source: PngImageSource(_png), fit: ImageFit.fill);
    final window = Window(width: 160, height: 80, content: image);
    try {
      await host.showWindow(window);
      window.updateLayout();

      final picture = image.picture;
      expect(picture, isA<RasterPicture>());
      final raster = picture! as RasterPicture;
      expect(raster.image.width, 4);
      expect(raster.image.height, 3);
      // The picture keeps its physical size, so it is half as big in the
      // logical units of a window with a scale of two.
      final scale = window.displayScale;
      expect(image.pictureSize, Size(4 / scale, 3 / scale));
      expect(image.pictureRect, const Rect.fromLTWH(0, 0, 160, 80));
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });

  test('an image control reads a picture from a file', () async {
    final host = await SdlSkiaHost.initialize();
    final image = Image(source: FileImageSource('example/assets/owl.png'));
    final window = Window(width: 160, height: 80, content: image);
    try {
      await host.showWindow(window);
      window.updateLayout();
      for (var attempt = 0; attempt < 100 && image.picture == null; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        window.updateLayout();
      }

      expect(image.error, isNull);
      expect(image.picture, isA<RasterPicture>());
      final raster = image.picture! as RasterPicture;
      expect(raster.image.width, 128);
      expect(raster.image.height, 128);
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });

  test('an image control draws a vector picture in a native window', () async {
    final host = await SdlSkiaHost.initialize();
    final image = Image(
      source: SvgImageSource(
        '<svg viewBox="0 0 24 24">'
        '<circle cx="12" cy="12" r="10" fill="#3584e4"/>'
        '</svg>',
      ),
    );
    final window = Window(width: 160, height: 80, content: image);
    try {
      await host.showWindow(window);
      window.updateLayout();

      expect(image.picture, isA<SvgPicture>());
      expect(image.pictureSize, const Size(24, 24));
      expect(image.error, isNull);
    } finally {
      await host.closeWindow(window);
      host.dispose();
    }
  });
}
