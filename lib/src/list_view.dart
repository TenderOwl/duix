import 'control_look.dart';
import 'controllers/event_controller.dart';
import 'drawing.dart';
import 'events.dart';
import 'filter_model.dart';
import 'focus_decoration.dart';
import 'geometry.dart';
import 'item_pointer.dart';
import 'item_signals.dart';
import 'items_control.dart';
import 'list_model.dart';
import 'properties.dart';
import 'popup.dart';
import 'selection_model.dart';
import 'state_value.dart';
import 'ui_element.dart';
import 'widget_state.dart';

/// A list of items that a program can choose from.
///
/// The list keeps a chain of models, the way a list of a desktop does: the
/// model holds the items, the filter model holds the items that pass the
/// filter, and the selection model holds the items that are chosen. The list
/// shows the items of the filter model and marks the chosen ones.
///
/// The chain looks like this:
///
/// ```text
/// ListView
///  └── selectionModel — the chosen items
///       └── filterModel — the visible items
///            └── model — the items
/// ```
///
/// The selection follows the items: when the model changes, the chosen items
/// move with the items of the model, and the chosen items that are gone leave
/// the selection.
///
/// The list takes the keyboard focus, the arrows move the choice, Space and
/// Enter activate the chosen item, and the ring of the focus stands around
/// the chosen row.
///
/// The list tells about what happens with the items: an item is clicked,
/// double-clicked or chosen. The item is chosen by the keyboard and by a
/// double click, the way a desktop toolkit does it; a program that wants
/// another behavior sets [activateOnSingleClick] and hears the click and the
/// double click apart.
final class ListView<T> extends ItemsControl<T>
    with ItemSignals<T>, ItemPointer<T> {
  ListView({
    ListModel<T>? model,
    FilterModel<T>? filterModel,
    SelectionModel? selectionModel,
    void Function(T item)? onItemActivated,
    void Function(T item)? onItemClicked,
    void Function(T item)? onItemDoubleClicked,
    super.itemTemplate,
    super.keySelector,
    super.spacing,
    super.padding,
  }) : _model = model,
       _filterModel = filterModel,
       _selectionModel = selectionModel ?? SelectionModel() {
    _checkSources();
    _selectionModel.addSelectionChangedListener(_selectionChanged);
    if (onItemActivated != null) addItemActivatedHandler(onItemActivated);
    if (onItemClicked != null) addItemClickedHandler(onItemClicked);
    if (onItemDoubleClicked != null) {
      addItemDoubleClickedHandler(onItemDoubleClicked);
    }
    initItemPointer();
    addController(
      EventController(phase: EventPhase.target)
        ..addHandler(UIElement.keyDown, _keyDown),
    );
    _attach();
  }

  /// The color of the background of the chosen items.
  ///
  /// The value holds the color of a chosen item in a list that holds the
  /// focus and the color of a chosen item in a list that does not, so the
  /// focus of the program is seen at once.
  static const defaultSelectionColor = StateValue(
    normal: Color(0x14000000),
    focused: Color(0xFF007AFF),
  );

  /// The color of the background of the chosen items.
  ///
  /// The value holds the color of the background in every state of the list,
  /// so a theme can tell how the chosen items look under the pointer.
  static const selectionColorProperty =
      DuiProperty<ListView, StateValue<Color>>(
        name: 'selectionColor',
        defaultValue: defaultSelectionColor,
        affectsPaint: true,
      );

  /// The color of the background of the row under the pointer.
  static const hoverColorProperty = DuiProperty<ListView, StateValue<Color>>(
    name: 'hoverColor',
    defaultValue: ItemPointer.defaultHoverColor,
    affectsPaint: true,
  );

  /// The color of the background of the row under the pointer.
  ///
  /// The value holds the color in every state of the list, so a theme can tell
  /// how the row under the pointer looks.
  @override
  StateValue<Color> get hoverColor =>
      getValue<StateValue<Color>>(hoverColorProperty);
  @override
  set hoverColor(StateValue<Color> value) =>
      setValue(hoverColorProperty, value);

  /// The least height of a row of the items.
  ///
  /// The value is the height every row takes at least: a row that holds more
  /// than that keeps the height of its content. A theme that keeps the
  /// rhythm of the rows sets the height, so the rows of every list of the
  /// program stand the same way.
  static const rowHeightProperty = DuiProperty<ListView, double>(
    name: 'rowHeight',
    defaultValue: 0.0,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between the edge of a row and the plate of the row.
  ///
  /// The plate of a row stands inside the row, so it does not touch the
  /// edges of the list and it keeps a gap to the rows around it.
  static const defaultRowMargin = EdgeInsets.symmetric(
    horizontal: 4,
    vertical: 1,
  );

  /// The room between the edge of a row and the plate of the row.
  static const rowMarginProperty = DuiProperty<ListView, EdgeInsets>(
    name: 'rowMargin',
    defaultValue: defaultRowMargin,
    affectsPaint: true,
  );

  /// The radius of the corners of the plate of a row.
  static const defaultRowRadius = 6.0;

  /// The radius of the corners of the plate of a row.
  static const rowRadiusProperty = DuiProperty<ListView, double>(
    name: 'rowRadius',
    defaultValue: defaultRowRadius,
    affectsPaint: true,
  );

  /// The room between the edge of a row and the content of the row.
  ///
  /// The content of a row stands inside the plate of the row, so the room
  /// keeps the text of the row away from the edge of the plate.
  static const defaultRowPadding = EdgeInsets.symmetric(horizontal: 12);

  /// The room between the edge of a row and the content of the row.
  static const rowPaddingProperty = DuiProperty<ListView, EdgeInsets>(
    name: 'rowPadding',
    defaultValue: defaultRowPadding,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The class of a row that is chosen in a list that holds the focus.
  ///
  /// The class names the row for the stylesheet of CSS, so a theme can give
  /// the text of a chosen row the color of the choice.
  static const selectedCssClass = 'is-selected';

  /// Whether a single click chooses the item.
  ///
  /// The property is off by default: an item is chosen by the keyboard or by
  /// a double click, the way a desktop toolkit does it.
  static const activateOnSingleClickProperty = DuiProperty<ListView, bool>(
    name: 'activateOnSingleClick',
    defaultValue: false,
  );

  ListModel<T>? _model;
  FilterModel<T>? _filterModel;
  SelectionModel _selectionModel;

  /// The rows that hold the class of a chosen row right now.
  final _chosenRows = <UIElement>[];

  /// The model with the items of the list.
  ListModel<T>? get model => _model;
  set model(ListModel<T>? value) {
    if (identical(_model, value)) return;
    _model = value;
    _checkSources();
    _attach();
  }

  /// The model with the visible items of the list.
  ///
  /// The filter model wraps the model of the list and holds the items that
  /// pass its filter. Without a filter model the list shows the items of the
  /// model itself.
  FilterModel<T>? get filterModel => _filterModel;
  set filterModel(FilterModel<T>? value) {
    if (identical(_filterModel, value)) return;
    _filterModel = value;
    _checkSources();
    _attach();
  }

  /// The model of the chosen items.
  @override
  SelectionModel get selectionModel => _selectionModel;
  set selectionModel(SelectionModel value) {
    if (identical(_selectionModel, value)) return;
    _selectionModel.removeSelectionChangedListener(_selectionChanged);
    _selectionModel = value;
    value.addSelectionChangedListener(_selectionChanged);
    value.source = _source;
    invalidateMeasure();
  }

  /// The color of the background of the chosen items.
  StateValue<Color> get selectionColor => getValue(selectionColorProperty);
  set selectionColor(StateValue<Color> value) =>
      setValue(selectionColorProperty, value);

  /// Whether a single click chooses the item.
  ///
  /// The property is off by default: an item is chosen by the keyboard or by
  /// a double click, the way a desktop toolkit does it.
  @override
  bool get activateOnSingleClick => getValue(activateOnSingleClickProperty);
  @override
  set activateOnSingleClick(bool value) =>
      setValue(activateOnSingleClickProperty, value);

  /// The least height of a row of the items.
  @override
  double get rowHeight => getValue(rowHeightProperty);
  set rowHeight(double value) => setValue(rowHeightProperty, value);

  /// The room between the edge of a row and the plate of the row.
  @override
  EdgeInsets get rowMargin => getValue(rowMarginProperty);
  set rowMargin(EdgeInsets value) => setValue(rowMarginProperty, value);

  /// The radius of the corners of the plate of a row.
  @override
  double get rowRadius => getValue(rowRadiusProperty);
  set rowRadius(double value) => setValue(rowRadiusProperty, value);

  /// The room between the edge of a row and the content of the row.
  EdgeInsets get rowPadding => getValue(rowPaddingProperty);
  set rowPadding(EdgeInsets value) => setValue(rowPaddingProperty, value);

  @override
  EdgeInsets get rowInsets => rowPadding;

  /// The state of the list that the choice of the list follows.
  ///
  /// The choice follows the focus and not the pointer: a list that holds the
  /// focus shows the choice in the color of the theme, and a list that does
  /// not holds it shows the choice in a neutral color, so two accents do not
  /// burn on the screen at the same time.
  WidgetState get selectionState =>
      WidgetState(enabled: isEnabled, focused: isFocused);

  /// The color of the background of the chosen items that fits the state of
  /// the list right now.
  Color get resolvedSelectionColor =>
      selectionColor.resolve(selectionState) ??
      defaultSelectionColor.resolve(selectionState) ??
      const Color(0x14000000);

  /// The item that is chosen now.
  T? get selectedItem {
    final index = _selectionModel.selectedIndex;
    if (index < 0) return null;
    return itemAt(index);
  }

  /// The item at the index of the list.
  @override
  T? itemAt(int index) {
    final filter = _filterModel;
    if (filter != null) {
      if (index < 0 || index >= filter.count) return null;
      return filter.itemAt(index);
    }
    final model = _model;
    if (model == null || index < 0 || index >= model.count) return null;
    return model.itemAt(index);
  }

  /// The model the list shows the items of.
  SelectionSource? get _source => _filterModel ?? _model;

  void _checkSources() {
    final model = _model;
    final filter = _filterModel;
    if (model != null && filter != null && !identical(filter.source, model)) {
      throw ArgumentError(
        'The filter model of the list must wrap the model of the list.',
      );
    }
  }

  void _attach() {
    _source?.removeItemsChangedListener(_itemsChanged);
    _selectionModel.source = _source;
    _source?.addItemsChangedListener(_itemsChanged);
    _syncItems();
  }

  void _itemsChanged(ItemsChangedEvent event) => _syncItems();

  /// Shows the items the list has now.
  void _syncItems() {
    itemsSource = _visibleItems();
    _updateChosenRows();
  }

  List<T> _visibleItems() {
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

  void _selectionChanged(
    SelectionModel model,
    List<int> added,
    List<int> removed,
  ) {
    _updateChosenRows();
    invalidatePaint();
  }

  /// Marks the rows that are chosen in a list that holds the focus.
  ///
  /// The class of the row tells the stylesheet of CSS that the row is
  /// chosen, so the text of the row takes the color of the choice. The rows
  /// that stood out before and stand out no more lose the class.
  void _updateChosenRows() {
    final chosen = isFocused
        ? _selectionModel.selectedIndexes.toSet()
        : const <int>{};
    final marked = <UIElement>[];
    for (final index in chosen) {
      final element = elementAt(index);
      if (element == null) continue;
      element.addCssClass(selectedCssClass);
      marked.add(element);
    }
    for (final element in _chosenRows) {
      if (!marked.contains(element)) element.removeCssClass(selectedCssClass);
    }
    _chosenRows
      ..clear()
      ..addAll(marked);
  }

  @override
  void onFocusChanged(bool value) {
    super.onFocusChanged(value);
    _updateChosenRows();
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled || args.primaryShortcutPressed) return;
    switch (args.key) {
      case 'up':
        _moveSelection(-1);
      case 'down':
        _moveSelection(1);
      case 'home':
        _selectionModel.selectFirst();
      case 'end':
        _selectionModel.selectLast();
      case 'space':
      case 'enter':
        _activate();
      default:
        return;
    }
    args.handled = true;
  }

  void _moveSelection(int delta) {
    if (!_selectionModel.moveSelection(delta)) return;
    invalidatePaint();
  }

  void _activate() {
    final item = selectedItem;
    if (item == null) return;
    emitItemActivated(item);
  }

  @override
  Rect get focusRingBounds {
    final index = _selectionModel.selectedIndex;
    if (index < 0) return bounds;
    final row = rowBoundsAt(index);
    if (row == null) return bounds;
    return rowPlate(row);
  }

  /// The ring of the focus follows the rounded corners of the plate of the
  /// chosen row.
  @override
  FocusRingShape get defaultFocusRingShape => FocusRingShape.rounded;

  @override
  double get focusRingRadius => resolvedRowRadius;

  /// The list takes the focus, so a program can walk the items with the
  /// keyboard.
  @override
  bool get isFocusable => true;

  @override
  String get semanticsValue {
    final count = _selectionModel.count;
    if (count == 0) return '';
    final index = _selectionModel.selectedIndex;
    if (index < 0) return '0 of $count';
    return '${index + 1} of $count';
  }

  @override
  void renderCore(DrawingContext context) {
    paintItemHover(context);
    final color = resolvedSelectionColor;
    for (final index in _selectionModel.selectedIndexes) {
      final row = rowBoundsAt(index);
      if (row == null) continue;
      paintRowPlate(context, row, color);
    }
    super.renderCore(context);
    if (showsFocusRing) {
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
  }
}

/// A list of items in a frame.
///
/// The list box is a list view with a frame around it and a background of its
/// own, the way a list of choices looks in a dialog.
final class ListBox<T> extends ListView<T>
    with ControlLookMixin<ListBox<dynamic>>
    implements PopupSurface {
  ListBox({
    super.model,
    super.filterModel,
    super.selectionModel,
    super.onItemActivated,
    super.onItemClicked,
    super.onItemDoubleClicked,
    super.itemTemplate,
    super.keySelector,
    super.spacing,
    super.padding,
  });

  /// The space between the frame of the box and the items.
  ///
  /// The items of the box do not lie on the line of the frame, so the text
  /// stands a little away from it. The room keeps the corners of the box and
  /// the corners of the plate of a row concentric with one another.
  static const double innerGap = 3;

  /// The room between the edge of a row and the plate of the row.
  ///
  /// The frame of the box keeps the room of the rows already, so the plate of
  /// a row stands at the edge of the content of the box and the corners of
  /// the plate stay concentric with the corners of the box.
  static const defaultRowMargin = EdgeInsets.symmetric(vertical: 1);

  /// The room between the edge of a row and the plate of the row.
  static const rowMarginProperty = DuiProperty<ListBox, EdgeInsets>(
    name: 'rowMargin',
    defaultValue: defaultRowMargin,
    affectsPaint: true,
  );

  @override
  EdgeInsets get rowMargin => getValue(rowMarginProperty);
  @override
  set rowMargin(EdgeInsets value) => setValue(rowMarginProperty, value);

  /// The color of the line between the rows of the box.
  ///
  /// The value holds the color in every state of the box, so a theme can
  /// tell how the line looks under the pointer.
  static const defaultSeparatorColor = StateValue.constant(Color(0x00000000));

  /// The color of the line between the rows of the box.
  static const separatorColorProperty = DuiProperty<ListBox, StateValue<Color>>(
    name: 'separatorColor',
    defaultValue: defaultSeparatorColor,
    affectsPaint: true,
  );

  /// The room between the edge of the content of the box and the line
  /// between the rows.
  static const double separatorInset = 12;

  /// The color of the line between the rows of the box.
  StateValue<Color> get separatorColor => getValue(separatorColorProperty);
  set separatorColor(StateValue<Color> value) =>
      setValue(separatorColorProperty, value);

  /// The color of the background of the box.
  static const defaultBackgroundColor = StateValue.constant(Color(0xFFFFFFFF));

  /// The color of the frame of the box.
  static const defaultBorderColor = StateValue.constant(Color(0xFFC8C8CC));

  /// The width of the frame of the box.
  static const defaultBorderWidth = 1.0;

  /// The radius of the corners of the frame of the box.
  static const defaultCornerRadius = 5.0;

  /// The background of the box.
  ///
  /// The value holds the background in every state of the box, so a theme can
  /// tell how the box looks under the pointer.
  static const backgroundColorProperty =
      DuiProperty<ListBox, StateValue<Color>>(
        name: 'backgroundColor',
        defaultValue: defaultBackgroundColor,
        affectsPaint: true,
      );

  /// The color of the frame of the box.
  ///
  /// The value holds the color of the frame in every state of the box, so a
  /// theme can tell how the frame looks under the pointer.
  static const borderColorProperty = DuiProperty<ListBox, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the box.
  static const borderWidthProperty = DuiProperty<ListBox, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the corners of the frame of the box.
  static const cornerRadiusProperty = DuiProperty<ListBox, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The background of the box.
  StateValue<Color> get backgroundColor => getValue(backgroundColorProperty);
  set backgroundColor(StateValue<Color> value) =>
      setValue(backgroundColorProperty, value);

  /// The background of the box that fits the state of the box right now.
  Color get resolvedBackgroundColor =>
      backgroundColor.resolve(state) ??
      defaultBackgroundColor.resolve(state) ??
      const Color(0xFFFFFFFF);

  /// The color of the frame of the box.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame of the box that fits the state of the box right
  /// now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      const Color(0xFFC8C8CC);

  /// The width of the frame of the box.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The fill of the surface of the box.
  @override
  Color get surfaceColor => resolvedBackgroundColor;

  /// The color of the frame of the surface of the box.
  @override
  Color get surfaceBorderColor => resolvedBorderColor;

  /// The width of the frame of the surface of the box.
  @override
  double get surfaceBorderWidth => borderWidth;

  /// The radius of the corners of the frame of the box.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the box that is concentric with the
  /// surface the box stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  @override
  EdgeInsets get contentInsets => effectivePadding;

  @override
  EdgeInsets get effectivePadding => EdgeInsets.only(
    left: padding.left + borderWidth + innerGap,
    top: padding.top + borderWidth + innerGap,
    right: padding.right + borderWidth + innerGap,
    bottom: padding.bottom + borderWidth + innerGap,
  );

  @override
  void renderCore(DrawingContext context) {
    final radius = resolvedCornerRadius;
    paintControlFrame(
      context,
      bounds,
      resolvedLook,
      resolvedBackgroundColor,
      borderColor: resolvedBorderColor,
      borderWidth: borderWidth,
      radiusX: radius,
      radiusY: radius,
    );
    _paintSeparators(context);
    super.renderCore(context);
  }

  /// Draws the lines between the rows of the box.
  ///
  /// The line stands between two rows and keeps the room of the inset from
  /// the edges of the content of the box. A line that stands under a row
  /// that stands out — a chosen row or a row under the pointer — is left
  /// away, so the row keeps the shape of its own.
  void _paintSeparators(DrawingContext context) {
    final color = separatorColor.resolve(state);
    if (color == null || (color.value >> 24) == 0) return;
    for (var index = 0; index + 1 < containerCount; index++) {
      final upper = rowBoundsAt(index);
      final lower = rowBoundsAt(index + 1);
      if (upper == null || lower == null) continue;
      if (_standsOut(index) || _standsOut(index + 1)) continue;
      final left = upper.left + separatorInset;
      final right = upper.right - separatorInset;
      if (right <= left) continue;
      final y = (upper.bottom + lower.top) / 2;
      context.drawLine(
        Point(left, y),
        Point(right, y),
        Paint(color, strokeWidth: 1),
      );
    }
  }

  /// Whether the row at the index stands out.
  bool _standsOut(int index) =>
      selectionModel.selectedIndexes.contains(index) || hoverIndex == index;

  /// The look of the frame of the list box.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty =
      DuiProperty<ListBox<dynamic>, StateValue<ControlLook>>(
        name: 'look',
        defaultValue: StateValue.constant(ControlLook()),
        affectsPaint: true,
      );

  @override
  DuiProperty<ListBox<dynamic>, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;
}
