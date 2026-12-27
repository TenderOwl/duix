import 'drawable_image.dart';
import 'geometry.dart';
import 'path.dart';
import 'transform.dart';

/// A surface that a widget draws on.
///
/// The paint decides how a shape is drawn: a paint without a stroke width
/// fills the shape, a paint with one strokes its outline.
abstract interface class DrawingContext {
  void pushClipRect(Rect rect);

  /// Cuts the drawing that follows to the rounded rectangle.
  ///
  /// The corners of the rectangle are rounded by the radii of them, so the
  /// drawing that stands outside of the rounded shape is not seen.
  void pushClipRRect(Rect rect, double radiusX, double radiusY);

  /// Cuts the drawing that follows to the rectangle whose corners are curves
  /// of their own.
  ///
  /// The corners of the rectangle are cut the way the squircle of Figma cuts
  /// them: the curve of a corner goes on without a break in its bend, so the
  /// corner looks softer than the quarter of a circle of [pushClipRRect].
  /// The [smoothing] is a number from zero to one: zero cuts the corners with
  /// a quarter of a circle, and one cuts them with a curve that is made of
  /// curves alone.
  void pushClipSquircle(
    Rect rect,
    double radiusX,
    double radiusY,
    double smoothing,
  );

  void popClip();

  /// Makes the drawing that follows fainter.
  ///
  /// The transparency of the context multiplies the transparency of every
  /// paint that is drawn while it stands, so a whole tree fades at once. The
  /// transparencies of the contexts that stand above it multiply each other.
  void pushOpacity(double opacity);

  /// Takes back the transparency of the context.
  void popOpacity();

  /// Pushes a change of the drawing.
  ///
  /// The change stands about [origin] — the point of the plane that stays
  /// where it is — and holds until the context takes it back with
  /// [popTransform]. The changes stand on each other, so a change inside
  /// a change stands closer to the drawing.
  void pushTransform(Transform transform, {Point origin = Point.zero});

  /// Takes back the change of the drawing.
  void popTransform();

  void drawRect(Rect rect, Paint paint);
  void drawRoundedRect(Rect rect, double radiusX, double radiusY, Paint paint);

  /// Draws the rectangle whose corners are curves of their own.
  ///
  /// The shape is the squircle of Figma: the curve of a corner goes on
  /// without a break in its bend, so the corner looks softer than the quarter
  /// of a circle of [drawRoundedRect]. The [smoothing] is a number from zero
  /// to one: zero draws the corners with a quarter of a circle, and one draws
  /// them with a curve that is made of curves alone.
  void drawSquircleRect(
    Rect rect,
    double radiusX,
    double radiusY,
    double smoothing,
    Paint paint,
  );

  /// Draws a straight line from [from] to [to].
  void drawLine(Point from, Point to, Paint paint);

  /// Draws a path.
  ///
  /// The paint fills the path or strokes its outline, and it may carry a
  /// transparency, a blend mode and a shadow.
  void drawPath(Path path, Paint paint);

  /// Draws an image into [rect].
  void drawImage(DrawableImage image, Rect rect, Paint paint);

  void drawText(
    String text,
    Point position, {
    required double fontSize,
    required Color color,
    TextAlignment alignment,
  });
}
