import 'control_look.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'properties.dart';
import 'scale.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A small mark that tells how much of something there is.
///
/// The badge holds a short text, a count of unread messages for example. It
/// paints a round body with the text in the middle of it, so the program
/// puts it over the corner of the control it belongs to.
final class Badge extends Control with ControlLookMixin<Badge>, TextRendering {
  Badge({String text = ''}) {
    setValue(textProperty, text);
  }

  /// The text of a badge that says nothing.
  static const defaultText = '';

  /// The size of the font of the text of a badge.
  static const defaultFontSize = 11.0;

  /// The fill of a badge.
  static const defaultBackground = Color(0xFFE5484D);

  /// The color of the text of a badge.
  static const defaultColor = Color(0xFFFFFFFF);

  /// The room around the text of a badge.
  static const defaultPadding = EdgeInsets.symmetric(
    horizontal: 6,
    vertical: 2,
  );

  /// The radius of the corners of a badge.
  static const defaultCornerRadius = 9.0;

  /// The least size of a badge.
  static const defaultMinSize = 18.0;

  /// The text of the badge.
  static const textProperty = DuiProperty<Badge, String>(
    name: 'text',
    defaultValue: defaultText,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the text of the badge.
  static const fontSizeProperty = DuiProperty<Badge, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The fill of the badge.
  static const backgroundProperty = DuiProperty<Badge, StateValue<Color>>(
    name: 'background',
    defaultValue: StateValue.constant(defaultBackground),
    affectsPaint: true,
  );

  /// The color of the text of the badge.
  static const colorProperty = DuiProperty<Badge, StateValue<Color>>(
    name: 'color',
    defaultValue: StateValue.constant(defaultColor),
    affectsPaint: true,
  );

  /// The room around the text of the badge.
  static const paddingProperty = DuiProperty<Badge, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The radius of the corners of the badge.
  static const cornerRadiusProperty = DuiProperty<Badge, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The least size of the badge.
  static const minSizeProperty = DuiProperty<Badge, double>(
    name: 'minSize',
    defaultValue: defaultMinSize,
    affectsMeasure: true,
  );

  /// The look of the body of the badge.
  static const lookProperty = DuiProperty<Badge, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<Badge, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The text of the badge.
  String get text => getValue(textProperty);
  set text(String value) {
    if (text == value) return;
    setValue(textProperty, value);
    invalidateMeasure();
  }

  /// The size of the font of the text of the badge.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) {
    if (fontSize == value) return;
    setValue(fontSizeProperty, value);
    invalidateMeasure();
  }

  /// The fill of the badge.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The fill of the badge that fits the state of it right now.
  Color get resolvedBackground =>
      background.resolve(state) ?? defaultBackground;

  /// The color of the text of the badge.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text that fits the state of the badge right now.
  Color get resolvedColor => color.resolve(state) ?? defaultColor;

  /// The room around the text of the badge.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  /// The radius of the corners of the badge.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  /// The radius of the corners of the badge that is concentric with the
  /// surface the badge stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  @override
  EdgeInsets get contentInsets => padding;

  /// The least size of the badge.
  double get minSize => getValue(minSizeProperty);
  set minSize(double value) {
    if (minSize == value) return;
    setValue(minSizeProperty, value);
    invalidateMeasure();
  }

  @override
  bool get isFocusable => false;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.label;

  @override
  String get semanticsName => text;

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();

  @override
  Size measureCore(Size availableSize) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: double.infinity,
    );
    final width = layout.width + padding.horizontal;
    final height = layout.height + padding.vertical;
    final least = minSize;
    return Size(width < least ? least : width, height < least ? least : height);
  }

  @override
  void renderCore(DrawingContext context) {
    final radius = resolvedCornerRadius;
    paintControlBody(
      context,
      bounds,
      resolvedLook,
      resolvedBackground,
      radiusX: radius,
      radiusY: radius,
    );
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: double.infinity,
    );
    if (layout.width <= 0) return;
    drawTextInside(
      context,
      layout,
      position: Point(
        bounds.left + (bounds.width - layout.width) / 2,
        opticalTextTop(bounds, layout, fontSize),
      ),
      paint: Paint(resolvedColor),
    );
  }
}

/// A small tag with a text.
///
/// The chip holds a text and, at its end, a sign that takes the chip away: a
/// tag of a filter for example. The sign works like a button, so the program
/// hears about the press of it.
final class Chip extends Control with ControlLookMixin<Chip>, TextRendering {
  Chip({
    String text = '',
    bool removable = false,
    void Function(Chip chip)? onClose,
  }) {
    setValue(textProperty, text);
    setValue(removableProperty, removable);
    if (onClose != null) addCloseHandler(onClose);
    addHandler(UIElement.pointerDown, _pointerDown);
  }

  /// The text of a chip that says nothing.
  static const defaultText = '';

  /// The size of the font of the text of a chip.
  static const defaultFontSize = 13.0;

  /// The fill of a chip.
  static const defaultBackground = Color(0xFFEFF0F4);

  /// The color of the text of a chip.
  static const defaultColor = Color(0xFF2B2B2E);

  /// The color of the frame of a chip.
  static const defaultBorderColor = Color(0xFFD8DAE0);

  /// The width of the frame of a chip.
  static const defaultBorderWidth = 1.0;

