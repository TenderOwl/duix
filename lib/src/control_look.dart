import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'path.dart';
import 'properties.dart';
import 'scale.dart';
import 'state_value.dart';
import 'ui_element.dart';

/// The mixin that gives a control the look of the theme.
///
/// The mixin holds the look of the body of the control and reads the one that
/// fits the state of the control. A control that paints a body of its own
/// uses the mixin and names the property of its look, so a theme can give
/// every control a look of its own.
///
/// The property of the look belongs to the control itself and not to the base
/// class, so a theme writes the look of a control through the style of its
/// type.
mixin ControlLookMixin<T extends Control> on Control {
  /// The property that holds the look of the body of the control.
  ///
  /// The control names the property, so a theme writes the look of the
  /// control through it.
  DuiProperty<T, StateValue<ControlLook>> get lookPropertyOf;

  /// The look of the body of the control.
  ///
  /// The value holds the look in every state of the control, so a theme can
  /// tell how the body of a control looks under the pointer and under a
  /// pressed pointer. Set it to a [StateValue.constant] to give the body the
  /// same look in every state.
  StateValue<ControlLook> get look => getValue(lookPropertyOf);
  set look(StateValue<ControlLook> value) => setValue(lookPropertyOf, value);

  /// The look of the body of the control that fits the state right now.
  @override
  ControlLook get resolvedLook => look.resolve(state) ?? const ControlLook();

  /// How far the shadow of the look reaches outside of the bounds.
  ///
  /// The shadow of the body falls around the control, so a frame that
  /// repaints a part of the window keeps the whole shadow when it knows the
  /// distance. A look without a shadow reaches nowhere.
  @override
  double get paintReach {
    final shadow = resolvedLook.shadow;
    final reach = shadow == null ? 0.0 : shadowReach(shadow);
    final own = super.paintReach;
    return reach > own ? reach : own;
  }
}

/// The look of the body of a control.
///
/// The look says how the body of a control is painted: the gradient of its
/// fill, the shine on it and the shadow under it. A theme writes the look
/// into the property `Control.lookProperty`, so every control of the type
/// paints itself in the same way.
///
/// The look holds no color of its own for the fill: the gradient replaces the
/// color of the body of the control, and a control without a gradient keeps the
/// color it has.
final class ControlLook {
  const ControlLook({
    this.gradientTop,
    this.gradientBottom,
    this.gloss = 0,
    this.glossColor = const Color(0xFFFFFFFF),
    this.shadowColor,
    this.shadowBlur = 0,
    this.shadowOffsetX = 0,
    this.shadowOffsetY = 0,
    this.highlightWidth = 0,
    this.highlightColor = const Color(0xFFFFFFFF),
  });

  /// The color at the top of the fill.
  final Color? gradientTop;

  /// The color at the bottom of the fill.
  final Color? gradientBottom;

  /// The share of the shine on the body.
  ///
  /// Zero leaves the body without a shine, one is a shine of the full white.
  final double gloss;

  /// The color of the shine.
  final Color glossColor;

  /// The color of the shadow under the body.
  final Color? shadowColor;

  /// The softness of the shadow.
  final double shadowBlur;

  /// The horizontal shift of the shadow.
  final double shadowOffsetX;

  /// The vertical shift of the shadow.
  final double shadowOffsetY;

  /// The width of the light line along the top edge of the body.
  ///
  /// The line stands inside the body and stops short of the rounded corners,
  /// so it never draws over the frame of the control. Zero draws no line at
  /// all, and a line of one pixel is the highlight of the buttons of macOS.
  final double highlightWidth;

  /// The color of the light line along the top edge of the body.
  final Color highlightColor;

  /// Whether the look paints a gradient.
  bool get hasGradient => gradientTop != null && gradientBottom != null;

  /// Whether the look paints a shine.
  bool get hasGloss => gloss > 0;

  /// Whether the look paints a shadow.
  bool get hasShadow =>
      shadowColor != null &&
      (shadowBlur > 0 || shadowOffsetX != 0 || shadowOffsetY != 0);

  /// Whether the look paints a light line along the top edge of the body.
  bool get hasHighlight => highlightWidth > 0;

  /// The look that paints the body with a gradient of the given color.
  ///
  /// The top of the gradient is the color lightened, the bottom is the color
  /// itself. The shine and the shadow of the look stay as they are, so a
  /// control that paints a color of its own keeps the shape of the theme.
  ControlLook withColor(Color color) =>
      withGradient(Color.lerp(color, const Color(0xFFFFFFFF), 0.3), color);

  /// The look that paints the body with a gradient of the two colors.
  ///
  /// The shine, the shadow and the light line of the look stay as they are, so
  /// a theme that gives a control colors of its own keeps the shape of the
  /// control.
  ControlLook withGradient(Color top, Color bottom) => ControlLook(
    gradientTop: top,
    gradientBottom: bottom,
    gloss: gloss,
    glossColor: glossColor,
    shadowColor: shadowColor,
    shadowBlur: shadowBlur,
    shadowOffsetX: shadowOffsetX,
    shadowOffsetY: shadowOffsetY,
    highlightWidth: highlightWidth,
    highlightColor: highlightColor,
  );

