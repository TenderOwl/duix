// The shape of a rectangle with the corners of a squircle.
//
// A rounded rectangle cuts its corners with a quarter of a circle, and the
// curvature of the corner jumps from nothing at the edge to the curvature of
// the circle at the arc. The eye sees that jump as a small break on a large
// radius. A squircle replaces the quarter of a circle with a curve whose
// curvature grows from nothing to the curvature of the circle, so the edge and
// the corner meet without a break.
//
// The curve of the corner is a cubic Bezier that leaves the edge, an arc of
// the circle that stands inside the corner and another cubic Bezier that comes
// back to the edge. The smoothing tells how much of the corner the Beziers
// take: at zero the corner is a quarter of a circle, at one the whole corner
// is Beziers. The shape is the one of Figma and of Apple, and the smoothing of
// 0.6 is the shape of the icons of iOS.
//
// The numbers of the corner are given for a corner of the radius of one, so a
// corner with two radii is the same corner stretched.
#ifndef DUI_SQUIRCLE_H_
#define DUI_SQUIRCLE_H_

#include <algorithm>
#include <cmath>

#include "include/core/SkPath.h"
#include "include/core/SkPathBuilder.h"
#include "include/core/SkRect.h"

namespace dui {

// The number of the circle.
constexpr double kSquirclePi = 3.14159265358979323846;

// The numbers of one corner of a squircle.
struct SquircleCorner {
  // The length the corner takes along the edge of the corner.
  double p = 1.0;
  // The length of the arc of the corner.
  double arc = 1.0;
  // The handles of the first Bezier of the corner.
  double a = 0.0;
  double b = 0.0;
  // The handle of the second Bezier of the corner.
  double c = 0.0;
  // The offset of the arc of the corner from the edge of the corner.
  double d = 0.0;
  // The angle of the corner in degrees. The arc of the corner sweeps
  // 90 degrees less twice this angle.
  double beta = 0.0;
};

// Solves the numbers of one corner from the smoothing.
//
// The smoothing is a number from zero to one. Zero gives the quarter of a
// circle, and one gives a corner that is made of Beziers alone.
inline SquircleCorner squircle_corner(double smoothing) {
  SquircleCorner corner;
  const double s = std::clamp(smoothing, 0.0, 1.0);
  // The angle of the corner is a quarter of the angle of the whole corner.
  corner.beta = s * 45.0;
  const double radians = corner.beta * kSquirclePi / 180.0;
  const double half = std::tan(radians / 2.0);
  corner.p = 1.0 + s;
  corner.arc = std::cos(radians) - std::sin(radians);
  corner.d = 1.0 - std::cos(radians);
  corner.c = half * std::cos(radians);
  corner.b = (s + std::sin(radians) - half * std::cos(radians)) / 3.0;
  corner.a = 2.0 * corner.b;
  return corner;
}

// Builds the path of a rectangle with the corners of a squircle.
//
// The radii of the corners cannot be greater than the half of the side they
// belong to, or the corners of the shape would meet each other. The corner
// takes (1 + smoothing) radii along every edge, and two corners share an edge,
// so the smoothing of the corner is limited by the length of the edge.
inline void squircle_path(
    SkPath* path,
    const SkRect& rect,
    double radius_x,
    double radius_y,
    double smoothing) {
  if (path == nullptr) return;
  const double rx = std::min(radius_x, rect.width() / 2.0);
  const double ry = std::min(radius_y, rect.height() / 2.0);
  if (rx <= 0 || ry <= 0) {
    SkPathBuilder builder;
    builder.addRect(rect);
    *path = builder.detach();
    return;
  }
  const double budget =
      std::min(rect.width() / (2.0 * rx), rect.height() / (2.0 * ry));
  const auto corner = squircle_corner(std::min(smoothing, budget - 1.0));

  // The numbers of the corner, stretched to the radii of the shape.
  const double a_x = corner.a * rx;
  const double ab_x = (corner.a + corner.b) * rx;
  const double e_x = (corner.a + corner.b + corner.c) * rx;
  const double d_x = corner.d * rx;
  const double c_x = corner.c * rx;
  const double bc_x = (corner.b + corner.c) * rx;
  const double a_y = corner.a * ry;
  const double ab_y = (corner.a + corner.b) * ry;
  const double e_y = (corner.a + corner.b + corner.c) * ry;
  const double d_y = corner.d * ry;
  const double c_y = corner.c * ry;
  const double bc_y = (corner.b + corner.c) * ry;
  const double p_x = corner.p * rx;
  const double p_y = corner.p * ry;
  // The arc of the corner sweeps the angle of the quarter of a circle less
  // twice the angle of the corner.
  const auto sweep = static_cast<SkScalar>(90.0 - 2.0 * corner.beta);

  const auto left = static_cast<SkScalar>(rect.left());
  const auto top = static_cast<SkScalar>(rect.top());
  const auto right = static_cast<SkScalar>(rect.right());
  const auto bottom = static_cast<SkScalar>(rect.bottom());
  const auto fx = static_cast<SkScalar>(rx);
  const auto fy = static_cast<SkScalar>(ry);

  SkPathBuilder builder;
  // The upper right corner. The path comes along the upper edge and leaves
  // along the right edge.
  builder.moveTo(right - static_cast<SkScalar>(p_x), top);
  builder.rCubicTo(
      static_cast<SkScalar>(a_x), 0,
      static_cast<SkScalar>(ab_x), 0,
      static_cast<SkScalar>(e_x), static_cast<SkScalar>(d_y));
  builder.arcTo(
      SkRect::MakeLTRB(right - 2 * fx, top, right, top + 2 * fy),
      static_cast<SkScalar>(270.0 + corner.beta),
      sweep,
      false);
  builder.rCubicTo(
      static_cast<SkScalar>(d_x), static_cast<SkScalar>(c_y),
      static_cast<SkScalar>(d_x), static_cast<SkScalar>(bc_y),
      static_cast<SkScalar>(d_x), static_cast<SkScalar>(e_y));
  // The right edge and the lower right corner.
  builder.lineTo(right, bottom - static_cast<SkScalar>(p_y));
  builder.rCubicTo(
      0, static_cast<SkScalar>(a_y),
      0, static_cast<SkScalar>(ab_y),
      -static_cast<SkScalar>(d_x), static_cast<SkScalar>(e_y));
  builder.arcTo(
      SkRect::MakeLTRB(right - 2 * fx, bottom - 2 * fy, right, bottom),
      static_cast<SkScalar>(corner.beta),
      sweep,
      false);
  builder.rCubicTo(
      -static_cast<SkScalar>(c_x), static_cast<SkScalar>(d_y),
      -static_cast<SkScalar>(bc_x), static_cast<SkScalar>(d_y),
      -static_cast<SkScalar>(e_x), static_cast<SkScalar>(d_y));
  // The lower edge and the lower left corner.
  builder.lineTo(left + static_cast<SkScalar>(p_x), bottom);
  builder.rCubicTo(
      -static_cast<SkScalar>(a_x), 0,
      -static_cast<SkScalar>(ab_x), 0,
      -static_cast<SkScalar>(e_x), -static_cast<SkScalar>(d_y));
  builder.arcTo(
      SkRect::MakeLTRB(left, bottom - 2 * fy, left + 2 * fx, bottom),
      static_cast<SkScalar>(90.0 + corner.beta),
      sweep,
      false);
  builder.rCubicTo(
      -static_cast<SkScalar>(d_x), -static_cast<SkScalar>(c_y),
      -static_cast<SkScalar>(d_x), -static_cast<SkScalar>(bc_y),
      -static_cast<SkScalar>(d_x), -static_cast<SkScalar>(e_y));
  // The left edge and the upper left corner.
  builder.lineTo(left, top + static_cast<SkScalar>(p_y));
  builder.rCubicTo(
      0, -static_cast<SkScalar>(a_y),
      0, -static_cast<SkScalar>(ab_y),
      static_cast<SkScalar>(d_x), -static_cast<SkScalar>(e_y));
  builder.arcTo(
      SkRect::MakeLTRB(left, top, left + 2 * fx, top + 2 * fy),
      static_cast<SkScalar>(180.0 + corner.beta),
      sweep,
      false);
  builder.rCubicTo(
      static_cast<SkScalar>(c_x), -static_cast<SkScalar>(d_y),
      static_cast<SkScalar>(bc_x), -static_cast<SkScalar>(d_y),
      static_cast<SkScalar>(e_x), -static_cast<SkScalar>(d_y));
  builder.close();
  *path = builder.detach();
}

}  // namespace dui

#endif  // DUI_SQUIRCLE_H_
