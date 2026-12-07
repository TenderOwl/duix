import 'control_template.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';

/// A control that draws a line between two parts of a layout.
///
/// The separator owns a line that spans the control along its direction. The
/// line is thin by default, so the separator takes almost no room in a
/// layout and only tells the parts of the layout apart.
///
/// The template owns the look of the control: it draws the line in its own
/// way and reacts to the direction and the color of the separator.
final class Separator extends TemplatedControl {
  Separator({
    Orientation orientation = Orientation.horizontal,
    double thickness = defaultThickness,
    Color color = defaultColor,
  }) : super(templateProperty: templateProperty) {
    setValue(orientationProperty, orientation);
    setValue(thicknessProperty, thickness);
    setValue(colorProperty, StateValue.constant(color));
  }

  /// The thickness of the line of a separator.
  static const double defaultThickness = 1;

  /// The color of the line of a separator.
  static const Color defaultColor = Color(0xFFBDBDBD);

  /// The color of the line of a separator in every state.
  static const defaultStateColor = StateValue.constant(defaultColor);

  static const templateProperty =
      DuiProperty<Separator, ControlTemplate<Separator>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The direction of the line of the separator.
  static const orientationProperty = DuiProperty<Separator, Orientation>(
    name: 'orientation',
    defaultValue: Orientation.horizontal,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The thickness of the line of the separator.
  static const thicknessProperty = DuiProperty<Separator, double>(
    name: 'thickness',
    defaultValue: defaultThickness,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the line of the separator.
  ///
  /// The value holds the color of the line in every state of the separator.
  static const colorProperty = DuiProperty<Separator, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultStateColor,
    affectsPaint: true,
  );

  /// The template of the separator.
  ///
  /// The template owns the look of the control: it draws the line and reacts
  /// to the direction and the color of the separator.
  @override
  ControlTemplate<Separator>? get template =>
      super.template as ControlTemplate<Separator>?;

  /// The direction of the line of the separator.
  Orientation get orientation => getValue<Orientation>(orientationProperty);
  set orientation(Orientation value) => setValue(orientationProperty, value);

  /// The thickness of the line of the separator.
  double get thickness => getValue<double>(thicknessProperty);
  set thickness(double value) => setValue(thicknessProperty, value);

  /// The color of the line of the separator.
  ///
  /// The value holds the color of the line in every state of the separator.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the line that fits the state of the separator right now.
  Color get resolvedColor =>
      color.resolve(state) ?? defaultStateColor.resolve(state) ?? defaultColor;

  /// The start of the line of the separator.
  Point get lineStart {
    if (orientation == Orientation.vertical) {
      return Point(bounds.left + bounds.width / 2, bounds.top);
    }
    return Point(bounds.left, bounds.top + bounds.height / 2);
  }

  /// The end of the line of the separator.
  Point get lineEnd {
    if (orientation == Orientation.vertical) {
      return Point(bounds.left + bounds.width / 2, bounds.bottom);
    }
    return Point(bounds.right, bounds.top + bounds.height / 2);
  }

  @override
  bool get isFocusable => false;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.separator;

  @override
  Size measureContentCore(Size availableSize) {
    final thickness = this.thickness;
    if (orientation == Orientation.vertical) {
      final length = availableSize.height.isFinite
          ? availableSize.height
          : thickness;
      return Size(thickness, length);
    }
    final length = availableSize.width.isFinite
        ? availableSize.width
        : thickness;
    return Size(length, thickness);
  }

  @override
  void renderContentCore(DrawingContext context) {
    context.drawLine(
      lineStart,
      lineEnd,
      Paint(resolvedColor, strokeWidth: thickness),
    );
  }
}
