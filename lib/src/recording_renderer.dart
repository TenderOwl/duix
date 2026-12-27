import 'dart:math' as math;

import 'drawable_image.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'path.dart';
import 'transform.dart';

sealed class DrawCommand {
  const DrawCommand();
}

final class DrawRectCommand extends DrawCommand {
  const DrawRectCommand(this.rect, this.paint);

  final Rect rect;
  final Paint paint;
}

final class DrawRoundedRectCommand extends DrawCommand {
  const DrawRoundedRectCommand(
    this.rect,
    this.radiusX,
    this.radiusY,
    this.paint,
  );

  final Rect rect;
  final double radiusX;
  final double radiusY;
  final Paint paint;

  /// The width of the stroke, zero when the shape is filled.
  double get strokeWidth => paint.strokeWidth;
}

final class DrawSquircleRectCommand extends DrawCommand {
  const DrawSquircleRectCommand(
    this.rect,
    this.radiusX,
    this.radiusY,
    this.smoothing,
    this.paint,
  );

  final Rect rect;
  final double radiusX;
  final double radiusY;

  /// The smoothing of the corners, from zero to one.
  final double smoothing;

  final Paint paint;

  /// The width of the stroke, zero when the shape is filled.
  double get strokeWidth => paint.strokeWidth;
}

final class DrawLineCommand extends DrawCommand {
  const DrawLineCommand(this.from, this.to, this.paint);

  final Point from;
  final Point to;
  final Paint paint;

  /// The width of the stroke, zero when the line is a hairline.
  double get strokeWidth => paint.strokeWidth;
}

final class DrawImageCommand extends DrawCommand {
  const DrawImageCommand(this.image, this.rect, this.paint);

  final DrawableImage image;
  final Rect rect;
  final Paint paint;
}

final class DrawPathCommand extends DrawCommand {
  const DrawPathCommand(this.path, this.paint);

  final Path path;
  final Paint paint;

  /// The width of the stroke, zero when the path is filled.
  double get strokeWidth => paint.strokeWidth;
}

final class DrawTextCommand extends DrawCommand {
  const DrawTextCommand(
    this.text,
    this.position, {
    required this.fontSize,
    required this.color,
    required this.alignment,
  });

  final String text;
  final Point position;
  final double fontSize;
  final Color color;
  final TextAlignment alignment;
}

final class PushClipRectCommand extends DrawCommand {
  const PushClipRectCommand(this.rect);

  final Rect rect;
}

/// The drawing was cut to the rounded rectangle.
final class PushClipRRectCommand extends DrawCommand {
  const PushClipRRectCommand(this.rect, this.radiusX, this.radiusY);

  final Rect rect;
  final double radiusX;
  final double radiusY;
}

/// The drawing was cut to the squircle.
final class PushClipSquircleCommand extends DrawCommand {
  const PushClipSquircleCommand(
    this.rect,
    this.radiusX,
    this.radiusY,
    this.smoothing,
  );

  final Rect rect;
  final double radiusX;
  final double radiusY;

  /// The smoothing of the corners, from zero to one.
  final double smoothing;
}

final class PopClipCommand extends DrawCommand {
  const PopClipCommand();
}

/// The context of the drawing became fainter.
final class PushOpacityCommand extends DrawCommand {
  const PushOpacityCommand(this.opacity);

  /// The transparency of the context.
  final double opacity;
}

/// The context of the drawing took its transparency back.
final class PopOpacityCommand extends DrawCommand {
  const PopOpacityCommand();
}

/// The drawing changed its place.
final class PushTransformCommand extends DrawCommand {
  const PushTransformCommand(this.matrix);

  /// The matrix of the change.
  final Matrix matrix;
}

/// The drawing took its change back.
final class PopTransformCommand extends DrawCommand {
  const PopTransformCommand();
}

final class RecordingDrawingContext implements DrawingContext {
  final commands = <DrawCommand>[];
  final _alphas = <double>[1];
  final _matrices = <Matrix>[Matrix.identity];

  /// The transparency that stands right now.
  double get _alpha => _alphas.last;

  /// The matrix that stands right now.
  Matrix get _matrix => _matrices.last;

