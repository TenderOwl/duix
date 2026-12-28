import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'panel.dart';
import 'ui_element.dart';

final class StackPanel extends Panel {
  StackPanel({
    Orientation orientation = Orientation.vertical,
    double spacing = 0,
    EdgeInsets padding = EdgeInsets.zero,
    bool isFocusScope = false,
    Iterable<UIElement> children = const [],
  }) : _orientation = orientation,
       _spacing = spacing,
       _padding = padding {
    this.isFocusScope = isFocusScope;
    this.children.addAll(children);
  }

  Orientation _orientation;
  double _spacing;
  EdgeInsets _padding;

  Orientation get orientation => _orientation;
  set orientation(Orientation value) {
    if (_orientation == value) return;
    _orientation = value;
    invalidateMeasure();
  }

  double get spacing => governSpacing(_spacing, 'spacing');
  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    invalidateMeasure();
  }

  EdgeInsets get padding => governInsets(_padding, 'padding');
  set padding(EdgeInsets value) {
    if (_padding == value) return;
    _padding = value;
    invalidateMeasure();
  }

  @override
  EdgeInsets get contentInsets => padding;

  @override
  Size measureCore(Size availableSize) {
    final room = padding;
    final inner = Size(
      (availableSize.width - room.horizontal).clamp(0, double.infinity),
      (availableSize.height - room.vertical).clamp(0, double.infinity),
    );
    var mainExtent = 0.0;
    var crossExtent = 0.0;
    var visibleCount = 0;

    for (final child in children) {
      if (!child.isVisible) continue;
      final childConstraints = _orientation == Orientation.vertical
          ? Size(inner.width, double.infinity)
          : Size(double.infinity, inner.height);
      final size = child.measure(childConstraints);
      visibleCount++;
      if (_orientation == Orientation.vertical) {
        mainExtent += size.height;
        crossExtent = crossExtent > size.width ? crossExtent : size.width;
      } else {
        mainExtent += size.width;
        crossExtent = crossExtent > size.height ? crossExtent : size.height;
      }
    }
    if (visibleCount > 1) mainExtent += spacing * (visibleCount - 1);

    return room.inflateSize(
      _orientation == Orientation.vertical
          ? Size(crossExtent, mainExtent)
          : Size(mainExtent, crossExtent),
    );
  }

  @override
  void arrangeCore(Rect finalRect) {
    final content = finalRect.deflate(padding);
    final horizontal = _orientation == Orientation.horizontal;
    // A horizontal panel runs from right to left in a tree with the right to
    // left direction, so the first child stands at the right edge.
    final reversed = horizontal && isRightToLeft;
    var offset = horizontal
        ? (reversed ? content.right : content.left)
        : content.top;

    // The children that expand share the space that is left over.
    final mainExtent = horizontal ? content.width : content.height;
    var used = 0.0;
    var visibleCount = 0;
    for (final child in children) {
      if (!child.isVisible) continue;
      visibleCount++;
      final size = child.desiredSize;
      used += horizontal ? size.width : size.height;
    }
    if (visibleCount > 1) used += spacing * (visibleCount - 1);
    final leftover = math.max(0.0, mainExtent - used);
    var expanders = 0;
    for (final child in children) {
      if (child.isVisible && _expands(child)) expanders++;
    }
    final share = expanders == 0 ? 0.0 : leftover / expanders;

    for (final child in children) {
      if (!child.isVisible) continue;
      final size = child.desiredSize;
      final extra = _expands(child) ? share : 0.0;
      // The room that is left along the axis of the panel: a child that does
      // not fit takes the room that is left, and the children after it take
      // none, so the content of the panel never leaves the panel.
      final rest = horizontal
          ? (reversed ? offset - content.left : content.right - offset)
          : content.bottom - offset;
      final wanted = (horizontal ? size.width : size.height) + extra;
      final take = rest <= 0 ? 0.0 : (wanted <= rest ? wanted : rest);
      if (!horizontal) {
        child.arrange(
          Rect.fromLTWH(
            content.left,
            math.min(offset, content.bottom),
            content.width,
            take,
          ),
        );
        offset += take > 0 ? take + spacing : 0;
      } else if (reversed) {
        child.arrange(
          Rect.fromLTWH(
            math.max(offset, content.left) - take,
            content.top,
            take,
            content.height,
          ),
        );
        offset -= take > 0 ? take + spacing : 0;
      } else {
        child.arrange(
          Rect.fromLTWH(
            math.min(offset, content.right),
            content.top,
            take,
            content.height,
          ),
        );
        offset += take > 0 ? take + spacing : 0;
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

  /// Whether the child asks for the free space of the panel.
  ///
  /// The panel gives the free space along its own axis, so the child of a
  /// horizontal panel asks for it with [UIElement.expandsHorizontally] and
  /// the child of a vertical panel with [UIElement.expandsVertically].
  bool _expands(UIElement child) => _orientation == Orientation.horizontal
      ? child.expandsHorizontally
      : child.expandsVertically;
}
