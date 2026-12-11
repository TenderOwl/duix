import 'controllers/drag_controller.dart';
import 'cursor.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'ui_element.dart';

/// The border between the two parts of a split view.
///
/// The handle draws a thin line and takes a wider band around it, so the
/// border can be caught with the pointer even when the line itself is thin.
/// The handle follows the pointer while the button is held and tells the
/// owner of the split view how far the pointer went.
///
/// The handle is not focusable: the keyboard belongs to the parts that it
/// divides.
final class SplitHandle extends Control {
  SplitHandle({required this.onDragged, this.width = defaultWidth}) {
    // The handle is a vertical border, so the pointer over it changes the
    // width of the parts beside it.
    cursor = Cursor.resizeHorizontal;
    _drag = DragController()..addDragListener(_dragged);
    addController(_drag);
  }

  /// The width of the band around the line that takes the pointer.
  static const double defaultWidth = 8;

  /// The thickness of the line of the handle.
  static const double defaultThickness = 1;

  /// Called with the distance the pointer went since the drag began.
  final void Function(double delta) onDragged;

  /// The width of the band around the line.
  double width;

  /// The thickness of the line.
  double thickness = defaultThickness;

  /// The color of the line.
  Color color = const Color(0x1F000000);

  late final DragController _drag;

  @override
  bool get isFocusable => false;

  /// The handle answers the press of the pointer itself, so the line knows
  /// that the border is being dragged.
  @override
  bool get handlesPointerPress => true;

  @override
  Size measureCore(Size availableSize) => Size(width, availableSize.height);

  @override
  void renderCore(DrawingContext context) {
    final rect = bounds;
    if (rect.width <= 0 || rect.height <= 0) return;
    final center = rect.left + rect.width / 2;
    context.drawLine(
      Point(center, rect.top),
      Point(center, rect.bottom),
      Paint(color, strokeWidth: thickness),
    );
  }

  void _dragged(DragEventArgs args) {
    if (args.phase != DragPhase.update) return;
    onDragged(args.totalDelta.x);
  }
}
