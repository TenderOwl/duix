import 'colors.dart';
import 'content_control.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'path.dart';
import 'properties.dart';
import 'scale.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'text_layout.dart';
import 'text_rendering.dart';

/// A container that puts a title around its content.
///
/// The group box draws a frame around the content and breaks the top edge of
/// the frame under the title, the way a group of settings is drawn on Mac OS
/// X. The title stands on the top edge of the frame, so the frame is not a
/// closed rectangle.
///
/// The color of the title and the color of the frame are properties that hold
/// the color of every state of the control, so a theme paints the group box
/// the way it paints the rest of the toolkit.
final class GroupBox extends ContentControl with TextRendering {
  GroupBox({
    String header = '',
    super.content,
    double headerFontSize = 13,
    Color? headerColor,
    Color? borderColor,
    double? borderWidth,
    double? cornerRadius,
    EdgeInsets? padding,
  }) : super(templateProperty: templateProperty) {
    setValue(headerProperty, header);
    setValue(headerFontSizeProperty, headerFontSize);
    // A value that the program did not name stays out of the local layer, so
    // the theme of the window can still give the group its own frame and room.
    if (headerColor != null) {
      setValue(headerColorProperty, StateValue.constant(headerColor));
    }
    if (borderColor != null) {
      setValue(borderColorProperty, StateValue.constant(borderColor));
    }
    if (borderWidth != null) setValue(borderWidthProperty, borderWidth);
    if (cornerRadius != null) setValue(cornerRadiusProperty, cornerRadius);
    if (padding != null) setValue(paddingProperty, padding);
  }

  static const templateProperty =
      DuiProperty<GroupBox, ControlTemplate<GroupBox>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The title of the group.
  static const defaultHeader = '';

  /// The size of the font of the title of a group that rests.
  static const defaultHeaderFontSize = 13.0;

  /// The color of the title of a group that rests.
  static const defaultHeaderColor = StateValue.constant(Colors.black);

  /// The color of the frame of a group that rests.
  static const defaultBorderColor = StateValue.constant(Color(0xFFC8C8CC));

  /// The width of the frame of a group that rests.
  static const defaultBorderWidth = 1.0;

  /// The radius of the corners of the frame of a group that rests.
  static const defaultCornerRadius = 0.0;

