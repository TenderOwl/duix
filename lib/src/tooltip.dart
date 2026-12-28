import 'dart:async';

import 'control_look.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'popup.dart';
import 'properties.dart';
import 'scale.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// The layer of a window that holds the shown hint.
///
/// The layer stands above the content of the window. The hint takes no clicks
/// of its own, so the content under it stays alive: a hint is a text for the
/// eye, not a control. The layer holds one hint at a time.
///
/// The layer is not a part of the tree of the content: the window keeps it
/// aside, measures it over the whole window and draws it over everything else.
final class TooltipLayer extends Control {
  TooltipLayer() {
    // The layer takes part in the layout and in the drawing only while a hint
    // stands on the screen.
    isVisible = false;
  }

  UIElement? _content;
  Rect _ownerArea = Rect.zero;
  PopupPlacement _placement = PopupPlacement.below;

  /// The hint that stands on the screen, if there is one.
  UIElement? get content => _content;

  /// Whether a hint stands on the screen.
  bool get hasContent => _content != null;

  /// The rectangle the hint occupies.
  Rect get contentRect => _content?.bounds ?? Rect.zero;

  /// Shows the hint under the area that opened it.
  ///
  /// The [ownerArea] is the area of the element the hint belongs to, in the
  /// coordinates of the window. The [placement] says where the hint stands
  /// relative to that area.
  ///
  /// The content is not disposed when the hint goes away, so it can be shown
  /// again. A hint that stands already only moves to its place.
  void show(
    UIElement content, {
    Rect ownerArea = Rect.zero,
    PopupPlacement placement = PopupPlacement.below,
  }) {
    if (identical(_content, content)) {
      // The hint stands already, so only its place changes.
      _ownerArea = ownerArea;
      _placement = placement;
      invalidateArrange();
      return;
    }
    if (content.logicalParent != null) {
      throw StateError('The hint already belongs to another parent.');
    }
    _content
      ?..attachToParent(null)
      ..mountTo(null);
    _ownerArea = ownerArea;
    _placement = placement;
    _content = content;
    content
      ..attachToParent(this)
      ..mountTo(window);
    isVisible = true;
    invalidateMeasure();
  }

  /// Takes the hint away.
  void hide() {
    final content = _content;
    if (content == null) return;
    _content = null;
    content
      ..attachToParent(null)
      ..mountTo(null);
    isVisible = false;
    invalidateMeasure();
  }

  @override
  bool get isFocusable => false;

  @override
  Iterable<UIElement> get logicalChildren =>
      _content == null ? const [] : [_content!];

  @override
  void removeChild(UIElement child) {
    if (!identical(child, _content)) return;
    _content = null;
    isVisible = false;
  }

  @override
  Size measureCore(Size availableSize) {
    final content = _content;
    if (content == null) return Size.zero;
    return content.measure(availableSize);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final content = _content;
    if (content == null) return;
    content.arrange(_areaOf(content.desiredSize));
  }

  /// The place of the hint for the area that opened it.
  Rect _areaOf(Size size) {
    final width = size.width;
    final height = size.height;
    switch (_placement) {
      case PopupPlacement.below:
        final below = _ownerArea.bottom;
        // A hint that does not fit below its owner opens above it.
        final fits = below + height <= bounds.bottom;
        return Rect.fromLTWH(
          _ownerArea.left,
          fits ? below : _ownerArea.top - height,
          width,
          height,
        );
      case PopupPlacement.above:
        return Rect.fromLTWH(
          _ownerArea.left,
          _ownerArea.top - height,
          width,
          height,
        );
      case PopupPlacement.right:
        return Rect.fromLTWH(_ownerArea.right, _ownerArea.top, width, height);
      case PopupPlacement.left:
        return Rect.fromLTWH(
          _ownerArea.left - width,
          _ownerArea.top,
          width,
          height,
        );
      case PopupPlacement.atPointer:
      case PopupPlacement.atOwner:
        return Rect.fromLTWH(_ownerArea.left, _ownerArea.top, width, height);
    }
  }

  @override
  void renderCore(DrawingContext context) {
    final content = _content;
    if (content == null) return;
    context.pushClipRect(bounds);
    try {
      content.render(context);
    } finally {
      context.popClip();
    }
  }

  @override
  UIElement? hitTestCore(Point position) => null;
}

