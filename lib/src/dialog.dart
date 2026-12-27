import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'button.dart';
import 'control_look.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'label.dart';
import 'properties.dart';
import 'scale.dart';
import 'state_value.dart';
import 'ui_element.dart';

/// The answer of a dialog.
enum DialogResult {
  /// The program accepted the action of the dialog.
  ok,

  /// The program refused the action of the dialog.
  cancel,

  /// The program accepted the action of the dialog.
  yes,

  /// The program refused the action of the dialog.
  no,

  /// The dialog was closed without an answer.
  close,
}

/// The text of the button of an answer.
extension DialogResultLabel on DialogResult {
  /// The name of the answer on the button of it.
  String get label => switch (this) {
    DialogResult.ok => 'OK',
    DialogResult.cancel => 'Cancel',
    DialogResult.yes => 'Yes',
    DialogResult.no => 'No',
    DialogResult.close => 'Close',
  };
}

/// The layer of a window that holds the open dialog.
///
/// The layer stands above the content of the window and above the popup. A
/// dialog is modal: the layer takes the clicks that fall outside of the
/// dialog, so the content under the dialog does not react to them, and the
/// content under the dialog is dimmed.
///
/// The layer is not a part of the tree of the content: the window keeps it
/// aside, measures it over the whole window and draws it over everything else.
final class DialogLayer extends Control {
  DialogLayer() {
    // The layer takes part in the layout and in the drawing only while a
    // dialog stands on the screen.
    isVisible = false;
  }

  /// The color of the veil over the content of the window.
  static const defaultDimColor = Color(0x33000000);

  UIElement? _content;
  Control? _focusBeforeOpen;

  /// The dialog that stands on the screen, if there is one.
  UIElement? get content => _content;

  /// Whether a dialog stands on the screen.
  bool get isOpen => _content != null;

  /// The rectangle the dialog occupies.
  Rect get dialogRect => _content?.bounds ?? Rect.zero;

  /// The color of the veil over the content of the window.
  Color get dimColor => defaultDimColor;

  /// Shows the dialog over the content of the window.
  ///
  /// The dialog takes the focus, and the focus goes back to the control that
  /// had it when the dialog goes away.
  void open(UIElement content) {
    if (content.logicalParent != null) {
      throw StateError('The dialog already belongs to another parent.');
    }
    _content
      ?..attachToParent(null)
      ..mountTo(null);
    _content = content;
    content
      ..attachToParent(this)
      ..mountTo(window);
    isVisible = true;
    invalidateMeasure();
    _focusBeforeOpen = window?.focusedElement;
    if (content is Control) content.focus();
  }

  /// Takes the dialog away.
  void close() {
    final content = _content;
    if (content == null) return;
    _content = null;
    content
      ..attachToParent(null)
      ..mountTo(null);
    isVisible = false;
    invalidateMeasure();
    final previous = _focusBeforeOpen;
    _focusBeforeOpen = null;
    if (previous != null && previous.isMounted) previous.focus();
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
    final size = content.desiredSize;
    // The dialog stands in the middle of the window.
    final width = size.width > finalRect.width ? finalRect.width : size.width;
    final height = size.height > finalRect.height
        ? finalRect.height
        : size.height;
    content.arrange(
      Rect.fromLTWH(
        finalRect.left + (finalRect.width - width) / 2,
        finalRect.top + (finalRect.height - height) / 2,
        width,
        height,
      ),
    );
  }

  @override
  void renderCore(DrawingContext context) {
    final content = _content;
    if (content == null) return;
    // The veil over the content of the window: the dialog is modal, so the
    // content under it is quiet.
    context.drawRect(bounds, Paint(dimColor));
    content.render(context);
  }

  @override
  UIElement? hitTestCore(Point position) {
    final content = _content;
    if (content == null) return null;
    if (!content.bounds.contains(position)) return null;
    return content.hitTest(position);
  }
}

