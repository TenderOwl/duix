import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'panel.dart';
import 'properties.dart';
import 'ui_element.dart';

/// A container that places its children by their own coordinates.
///
/// The panel follows the `GtkFixed` of GTK: a child stands at the point the
/// program gives it and keeps the size it asks for. The [leftProperty] and the
/// [topProperty] say where the child stands, the [widthProperty] and the
/// [heightProperty] say how big it is. A child without a width or a height
/// keeps the size it asks for.
///
/// The canvas does not lay its children out: it measures the box that they
/// take together and puts every child into it. The place of a child is the
/// place of its margin box, so the margin of the child keeps it away from the
/// point the program gave. A child that stands outside of the canvas is cut
/// by its edge, the way the children of a container of GTK are.
final class Canvas extends Panel {
  Canvas({bool isFocusScope = false, Iterable<UIElement> children = const []}) {
    this.isFocusScope = isFocusScope;
    this.children.addAll(children);
  }

  static const leftProperty = DuiProperty<UIElement, double>(
    name: 'Canvas.left',
    defaultValue: 0,
    affectsMeasure: true,
  );
  static const topProperty = DuiProperty<UIElement, double>(
    name: 'Canvas.top',
    defaultValue: 0,
    affectsMeasure: true,
  );
  static const widthProperty = DuiProperty<UIElement, double>(
    name: 'Canvas.width',
    defaultValue: double.infinity,
    affectsMeasure: true,
  );
  static const heightProperty = DuiProperty<UIElement, double>(
    name: 'Canvas.height',
    defaultValue: double.infinity,
    affectsMeasure: true,
  );

  static double getLeft(UIElement element) => element.getValue(leftProperty);

  static void setLeft(UIElement element, double value) {
    _validateCoordinate(value, 'left');
    element.setValue(leftProperty, value);
  }

  static double getTop(UIElement element) => element.getValue(topProperty);

  static void setTop(UIElement element, double value) {
    _validateCoordinate(value, 'top');
    element.setValue(topProperty, value);
  }

  static double getWidth(UIElement element) => element.getValue(widthProperty);

  static void setWidth(UIElement element, double value) {
    _validateSize(value, 'width');
    element.setValue(widthProperty, value);
  }

  static double getHeight(UIElement element) =>
      element.getValue(heightProperty);

  static void setHeight(UIElement element, double value) {
    _validateSize(value, 'height');
    element.setValue(heightProperty, value);
  }

  /// Places [child] at the given point, as `gtk_fixed_put` does.
  static void put(UIElement child, {double left = 0, double top = 0}) {
    setLeft(child, left);
    setTop(child, top);
  }

  @override
  Size measureCore(Size availableSize) {
    var width = 0.0;
    var height = 0.0;
    for (final child in children) {
      if (!child.isVisible) continue;
      final size = _measureChild(child);
      width = math.max(width, getLeft(child) + _widthOf(child, size.width));
      height = math.max(height, getTop(child) + _heightOf(child, size.height));
    }
    return Size(width, height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    for (final child in children) {
      if (!child.isVisible) continue;
      final size = child.desiredSize;
      child.arrange(
        Rect.fromLTWH(
          finalRect.left + getLeft(child),
          finalRect.top + getTop(child),
          _widthOf(child, size.width),
          _heightOf(child, size.height),
        ),
      );
    }
  }

  /// Measures the child without a limit, the way the canvas does.
  ///
  /// The child keeps the size it asks for, because the canvas does not share
  /// its room with anybody.
  Size _measureChild(UIElement child) {
    child.measure(const Size(double.infinity, double.infinity));
    return child.desiredSize;
  }

  double _widthOf(UIElement child, double fallback) {
    final width = getWidth(child);
    return width.isFinite ? width : fallback;
  }

  double _heightOf(UIElement child, double fallback) {
    final height = getHeight(child);
    return height.isFinite ? height : fallback;
  }

  @override
  void renderCore(DrawingContext context) {
    // A child that stands outside of the canvas is cut by its edge, the way
    // the children of a container of GTK are cut by the clip of the container.
    context.pushClipRect(bounds);
    try {
      for (final child in children) {
        child.render(context);
      }
    } finally {
      context.popClip();
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    for (final child in children.toList().reversed) {
      final hit = child.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  static void _validateCoordinate(double value, String name) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, name, 'Must be finite.');
    }
  }

  static void _validateSize(double value, String name) {
    if (value.isNaN || value < 0) {
      throw ArgumentError.value(
        value,
        name,
        'Must be non-negative and not a number.',
      );
    }
  }
}
