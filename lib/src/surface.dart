import 'colors.dart';
import 'content_control.dart';
import 'control_look.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'properties.dart';
import 'scale.dart';
import 'state_value.dart';

/// A plain surface under the content of a program.
///
/// The surface paints a round body with a fill and, at its edge, a frame. It
/// is the simplest container that a theme can paint: the program asks for a
/// surface and the theme gives it the color of its own style.
///
/// The surface is the base of the [Card]: the card is a surface that stands
/// above the content and casts a shadow on it.
class Surface extends ContentControl with ControlLookMixin<Surface> {
  Surface({super.content}) : super(templateProperty: templateProperty);

  /// The fill of a surface that rests.
  static const defaultBackground = StateValue.constant(Color(0xFFFFFFFF));

  /// The room around the content of a surface.
  static const defaultPadding = EdgeInsets.all(12);

  /// The radius of the corners of a surface that rests.
  static const defaultCornerRadius = 12.0;

  /// The smoothing of the corners of a surface that rests.
  static const defaultCornerSmoothing = 0.0;

  /// The color of the frame of a surface that rests.
  static const defaultBorderColor = StateValue.constant(Color(0x1F000000));

  /// The width of the frame of a surface that rests.
  static const defaultBorderWidth = 1.0;

  /// The look of the body of a surface.
  static const defaultLook = StateValue.constant(ControlLook());

  /// The look of the body of the surface.
  static const lookProperty = DuiProperty<Surface, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: defaultLook,
    affectsPaint: true,
  );

  /// The template of the surface.
  static const templateProperty =
      DuiProperty<Surface, ControlTemplate<Surface>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The fill of the surface.
  static const backgroundProperty = DuiProperty<Surface, StateValue<Color>>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The radius of the corners of the surface.
  static const cornerRadiusProperty = DuiProperty<Surface, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The smoothing of the corners of the surface.
  ///
  /// A corner with a radius is a quarter of a circle, and the bend of the
  /// curve jumps at the place where the curve meets the side of the surface.
  /// A bigger smoothing makes the corner a curve that goes on without a break
  /// in its bend, the way the squircle of Figma does it, so a surface of a
  /// large radius looks softer.
  ///
  /// The value is a number from zero to one: zero keeps the quarter of a
  /// circle, and one makes the corner a curve that is made of curves alone.
  static const cornerSmoothingProperty = DuiProperty<Surface, double>(
    name: 'cornerSmoothing',
    defaultValue: defaultCornerSmoothing,
    affectsPaint: true,
  );

  /// The color of the frame of the surface.
  static const borderColorProperty = DuiProperty<Surface, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the surface.
  static const borderWidthProperty = DuiProperty<Surface, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room around the content of the surface.
  static const paddingProperty = DuiProperty<Surface, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  @override
  DuiProperty<Surface, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The fill of the surface.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The fill of the surface that fits the state of it right now.
  Color get resolvedBackground =>
      background.resolve(state) ??
      defaultBackground.resolve(state) ??
      Colors.white;

  /// The radius of the corners of the surface.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the surface that is concentric with the
  /// surface it stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The smoothing of the corners of the surface.
  double get cornerSmoothing => getValue(cornerSmoothingProperty);
  set cornerSmoothing(double value) => setValue(cornerSmoothingProperty, value);

  /// The smoothing of the corners that the surface really has.
  ///
  /// The smoothing of a surface without a radius of its own is nothing, for a
  /// corner that is not there cannot be smooth.
  double get resolvedCornerSmoothing {
    if (resolvedCornerRadius <= 0) return 0;
    return cornerSmoothing.clamp(0.0, 1.0);
  }

  @override
  EdgeInsets get contentInsets => padding;

  /// The color of the frame of the surface.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame that fits the state of the surface right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      const Color(0x1F000000);

  /// The width of the frame of the surface.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The room around the content of the surface.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  @override
  bool get isFocusable => false;

  /// The template of the surface.
  @override
  ControlTemplate<Surface>? get template =>
      super.template as ControlTemplate<Surface>?;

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
      resolvedBackground,
      borderColor: resolvedBorderColor,
      borderWidth: borderWidth,
      radiusX: radius,
      radiusY: radius,
      smoothing: resolvedCornerSmoothing,
    );
    super.renderContentCore(context);
  }
}

/// A surface that stands above the content and casts a shadow on it.
///
/// The card is the surface of the material design of Google: a round body with
/// a shadow under it. The shadow comes with the card, and a theme that paints
/// a shadow of its own wins: the look of the card keeps the rest of the look
/// of the surface.
final class Card extends Surface {
  Card({super.content});

  /// The look of a card that stands above the content: the shadow under it.
  static const defaultLook = ControlLook(
    shadowColor: Color(0x1F000000),
    shadowBlur: 8,
    shadowOffsetY: 2,
  );

  @override
  ControlLook get resolvedLook {
    final look = super.resolvedLook;
    if (look.hasShadow) return look;
    return ControlLook(
      gradientTop: look.gradientTop,
      gradientBottom: look.gradientBottom,
      gloss: look.gloss,
      glossColor: look.glossColor,
      shadowColor: defaultLook.shadowColor,
      shadowBlur: defaultLook.shadowBlur,
      shadowOffsetX: defaultLook.shadowOffsetX,
      shadowOffsetY: defaultLook.shadowOffsetY,
      highlightWidth: look.highlightWidth,
      highlightColor: look.highlightColor,
    );
  }
}