/// The card of a hint.
///
/// The card holds the text of the hint or a control of the program. It paints
/// a round body with a shadow under it, so the hint stands over the content
/// of the window.
final class TooltipCard extends Control
    with ControlLookMixin<TooltipCard>, TextRendering {
  TooltipCard({String text = '', double maxTextWidth = defaultMaxTextWidth}) {
    setValue(textProperty, text);
    setValue(maxTextWidthProperty, maxTextWidth);
  }

  /// The text of a hint that says nothing.
  static const defaultText = '';

  /// The size of the font of the text of a hint.
  static const defaultFontSize = 13.0;

  /// The fill of the card of a hint.
  static const defaultBackground = Color(0xFF2B2B2E);

  /// The color of the text of a hint.
  static const defaultColor = Color(0xFFF2F2F2);

  /// The room around the text of a hint.
  static const defaultPadding = EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 6,
  );

  /// The radius of the corners of the card of a hint.
  static const defaultCornerRadius = 6.0;

  /// The smoothing of the corners of the card of a hint.
  static const defaultCornerSmoothing = 0.0;

  /// The widest room the text of a hint takes.
  static const defaultMaxTextWidth = 400.0;

  /// The text of the hint.
  static const textProperty = DuiProperty<TooltipCard, String>(
    name: 'text',
    defaultValue: defaultText,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the text of the hint.
  static const fontSizeProperty = DuiProperty<TooltipCard, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The fill of the card of the hint.
  static const backgroundProperty = DuiProperty<TooltipCard, StateValue<Color>>(
    name: 'background',
    defaultValue: StateValue.constant(defaultBackground),
    affectsPaint: true,
  );

  /// The color of the text of the hint.
  static const colorProperty = DuiProperty<TooltipCard, StateValue<Color>>(
    name: 'color',
    defaultValue: StateValue.constant(defaultColor),
    affectsPaint: true,
  );

  /// The room around the text of the hint.
  static const paddingProperty = DuiProperty<TooltipCard, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The radius of the corners of the card of the hint.
  static const cornerRadiusProperty = DuiProperty<TooltipCard, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The smoothing of the corners of the card of the hint.
  ///
  /// A corner with a radius is a quarter of a circle, and the bend of the
  /// curve jumps at the place where the curve meets the side of the card. A
  /// bigger smoothing makes the corner a curve that goes on without a break
  /// in its bend, the way the squircle of Figma does it.
  ///
  /// The value is a number from zero to one: zero keeps the quarter of a
  /// circle, and one makes the corner a curve that is made of curves alone.
  static const cornerSmoothingProperty = DuiProperty<TooltipCard, double>(
    name: 'cornerSmoothing',
    defaultValue: defaultCornerSmoothing,
    affectsPaint: true,
  );

  /// The widest room the text of the hint takes.
  static const maxTextWidthProperty = DuiProperty<TooltipCard, double>(
    name: 'maxTextWidth',
    defaultValue: defaultMaxTextWidth,
    affectsMeasure: true,
  );

  /// The look of the body of the card of the hint: the shadow under it.
  static const defaultLook = StateValue.constant(
    ControlLook(
      shadowColor: Color(0x66000000),
      shadowBlur: 8,
      shadowOffsetY: 2,
    ),
  );

  /// The look of the body of the card of the hint.
  static const lookProperty = DuiProperty<TooltipCard, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: defaultLook,
    affectsPaint: true,
  );

  UIElement? _content;

  @override
  DuiProperty<TooltipCard, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The text of the hint.
  String get text => getValue(textProperty);
  set text(String value) {
    if (text == value) return;
    setValue(textProperty, value);
    invalidateMeasure();
  }

  /// The size of the font of the text of the hint.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) {
    if (fontSize == value) return;
    setValue(fontSizeProperty, value);
    invalidateMeasure();
  }

  /// The fill of the card of the hint.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The fill of the card that fits the state of the hint right now.
  Color get resolvedBackground =>
      background.resolve(state) ?? defaultBackground;

  /// The color of the text of the hint.
  StateValue<Color> get color => getValue(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text that fits the state of the hint right now.
  Color get resolvedColor => color.resolve(state) ?? defaultColor;

  /// The room around the text of the hint.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  /// The radius of the corners of the card of the hint.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the card that is concentric with the
  /// surface the card stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The smoothing of the corners of the card of the hint.
  double get cornerSmoothing => getValue(cornerSmoothingProperty);
  set cornerSmoothing(double value) => setValue(cornerSmoothingProperty, value);

  /// The smoothing of the corners that the card really has.
  ///
  /// The smoothing of a card without a radius of its own is nothing, for a
  /// corner that is not there cannot be smooth.
  double get resolvedCornerSmoothing {
    if (resolvedCornerRadius <= 0) return 0;
    return cornerSmoothing.clamp(0.0, 1.0);
  }

  @override
  EdgeInsets get contentInsets => padding;

  /// The widest room the text of the hint takes.
  double get maxTextWidth => getValue(maxTextWidthProperty);
  set maxTextWidth(double value) {
    if (maxTextWidth == value) return;
    setValue(maxTextWidthProperty, value);
    invalidateMeasure();
  }

  /// The control of the program that the card holds.
  ///
  /// The card shows the text of the hint while it has no control of its own.
  UIElement? get content => _content;
  set content(UIElement? value) {
    if (identical(_content, value)) return;
    if (value?.logicalParent != null) {
      throw StateError('The content already belongs to another parent.');
    }
    final old = _content;
    _content = value;
    old
      ?..attachToParent(null)
      ..mountTo(null);
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  @override
  bool get isFocusable => false;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.group;

  @override
  String get semanticsName => text;

  @override
  Iterable<UIElement> get logicalChildren {
    final content = _content;
    return content == null ? const [] : [content];
  }

  @override
  void removeChild(UIElement child) {
    if (identical(child, _content)) _content = null;
  }

  @override
  void onMounted() {
    super.onMounted();
    _content?.mountTo(window);
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();

  @override
  Size measureCore(Size availableSize) {
    final content = _content;
    if (content != null) {
      final room = Size(
        (availableSize.width - padding.horizontal).clamp(0, double.infinity),
        (availableSize.height - padding.vertical).clamp(0, double.infinity),
      );
      return padding.inflateSize(content.measure(room));
    }
    final width = availableSize.width < maxTextWidth
        ? availableSize.width
        : maxTextWidth;
    final room = Size(
      (width - padding.horizontal).clamp(0, double.infinity),
      double.infinity,
    );
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: room.width,
    );
    return Size(
      padding.horizontal + layout.width,
      padding.vertical + layout.height,
    );
  }

  @override
  void arrangeCore(Rect finalRect) {
    final content = _content;
    if (content == null) return;
    content.arrange(finalRect.deflate(padding));
  }

  @override
  void renderCore(DrawingContext context) {
    final radius = resolvedCornerRadius;
    paintControlBody(
      context,
      bounds,
      resolvedLook,
      resolvedBackground,
      radiusX: radius,
      radiusY: radius,
      smoothing: resolvedCornerSmoothing,
    );
    final content = _content;
    if (content != null) {
      content.render(context);
      return;
    }
    final layout = textLayout(
      text: text,
      fontSize: fontSize,
      maxWidth: bounds.width - padding.horizontal,
    );
    if (layout.width <= 0) return;
    drawTextInside(
      context,
      layout,
      position: Point(bounds.left + padding.left, bounds.top + padding.top),
      paint: Paint(resolvedColor),
    );
  }
}

/// The hint that shows over an element when the pointer rests on it.
///
/// The hint belongs to an element: the element takes the hint, and the hint
/// shows itself when the pointer comes over the element and stays there for
/// the delay. The hint stands in the layer of the window that holds the shown
/// hints, so it covers the content of the window and takes no clicks: the
/// content under the hint stays alive.
///
/// The hint works like the hint of GTK: the pointer has to rest on the
/// element, and a hint that waits too long does not come at all.
final class Tooltip {
  Tooltip({
    String text = '',
    Duration delay = defaultDelay,
    PopupPlacement placement = PopupPlacement.below,
    double maxWidth = defaultMaxWidth,
    UIElement? content,
  }) : _text = text,
       _delay = delay,
       _placement = placement,
       _maxWidth = maxWidth,
       _content = content;

  /// The time the pointer has to rest on the element before the hint comes.
  static const defaultDelay = Duration(milliseconds: 500);

  /// The widest room the text of a hint takes.
  static const defaultMaxWidth = 400.0;

  String _text;
  Duration _delay;
  PopupPlacement _placement;
  double _maxWidth;
  UIElement? _content;
  UIElement? _owner;
  TooltipLayer? _layer;
  TooltipCard? _card;
  Timer? _timer;
  bool _isWaiting = false;
  bool _isEnabled = true;

  /// Whether the hint may show itself.
  ///
  /// A hint that is not enabled stays away: the pointer that rests on its
  /// element starts no wait, and a hint that stands on the screen goes away at
  /// once. An element whose hint is only for some of its states — the title of
  /// a tab that is cut, for one — turns the hint on and off as its state
  /// changes.
  bool get isEnabled => _isEnabled;

  set isEnabled(bool value) {
    if (_isEnabled == value) return;
    _isEnabled = value;
    if (value) return;
    _isWaiting = false;
    hide();
  }

  /// The text of the hint.
  String get text => _text;
  set text(String value) {
    if (_text == value) return;
    _text = value;
    // A hint that stands on the screen takes the new text at once.
    if (isVisible) show();
  }

  /// The time the pointer has to rest on the element before the hint comes.
  Duration get delay => _delay;
  set delay(Duration value) {
    if (_delay == value) return;
    _delay = value;
    // A hint that waits begins to wait again with the new time.
    if (_isWaiting) _schedule();
  }

  /// The place of the hint relative to the element.
  PopupPlacement get placement => _placement;
  set placement(PopupPlacement value) {
    if (_placement == value) return;
    _placement = value;
    // A hint that stands on the screen moves to its new place.
    if (isVisible) show();
  }

  /// The widest room the text of the hint takes.
  double get maxWidth => _maxWidth;
  set maxWidth(double value) {
    if (_maxWidth == value) return;
    _maxWidth = value;
    if (isVisible) show();
  }

  /// The element the hint belongs to.
  UIElement? get owner => _owner;

  /// The control of the program that the hint holds.
  ///
  /// The hint shows its text while it has no control of its own.
  UIElement? get content => _content;
  set content(UIElement? value) {
    if (identical(_content, value)) return;
    _content = value;
    if (isVisible) show();
  }

  /// Whether the hint stands on the screen.
  bool get isVisible => _layer?.hasContent ?? false;

  /// Takes the hint to an element.
  ///
  /// The hint listens to the pointer of the element: it comes when the
  /// pointer rests on the element and goes when the pointer leaves it.
  void attachTo(UIElement owner) {
    detach();
    _owner = owner;
    owner.addHandler(UIElement.pointerEnter, _pointerEnter);
    owner.addHandler(UIElement.pointerLeave, _pointerLeave);
  }

  /// Gives the hint back.
  void detach() {
    hide();
    final owner = _owner;
    _owner = null;
    if (owner == null) return;
    owner.removeHandler(UIElement.pointerEnter, _pointerEnter);
    owner.removeHandler(UIElement.pointerLeave, _pointerLeave);
  }

  /// Shows the hint under its element.
  ///
  /// The method does nothing when the hint has no element or when the element
  /// lives in no window.
  void show() {
    final owner = _owner;
    if (owner == null || !_isEnabled) return;
    final host = owner.window;
    final layer = host?.tooltipLayer;
    if (host == null || layer == null) return;
    final card = _card ??= _buildCard();
    card
      ..text = _text
      ..maxTextWidth = _maxWidth
      ..content = _content;
    layer.show(card, ownerArea: owner.bounds, placement: placement);
    _layer = layer;
    host.requestFrame();
  }

  /// Takes the hint away.
  void hide() {
    _timer?.cancel();
    _timer = null;
    final layer = _layer;
    _layer = null;
    if (layer == null) return;
    layer.hide();
    _owner?.window?.requestFrame();
  }

  /// The card of the hint.
  TooltipCard _buildCard() => TooltipCard(text: _text, maxTextWidth: _maxWidth);

  /// The pointer came over the element of the hint.
  void _pointerEnter(Object sender, PointerEventArgs args) {
    if (!_isEnabled) return;
    _isWaiting = true;
    _schedule();
  }

  /// The pointer left the element of the hint.
  void _pointerLeave(Object sender, PointerEventArgs args) {
    _isWaiting = false;
    _timer?.cancel();
    _timer = null;
    hide();
  }

  /// The hint waits for its time and comes.
  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (!_isEnabled) return;
    final delay = _delay;
    if (delay <= Duration.zero) {
      show();
      return;
    }
    _timer = Timer(delay, show);
  }
}
