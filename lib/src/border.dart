import 'colors.dart';
import 'content_control.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'properties.dart';
import 'state_value.dart';

final class Border extends ContentControl {
  Border({
    super.content,
    Color color = Colors.black,
    EdgeInsets padding = EdgeInsets.zero,
  }) : super(templateProperty: templateProperty) {
    setValue(colorProperty, StateValue.constant(color));
    setValue(paddingProperty, padding);
  }

  static const templateProperty = DuiProperty<Border, ControlTemplate<Border>?>(
    name: 'template',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The fill of the border.
  static const defaultColor = StateValue.constant(Colors.black);

  /// The fill of the border.
  ///
  /// The value holds the fill in every state of the border, so a theme can
  /// tell how the frame looks under the pointer and under a pressed pointer.
  static const colorProperty = DuiProperty<Border, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );
  static const paddingProperty = DuiProperty<Border, EdgeInsets>(
    name: 'padding',
    defaultValue: EdgeInsets.zero,
    affectsMeasure: true,
  );

  /// The fill of the border.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The fill that fits the state of the border right now.
  Color get resolvedColor =>
      color.resolve(state) ?? defaultColor.resolve(state) ?? Colors.black;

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
    context.drawRect(bounds, Paint(resolvedColor));
    super.renderContentCore(context);
  }
}
