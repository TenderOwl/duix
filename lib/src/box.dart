import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'panel.dart';
import 'ui_element.dart';

/// A container that arranges its children into a single row or a column.
///
/// The box follows `GtkBox` of GTK 4. The [orientation] decides whether the
/// children stand in a row or in a column, [spacing] is the space between
/// them and [homogeneous] gives every child the same size along the axis.
/// A horizontal box runs from right to left in a tree with the right to left
/// direction.
///
/// The margins of the box are the margins of the element: [margins] writes
/// all four sides at once, and [marginTop], [marginBottom], [marginLeft] and
/// [marginRight] write a single side.
///
/// A child that asks for the leftover space ([UIElement.expandsHorizontally]
/// or [UIElement.expandsVertically]) gets an equal share of the space the box
/// does not need, so a spacer pushes the children that follow it to the far
/// end of the box.
final class Box extends Panel {
  Box({
    Orientation orientation = Orientation.vertical,
    double spacing = 0,
    bool homogeneous = false,
    EdgeInsets margins = EdgeInsets.zero,
    bool isFocusScope = false,
    Iterable<UIElement> children = const [],
  }) : _orientation = orientation,
       _spacing = _validateSpacing(spacing),
       _homogeneous = homogeneous {
    this.isFocusScope = isFocusScope;
    margin = margins;
    this.children.addAll(children);
  }

  Orientation _orientation;
  double _spacing;
  bool _homogeneous;

  Orientation get orientation => _orientation;
  set orientation(Orientation value) {
    if (_orientation == value) return;
    _orientation = value;
    invalidateMeasure();
  }

  double get spacing => governSpacing(_spacing, 'spacing');
  set spacing(double value) {
    _validateSpacing(value);
    if (_spacing == value) return;
    _spacing = value;
    invalidateMeasure();
  }

  bool get homogeneous => _homogeneous;
  set homogeneous(bool value) {
    if (_homogeneous == value) return;
    _homogeneous = value;
    invalidateMeasure();
  }

  EdgeInsets get margins => margin;
  set margins(EdgeInsets value) => margin = value;

  double get marginTop => margin.top;
  set marginTop(double value) => margin = _withMargins(top: value);

  double get marginBottom => margin.bottom;
  set marginBottom(double value) => margin = _withMargins(bottom: value);

  double get marginLeft => margin.left;
  set marginLeft(double value) => margin = _withMargins(left: value);

  double get marginRight => margin.right;
  set marginRight(double value) => margin = _withMargins(right: value);

  /// Adds [child] after every other child, as `gtk_box_append` does.
  void append(UIElement child) => children.add(child);

  /// Adds [child] before every other child, as `gtk_box_prepend` does.
  void prepend(UIElement child) => children.insert(0, child);

  /// Inserts [child] right after [sibling].
  ///
  /// A null sibling puts the child at the beginning, the way
  /// `gtk_box_insert_child_after` does.
  void appendAfter(UIElement child, UIElement? sibling) {
    if (sibling == null) {
      children.insert(0, child);
      return;
    }
    final index = children.indexOf(sibling);
    if (index < 0) {
      throw ArgumentError.value(
        sibling,
        'sibling',
        'The element is not a child of this box.',
      );
    }
    children.insert(index + 1, child);
  }

  /// Removes [child] from the box, as `gtk_box_remove` does.
  void remove(UIElement child) {
    final index = children.indexOf(child);
    if (index < 0) {
      throw ArgumentError.value(
        child,
        'child',
        'The element is not a child of this box.',
      );
    }
    children.removeAt(index);
  }

  /// Moves [child] right after [sibling].
  ///
  /// A null sibling moves the child to the beginning, the way
  /// `gtk_box_reorder_child_after` does. The child keeps its state: it stays
  /// mounted and keeps the focus it holds.
  void reorderAfter(UIElement child, UIElement? sibling) {
    final from = children.indexOf(child);
    if (from < 0) {
      throw ArgumentError.value(
        child,
        'child',
        'The element is not a child of this box.',
      );
    }
    var target = 0;
    if (sibling != null) {
      final siblingIndex = children.indexOf(sibling);
      if (siblingIndex < 0) {
        throw ArgumentError.value(
          sibling,
          'sibling',
          'The element is not a child of this box.',
        );
      }
      if (siblingIndex == from) return;
      // The place counts the list the child leaves behind.
      target = siblingIndex > from ? siblingIndex : siblingIndex + 1;
    }
    children.moveTo(target, child);
  }

