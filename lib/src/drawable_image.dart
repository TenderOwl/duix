import 'dart:typed_data';

/// A decoded bitmap that a widget can draw.
///
/// Implementations own their native resources. Calling [dispose] releases
/// them; all other members throw [StateError] after disposal.
abstract interface class DrawableImage {
  /// The width of the image in pixels.
  ///
  /// A control that draws the picture divides the size by the display scale
  /// of the window, so the picture keeps its size on every screen.
  double get width;

  /// The height of the image in pixels.
  double get height;

  /// Whether the image was released.
  bool get isDisposed;

  /// Releases the image. Safe to call more than once.
  void dispose();
}

/// Decodes images from encoded bytes.
abstract interface class ImageFactory {
  /// Decodes a PNG image.
  ///
  /// Throws a [StateError] when the bytes are not a readable PNG.
  DrawableImage decodePng(Uint8List bytes);
}

/// A factory that cannot decode anything.
///
/// A window without an image backend uses it, so a request to decode a PNG
/// fails with a clear message instead of a null pointer.
final class UnavailableImageFactory implements ImageFactory {
  const UnavailableImageFactory();

  @override
  DrawableImage decodePng(Uint8List bytes) => throw StateError(
        'The window has no image backend, so it cannot decode a PNG.',
      );
}
