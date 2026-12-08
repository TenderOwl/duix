import '../geometry.dart';
import 'gesture.dart';

/// A gesture that recognizes a click.
///
/// The gesture recognizes its shape when the pointer is released near the
/// place of the press: the pointer may go a little, but not far. The gesture
/// takes the sequence of the pointer at the release, so a drag in the same
/// group wins when the pointer goes far.
class ClickGesture extends GestureController {
  ClickGesture({super.group, super.button, this.tolerance = 4.0});

  /// How far the pointer may go and still be a click.
  final double tolerance;

  @override
  bool recognizeRelease(Point position) {
    final dx = position.x - startPosition.x;
    final dy = position.y - startPosition.y;
    return dx * dx + dy * dy <= tolerance * tolerance;
  }
}
