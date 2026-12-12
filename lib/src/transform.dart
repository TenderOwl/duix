import 'dart:math' as math;

import 'geometry.dart';

/// A matrix of the plane.
///
/// The matrix has three rows and three columns, and the last row is always
/// zero, zero and one, so the matrix keeps the plane a plane. The numbers
/// stand the way they stand in Skia: a point goes through the matrix as
///
/// ```text
/// x' = a * x + b * y + c
/// y' = d * x + e * y + f
/// ```
final class Matrix {
  const Matrix(this.a, this.b, this.c, this.d, this.e, this.f);

  /// The matrix that changes nothing.
  static const Matrix identity = Matrix(1, 0, 0, 0, 1, 0);

  final double a;
  final double b;
  final double c;
  final double d;
  final double e;
  final double f;

  /// The point after the matrix.
  Point map(Point point) =>
      Point(a * point.x + b * point.y + c, d * point.x + e * point.y + f);

  /// The point before the matrix.
  ///
  /// A matrix that flattens the plane has no opposite, so the point stays
  /// where it is.
  Point unmap(Point point) => inverse.map(point);

  /// The matrix that takes the matrix back.
  Matrix get inverse {
    final determinant = a * e - b * d;
    if (determinant == 0) return identity;
    return Matrix(
      e / determinant,
      -b / determinant,
      (b * f - e * c) / determinant,
      -d / determinant,
      a / determinant,
      (d * c - a * f) / determinant,
    );
  }

  /// The matrix that comes after the matrix.
  ///
  /// The point goes through the right matrix first and then through the left
  /// one, so the left matrix stands closer to the drawing.
  Matrix operator *(Matrix other) => Matrix(
    a * other.a + b * other.d,
    a * other.b + b * other.e,
    a * other.c + b * other.f + c,
    d * other.a + e * other.d,
    d * other.b + e * other.e,
    d * other.c + e * other.f + f,
  );

  @override
  bool operator ==(Object other) =>
      other is Matrix &&
      other.a == a &&
      other.b == b &&
      other.c == c &&
      other.d == d &&
      other.e == e &&
      other.f == f;

  @override
  int get hashCode => Object.hash(a, b, c, d, e, f);

  @override
  String toString() => 'Matrix($a, $b, $c, $d, $e, $f)';
}

/// A change of the drawing: a shift, a scale and a turn.
///
/// The transform follows the transform of a visual of WPF: it changes the
/// drawing of an element and of its descendants, but not the place they take
/// in the layout. The turn is in radians, and the scale of an axis may differ
/// from the scale of the other one.
final class Transform {
  const Transform({
    this.offsetX = 0,
    this.offsetY = 0,
    this.scaleX = 1,
    this.scaleY = 1,
    this.rotation = 0,
  });

  /// The transform that changes nothing.
  static const Transform identity = Transform();

  /// A turn of a quarter.
  static const double quarterTurn = math.pi / 2;

  /// A turn of half a circle.
  static const double halfTurn = math.pi;

  /// The shift of the drawing along the x axis.
  final double offsetX;

  /// The shift of the drawing along the y axis.
  final double offsetY;

  /// The scale of the drawing along the x axis.
  final double scaleX;

  /// The scale of the drawing along the y axis.
  final double scaleY;

  /// The turn of the drawing in radians.
  final double rotation;

  /// Whether the transform changes nothing.
  bool get isIdentity =>
      offsetX == 0 &&
      offsetY == 0 &&
      scaleX == 1 &&
      scaleY == 1 &&
      rotation == 0;

  /// The matrix of the transform about [origin].
  ///
  /// The origin is the point of the plane that stays where it is: the scale
  /// and the turn happen around it.
  Matrix matrixAbout(Point origin) {
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    final a = scaleX * cos;
    final b = -scaleX * sin;
    final d = scaleY * sin;
    final e = scaleY * cos;
    return Matrix(
      a,
      b,
      origin.x + offsetX - (a * origin.x + b * origin.y),
      d,
      e,
      origin.y + offsetY - (d * origin.x + e * origin.y),
    );
  }

  /// The point after the transform about [origin].
  Point map(Point point, {Point origin = Point.zero}) =>
      matrixAbout(origin).map(point);

  /// The point before the transform about [origin].
  Point unmap(Point point, {Point origin = Point.zero}) =>
      matrixAbout(origin).unmap(point);
}
