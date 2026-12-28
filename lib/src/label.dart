import 'colors.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'geometry.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

final class Label extends TemplatedControl with TextRendering {
  Label({
    String text = '',
    double fontSize = 14,
    int fontWeight = TextLayoutOptions.normalFontWeight,
    String? fontFamily,
    Color color = Colors.black,
    TextAlignment alignment = TextAlignment.start,
    Ellipsize ellipsize = Ellipsize.none,
  }) : _alignment = alignment,
       super(templateProperty: templateProperty) {
    setValue(textProperty, text);
    setValue(fontSizeProperty, fontSize);
    setValue(fontWeightProperty, fontWeight);
    setValue(fontFamilyProperty, fontFamily);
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

  /// The weight of the font of the text of the label.
  ///
  /// The weight is the thickness of the strokes of the font, from 100 to 900:
  /// 400 is the weight of a text that rests, 500 the weight of a text that
  /// stands out a little and 700 the weight of a bold text. A font that has no
  /// face of the given weight takes the closest one it has.
  static const fontWeightProperty = DuiProperty<Label, int>(
    name: 'fontWeight',
    defaultValue: TextLayoutOptions.normalFontWeight,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The family of the font of the text of the label.
  ///
  /// The family names the font of the text, and the system falls back to the
  /// font of its own when it has no font of that family. A family of a
  /// monospaced font gives the digits of a text the same width, so a text
  /// that changes its numbers does not jump.
  static const fontFamilyProperty = DuiProperty<Label, String?>(
    name: 'fontFamily',
    defaultValue: null,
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

  /// The weight of the font of the text of the label.
  int get fontWeight => getValue(fontWeightProperty);
  set fontWeight(int value) => setValue(fontWeightProperty, value);

  /// The family of the font of the text of the label.
  String? get fontFamily => getValue(fontFamilyProperty);
  set fontFamily(String? value) => setValue(fontFamilyProperty, value);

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
      fontWeight: fontWeight,
      fontFamily: fontFamily,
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
      fontWeight: fontWeight,
      fontFamily: fontFamily,
      maxWidth: bounds.width,
      alignment: alignment,
    );
    // The text of a label never leaves the label: the text that does not fit
    // is cut by the edge of it.
    drawTextInside(
      context,
      layout,
      position: Point(bounds.left, bounds.top),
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
