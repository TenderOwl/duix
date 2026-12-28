import 'control_look.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'events.dart';
import 'filter_model.dart';
import 'focus_decoration.dart';
import 'geometry.dart';
import 'items_control.dart';
import 'label.dart';
import 'list_model.dart';
import 'list_view.dart';
import 'observable.dart';
import 'path.dart';
import 'popup.dart';
import 'properties.dart';
import 'scale.dart';
import 'selection_model.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'ui_element.dart';

/// A field that shows the chosen item and opens a list of the items.
///
/// The combo box keeps the same chain of models as a list: the model holds
/// the items, the filter model holds the visible items and the selection
/// model holds the chosen one. The chosen item stands in the field, and the
/// popup layer of the window shows the list of the items to choose from.
///
/// The combo box takes the keyboard focus: a click or the Space and Enter
/// keys open the list, the arrows move the choice while the list is closed,
/// and the list itself is walked with the keyboard while it is open. Escape
/// closes the list and puts the choice back.
final class ComboBox<T> extends TemplatedControl
    with ControlLookMixin<ComboBox<dynamic>> {
  ComboBox({
    ListModel<T>? model,
    FilterModel<T>? filterModel,
    SelectionModel? selectionModel,
    ItemTemplate<T>? itemTemplate,
    ItemTemplate<T>? selectedItemTemplate,
    String placeholder = '',
    double fontSize = 14,
    super.templateProperty,
  }) : _model = model,
       _filterModel = filterModel,
       _selectionModel = selectionModel ?? SelectionModel(),
       _itemTemplate = itemTemplate,
       _selectedItemTemplate = selectedItemTemplate {
    _checkSources();
    setValue(placeholderProperty, placeholder);
    setValue(fontSizeProperty, fontSize);
    _selectionModel.addSelectionChangedListener(_selectionChanged);
    addPropertyListener(_propertyChanged);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.keyDown, _keyDown);
    _attach();
  }

  /// The look of the field of the combo box.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty =
      DuiProperty<ComboBox<dynamic>, StateValue<ControlLook>>(
        name: 'look',
        defaultValue: StateValue.constant(ControlLook()),
        affectsPaint: true,
      );

  @override
  DuiProperty<ComboBox<dynamic>, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The template of the combo box.
  static const templateProperty =
      DuiProperty<ComboBox, ControlTemplate<ComboBox>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The background of the field.
  static const defaultBackground = StateValue.constant(Color(0xFFFFFFFF));

  /// The color of the frame of the field.
  static const defaultBorderColor = StateValue.constant(Color(0xFFC8C8CC));

  /// The width of the frame of the field.
  static const defaultBorderWidth = 1.0;

  /// The radius of the corners of the frame of the field.
  static const defaultCornerRadius = 5.0;

  /// The color of the text that the combo box draws itself.
  static const defaultColor = StateValue.constant(Color(0xFF000000));

  /// The text of the field, when nothing is chosen.
  static const defaultPlaceholder = '';

  /// The size of the font of the field.
  static const defaultFontSize = 14.0;

  /// The background of the field.
  ///
  /// The value holds the background in every state of the combo box, so a
  /// theme can tell how the field looks under the pointer.
  static const backgroundProperty = DuiProperty<ComboBox, StateValue<Color>>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The color of the frame of the field.
  ///
  /// The value holds the color of the frame in every state of the combo box.
  static const borderColorProperty = DuiProperty<ComboBox, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the field.
  static const borderWidthProperty = DuiProperty<ComboBox, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the corners of the frame of the field.
  static const cornerRadiusProperty = DuiProperty<ComboBox, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The color of the text that the combo box draws itself.
  ///
  /// The value holds the color of the arrow and of the placeholder in every
  /// state of the combo box.
  static const colorProperty = DuiProperty<ComboBox, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  /// The text of the field, when nothing is chosen.
  static const placeholderProperty = DuiProperty<ComboBox, String>(
    name: 'placeholder',
    defaultValue: defaultPlaceholder,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the field.
  static const fontSizeProperty = DuiProperty<ComboBox, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The space between the frame of the field and its text.
  static const double contentPadding = 6;

  /// The room around the text of a field that rests.
  static const defaultPadding = EdgeInsets.all(contentPadding);

  /// The room around the text of the field.
  ///
  /// A theme that holds a scale gives the field the steps of its own grid
  /// here.
  static const paddingProperty = DuiProperty<ComboBox, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The room the arrow of the field takes.
  static const double arrowWidth = 18;

  ListModel<T>? _model;
  FilterModel<T>? _filterModel;
  SelectionModel _selectionModel;
  ItemTemplate<T>? _itemTemplate;
  ItemTemplate<T>? _selectedItemTemplate;
  UIElement? _displayElement;
  Label? _placeholderLabel;
  ListBox<T>? _popupList;
  PopupLayer? _overlay;
  bool _isOpen = false;
  bool _changingWithKeyboard = false;
  int _selectionBeforeOpen = -1;

  /// The model with the items of the combo box.
  ListModel<T>? get model => _model;
  set model(ListModel<T>? value) {
    if (identical(_model, value)) return;
    _model = value;
    _checkSources();
    _attach();
  }

  /// The model with the visible items of the combo box.
  FilterModel<T>? get filterModel => _filterModel;
  set filterModel(FilterModel<T>? value) {
    if (identical(_filterModel, value)) return;
    _filterModel = value;
    _checkSources();
    _attach();
  }

  /// The model of the chosen item.
  SelectionModel get selectionModel => _selectionModel;
  set selectionModel(SelectionModel value) {
    if (identical(_selectionModel, value)) return;
    _selectionModel.removeSelectionChangedListener(_selectionChanged);
    _selectionModel = value;
    value.addSelectionChangedListener(_selectionChanged);
    value.source = _source;
    _updateDisplayElement();
  }

  /// The template that draws the row of the chosen item.
  ItemTemplate<T>? get selectedItemTemplate => _selectedItemTemplate;
  set selectedItemTemplate(ItemTemplate<T>? value) {
    if (identical(_selectedItemTemplate, value)) return;
    _selectedItemTemplate = value;
    _updateDisplayElement();
  }

  /// The template that draws the row of an item of the list.
  ItemTemplate<T>? get itemTemplate => _itemTemplate;
  set itemTemplate(ItemTemplate<T>? value) {
    if (identical(_itemTemplate, value)) return;
    _itemTemplate = value;
    _dropDropDownList();
  }

  /// The background of the field.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The background of the field that fits the state of the combo box right
  /// now.
  Color get resolvedBackground =>
      background.resolve(state) ??
      defaultBackground.resolve(state) ??
      const Color(0xFFFFFFFF);

  /// The field answers the press itself: the press opens the list of the
  /// choices, so the press belongs to the field and not to the container of it.
  @override
  bool get handlesPointerPress => true;

  /// The color of the frame of the field.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame of the field that fits the state of the combo box
  /// right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      const Color(0xFFC8C8CC);

  /// The width of the frame of the field.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The radius of the corners of the frame of the field.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  /// The room around the text of the field.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  @override
  EdgeInsets get contentInsets => padding;

  /// The radius of the corners of the field that is concentric with the
  /// surface the field stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The ring of the focus follows the rounded corners of the field.
  @override
  FocusRingShape get defaultFocusRingShape => FocusRingShape.rounded;

  @override
  double get focusRingRadius => resolvedCornerRadius;

  /// The color of the text that the combo box draws itself.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text that fits the state of the combo box right now.
  Color get resolvedColor =>
      color.resolve(state) ??
      defaultColor.resolve(state) ??
      const Color(0xFF000000);

  /// The text of the field, when nothing is chosen.
  String get placeholder => getValue(placeholderProperty);
  set placeholder(String value) {
    if (placeholder == value) return;
    setValue(placeholderProperty, value);
    _updateDisplayElement();
  }

  /// The size of the font of the field.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) {
    if (fontSize == value) return;
    setValue(fontSizeProperty, value);
    _updateDisplayElement();
  }

  /// The chosen item.
  T? get selectedItem {
    final index = _selectionModel.selectedIndex;
    if (index < 0) return null;
    final filter = _filterModel;
    if (filter != null) {
      if (index >= filter.count) return null;
      return filter.itemAt(index);
    }
    final model = _model;
    if (model == null || index >= model.count) return null;
    return model.itemAt(index);
  }

  /// The element that shows the chosen item.
  UIElement? get displayElement => _displayElement;

  /// The children of the combo box.
  ///
  /// The element that shows the chosen item belongs to the combo box, so it
  /// stands among its children: the theme of the window reaches it, and the
  /// text of the chosen item takes the color of the theme with the rest of
  /// the tree.
  @override
  Iterable<UIElement> get logicalChildren => [
    ...super.logicalChildren,
    if (_displayElement != null) _displayElement!,
  ];

  /// Whether the list of the items is open.
  bool get isDropDownOpen => _isOpen;

  /// The list of the items, if it was opened.
  ListBox<T>? get dropDown => _popupList;

  /// The template of the combo box.
  ///
  /// The template owns the look of the combo box: it draws the field and
  /// shows the chosen item.
  @override
  ControlTemplate<ComboBox>? get template =>
      super.template as ControlTemplate<ComboBox>?;

  /// Opens the list of the items.
  ///
  /// The list opens in the popup layer of the window, right under the field.
  void openDropDown() {
    if (_isOpen || !isEnabled) return;
    final overlay = window?.overlay;
    if (overlay == null) return;
    final list = _popupList ??= _createDropDown();
    list
      ..model = _model
      ..filterModel = _filterModel
      ..minWidth = bounds.width;
    _selectionBeforeOpen = _selectionModel.selectedIndex;
    _isOpen = true;
    _overlay = overlay;
    overlay.addClosedListener(_dropDownClosed);
    overlay.open(list, ownerArea: bounds, placement: PopupPlacement.below);
    // The combo box keeps the focus while the list is open: the keyboard
    // moves the choice, and the list closes when the choice is confirmed.
    focus();
    invalidatePaint();
  }

  /// Closes the list of the items.
  ///
  /// The choice stays as it is, unless the list was closed with the Escape
  /// key: then the choice goes back to the item that was chosen before the
  /// list opened.
  void closeDropDown() {
    if (!_isOpen) return;
    _isOpen = false;
    final overlay = _overlay;
    _overlay = null;
    overlay?.removeClosedListener(_dropDownClosed);
    overlay?.close();
    // The list takes the focus when an item of it is clicked, so the field
    // takes the focus back.
    focus();
    invalidatePaint();
  }

  /// The list was closed by the popup layer itself.
  void _dropDownClosed() {
    if (!_isOpen) return;
    _isOpen = false;
    final overlay = _overlay;
    _overlay = null;
    overlay?.removeClosedListener(_dropDownClosed);
    focus();
    invalidatePaint();
  }

  ListBox<T> _createDropDown() {
    return ListBox<T>(
      model: _model,
      filterModel: _filterModel,
      selectionModel: _selectionModel,
      itemTemplate: _itemTemplate ?? _defaultItemTemplate,
    );
  }

  UIElement _defaultItemTemplate(T item) =>
      Label(text: '$item', fontSize: fontSize);

  /// The model the combo box shows the items of.
  SelectionSource? get _source => _filterModel ?? _model;

  void _checkSources() {
    final model = _model;
    final filter = _filterModel;
    if (model != null && filter != null && !identical(filter.source, model)) {
      throw ArgumentError(
        'The filter model of the combo box must wrap the model of the combo '
        'box.',
      );
    }
  }

  void _attach() {
    _selectionModel.source = _source;
    _dropDropDownList();
    _updateDisplayElement();
  }

  /// Throws the list of the popup away.
  ///
  /// The list is built again when the popup opens, so the items of a new
  /// source or a new template do not stay in the old list.
  void _dropDropDownList() {
    if (_isOpen) closeDropDown();
    final list = _popupList;
    _popupList = null;
    list?.dispose();
  }

  /// Builds the element that shows the chosen item.
  void _updateDisplayElement() {
    final old = _displayElement;
    _displayElement = null;
    _placeholderLabel = null;
    old
      ?..attachToParent(null)
      ..mountTo(null)
      ..dispose();
    final item = selectedItem;
    final UIElement element;
    if (item != null) {
      final template = _selectedItemTemplate ?? _defaultItemTemplate;
      element = template(item);
    } else {
      // The placeholder takes the color of the combo box, and the color
      // follows the theme: the label is built before the combo box knows the
      // theme of its window, so the color is set after it and kept in step.
      final label = Label(text: placeholder, fontSize: fontSize);
      _placeholderLabel = label;
      element = label;
    }
    element
      ..attachToParent(this)
      ..mountTo(window);
    _displayElement = element;
    _syncPlaceholderColor();
    invalidateMeasure();
  }

  /// Gives the placeholder the color of the combo box right now.
  ///
  /// The color of the placeholder follows [colorProperty], so it follows the
  /// theme of the window and the state of the field.
  void _syncPlaceholderColor() {
    final label = _placeholderLabel;
    if (label == null) return;
    final next = StateValue.constant(resolvedColor);
    if (label.color == next) return;
    label.color = next;
  }

  /// The color of the field changed, so the placeholder takes it.
  void _propertyChanged(PropertyChangedEvent event) {
    if (!identical(event.property, colorProperty)) return;
    _syncPlaceholderColor();
  }

  void _selectionChanged(
    SelectionModel model,
    List<int> added,
    List<int> removed,
  ) {
    _updateDisplayElement();
    // A click in the list chooses the item, so the list closes. The choice
    // that the keyboard moves keeps the list open, so a program can walk
    // through the items before it confirms the choice.
    if (_isOpen && !_changingWithKeyboard) closeDropDown();
    invalidatePaint();
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    focus();
    if (_isOpen) {
      closeDropDown();
    } else {
      openDropDown();
    }
    args.handled = true;
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled || args.primaryShortcutPressed) return;
    switch (args.key) {
      case 'space':
      case 'enter':
        if (_isOpen) {
          closeDropDown();
        } else {
          openDropDown();
        }
      case 'up':
        _moveSelection(-1);
      case 'down':
        _moveSelection(1);
      case 'escape':
        if (!_isOpen) return;
        // The escape key puts the choice back to the item that was chosen
        // before the list opened.
        if (_selectionBeforeOpen >= 0) {
          _changingWithKeyboard = true;
          try {
            _selectionModel.select(_selectionBeforeOpen);
          } finally {
            _changingWithKeyboard = false;
          }
        }
        closeDropDown();
      default:
        return;
    }
    args.handled = true;
  }

  void _moveSelection(int delta) {
    _changingWithKeyboard = true;
    try {
      _selectionModel.moveSelection(delta);
    } finally {
      _changingWithKeyboard = false;
    }
    invalidatePaint();
  }

  @override
  Size measureContentCore(Size availableSize) {
    final element = _displayElement;
    if (element == null) return Size.zero;
    final room = padding;
    final inner = Size(
      (availableSize.width - room.horizontal - arrowWidth).clamp(
        0,
        double.infinity,
      ),
      double.infinity,
    );
    final size = element.measure(inner);
    return Size(
      size.width + room.horizontal + arrowWidth,
      size.height + room.vertical,
    );
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    final element = _displayElement;
    if (element == null) return;
    final room = padding;
    final width = (finalRect.width - room.horizontal - arrowWidth)
        .clamp(0.0, double.infinity)
        .toDouble();
    final height = element.desiredSize.height;
    element.arrange(
      Rect.fromLTWH(
        finalRect.left + room.left,
        finalRect.top + (finalRect.height - height) / 2,
        width,
        height,
      ),
    );
  }

  @override
  void renderContentCore(DrawingContext context) {
    final radius = resolvedCornerRadius;
    paintControlFrame(
      context,
      bounds,
      resolvedLook,
      resolvedBackground,
      borderColor: resolvedBorderColor,
      borderWidth: borderWidth,
      radiusX: radius,
      radiusY: radius,
    );
    _syncPlaceholderColor();
    _displayElement?.render(context);
    _renderArrow(context);
  }

  /// Draws the arrow that opens the list.
  void _renderArrow(DrawingContext context) {
    final size = 9.0;
    final centerX = bounds.right - padding.right - size / 2;
    final centerY = bounds.top + bounds.height / 2;
    final path = Path()
      ..moveTo(Point(centerX - size / 2, centerY - size / 4))
      ..lineTo(Point(centerX + size / 2, centerY - size / 4))
      ..lineTo(Point(centerX, centerY + size / 2))
      ..close();
    context.drawPath(path, Paint(resolvedColor));
  }

  @override
  void onUnmounted() {
    // The window is already gone by now, so the layer is kept at hand.
    final overlay = _overlay;
    _overlay = null;
    _isOpen = false;
    overlay?.removeClosedListener(_dropDownClosed);
    overlay?.close();
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    _selectionModel.removeSelectionChangedListener(_selectionChanged);
    _displayElement
      ?..attachToParent(null)
      ..mountTo(null)
      ..dispose();
    _displayElement = null;
    _popupList?.dispose();
    _popupList = null;
    super.onDisposed();
  }
}
