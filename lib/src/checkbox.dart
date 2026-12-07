import 'checkable.dart';
import 'control_look.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'focus_decoration.dart';
import 'geometry.dart';
import 'path.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';

/// A control with two states: checked and unchecked.
///
/// The control draws a box with a check mark and the text of the label next
/// to it. The state is a property, so it can be bound: a two-way binding
/// keeps the value of the control and the value of the model equal.
///
/// The template owns the look of the control: it draws the box and the check
/// mark in its own way and reacts to the state of the control.
final class CheckBox extends CheckableControl with ControlLookMixin<CheckBox> {
  CheckBox({
    super.isChecked,
    super.text,
    super.fontSize,
    super.color,
    super.onChanged,
    double? boxRadius,
    double? boxBorderWidth,
  }) : super(
          templateProperty: templateProperty,
          isCheckedProperty: isCheckedProperty,
          textProperty: textProperty,
          fontSizeProperty: fontSizeProperty,
          colorProperty: colorProperty,
        ) {
    if (boxRadius != null) setValue(boxRadiusProperty, boxRadius);
    if (boxBorderWidth != null) {
      setValue(boxBorderWidthProperty, boxBorderWidth);
    }
  }

  /// The look of the box of the check box.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty =
      DuiProperty<CheckBox, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<CheckBox, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  static const templateProperty =
      DuiProperty<CheckBox, ControlTemplate<CheckBox>?>(
    name: 'template',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The state of the box.
  static const isCheckedProperty = DuiProperty<CheckBox, bool>(
    name: 'isChecked',
    defaultValue: false,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The text of the label next to the box.
  static const textProperty = DuiProperty<CheckBox, String>(
    name: 'text',
    defaultValue: '',
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the label.
  static const fontSizeProperty = DuiProperty<CheckBox, double>(
    name: 'fontSize',
    defaultValue: 14,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of the label.
  static const colorProperty = DuiProperty<CheckBox, StateValue<Color>>(
    name: 'color',
    defaultValue: CheckableControl.defaultColor,
    affectsPaint: true,
  );

  /// The radius of the corners of the box that rests.
  static const double defaultBoxRadius = 3;

  /// The width of the line around the box that rests.
  static const double defaultBoxBorderWidth = 1;

  /// The fill of the box.
  static const defaultBoxFillColor = StateValue.constant(Color(0xFFFFFFFF));

  /// The border of the box.
  static const defaultBoxBorderColor = StateValue<Color>(
    normal: Color(0xFF8A8A8A),
    disabled: CheckableControl.disabledColor,
  );

  /// The check mark inside the box.
  static const defaultCheckMarkColor = StateValue<Color>(
    normal: Color(0xFF3584E4),
    disabled: CheckableControl.disabledColor,
  );

  /// The fill of the box of the check box.
  static const boxFillColorProperty = DuiProperty<CheckBox, StateValue<Color>>(
    name: 'boxFillColor',
    defaultValue: defaultBoxFillColor,
    affectsPaint: true,
  );

  /// The border of the box of the check box.
  static const boxBorderColorProperty =
      DuiProperty<CheckBox, StateValue<Color>>(
    name: 'boxBorderColor',
    defaultValue: defaultBoxBorderColor,
    affectsPaint: true,
  );

  /// The check mark of the check box.
  static const checkMarkColorProperty =
      DuiProperty<CheckBox, StateValue<Color>>(
    name: 'checkMarkColor',
    defaultValue: defaultCheckMarkColor,
    affectsPaint: true,
  );

  /// The radius of the corners of the box.
  ///
  /// The corners of the box are rounded a little, and a theme gives the box
  /// the corners of its own style.
  static const boxRadiusProperty = DuiProperty<CheckBox, double>(
    name: 'boxRadius',
    defaultValue: defaultBoxRadius,
    affectsPaint: true,
  );

  /// The width of the line around the box.
  ///
  /// The line around the box is a hairline, and a theme gives the box the
  /// frame of its own style.
  static const boxBorderWidthProperty = DuiProperty<CheckBox, double>(
    name: 'boxBorderWidth',
    defaultValue: defaultBoxBorderWidth,
    affectsPaint: true,
  );

  /// The template of the check box.
  ///
  /// The template owns the look of the control: it draws the box and the
  /// check mark and reacts to the state of the control.
  @override
  ControlTemplate<CheckBox>? get template =>
      super.template as ControlTemplate<CheckBox>?;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.checkBox;

  /// The fill of the box.
  StateValue<Color> get boxFillColor => getValue(boxFillColorProperty);
  set boxFillColor(StateValue<Color> value) =>
      setValue(boxFillColorProperty, value);

  /// The border of the box.
  StateValue<Color> get boxBorderColor => getValue(boxBorderColorProperty);
  set boxBorderColor(StateValue<Color> value) =>
      setValue(boxBorderColorProperty, value);

  /// The check mark inside the box.
  StateValue<Color> get checkMarkColor => getValue(checkMarkColorProperty);
  set checkMarkColor(StateValue<Color> value) =>
      setValue(checkMarkColorProperty, value);

  /// The fill of the box that fits the state of the control right now.
  Color get resolvedBoxFillColor =>
      boxFillColor.resolve(state) ??
      defaultBoxFillColor.resolve(state) ??
      const Color(0xFFFFFFFF);

  /// The border of the box that fits the state of the control right now.
  Color get resolvedBoxBorderColor =>
      boxBorderColor.resolve(state) ??
      defaultBoxBorderColor.resolve(state) ??
      const Color(0xFF8A8A8A);

  /// The check mark that fits the state of the control right now.
  Color get resolvedCheckMarkColor =>
      checkMarkColor.resolve(state) ??
      defaultCheckMarkColor.resolve(state) ??
      const Color(0xFF3584E4);

  /// The radius of the corners of the box.
  double get boxRadius => getValue(boxRadiusProperty);
  set boxRadius(double value) => setValue(boxRadiusProperty, value);

  /// The ring of the focus follows the rounded corners of the box.
  @override
  FocusRingShape get defaultFocusRingShape => FocusRingShape.rounded;

  @override
  double get focusRingRadius => boxRadius;

  /// The width of the line around the box.
  double get boxBorderWidth => getValue(boxBorderWidthProperty);
  set boxBorderWidth(double value) => setValue(boxBorderWidthProperty, value);

  @override
  void renderMark(DrawingContext context, Rect rect) {
    final radius = boxRadius;
    paintControlBody(
      context,
      rect,
      resolvedLook,
      resolvedBoxFillColor,
      radiusX: radius,
      radiusY: radius,
    );
    context.drawRoundedRect(
      rect,
      radius,
      radius,
      Paint(
        resolvedBoxBorderColor,
        strokeWidth: boxBorderWidth,
      ),
    );
    if (!isChecked) return;
    context.drawPath(
      _checkMark(rect),
      Paint(resolvedCheckMarkColor, strokeWidth: 2),
    );
  }

  /// The path of the check mark inside the box.
  Path _checkMark(Rect box) {
    return Path()
      ..moveTo(
        Point(box.left + box.width * 0.24, box.top + box.height * 0.52),
      )
      ..lineTo(
        Point(box.left + box.width * 0.44, box.top + box.height * 0.72),
      )
      ..lineTo(
        Point(box.left + box.width * 0.78, box.top + box.height * 0.28),
      );
  }
}
