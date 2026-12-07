import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'path.dart';
import 'properties.dart';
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

  /// Whether the look paints a gradient.
  bool get hasGradient => gradientTop != null && gradientBottom != null;

  /// Whether the look paints a shine.
  bool get hasGloss => gloss > 0;

  /// Whether the look paints a shadow.
  bool get hasShadow =>
      shadowColor != null &&
      (shadowBlur > 0 || shadowOffsetX != 0 || shadowOffsetY != 0);

  /// The look that paints the body with a gradient of the given color.
  ///
  /// The top of the gradient is the color lightened, the bottom is the color
  /// itself. The shine and the shadow of the look stay as they are, so a
  /// control that paints a color of its own keeps the shape of the theme.
  ControlLook withColor(Color color) => ControlLook(
        gradientTop: Color.lerp(color, const Color(0xFFFFFFFF), 0.3),
        gradientBottom: color,
        gloss: gloss,
        glossColor: glossColor,
        shadowColor: shadowColor,
        shadowBlur: shadowBlur,
        shadowOffsetX: shadowOffsetX,
        shadowOffsetY: shadowOffsetY,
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
/// look has no gradient. The shine covers the upper half of the body, and the
/// shadow falls under it.
void paintControlBody(
  DrawingContext context,
  Rect bounds,
  ControlLook look,
  Color fill, {
  double radiusX = 0,
  double radiusY = 0,
}) {
  final paint = controlBodyPaint(look, fill, bounds: bounds);
  if (radiusX > 0 || radiusY > 0) {
    context.drawRoundedRect(bounds, radiusX, radiusY, paint);
  } else {
    context.drawRect(bounds, paint);
  }
  paintControlGloss(
    context,
    bounds,
    look,
    radiusX: radiusX,
    radiusY: radiusY,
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
Rect controlGlossRect(Rect bounds) => Rect.fromLTWH(
      bounds.left,
      bounds.top,
      bounds.width,
      bounds.height / 2,
    );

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
      colors: [
        look.glossColor.withAlpha(alpha),
        look.glossColor.withAlpha(0),
      ],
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
}) {
  if (!look.hasGloss) return;
  final rect = controlGlossRect(bounds);
  final radius = math.min(radiusY, rect.height / 2);
  final shine = math.min(radiusX, radius);
  context.drawRoundedRect(rect, shine, radius, controlGlossPaint(look, rect));
}

/// Paints the ball of a control.
///
/// The ball is a circle with the gradient of the look and the shine on it.
/// The fill is the color of the control when the look has no gradient.
void paintControlBall(
  DrawingContext context,
  Rect bounds,
  ControlLook look,
  Color fill, {
  Shadow? shadow,
}) {
  final radius = math.min(bounds.width, bounds.height) / 2;
  final circle = Path()..addRoundedRect(bounds, radius, radius);
  context.drawPath(
    circle,
    controlBodyPaint(look, fill, bounds: bounds, shadow: shadow),
  );
  if (!look.hasGloss) return;
  context.drawPath(circle, controlGlossPaint(look, bounds));
}
