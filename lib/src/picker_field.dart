import 'control_look.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'path.dart';
import 'popup.dart';
import 'properties.dart';
import 'scale.dart';
import 'state_value.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A field that shows a value and opens a popup to choose it.
///
/// The control is the base of the pickers of the toolkit: the field of a
/// date, the field of a time and the field of a color. The field shows the
/// chosen value, the press on it opens the popup of the choice, and the
/// Escape key closes the popup.
///
/// The value of the field belongs to the program: the control shows it and
/// the popup of the choice changes it, but the program may set it too.
abstract class PickerField extends Control
    with ControlLookMixin<PickerField>, TextRendering {
  PickerField({
    double fontSize = defaultFontSize,
    Color? color,
    Color? background,
    Color? borderColor,
    double? borderWidth,
    double? cornerRadius,
  }) {
    setValue(fontSizeProperty, fontSize);
    if (color != null) {
      setValue(colorProperty, StateValue.constant(color));
    }
    if (background != null) {
      setValue(backgroundProperty, StateValue.constant(background));
    }
    if (borderColor != null) {
      setValue(borderColorProperty, StateValue.constant(borderColor));
    }
    // A frame that the program did not name stays out of the local layer, so
    // the theme of the window can still give the field its own frame.
    if (borderWidth != null) setValue(borderWidthProperty, borderWidth);
    if (cornerRadius != null) setValue(cornerRadiusProperty, cornerRadius);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The size of the font of the value.
  static const double defaultFontSize = 14;

  /// The color of the text of the value.
  static const Color defaultColor = Color(0xFF1C2127);

  /// The fill of the field.
  static const Color defaultBackground = Color(0xFFFFFFFF);

  /// The color of the frame of the field.
  static const Color defaultBorderColor = Color(0x33111418);

  /// The width of the frame of the field.
  static const double defaultBorderWidth = 1;

  /// The radius of the corners of the field.
  static const double defaultCornerRadius = 4;

  /// The room around the value inside the field.
  static const EdgeInsets defaultPadding = EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 6,
  );

  /// The room the arrow of the field takes.
  static const double arrowWidth = 18;

  /// The size of the font of the value.
  static const fontSizeProperty = DuiProperty<PickerField, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of the value.
  static const colorProperty = DuiProperty<PickerField, StateValue<Color>>(
    name: 'color',
    defaultValue: StateValue.constant(defaultColor),
    affectsPaint: true,
  );

  /// The fill of the field.
  static const backgroundProperty = DuiProperty<PickerField, StateValue<Color>>(
    name: 'background',
    defaultValue: StateValue.constant(defaultBackground),
    affectsPaint: true,
  );

  /// The color of the frame of the field.
  static const borderColorProperty =
      DuiProperty<PickerField, StateValue<Color>>(
        name: 'borderColor',
        defaultValue: StateValue.constant(defaultBorderColor),
        affectsPaint: true,
      );

  /// The width of the frame of the field.
  static const borderWidthProperty = DuiProperty<PickerField, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the corners of the field.
  static const cornerRadiusProperty = DuiProperty<PickerField, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The room around the value inside the field.
  static const paddingProperty = DuiProperty<PickerField, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The look of the body of the field.
  static const lookProperty = DuiProperty<PickerField, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  /// The color of the fill of the popup of the choice.
  static const Color defaultPopupBackground = Color(0xFFFFFFFF);

  /// The color of the frame of the popup of the choice.
  static const Color defaultPopupBorderColor = Color(0x33111418);

  /// The width of the frame of the popup of the choice.
  static const double defaultPopupBorderWidth = 1;

  /// The color of the text of the popup of the choice.
  static const Color defaultPopupTextColor = Color(0xFF1C2127);

  /// The color of the text that stands back.
  static const Color defaultPopupMutedColor = Color(0xFFABB3BF);

  /// The color of the text of the chosen value.
  static const Color defaultPopupChosenColor = Color(0xFFFFFFFF);

  /// The fill of the chosen value.
  static const Color defaultPopupChosenBackground = Color(0xFF215DB0);

  /// The radius of the corners of the popup of the choice.
  static const double popupCornerRadius = 4;

  /// The fill of the popup of the choice.
  static const popupBackgroundProperty = DuiProperty<PickerField, Color>(
    name: 'popupBackground',
    defaultValue: defaultPopupBackground,
    affectsPaint: true,
  );

  /// The color of the frame of the popup of the choice.
  static const popupBorderColorProperty = DuiProperty<PickerField, Color>(
    name: 'popupBorderColor',
    defaultValue: defaultPopupBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the popup of the choice.
  static const popupBorderWidthProperty = DuiProperty<PickerField, double>(
    name: 'popupBorderWidth',
    defaultValue: defaultPopupBorderWidth,
    affectsPaint: true,
  );

  /// The color of the text of the popup of the choice.
  static const popupTextColorProperty = DuiProperty<PickerField, Color>(
    name: 'popupTextColor',
    defaultValue: defaultPopupTextColor,
    affectsPaint: true,
  );

  /// The color of the text that stands back.
  static const popupMutedColorProperty = DuiProperty<PickerField, Color>(
    name: 'popupMutedColor',
    defaultValue: defaultPopupMutedColor,
    affectsPaint: true,
  );

  /// The color of the text of the chosen value.
  static const popupChosenColorProperty = DuiProperty<PickerField, Color>(
    name: 'popupChosenColor',
    defaultValue: defaultPopupChosenColor,
    affectsPaint: true,
  );

  /// The fill of the chosen value.
  static const popupChosenBackgroundProperty = DuiProperty<PickerField, Color>(
    name: 'popupChosenBackground',
    defaultValue: defaultPopupChosenBackground,
    affectsPaint: true,
  );

  final _valueHandlers = <void Function(PickerField field)>[];

  UIElement? _pickerContent;
  PopupLayer? _overlay;
  bool _isOpen = false;

  @override
  DuiProperty<PickerField, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The text of the value that the field shows.
  String get valueText;

  /// The room at the start of the field that the value takes.
  ///
  /// A field that shows a swatch of its value before the text of it answers
  /// with the width of the swatch, and the text stands after it.
  double get leadingRoom => 0;

  /// Creates the content of the popup of the choice.
  ///
  /// The control creates the content once and opens it again and again, so
  /// the popup keeps the state of the choice between the openings.
  UIElement createPickerContent();

  /// Whether the popup of the choice is open.
  bool get isPickerOpen => _isOpen;

  /// The size of the font of the value.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) {
    if (fontSize == value) return;
    setValue(fontSizeProperty, value);
    invalidateMeasure();
  }

  /// The color of the text of the value.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text of the value that fits the state of the field.
  Color get resolvedColor => color.resolve(state) ?? defaultColor;

  /// The fill of the field.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The fill of the field that fits the state of it.
  Color get resolvedBackground =>
      background.resolve(state) ?? defaultBackground;

  /// The color of the frame of the field.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame of the field that fits the state of it.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ?? defaultBorderColor;

  /// The fill of the popup of the choice.
  Color get popupBackground => getValue(popupBackgroundProperty);
  set popupBackground(Color value) => setValue(popupBackgroundProperty, value);

  /// The color of the frame of the popup of the choice.
  Color get popupBorderColor => getValue(popupBorderColorProperty);
  set popupBorderColor(Color value) =>
      setValue(popupBorderColorProperty, value);

  /// The width of the frame of the popup of the choice.
  double get popupBorderWidth => getValue(popupBorderWidthProperty);
  set popupBorderWidth(double value) =>
      setValue(popupBorderWidthProperty, value);

  /// The color of the text of the popup of the choice.
  Color get popupTextColor => getValue(popupTextColorProperty);
  set popupTextColor(Color value) => setValue(popupTextColorProperty, value);

  /// The color of the text that stands back.
  Color get popupMutedColor => getValue(popupMutedColorProperty);
  set popupMutedColor(Color value) => setValue(popupMutedColorProperty, value);

  /// The color of the text of the chosen value.
  Color get popupChosenColor => getValue(popupChosenColorProperty);
  set popupChosenColor(Color value) =>
      setValue(popupChosenColorProperty, value);

  /// The fill of the chosen value.
  Color get popupChosenBackground => getValue(popupChosenBackgroundProperty);
  set popupChosenBackground(Color value) =>
      setValue(popupChosenBackgroundProperty, value);

  /// The width of the frame of the field.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) {
    if (borderWidth == value) return;
    setValue(borderWidthProperty, value);
    invalidateMeasure();
  }

  /// The radius of the corners of the field.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  /// The radius of the corners of the field that is concentric with the
  /// surface the field stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The room around the value inside the field.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) {
    if (padding == value) return;
    setValue(paddingProperty, value);
    invalidateMeasure();
  }

  @override
  EdgeInsets get contentInsets => padding;

  /// Adds a handler that runs when the value of the field changes.
  void addValueChangedHandler(void Function(PickerField field) handler) =>
      _valueHandlers.add(handler);

  /// Removes a handler that runs when the value of the field changes.
  void removeValueChangedHandler(void Function(PickerField field) handler) =>
      _valueHandlers.remove(handler);

  /// Tells the program that the value of the field changed.
  void raiseValueChanged() {
    for (final handler in List<void Function(PickerField field)>.of(
      _valueHandlers,
    )) {
      handler(this);
    }
    invalidatePaint();
  }

  /// Opens the popup of the choice.
  ///
  /// The popup opens under the field of the choice. The popup lives in the
  /// layer of popups of the window, so it stands above the content of the
  /// window and closes when a click falls outside of it.
  void openPicker() {
    if (_isOpen || !isEnabled) return;
    final overlay = window?.overlay;
    if (overlay == null) return;
    final content = _pickerContent ??= createPickerContent();
    _isOpen = true;
    _overlay = overlay;
    overlay.addClosedListener(_pickerClosed);
    overlay.open(content, ownerArea: bounds, placement: PopupPlacement.below);
    focus();
    invalidatePaint();
  }

  /// Closes the popup of the choice.
  void closePicker() {
    if (!_isOpen) return;
    _isOpen = false;
    final overlay = _overlay;
    _overlay = null;
    overlay?.removeClosedListener(_pickerClosed);
    overlay?.close();
    focus();
    invalidatePaint();
  }

  /// The popup of the choice was closed by the layer of popups itself.
  void _pickerClosed() {
    _isOpen = false;
    _overlay = null;
    invalidatePaint();
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (!_isPopupProperty(property)) return;
    // The panel of the popup takes the colors of the field, so it paints
    // itself again when they change.
    _pickerContent?.invalidatePaint();
  }

  /// Whether the property paints the popup of the choice.
  bool _isPopupProperty(DuiProperty<dynamic, dynamic> property) =>
      identical(property, popupBackgroundProperty) ||
      identical(property, popupBorderColorProperty) ||
      identical(property, popupBorderWidthProperty) ||
      identical(property, popupTextColorProperty) ||
      identical(property, popupMutedColorProperty) ||
      identical(property, popupChosenColorProperty) ||
      identical(property, popupChosenBackgroundProperty);

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    focus();
    if (_isOpen) {
      closePicker();
    } else {
      openPicker();
    }
    args.handled = true;
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled) return;
    if (args.key == 'escape') {
      if (!_isOpen) return;
      closePicker();
      args.handled = true;
      return;
    }
    if (args.key != 'space' && args.key != 'enter') return;
    if (_isOpen) {
      closePicker();
    } else {
      openPicker();
    }
    args.handled = true;
  }

  @override
  Size measureCore(Size availableSize) {
    final layout = textLayout(
      text: valueText,
      fontSize: fontSize,
      maxWidth: double.infinity,
    );
    final room = padding;
    final height = layout.height > 0 ? layout.height : fontSize * 1.4;
    return Size(
      room.horizontal + leadingRoom + layout.width + arrowWidth,
      room.vertical + height,
    );
  }

  @override
  void renderCore(DrawingContext context) {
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
    final layout = textLayout(
      text: valueText,
      fontSize: fontSize,
      maxWidth: double.infinity,
    );
    final leading = leadingRoom;
    final textLeft = bounds.left + padding.left;
    if (leading > 0) {
      renderLeading(
        context,
        Rect.fromLTWH(
          textLeft,
          bounds.top + (bounds.height - leading) / 2,
          leading,
          leading,
        ),
      );
    }
    if (layout.width > 0) {
      layout.draw(
        context,
        Point(textLeft + leading, bounds.top + padding.top),
        paint: Paint(resolvedColor),
      );
    }
    _drawArrow(context);
  }

  /// Draws the part of the value that stands before the text of it.
  ///
  /// The base class draws nothing there, and a field that shows a swatch of
  /// its value draws it.
  void renderLeading(DrawingContext context, Rect area) {}

  /// Draws the arrow of the field, the sign that opens the popup.
  void _drawArrow(DrawingContext context) {
    final center = Point(
      bounds.right - arrowWidth / 2,
      bounds.top + bounds.height / 2,
    );
    final half = 5.0;
    final path = Path()
      ..moveTo(Point(center.x - half, center.y - 2))
      ..lineTo(Point(center.x + half, center.y - 2))
      ..lineTo(Point(center.x, center.y + 3))
      ..close();
    context.drawPath(path, Paint(resolvedColor));
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();
}

/// The surface of the popup of a field of a choice.
///
/// The panel of the popup takes the colors of the field, so the arrow of the
/// popup looks like a part of it.
mixin PickerPopupSurface implements PopupSurface {
  /// The field that owns the panel.
  PickerField get owner;

  @override
  Color get surfaceColor => owner.popupBackground;

  @override
  Color get surfaceBorderColor => owner.popupBorderColor;

  @override
  double get surfaceBorderWidth => owner.popupBorderWidth;
}

/// Draws the surface of the popup of a field of a choice.
///
/// The surface is the fill and the frame of the panel of the popup. The panel
/// takes the colors of the field that owns it, so a theme paints the popup of
/// the choice with the rules of the field itself.
void drawPickerPopupSurface(
  DrawingContext context,
  Rect area,
  PickerField owner, {
  double radius = PickerField.popupCornerRadius,
}) {
  context.drawRoundedRect(area, radius, radius, Paint(owner.popupBackground));
  paintControlBorder(
    context,
    area,
    color: owner.popupBorderColor,
    width: owner.popupBorderWidth,
    radiusX: radius,
    radiusY: radius,
  );
}
