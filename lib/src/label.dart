import 'colors.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'geometry.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

final class Label extends TemplatedControl with TextRendering {
  Label({
    String text = '',
    double fontSize = 14,
    Color color = Colors.black,
    TextAlignment alignment = TextAlignment.start,
    Ellipsize ellipsize = Ellipsize.none,
  }) : _alignment = alignment,
       super(templateProperty: templateProperty) {
    setValue(textProperty, text);
    setValue(fontSizeProperty, fontSize);
    setValue(colorProperty, StateValue.constant(color));
    setValue(UIElement.ellipsizeProperty, ellipsize);
  }

  static const templateProperty = DuiProperty<Label, ControlTemplate<Label>?>(
    name: 'template',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  static const textProperty = DuiProperty<Label, String>(
    name: 'text',
    defaultValue: '',
    affectsMeasure: true,
    affectsPaint: true,
  );
  static const fontSizeProperty = DuiProperty<Label, double>(
    name: 'fontSize',
    defaultValue: 14,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of a label that rests.
  static const defaultColor = StateValue.constant(Colors.black);

  /// The color of the text of the label.
  ///
  /// The value holds the color of the text in every state of the label, so a
  /// theme can tell how the text looks under the pointer and under a pressed
  /// pointer.
  static const colorProperty = DuiProperty<Label, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  TextAlignment _alignment;

  String get text => getValue(textProperty);
  set text(String value) => setValue(textProperty, value);

  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The color of the text of the label.
  ///
  /// The value holds the color of the text in every state of the label. Set
  /// it to a [StateValue.constant] to give the text one color in every
  /// state.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text that fits the state of the label right now.
  Color get resolvedColor =>
      color.resolve(state) ?? defaultColor.resolve(state) ?? Colors.black;

  TextAlignment get alignment => _alignment;
  set alignment(TextAlignment value) {
    if (_alignment == value) return;
    _alignment = value;
    invalidateMeasure();
  }

  @override
  bool get isFocusable => false;

  /// The template of the label.
  ///
  /// The template owns the look of the label: it draws the text in its own
  /// way and reacts to the text, the size and the color of the label.
  @override
  ControlTemplate<Label>? get template =>
      super.template as ControlTemplate<Label>?;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.label;

  @override
  String get semanticsName => text;

  @override
  Size measureContentCore(Size availableSize) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: availableSize.width,
      alignment: alignment,
    );
    return Size(layout.width, layout.height);
  }

  @override
  void renderContentCore(DrawingContext context) {
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: bounds.width,
      alignment: alignment,
    );
    layout.draw(
      context,
      Point(bounds.left, bounds.top),
      paint: Paint(resolvedColor),
    );
  }

  @override
  void onMounted() {
    invalidateMeasure();
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    invalidateMeasure();
  }

  @override
  void onDisposed() => releaseTextLayout();
}
