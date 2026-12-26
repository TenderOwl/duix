import 'dart:math' as math;

import 'controllers/click_gesture.dart';
import 'controllers/drag_controller.dart';
import 'controllers/gesture.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'events.dart';
import 'filter_model.dart';
import 'focus_decoration.dart';
import 'geometry.dart';
import 'item_signals.dart';
import 'list_model.dart';
import 'menu.dart';
import 'observable.dart';
import 'path.dart';
import 'popup_menu.dart';
import 'properties.dart';
import 'scale.dart';
import 'scroll_bar.dart';
import 'selection_model.dart';
import 'semantics.dart';
import 'split_handle.dart';
import 'state_value.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'templated_control.dart';
import 'ui_element.dart';
import 'widget_state.dart';

/// The way the rows of a table stand.
enum DataGridSortDirection {
  /// The rows stand as the model gives them.
  none,

  /// The rows stand from the smallest to the largest.
  ascending,

  /// The rows stand from the largest to the smallest.
  descending,
}

/// The text of a cell of a table.
typedef DataGridCellText<T> = String Function(T item);

/// The widget of a cell of a table.
///
/// The builder takes the row of the cell and returns the element that stands
/// in it. The table builds the element for the rows that stand in the visible
/// part of the table, and releases it when the row goes away.
typedef DataGridCellBuilder<T> = UIElement Function(T item);

/// The builder of the context menu of a row.
///
/// The builder takes the table, the row of the cell and the number of the
/// row, and returns the menu that opens at the place of the pointer. A table
/// without a builder ignores the secondary button of the pointer.
typedef DataGridContextMenuBuilder<T> =
    Menu? Function(DataGrid<T> grid, T item, int row);

/// The key of the sort of a column.
///
/// The key of a row is the value that the sort of the column compares. The
/// keys of two rows are compared as numbers when both of them are numbers, as
/// dates when both of them are dates, and as texts otherwise.
typedef DataGridSortKey<T> = Object? Function(T item);

/// The comparison of two rows of a column.
typedef DataGridComparator<T> = int Function(T first, T second);

/// A listener that hears about the change of the sort of a table.
typedef DataGridSortChangedListener =
    void Function(int columnIndex, DataGridSortDirection direction);

/// A column of a table.
///
/// The column holds the title of its header, the text of its cells and the
/// width it takes. A column with a key of the sort or with a comparison of its
/// own can be sorted: a click on its header stands the rows in the order of
/// the column.
final class DataGridColumn<T> {
  const DataGridColumn({
    required this.title,
    required this.value,
    this.width = defaultWidth,
    this.sortKey,
    this.comparator,
    this.alignment = TextAlignment.start,
    this.cellBuilder,
  });

  /// The width of a column that the program did not measure.
  static const double defaultWidth = 120;

  /// The title of the header of the column.
  final String title;

  /// The text of the cell of the column in a row.
  final DataGridCellText<T> value;

  /// The width of the column.
  final double width;

  /// The key of the sort of the column.
  ///
  /// A column without a key of the sort and without a comparison of its own
  /// stands in the order of the model, and a click on its header does nothing.
  final DataGridSortKey<T>? sortKey;

  /// The comparison of two rows of the column.
  ///
  /// The comparison takes the rows themselves, so a program compares the rows
  /// as it needs. It wins over the key of the sort.
  final DataGridComparator<T>? comparator;

  /// The alignment of the text of the cells of the column.
  final TextAlignment alignment;

  /// The widget of a cell of the column.
  ///
  /// A column with a builder shows the element of the builder in its cells
  /// instead of the text of its value. The value is still needed for the sort
  /// of the column, and the table builds the element of a cell only while the
  /// row of the cell stands in the visible part of the table.
  final DataGridCellBuilder<T>? cellBuilder;

  /// Whether the rows can stand in the order of the column.
  bool get isSortable => sortKey != null || comparator != null;

  /// Whether the cells of the column hold a widget of their own.
  bool get hasCellBuilder => cellBuilder != null;
}

