import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'panel.dart';
import 'ui_element.dart';

/// A container that wraps its children into lines.
///
/// The panel follows the `AdwWrapBox` of libadwaita: the children stand in a
/// row, and a new line starts when the next child does not fit into the line.
/// The [orientation] decides whether the lines are rows or columns, the
/// [spacing] is the space between the children of one line, and the
/// [lineSpacing] is the space between the lines.
///
/// The children keep their natural size along the axis of the line, and they
/// are placed along the other axis by their own alignment. A child that asks
/// for the leftover space ([UIElement.expandsHorizontally] or
/// [UIElement.expandsVertically]) gets an equal share of the space that is
/// left in its line, the way the `hexpand` and the `vexpand` of GTK work in a
/// box.
final class WrapPanel extends Panel {
  WrapPanel({
    Orientation orientation = Orientation.horizontal,
    double spacing = 0,
    double lineSpacing = 0,
    bool isFocusScope = false,
    Iterable<UIElement> children = const [],
  }) : _orientation = orientation,
       _spacing = _validateSpacing(spacing, 'spacing'),
       _lineSpacing = _validateSpacing(lineSpacing, 'lineSpacing') {
    this.isFocusScope = isFocusScope;
    this.children.addAll(children);
  }

  Orientation _orientation;
  double _spacing;
  double _lineSpacing;

  Orientation get orientation => _orientation;
  set orientation(Orientation value) {
    if (_orientation == value) return;
    _orientation = value;
    invalidateMeasure();
  }

  double get spacing => governSpacing(_spacing, 'spacing');
  set spacing(double value) {
    _validateSpacing(value, 'spacing');
    if (_spacing == value) return;
    _spacing = value;
    invalidateMeasure();
  }

  double get lineSpacing => governSpacing(_lineSpacing, 'lineSpacing');
  set lineSpacing(double value) {
    _validateSpacing(value, 'lineSpacing');
    if (_lineSpacing == value) return;
    _lineSpacing = value;
    invalidateMeasure();
  }

  /// Whether the children stand in rows.
  bool get _horizontal => _orientation == Orientation.horizontal;

  @override
  Size measureCore(Size availableSize) {
    final lines = _buildLines(
      _horizontal ? availableSize.width : availableSize.height,
      _horizontal ? availableSize.height : availableSize.width,
    );

    var main = 0.0;
    var cross = 0.0;
    for (final line in lines) {
      if (line.mainExtent > main) main = line.mainExtent;
      cross += line.crossExtent;
    }
    if (lines.length > 1) cross += lineSpacing * (lines.length - 1);

    return _horizontal ? Size(main, cross) : Size(cross, main);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final horizontal = _horizontal;
    // A horizontal panel runs from right to left in a tree with the right to
    // left direction, so the first child stands at the right edge.
    final reversed = horizontal && isRightToLeft;
    final mainAvailable = horizontal ? finalRect.width : finalRect.height;
    final lines = _buildLines(
      mainAvailable,
      horizontal ? finalRect.height : finalRect.width,
    );

    var crossOffset = horizontal ? finalRect.top : finalRect.left;
    for (final line in lines) {
      // The children that expand share the space that is left in the line.
      final leftover = math.max(0.0, mainAvailable - line.mainExtent);
      var expanders = 0;
      for (final child in line.children) {
        if (_expands(child)) expanders++;
      }
      final share = expanders == 0 ? 0.0 : leftover / expanders;

      var offset = horizontal
          ? (reversed ? finalRect.right : finalRect.left)
          : finalRect.top;
      var used = 0.0;
      for (var index = 0; index < line.children.length; index++) {
        final child = line.children[index];
        final size = line.sizes[index];
        final naturalMain = horizontal ? size.width : size.height;
        // The child that does not fit the line is shrunk to the space that is
        // left, the way the children of a box are squeezed.
        final remaining = mainAvailable - used - (index > 0 ? spacing : 0);
        var main = naturalMain + (_expands(child) ? share : 0);
        if (main > remaining) main = math.max(0, remaining);

        if (!horizontal) {
          child.arrange(
            Rect.fromLTWH(crossOffset, offset, line.crossExtent, main),
          );
          offset += main + spacing;
        } else if (reversed) {
          child.arrange(
            Rect.fromLTWH(offset - main, crossOffset, main, line.crossExtent),
          );
          offset -= main + spacing;
        } else {
          child.arrange(
            Rect.fromLTWH(offset, crossOffset, main, line.crossExtent),
          );
          offset += main + spacing;
        }
        used += main + (index > 0 ? spacing : 0);
      }
      crossOffset += line.crossExtent + lineSpacing;
    }
  }

  /// Splits the children into lines for the room along the axis.
  ///
  /// A child that does not fit into the line that is being filled starts a new
  /// line, the way the words of a paragraph do.
  List<_WrapLine> _buildLines(double mainAvailable, double crossAvailable) {
    final lines = <_WrapLine>[];
    var line = _WrapLine();
    var used = 0.0;

    for (final child in children) {
      if (!child.isVisible) continue;
      final size = child.measure(
        _horizontal
            ? Size(mainAvailable, crossAvailable)
            : Size(crossAvailable, mainAvailable),
      );
      final main = _horizontal ? size.width : size.height;
      final cross = _horizontal ? size.height : size.width;

      if (line.children.isNotEmpty) {
        final remaining = mainAvailable - used - spacing;
        if (main > remaining) {
          lines.add(line);
          line = _WrapLine();
          used = 0;
        }
      }
      if (line.children.isNotEmpty) used += spacing;
      used += main;
      line.children.add(child);
      line.sizes.add(size);
      line.mainExtent = used;
      if (cross > line.crossExtent) line.crossExtent = cross;
    }
    if (line.children.isNotEmpty) lines.add(line);
    return lines;
  }

  /// Whether the child asks for the free space of the panel.
  ///
  /// The panel gives the free space along its own axis, so the child of a
  /// horizontal panel asks for it with [UIElement.expandsHorizontally] and the
  /// child of a vertical panel with [UIElement.expandsVertically].
  bool _expands(UIElement child) =>
      _horizontal ? child.expandsHorizontally : child.expandsVertically;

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

  static double _validateSpacing(double value, String name) {
    if (value < 0 || !value.isFinite) {
      throw ArgumentError.value(
        value,
        name,
        'Must be finite and non-negative.',
      );
    }
    return value;
  }
}

/// One line of a wrap panel: the children that stand in it and their sizes.
final class _WrapLine {
  final List<UIElement> children = [];
  final List<Size> sizes = [];

  /// The space the children of the line take along the axis of the line.
  double mainExtent = 0;

  /// The space the line takes along the other axis.
  double crossExtent = 0;
}
