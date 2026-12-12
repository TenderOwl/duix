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
  SplitHandle({
    required this.onDragged,
    Orientation orientation = Orientation.vertical,
    this.width = defaultWidth,
    this.height = defaultWidth,
  }) {
    _orientation = orientation;
    _applyCursor();
    _drag = DragController()..addDragListener(_dragged);
    addController(_drag);
  }

  /// The width of the band around the line that takes the pointer.
  static const double defaultWidth = 8;

  /// The thickness of the line of the handle.
  static const double defaultThickness = 1;

  /// Called with the drag of the pointer over the handle.
  ///
  /// The phase of the arguments says where the drag is: it began, the pointer
  /// moved, the pointer was released or the drag was cancelled.
  final void Function(DragEventArgs args) onDragged;

  Orientation _orientation = Orientation.vertical;

  /// The direction of the line of the handle.
  ///
  /// A vertical line divides the parts that stand side by side, a horizontal
  /// line divides the parts that stand one above another.
  Orientation get orientation => _orientation;
  set orientation(Orientation value) {
    if (_orientation == value) return;
    _orientation = value;
    _applyCursor();
    invalidatePaint();
  }

  /// Gives the pointer the shape of the resize of the line.
  void _applyCursor() {
    cursor = _orientation == Orientation.vertical
        ? Cursor.resizeHorizontal
        : Cursor.resizeVertical;
  }

  /// The width of the band around the line.
  double width;

  /// The height of the band around the line.
  double height;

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
  Size measureCore(Size availableSize) => _orientation == Orientation.vertical
      ? Size(width, availableSize.height)
      : Size(availableSize.width, height);

  @override
  void renderCore(DrawingContext context) {
    final rect = bounds;
    if (rect.width <= 0 || rect.height <= 0) return;
    if (_orientation == Orientation.vertical) {
      final center = rect.left + rect.width / 2;
      context.drawLine(
        Point(center, rect.top),
        Point(center, rect.bottom),
        Paint(color, strokeWidth: thickness),
      );
      return;
    }
    final center = rect.top + rect.height / 2;
    context.drawLine(
      Point(rect.left, center),
      Point(rect.right, center),
      Paint(color, strokeWidth: thickness),
    );
  }

  void _dragged(DragEventArgs args) => onDragged(args);
}
