import 'dart:math' as math;

import 'control_look.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'geometry.dart';
import 'properties.dart';
import 'state_value.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'templated_control.dart';
import 'ui_element.dart';

/// The strip at the bottom of a window that tells the state of the program.
///
/// The bar holds a message and, at the start of it, an icon. The program
/// writes the message of the state into it: a file that is saved, a place
/// that is not found, a count of the things that wait.
///
/// The bar is a strip at the bottom of its place: it keeps its own height and
/// does not stretch to the height of the window.
final class StatusBar extends TemplatedControl
    with ControlLookMixin<StatusBar>, TextRendering {
  StatusBar({
    String text = '',
    UIElement? icon,
    double fontSize = defaultFontSize,
    String? fontFamily,
  }) {
    // The bar is a strip at the bottom of its place.
    verticalAlignment = VerticalAlignment.bottom;
    setValue(textProperty, text);
    setValue(fontSizeProperty, fontSize);
    setValue(fontFamilyProperty, fontFamily);
    _text = text;
    this.icon = icon;
  }

  /// The message of a bar that says nothing.
  static const defaultText = '';

  /// The size of the font of the message of a bar.
  static const defaultFontSize = 12.0;

  /// The color of the message of a bar that rests.
  static const defaultColor = StateValue.constant(Color(0xFF555555));

  /// The fill of a bar.
  static const defaultBackground = Color(0xFFF1F1F2);

  /// The room at the start and at the end of the message of a bar.
  static const double itemPadding = 8;

  /// The room at the start and at the end of the message of a bar that rests.
  static const EdgeInsets defaultPadding = EdgeInsets.symmetric(
    horizontal: itemPadding,
  );

  /// The room between the icon of a bar and its message.
  static const double iconGap = 4;

  /// The message of the bar.
  static const textProperty = DuiProperty<StatusBar, String>(
    name: 'text',
    defaultValue: defaultText,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the message of the bar.
  static const fontSizeProperty = DuiProperty<StatusBar, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The family of the font of the message of the bar.
  ///
  /// A family of a monospaced font gives the digits of the message the same
  /// width, so a message that changes its numbers does not jump.
  static const fontFamilyProperty = DuiProperty<StatusBar, String?>(
    name: 'fontFamily',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the message of the bar.
  static const colorProperty = DuiProperty<StatusBar, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  /// The fill of the bar.
  static const backgroundProperty = DuiProperty<StatusBar, Color>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The look of the body of the bar.
  static const lookProperty = DuiProperty<StatusBar, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  /// The height the bar never drops below, if the theme gave it one.
  ///
  /// A bar of a desktop is as high as the style of the theme says whatever the
  /// height of its message is.
  static const minHeightProperty = DuiProperty<StatusBar, double?>(
    name: 'minHeight',
    defaultValue: null,
    affectsMeasure: true,
    affectsArrange: true,
  );

  /// The color of the line along the top of the bar.
  ///
  /// The line tells the bar from the surface above it: the chrome of a window
  /// is told apart from the canvas of a document with a hairline.
  static const borderColorProperty = DuiProperty<StatusBar, Color>(
    name: 'borderColor',
    defaultValue: Color(0x00000000),
    affectsPaint: true,
  );

  /// The width of the line along the top of the bar.
  static const borderWidthProperty = DuiProperty<StatusBar, double>(
    name: 'borderWidth',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  /// The room at the start and at the end of the message of the bar.
  ///
  /// The room keeps the message and the part at the end of the bar away from
  /// the edges of the window: a bar that stands at the bottom of a window with
  /// round corners needs the room at both ends. The height of the bar is the
  /// height of its own, so only the room at the start and at the end counts.
  static const paddingProperty = DuiProperty<StatusBar, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    affectsPaint: true,
  );

  String _text = '';
  final _messages = <String>[];
  UIElement? _icon;
  UIElement? _trailing;

  @override
  DuiProperty<StatusBar, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The height the bar never drops below, if the theme gave it one.
  double? get themeMinHeight => getValue(minHeightProperty);
  set themeMinHeight(double? value) => setValue(minHeightProperty, value);

  /// The height the bar never drops below.
  ///
  /// The height of the theme wins over the one that the program gave the bar
  /// when it is the greater of the two, and the most the program allows wins
  /// over both: a theme never stretches a bar beyond the height the program
  /// capped it at.
  @override
  double get minHeight {
    final own = getValue(minHeightProperty);
    final base = super.minHeight;
    final wanted = own != null && own > base ? own : base;
    final most = super.maxHeight;
    return wanted > most ? most : wanted;
  }

  /// The color of the line along the top of the bar.
  Color get borderColor => getValue(borderColorProperty);
  set borderColor(Color value) => setValue(borderColorProperty, value);

  /// The width of the line along the top of the bar.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The room at the start and at the end of the message of the bar.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  /// The message of the bar.
  String get text => _text;
  set text(String value) {
    if (_text == value) return;
    _text = value;
    setValue(textProperty, value);
    invalidateMeasure();
  }

  /// The size of the font of the message of the bar.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) {
    if (fontSize == value) return;
    setValue(fontSizeProperty, value);
    invalidateMeasure();
  }

  /// The family of the font of the message of the bar.
  String? get fontFamily => getValue(fontFamilyProperty);
  set fontFamily(String? value) {
    if (fontFamily == value) return;
    setValue(fontFamilyProperty, value);
    invalidateMeasure();
  }

  /// The color of the message of the bar.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the message that fits the state of the bar right now.
  Color get resolvedColor =>
      color.resolve(state) ??
      defaultColor.resolve(state) ??
      const Color(0xFF555555);

  /// The fill of the bar.
  Color get background => getValue(backgroundProperty);
  set background(Color value) => setValue(backgroundProperty, value);

  /// The icon at the start of the message of the bar.
  UIElement? get icon => _icon;
  set icon(UIElement? value) {
    if (identical(_icon, value)) return;
    if (value?.logicalParent != null) {
      throw StateError('The icon already belongs to another parent.');
    }
    final old = _icon;
    _icon = value;
    old
      ?..attachToParent(null)
      ..mountTo(null);
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// The part at the end of the bar.
  ///
  /// The part stands at the right end of the bar: a zoom of the program, a
  /// count of the things that wait. The bar keeps its own height, and the part
  /// is as high as the bar.
  UIElement? get trailing => _trailing;
  set trailing(UIElement? value) {
    if (identical(_trailing, value)) return;
    if (value?.logicalParent != null) {
      throw StateError('The part already belongs to another parent.');
    }
    final old = _trailing;
    _trailing = value;
    old
      ?..attachToParent(null)
      ..mountTo(null);
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// Shows a message over the message that stands now.
  ///
  /// The messages stand in a stack: the last one is the message of the bar,
  /// and [popMessage] takes it away and shows the one under it.
  void showMessage(String message) {
    _messages.add(message);
    text = message;
  }

  /// Takes the last message of the stack away.
  void popMessage() {
    if (_messages.isEmpty) return;
    _messages.removeLast();
    text = _messages.isEmpty ? '' : _messages.last;
  }

  /// Takes every message of the stack away.
  void clearMessages() {
    _messages.clear();
    text = '';
  }

  @override
  bool get isFocusable => false;

  @override
  Iterable<UIElement> get logicalChildren {
    final icon = _icon;
    final trailing = _trailing;
    return [if (icon != null) icon, if (trailing != null) trailing];
  }

  @override
  void removeChild(UIElement child) {
    if (identical(child, _icon)) _icon = null;
    if (identical(child, _trailing)) _trailing = null;
  }

  @override
  void onMounted() {
    super.onMounted();
    _icon?.mountTo(window);
    _trailing?.mountTo(window);
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();

  @override
  Size measureContentCore(Size availableSize) {
    final room = Size(
      (availableSize.width - padding.horizontal).clamp(0, double.infinity),
      double.infinity,
    );
    final icon = _icon;
    final iconSize = icon?.measure(room) ?? Size.zero;
    final trailing = _trailing;
    final trailingSize = trailing?.measure(room) ?? Size.zero;
    final textWidth = _textWidth(
      room.width,
      iconSize.width,
      trailingSize.width,
    );
    final textHeight = _textHeight();
    return Size(
      padding.horizontal +
          iconSize.width +
          (iconSize.width > 0 ? iconGap : 0) +
          textWidth +
          trailingSize.width +
          (trailingSize.width > 0 ? iconGap : 0),
      iconSize.height > textHeight ? iconSize.height : textHeight,
    );
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    final icon = _icon;
    var left = finalRect.left + padding.left;
    if (icon != null) {
      final size = icon.desiredSize;
      icon.arrange(
        Rect.fromLTWH(
          left,
          finalRect.top + (finalRect.height - size.height) / 2,
          size.width,
          size.height,
        ),
      );
      left += size.width + iconGap;
    }
    final trailing = _trailing;
    if (trailing != null) {
      final size = trailing.desiredSize;
      // The part at the end of the bar takes the room that the bar has, so it
      // never stands outside of it.
      final room = math.max(0.0, finalRect.width - padding.horizontal);
      final width = math.min(size.width, room);
      trailing.arrange(
        Rect.fromLTWH(
          finalRect.right - padding.right - width,
          finalRect.top + (finalRect.height - size.height) / 2,
          width,
          size.height,
        ),
      );
    }
  }

  @override
  void renderContentCore(DrawingContext context) {
    context.drawRect(bounds, Paint(background));
    final line = borderColor;
    final width = borderWidth;
    if (width > 0 && line.alpha != 0) {
      // The line stands inside the top of the bar, so it never spills over the
      // surface above it.
      context.drawLine(
        Point(bounds.left, bounds.top + width / 2),
        Point(bounds.right, bounds.top + width / 2),
        Paint(line, strokeWidth: width),
      );
    }
    _icon?.render(context);
    _trailing?.render(context);
    final icon = _icon;
    final iconWidth = icon?.desiredSize.width ?? 0;
    final trailing = _trailing;
    final trailingWidth = trailing?.desiredSize.width ?? 0;
    final left =
        bounds.left + padding.left + (iconWidth > 0 ? iconWidth + iconGap : 0);
    // The part at the end of the bar keeps its room, so the message of the bar
    // does not run into it.
    final room =
        bounds.width -
        padding.horizontal -
        (iconWidth > 0 ? iconWidth + iconGap : 0) -
        trailingWidth -
        (trailingWidth > 0 ? iconGap : 0);
    // A bar without room for the message keeps the message to itself: there
    // is no place for it, and a text that does not fit must not run over the
    // bar.
    if (room <= 0) return;
    final layout = _textLayout(room);
    if (layout.width <= 0) return;
    drawTextInside(
      context,
      layout,
      position: Point(left, bounds.top + (bounds.height - layout.height) / 2),
      clip: Rect.fromLTWH(left, bounds.top, room, bounds.height),
      paint: Paint(resolvedColor),
    );
  }

  /// The layout of the message of the bar.
  ///
  /// The message of the bar is one line, so the text that does not fit the
  /// room of the bar is cut with an ellipsis in place of the part it lost.
  TextLayout _textLayout(double width) => textLayout(
    text: _text,
    fontSize: fontSize,
    fontFamily: fontFamily,
    maxWidth: width > 0 ? width : double.infinity,
    ellipsize: Ellipsize.end,
  );

  /// The width of the message of the bar.
  double _textWidth(double room, double iconWidth, double trailingWidth) {
    var width = room - (iconWidth > 0 ? iconWidth + iconGap : 0);
    width -= trailingWidth + (trailingWidth > 0 ? iconGap : 0);
    if (width <= 0) return 0;
    return _textLayout(width).width;
  }

  /// The height of the message of the bar.
  double _textHeight() => _textLayout(double.infinity).height;
}
