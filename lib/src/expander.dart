import 'animation.dart';
import 'colors.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'path.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A region that opens and closes under a header.
///
/// The expander follows `GtkExpander` of GTK: the header with the title stands
/// on the top, and the content of the expander stands under it. The header is
/// a button: a click on it opens the content or closes it, and the arrow of
/// the header says which of the two it is. The keyboard does the same: the
/// Enter and the Space keys open the content or close it.
///
/// The content opens and closes with an animation, so the region grows and
/// shrinks instead of appearing at once.
final class Expander extends Control with TextRendering {
  Expander({
    String title = defaultTitle,
    UIElement? child,
    bool isExpanded = false,
    double headerHeight = defaultHeaderHeight,
    double headerFontSize = defaultHeaderFontSize,
    Color titleColor = Colors.black,
    Color arrowColor = Colors.black,
    Duration animationDuration = defaultAnimationDuration,
  }) {
    setValue(titleProperty, title);
    setValue(headerHeightProperty, headerHeight);
    setValue(headerFontSizeProperty, headerFontSize);
    setValue(titleColorProperty, StateValue.constant(titleColor));
    setValue(arrowColorProperty, StateValue.constant(arrowColor));
    setValue(animationDurationProperty, animationDuration);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.keyDown, _keyDown);
    this.child = child;
    if (isExpanded) {
      _isExpanded = true;
      _progress = 1;
    }
  }

  /// The empty title of an expander.
  static const String defaultTitle = '';

  /// The height of the header of an expander.
  static const double defaultHeaderHeight = 28;

  /// The size of the font of the title of an expander.
  static const double defaultHeaderFontSize = 13;

  /// The color of the title of an expander.
  static const StateValue<Color> defaultTitleColor = StateValue.constant(
    Colors.black,
  );

  /// The color of the arrow of an expander.
  static const StateValue<Color> defaultArrowColor = StateValue.constant(
    Colors.black,
  );

  /// The time the content of an expander takes to open or to close.
  static const Duration defaultAnimationDuration = Duration(milliseconds: 150);

  /// The size of the arrow of the header.
  static const double arrowSize = 10;

  /// The room between the arrow of the header and the title.
  static const double headerGap = 6;

  /// The title of the expander.
  static const titleProperty = DuiProperty<Expander, String>(
    name: 'title',
    defaultValue: defaultTitle,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The height of the header of the expander.
  static const headerHeightProperty = DuiProperty<Expander, double>(
    name: 'headerHeight',
    defaultValue: defaultHeaderHeight,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the title of the expander.
  static const headerFontSizeProperty = DuiProperty<Expander, double>(
    name: 'headerFontSize',
    defaultValue: defaultHeaderFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the title of the expander.
  ///
  /// The value holds the color of the title in every state of the expander.
  static const titleColorProperty = DuiProperty<Expander, StateValue<Color>>(
    name: 'titleColor',
    defaultValue: defaultTitleColor,
    affectsPaint: true,
  );

  /// The color of the arrow of the header.
  ///
  /// The value holds the color of the arrow in every state of the expander.
  static const arrowColorProperty = DuiProperty<Expander, StateValue<Color>>(
    name: 'arrowColor',
    defaultValue: defaultArrowColor,
    affectsPaint: true,
  );

  /// The time the content of the expander takes to open or to close.
  static const animationDurationProperty = DuiProperty<Expander, Duration>(
    name: 'animationDuration',
    defaultValue: defaultAnimationDuration,
    affectsMeasure: true,
  );

  /// The title of the expander.
  String get title => getValue(titleProperty);
  set title(String value) => setValue(titleProperty, value);

  /// The height of the header of the expander.
  double get headerHeight => getValue(headerHeightProperty);
  set headerHeight(double value) => setValue(headerHeightProperty, value);

  /// The size of the font of the title of the expander.
  double get headerFontSize => getValue(headerFontSizeProperty);
  set headerFontSize(double value) => setValue(headerFontSizeProperty, value);

  /// The color of the title of the expander.
  StateValue<Color> get titleColor => getValue(titleColorProperty);
  set titleColor(StateValue<Color> value) =>
      setValue(titleColorProperty, value);

  /// The color of the arrow of the header.
  StateValue<Color> get arrowColor => getValue(arrowColorProperty);
  set arrowColor(StateValue<Color> value) =>
      setValue(arrowColorProperty, value);

  /// The time the content of the expander takes to open or to close.
  Duration get animationDuration => getValue(animationDurationProperty);
  set animationDuration(Duration value) =>
      setValue(animationDurationProperty, value);

  /// The color of the title that fits the state of the expander right now.
  Color get resolvedTitleColor =>
      titleColor.resolve(state) ??
      defaultTitleColor.resolve(state) ??
      Colors.black;

  /// The color of the arrow that fits the state of the expander right now.
  Color get resolvedArrowColor =>
      arrowColor.resolve(state) ??
      defaultArrowColor.resolve(state) ??
      Colors.black;

  UIElement? _child;
  bool _isExpanded = false;
  double _progress = 0;
  final _expandedHandlers = <void Function(Expander expander)>[];
  final _collapsedHandlers = <void Function(Expander expander)>[];

  late final ValueAnimation _animation = ValueAnimation(
    duration: animationDuration,
    onChanged: _animated,
  );

  /// The content that stands under the header.
  UIElement? get child => _child;
  set child(UIElement? value) {
    final current = _child;
    if (identical(current, value)) return;
    if (value != null && value.logicalParent != null) {
      throw StateError('The element already belongs to another parent.');
    }
    current
      ?..attachToParent(null)
      ..mountTo(null);
    _child = value;
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// Whether the content of the expander is open.
  bool get isExpanded => _isExpanded;

  /// Opens the content of the expander.
  void expand() {
    if (_isExpanded) return;
    _isExpanded = true;
    _animation.animateTo(1);
    invalidateMeasure();
    for (final handler in List.of(_expandedHandlers)) {
      handler(this);
    }
  }

  /// Closes the content of the expander.
  void collapse() {
    if (!_isExpanded) return;
    _isExpanded = false;
    _animation.animateTo(0);
    invalidateMeasure();
    for (final handler in List.of(_collapsedHandlers)) {
      handler(this);
    }
  }

  /// Opens the content of the expander or closes it.
  void toggle() => _isExpanded ? collapse() : expand();

  /// Adds a handler that runs when the content of the expander opens.
  void addExpandedHandler(void Function(Expander expander) handler) =>
      _expandedHandlers.add(handler);

  /// Removes a handler that runs when the content of the expander opens.
  void removeExpandedHandler(void Function(Expander expander) handler) =>
      _expandedHandlers.remove(handler);

  /// Adds a handler that runs when the content of the expander closes.
  void addCollapsedHandler(void Function(Expander expander) handler) =>
      _collapsedHandlers.add(handler);

  /// Removes a handler that runs when the content of the expander closes.
  void removeCollapsedHandler(void Function(Expander expander) handler) =>
      _collapsedHandlers.remove(handler);

  @override
  bool get isFocusable => true;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.button;

  @override
  String get semanticsName => title;

  @override
  SemanticsState get semanticsState => SemanticsState(
    focused: state.focused,
    disabled: !state.enabled,
    expanded: _isExpanded,
  );

  @override
  Iterable<UIElement> get logicalChildren => [if (_child != null) _child!];

  @override
  void removeChild(UIElement child) {
    if (identical(_child, child)) this.child = null;
  }

  @override
  Size measureCore(Size availableSize) {
    final header = headerHeight;
    final title = _titleLayout(availableSize.width);
    final titleWidth = title == null
        ? 0.0
        : title.width + arrowSize + headerGap;
    final content = _child;
    if (content == null) {
      return Size(titleWidth, header);
    }
    final size = content.measure(Size(availableSize.width, double.infinity));
    return Size(
      size.width > titleWidth ? size.width : titleWidth,
      header + size.height * _progress,
    );
  }

  @override
  void arrangeCore(Rect finalRect) {
    final content = _child;
    if (content == null) return;
    final top = finalRect.top + headerHeight;
    final height = (finalRect.height - headerHeight) * _progress;
    content.arrange(
      Rect.fromLTWH(finalRect.left, top, finalRect.width, height),
    );
  }

  @override
  void renderCore(DrawingContext context) {
    _drawHeader(context);
    final content = _child;
    if (content == null || _progress <= 0) return;
    // The content grows out of the header, so it does not paint over the
    // header while it opens.
    final rect = content.bounds;
    context.pushClipRect(rect);
    try {
      content.render(context);
    } finally {
      context.popClip();
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    final content = _child;
    if (content != null) {
      final hit = content.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (!identical(property, animationDurationProperty)) return;
    if (newValue is Duration) _animation.duration = newValue;
  }

  @override
  void onUnmounted() {
    _animation.stop();
  }

  @override
  void onDisposed() {
    _animation.dispose();
    releaseTextLayout();
  }

  /// The content opens or closes with the animation.
  void _animated(double value) {
    if (_progress == value) return;
    _progress = value;
    invalidateMeasure();
  }

  /// The layout of the title of the expander.
  TextLayout? _titleLayout(double maxWidth) {
    final text = title;
    if (text.isEmpty) return null;
    final layout = textLayout(
      text: text,
      fontSize: headerFontSize,
      maxWidth: maxWidth.isFinite ? maxWidth : double.infinity,
    );
    if (layout.width <= 0) return null;
    return layout;
  }

  /// Draws the arrow of the header and the title of the expander.
  void _drawHeader(DrawingContext context) {
    final rect = bounds;
    if (rect.width <= 0 || rect.height <= 0) return;
    final arrow = _arrowRect(rect);
    context.drawPath(_arrowPath(arrow), Paint(resolvedArrowColor));
    final title = _titleLayout(rect.width);
    if (title == null) return;
    title.draw(
      context,
      Point(
        arrow.right + headerGap,
        rect.top + (headerHeight - title.height) / 2,
      ),
      paint: Paint(resolvedTitleColor),
    );
  }

  /// The place of the arrow of the header.
  Rect _arrowRect(Rect rect) {
    final middle = rect.top + headerHeight / 2;
    return Rect.fromLTWH(
      rect.left + 4,
      middle - arrowSize / 2,
      arrowSize,
      arrowSize,
    );
  }

  /// The path of the arrow of the header.
  ///
  /// The arrow points down when the content is open and to the side when the
  /// content is closed.
  Path _arrowPath(Rect rect) {
    final path = Path();
    if (_isExpanded) {
      path
        ..moveTo(Point(rect.left, rect.top + rect.height * 0.25))
        ..lineTo(Point(rect.left + rect.width / 2, rect.bottom))
        ..lineTo(Point(rect.right, rect.top + rect.height * 0.25));
      return path;
    }
    path
      ..moveTo(Point(rect.left + rect.width * 0.25, rect.top))
      ..lineTo(Point(rect.right, rect.top + rect.height / 2))
      ..lineTo(Point(rect.left + rect.width * 0.25, rect.bottom));
    return path;
  }

  /// The content opens or closes with the pointer.
  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    final rect = bounds;
    // Only the header opens and closes the content.
    if (args.position.y > rect.top + headerHeight) return;
    toggle();
    args.handled = true;
  }

  /// The content opens or closes with the keyboard.
  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled) return;
    if (args.key != 'enter' && args.key != 'space') return;
    toggle();
    args.handled = true;
  }
}
