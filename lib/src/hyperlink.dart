import 'control_template.dart';
import 'cursor.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A text that works as a link.
///
/// The link shows a text, underlines it and reacts to a click, to the pointer
/// and to the keyboard. The color of the text is a property that holds the
/// color of every state of the control, so a theme paints the link with the
/// accent color of its own and tells how the link looks under the pointer.
///
/// The link takes the keyboard focus and is activated with Space or Enter, the
/// way a button is.
final class Hyperlink extends TemplatedControl with TextRendering {
  Hyperlink({
    String text = '',
    double fontSize = 14,
    Color color = defaultColor,
    bool isUnderlined = true,
    void Function()? onClick,
  }) : super(templateProperty: templateProperty) {
    // The pointer stands over a link as the hand, so the shape reaches the
    // text of the link too.
    cursor = Cursor.pointer;
    setValue(textProperty, text);
    setValue(fontSizeProperty, fontSize);
    setValue(colorProperty, StateValue.constant(color));
    setValue(isUnderlinedProperty, isUnderlined);
    if (onClick != null) addClickHandler(onClick);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The color of the text of a link that rests.
  static const Color defaultColor = Color(0xFF0563C1);

  /// The color of the text of the link in every state.
  static const StateValue<Color> defaultStateColor = StateValue.constant(
    defaultColor,
  );

  static const templateProperty =
      DuiProperty<Hyperlink, ControlTemplate<Hyperlink>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The text of the link.
  static const textProperty = DuiProperty<Hyperlink, String>(
    name: 'text',
    defaultValue: '',
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the text of the link.
  static const fontSizeProperty = DuiProperty<Hyperlink, double>(
    name: 'fontSize',
    defaultValue: 14,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of the link.
  ///
  /// The value holds the color of the text in every state of the link, so a
  /// theme can tell how the link looks under the pointer and under a pressed
  /// pointer.
  static const colorProperty = DuiProperty<Hyperlink, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultStateColor,
    affectsPaint: true,
  );

  /// Whether the text of the link is underlined.
  ///
  /// The link is underlined by default, because an underlined text reads as a
  /// link even without the pointer over it.
  static const isUnderlinedProperty = DuiProperty<Hyperlink, bool>(
    name: 'isUnderlined',
    defaultValue: true,
    affectsPaint: true,
  );

  final _clickHandlers = <void Function()>[];

  /// The text of the link.
  String get text => getValue(textProperty);
  set text(String value) => setValue(textProperty, value);

  /// The size of the font of the text of the link.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The color of the text of the link.
  ///
  /// The value holds the color of the text in every state of the link.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text that fits the state of the link right now.
  Color get resolvedColor =>
      color.resolve(state) ?? defaultStateColor.resolve(state) ?? defaultColor;

  /// Whether the text of the link is underlined.
  bool get isUnderlined => getValue(isUnderlinedProperty);
  set isUnderlined(bool value) => setValue(isUnderlinedProperty, value);

  /// The template of the link.
  ///
  /// The template owns the look of the link: it draws the text and reacts to
  /// the state of the control.
  @override
  ControlTemplate<Hyperlink>? get template =>
      super.template as ControlTemplate<Hyperlink>?;

  /// Adds a handler that runs when the link is activated.
  void addClickHandler(void Function() handler) => _clickHandlers.add(handler);

  /// Removes a handler that runs when the link is activated.
  void removeClickHandler(void Function() handler) =>
      _clickHandlers.remove(handler);

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    focus();
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled ||
        args.primaryShortcutPressed ||
        (args.key != 'space' && args.key != 'enter')) {
      return;
    }
    _activate();
    args.handled = true;
  }

  void _activate() {
    for (final handler in List<void Function()>.of(_clickHandlers)) {
      handler();
    }
  }

  @override
  bool get handlesPointerPress => true;

  @override
  void onReleased(PointerEventArgs args) {
    _activate();
    args.handled = true;
  }

  @override
  SemanticsRole get semanticsRole => SemanticsRole.link;

  @override
  String get semanticsName => text;

  @override
  Size measureContentCore(Size availableSize) {
    final layout = _layoutFor(availableSize.width);
    return Size(layout.width, layout.height);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final layout = _layoutFor(bounds.width);
    final color = resolvedColor;
    drawTextInside(
      context,
      layout,
      position: Point(bounds.left, bounds.top),
      paint: Paint(color),
    );
    if (!isUnderlined) return;
    // The line stands a little below the baseline of the text, the way a
    // underline of a text stands.
    final y = bounds.top + layout.baseline + 1;
    context.drawLine(
      Point(bounds.left, y),
      Point(bounds.left + layout.width, y),
      Paint(color, strokeWidth: 1),
    );
  }

  TextLayout _layoutFor(double maxWidth) =>
      textLayout(text: text, fontSize: fontSize, maxWidth: maxWidth);
}