/// A table of rows and columns.
///
/// The table is a list with many columns, the way a table of GTK and a table
/// of Blueprint are: the rows come from the chain of the models, the columns
/// are given by the program, and the header of a column stands the rows in the
/// order of that column.
///
/// The chain of the models looks like this:
///
/// ```text
/// DataGrid
///  └── selectionModel — the chosen rows
///       └── filterModel — the visible rows
///            └── model — the rows
/// ```
///
/// The indexes of the model of the choice are the indexes of the visible rows,
/// the same as the indexes of a list. The sort of the table does not change
/// them: the sorted order is only the order the rows stand in, so the chosen
/// rows stay chosen when the table is sorted.
///
/// The table draws the header of the columns and the rows of the table itself,
/// so the text of a cell is the value of its column. A cell with a widget of
/// its own is not done yet.
///
/// The table takes the keyboard focus, the arrows move the choice, Space and
/// Enter choose the chosen row, and the ring of the focus stands around the
/// chosen row.
final class DataGrid<T> extends TemplatedControl
    with TextRendering, ItemSignals<T> {
  DataGrid({
    ListModel<T>? model,
    FilterModel<T>? filterModel,
    SelectionModel? selectionModel,
    List<DataGridColumn<T>> columns = const [],
    double? fontSize,
    double? rowHeight,
    double? headerHeight,
    double? cellPadding,
  }) : _model = model,
       _filterModel = filterModel,
       _selectionModel =
           selectionModel ?? SelectionModel(mode: SelectionMode.multiple),
       _columns = List<DataGridColumn<T>>.of(columns) {
    // A measure that the program did not name stays out of the local layer, so
    // the theme of the window can still give the table its own measures.
    if (fontSize != null) setValue(fontSizeProperty, fontSize);
    if (rowHeight != null) setValue(rowHeightProperty, rowHeight);
    if (headerHeight != null) setValue(headerHeightProperty, headerHeight);
    if (cellPadding != null) setValue(cellPaddingProperty, cellPadding);
    // The text of a cell that does not fit its column is cut with an
    // ellipsis, the way the text of a cell of GTK is cut.
    ellipsize = Ellipsize.end;
    _checkSources();
    _rebuildColumnOffsets();
    _selectionModel.addSelectionChangedListener(_selectionChanged);
    _scrollBar = ScrollBar(orientation: Orientation.vertical);
    registerPart('verticalScrollBar', _scrollBar);
    _scrollBar.addPropertyListener(_scrollBarChanged);
    _horizontalBar = ScrollBar(orientation: Orientation.horizontal);
    registerPart('horizontalScrollBar', _horizontalBar);
    _horizontalBar.addPropertyListener(_horizontalBarChanged);
    final click = _GridClickGesture(onItemPressed: _pressed);
    click.addGestureListener(_clicked);
    addController(click);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerLeave, _pointerLeave);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerUp, _pointerUp);
    addHandler(UIElement.keyDown, _keyDown);
    addHandler(UIElement.mouseWheel, _mouseWheel);
    _attach();
  }

  /// The thickness of the scroll bar of the table.
  static const double scrollBarThickness = ScrollBar.defaultThickness;

  /// The distance one turn of the wheel scrolls the table.
  static const double wheelScrollDistance = 48.0;

  /// The size of the font of the texts of the table.
  static const double defaultFontSize = 14;

  /// The height of a row of the table.
  static const double defaultRowHeight = 28;

  /// The height of the strip of the headers of the columns.
  static const double defaultHeaderHeight = 32;

  /// The room between the text of a cell and the line of its column.
  static const double defaultCellPadding = 8;

  /// The size of the mark that shows the sort of a column.
  static const double sortIndicatorSize = 8;

  /// The color of the text of the cells of the table.
  static const defaultLabelColor = StateValue.constant(Color(0xFF000000));

  /// The color of the text of the titles of the columns.
  static const defaultHeaderLabelColor = StateValue.constant(Color(0xFF000000));

  /// The color of the background of the strip of the headers.
  static const defaultHeaderBackgroundColor = Color(0x00000000);

  /// The color of the lines between the rows and under the headers.
  static const defaultDividerColor = Color(0xFFC8C8CC);

  /// The color of the background of the chosen rows.
  static const defaultSelectionColor = StateValue.constant(Color(0x33007AFF));

  /// The color of the background of the row under the pointer.
  static const defaultHoverColor = StateValue.constant(Color(0x14000000));

  /// The color of the background of every second row of the table.
  ///
  /// The color is empty by default, so the rows of the table have no
  /// stripes. A theme or a program gives the table stripes, the way a table
  /// of Blueprint has them.
  static const defaultAlternatingRowColor = Color(0x00000000);

  /// The color of the mark that shows the sort of a column.
  static const defaultSortIndicatorColor = Color(0xFF000000);

  /// The size of the font of the texts of the table.
  static const fontSizeProperty = DuiProperty<DataGrid, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The height of a row of the table.
  static const rowHeightProperty = DuiProperty<DataGrid, double>(
    name: 'rowHeight',
    defaultValue: defaultRowHeight,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The height of the strip of the headers of the columns.
  static const headerHeightProperty = DuiProperty<DataGrid, double>(
    name: 'headerHeight',
    defaultValue: defaultHeaderHeight,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between the text of a cell and the line of its column.
  static const cellPaddingProperty = DuiProperty<DataGrid, double>(
    name: 'cellPadding',
    defaultValue: defaultCellPadding,
    affectsMeasure: true,
    affectsPaint: true,
    scale: ScaleKind.spacing,
  );

  /// The color of the text of the cells of the table.
  ///
  /// The value holds the color of the text in every state of the table, so a
  /// theme can tell how the text looks under the pointer.
  static const labelColorProperty = DuiProperty<DataGrid, StateValue<Color>>(
    name: 'labelColor',
    defaultValue: defaultLabelColor,
    affectsPaint: true,
  );

  /// The color of the text of the titles of the columns.
  ///
  /// The value holds the color of the title in every state of the header, so a
  /// theme can tell how the title looks under the pointer.
  static const headerLabelColorProperty =
      DuiProperty<DataGrid, StateValue<Color>>(
        name: 'headerLabelColor',
        defaultValue: defaultHeaderLabelColor,
        affectsPaint: true,
      );

  /// The color of the background of the strip of the headers.
  static const headerBackgroundColorProperty = DuiProperty<DataGrid, Color>(
    name: 'headerBackgroundColor',
    defaultValue: defaultHeaderBackgroundColor,
    affectsPaint: true,
  );

  /// The color of the lines between the rows and under the headers.
  static const dividerColorProperty = DuiProperty<DataGrid, Color>(
    name: 'dividerColor',
    defaultValue: defaultDividerColor,
    affectsPaint: true,
  );

  /// The color of the background of the chosen rows.
  static const selectionColorProperty =
      DuiProperty<DataGrid, StateValue<Color>>(
        name: 'selectionColor',
        defaultValue: defaultSelectionColor,
        affectsPaint: true,
      );

  /// The color of the background of the row under the pointer.
  static const hoverColorProperty = DuiProperty<DataGrid, StateValue<Color>>(
    name: 'hoverColor',
    defaultValue: defaultHoverColor,
    affectsPaint: true,
  );

  /// The color of the background of every second row of the table.
  ///
  /// The color is empty by default, so the rows of the table have no
  /// stripes.
  static const alternatingRowColorProperty = DuiProperty<DataGrid, Color>(
    name: 'alternatingRowColor',
    defaultValue: defaultAlternatingRowColor,
    affectsPaint: true,
  );

  /// The color of the mark that shows the sort of a column.
  static const sortIndicatorColorProperty = DuiProperty<DataGrid, Color>(
    name: 'sortIndicatorColor',
    defaultValue: defaultSortIndicatorColor,
    affectsPaint: true,
  );

  /// Whether a single click chooses the row.
  ///
  /// The property is off by default: a row is chosen by the keyboard or by a
  /// double click, the way a desktop toolkit does it.
  static const activateOnSingleClickProperty = DuiProperty<DataGrid, bool>(
    name: 'activateOnSingleClick',
    defaultValue: false,
  );

  ListModel<T>? _model;
  FilterModel<T>? _filterModel;
  SelectionModel _selectionModel;
  List<DataGridColumn<T>> _columns;
  List<T> _visibleItems = const [];
  List<int> _order = const [];
  List<int> _rowByVisible = const [];
  int _sortColumnIndex = -1;
  DataGridSortDirection _sortDirection = DataGridSortDirection.none;
  int _hoveredRow = -1;
  int _hoveredColumn = -1;
  int _pressedRow = -1;
  int _pressedColumn = -1;
  late final ScrollBar _scrollBar;
  late final ScrollBar _horizontalBar;
  double _verticalOffset = 0;
  double _horizontalOffset = 0;
  bool _isVerticalScrollBarVisible = false;
  bool _isHorizontalScrollBarVisible = false;
  bool _isSyncingScrollBar = false;
  final _columnOffsets = <double>[];
  final _columnWidths = <double>[];
  final _handles = <SplitHandle>[];
  double _contentWidth = 0;
  int _resizeIndex = -1;
  double _resizeStartWidth = 0;
  bool _canResizeColumns = true;
  final _cellLayouts = <_CellKey, CachedTextLayout>{};
  final _headerLayouts = <int, CachedTextLayout>{};
  final _cellElements = <_CellKey, UIElement>{};
  final _sortListeners = <DataGridSortChangedListener>[];
  DataGridContextMenuBuilder<T>? _contextMenuBuilder;
  PopupMenu? _contextPopup;

  /// The model with the rows of the table.
  ListModel<T>? get model => _model;
  set model(ListModel<T>? value) {
    if (identical(_model, value)) return;
    _model = value;
    _checkSources();
    _attach();
  }

  /// The model with the visible rows of the table.
  ///
  /// The filter model wraps the model of the table and holds the rows that
  /// pass its filter. Without a filter model the table shows the rows of the
  /// model itself.
  FilterModel<T>? get filterModel => _filterModel;
  set filterModel(FilterModel<T>? value) {
    if (identical(_filterModel, value)) return;
    _filterModel = value;
    _checkSources();
    _attach();
  }

  /// The model of the chosen rows.
  SelectionModel get selectionModel => _selectionModel;
  set selectionModel(SelectionModel value) {
    if (identical(_selectionModel, value)) return;
    _selectionModel.removeSelectionChangedListener(_selectionChanged);
    _selectionModel = value;
    value.addSelectionChangedListener(_selectionChanged);
    value.source = _source;
    invalidatePaint();
  }

  /// The columns of the table.
  List<DataGridColumn<T>> get columns =>
      List<DataGridColumn<T>>.unmodifiable(_columns);
  set columns(List<DataGridColumn<T>> value) {
    _columns = List<DataGridColumn<T>>.of(value);
    // The sorted column may be gone, so the rows stand as the model gives
    // them again.
    if (_sortColumnIndex >= _columns.length) {
      _sortColumnIndex = -1;
      _sortDirection = DataGridSortDirection.none;
    }
    _applySort();
    _rebuildColumnOffsets();
    _headerLayouts.clear();
    invalidateMeasure();
    invalidatePaint();
  }

  /// The size of the font of the texts of the table.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The height of a row of the table.
  double get rowHeight => getValue(rowHeightProperty);
  set rowHeight(double value) => setValue(rowHeightProperty, value);

  /// The height of the strip of the headers of the columns.
  double get headerHeight => getValue(headerHeightProperty);
  set headerHeight(double value) => setValue(headerHeightProperty, value);

  /// The room between the text of a cell and the line of its column.
  double get cellPadding => getValue(cellPaddingProperty);
  set cellPadding(double value) => setValue(cellPaddingProperty, value);

  /// The color of the text of the cells of the table.
  StateValue<Color> get labelColor => getValue(labelColorProperty);
  set labelColor(StateValue<Color> value) =>
      setValue(labelColorProperty, value);

  /// The color of the text of the titles of the columns.
  StateValue<Color> get headerLabelColor => getValue(headerLabelColorProperty);
  set headerLabelColor(StateValue<Color> value) =>
      setValue(headerLabelColorProperty, value);

  /// The color of the background of the strip of the headers.
  Color get headerBackgroundColor => getValue(headerBackgroundColorProperty);
  set headerBackgroundColor(Color value) =>
      setValue(headerBackgroundColorProperty, value);

  /// The color of the lines between the rows and under the headers.
  Color get dividerColor => getValue(dividerColorProperty);
  set dividerColor(Color value) => setValue(dividerColorProperty, value);

  /// The color of the background of the chosen rows.
  StateValue<Color> get selectionColor => getValue(selectionColorProperty);
  set selectionColor(StateValue<Color> value) =>
      setValue(selectionColorProperty, value);

  /// The color of the background of the row under the pointer.
  StateValue<Color> get hoverColor => getValue(hoverColorProperty);
  set hoverColor(StateValue<Color> value) =>
      setValue(hoverColorProperty, value);

  /// The color of the background of every second row of the table.
  ///
  /// The color is empty by default, so the rows of the table have no
  /// stripes. A theme or a program gives the table stripes, the way a table
  /// of Blueprint has them.
  Color get alternatingRowColor => getValue(alternatingRowColorProperty);
  set alternatingRowColor(Color value) =>
      setValue(alternatingRowColorProperty, value);

  /// The color of the mark that shows the sort of a column.
  Color get sortIndicatorColor => getValue(sortIndicatorColorProperty);
  set sortIndicatorColor(Color value) =>
      setValue(sortIndicatorColorProperty, value);

  /// Whether a single click chooses the row.
  @override
  bool get activateOnSingleClick => getValue(activateOnSingleClickProperty);
  @override
  set activateOnSingleClick(bool value) =>
      setValue(activateOnSingleClickProperty, value);

  /// The color of the text of the cells that fits the state of the table.
  Color get resolvedLabelColor =>
      labelColor.resolve(state) ??
      defaultLabelColor.resolve(state) ??
      const Color(0xFF000000);

  /// The color of the background of the chosen rows that fits the state of the
  /// table.
  Color get resolvedSelectionColor =>
      selectionColor.resolve(state) ??
      defaultSelectionColor.resolve(state) ??
      const Color(0x33007AFF);

  /// The color of the background of the row under the pointer that fits the
  /// state of the table.
  Color get resolvedHoverColor =>
      hoverColor.resolve(state) ??
      defaultHoverColor.resolve(state) ??
      const Color(0x14000000);

  /// The number of the rows of the table.
  int get rowCount => _order.length;

  /// The rows of the table in the order they stand in.
  List<T> get items =>
      List<T>.unmodifiable([for (final index in _order) _visibleItems[index]]);

  /// The item of the row with the given number.
  ///
  /// The number counts the rows of the table in the order they stand in, so a
  /// sorted table counts its rows in the order of the sort.
  T? itemAt(int row) {
    if (row < 0 || row >= _order.length) return null;
    return _visibleItems[_order[row]];
  }

  /// The row that is chosen now, -1 when nothing is chosen.
  int get selectedRow {
    final index = _selectionModel.selectedIndex;
    if (index < 0 || index >= _rowByVisible.length) return -1;
    return _rowByVisible[index];
  }

  /// The item that is chosen now.
  T? get selectedItem {
    final row = selectedRow;
    if (row < 0) return null;
    return itemAt(row);
  }

  /// The rows that are chosen now.
  List<int> get selectedRows => List<int>.unmodifiable([
    for (final index in _selectionModel.selectedIndexes)
      if (index < _rowByVisible.length) _rowByVisible[index],
  ]);

  /// The column that the rows stand in the order of, null when they are not
  /// sorted.
  DataGridColumn<T>? get sortColumn {
    if (_sortColumnIndex < 0 || _sortColumnIndex >= _columns.length) {
      return null;
    }
    return _columns[_sortColumnIndex];
  }

  set sortColumn(DataGridColumn<T>? value) {
    if (value == null) {
      _setSort(-1, DataGridSortDirection.none);
      return;
    }
    final index = _columns.indexOf(value);
    if (index < 0) return;
    sortColumnIndex = index;
  }

  /// The number of the column that the rows stand in the order of, -1 when
  /// they are not sorted.
  int get sortColumnIndex => _sortColumnIndex;

  set sortColumnIndex(int value) {
    if (value < 0) {
      _setSort(-1, DataGridSortDirection.none);
      return;
    }
    if (value >= _columns.length) return;
    final direction = _sortDirection == DataGridSortDirection.none
        ? DataGridSortDirection.ascending
        : _sortDirection;
    _setSort(value, direction);
  }

  /// The way the rows stand.
  DataGridSortDirection get sortDirection => _sortDirection;
  set sortDirection(DataGridSortDirection value) {
    if (_sortColumnIndex < 0) {
      _setSort(-1, value);
      return;
    }
    _setSort(_sortColumnIndex, value);
  }

  /// Adds a listener that hears about the change of the sort of the table.
  void addSortChangedListener(DataGridSortChangedListener listener) =>
      _sortListeners.add(listener);

  /// Takes a listener away.
  void removeSortChangedListener(DataGridSortChangedListener listener) =>
      _sortListeners.remove(listener);

  /// The builder of the context menu of a row.
  ///
  /// The secondary button of the pointer over a row chooses the row and opens
  /// the menu of the builder at the place of the pointer. A table without a
  /// builder ignores the secondary button of the pointer.
  DataGridContextMenuBuilder<T>? get contextMenuBuilder => _contextMenuBuilder;
  set contextMenuBuilder(DataGridContextMenuBuilder<T>? value) {
    if (identical(_contextMenuBuilder, value)) return;
    _contextMenuBuilder = value;
    // The open menu belongs to the old builder, so it closes.
    _contextPopup?.close();
  }

  /// Whether the context menu of the table is open.
  bool get isContextMenuOpen => _contextPopup?.isOpen ?? false;

  /// Closes the context menu of the table.
  void closeContextMenu() => _contextPopup?.close();

  /// The vertical scroll bar of the table.
  ///
  /// The bar stands at the right of the rows while the table has more rows
  /// than it can show. The bar is a part of the control: a template may place
  /// it, and the control draws it when no template does.
  ScrollBar get verticalScrollBar => _scrollBar;

  /// The horizontal scroll bar of the table.
  ///
  /// The bar stands under the rows while the columns of the table are wider
  /// than the place of the table. The bar is a part of the control: a
  /// template may place it, and the control draws it when no template does.
  ScrollBar get horizontalScrollBar => _horizontalBar;

  /// The offset of the vertical scroll of the rows.
  ///
  /// The offset is the distance from the first row to the top of the body of
  /// the table. The scroll of the rows does not change the order of them: the
  /// sorted rows stand in their order, and the chosen row stays chosen.
  double get verticalOffset => _verticalOffset;
  set verticalOffset(double value) => scrollTo(vertical: value);

  /// The offset of the horizontal scroll of the columns.
  ///
  /// The offset is the distance from the first column to the left edge of the
  /// body of the table. The scroll of the columns does not change the order of
  /// the rows and does not take the choice away.
  double get horizontalOffset => _horizontalOffset;
  set horizontalOffset(double value) => scrollTo(horizontal: value);

  /// The height of all the rows of the table.
  double get contentHeight => _order.length * rowHeight;

  /// The width of all the columns of the table.
  double get contentWidth => _contentWidth;

  /// The smallest width of a column of the table.
  static const double minimumColumnWidth = 24;

  /// The width of the column with the given number.
  ///
  /// The width is the one that the program gave the column, unless the user
  /// has dragged the border of the column.
  double columnWidth(int index) {
    if (index < 0 || index >= _columnWidths.length) return 0;
    return _columnWidths[index];
  }

  /// Sets the width of the column with the given number.
  ///
  /// The width is not less than `minimumColumnWidth`, and the table is
  /// measured again, so the columns take their new places.
  bool setColumnWidth(int index, double width) {
    if (index < 0 || index >= _columnWidths.length) return false;
    if (!width.isFinite) {
      throw ArgumentError.value(width, 'width', 'Must be finite.');
    }
    final next = math.max(minimumColumnWidth, width).toDouble();
    if (next == _columnWidths[index]) return false;
    _columnWidths[index] = next;
    _updateColumnOffsets();
    invalidateMeasure();
    invalidatePaint();
    return true;
  }

  /// Whether the user can change the width of the columns.
  ///
  /// The user changes the width of a column by dragging the border between
  /// the columns in the strip of the headers. A table that does not allow it
  /// has no borders to drag.
  bool get canResizeColumns => _canResizeColumns;
  set canResizeColumns(bool value) {
    if (_canResizeColumns == value) return;
    _canResizeColumns = value;
    _syncColumnHandles();
    invalidatePaint();
  }

  /// The height of the part of the table that shows the rows.
  double get viewportHeight => bodyArea.height;

  /// The width of the part of the table that shows the columns.
  double get viewportWidth => bodyArea.width;

  /// The largest offset of the vertical scroll of the rows.
  double get maxVerticalOffset =>
      math.max(0.0, contentHeight - viewportHeight).toDouble();

  /// The largest offset of the horizontal scroll of the columns.
  double get maxHorizontalOffset =>
      math.max(0.0, contentWidth - viewportWidth).toDouble();

  /// Whether the table has more rows than it can show.
  bool get canScrollVertically => maxVerticalOffset > 0;

  /// Whether the table has more columns than it can show.
  bool get canScrollHorizontally => maxHorizontalOffset > 0;

  /// Whether the vertical scroll bar of the table is shown.
  bool get isVerticalScrollBarVisible => _isVerticalScrollBarVisible;

  /// Whether the horizontal scroll bar of the table is shown.
  bool get isHorizontalScrollBarVisible => _isHorizontalScrollBarVisible;

  /// Scrolls the table to the given offsets.
  ///
  /// The offsets are clamped to the range of the scroll, so the table cannot
  /// scroll past the first row or the first column. An offset that is not
  /// given keeps its scroll where it is. The method tells whether the table
  /// moved.
  bool scrollTo({double? horizontal, double? vertical}) {
    if (horizontal != null && (horizontal.isNaN || horizontal < 0)) {
      throw ArgumentError.value(
        horizontal,
        'horizontal',
        'Must be non-negative.',
      );
    }
    if (vertical != null && (vertical.isNaN || vertical < 0)) {
      throw ArgumentError.value(vertical, 'vertical', 'Must be non-negative.');
    }
    final nextHorizontal = horizontal == null
        ? _horizontalOffset
        : horizontal.clamp(0.0, maxHorizontalOffset).toDouble();
    final nextVertical = vertical == null
        ? _verticalOffset
        : vertical.clamp(0.0, maxVerticalOffset).toDouble();
    if (nextHorizontal == _horizontalOffset &&
        nextVertical == _verticalOffset) {
      return false;
    }
    _horizontalOffset = nextHorizontal;
    _verticalOffset = nextVertical;
    invalidatePaint();
    _syncScrollBars();
    // The borders between the columns stand where the columns stand.
    _placeColumnHandles();
    return true;
  }

  /// Scrolls the table by the given distances.
  ///
  /// The scroll stops at the first and at the last row and column, so a scroll
  /// past the end of the table does nothing instead of failing.
  bool scrollBy({double horizontal = 0, double vertical = 0}) {
    if (!horizontal.isFinite || !vertical.isFinite) {
      throw ArgumentError('The distance of the scroll must be finite.');
    }
    return scrollTo(
      horizontal: math.max(0.0, _horizontalOffset + horizontal),
      vertical: math.max(0.0, _verticalOffset + vertical),
    );
  }

  /// Scrolls the rows so that the row with the given number is visible.
  ///
  /// The row stays where it is when it is already visible, so the scroll of
  /// the rows does not jump under the pointer.
  bool scrollRowIntoView(int row) {
    if (row < 0 || row >= _order.length) return false;
    final viewport = viewportHeight;
    if (viewport <= 0) return false;
    final top = row * rowHeight;
    final bottom = top + rowHeight;
    var offset = _verticalOffset;
    if (top < offset) {
      offset = top;
    } else if (bottom > offset + viewport) {
      offset = bottom - viewport;
    }
    return scrollTo(vertical: offset);
  }

  /// The place of the strip of the headers of the columns.
  ///
  /// The strip stands over the rows, so it does not scroll with them, but it
  /// scrolls with the columns. The vertical scroll bar stands at its right,
  /// so the strip is narrower while the bar is shown.
  Rect get headerArea =>
      Rect.fromLTWH(bounds.left, bounds.top, _visibleWidth, headerHeight);

  /// The place of the body of the table, under the strip of the headers.
  ///
  /// The body is the place of the rows. The vertical scroll bar stands at its
  /// right and the horizontal one under it, so the body is narrower and
  /// shorter while the bars are shown.
  Rect get bodyArea {
    final width = _visibleWidth;
    final height = math.max(
      0.0,
      bounds.height -
          headerHeight -
          (_isHorizontalScrollBarVisible ? scrollBarThickness : 0),
    );
    return Rect.fromLTWH(bounds.left, bounds.top + headerHeight, width, height);
  }

  /// The width of the place of the table that the columns stand in.
  double get _visibleWidth => math.max(
    0.0,
    bounds.width - (_isVerticalScrollBarVisible ? scrollBarThickness : 0),
  );

  /// The place of the header of the column with the given number.
  ///
  /// The number counts the columns of the table. A column that is not there
  /// has no place, so its place is empty. A column that is scrolled away
  /// stands outside of the strip of the headers.
  Rect headerRect(int column) {
    if (column < 0 || column >= _columns.length) return Rect.zero;
    final area = headerArea;
    return Rect.fromLTWH(
      _columnLeft(column),
      area.top,
      _columns[column].width,
      area.height,
    );
  }

  /// The place of the cell of the column and the row.
  ///
  /// The number of the column counts the columns of the table and the number
  /// of the row counts the rows in the order they stand in. The place is the
  /// place of the cell on the screen, so a cell of a scrolled away column
  /// stands outside of the body of the table.
  Rect cellRect(int column, int row) {
    if (column < 0 || column >= _columns.length) return Rect.zero;
    if (row < 0 || row >= _order.length) return Rect.zero;
    final body = bodyArea;
    return Rect.fromLTWH(
      _columnLeft(column),
      body.top + row * rowHeight - _verticalOffset,
      _columns[column].width,
      rowHeight,
    );
  }

  /// The place of the row with the given number.
  ///
  /// The number counts the rows of the table in the order they stand in. The
  /// place is the place of the row on the screen, so a row that is scrolled
  /// away stands above or below the body of the table. A row that is not
  /// there has no place, so its place is empty.
  Rect rowRect(int row) {
    if (row < 0 || row >= _order.length) return Rect.zero;
    final body = bodyArea;
    return Rect.fromLTWH(
      body.left,
      body.top + row * rowHeight - _verticalOffset,
      body.width,
      rowHeight,
    );
  }

  @override
  SemanticsRole get semanticsRole => SemanticsRole.list;

  @override
  String get semanticsValue {
    final count = rowCount;
    if (count == 0) return '';
    final row = selectedRow;
    if (row < 0) return '0 of $count';
    return '${row + 1} of $count';
  }

  /// The ring of the focus stands around the chosen row.
  @override
  Rect get focusRingBounds {
    final row = selectedRow;
    if (row < 0) return bounds;
    return rowRect(row);
  }

  /// The table draws the ring of the focus itself.
  ///
  /// The rows scroll under the strip of the headers, so the ring has to be
  /// cut by the body of the table like the rows are: a chosen row that is
  /// scrolled out of the table has no ring, and a row that stands half in
  /// the table has its ring cut by the body, the way the table of GTK draws
  /// it. The ring of the base class would stand outside of the table.
  @override
  bool get drawsOwnFocusRing => true;

  /// The model the table shows the rows of.
  SelectionSource? get _source => _filterModel ?? _model;

  void _checkSources() {
    final model = _model;
    final filter = _filterModel;
    if (model != null && filter != null && !identical(filter.source, model)) {
      throw ArgumentError(
        'The filter model of the table must wrap the model of the table.',
      );
    }
  }

  void _attach() {
    _source?.removeItemsChangedListener(_itemsChanged);
    _selectionModel.source = _source;
    _source?.addItemsChangedListener(_itemsChanged);
    _syncRows();
  }

  void _itemsChanged(ItemsChangedEvent event) => _syncRows();

  /// Shows the rows the table has now.
  void _syncRows() {
    _visibleItems = _visibleItemsOfSource();
    _applySort();
    _cellLayouts.clear();
    // The rows are new, so the widgets of the cells are new as well.
    _releaseCellElements();
    _syncCellElements();
    // The number of the rows is the height of the table, so the table is
    // measured again.
    invalidateMeasure();
  }

  List<T> _visibleItemsOfSource() {
    final filter = _filterModel;
    if (filter != null) {
      return List<T>.of([
        for (var index = 0; index < filter.count; index++) filter.itemAt(index),
      ]);
    }
    final model = _model;
    if (model != null) return model.items;
    return const [];
  }

  /// Stands the rows in the order of the sorted column.
  void _applySort() {
    final count = _visibleItems.length;
    final order = List<int>.generate(count, (index) => index);
    final column = sortColumn;
    if (column != null && _sortDirection != DataGridSortDirection.none) {
      final items = _visibleItems;
      final key = column.sortKey;
      final comparator = column.comparator;
      order.sort((first, second) {
        final left = items[first];
        final right = items[second];
        final int result;
        if (comparator != null) {
          result = comparator(left, right);
        } else if (key != null) {
          result = _compareKeys(key(left), key(right));
        } else {
          result = 0;
        }
        if (result != 0) {
          return _sortDirection == DataGridSortDirection.descending
              ? -result
              : result;
        }
        // The rows that stand equal keep the order of the model.
        return first.compareTo(second);
      });
    }
    _order = order;
    _rowByVisible = List<int>.filled(count, -1);
    for (var row = 0; row < order.length; row++) {
      _rowByVisible[order[row]] = row;
    }
  }

  /// Compares the keys of two rows of a sort.
  static int _compareKeys(Object? first, Object? second) {
    if (identical(first, second)) return 0;
    if (first == null) return 1;
    if (second == null) return -1;
    if (first is num && second is num) return first.compareTo(second);
    if (first is DateTime && second is DateTime) {
      return first.compareTo(second);
    }
    if (first is String && second is String) return first.compareTo(second);
    return first.toString().compareTo(second.toString());
  }

  /// Stands the rows in the order of the column with the given number.
  void _setSort(int columnIndex, DataGridSortDirection direction) {
    if (columnIndex >= 0 && columnIndex >= _columns.length) return;
    _sortColumnIndex = columnIndex;
    _sortDirection = direction;
    _applySort();
    _cellLayouts.clear();
    // The rows stand in another order, so the widgets of the cells belong to
    // other rows now.
    _releaseCellElements();
    _syncCellElements();
    invalidatePaint();
    for (final listener in List<DataGridSortChangedListener>.of(
      _sortListeners,
    )) {
      listener(columnIndex, direction);
    }
  }

  /// Stands the rows in the order of the column with the given number.
  ///
  /// A click on the header of a column stands the rows in the order of that
  /// column, and the next click on the same header turns the order around.
  void _sortBy(int columnIndex) {
    final column = _columnAt(columnIndex);
    if (column == null || !column.isSortable) return;
    final direction =
        _sortColumnIndex == columnIndex &&
            _sortDirection == DataGridSortDirection.ascending
        ? DataGridSortDirection.descending
        : DataGridSortDirection.ascending;
    _setSort(columnIndex, direction);
  }

  DataGridColumn<T>? _columnAt(int index) {
    if (index < 0 || index >= _columns.length) return null;
    return _columns[index];
  }

  /// Counts the place of every column in the content of the table.
  void _rebuildColumnOffsets() {
    _columnOffsets.clear();
    _columnWidths.clear();
    var offset = 0.0;
    for (final column in _columns) {
      _columnOffsets.add(offset);
      _columnWidths.add(column.width);
      offset += column.width;
    }
    _contentWidth = offset;
    _syncColumnHandles();
  }

  /// Counts the place of every column again, after the width of a column
  /// changed.
  void _updateColumnOffsets() {
    var offset = 0.0;
    for (var index = 0; index < _columnWidths.length; index++) {
      _columnOffsets[index] = offset;
      offset += _columnWidths[index];
    }
    _contentWidth = offset;
  }

  /// The place of the left edge of the column with the given number.
  ///
  /// The columns stand one after another, and the horizontal scroll moves
  /// them all together with the rows.
  double _columnLeft(int column) => _contentOriginX + _columnOffset(column);

  /// The place of the left edge of the column in the content of the table.
  ///
  /// A table from right to left stands its first column at the right end of
  /// the content, the way a tree from right to left does.
  double _columnOffset(int column) {
    final offset = _columnOffsets[column];
    if (isRightToLeft) {
      return _contentWidth - offset - _columns[column].width;
    }
    return offset;
  }

  /// The place of the start of the content of the table.
  double get _contentOriginX {
    final area = headerArea;
    if (isRightToLeft) {
      return area.right - _contentWidth + _horizontalOffset;
    }
    return area.left - _horizontalOffset;
  }

  /// The number of the column under the position, -1 when there is none.
  int _columnUnder(Point position) {
    final area = headerArea;
    if (!area.contains(position)) return -1;
    final x = position.x - _contentOriginX;
    for (var index = 0; index < _columns.length; index++) {
      final offset = _columnOffset(index);
      if (x >= offset && x < offset + _columns[index].width) return index;
    }
    return -1;
  }

  /// The number of the row under the position, -1 when there is none.
  int _rowUnder(Point position) {
    final area = bodyArea;
    if (!area.contains(position)) return -1;
    final index = ((position.y - area.top + _verticalOffset) / rowHeight)
        .floor();
    if (index < 0 || index >= _order.length) return -1;
    return index;
  }

  void _selectionChanged(
    SelectionModel model,
    List<int> added,
    List<int> removed,
  ) {
    // The chosen row stays in the visible part of the table, the way the
    // cursor of a tree of GTK stays in the visible part of the tree.
    scrollRowIntoView(selectedRow);
    invalidatePaint();
  }

  void _mouseWheel(Object sender, MouseWheelEventArgs args) {
    if (!isEnabled) return;
    // The wheel is a physical device: a positive delta means that the wheel
    // goes away from the user, so the rows go down and the columns go to the
    // right.
    final horizontal = isRightToLeft ? -args.deltaX : args.deltaX;
    final handled = scrollBy(
      horizontal: horizontal * wheelScrollDistance,
      vertical: -args.deltaY * wheelScrollDistance,
    );
    args.handled = handled;
  }

  /// Keeps the scroll bars of the table in step with the scroll of the table.
  void _syncScrollBars() {
    _isSyncingScrollBar = true;
    try {
      _scrollBar
        ..minimum = 0
        ..maximum = maxVerticalOffset
        ..value = _verticalOffset
        ..viewportSize = viewportHeight
        ..thickness = scrollBarThickness
        ..isVisible = _isVerticalScrollBarVisible;
      _horizontalBar
        ..minimum = 0
        ..maximum = maxHorizontalOffset
        ..value = _horizontalOffset
        ..viewportSize = viewportWidth
        ..thickness = scrollBarThickness
        ..isVisible = _isHorizontalScrollBarVisible;
    } finally {
      _isSyncingScrollBar = false;
    }
  }

  /// The scroll bar of the table was moved, so the rows follow it.
  void _scrollBarChanged(PropertyChangedEvent event) {
    if (!identical(event.property, ScrollBar.valueProperty)) return;
    if (_isSyncingScrollBar) return;
    final value = event.newValue as double;
    if (value == _verticalOffset) return;
    _verticalOffset = value.clamp(0.0, maxVerticalOffset).toDouble();
    invalidatePaint();
  }

  /// The horizontal scroll bar of the table was moved, so the columns follow
  /// it.
  void _horizontalBarChanged(PropertyChangedEvent event) {
    if (!identical(event.property, ScrollBar.valueProperty)) return;
    if (_isSyncingScrollBar) return;
    final value = event.newValue as double;
    if (value == _horizontalOffset) return;
    _horizontalOffset = value.clamp(0.0, maxHorizontalOffset).toDouble();
    invalidatePaint();
    // The borders between the columns stand where the columns stand.
    _placeColumnHandles();
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    final row = _rowUnder(args.position);
    final column = _columnUnder(args.position);
    if (row == _hoveredRow && column == _hoveredColumn) return;
    _hoveredRow = row;
    _hoveredColumn = column;
    invalidatePaint();
  }

  void _pointerLeave(Object sender, PointerEventArgs args) {
    if (_hoveredRow < 0 && _hoveredColumn < 0) return;
    _hoveredRow = -1;
    _hoveredColumn = -1;
    invalidatePaint();
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button == PointerButton.secondary) {
      _showContextMenu(args);
      return;
    }
    if (args.button != PointerButton.primary) return;
    final column = _columnUnder(args.position);
    if (column < 0) return;
    _pressedColumn = column;
    invalidatePaint();
  }

  /// Opens the menu of the row under the pointer.
  ///
  /// The row under the pointer is chosen first, the way a table of GTK does
  /// it, and the menu of the builder opens at the place of the pointer.
  void _showContextMenu(PointerEventArgs args) {
    final builder = _contextMenuBuilder;
    if (builder == null) return;
    final row = _rowUnder(args.position);
    if (row < 0) return;
    final item = itemAt(row);
    if (item == null) return;
    _selectRow(row);
    final menu = builder(this, item, row);
    if (menu == null) return;
    _contextPopup?.close();
    final popup = PopupMenu(menu: menu);
    _contextPopup = popup;
    popup.showAt(this, args.position);
    args.handled = true;
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    final pressed = _pressedColumn;
    _pressedColumn = -1;
    invalidatePaint();
    if (pressed < 0) return;
    // The column is sorted when the pointer is released on the same header
    // that was pressed, the way a click of the pointer sorts a table.
    if (_columnUnder(args.position) != pressed) return;
    _sortBy(pressed);
  }

  /// The press on a row of the table.
  void _pressed(PointerEventArgs args) {
    _pressedRow = -1;
    if (!isEnabled) return;
    final row = _rowUnder(args.position);
    if (row < 0) return;
    focus();
    _pressedRow = row;
    // The state of the keys tells the table what the click means: a plain
    // click chooses one row, `Ctrl` adds the row to the choice or takes it
    // away, and `Shift` extends the choice from the row that was chosen last.
    _selectRow(
      row,
      extend: args.shiftPressed,
      toggle: args.primaryShortcutPressed,
    );
  }

  void _clicked(GestureEventArgs args) {
    if (args.phase != GesturePhase.end) return;
    final row = _pressedRow;
    _pressedRow = -1;
    if (row < 0) return;
    final item = itemAt(row);
    if (item == null) return;
    emitItemPress(item, args.pressCount);
  }

  /// Chooses the row with the given number.
  ///
  /// A plain click chooses one row and takes the choice away from the other
  /// rows. `Ctrl` adds the row to the choice or takes it away, and `Shift`
  /// extends the choice from the row that was chosen last.
  void _selectRow(int row, {bool extend = false, bool toggle = false}) {
    if (row < 0 || row >= _order.length) return;
    final index = _order[row];
    if (extend) {
      _selectionModel.extendTo(index);
      return;
    }
    if (toggle) {
      _selectionModel.toggle(index);
      return;
    }
    // A click chooses one row, so the other chosen rows go away.
    if (_selectionModel.mode == SelectionMode.multiple) {
      _selectionModel.clear();
    }
    _selectionModel.select(index);
  }

  /// Chooses every row of the table.
  ///
  /// The rows of the table are chosen, the way the table of GTK chooses them
  /// with `Ctrl+A`.
  void selectAllRows() {
    _selectionModel.selectAll();
    invalidatePaint();
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled) return;
    if (args.primaryShortcutPressed) {
      // `Ctrl+A` chooses every row of the table.
      if (args.key == 'a') {
        selectAllRows();
        args.handled = true;
      }
      return;
    }
    final extend = args.shiftPressed;
    switch (args.key) {
      case 'up':
        _moveSelection(-1, extend: extend);
      case 'down':
        _moveSelection(1, extend: extend);
      case 'pageup':
        _moveSelection(-_rowsPerPage(), extend: extend);
      case 'pagedown':
        _moveSelection(_rowsPerPage(), extend: extend);
      case 'home':
        _selectRow(0, extend: extend);
      case 'end':
        _selectRow(rowCount - 1, extend: extend);
      case 'space':
      case 'enter':
        _activate();
      default:
        return;
    }
    args.handled = true;
  }

  /// Moves the choice by the given number of rows.
  void _moveSelection(int delta, {bool extend = false}) {
    final count = rowCount;
    if (count == 0) return;
    final current = selectedRow;
    final next = current < 0
        ? (delta > 0 ? 0 : count - 1)
        : (current + delta).clamp(0, count - 1).toInt();
    if (next == current) return;
    _selectRow(next, extend: extend);
  }

  /// The number of rows that a page of the table holds.
  int _rowsPerPage() {
    final rows = (viewportHeight / rowHeight).floor();
    return rows > 1 ? rows - 1 : 1;
  }

  void _activate() {
    final item = selectedItem;
    if (item == null) return;
    emitItemActivated(item);
  }

  @override
  Size measureContentCore(Size availableSize) {
    // The bars take room from the place of the table, so the place of the
    // table is counted again while the bars appear and disappear.
    var showVertical = false;
    var showHorizontal = false;
    for (var pass = 0; pass < 4; pass++) {
      final nextVertical = _needsVerticalScrollBar(
        availableSize,
        showHorizontal,
      );
      final nextHorizontal = _needsHorizontalScrollBar(
        availableSize,
        nextVertical,
      );
      if (nextVertical == showVertical && nextHorizontal == showHorizontal) {
        break;
      }
      showVertical = nextVertical;
      showHorizontal = nextHorizontal;
    }
    _isVerticalScrollBarVisible = showVertical;
    _isHorizontalScrollBarVisible = showHorizontal;
    _scrollBar.measure(
      Size(
        scrollBarThickness,
        _viewportHeightFor(availableSize, showHorizontal),
      ),
    );
    _horizontalBar.measure(
      Size(_viewportWidthFor(availableSize, showVertical), scrollBarThickness),
    );
    return Size(
      _contentWidth + (showVertical ? scrollBarThickness : 0),
      headerHeight + contentHeight + (showHorizontal ? scrollBarThickness : 0),
    );
  }

  /// The width of the part of the table that shows the columns.
  ///
  /// The room that the parent gives to the table is the room of the columns,
  /// and the table never grows above the width that the program gave it.
  double _viewportWidthFor(Size availableSize, bool verticalBarVisible) {
    var available = availableSize.width;
    if (available.isFinite && maxWidth.isFinite && maxWidth < available) {
      available = maxWidth;
    }
    if (!available.isFinite) return double.infinity;
    return math.max(
      0.0,
      available - (verticalBarVisible ? scrollBarThickness : 0),
    );
  }

  /// The height of the part of the table that shows the rows.
  ///
  /// The room that the parent gives to the table is the room of the rows, and
  /// the table never grows above the height that the program gave it.
  double _viewportHeightFor(Size availableSize, bool horizontalBarVisible) {
    var available = availableSize.height;
    if (available.isFinite && maxHeight.isFinite && maxHeight < available) {
      available = maxHeight;
    }
    if (!available.isFinite) return double.infinity;
    return math.max(
      0.0,
      available -
          headerHeight -
          (horizontalBarVisible ? scrollBarThickness : 0),
    );
  }

  /// Whether the table has more rows than the room of the rows can show.
  bool _needsVerticalScrollBar(Size availableSize, bool horizontalBarVisible) {
    final viewport = _viewportHeightFor(availableSize, horizontalBarVisible);
    if (!viewport.isFinite) return false;
    return contentHeight > viewport;
  }

  /// Whether the table has more columns than the room of the columns can
  /// show.
  bool _needsHorizontalScrollBar(Size availableSize, bool verticalBarVisible) {
    final viewport = _viewportWidthFor(availableSize, verticalBarVisible);
    if (!viewport.isFinite) return false;
    return contentWidth > viewport;
  }

  @override
  void arrangeCore(Rect finalRect) {
    // The rows and the columns may have gone, so the scroll cannot stay past
    // the last of them.
    _verticalOffset = _verticalOffset.clamp(0.0, maxVerticalOffset).toDouble();
    _horizontalOffset = _horizontalOffset
        .clamp(0.0, maxHorizontalOffset)
        .toDouble();
    super.arrangeCore(finalRect);
    // The widgets of the cells belong to the rows that the table shows, so
    // they are built while the table is placed.
    _syncCellElements();
    _placeColumnHandles();
    _syncScrollBars();
  }

  @override
  Rect partRect(UIElement part, Rect contentRect) {
    if (identical(part, _scrollBar)) {
      if (!_isVerticalScrollBarVisible) return Rect.zero;
      final body = bodyArea;
      return Rect.fromLTWH(
        isRightToLeft
            ? contentRect.left
            : contentRect.right - scrollBarThickness,
        body.top,
        scrollBarThickness,
        body.height,
      );
    }
    if (identical(part, _horizontalBar)) {
      if (!_isHorizontalScrollBarVisible) return Rect.zero;
      // The bar stands under the rows and stops before the vertical bar, so
      // the corner of the two bars stays empty.
      final body = bodyArea;
      return Rect.fromLTWH(
        body.left,
        contentRect.bottom - scrollBarThickness,
        body.width,
        scrollBarThickness,
      );
    }
    return super.partRect(part, contentRect);
  }

  @override
  UIElement? hitTestContentCore(Point position) {
    for (final handle in _handles.reversed) {
      final hit = handle.hitTest(position);
      if (hit != null) return hit;
    }
    if (_isVerticalScrollBarVisible) {
      final hit = _scrollBar.hitTest(position);
      if (hit != null) return hit;
    }
    if (_isHorizontalScrollBarVisible) {
      final hit = _horizontalBar.hitTest(position);
      if (hit != null) return hit;
    }
    for (final element in _cellElements.values.toList().reversed) {
      final hit = element.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  /// The widgets of the cells stand in the tree of the table.
  @override
  Iterable<UIElement> get logicalChildren sync* {
    yield* super.logicalChildren;
    yield* _handles;
    yield* _cellElements.values;
  }

  @override
  void removeChild(UIElement child) {
    _cellElements.removeWhere((key, element) => identical(element, child));
    super.removeChild(child);
  }

  @override
  void renderContentCore(DrawingContext context) {
    _renderHeader(context);
    final body = bodyArea;
    if (body.height <= 0) return;
    // The rows scroll under the strip of the headers, so they are cut by the
    // body of the table.
    context.pushClipRect(body);
    try {
      _renderRows(context);
      // The widgets of the cells belong to the rows that the table shows, so
      // they are built and put in their places before they are drawn.
      _syncCellElements();
      // The borders between the columns stand where the columns stand.
      _placeColumnHandles();
      for (final element in _cellElements.values) {
        element.render(context);
      }
      // The ring of the focus stands around the chosen row. The table draws
      // the ring itself, so the ring is cut by the body of the table and
      // never stands outside of it.
      if (showsFocusRing && isFocusable && selectedRow >= 0) {
        drawFocusRing(
          context,
          focusRingBounds,
          color: resolvedFocusRingColor,
          shape: defaultFocusRingShape,
          radius: focusRingRadius,
          width: focusRingWidth,
          glow: focusRingGlow,
          offset: focusRingOffset,
        );
      }
    } finally {
      context.popClip();
    }
  }

  /// The strip of the headers of the columns.
  void _renderHeader(DrawingContext context) {
    final area = headerArea;
    if (area.height <= 0) return;
    final background = headerBackgroundColor;
    if (_alphaOf(background) != 0) {
      context.drawRect(area, Paint(background));
    }
    final divider = dividerColor;
    if (_alphaOf(divider) != 0) {
      context.drawLine(
        Point(area.left, area.bottom),
        Point(area.right, area.bottom),
        Paint(divider),
      );
    }
    // The titles of the columns scroll with the columns, so they are cut by
    // the strip of the headers.
    context.pushClipRect(area);
    try {
      for (var index = 0; index < _columns.length; index++) {
        _renderColumnHeader(context, index);
      }
      // The borders between the columns stand in the strip of the headers.
      for (final handle in _handles) {
        handle.render(context);
      }
    } finally {
      context.popClip();
    }
  }

  /// The header of a column.
  void _renderColumnHeader(DrawingContext context, int index) {
    final column = _columns[index];
    final rect = headerRect(index);
    final color = _headerColor(index);
    final title = column.title;
    final sorted = _sortColumnIndex == index;
    if (title.isNotEmpty) {
      final room =
          rect.width -
          cellPadding * 2 -
          (sorted ? sortIndicatorSize + cellPadding : 0);
      final layout = _headerLayout(index, title, room);
      final left = _textLeft(rect, layout.width, column.alignment);
      final top = rect.top + (rect.height - layout.height) / 2;
      layout.draw(context, Point(left, top), paint: Paint(color));
    }
    if (sorted) {
      _renderSortIndicator(context, rect);
    }
  }

  /// The mark that shows the sort of a column.
  void _renderSortIndicator(DrawingContext context, Rect rect) {
    final color = sortIndicatorColor;
    if (_alphaOf(color) == 0) return;
    final size = sortIndicatorSize;
    final centerX = rect.right - cellPadding - size / 2;
    final centerY = rect.top + rect.height / 2;
    final path = Path();
    if (_sortDirection == DataGridSortDirection.ascending) {
      path.moveTo(Point(centerX - size / 2, centerY + size / 2));
      path.lineTo(Point(centerX + size / 2, centerY + size / 2));
      path.lineTo(Point(centerX, centerY - size / 2));
    } else {
      path.moveTo(Point(centerX - size / 2, centerY - size / 2));
      path.lineTo(Point(centerX + size / 2, centerY - size / 2));
      path.lineTo(Point(centerX, centerY + size / 2));
    }
    path.close();
    context.drawPath(path, Paint(color));
  }

  /// The rows of the table.
  ///
  /// The rows are the rows of the table in the order they stand in, and the
  /// number of a row counts them in that order.
  List<int> _visibleRows() {
    final count = _order.length;
    if (count == 0) return const [];
    final viewport = viewportHeight;
    // Only the rows that stand in the body of the table are drawn.
    final first = math.max(0, (_verticalOffset / rowHeight).floor());
    final last = math.min(
      count - 1,
      ((_verticalOffset + viewport) / rowHeight).ceil(),
    );
    return [for (var row = first; row <= last; row++) row];
  }

  /// Builds the borders between the columns of the table.
  ///
  /// Every border is a thin line with a wider band around it, so the border
  /// can be caught with the pointer. The border follows the pointer while the
  /// button is held, and the column beside it takes the new width.
  void _syncColumnHandles() {
    final wanted = canResizeColumns ? math.max(0, _columns.length - 1) : 0;
    while (_handles.length > wanted) {
      _handles.removeLast().dispose();
    }
    while (_handles.length < wanted) {
      final index = _handles.length;
      final handle = SplitHandle(
        onDragged: (args) {
          if (args.phase != DragPhase.update) return;
          _resizeColumn(index, args.totalDelta.x);
        },
      );
      handle.addHandler(UIElement.pointerDown, (sender, args) {
        _resizeIndex = index;
        _resizeStartWidth = _columnWidths[index];
      });
      handle
        ..attachToParent(this)
        ..mountTo(window);
      _handles.add(handle);
    }
  }

  /// Puts the borders between the columns in their places.
  void _placeColumnHandles() {
    final area = headerArea;
    final divider = dividerColor;
    for (var index = 0; index < _handles.length; index++) {
      final handle = _handles[index];
      handle.color = divider;
      final right = _columnLeft(index) + _columnWidths[index];
      handle.measure(Size(handle.width, area.height));
      handle.arrange(
        Rect.fromLTWH(
          right - handle.width / 2,
          area.top,
          handle.width,
          area.height,
        ),
      );
    }
  }

  /// The border between the columns was taken, so the drag changes the width
  /// of the column beside it.
  void _resizeColumn(int index, double delta) {
    if (index != _resizeIndex) return;
    setColumnWidth(index, _resizeStartWidth + delta);
  }

  /// Builds the widgets of the cells of the rows that stand in the visible
  /// part of the table.
  ///
  /// The table draws the rows itself, so it builds the widgets of the cells
  /// only for the rows that it shows, and it releases them when the row goes
  /// away. The widgets of the cells are the children of the table, so they
  /// take the theme and the data of the table.
  void _syncCellElements() {
    final wanted = <_CellKey>{};
    for (final row in _visibleRows()) {
      final item = itemAt(row);
      if (item == null) continue;
      for (var index = 0; index < _columns.length; index++) {
        final builder = _columns[index].cellBuilder;
        if (builder == null) continue;
        final key = _CellKey(row, index);
        wanted.add(key);
        if (_cellElements.containsKey(key)) continue;
        final element = builder(item);
        if (element.logicalParent != null) {
          throw StateError(
            'A builder of a cell must return a new unparented element.',
          );
        }
        element
          ..dataContext = item
          ..attachToParent(this)
          ..mountTo(window);
        _cellElements[key] = element;
      }
    }
    for (final key in _cellElements.keys.toList()) {
      if (wanted.contains(key)) continue;
      _cellElements.remove(key)?.dispose();
    }
    _placeCellElements();
  }

  /// Puts the widgets of the cells in their places.
  void _placeCellElements() {
    for (final entry in _cellElements.entries) {
      final rect = cellRect(entry.key.column, entry.key.row);
      if (rect.width <= 0 || rect.height <= 0) continue;
      final element = entry.value;
      final size = element.measure(Size(rect.width, rect.height));
      final height = math.min(size.height, rect.height);
      element.arrange(
        Rect.fromLTWH(
          rect.left,
          rect.top + (rect.height - height) / 2,
          rect.width,
          height,
        ),
      );
    }
  }

  /// Releases the widgets of the cells.
  void _releaseCellElements() {
    final elements = _cellElements.values.toList();
    _cellElements.clear();
    for (final element in elements) {
      element.dispose();
    }
  }

  /// The rows of the table.
  void _renderRows(DrawingContext context) {
    for (final row in _visibleRows()) {
      _renderRow(context, row);
    }
  }

  /// A row of the table.
  void _renderRow(DrawingContext context, int row) {
    final rect = rowRect(row);
    final visible = _order[row];
    // Every second row takes the color of the stripes, if the table has
    // them.
    final stripes = alternatingRowColor;
    if (row % 2 == 1 && _alphaOf(stripes) != 0) {
      context.drawRect(rect, Paint(stripes));
    }
    if (_hoveredRow == row && !_selectionModel.isSelected(visible)) {
      context.drawRect(rect, Paint(resolvedHoverColor));
    }
    if (_selectionModel.isSelected(visible)) {
      context.drawRect(rect, Paint(resolvedSelectionColor));
    }
    _renderCells(context, row, rect);
    final divider = dividerColor;
    if (_alphaOf(divider) != 0) {
      context.drawLine(
        Point(rect.left, rect.bottom),
        Point(rect.right, rect.bottom),
        Paint(divider),
      );
    }
  }

  /// The cells of a row.
  void _renderCells(DrawingContext context, int row, Rect rect) {
    final item = itemAt(row);
    if (item == null) return;
    final color = resolvedLabelColor;
    for (var index = 0; index < _columns.length; index++) {
      final column = _columns[index];
      // A column with a widget of its own shows the widget of the cell, not
      // the text of its value.
      if (column.hasCellBuilder) continue;
      final text = column.value(item);
      if (text.isEmpty) continue;
      final columnRect = cellRect(index, row);
      final layout = _cellLayout(
        row,
        index,
        text,
        columnRect.width - cellPadding * 2,
      );
      final left = _textLeft(columnRect, layout.width, column.alignment);
      final top = rect.top + (rect.height - layout.height) / 2;
      layout.draw(context, Point(left, top), paint: Paint(color));
    }
  }

  /// The color of the title of the header of a column.
  Color _headerColor(int index) {
    final value = headerLabelColor;
    final state = WidgetState(
      enabled: isEnabled,
      hovered: index == _hoveredColumn,
      pressed: index == _pressedColumn,
    );
    return value.resolve(state) ??
        defaultHeaderLabelColor.resolve(state) ??
        const Color(0xFF000000);
  }

  /// The place of the text of a cell in the column of the cell.
  double _textLeft(Rect rect, double textWidth, TextAlignment alignment) {
    final start = isRightToLeft ? TextAlignment.end : TextAlignment.start;
    final end = isRightToLeft ? TextAlignment.start : TextAlignment.end;
    if (alignment == start) return rect.left + cellPadding;
    if (alignment == end) return rect.right - cellPadding - textWidth;
    return rect.left + (rect.width - textWidth) / 2;
  }

  /// The layout of the text of a cell.
  TextLayout _cellLayout(int row, int column, String text, double width) {
    final key = _CellKey(row, column);
    final cache = _cellLayouts.putIfAbsent(key, CachedTextLayout.new);
    return cache.resolve(
      TextLayoutOptions(
        text: text,
        fontSize: fontSize,
        maxWidth: width,
        scale: window?.displayScale ?? 1,
        ellipsize: ellipsize,
      ),
      textLayoutFactory,
    );
  }

  /// The layout of the title of a header.
  TextLayout _headerLayout(int column, String text, double width) {
    final cache = _headerLayouts.putIfAbsent(column, CachedTextLayout.new);
    return cache.resolve(
      TextLayoutOptions(
        text: text,
        fontSize: fontSize,
        maxWidth: width,
        scale: window?.displayScale ?? 1,
        ellipsize: ellipsize,
      ),
      textLayoutFactory,
    );
  }

  /// The transparency of a color.
  ///
  /// A line of a transparent color is not drawn at all, so a theme can take
  /// the line of the table away.
  static int _alphaOf(Color color) => (color.value >> 24) & 0xFF;

  @override
  void onUnmounted() {
    _releaseLayouts();
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    _releaseLayouts();
    _releaseCellElements();
    for (final handle in _handles) {
      handle.dispose();
    }
    _handles.clear();
    _contextPopup?.close();
    super.onDisposed();
  }

  /// Releases the layouts of the texts of the table.
  void _releaseLayouts() {
    releaseTextLayout();
    for (final cache in _cellLayouts.values) {
      cache.dispose();
    }
    _cellLayouts.clear();
    for (final cache in _headerLayouts.values) {
      cache.dispose();
    }
    _headerLayouts.clear();
  }
}

/// The place of the text of a cell of the table.
final class _CellKey {
  const _CellKey(this.row, this.column);

  final int row;
  final int column;

  @override
  bool operator ==(Object other) =>
      other is _CellKey && other.row == row && other.column == column;

  @override
  int get hashCode => Object.hash(row, column);
}

/// The click of a table.
///
/// The gesture tells the table about the press, so the table chooses the row
/// under the pointer while the pointer is still down.
final class _GridClickGesture extends ClickGesture {
  _GridClickGesture({required this.onItemPressed});

  /// The table that answers the press.
  final void Function(PointerEventArgs args) onItemPressed;

  @override
  void onPressed(PointerEventArgs args) => onItemPressed(args);
}