  /// The title of the group.
  ///
  /// The title stands on the top edge of the frame, and the edge is broken
  /// under it. An empty title leaves the frame closed.
  static const headerProperty = DuiProperty<GroupBox, String>(
    name: 'header',
    defaultValue: defaultHeader,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the title of the group.
  static const headerFontSizeProperty = DuiProperty<GroupBox, double>(
    name: 'headerFontSize',
    defaultValue: defaultHeaderFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the title of the group.
  ///
  /// The value holds the color of the title in every state of the group, so a
  /// theme can tell how the title looks under the pointer.
  static const headerColorProperty = DuiProperty<GroupBox, StateValue<Color>>(
    name: 'headerColor',
    defaultValue: defaultHeaderColor,
    affectsPaint: true,
  );

  /// The color of the frame of the group.
  ///
  /// The value holds the color of the frame in every state of the group, so a
  /// theme can tell how the frame looks under the pointer.
  static const borderColorProperty = DuiProperty<GroupBox, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the group.
  ///
  /// The frame is not seen without a width, and a theme gives the group the
  /// outline of its own style.
  static const borderWidthProperty = DuiProperty<GroupBox, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the corners of the frame of the group.
  ///
  /// The corners of the frame are square without a radius, and a theme gives
  /// the group the rounded corners of its own style.
  static const cornerRadiusProperty = DuiProperty<GroupBox, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The space between the frame of the group and its content.
  static const paddingProperty = DuiProperty<GroupBox, EdgeInsets>(
    name: 'padding',
    defaultValue: EdgeInsets.all(8),
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The space between the left edge of the frame and the title.
  static const double headerMargin = 8;

  /// The space between the title and the ends of the broken edge.
  static const double headerGap = 4;

  /// The title of the group.
  String get header => getValue(headerProperty);
  set header(String value) => setValue(headerProperty, value);

  /// The size of the font of the title of the group.
  double get headerFontSize => getValue(headerFontSizeProperty);
  set headerFontSize(double value) => setValue(headerFontSizeProperty, value);

  /// The color of the title of the group.
  ///
  /// The value holds the color of the title in every state of the group.
  StateValue<Color> get headerColor => getValue(headerColorProperty);
  set headerColor(StateValue<Color> value) =>
      setValue(headerColorProperty, value);

  /// The color of the title that fits the state of the group right now.
  Color get resolvedHeaderColor =>
      headerColor.resolve(state) ??
      defaultHeaderColor.resolve(state) ??
      Colors.black;

  /// The color of the frame of the group.
  ///
  /// The value holds the color of the frame in every state of the group.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame that fits the state of the group right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      const Color(0xFFC8C8CC);

  /// The width of the frame of the group.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The radius of the corners of the frame of the group.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the frame that is concentric with the
  /// surface the group stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The space between the frame of the group and its content.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  @override
  EdgeInsets get contentInsets => padding;

  @override
  bool get isFocusable => false;

  /// The template of the group box.
  ///
  /// The template owns the look of the group box: it draws the frame, the
  /// title and presents the content of the group through a
  /// [ContentPresenter].
  @override
  ControlTemplate<GroupBox>? get template =>
      super.template as ControlTemplate<GroupBox>?;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.group;

  @override
  String get semanticsName => header;

  @override
  Size measureContentCore(Size availableSize) {
    final title = _titleLayout(availableSize.width);
    final titleHeight = title?.height ?? 0;
    final inner = Size(
      (availableSize.width - 2 * borderWidth - padding.horizontal).clamp(
        0,
        double.infinity,
      ),
      (availableSize.height - titleHeight - 2 * borderWidth - padding.vertical)
          .clamp(0, double.infinity),
    );
    final contentSize = super.measureContentCore(inner);
    final width = contentSize.width + 2 * borderWidth + padding.horizontal;
    final titleWidth = (title?.width ?? 0) + 2 * headerMargin;
    return Size(
      width > titleWidth ? width : titleWidth,
      contentSize.height + titleHeight + 2 * borderWidth + padding.vertical,
    );
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    content?.arrange(_contentRect(finalRect));
  }

  @override
  void renderContentCore(DrawingContext context) {
    final width = borderWidth;
    if (width > 0) {
      context.drawPath(
        _framePath(),
        Paint(resolvedBorderColor, strokeWidth: width),
      );
    }
    final title = _titleLayout(bounds.width - 2 * headerMargin);
    if (title != null) {
      title.draw(
        context,
        Point(bounds.left + headerMargin, bounds.top),
        paint: Paint(resolvedHeaderColor),
      );
    }
    super.renderContentCore(context);
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();

  /// The layout of the title, or null when the group has no title.
  TextLayout? _titleLayout(double maxWidth) {
    if (header.isEmpty) return null;
    return textLayout(
      text: header,
      fontSize: headerFontSize,
      maxWidth: maxWidth < 0 ? 0 : maxWidth,
    );
  }

  /// The place the content of the group takes inside the frame.
  Rect _contentRect(Rect finalRect) {
    final titleHeight = _titleLayout(finalRect.width)?.height ?? 0;
    final left = finalRect.left + borderWidth + padding.left;
    final top = finalRect.top + titleHeight + borderWidth + padding.top;
    final right = finalRect.right - borderWidth - padding.right;
    final bottom = finalRect.bottom - borderWidth - padding.bottom;
    return Rect.fromLTWH(left, top, right - left, bottom - top);
  }

  /// The path of the frame of the group.
  ///
  /// The path runs along the middle of the line of the frame, so the line
  /// stays inside the bounds of the group. The top edge is broken under the
  /// title: the edge stops before the title and continues after it.
  Path _framePath() {
    final titleHeight = _titleLayout(bounds.width)?.height ?? 0;
    final top = bounds.top + titleHeight / 2 + borderWidth / 2;
    final bottom = bounds.bottom - borderWidth / 2;
    final left = bounds.left + borderWidth / 2;
    final right = bounds.right - borderWidth / 2;
    final radius = resolvedCornerRadius.clamp(
      0.0,
      (right - left) < (bottom - top) ? (right - left) / 2 : (bottom - top) / 2,
    );

    final title = _titleLayout(bounds.width - 2 * headerMargin);
    final titleLeft = bounds.left + headerMargin;
    final titleRight = titleLeft + (title?.width ?? 0);
    final gapStart = titleLeft - headerGap;
    final gapEnd = titleRight + headerGap;
    final hasGap =
        title != null && gapStart > left + radius && gapEnd < right - radius;

    final path = Path();
    path.moveTo(Point(left + radius, top));
    if (hasGap) {
      path.lineTo(Point(gapStart, top));
      path.moveTo(Point(gapEnd, top));
      path.lineTo(Point(right - radius, top));
    } else {
      path.lineTo(Point(right - radius, top));
    }
    path.quadTo(Point(right, top), Point(right, top + radius));
    path.lineTo(Point(right, bottom - radius));
    path.quadTo(Point(right, bottom), Point(right - radius, bottom));
    path.lineTo(Point(left + radius, bottom));
    path.quadTo(Point(left, bottom), Point(left, bottom - radius));
    path.lineTo(Point(left, top + radius));
    path.quadTo(Point(left, top), Point(left + radius, top));
    path.close();
    return path;
  }
}
