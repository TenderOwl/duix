import 'dart:math' as math;

import 'drawing.dart';
import 'geometry.dart';
import 'panel.dart';
import 'ui_element.dart';

/// A container that divides its room into equal cells.
///
/// The grid follows the `UniformGrid` of WPF: the children stand in cells of
/// the same size, and the cells fill the room of the panel. The [columns] and
/// the [rows] say how many cells there are; a count of zero means that the
/// grid counts it from the children: the columns alone give the rows, the rows
/// alone give the columns, and neither of them gives one column per child.
///
/// The children fill the cell they stand in — their own alignment decides how
/// they stand in it — and the [spacing] keeps the cells apart.
final class UniformGrid extends Panel {
  UniformGrid({
    int columns = 0,
    int rows = 0,
    double spacing = 0,
    bool isFocusScope = false,
    Iterable<UIElement> children = const [],
  }) : _columns = _validateCount(columns, 'columns'),
       _rows = _validateCount(rows, 'rows'),
       _spacing = _validateSpacing(spacing) {
    this.isFocusScope = isFocusScope;
    this.children.addAll(children);
  }

  int _columns;
  int _rows;
  double _spacing;

  int get columns => _columns;
  set columns(int value) {
    _validateCount(value, 'columns');
    if (_columns == value) return;
    _columns = value;
    invalidateMeasure();
  }

  int get rows => _rows;
  set rows(int value) {
    _validateCount(value, 'rows');
    if (_rows == value) return;
    _rows = value;
    invalidateMeasure();
  }

  double get spacing => governSpacing(_spacing, 'spacing');
  set spacing(double value) {
    _validateSpacing(value);
    if (_spacing == value) return;
    _spacing = value;
    invalidateMeasure();
  }

  @override
  Size measureCore(Size availableSize) {
    final visible = _visibleChildren();
    if (visible.isEmpty) return Size.zero;
    final columns = _resolvedColumns(visible.length);
    final rows = _resolvedRows(visible.length);

    var cellWidth = _cellSize(availableSize.width, columns);
    var cellHeight = _cellSize(availableSize.height, rows);

    // A cell without a limit takes the size of the largest child.
    if (!cellWidth.isFinite || !cellHeight.isFinite) {
      var naturalWidth = 0.0;
      var naturalHeight = 0.0;
      for (final child in visible) {
        child.measure(Size(cellWidth, cellHeight));
        naturalWidth = math.max(naturalWidth, child.naturalSize.width);
        naturalHeight = math.max(naturalHeight, child.naturalSize.height);
      }
      if (!cellWidth.isFinite) cellWidth = naturalWidth;
      if (!cellHeight.isFinite) cellHeight = naturalHeight;
    }

    // The children are measured with the size of their cell.
    for (final child in visible) {
      child.measure(Size(cellWidth, cellHeight));
    }

    return Size(
      cellWidth * columns + spacing * (columns - 1),
      cellHeight * rows + spacing * (rows - 1),
    );
  }

  @override
  void arrangeCore(Rect finalRect) {
    final visible = _visibleChildren();
    if (visible.isEmpty) return;
    final columns = _resolvedColumns(visible.length);
    final rows = _resolvedRows(visible.length);
    final cellWidth = (finalRect.width - spacing * (columns - 1)) / columns;
    final cellHeight = (finalRect.height - spacing * (rows - 1)) / rows;

    for (var index = 0; index < visible.length; index++) {
      final child = visible[index];
      final column = index % columns;
      final row = index ~/ columns;
      child.arrange(
        Rect.fromLTWH(
          finalRect.left + column * (cellWidth + spacing),
          finalRect.top + row * (cellHeight + spacing),
          cellWidth,
          cellHeight,
        ),
      );
    }
  }

  /// The children that stand in the grid.
  List<UIElement> _visibleChildren() =>
      children.where((child) => child.isVisible).toList();

  /// How many columns the grid has.
  int _resolvedColumns(int count) {
    if (_columns > 0) return _columns;
    if (_rows > 0) return (count / _rows).ceil();
    return 1;
  }

  /// How many rows the grid has.
  int _resolvedRows(int count) {
    if (_rows > 0) return _rows;
    if (_columns > 0) return (count / _columns).ceil();
    return count;
  }

  /// The size of a cell along one axis.
  double _cellSize(double available, int count) {
    if (!available.isFinite) return double.infinity;
    final size = (available - spacing * (count - 1)) / count;
    return size < 0 ? 0 : size;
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

  static int _validateCount(int value, String name) {
    if (value < 0) {
      throw ArgumentError.value(value, name, 'Must be non-negative.');
    }
    return value;
  }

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