  /// The look without the gradient of the fill.
  ///
  /// The body of a control without a gradient is painted with the color of the
  /// control, so a control that keeps no fill of its own paints nothing.
  ControlLook withoutGradient() => ControlLook(
    gloss: gloss,
    glossColor: glossColor,
    shadowColor: shadowColor,
    shadowBlur: shadowBlur,
    shadowOffsetX: shadowOffsetX,
    shadowOffsetY: shadowOffsetY,
    highlightWidth: highlightWidth,
    highlightColor: highlightColor,
  );

  /// The shadow under the body.
  ///
  /// The shadow is the silhouette of the body, blurred and shifted.
  Shadow? get shadow {
    final color = shadowColor;
    if (color == null) return null;
    return Shadow(
      color,
      blurRadius: shadowBlur,
      offsetX: shadowOffsetX,
      offsetY: shadowOffsetY,
    );
  }
}

/// Paints the body of a control.
///
/// The fill is the gradient of the look, or the color of the control when the
/// look has no gradient. The shine covers the upper half of the body, the
/// shadow falls under it, and the light line of the look stands along its top
/// edge. The line stays clear of the frame of the control, whose width is
/// [frameWidth], so a line of one pixel is seen next to a frame of one pixel
/// and not under it.
void paintControlBody(
  DrawingContext context,
  Rect bounds,
  ControlLook look,
  Color fill, {
  double radiusX = 0,
  double radiusY = 0,
  double frameWidth = 0,
  double smoothing = 0,
}) {
  final paint = controlBodyPaint(look, fill, bounds: bounds);
  if (radiusX > 0 || radiusY > 0) {
    if (smoothing > 0) {
      context.drawSquircleRect(bounds, radiusX, radiusY, smoothing, paint);
    } else {
      context.drawRoundedRect(bounds, radiusX, radiusY, paint);
    }
  } else {
    context.drawRect(bounds, paint);
  }
  paintControlGloss(
    context,
    bounds,
    look,
    radiusX: radiusX,
    radiusY: radiusY,
    smoothing: smoothing,
  );
  paintControlHighlight(
    context,
    bounds,
    look,
    radiusX: radiusX,
    radiusY: radiusY,
    frameWidth: frameWidth,
  );
}

/// Paints the body of a control and the line around it.
///
/// The body is painted the way [paintControlBody] paints it, and the line of
/// the frame stands inside the bounds, the way [paintControlBorder] draws it.
/// A control that has a frame of its own uses this, so the body and the frame
/// always agree about the place of the line and of the light line under it.
void paintControlFrame(
  DrawingContext context,
  Rect bounds,
  ControlLook look,
  Color fill, {
  Color? borderColor,
  Color? borderBottomColor,
  double borderWidth = 0,
  double radiusX = 0,
  double radiusY = 0,
  double smoothing = 0,
}) {
  paintControlBody(
    context,
    bounds,
    look,
    fill,
    radiusX: radiusX,
    radiusY: radiusY,
    frameWidth: borderWidth,
    smoothing: smoothing,
  );
  final color = borderColor;
  if (color == null || borderWidth <= 0) return;
  paintControlBorder(
    context,
    bounds,
    color: color,
    bottomColor: borderBottomColor,
    width: borderWidth,
    radiusX: radiusX,
    radiusY: radiusY,
    smoothing: smoothing,
  );
}

/// Paints the line around the body of a control.
///
/// The line stands inside [bounds]: the stroke is centered on a rectangle that
/// is half of the [width] smaller, so a line of one pixel covers exactly one
/// row of pixels inside the edge of the control and never spills outside of
/// it. The radius of the corners shrinks with the line, so the corners of the
/// line stay concentric with the corners of the body.
///
/// The line takes [bottomColor] at the lower edge when the color is given: the
/// stroke then carries a vertical gradient from [color] at the top to
/// [bottomColor] at the bottom. A control that stands on a surface reads as
/// standing above it when its lower edge is the darker one, and the gradient
/// keeps the corners of the lower edge dark as well.
void paintControlBorder(
  DrawingContext context,
  Rect bounds, {
  required Color color,
  Color? bottomColor,
  required double width,
  double radiusX = 0,
  double radiusY = 0,
  double smoothing = 0,
}) {
  if (width <= 0) return;
  final inset = width / 2;
  final rect = Rect.fromLTWH(
    bounds.left + inset,
    bounds.top + inset,
    (bounds.width - width).clamp(0, double.infinity),
    (bounds.height - width).clamp(0, double.infinity),
  );
  if (rect.width <= 0 || rect.height <= 0) return;
  final rx = radiusX > inset ? radiusX - inset : 0.0;
  final ry = radiusY > inset ? radiusY - inset : 0.0;
  final paint = Paint(
    color,
    strokeWidth: width,
    gradient: bottomColor == null
        ? null
        : LinearGradient(
            from: Point(bounds.left, bounds.top),
            to: Point(bounds.left, bounds.bottom),
            colors: [color, bottomColor],
          ),
  );
  if (rx > 0 || ry > 0) {
    if (smoothing > 0) {
      context.drawSquircleRect(rect, rx, ry, smoothing, paint);
    } else {
      context.drawRoundedRect(rect, rx, ry, paint);
    }
  } else {
    context.drawRect(rect, paint);
  }
}

