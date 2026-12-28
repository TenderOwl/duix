import 'dart:math' as math;

import 'geometry.dart';

/// A color in the Oklch space.
///
/// The Oklch space names a color by three numbers: the lightness says how
/// bright the color is, the chroma says how far the color stands from the
/// gray of the same lightness, and the hue says where on the circle of the
/// colors the color stands.
///
/// The space is the one of the CSS Color 4 and the one of the tools that
/// draw a palette as steps of lightness. A theme of steps is easy to read:
/// the layers of a window are steps of the same lightness apart, so the eye
/// tells them from each other without a shadow.
///
/// The hue is in degrees: zero stands for red, 120 for green, 240 for blue
/// and 360 for red again.
final class Oklch {
  const Oklch(this.lightness, this.chroma, this.hue);

  /// The lightness of the color.
  ///
  /// Zero is black and one is white. A color that stands above a canvas in a
  /// dark theme has a lightness of its own: the greater the lightness, the
  /// nearer the color stands to the light.
  final double lightness;

  /// The chroma of the color.
  ///
  /// The chroma tells how far the color stands from the gray of the same
  /// lightness: zero is a gray and a great chroma is a pure color. A small
  /// chroma tints a gray without making it a color.
  final double chroma;

  /// The hue of the color in degrees.
  final double hue;

  /// The color of the layers in the sRGB space of the screen.
  ///
  /// The alpha tells how much of the color is seen: zero is invisible and 255
  /// is opaque.
  Color toColor({int alpha = 0xFF}) =>
      oklch(lightness, chroma, hue, alpha: alpha);
}

/// The color of the layers of the Oklch space.
///
/// The function takes the lightness, the chroma and the hue in degrees and
/// gives the color of the screen. The channels that fall outside of the space
/// of the screen are cut off, so the color that comes out is always a color
/// that the screen can show.
///
/// ```dart
/// // The canvas of a dark theme and the card above it are steps of the same
/// // lightness apart, and both of them carry the tint of the accent.
/// final canvas = oklch(0.18, 0.012, 250);
/// final card = oklch(0.215, 0.012, 250);
/// ```
Color oklch(double lightness, double chroma, double hue, {int alpha = 0xFF}) {
  final radians = hue * math.pi / 180;
  final a = chroma * math.cos(radians);
  final b = chroma * math.sin(radians);

  // The Oklch space comes to the Oklab space, and the Oklab space comes to
  // the linear sRGB space of the screen.
  final lRoot = lightness + 0.3963377774 * a + 0.2158037573 * b;
  final mRoot = lightness - 0.1055613458 * a - 0.0638541728 * b;
  final sRoot = lightness - 0.0894841775 * a - 1.2914855480 * b;
  final l = lRoot * lRoot * lRoot;
  final m = mRoot * mRoot * mRoot;
  final s = sRoot * sRoot * sRoot;

  final red = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s;
  final green = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s;
  final blue = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s;

  return Color(
    ((alpha < 0 ? 0 : (alpha > 255 ? 255 : alpha)) << 24) |
        (_channel(red) << 16) |
        (_channel(green) << 8) |
        _channel(blue),
  );
}

/// A channel of the linear sRGB space in the form of the screen.
///
/// The screen takes the channel with a curve: the small values of the linear
/// space are brighter than they look in the linear space, so the curve gives
/// them back their own place.
int _channel(double value) {
  final encoded = value <= 0.0031308
      ? 12.92 * value
      : 1.055 * math.pow(value, 1 / 2.4).toDouble() - 0.055;
  return (encoded * 255).round().clamp(0, 255);
}

/// The light of a color.
///
/// The value tells how much light the color sends back to the eye: zero is
/// the black of the screen and one is the white of it. The number is the one
/// of the WCAG, so a theme may tell the contrast of its own colors with it.
///
/// The alpha of the color does not count: the color is read as if it were
/// opaque, so the number of a color with a transparency is the number of the
/// color under it.
double relativeLuminance(Color color) {
  final value = color.value;
  double channel(int shift) {
    final c = ((value >> shift) & 0xFF) / 255.0;
    return c <= 0.03928
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0);
}

/// The contrast of two colors.
///
/// The number tells how far the two colors stand from each other: one is the
/// same color, and twenty-one is the black of the screen against the white of
/// it. The text of a theme is read against the fill under it, so a theme may
/// pick the color of its text with the number.
///
/// The alpha of the colors does not count: the colors are read as if they
/// were opaque.
double contrastRatio(Color first, Color second) {
  final a = relativeLuminance(first);
  final b = relativeLuminance(second);
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}
