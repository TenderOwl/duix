import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';

const _focusRingColor = Color(0xFF356AC3);

/// The shape of the ring of the focus.
enum FocusRingShape {
  /// A rectangle with sharp corners.
  rectangle,

  /// A rectangle with rounded corners of the radius of the control.
  rounded,

  /// A rectangle with fully rounded ends.
  capsule,

  /// An ellipse, a circle when the area is square.
  ellipse,
}

/// Draws the indicator of the focus of a control.
///
/// The ring stands inside the bounds of the control. A ring with an [offset]
/// stands outside of them: it is the outline of the shape of the control,
/// pushed [offset] pixels away from its edge and drawn with the full [width],
/// so the ring never covers the drawing of the control. A ring with a glow is
/// the blurred outline of the shape, the way Mac OS X draws the halo around
/// the focused control. The glow takes the place of the solid ring, so a
/// control with a glow has no line of its own.
void drawFocusRing(
  DrawingContext context,
  Rect bounds, {
  Color color = _focusRingColor,
  FocusRingShape shape = FocusRingShape.rectangle,
  double radius = 0,
  double width = 2,
  double glow = 0,
  double offset = 0,
}) {
  if (bounds.width <= 0 || bounds.height <= 0) return;
  if (glow > 0) {
    _drawHalo(
      context,
      bounds,
      color: color,
      shape: shape,
      radius: radius,
      width: width,
      glow: glow,
      offset: offset,
    );
    return;
  }

  if (offset > 0) {
    // The ring stands outside of the bounds: the line is centered on the
    // outline of the shape pushed away from the edge of the control.
    final outline = Rect.fromLTWH(
      bounds.left - offset,
      bounds.top - offset,
      bounds.width + offset * 2,
      bounds.height + offset * 2,
    );
    if (outline.width <= 0 || outline.height <= 0) return;
    final paint = Paint(color, strokeWidth: width > 0 ? width : 1.0);
    if (shape == FocusRingShape.rectangle) {
      context.drawRect(outline, paint);
      return;
    }
    final radii = _radii(shape, outline, radius + offset);
    context.drawRoundedRect(outline, radii.$1, radii.$2, paint);
    return;
  }

  var thickness = width;
  if (bounds.width / 2 < thickness) thickness = bounds.width / 2;
  if (bounds.height / 2 < thickness) thickness = bounds.height / 2;
  if (thickness <= 0) return;

  // The rectangle ring is drawn as four filled bars, the other shapes as a
  // stroked rounded rectangle.
  final paint = Paint(color);
  if (shape != FocusRingShape.rectangle) {
    final inset = thickness / 2;
    final ring = Rect.fromLTWH(
      bounds.left + inset,
      bounds.top + inset,
      bounds.width - thickness,
      bounds.height - thickness,
    );
    final radii = _radii(shape, ring, radius);
    context.drawRoundedRect(
      ring,
      radii.$1,
      radii.$2,
      Paint(color, strokeWidth: thickness),
    );
    return;
  }

  context.drawRect(
    Rect.fromLTWH(bounds.left, bounds.top, bounds.width, thickness),
    paint,
  );
  context.drawRect(
    Rect.fromLTWH(
      bounds.left,
      bounds.bottom - thickness,
      bounds.width,
      thickness,
    ),
    paint,
  );
  final sideHeight = bounds.height - thickness * 2;
  if (sideHeight <= 0) return;
  context.drawRect(
    Rect.fromLTWH(bounds.left, bounds.top + thickness, thickness, sideHeight),
    paint,
  );
  context.drawRect(
    Rect.fromLTWH(
      bounds.right - thickness,
      bounds.top + thickness,
      thickness,
      sideHeight,
    ),
    paint,
  );
}

/// Draws the halo of the focus around the bounds of a control.
///
/// The outline stands outside of the bounds, so the halo never covers the
/// drawing of the control itself. The [offset] pushes the outline further away
/// from the edge of the control.
void _drawHalo(
  DrawingContext context,
  Rect bounds, {
  required Color color,
  required FocusRingShape shape,
  required double radius,
  required double width,
  required double glow,
  double offset = 0,
}) {
  final stroke = width > 0 ? width : 1.0;
  final push = offset > 0 ? offset : 0.0;
  final outer = Rect.fromLTWH(
    bounds.left - push - stroke / 2,
    bounds.top - push - stroke / 2,
    bounds.width + stroke + push * 2,
    bounds.height + stroke + push * 2,
  );
  final paint = Paint(
    const Color(0x00000000),
    strokeWidth: stroke,
    glow: Glow(color, blurRadius: glow),
  );
  if (shape == FocusRingShape.rectangle) {
    context.drawRect(outer, paint);
    return;
  }
  final radii = _radii(shape, outer, radius + push);
  context.drawRoundedRect(outer, radii.$1, radii.$2, paint);
}

/// The radii of the corners of the shape of the ring.
(double, double) _radii(FocusRingShape shape, Rect rect, double radius) {
  switch (shape) {
    case FocusRingShape.rounded:
      final limit = math.min(rect.width, rect.height) / 2;
      final value = radius < 0 ? 0.0 : radius;
      final clamped = value > limit ? limit : value;
      return (clamped, clamped);
    case FocusRingShape.capsule:
      final value = math.min(rect.width, rect.height) / 2;
      return (value, value);
    case FocusRingShape.ellipse:
      return (rect.width / 2, rect.height / 2);
    case FocusRingShape.rectangle:
      return (0, 0);
  }
}
