import 'dart:async';

import 'controllers/drag_controller.dart';
import 'cursor.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'ui_element.dart';

/// The border between the two parts of a split view.
///
/// The handle draws a thin line and takes a wider band around it, so the
/// border can be caught with the pointer even when the line itself is thin.
/// The handle follows the pointer while the button is held and tells the
/// owner of the split view how far the pointer went.
///
/// The line stands out under the pointer, but only after the pointer has
/// rested over it for a while: the line of a border that changes the width
/// should not blink every time the pointer passes over it on its way
/// somewhere else.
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
    addHandler(UIElement.pointerEnter, _pointerEnter);
    addHandler(UIElement.pointerLeave, _pointerLeave);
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

  /// The color of the line under the pointer.
  ///
  /// A color of no color keeps the line as it is under the pointer as well.
  Color hoverColor = const Color(0x00000000);

  /// The time the pointer rests over the line before the line stands out.
  Duration hoverDelay = defaultHoverDelay;

  /// The time the pointer rests over the line before the line stands out.
  static const Duration defaultHoverDelay = Duration(milliseconds: 120);

  /// Whether the line stands out under the pointer.
  bool get isHighlighted => _isHighlighted;

  bool _isHighlighted = false;
  Timer? _hoverTimer;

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
    final paint = Paint(
      _isHighlighted ? hoverColor : color,
      strokeWidth: thickness,
    );
    if (_orientation == Orientation.vertical) {
      final center = rect.left + rect.width / 2;
      context.drawLine(
        Point(center, rect.top),
        Point(center, rect.bottom),
        paint,
      );
      return;
    }
    final center = rect.top + rect.height / 2;
    context.drawLine(
      Point(rect.left, center),
      Point(rect.right, center),
      paint,
    );
  }

  /// The pointer came over the line.
  ///
  /// The line stands out only after the pointer has rested over it for a
  /// while, so a pointer that passes over the border on its way somewhere
  /// else leaves no trace.
  void _pointerEnter(Object sender, PointerEventArgs args) {
    _hoverTimer?.cancel();
    _hoverTimer = Timer(hoverDelay, () {
      _hoverTimer = null;
      if (_isHighlighted) return;
      _isHighlighted = true;
      invalidatePaint();
    });
  }

  /// The pointer left the line.
  ///
  /// The line goes back to its own color at once: the pointer is not over it
  /// anymore, and a line that waits before it fades away would keep a trace
  /// of the pointer that is gone.
  void _pointerLeave(Object sender, PointerEventArgs args) {
    _hoverTimer?.cancel();
    _hoverTimer = null;
    if (!_isHighlighted) return;
    _isHighlighted = false;
    invalidatePaint();
  }

  @override
  void onUnmounted() {
    _hoverTimer?.cancel();
    _hoverTimer = null;
    super.onUnmounted();
  }

  void _dragged(DragEventArgs args) => onDragged(args);
}
