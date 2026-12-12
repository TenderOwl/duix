import 'package:duix/dui.dart';

/// The frame that marks an element in the window of the program.
///
/// The frame stands in the layer of the hints of the window: the layer takes
/// no clicks, so the element under the frame stays alive and the pointer still
/// reaches it.
final class ElementHighlight extends Control {
  /// Creates a frame of the given size.
  ElementHighlight({Size size = Size.zero}) : _size = size;

  /// The color of the fill of the frame.
  static const fillColor = Color(0x333584E4);

  /// The color of the border of the frame.
  static const borderColor = Color(0xFF3584E4);

  /// The width of the border of the frame.
  static const double borderWidth = 2;

  Size _size;

  /// The size of the frame: the size of the element it marks.
  Size get size => _size;
  set size(Size value) {
    if (_size == value) return;
    _size = value;
    invalidateMeasure();
  }

  @override
  bool get isFocusable => false;

  @override
  Size measureCore(Size availableSize) => _size;

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, Paint(fillColor));
    context.drawRect(bounds, Paint(borderColor, strokeWidth: borderWidth));
  }

  @override
  UIElement? hitTestCore(Point position) => null;
}
