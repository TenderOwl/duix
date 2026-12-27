import 'dart:async';
import 'dart:math' as math;

import 'animation.dart';
import 'button.dart';
import 'button_variant.dart';
import 'control_look.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'events.dart';
import 'geometry.dart';
import 'label.dart';
import 'properties.dart';
import 'scale.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'toast_priority.dart';
import 'ui_element.dart';

/// A short message that stands over the content of a window.
///
/// The toast follows `AdwToast` of libadwaita: it shows a title, an optional
/// description and an optional button with an action. The toast is a card:
/// the theme paints its body, its frame and the shadow under it.
///
/// The toast does not show itself: the [ToastOverlay] shows it over the
/// content of a window, holds it there for its time and takes it away.
final class Toast extends Control with ControlLookMixin<Toast> {
  Toast({
    String title = '',
    String description = '',
    String buttonLabel = '',
    void Function(Toast toast)? onButtonPressed,
    Duration timeout = defaultTimeout,
    ToastPriority priority = ToastPriority.normal,
  }) {
    setValue(titleProperty, title);
    setValue(descriptionProperty, description);
    setValue(buttonLabelProperty, buttonLabel);
    setValue(timeoutProperty, timeout);
    setValue(priorityProperty, priority);
    if (onButtonPressed != null) addButtonPressedHandler(onButtonPressed);

    _titleLabel = Label(text: title, ellipsize: Ellipsize.end)
      ..addCssClass('title');
    _descriptionLabel = Label(text: description, ellipsize: Ellipsize.end)
      ..addCssClass('description');
    _actionLabel = Label(text: buttonLabel)..addCssClass('action');
    _actionButton = Button(
      content: _actionLabel,
      variant: ButtonVariant.minimal,
      onClick: _action,
    )..addCssClass('intent-primary');
    _closeLabel = Label(text: closeGlyph)..addCssClass('close');
    _closeButton = Button(
      content: _closeLabel,
      variant: ButtonVariant.minimal,
      onClick: _close,
    );

    _titleLabel.isVisible = title.isNotEmpty;
    _descriptionLabel.isVisible = description.isNotEmpty;
    _actionButton.isVisible = buttonLabel.isNotEmpty;

    // The parts of the toast belong to it, so the rules of the theme that
    // name the toast reach them.
    for (final part in logicalChildren) {
      part.attachToParent(this);
    }
  }

  /// The time a toast stays on the screen.
  ///
  /// A time of zero keeps the toast on the screen until the program takes it
  /// away.
  static const defaultTimeout = Duration(seconds: 5);

  /// The sign that closes a toast.
  ///
  /// The sign stands at the end of the toast, the way the close button of a
  /// toast of libadwaita does.
  static const String closeGlyph = '×';

  /// The room between the title and the description.
  static const double textGap = 4;

  /// The room between the text of the toast and the buttons.
  static const double buttonGap = 12;

  /// The room between the buttons.
  static const double buttonsGap = 8;

  /// The fill of a toast.
  static const defaultBackground = Color(0xFFFFFFFF);

  /// The color of the frame of a toast.
  static const defaultBorderColor = Color(0xFFC8C8CC);

  /// The width of the frame of a toast.
  static const defaultBorderWidth = 1.0;

  /// The radius of the corners of a toast.
  static const defaultCornerRadius = 12.0;

  /// The smoothing of the corners of a toast.
  static const defaultCornerSmoothing = 0.0;

  /// The room around the content of a toast.
  static const defaultPadding = EdgeInsets.all(12);

  /// The title of a toast.
  static const defaultTitle = '';

  /// The description of a toast.
  static const defaultDescription = '';

  /// The text of the button of a toast.
  static const defaultButtonLabel = '';

  /// The priority of a toast that says nothing about it.
  static const ToastPriority defaultPriority = ToastPriority.normal;