  /// The scale that the matrix gives to the drawing.
  double get _scale {
    final matrix = _matrix;
    final determinant = matrix.a * matrix.e - matrix.b * matrix.d;
    if (determinant <= 0) return 1;
    return math.sqrt(determinant);
  }

  @override
  void pushClipRect(Rect rect) {
    commands.add(PushClipRectCommand(rect));
  }

  @override
  void pushClipRRect(Rect rect, double radiusX, double radiusY) {
    commands.add(PushClipRRectCommand(rect, radiusX, radiusY));
  }

  @override
  void pushClipSquircle(
    Rect rect,
    double radiusX,
    double radiusY,
    double smoothing,
  ) {
    commands.add(PushClipSquircleCommand(rect, radiusX, radiusY, smoothing));
  }

  @override
  void popClip() {
    commands.add(const PopClipCommand());
  }

  @override
  void pushOpacity(double opacity) {
    commands.add(PushOpacityCommand(opacity));
    _alphas.add(_alphas.last * opacity);
  }

  @override
  void popOpacity() {
    commands.add(const PopOpacityCommand());
    if (_alphas.length > 1) _alphas.removeLast();
  }

  @override
  void pushTransform(Transform transform, {Point origin = Point.zero}) {
    final matrix = transform.matrixAbout(origin);
    commands.add(PushTransformCommand(matrix));
    _matrices.add(_matrix * matrix);
  }

  @override
  void popTransform() {
    commands.add(const PopTransformCommand());
    if (_matrices.length > 1) _matrices.removeLast();
  }

  @override
  void drawRect(Rect rect, Paint paint) {
    commands.add(DrawRectCommand(_mapRect(rect), fadedPaint(paint, _alpha)));
  }

  @override
  void drawRoundedRect(Rect rect, double radiusX, double radiusY, Paint paint) {
    commands.add(
      DrawRoundedRectCommand(
        _mapRect(rect),
        radiusX,
        radiusY,
        fadedPaint(paint, _alpha),
      ),
    );
  }

  @override
  void drawSquircleRect(
    Rect rect,
    double radiusX,
    double radiusY,
    double smoothing,
    Paint paint,
  ) {
    commands.add(
      DrawSquircleRectCommand(
        _mapRect(rect),
        radiusX,
        radiusY,
        smoothing,
        fadedPaint(paint, _alpha),
      ),
    );
  }

  @override
  void drawLine(Point from, Point to, Paint paint) {
    commands.add(
      DrawLineCommand(
        _matrix.map(from),
        _matrix.map(to),
        fadedPaint(paint, _alpha),
      ),
    );
  }

  @override
  void drawPath(Path path, Paint paint) {
    final matrix = _matrix;
    // The path keeps itself when nothing changed the drawing.
    final drawn = matrix == Matrix.identity ? path : path.transformed(matrix);
    commands.add(DrawPathCommand(drawn, fadedPaint(paint, _alpha)));
  }

  @override
  void drawImage(DrawableImage image, Rect rect, Paint paint) {
    commands.add(
      DrawImageCommand(image, _mapRect(rect), fadedPaint(paint, _alpha)),
    );
  }

  @override
  void drawText(
    String text,
    Point position, {
    required double fontSize,
    required Color color,
    TextAlignment alignment = TextAlignment.start,
  }) {
    commands.add(
      DrawTextCommand(
        text,
        _matrix.map(position),
        fontSize: fontSize * _scale,
        color: fadedColor(color, _alpha),
        alignment: alignment,
      ),
    );
  }

  /// The rectangle that the matrix shows.
  Rect _mapRect(Rect rect) {
    final matrix = _matrix;
    if (matrix == Matrix.identity) return rect;
    final corners = [
      matrix.map(Point(rect.left, rect.top)),
      matrix.map(Point(rect.right, rect.top)),
      matrix.map(Point(rect.right, rect.bottom)),
      matrix.map(Point(rect.left, rect.bottom)),
    ];
    var left = corners.first.x;
    var top = corners.first.y;
    var right = left;
    var bottom = top;
    for (final corner in corners.skip(1)) {
      if (corner.x < left) left = corner.x;
      if (corner.x > right) right = corner.x;
      if (corner.y < top) top = corner.y;
      if (corner.y > bottom) bottom = corner.y;
    }
    return Rect.fromLTWH(left, top, right - left, bottom - top);
  }
}