  @override
  Size measureCore(Size availableSize) {
    final horizontal = _orientation == Orientation.horizontal;
    final crossAvailable = horizontal
        ? availableSize.height
        : availableSize.width;
    var mainExtent = 0.0;
    var largestMain = 0.0;
    var crossExtent = 0.0;
    var visibleCount = 0;

    for (final child in children) {
      if (!child.isVisible) continue;
      final size = child.measure(
        horizontal
            ? Size(double.infinity, crossAvailable)
            : Size(crossAvailable, double.infinity),
      );
      visibleCount++;
      final main = horizontal ? size.width : size.height;
      final cross = horizontal ? size.height : size.width;
      mainExtent += main;
      if (main > largestMain) largestMain = main;
      if (cross > crossExtent) crossExtent = cross;
    }
    if (_homogeneous) mainExtent = largestMain * visibleCount;
    if (visibleCount > 1) mainExtent += spacing * (visibleCount - 1);

    return horizontal
        ? Size(mainExtent, crossExtent)
        : Size(crossExtent, mainExtent);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final horizontal = _orientation == Orientation.horizontal;
    // A horizontal box runs from right to left in a tree with the right to
    // left direction, so the first child stands at the right edge.
    final reversed = horizontal && isRightToLeft;
    final mainExtent = horizontal ? finalRect.width : finalRect.height;
    final crossExtent = horizontal ? finalRect.height : finalRect.width;
    final crossStart = horizontal ? finalRect.top : finalRect.left;

    // The children that expand share the space that is left over.
    var used = 0.0;
    var largestMain = 0.0;
    var visibleCount = 0;
    var expanders = 0;
    for (final child in children) {
      if (!child.isVisible) continue;
      visibleCount++;
      final size = child.desiredSize;
      final main = horizontal ? size.width : size.height;
      used += main;
      if (main > largestMain) largestMain = main;
      if (_expands(child)) expanders++;
    }
    if (_homogeneous) used = largestMain * visibleCount;
    if (visibleCount > 1) used += spacing * (visibleCount - 1);
    final leftover = math.max(0.0, mainExtent - used);
    final share = expanders == 0 ? 0.0 : leftover / expanders;

    var offset = horizontal
        ? (reversed ? finalRect.right : finalRect.left)
        : finalRect.top;

    for (final child in children) {
      if (!child.isVisible) continue;
      final size = child.desiredSize;
      final naturalMain = horizontal ? size.width : size.height;
      final main =
          (_homogeneous ? largestMain : naturalMain) +
          (_expands(child) ? share : 0.0);
      if (!horizontal) {
        child.arrange(Rect.fromLTWH(crossStart, offset, crossExtent, main));
        offset += main + spacing;
      } else if (reversed) {
        child.arrange(
          Rect.fromLTWH(offset - main, crossStart, main, crossExtent),
        );
        offset -= main + spacing;
      } else {
        child.arrange(Rect.fromLTWH(offset, crossStart, main, crossExtent));
        offset += main + spacing;
      }
    }
  }

  @override
  void renderCore(DrawingContext context) {
    for (final child in children) {
      child.render(context);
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

  /// Whether the child asks for the free space of the box.
  ///
  /// The box gives the free space along its own axis, so the child of a
  /// horizontal box asks for it with [UIElement.expandsHorizontally] and the
  /// child of a vertical box with [UIElement.expandsVertically].
  bool _expands(UIElement child) => _orientation == Orientation.horizontal
      ? child.expandsHorizontally
      : child.expandsVertically;

  EdgeInsets _withMargins({
    double? left,
    double? top,
    double? right,
    double? bottom,
  }) => EdgeInsets.only(
    left: left ?? margin.left,
    top: top ?? margin.top,
    right: right ?? margin.right,
    bottom: bottom ?? margin.bottom,
  );

  static double _validateSpacing(double value) {
    if (value < 0 || !value.isFinite) {
      throw ArgumentError.value(
        value,
        'spacing',
        'Must be finite and non-negative.',
      );
    }
    return value;
  }
}
