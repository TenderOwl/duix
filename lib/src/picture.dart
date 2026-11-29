import 'drawable_image.dart';
import 'drawing.dart';
import 'geometry.dart';

/// A picture that an image control shows.
///
/// A picture knows its natural size and draws itself into a rectangle, so a
/// control can show a picture of pixels and a picture of shapes the same way.
abstract class Picture {
  const Picture();

  /// The size of the picture in logical units.
  ///
  /// The scale of the window is given, so a picture of pixels keeps its
  /// physical size on every screen, while a picture of shapes keeps the
  /// units of the drawing.
  Size naturalSize(double displayScale);

  /// Draws the picture into [rect].
  void draw(DrawingContext context, Rect rect, Paint paint);
}

/// A picture of pixels, decoded by the backend.
final class RasterPicture extends Picture {
  const RasterPicture(this.image);

  /// The picture of pixels.
  final DrawableImage image;

  @override
  Size naturalSize(double displayScale) => Size(
        image.width / displayScale,
        image.height / displayScale,
      );

  @override
  void draw(DrawingContext context, Rect rect, Paint paint) =>
      context.drawImage(image, rect, paint);
}