  /// The title of the toast.
  static const titleProperty = DuiProperty<Toast, String>(
    name: 'title',
    defaultValue: defaultTitle,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The description of the toast.
  static const descriptionProperty = DuiProperty<Toast, String>(
    name: 'description',
    defaultValue: defaultDescription,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The text of the button of the toast.
  static const buttonLabelProperty = DuiProperty<Toast, String>(
    name: 'buttonLabel',
    defaultValue: defaultButtonLabel,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The time the toast stays on the screen.
  static const timeoutProperty = DuiProperty<Toast, Duration>(
    name: 'timeout',
    defaultValue: defaultTimeout,
  );

  /// The priority of the toast.
  static const priorityProperty = DuiProperty<Toast, ToastPriority>(
    name: 'priority',
    defaultValue: defaultPriority,
  );

  /// The fill of the toast.
  static const backgroundProperty = DuiProperty<Toast, Color>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The color of the frame of the toast.
  static const borderColorProperty = DuiProperty<Toast, Color>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the toast.
  static const borderWidthProperty = DuiProperty<Toast, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the corners of the toast.
  static const cornerRadiusProperty = DuiProperty<Toast, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The smoothing of the corners of the toast.
  ///
  /// A corner with a radius is a quarter of a circle, and the bend of the
  /// curve jumps at the place where the curve meets the side of the toast. A
  /// bigger smoothing makes the corner a curve that goes on without a break
  /// in its bend, the way the squircle of Figma does it.
  ///
  /// The value is a number from zero to one: zero keeps the quarter of a
  /// circle, and one makes the corner a curve that is made of curves alone.
  static const cornerSmoothingProperty = DuiProperty<Toast, double>(
    name: 'cornerSmoothing',
    defaultValue: defaultCornerSmoothing,
    affectsPaint: true,
  );

  /// The room around the content of the toast.
  static const paddingProperty = DuiProperty<Toast, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The look of the body of the toast.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty = DuiProperty<Toast, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  late final Label _titleLabel;
  late final Label _descriptionLabel;
  late final Label _actionLabel;
  late final Label _closeLabel;
  late final Button _actionButton;
  late final Button _closeButton;

  final _buttonPressedHandlers = <void Function(Toast toast)>[];
  final _dismissedHandlers = <void Function(Toast toast)>[];
  void Function(Toast toast)? _dismissHandler;

  @override
  DuiProperty<Toast, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The title of the toast.
  String get title => getValue(titleProperty);
  set title(String value) {
    if (title == value) return;
    setValue(titleProperty, value);
    _titleLabel
      ..text = value
      ..isVisible = value.isNotEmpty;
  }

  /// The description of the toast.
  String get description => getValue(descriptionProperty);
  set description(String value) {
    if (description == value) return;
    setValue(descriptionProperty, value);
    _descriptionLabel
      ..text = value
      ..isVisible = value.isNotEmpty;
  }

  /// The text of the button of the toast.
  String get buttonLabel => getValue(buttonLabelProperty);
  set buttonLabel(String value) {
    if (buttonLabel == value) return;
    setValue(buttonLabelProperty, value);
    _actionLabel.text = value;
    _actionButton.isVisible = value.isNotEmpty;
  }

  /// The time the toast stays on the screen.
  Duration get timeout => getValue(timeoutProperty);
  set timeout(Duration value) => setValue(timeoutProperty, value);

  /// The priority of the toast.
  ///
  /// The priority says how the toast comes into the layer of toasts: a toast
  /// with the normal priority waits for its turn when the stack of the layer
  /// is full, and a toast with the high priority comes at once and takes the
  /// place of the oldest toast of the stack.
  ToastPriority get priority => getValue(priorityProperty);
  set priority(ToastPriority value) => setValue(priorityProperty, value);

  /// The fill of the toast.
  Color get background => getValue(backgroundProperty);
  set background(Color value) => setValue(backgroundProperty, value);

  /// The color of the frame of the toast.
  Color get borderColor => getValue(borderColorProperty);
  set borderColor(Color value) => setValue(borderColorProperty, value);

  /// The width of the frame of the toast.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The radius of the corners of the toast.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the toast that is concentric with the
  /// surface the toast stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The smoothing of the corners of the toast.
  double get cornerSmoothing => getValue(cornerSmoothingProperty);
  set cornerSmoothing(double value) => setValue(cornerSmoothingProperty, value);

  /// The smoothing of the corners that the toast really has.
  ///
  /// The smoothing of a toast without a radius of its own is nothing, for a
  /// corner that is not there cannot be smooth.
  double get resolvedCornerSmoothing {
    if (resolvedCornerRadius <= 0) return 0;
    return cornerSmoothing.clamp(0.0, 1.0);
  }

  /// The room around the content of the toast.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  @override
  EdgeInsets get contentInsets => padding;

  /// The label that holds the title of the toast.
  Label get titleLabel => _titleLabel;

  /// The label that holds the description of the toast.
  Label get descriptionLabel => _descriptionLabel;

  /// The button with the action of the toast.
  ///
  /// The button is hidden when the toast has no text for it.
  Button get actionButton => _actionButton;

  /// The button that closes the toast.
  Button get closeButton => _closeButton;

  /// Whether the toast shows a description.
  bool get hasDescription => _descriptionLabel.isVisible;

  /// Whether the toast shows a button with an action.
  bool get hasAction => _actionButton.isVisible;

  /// Adds a handler that runs when the button of the toast is pressed.
  void addButtonPressedHandler(void Function(Toast toast) handler) =>
      _buttonPressedHandlers.add(handler);

  /// Removes a handler that runs when the button of the toast is pressed.
  void removeButtonPressedHandler(void Function(Toast toast) handler) =>
      _buttonPressedHandlers.remove(handler);

  /// Adds a handler that runs when the toast is taken away.
  void addDismissedHandler(void Function(Toast toast) handler) =>
      _dismissedHandlers.add(handler);

  /// Removes a handler that runs when the toast is taken away.
  void removeDismissedHandler(void Function(Toast toast) handler) =>
      _dismissedHandlers.remove(handler);

  /// Takes the toast away from the overlay that shows it.
  ///
  /// The method does nothing when no overlay shows the toast.
  void dismiss() {
    final handler = _dismissHandler;
    if (handler == null) return;
    handler(this);
  }

  @override
  bool get isFocusable => false;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.group;

  @override
  String get semanticsName => title;

  @override
  Iterable<UIElement> get logicalChildren => [
    _titleLabel,
    _descriptionLabel,
    _actionButton,
    _closeButton,
  ];

  @override
  void removeChild(UIElement child) {
    if (identical(child, _titleLabel)) {
      _titleLabel.isVisible = false;
    } else if (identical(child, _descriptionLabel)) {
      _descriptionLabel.isVisible = false;
    } else if (identical(child, _actionButton)) {
      _actionButton.isVisible = false;
    } else if (identical(child, _closeButton)) {
      _closeButton.isVisible = false;
    }
  }

  @override
  Size measureCore(Size availableSize) {
    final inner = Size(
      (availableSize.width - padding.horizontal).clamp(0, double.infinity),
      (availableSize.height - padding.vertical).clamp(0, double.infinity),
    );
    final closeSize = _closeButton.measure(inner);
    final actionSize = hasAction ? _actionButton.measure(inner) : Size.zero;
    final buttonsWidth =
        closeSize.width +
        (actionSize.width > 0 ? buttonsGap + actionSize.width : 0);
    final textRoom = Size(
      (inner.width - buttonsWidth - buttonGap).clamp(0, double.infinity),
      double.infinity,
    );
    final titleSize = _titleLabel.measure(textRoom);
    final descriptionSize = hasDescription
        ? _descriptionLabel.measure(textRoom)
        : Size.zero;
    final textWidth = math.max(titleSize.width, descriptionSize.width);
    final textHeight =
        titleSize.height +
        (descriptionSize.height > 0 ? textGap + descriptionSize.height : 0);
    final buttonsHeight = math.max(closeSize.height, actionSize.height);

    return Size(
      padding.horizontal + textWidth + buttonGap + buttonsWidth,
      padding.vertical + math.max(textHeight, buttonsHeight),
    );
  }

  @override
  void arrangeCore(Rect finalRect) {
    final inner = finalRect.deflate(padding);
    final closeSize = _closeButton.desiredSize;
    final actionSize = hasAction ? _actionButton.desiredSize : Size.zero;
    final buttonsWidth =
        closeSize.width +
        (actionSize.width > 0 ? buttonsGap + actionSize.width : 0);

    // The text stands at the start of the toast and the buttons at its end.
    final textWidth = (inner.width - buttonsWidth - buttonGap)
        .clamp(0, double.infinity)
        .toDouble();
    final textLeft = isRightToLeft ? inner.right - textWidth : inner.left;
    final buttonsLeft = isRightToLeft ? inner.left : inner.right - buttonsWidth;

    final titleSize = _titleLabel.desiredSize;
    final descriptionSize = hasDescription
        ? _descriptionLabel.desiredSize
        : Size.zero;
    _titleLabel.arrange(
      Rect.fromLTWH(textLeft, inner.top, textWidth, titleSize.height),
    );
    if (hasDescription) {
      _descriptionLabel.arrange(
        Rect.fromLTWH(
          textLeft,
          inner.top + titleSize.height + textGap,
          textWidth,
          descriptionSize.height,
        ),
      );
    }

    final buttonTop = inner.top + (inner.height - closeSize.height) / 2;
    if (hasAction) {
      final actionLeft = isRightToLeft
          ? buttonsLeft + buttonsWidth - actionSize.width
          : buttonsLeft;
      _actionButton.arrange(
        Rect.fromLTWH(
          actionLeft,
          inner.top + (inner.height - actionSize.height) / 2,
          actionSize.width,
          actionSize.height,
        ),
      );
    }
    final closeLeft = isRightToLeft
        ? buttonsLeft
        : buttonsLeft + buttonsWidth - closeSize.width;
    _closeButton.arrange(
      Rect.fromLTWH(closeLeft, buttonTop, closeSize.width, closeSize.height),
    );
  }

  @override
  void renderCore(DrawingContext context) {
    final radius = resolvedCornerRadius;
    paintControlFrame(
      context,
      bounds,
      resolvedLook,
      background,
      borderColor: borderColor,
      borderWidth: borderWidth,
      radiusX: radius,
      radiusY: radius,
      smoothing: resolvedCornerSmoothing,
    );
    _titleLabel.render(context);
    if (hasDescription) _descriptionLabel.render(context);
    if (hasAction) _actionButton.render(context);
    _closeButton.render(context);
  }

  @override
  UIElement? hitTestCore(Point position) {
    if (hasAction) {
      final hit = _actionButton.hitTest(position);
      if (hit != null) return hit;
    }
    final hit = _closeButton.hitTest(position);
    if (hit != null) return hit;
    return null;
  }

  /// The action of the toast was chosen.
  void _action() {
    for (final handler in List<void Function(Toast toast)>.of(
      _buttonPressedHandlers,
    )) {
      handler(this);
    }
  }

  /// The toast was closed with the sign at its end.
  void _close() => dismiss();
}

/// A container that shows the toasts over its content.
///
/// The overlay follows `AdwToastOverlay` of libadwaita: it holds a single main
/// child and shows the toasts over it. The toasts stand in a stack at the
/// bottom of the overlay, in the middle: the newest toast stands at the bottom
/// and the older ones stand above it, so a few toasts are seen at the same
/// time.
///
/// A toast that comes while the stack is full waits in the queue, and the
/// queue moves on when a toast of the stack is gone. A toast with a high
/// priority comes at once even then: it takes the place of the oldest toast
/// of the stack, and that toast waits in the queue.
///
/// Every toast comes up from the lower edge when it appears and goes down the
/// same way when it leaves. The Escape key takes the newest toast away.
final class ToastOverlay extends Control {
  ToastOverlay({UIElement? child}) {
    if (child != null) this.child = child;
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The time the toast needs to come up and to go down.
  static const Duration animationDuration = Duration(milliseconds: 300);

  /// The widest room a toast takes.
  static const double maxToastWidth = 450;

  /// The room between the toast and the edges of the overlay.
  static const defaultToastMargin = EdgeInsets.only(bottom: 12);

  /// The number of the toasts that stand on the screen at the same time.
  static const int defaultMaxVisibleToasts = 3;

  /// The room between the toasts of the stack.
  static const double defaultStackGap = 8;

  UIElement? _child;
  final _stack = <_ToastEntry>[];
  final _queue = <Toast>[];
  final _dismissedHandlers = <void Function(Toast toast)>[];
  Rect? _area;
  EdgeInsets _toastMargin = defaultToastMargin;
  int _maxVisibleToasts = defaultMaxVisibleToasts;
  double _stackGap = defaultStackGap;

  /// The room between the toast and the edges of the overlay.
  ///
  /// The room keeps the toast away from the lower edge of the window, so the
  /// shadow under the card is seen.
  EdgeInsets get toastMargin => _toastMargin;
  set toastMargin(EdgeInsets value) {
    if (_toastMargin == value) return;
    _toastMargin = value;
    invalidateArrange();
  }

  /// The number of the toasts that stand on the screen at the same time.
  ///
  /// A toast that comes while the stack is full waits in the queue, unless it
  /// has a high priority.
  int get maxVisibleToasts => _maxVisibleToasts;
  set maxVisibleToasts(int value) {
    if (value < 1) {
      throw ArgumentError.value(
        value,
        'maxVisibleToasts',
        'The layer shows at least one toast.',
      );
    }
    if (_maxVisibleToasts == value) return;
    _maxVisibleToasts = value;
    _promoteNext();
    invalidateMeasure();
  }

  /// The room between the toasts of the stack.
  ///
  /// The room keeps the toasts of the stack apart from each other.
  double get stackGap => _stackGap;
  set stackGap(double value) {
    if (value < 0) {
      throw ArgumentError.value(value, 'stackGap', 'The room is not negative.');
    }
    if (_stackGap == value) return;
    _stackGap = value;
    invalidateArrange();
  }

  /// The content that stands under the toasts.
  UIElement? get child => _child;
  set child(UIElement? value) {
    if (identical(_child, value)) return;
    if (value != null && value.logicalParent != null) {
      throw StateError('The child already belongs to another parent.');
    }
    final old = _child;
    _child = value;
    old
      ?..attachToParent(null)
      ..mountTo(null);
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// The toast that is shown right now.
  ///
  /// It is the newest toast of the stack.
  Toast? get currentToast => _stack.isEmpty ? null : _stack.first.toast;

  /// The toasts that stand on the screen.
  ///
  /// The list holds the newest toast first, so it goes from the bottom of the
  /// stack to its top.
  List<Toast> get visibleToasts =>
      _stack.map((entry) => entry.toast).toList(growable: false);

  /// The toasts that wait for their turn.
  List<Toast> get queuedToasts => List<Toast>.unmodifiable(_queue);

  /// Whether the overlay shows a toast or waits for one.
  bool get hasToasts => _stack.isNotEmpty || _queue.isNotEmpty;

  /// The share of the way of the toast that is shown.
  ///
  /// The share is zero when the toast is under the lower edge of the overlay
  /// and one when it stands in its place.
  double get showFactor => _stack.isEmpty ? 1 : _stack.first.factor;

  /// Shows a toast over the content.
  ///
  /// The toast comes into the stack at once, when the stack has room for it.
  /// A toast that comes while the stack is full waits in the queue, unless it
  /// has a high priority: such a toast takes the place of the oldest toast of
  /// the stack, and that toast waits in the queue.
  ///
  /// A toast that is shown already begins its time again, and a toast that
  /// waits for its turn moves to the front of its place in the queue, so it
  /// comes as soon as it can.
  void addToast(Toast toast) {
    final entry = _entryOf(toast);
    if (entry != null) {
      // The toast stands on the screen: its time begins again.
      _startTimeout(entry);
      return;
    }
    if (_queue.contains(toast)) {
      // The toast waits for its turn: it comes as soon as it can.
      _queue.remove(toast);
      _bump(toast);
      return;
    }
    toast._dismissHandler = _dismissToast;
    if (_stack.length < _maxVisibleToasts) {
      _show(toast);
      return;
    }
    if (toast.priority == ToastPriority.high) {
      // The toast comes at once and takes the place of the oldest toast of
      // the stack, and that toast waits in the queue.
      final oldest = _stack.last;
      _show(toast);
      _dismissEntry(oldest, toQueue: true);
      return;
    }
    _enqueue(toast);
  }

  /// Takes a toast away.
  ///
  /// A toast that waits for its turn leaves the queue at once, and a toast
  /// that stands on the screen goes down first.
  void dismissToast(Toast toast) {
    final entry = _entryOf(toast);
    if (entry != null) {
      _dismissEntry(entry);
      return;
    }
    if (_queue.remove(toast)) {
      toast._dismissHandler = null;
      _detach(toast);
      _notifyDismissed(toast);
    }
  }

  /// Takes every toast away.
  void dismissAll() {
    final waiting = List<Toast>.of(_queue);
    _queue.clear();
    for (final toast in waiting) {
      toast._dismissHandler = null;
      _detach(toast);
      _notifyDismissed(toast);
    }
    for (final entry in List<_ToastEntry>.of(_stack)) {
      _dismissEntry(entry);
    }
  }

  /// Adds a handler that runs when a toast is taken away.
  void addToastDismissedHandler(void Function(Toast toast) handler) =>
      _dismissedHandlers.add(handler);

  /// Removes a handler that runs when a toast is taken away.
  void removeToastDismissedHandler(void Function(Toast toast) handler) =>
      _dismissedHandlers.remove(handler);

  @override
  bool get isFocusable => false;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.group;

  @override
  Iterable<UIElement> get logicalChildren => [
    if (_child != null) _child!,
    for (final entry in _stack) entry.toast,
  ];

  @override
  void removeChild(UIElement child) {
    if (identical(_child, child)) {
      _child = null;
      return;
    }
    final index = _stack.indexWhere((entry) => identical(entry.toast, child));
    if (index < 0) return;
    final entry = _stack.removeAt(index);
    entry.timer?.cancel();
    entry.timer = null;
    entry.factorAnimation?.stop();
    entry.placeAnimation?.stop();
  }

  @override
  Size measureCore(Size availableSize) {
    final size = _child?.measure(availableSize) ?? Size.zero;
    // The toasts do not take the room of the content: they are measured on
    // their own and stand over it.
    final width = math.min(maxToastWidth, availableSize.width);
    for (final entry in _stack) {
      entry.toast.measure(Size(width, double.infinity));
    }
    return size;
  }

  @override
  void arrangeCore(Rect finalRect) {
    _child?.arrange(finalRect);
    if (_stack.isEmpty) return;
    final area = finalRect.deflate(toastMargin);
    _area = area;
    // The newest toast of the stack stands at the bottom of the overlay and
    // the older ones stand above it.
    var place = area.bottom;
    for (final entry in _stack) {
      final size = entry.toast.desiredSize;
      final width = math.min(size.width, area.width);
      final height = math.min(size.height, area.height);
      entry.height = height;
      final left = area.left + (area.width - width) / 2;
      _moveTo(entry, place);
      // The toast comes up from the lower edge of the overlay.
      final bottom = entry.place + (1 - entry.factor) * height;
      entry.toast.arrange(Rect.fromLTWH(left, bottom - height, width, height));
      place -= height + stackGap;
    }
  }

  @override
  void renderCore(DrawingContext context) {
    _child?.render(context);
    if (_stack.isEmpty) return;
    // The toasts go out of the overlay, so they are cut by the edge of it. The
    // shadow of a toast falls outside of its bounds, so the clip keeps the
    // room that the shadows of the toasts take.
    var reach = 0.0;
    for (final entry in _stack) {
      final margin = entry.toast.subtreePaintMargin;
      if (margin > reach) reach = margin;
    }
    context.pushClipRect(bounds.inflate(reach));
    try {
      // The oldest toast of the stack is drawn first and the newest one
      // stands on top of it.
      for (final entry in _stack.reversed) {
        entry.toast.render(context);
      }
    } finally {
      context.popClip();
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    // The newest toast of the stack stands on top of the others.
    for (final entry in _stack) {
      if (entry.leaving) continue;
      final hit = entry.toast.hitTest(position);
      if (hit != null) return hit;
    }
    return _child?.hitTest(position);
  }

  @override
  void onUnmounted() {
    for (final entry in _stack) {
      entry.timer?.cancel();
      entry.timer = null;
      entry.factorAnimation?.stop();
      entry.placeAnimation?.stop();
    }
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    for (final entry in _stack) {
      entry.timer?.cancel();
      entry.timer = null;
      entry.factorAnimation?.dispose();
      entry.placeAnimation?.dispose();
    }
    super.onDisposed();
  }

  /// Shows a toast and starts its time.
  void _show(Toast toast) {
    final entry = _ToastEntry(toast);
    _stack.insert(0, entry);
    toast
      ..attachToParent(this)
      ..mountTo(window);
    toast._dismissHandler = _dismissToast;
    _measureEntry(entry);
    _startTimeout(entry);
    // The toast begins under the lower edge of the overlay and comes up.
    _animateFactor(entry, 1, from: 0);
    // The toasts that stand above the new one move up to make room for it.
    _updatePlaces();
    invalidateMeasure();
  }

  /// The toast of the stack goes down.
  ///
  /// A toast that waits for its turn again goes to the queue when it is gone.
  void _dismissEntry(_ToastEntry entry, {bool toQueue = false}) {
    if (entry.leaving) return;
    entry.leaving = true;
    entry.toQueue = toQueue;
    entry.timer?.cancel();
    entry.timer = null;
    if (entry.factor <= 0) {
      // The toast is already under the lower edge, so it leaves at once.
      _removeEntry(entry);
      return;
    }
    _animateFactor(entry, 0, from: entry.factor);
  }

  /// A toast is taken away.
  void _dismissToast(Toast toast) => dismissToast(toast);

  /// The toast that went down leaves the overlay.
  void _removeEntry(_ToastEntry entry) {
    if (!_stack.remove(entry)) return;
    final toast = entry.toast;
    entry.timer?.cancel();
    entry.timer = null;
    entry.factorAnimation?.stop();
    entry.placeAnimation?.stop();
    _detach(toast);
    if (entry.toQueue) {
      // The place of the toast belongs to the toast that waits, and the toast
      // itself waits for its turn again.
      _promoteNext();
      _enqueue(toast);
    } else {
      toast._dismissHandler = null;
      _notifyDismissed(toast);
      _promoteNext();
    }
    // The toasts that stand above the toast that is gone move down.
    _updatePlaces();
    invalidateMeasure();
  }

  /// The next toast of the queue comes into the stack.
  void _promoteNext() {
    if (_stack.length >= _maxVisibleToasts) return;
    if (_queue.isEmpty) return;
    _show(_queue.removeAt(0));
  }

  /// Puts a toast into the queue.
  ///
  /// A toast with a high priority stands before the toasts with a normal
  /// priority, so it comes as soon as it can.
  void _enqueue(Toast toast) {
    if (toast.priority == ToastPriority.high) {
      var index = 0;
      while (index < _queue.length &&
          _queue[index].priority == ToastPriority.high) {
        index++;
      }
      _queue.insert(index, toast);
      return;
    }
    _queue.add(toast);
  }

  /// Moves a toast that waits for its turn to the front of its place in the
  /// queue.
  void _bump(Toast toast) {
    _queue.remove(toast);
    if (toast.priority == ToastPriority.high) {
      _queue.insert(0, toast);
      return;
    }
    var index = 0;
    while (index < _queue.length &&
        _queue[index].priority == ToastPriority.high) {
      index++;
    }
    _queue.insert(index, toast);
  }

  /// The toast of the stack that is asked for.
  _ToastEntry? _entryOf(Toast toast) {
    for (final entry in _stack) {
      if (identical(entry.toast, toast)) return entry;
    }
    return null;
  }

  /// The toast leaves the tree of the overlay.
  void _detach(Toast toast) {
    toast
      ..attachToParent(null)
      ..mountTo(null);
  }

  /// The toast is taken away, and the program hears about it.
  void _notifyDismissed(Toast toast) {
    for (final handler in List<void Function(Toast toast)>.of(
      _dismissedHandlers,
    )) {
      handler(toast);
    }
    for (final handler in List<void Function(Toast toast)>.of(
      toast._dismissedHandlers,
    )) {
      handler(toast);
    }
  }

  /// The time of the toast begins.
  void _startTimeout(_ToastEntry entry) {
    entry.timer?.cancel();
    entry.timer = null;
    final timeout = entry.toast.timeout;
    if (timeout <= Duration.zero) return;
    entry.timer = Timer(timeout, () {
      entry.timer = null;
      _dismissEntry(entry);
    });
  }

  /// The toast comes up or goes down.
  void _animateFactor(_ToastEntry entry, double target, {double? from}) {
    entry.factorAnimation?.stop();
    final animation = ValueAnimation(
      duration: animationDuration,
      easing: easeOutCubic,
      onChanged: (value) => _onFactorChanged(entry, value),
    );
    entry.factorAnimation = animation;
    animation.animateTo(target, from: from);
  }

  /// The animation of the toast moved.
  void _onFactorChanged(_ToastEntry entry, double value) {
    entry.factor = value;
    invalidateArrange();
    if (value <= 0 && entry.leaving) {
      _removeEntry(entry);
    }
  }

  /// Moves a toast to the place the stack gives it.
  ///
  /// The toast keeps the place it has for a while and moves to the new one,
  /// so the stack slides instead of jumping.
  void _moveTo(_ToastEntry entry, double target) {
    if (!entry.placed) {
      // The toast comes into the stack and stands in its place at once.
      entry.placed = true;
      entry.place = target;
      entry.target = target;
      return;
    }
    if (entry.target == target) return;
    entry.target = target;
    var animation = entry.placeAnimation;
    if (animation == null) {
      animation = ValueAnimation(
        duration: animationDuration,
        easing: easeOutCubic,
        onChanged: (value) {
          entry.place = value;
          invalidateArrange();
        },
      );
      animation.jumpTo(entry.place);
      entry.placeAnimation = animation;
    }
    animation.animateTo(target);
  }

  /// Counts the places of the toasts of the stack.
  ///
  /// The places are counted before the layout runs, so the toasts start to
  /// move at once, and the layout only corrects them when the room of the
  /// overlay changes.
  void _updatePlaces() {
    final area = _area;
    if (area == null) return;
    var place = area.bottom;
    for (final entry in _stack) {
      _moveTo(entry, place);
      place -= entry.height + stackGap;
    }
  }

  /// Measures the toast of the entry, so the stack knows the room it takes
  /// before the layout runs.
  void _measureEntry(_ToastEntry entry) {
    final area = _area;
    if (area == null) return;
    final toast = entry.toast;
    toast.measure(Size(math.min(maxToastWidth, area.width), double.infinity));
    entry.height = math.min(toast.desiredSize.height, area.height);
  }

  /// The Escape key takes the toast away.
  void _keyDown(Object sender, KeyEventArgs args) {
    if (args.key != 'escape') return;
    final toast = currentToast;
    if (toast == null) return;
    dismissToast(toast);
    args.handled = true;
  }
}

/// A toast of the stack of the layer.
///
/// The entry holds the state of one toast of the stack: the time of the toast,
/// the share of the way it came and the place it stands at.
final class _ToastEntry {
  _ToastEntry(this.toast);

  /// The toast of the entry.
  final Toast toast;

  /// The timer that takes the toast away.
  Timer? timer;

  /// The animation of the way of the toast.
  ValueAnimation? factorAnimation;

  /// The animation of the place of the toast.
  ValueAnimation? placeAnimation;

  /// The share of the way of the toast.
  ///
  /// The share is zero when the toast is under the lower edge of the layer and
  /// one when it stands in its place.
  double factor = 0;

  /// The place the toast stands at right now.
  double place = 0;

  /// The place the stack gives the toast.
  double target = 0;

  /// The height of the toast.
  double height = 0;

  /// Whether the toast stands in the stack already.
  bool placed = false;

  /// Whether the toast goes down.
  bool leaving = false;

  /// Whether the toast waits for its turn again when it goes down.
  bool toQueue = false;
}
