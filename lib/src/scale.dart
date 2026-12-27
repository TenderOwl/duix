import 'dart:math' as math;

import 'geometry.dart';

/// The scale a property is measured by.
///
/// A theme that holds a scale limits the values of the properties that are
/// measured by it, so a program cannot break the rhythm of the theme by
/// accident. A property that is measured by no scale is left alone.
enum ScaleKind {
  /// The property is free: a theme with a scale does not limit it.
  none,

  /// The property holds a spacing: a padding, a gap or a margin.
  spacing,
}

/// The steps of the grid of four pixels.
///
/// A design system that looks whole keeps every distance on a few steps, so
/// the eye reads the rhythm of the interface instead of a dozen of unrelated
/// numbers. The steps of the grid are 4, 8, 12, 16, 24 and 32 pixels, and zero
/// stands for no distance at all.
///
/// A theme holds the scale it allows in [ThemeScale], and a theme that holds
/// a scale limits the spacing of its controls to the steps of that scale.
abstract final class Spacing {
  /// The smallest step of the grid.
  static const double s4 = 4;

  /// The second step of the grid.
  static const double s8 = 8;

  /// The third step of the grid.
  static const double s12 = 12;

  /// The fourth step of the grid.
  static const double s16 = 16;

  /// The fifth step of the grid.
  static const double s24 = 24;

  /// The largest step of the grid.
  static const double s32 = 32;

  /// Every step of the grid, from the smallest to the largest.
  static const List<double> values = <double>[s4, s8, s12, s16, s24, s32];

  /// Whether the value is a step of the grid or no spacing at all.
  static bool contains(double value) => value == 0 || values.contains(value);

  /// The step of the grid that is the closest to the value.
  ///
  /// A value between two steps takes the smaller one, and a value that is
  /// smaller than the smallest step takes zero.
  static double nearest(double value) => nearestOf(values, value);

  /// The step of [steps] that is the closest to the value.
  static double nearestOf(List<double> steps, double value) {
    var best = 0.0;
    var bestDistance = value.abs();
    for (final step in steps) {
      final distance = (value - step).abs();
      if (distance < bestDistance) {
        best = step;
        bestDistance = distance;
      }
    }
    return best;
  }
}

/// The radii of the corners of a design system.
///
/// The radii of a theme come from a few steps, and the radius of an element
/// that stands inside another one follows from them: see [concentric].
abstract final class Radii {
  /// Square corners.
  static const double none = 0;

  /// The smallest radius: the corners of a control that stands inside
  /// another one.
  static const double r4 = 4;

  /// The radius of a control: a button, a field, a menu.
  static const double r8 = 8;

  /// The radius of a card, a dialog and a popup.
  static const double r12 = 12;

  /// The radius of a large panel.
  static const double r16 = 16;

  /// The radius of a sheet that covers a part of the window.
  static const double r24 = 24;

  /// Every step of the radii, from the square corners to the largest one.
  static const List<double> values = <double>[none, r4, r8, r12, r16, r24];

  /// The radius of an element that stands [inset] pixels inside an element
  /// with the radius [outer].
  ///
  /// Two rounded corners look concentric when their centers are the same
  /// point, and that happens when the inner radius is the outer one without
  /// the distance between the two edges. A card of the radius 12 that holds a
  /// button 4 pixels away from its edge gives the button the radius 8.
  ///
  /// The result never falls below [floor]. An element that stands far from the
  /// corners of its surface keeps the radius of its own: its corners are not
  /// next to the corners of the surface, so nothing has to line up, and square
  /// corners would only make it look like a mistake.
  static double concentric(double outer, double inset, {double floor = 0}) {
    final lowest = floor < 0 ? 0.0 : floor;
    final radius = outer - inset;
    return radius > lowest ? radius : lowest;
  }
}

/// The smoothing of the corners of a design system.
///
/// A corner with a radius is a quarter of a circle, and the bend of the curve
/// jumps at the place where the curve meets the side of the element. A bigger
/// smoothing makes the corner a curve that goes on without a break in its
/// bend, the way the squircle of Figma does it, so the element looks softer
/// and more whole.
///
/// The smoothing is a number from zero to one: zero keeps the quarter of a
/// circle, and one makes the corner a curve that is made of curves alone.
/// The smoothing of a small corner is little: the curve of a corner of a few
/// pixels is the same with and without it, so the small controls of a design
/// system keep the plain round corner.
abstract final class CornerSmoothing {
  /// The corners of a quarter of a circle.
  static const double none = 0;

  /// The corners of a squircle: the standard of Figma and of Apple.
  static const double squircle = 0.6;

  /// Every step of the smoothing, from the plain corner to the squircle.
  static const List<double> values = <double>[none, squircle];
}

/// The scale a theme limits its values by.
///
/// A theme that holds a scale keeps the interface whole without a designer:
/// every spacing of a control of that theme is a step of the scale. A value
/// that is not a step of the scale is a mistake of the program, and the
/// toolkit says so while it is developed: an assertion stops the program in
/// the debug build, and the release build takes the closest step instead, so
/// a shipped program never falls apart because of a padding.
///
/// A theme without a scale limits nothing, so the themes that were written
/// before the scale keep every value they hold.
final class ThemeScale {
  const ThemeScale({this.spacing = Spacing.values});

  /// The steps a spacing of the theme may take.
  ///
  /// Zero is always allowed: it stands for no spacing at all.
  final List<double> spacing;

  /// Whether the value is a step of the scale or no spacing at all.
  bool allowsSpacing(double value) => value == 0 || spacing.contains(value);

  /// The step of the scale that is the closest to the value.
  double nearestSpacing(double value) => Spacing.nearestOf(spacing, value);

  /// Brings a spacing to the scale.
  ///
  /// The value keeps itself when the scale allows it. A value that the scale
  /// does not allow fails the assertion of the debug build and takes the
  /// closest step in the release build.
  double governSpacing(double value, String name) {
    assert(
      allowsSpacing(value),
      'The theme limits the spacing to $spacing (and zero), '
      'but $name is $value.',
    );
    return allowsSpacing(value) ? value : nearestSpacing(value);
  }

  /// Brings every side of a padding to the scale.
  EdgeInsets governInsets(EdgeInsets value, String name) => EdgeInsets.only(
    left: governSpacing(value.left, '$name.left'),
    top: governSpacing(value.top, '$name.top'),
    right: governSpacing(value.right, '$name.right'),
    bottom: governSpacing(value.bottom, '$name.bottom'),
  );
}

/// The distance a shadow paints outside of the shape it falls from.
///
/// The backend blurs the silhouette of the shape with the standard deviation
/// of half of the blur radius and keeps three of them, so the shadow reaches
/// one and a half of the blur radius from the shape, and the shift of the
/// shadow moves it further. A frame that repaints a part of the window has to
/// know that distance, or the shadow is cut where the frame ends.
double shadowReach(Shadow shadow) =>
    shadow.blurRadius * 1.5 +
    math.max(shadow.offsetX.abs(), shadow.offsetY.abs());

/// The distance a halo paints outside of the shape it stands around.
///
/// The backend blurs the outline of the shape the way it blurs a shadow, so the
/// halo reaches one and a half of the blur radius from the outline, and the
/// outline itself stands half of its width outside of the shape. A width of
/// zero takes the [strokeWidth] of the paint.
double glowReach(Glow glow, {double strokeWidth = 0}) {
  final width = glow.width > 0 ? glow.width : strokeWidth;
  return width / 2 + glow.blurRadius * 1.5;
}
