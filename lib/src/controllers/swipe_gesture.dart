import 'dart:math' as math;

import '../events.dart';
import '../geometry.dart';
import 'gesture.dart';

/// A gesture that recognizes a swipe.
///
/// The gesture recognizes its shape when the pointer goes far enough and
/// moves fast enough: a slow drag is not a swipe.
class SwipeGesture extends GestureController {
  SwipeGesture({
    super.group,
    super.button,
    this.distance = 40.0,
    this.speed = 0.5,
  });

  /// How far the pointer must go to begin the swipe.
  final double distance;

  /// The least speed of the pointer, in points a millisecond.
  final double speed;

  final _watch = Stopwatch();

  @override
  void onPressed(PointerEventArgs args) {
    _watch
      ..reset()
      ..start();
  }

  @override
  bool recognizeMove(Point position) {
    final dx = position.x - startPosition.x;
    final dy = position.y - startPosition.y;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length < distance) return false;
    final elapsed = _watch.elapsedMilliseconds;
    if (elapsed <= 0) return false;
    return length / elapsed >= speed;
  }
}
