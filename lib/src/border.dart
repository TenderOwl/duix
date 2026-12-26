import 'colors.dart';
import 'content_control.dart';
import 'control_look.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'properties.dart';
import 'scale.dart';
import 'state_value.dart';

final class Border extends ContentControl with ControlLookMixin<Border> {
  Border({
    super.content,
    Color? color,
    EdgeInsets? padding,
    double? cornerRadius,
    Color? borderColor,
    double? borderWidth,
  }) : super(templateProperty: templateProperty) {
    // A value that the program did not name stays out of the local layer, so
    // the theme of the window can still give the frame its own fill and room.
    if (color != null) setValue(colorProperty, StateValue.constant(color));
    if (padding != null) setValue(paddingProperty, padding);
    if (cornerRadius != null) setValue(cornerRadiusProperty, cornerRadius);
    if (borderColor != null) {
      setValue(borderColorProperty, StateValue.constant(borderColor));
    }
    if (borderWidth != null) setValue(borderWidthProperty, borderWidth);
  }

  /// The look of the frame of the border.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty = DuiProperty<Border, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<Border, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  static const templateProperty = DuiProperty<Border, ControlTemplate<Border>?>(
    name: 'template',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The fill of the border.
  static const defaultColor = StateValue.constant(Colors.black);

  /// The radius of the corners of a border that rests.
  static const defaultCornerRadius = 0.0;

  /// The color of the line around a border that rests.
  static const defaultBorderColor = StateValue.constant(Color.transparent);

  /// The width of the line around a border that rests.
  static const defaultBorderWidth = 0.0;

  /// The fill of the border.
  ///
  /// The value holds the fill in every state of the border, so a theme can
  /// tell how the frame looks under the pointer and under a pressed pointer.
  static const colorProperty = DuiProperty<Border, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  /// The radius of the corners of the border.
  ///
  /// The corners of the frame are square without a radius, and a theme gives
  /// the frame the rounded corners of its own style.
  static const cornerRadiusProperty = DuiProperty<Border, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The color of the line around the border.
  ///
  /// The value holds the color of the line in every state of the border, so a
  /// theme can tell how the frame of the frame looks under the pointer.
  static const borderColorProperty = DuiProperty<Border, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the line around the border.
  ///
  /// The line around the frame is not seen without a width, and a theme gives
  /// the frame the outline of its own style.
  static const borderWidthProperty = DuiProperty<Border, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsPaint: true,
  );
  static const paddingProperty = DuiProperty<Border, EdgeInsets>(
    name: 'padding',
    defaultValue: EdgeInsets.zero,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The fill of the border.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The fill that fits the state of the border right now.
  Color get resolvedColor =>
      color.resolve(state) ?? defaultColor.resolve(state) ?? Colors.black;

  /// The radius of the corners of the frame.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the frame that is concentric with the
  /// surface the border stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  @override
  EdgeInsets get contentInsets => padding;

  /// The color of the line around the frame.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The width of the line around the frame.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The color of the line that fits the state of the border right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      Color.transparent;

  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  @override
  bool get isFocusable => false;

  /// The template of the border.
  ///
  /// The template owns the look of the border: it draws the frame and presents
  /// the content of the border through a [ContentPresenter].
  @override
  ControlTemplate<Border>? get template =>
      super.template as ControlTemplate<Border>?;

  @override
  Size measureContentCore(Size availableSize) {
    final inner = Size(
      (availableSize.width - padding.horizontal).clamp(0, double.infinity),
      (availableSize.height - padding.vertical).clamp(0, double.infinity),
    );
    return padding.inflateSize(super.measureContentCore(inner));
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    content?.arrange(finalRect.deflate(padding));
  }

  @override
  void renderContentCore(DrawingContext context) {
    final radius = resolvedCornerRadius;
    paintControlFrame(
      context,
      bounds,
      resolvedLook,
      resolvedColor,
      borderColor: resolvedBorderColor,
      borderWidth: borderWidth,
      radiusX: radius,
      radiusY: radius,
    );
    super.renderContentCore(context);
  }
}
