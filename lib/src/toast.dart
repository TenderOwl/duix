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
import 'semantics.dart';
import 'state_value.dart';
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
  }) {
    setValue(titleProperty, title);
    setValue(descriptionProperty, description);
    setValue(buttonLabelProperty, buttonLabel);
    setValue(timeoutProperty, timeout);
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

  /// The room around the content of a toast.
  static const defaultPadding = EdgeInsets.all(12);

  /// The title of a toast.
  static const defaultTitle = '';

  /// The description of a toast.
  static const defaultDescription = '';

  /// The text of the button of a toast.
  static const defaultButtonLabel = '';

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

  /// The room around the content of the toast.
  static const paddingProperty = DuiProperty<Toast, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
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

  /// The room around the content of the toast.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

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
    final radius = cornerRadius;
    paintControlBody(
      context,
      bounds,
      resolvedLook,
      background,
      radiusX: radius,
      radiusY: radius,
    );
    final width = borderWidth;
    if (width > 0) {
      context.drawRoundedRect(
        bounds,
        radius,
        radius,
        Paint(borderColor, strokeWidth: width),
      );
    }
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
/// child and shows the toasts over it, one at a time. A toast that comes while
/// another one is shown waits in the queue, and the queue moves on when the
/// toast is gone.
///
/// The toast stands at the bottom of the overlay, in the middle, and comes up
/// from the lower edge when it appears. The Escape key takes the toast away.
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

  UIElement? _child;
  Toast? _current;
  Toast? _leaving;
  final _queue = <Toast>[];
  final _dismissedHandlers = <void Function(Toast toast)>[];
  ValueAnimation? _animation;
  Timer? _timeout;
  double _factor = 1;
  EdgeInsets _toastMargin = defaultToastMargin;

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
  Toast? get currentToast => _current;

  /// The toasts that wait for their turn.
  List<Toast> get queuedToasts => List<Toast>.unmodifiable(_queue);

  /// Whether the overlay shows a toast or waits for one.
  bool get hasToasts => _current != null || _queue.isNotEmpty;

  /// The share of the way of the toast that is shown.
  ///
  /// The share is zero when the toast is under the lower edge of the overlay
  /// and one when it stands in its place.
  double get showFactor => _factor;

  /// Shows a toast over the content.
  ///
  /// A toast that comes while another one is shown waits in the queue. A
  /// toast that waits for its turn moves to the head of the queue, so it
  /// comes as soon as it can. A toast that is shown already begins its time
  /// again.
  void addToast(Toast toast) {
    if (identical(_current, toast)) {
      _startTimeout(toast);
      return;
    }
    _queue.remove(toast);
    if (_current != null) {
      _queue.insert(0, toast);
      return;
    }
    _show(toast);
  }

  /// Takes a toast away.
  ///
  /// A toast that waits for its turn leaves the queue at once, and a toast
  /// that is shown goes down first.
  void dismissToast(Toast toast) {
    if (identical(_current, toast)) {
      _dismissCurrent();
      return;
    }
    if (_queue.remove(toast)) {
      _notifyDismissed(toast);
    }
  }

  /// Takes every toast away.
  void dismissAll() {
    final waiting = List<Toast>.of(_queue);
    _queue.clear();
    for (final toast in waiting) {
      _notifyDismissed(toast);
    }
    final current = _current;
    if (current != null) {
      _dismissCurrent();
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
    if (_current != null) _current!,
  ];

  @override
  void removeChild(UIElement child) {
    if (identical(_child, child)) {
      _child = null;
      return;
    }
    if (identical(_current, child)) {
      _current = null;
    }
  }

  @override
  Size measureCore(Size availableSize) {
    final size = _child?.measure(availableSize) ?? Size.zero;
    final toast = _current;
    if (toast != null) {
      // The toast does not take the room of the content: it is measured on
      // its own and stands over it.
      toast.measure(
        Size(math.min(maxToastWidth, availableSize.width), double.infinity),
      );
    }
    return size;
  }

  @override
  void arrangeCore(Rect finalRect) {
    _child?.arrange(finalRect);
    final toast = _current;
    if (toast == null) return;
    final area = finalRect.deflate(toastMargin);
    final size = toast.desiredSize;
    final width = math.min(size.width, area.width);
    final height = math.min(size.height, area.height);
    final left = area.left + (area.width - width) / 2;
    // The toast comes up from the lower edge of the overlay.
    final top = area.bottom - height + (1 - _factor) * height;
    toast.arrange(Rect.fromLTWH(left, top, width, height));
  }

  @override
  void renderCore(DrawingContext context) {
    _child?.render(context);
    final toast = _current;
    if (toast == null) return;
    // The toast goes out of the overlay, so it is cut by the edge of it.
    context.pushClipRect(bounds);
    try {
      toast.render(context);
    } finally {
      context.popClip();
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    final toast = _current;
    if (toast != null) {
      final hit = toast.hitTest(position);
      if (hit != null) return hit;
    }
    return _child?.hitTest(position);
  }

  @override
  void onUnmounted() {
    _timeout?.cancel();
    _timeout = null;
    _animation?.stop();
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    _timeout?.cancel();
    _timeout = null;
    _animation?.dispose();
    _animation = null;
    super.onDisposed();
  }

  /// Shows a toast and starts its time.
  void _show(Toast toast) {
    _current = toast;
    toast
      ..attachToParent(this)
      ..mountTo(window);
    toast._dismissHandler = _dismissToast;
    _startTimeout(toast);
    // The toast begins under the lower edge of the overlay and comes up.
    _factor = 0;
    _animateTo(1, from: 0);
    invalidateMeasure();
  }

  /// The toast that is shown goes down.
  void _dismissCurrent() {
    final toast = _current;
    if (toast == null) return;
    _timeout?.cancel();
    _timeout = null;
    _leaving = toast;
    if (_factor <= 0) {
      // The toast is already under the lower edge, so it leaves at once.
      _removeLeaving();
      return;
    }
    _animateTo(0, from: _factor);
  }

  /// A toast is taken away.
  void _dismissToast(Toast toast) {
    if (identical(_current, toast)) {
      _dismissCurrent();
      return;
    }
    if (_queue.remove(toast)) {
      _notifyDismissed(toast);
    }
  }

  /// The toast that went down leaves the overlay.
  void _removeLeaving() {
    final toast = _leaving;
    if (toast == null) return;
    _leaving = null;
    if (identical(_current, toast)) _current = null;
    toast._dismissHandler = null;
    toast
      ..attachToParent(null)
      ..mountTo(null);
    _notifyDismissed(toast);
    _showNext();
    invalidateMeasure();
  }

  /// The next toast of the queue comes up.
  void _showNext() {
    if (_current != null || _queue.isEmpty) return;
    _show(_queue.removeAt(0));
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
  void _startTimeout(Toast toast) {
    _timeout?.cancel();
    _timeout = null;
    final timeout = toast.timeout;
    if (timeout <= Duration.zero) return;
    _timeout = Timer(timeout, () {
      _timeout = null;
      dismissToast(toast);
    });
  }

  /// The toast moves.
  void _animateTo(double target, {double? from}) {
    _animation?.stop();
    final animation = ValueAnimation(
      duration: animationDuration,
      easing: easeOutCubic,
      onChanged: _onAnimation,
    );
    _animation = animation;
    animation.animateTo(target, from: from);
  }

  /// The animation of the toast moved.
  void _onAnimation(double value) {
    _factor = value;
    invalidateArrange();
    if (value <= 0 && _leaving != null) {
      _removeLeaving();
    }
  }

  /// The Escape key takes the toast away.
  void _keyDown(Object sender, KeyEventArgs args) {
    if (args.key != 'escape') return;
    final toast = _current;
    if (toast == null) return;
    dismissToast(toast);
    args.handled = true;
  }
}