  /// The room around the text of a chip.
  static const defaultPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 6,
  );

  /// The radius of the corners of a chip.
  static const defaultCornerRadius = 16.0;

  /// The sign that takes a chip away.
  static const String closeGlyph = '×';

  /// The room between the text of a chip and its sign.
  static const double closeGap = 4;

  /// The text of the chip.
  static const textProperty = DuiProperty<Chip, String>(
    name: 'text',
    defaultValue: defaultText,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the text of the chip.
  static const fontSizeProperty = DuiProperty<Chip, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The fill of the chip.
  static const backgroundProperty = DuiProperty<Chip, StateValue<Color>>(
    name: 'background',
    defaultValue: StateValue.constant(defaultBackground),
    affectsPaint: true,
  );

  /// The color of the text of the chip.
  static const colorProperty = DuiProperty<Chip, StateValue<Color>>(
    name: 'color',
    defaultValue: StateValue.constant(defaultColor),
    affectsPaint: true,
  );

  /// The color of the frame of the chip.
  static const borderColorProperty = DuiProperty<Chip, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: StateValue.constant(defaultBorderColor),
    affectsPaint: true,
  );

  /// The width of the frame of the chip.
  static const borderWidthProperty = DuiProperty<Chip, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room around the text of the chip.
  static const paddingProperty = DuiProperty<Chip, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The radius of the corners of the chip.
  static const cornerRadiusProperty = DuiProperty<Chip, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// Whether the chip shows the sign that takes it away.
  static const removableProperty = DuiProperty<Chip, bool>(
    name: 'removable',
    defaultValue: false,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The look of the body of the chip.
  static const lookProperty = DuiProperty<Chip, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  final _closeHandlers = <void Function(Chip chip)>[];

  @override
  DuiProperty<Chip, StateValue<ControlLook>> get lookPropertyOf => lookProperty;

  /// The text of the chip.
  String get text => getValue(textProperty);
  set text(String value) {
    if (text == value) return;
    setValue(textProperty, value);
    invalidateMeasure();
  }

  /// The size of the font of the text of the chip.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) {
    if (fontSize == value) return;
    setValue(fontSizeProperty, value);
    invalidateMeasure();
  }

  /// The fill of the chip.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The fill of the chip that fits the state of it right now.
  Color get resolvedBackground =>
      background.resolve(state) ?? defaultBackground;

  /// The color of the text of the chip.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text that fits the state of the chip right now.
  Color get resolvedColor => color.resolve(state) ?? defaultColor;

  /// The color of the frame of the chip.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame that fits the state of the chip right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ?? defaultBorderColor;

  /// The width of the frame of the chip.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The room around the text of the chip.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  /// The radius of the corners of the chip.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  /// The radius of the corners of the chip that is concentric with the
  /// surface the chip stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  @override
  EdgeInsets get contentInsets => padding;

  /// Whether the chip shows the sign that takes it away.
  bool get removable => getValue(removableProperty);
  set removable(bool value) {
    if (removable == value) return;
    setValue(removableProperty, value);
    invalidateMeasure();
  }

  /// Adds a handler that runs when the sign of the chip is pressed.
  void addCloseHandler(void Function(Chip chip) handler) =>
      _closeHandlers.add(handler);

  /// Removes a handler that runs when the sign of the chip is pressed.
  void removeCloseHandler(void Function(Chip chip) handler) =>
      _closeHandlers.remove(handler);

  @override
  bool get isFocusable => false;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.label;

  @override
  String get semanticsName => text;

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();

  /// The area the sign of the chip takes.
  Rect get closeBounds {
    if (!removable) return Rect.zero;
    final sign = _signLayout();
    if (sign.width <= 0) return Rect.zero;
    return Rect.fromLTWH(
      bounds.right - padding.right - sign.width,
      bounds.top + (bounds.height - sign.height) / 2,
      sign.width,
      sign.height,
    );
  }

  @override
  Size measureCore(Size availableSize) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: double.infinity,
    );
    final sign = removable ? _signLayout() : null;
    final signWidth = sign?.width ?? 0;
    final signHeight = sign?.height ?? 0;
    final signRoom = signWidth > 0 ? closeGap + signWidth : 0;
    return Size(
      padding.horizontal + layout.width + signRoom,
      padding.vertical +
          (layout.height > signHeight ? layout.height : signHeight),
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
      text: text,
      fontSize: fontSize,
      maxWidth: double.infinity,
    );
    if (layout.width > 0) {
      drawTextInside(
        context,
        layout,
        position: Point(
          bounds.left + padding.left,
          bounds.top + (bounds.height - layout.height) / 2,
        ),
        paint: Paint(resolvedColor),
      );
    }
    if (!removable) return;
    final sign = _signLayout();
    if (sign.width <= 0) return;
    final area = closeBounds;
    sign.draw(context, Point(area.left, area.top), paint: Paint(resolvedColor));
  }

  /// The layout of the sign of the chip.
  TextLayout _signLayout() => namedTextLayout(
    name: 'close',
    text: closeGlyph,
    fontSize: fontSize,
    maxWidth: double.infinity,
  );

  /// The pointer pressed the sign of the chip.
  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!removable) return;
    if (!isEnabled) return;
    final area = closeBounds;
    if (area.width <= 0) return;
    if (!area.contains(args.position)) return;
    for (final handler in List<void Function(Chip chip)>.of(_closeHandlers)) {
      handler(this);
    }
    args.handled = true;
  }
}