/// A modal dialog over the content of a window.
///
/// The dialog holds a title, a body and the buttons of the answer. It lives
/// inside the window: the content of the window is dimmed under it and does
/// not react to the clicks, and the Escape key closes the dialog.
///
/// The dialog is not a part of the tree of the content: the program shows it
/// with [show] and waits for the answer.
final class Dialog extends Control with ControlLookMixin<Dialog> {
  Dialog({String title = '', UIElement? content}) {
    setValue(titleProperty, title);
    _titleLabel = Label(text: title)..addCssClass('title');
    _content = content;
    content?.attachToParent(this);
    // The dialog keeps the keyboard inside itself, so the Tab walks through
    // the controls of the dialog and not through the content under it.
    isFocusScope = true;
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The title of a dialog that says nothing.
  static const defaultTitle = '';

  /// The size of the font of the title of a dialog.
  static const defaultTitleFontSize = 16.0;

  /// The fill of a dialog.
  static const defaultBackground = StateValue.constant(Color(0xFFFFFFFF));

  /// The color of the frame of a dialog.
  static const defaultBorderColor = StateValue.constant(Color(0x1F000000));

  /// The width of the frame of a dialog.
  static const defaultBorderWidth = 1.0;

  /// The radius of the corners of the dialog.
  static const defaultCornerRadius = 12.0;

  /// The smoothing of the corners of a dialog.
  static const defaultCornerSmoothing = 0.0;

  /// The room around the parts of a dialog.
  static const defaultPadding = EdgeInsets.all(16);

  /// The room between the parts of a dialog.
  static const defaultGap = 12.0;

  /// The room between the buttons of a dialog.
  static const defaultButtonGap = 8.0;

  /// The title of the dialog.
  static const titleProperty = DuiProperty<Dialog, String>(
    name: 'title',
    defaultValue: defaultTitle,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the title of the dialog.
  static const titleFontSizeProperty = DuiProperty<Dialog, double>(
    name: 'titleFontSize',
    defaultValue: defaultTitleFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The fill of the dialog.
  static const backgroundProperty = DuiProperty<Dialog, StateValue<Color>>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The color of the frame of the dialog.
  static const borderColorProperty = DuiProperty<Dialog, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the dialog.
  static const borderWidthProperty = DuiProperty<Dialog, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the corners of the dialog.
  static const cornerRadiusProperty = DuiProperty<Dialog, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsPaint: true,
  );

  /// The smoothing of the corners of the dialog.
  ///
  /// A corner with a radius is a quarter of a circle, and the bend of the
  /// curve jumps at the place where the curve meets the side of the dialog.
  /// A bigger smoothing makes the corner a curve that goes on without a break
  /// in its bend, the way the squircle of Figma does it, so a dialog of a
  /// large radius looks softer.
  ///
  /// The value is a number from zero to one: zero keeps the quarter of a
  /// circle, and one makes the corner a curve that is made of curves alone.
  static const cornerSmoothingProperty = DuiProperty<Dialog, double>(
    name: 'cornerSmoothing',
    defaultValue: defaultCornerSmoothing,
    affectsPaint: true,
  );

  /// The room around the parts of the dialog.
  static const paddingProperty = DuiProperty<Dialog, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The room between the parts of the dialog.
  static const gapProperty = DuiProperty<Dialog, double>(
    name: 'gap',
    defaultValue: defaultGap,
    affectsMeasure: true,
    scale: ScaleKind.spacing,
  );

  /// The look of the body of the dialog.
  static const lookProperty = DuiProperty<Dialog, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  late final Label _titleLabel;
  UIElement? _content;
  late final _buttons = _DialogButtons(this);
  Completer<DialogResult>? _completer;
  DialogLayer? _layer;
  DialogResult? _result;
  final _closedHandlers = <void Function(Dialog dialog)>[];

  @override
  DuiProperty<Dialog, StateValue<ControlLook>> get lookPropertyOf =>
      lookProperty;

  /// The title of the dialog.
  String get title => getValue(titleProperty);
  set title(String value) {
    if (title == value) return;
    setValue(titleProperty, value);
    _titleLabel.text = value;
    invalidateMeasure();
  }

  /// The size of the font of the title of the dialog.
  double get titleFontSize => getValue(titleFontSizeProperty);
  set titleFontSize(double value) {
    if (titleFontSize == value) return;
    setValue(titleFontSizeProperty, value);
    invalidateMeasure();
  }

  /// The fill of the dialog.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The fill of the dialog that fits the state of it right now.
  Color get resolvedBackground =>
      background.resolve(state) ??
      defaultBackground.resolve(state) ??
      const Color(0xFFFFFFFF);

  /// The color of the frame of the dialog.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame that fits the state of the dialog right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      const Color(0x1F000000);

  /// The width of the frame of the dialog.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The radius of the corners of the dialog.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the dialog that is concentric with the
  /// surface the dialog stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The smoothing of the corners of the dialog.
  double get cornerSmoothing => getValue(cornerSmoothingProperty);
  set cornerSmoothing(double value) => setValue(cornerSmoothingProperty, value);

  /// The smoothing of the corners that the dialog really has.
  ///
  /// The smoothing of a dialog without a radius of its own is nothing, for a
  /// corner that is not there cannot be smooth.
  double get resolvedCornerSmoothing {
    if (resolvedCornerRadius <= 0) return 0;
    return cornerSmoothing.clamp(0.0, 1.0);
  }

  @override
  EdgeInsets get contentInsets => padding;

  /// The room around the parts of the dialog.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  /// The room between the parts of the dialog.
  double get gap => getValue(gapProperty);
  set gap(double value) {
    if (gap == value) return;
    setValue(gapProperty, value);
    invalidateMeasure();
  }

  /// The body of the dialog.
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

  /// The buttons of the answer at the end of the dialog.
  List<Button> get buttons => _buttons;

  /// The answer of the closed dialog.
  DialogResult? get result => _result;

  /// Whether the dialog stands on the screen.
  bool get isOpen => _layer?.isOpen ?? false;

  /// Shows the dialog over the content of the window and waits for the answer.
  ///
  /// The window is the window of the dialog when the dialog lives in a tree,
  /// and the window that the program names otherwise. The method throws when
  /// there is no window to show the dialog in.
  Future<DialogResult> show({WindowHost? window}) {
    final host = window ?? this.window;
    final layer = host?.dialogLayer;
    if (host == null || layer == null) {
      throw StateError('The dialog needs a window to be shown in.');
    }
    final completer = Completer<DialogResult>();
    _completer = completer;
    _layer = layer;
    layer.open(this);
    return completer.future;
  }

  /// Takes the dialog away with the answer.
  void close(DialogResult result) {
    final layer = _layer;
    if (layer == null) return;
    _layer = null;
    _result = result;
    layer.close();
    final completer = _completer;
    _completer = null;
    completer?.complete(result);
    for (final handler in List<void Function(Dialog dialog)>.of(
      _closedHandlers,
    )) {
      handler(this);
    }
  }

  /// Adds a handler that runs when the dialog is taken away.
  void addClosedHandler(void Function(Dialog dialog) handler) =>
      _closedHandlers.add(handler);

  /// Removes a handler that runs when the dialog is taken away.
  void removeClosedHandler(void Function(Dialog dialog) handler) =>
      _closedHandlers.remove(handler);

  @override
  bool get isFocusable => true;

  @override
  Iterable<UIElement> get logicalChildren => [
    if (title.isNotEmpty) _titleLabel,
    if (_content != null) _content!,
    ..._buttons,
  ];

  @override
  void removeChild(UIElement child) {
    if (identical(child, _content)) {
      _content = null;
      return;
    }
    for (final button in List<Button>.of(_buttons)) {
      if (identical(button, child)) {
        _buttons.remove(button);
        return;
      }
    }
  }

  @override
  void onMounted() {
    super.onMounted();
    _content?.mountTo(window);
  }

  @override
  Size measureCore(Size availableSize) {
    final inner = Size(
      (availableSize.width - padding.horizontal).clamp(0, double.infinity),
      (availableSize.height - padding.vertical).clamp(0, double.infinity),
    );
    final titleSize = _titleLabel.measure(inner);
    final contentSize = _content?.measure(inner) ?? Size.zero;
    final buttonsSize = _measureButtons(inner);
    final hasTitle = title.isNotEmpty;
    final hasContent = _content != null;
    final hasButtons = _buttons.isNotEmpty;
    final width = math.max(
      titleSize.width,
      math.max(contentSize.width, buttonsSize.width),
    );
    var height = 0.0;
    if (hasTitle) height += titleSize.height;
    if (hasContent) height += contentSize.height + (hasTitle ? gap : 0);
    if (hasButtons) {
      height += buttonsSize.height + (hasTitle || hasContent ? gap : 0);
    }
    return Size(padding.horizontal + width, padding.vertical + height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final inner = finalRect.deflate(padding);
    var top = inner.top;
    if (title.isNotEmpty) {
      final titleSize = _titleLabel.desiredSize;
      _titleLabel.arrange(
        Rect.fromLTWH(inner.left, top, inner.width, titleSize.height),
      );
      top += titleSize.height + gap;
    }
    final content = _content;
    if (content != null) {
      final size = content.desiredSize;
      content.arrange(Rect.fromLTWH(inner.left, top, inner.width, size.height));
      top += size.height + gap;
    }
    // The buttons stand at the end of the dialog.
    var cursor = isRightToLeft ? inner.left : inner.right;
    for (final button in _buttons.reversed) {
      final size = button.desiredSize;
      final left = isRightToLeft ? cursor : cursor - size.width;
      button.arrange(Rect.fromLTWH(left, top, size.width, size.height));
      cursor = isRightToLeft
          ? cursor + size.width + defaultButtonGap
          : cursor - size.width - defaultButtonGap;
    }
  }

  @override
  void renderCore(DrawingContext context) {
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
    if (title.isNotEmpty) _titleLabel.render(context);
    _content?.render(context);
    for (final button in _buttons) {
      button.render(context);
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    // The last child of the dialog stands above the others, so it is checked
    // first: the buttons of the answer are at the end of the dialog.
    for (final child in logicalChildren.toList().reversed) {
      final hit = child.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  /// The room that the buttons of the dialog take.
  Size _measureButtons(Size room) {
    var width = 0.0;
    var height = 0.0;
    for (final button in _buttons) {
      final size = button.measure(room);
      width += size.width;
      height = math.max(height, size.height);
    }
    if (_buttons.length > 1) width += defaultButtonGap * (_buttons.length - 1);
    return Size(width, height);
  }

  /// The Escape key closes the dialog without an answer.
  void _keyDown(Object sender, KeyEventArgs args) {
    if (args.key != 'escape') return;
    close(DialogResult.close);
    args.handled = true;
  }
}

/// A dialog with a message and the buttons of the answer.
///
/// The message box is the dialog of the questions of the program: it holds the
/// text of the question and the answers, and every answer is a button that
/// closes the dialog with its own result.
final class MessageBox extends Dialog {
  MessageBox({
    super.title = '',
    String message = '',
    List<DialogResult> buttons = const [DialogResult.ok],
  }) {
    _message = Label(text: message);
    content = _message;
    for (final result in buttons) {
      this.buttons.add(
        Button(
          content: Label(text: result.label),
          onClick: () => close(result),
        ),
      );
    }
  }

  /// The text of a message box that says nothing.
  static const defaultMessage = '';

  late final Label _message;

  /// The text of the question.
  String get message => _message.text;
  set message(String value) => _message.text = value;
}

/// The buttons of the answer of a dialog.
///
/// The list keeps the buttons of the dialog in the tree of the dialog: a button
/// that is added to the list is mounted with the dialog, and a button that is
/// taken out leaves the window.
final class _DialogButtons extends ListBase<Button> {
  _DialogButtons(this.owner);

  final Dialog owner;
  final _items = <Button>[];

  @override
  int get length => _items.length;

  @override
  set length(int newLength) {
    if (newLength < 0) throw RangeError.value(newLength, 'newLength');
    if (newLength < _items.length) {
      while (_items.length > newLength) {
        removeAt(_items.length - 1);
      }
      return;
    }
    if (newLength == _items.length) return;
    throw UnsupportedError(
      'Add buttons explicitly instead of extending length.',
    );
  }

  @override
  Button operator [](int index) => _items[index];

  @override
  void operator []=(int index, Button value) {
    final old = _items[index];
    if (identical(old, value)) return;
    _prepare(value);
    _items[index] = value;
    old
      ..attachToParent(null)
      ..mountTo(null);
    owner.invalidateMeasure();
  }

  @override
  void add(Button element) {
    _prepare(element);
    _items.add(element);
    owner.invalidateMeasure();
  }

  @override
  void insert(int index, Button element) {
    _prepare(element);
    _items.insert(index, element);
    owner.invalidateMeasure();
  }

  @override
  Button removeAt(int index) {
    final element = _items.removeAt(index);
    element
      ..attachToParent(null)
      ..mountTo(null);
    owner.invalidateMeasure();
    return element;
  }

  @override
  void clear() {
    for (final element in _items) {
      element
        ..attachToParent(null)
        ..mountTo(null);
    }
    _items.clear();
    owner.invalidateMeasure();
  }

  void _prepare(Button element) {
    if (element.isDisposed) {
      throw StateError('A disposed button cannot be added to the dialog.');
    }
    if (element.logicalParent != null) {
      throw StateError('The button already belongs to another parent.');
    }
    element
      ..attachToParent(owner)
      ..mountTo(owner.window);
  }
}