/// Paints the light line along the top edge of the body of a control.
///
/// The line stands [frameWidth] below the top edge, so the frame of the
/// control keeps its own row of pixels, and it stops short of the rounded
/// corners, so it never draws over them.
void paintControlHighlight(
  DrawingContext context,
  Rect bounds,
  ControlLook look, {
  double radiusX = 0,
  double radiusY = 0,
  double frameWidth = 0,
}) {
  final width = look.highlightWidth;
  if (width <= 0 || bounds.width <= 0 || bounds.height <= 0) return;
  final corner = math.min(math.max(radiusX, 0.0), bounds.width / 2);
  final left = bounds.left + corner;
  final right = bounds.right - corner;
  if (right <= left) return;
  final top = bounds.top + frameWidth + width / 2;
  if (top + width / 2 > bounds.bottom) return;
  context.drawLine(
    Point(left, top),
    Point(right, top),
    Paint(look.highlightColor, strokeWidth: width),
  );
}

/// The paint of the body of a control.
///
/// The paint carries the gradient of the look and the shadow under the body.
/// The bounds are needed for the gradient: it runs along them. The shadow of
/// the look wins over the [shadow] of the control, so a theme can give the
/// body its own shadow.
Paint controlBodyPaint(
  ControlLook look,
  Color fill, {
  Rect? bounds,
  Shadow? shadow,
}) {
  final effective = look.hasShadow ? look.shadow : shadow;
  final top = look.gradientTop;
  final bottom = look.gradientBottom;
  if (top == null || bottom == null || bounds == null) {
    return Paint(fill, shadow: effective);
  }
  final gradient = LinearGradient(
    from: Point(bounds.left, bounds.top),
    to: Point(bounds.left, bounds.bottom),
    colors: [top, bottom],
  );
  return Paint(fill, shadow: effective, gradient: gradient);
}

/// The rectangle of the shine on the upper half of the body of a control.
Rect controlGlossRect(Rect bounds) =>
    Rect.fromLTWH(bounds.left, bounds.top, bounds.width, bounds.height / 2);

/// The paint of the shine on the body of a control.
///
/// The shine fades from the color of the look at the top of the bounds to
/// nothing at its bottom.
Paint controlGlossPaint(ControlLook look, Rect bounds) {
  final alpha = (look.gloss * 255).round().clamp(0, 255).toInt();
  return Paint(
    look.glossColor,
    gradient: LinearGradient(
      from: Point(bounds.left, bounds.top),
      to: Point(bounds.left, bounds.bottom),
      colors: [look.glossColor.withAlpha(alpha), look.glossColor.withAlpha(0)],
    ),
  );
}

/// Paints the shine on the upper half of the body of a control.
void paintControlGloss(
  DrawingContext context,
  Rect bounds,
  ControlLook look, {
  double radiusX = 0,
  double radiusY = 0,
  double smoothing = 0,
}) {
  if (!look.hasGloss) return;
  final rect = controlGlossRect(bounds);
  final radius = math.min(radiusY, rect.height / 2);
  final shine = math.min(radiusX, radius);
  final paint = controlGlossPaint(look, rect);
  if (smoothing > 0) {
    context.drawSquircleRect(rect, shine, radius, smoothing, paint);
  } else {
    context.drawRoundedRect(rect, shine, radius, paint);
  }
}

/// Paints the ball of a control.
///
/// The ball is a circle with the gradient of the look and the shine on it.
/// The fill is the color of the control when the look has no gradient. A line
/// of [borderWidth] stands inside the edge of the ball when [borderColor] is
/// given, so a white ball keeps its shape on a white surface.
void paintControlBall(
  DrawingContext context,
  Rect bounds,
  ControlLook look,
  Color fill, {
  Shadow? shadow,
  Color? borderColor,
  double borderWidth = 0,
}) {
  final radius = math.min(bounds.width, bounds.height) / 2;
  final circle = Path()..addRoundedRect(bounds, radius, radius);
  context.drawPath(
    circle,
    controlBodyPaint(look, fill, bounds: bounds, shadow: shadow),
  );
  if (look.hasGloss) {
    context.drawPath(circle, controlGlossPaint(look, bounds));
  }
  if (borderColor == null || borderWidth <= 0) return;
  final inset = borderWidth / 2;
  // The stroke is centered on a circle that is half of the width smaller, so
  // the line covers exactly one row of pixels inside the edge of the ball.
  final inner = Rect.fromLTWH(
    bounds.left + inset,
    bounds.top + inset,
    (bounds.width - borderWidth).clamp(0, double.infinity),
    (bounds.height - borderWidth).clamp(0, double.infinity),
  );
  if (inner.width <= 0 || inner.height <= 0) return;
  final innerRadius = math.max(0.0, radius - inset);
  context.drawPath(
    Path()..addRoundedRect(inner, innerRadius, innerRadius),
    Paint(borderColor, strokeWidth: borderWidth),
  );
}
