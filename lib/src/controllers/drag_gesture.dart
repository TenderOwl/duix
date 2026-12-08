import '../geometry.dart';
import 'gesture.dart';

/// A gesture that recognizes a drag.
///
/// The gesture recognizes its shape when the pointer goes further than the
/// threshold. Until then the pointer may go and come back, and the gesture
/// does not begin.
class DragGesture extends GestureController {
  DragGesture({super.group, super.button, this.threshold = 4.0});

  /// How far the pointer must go to begin the drag.
  final double threshold;

  @override
  bool recognizeMove(Point position) {
    final dx = position.x - startPosition.x;
    final dy = position.y - startPosition.y;
    return dx * dx + dy * dy >= threshold * threshold;
  }
}
