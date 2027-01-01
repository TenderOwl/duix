import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'control_look.dart';
import 'controllers/event_controller.dart';
import 'css.dart';
import 'cursor.dart';
import 'dialog.dart';
import 'drawing.dart';
import 'drawable_image.dart';
import 'ellipsize.dart';
import 'events.dart';
import 'file_dialog.dart';
import 'file_reader.dart';
import 'focus_decoration.dart';
import 'geometry.dart';
import 'hotkey.dart';
import 'icon_theme.dart';
import 'observable.dart';
import 'popup.dart';
import 'platform.dart';
import 'properties.dart';
import 'scale.dart';
import 'semantics.dart';
import 'size_request.dart';
import 'state_value.dart';
import 'styles.dart';
import 'text_layout.dart';
import 'transform.dart';
import 'theme.dart';
import 'tooltip.dart';
import 'widget_state.dart';

/// Called when the window takes a new size.
typedef SizeChangedListener = void Function(Size size);

abstract interface class WindowHost {
  void requestFrame();
  bool requestFocus(Control control);
  void validateFocus() {}

  /// The size of the content of the window.
  Size get logicalSize;

  /// The registry of the hotkeys of the window.
  ///
  /// A key press that nothing else handled runs the command of the hotkey.
  HotkeyRegistry get hotkeys;

  /// The registry of the hotkeys of the application of the window.
  ///
  /// The registry is null when the window does not belong to an application.
  /// The window looks at its own registry first and at the registry of the
  /// application then: the hotkeys of the application work in every window of
  /// the program.
  HotkeyRegistry? get applicationHotkeys;

  /// The theme of the icons of the window.
  ///
  /// The theme holds the named icons of the window: a control that asks for an
  /// icon by its name gets the picture of it from here. The window looks at
  /// its own theme first and at the theme of the application then.
  IconTheme get iconTheme;

  /// The markup of the icon of the name and of the weight.
  ///
  /// The method gives null when the theme of the window and the theme of the
  /// application have no icon of that name.
  String? iconMarkup(String name, {IconWeight weight = IconWeight.regular});

  /// Adds a listener that hears about the change of the hotkeys of the window.
  ///
  /// The listener is called when the bindings of the registry of the window or
  /// of the registry of the application change.
  void addHotkeyListener(VoidListener listener) {}

  /// Takes the listener off the window.
  void removeHotkeyListener(VoidListener listener) {}

  /// Adds a listener that hears about the new size of the window.
  ///
  /// The listener is called when the window takes a new size. A host that
  /// never changes the size of the window ignores the listener.
  void addSizeChangedListener(SizeChangedListener listener) {}

  /// Takes the listener off the window.
  void removeSizeChangedListener(SizeChangedListener listener) {}

  /// Adds the region of an element that changed to the damaged region of the
  /// window.
  ///
  /// The frame repaints only the damaged region, so an animation of a small
  /// control does not repaint the whole window. A host that paints the whole
  /// window every frame ignores the region.
  void addPaintDamage(UIElement element) {}

  /// Marks the whole window as damaged.
  ///
  /// The next frame repaints the whole window. A host that paints the whole
  /// window every frame ignores the mark.
  void addFullDamage() {}

  /// The region of the window that the frame paints.
  ///
  /// The value is null when the frame paints the whole window. An element
  /// that stands outside of the region keeps the pixels of the last frame, so
  /// the frame does not paint it again.
  Rect? get frameDamage => null;

  /// Whether the paint of the frame that is being built is still ahead.
  ///
  /// A change that happens before the paint of the frame is taken by that
  /// paint, so the frame needs no other one. A change that happens while the
  /// frame is painted needs a frame of its own. A host that paints the whole
  /// window every frame takes every change itself.
  bool get isFramePaintPending => false;

  /// The layer of the window that holds the open popup.
  PopupLayer get overlay;

  /// The layer of the window that holds the shown hint.
  ///
  /// The layer is null when the window has no layer of its own, so a hint that
  /// belongs to an element of the window does not come.
  TooltipLayer? get tooltipLayer => null;

  /// The layer of the window that holds the open dialog.
  ///
  /// The layer is null when the window has no layer of its own, so a dialog
  /// cannot be shown in it.
  DialogLayer? get dialogLayer => null;

  UIElement? get rootElement => null;
  Control? get focusedElement => null;
  TextLayoutFactory get textLayoutFactory;

  /// The factory that decodes pictures for the window.
  ///
  /// A window without an image backend cannot decode a PNG, so a control that
  /// needs a picture has none.
  ImageFactory get imageFactory;

  /// The reader that reads the files of the window.
  ///
  /// A window without a file backend cannot read files, so a control that
  /// needs the contents of a file gets an error.
  FileReader get fileReader;

  double get displayScale;
  bool capturePointer(UIElement element) => false;
  void releasePointer(UIElement element) {}
  bool hasPointerCapture(UIElement element) => false;
  void startTextInput(Control control) {}
  void stopTextInput(Control control) {}
  void updateTextInputArea(Control control, Rect area, double cursorX) {}
  String? readClipboardText() => null;
  bool writeClipboardText(String text) => false;
  bool hasClipboardData(String mimeType) => false;
  Uint8List? readClipboardData(String mimeType) => null;
  bool writeClipboardData(Map<String, List<int>> formats) => false;
  List<String> readClipboardMimeTypes() => const <String>[];
  bool clearClipboard() => false;
  Future<String?> showOpenFileDialog({
    String? title,
    String? initialDirectory,
    List<FileDialogFilter> filters = const [],
  }) => Future<String?>.value();
  Future<String?> showSaveFileDialog({
    String? title,
    String? initialDirectory,
    String? defaultName,
    List<FileDialogFilter> filters = const [],
  }) => Future<String?>.value();

  /// Hides the window in the taskbar of the system.
  void minimize() {}

  /// Takes the whole screen of the display the window stands on.
  void maximize() {}

  /// Gives the window the size it had before it took the whole screen.
  void restore() {}

  /// Whether the window takes the whole screen of the display it stands on.
  bool get isMaximized => false;

  /// Closes the window.
  ///
  /// The window asks the program first, so a window that holds changes that
  /// are not saved may stay.
  bool close() => true;

  /// The family of the system the program runs on.
  ///
  /// The controls of the window take their look from it: the buttons of the
  /// window stand on the left of the title bar on macOS and on the right on
  /// Windows.
  PlatformFamily get platform => PlatformFamily.other;

  /// The regions of the window that the user may drag the window by.
  ///
  /// The regions stand in the units of the content of the window, and the
  /// title bar of the program names the parts of itself that the pointer takes
  /// the window with.
  List<Rect> get dragRegions => const [];
  set dragRegions(List<Rect> value) {}
}

abstract class UIElement extends PropertyOwner implements CssTarget, EventHost {
  /// The width that the frame adds around the bounds of a changed element.
  ///
  /// A control paints a shadow and a halo outside of its bounds, so the
  /// damaged region of the frame is wider than the element itself.
  static const double damageMargin = 24;

  static const dataContextProperty = DuiProperty<UIElement, Object?>(
    name: 'dataContext',
    defaultValue: null,
  );
  static const styleProperty = DuiProperty<UIElement, Style<dynamic>?>(
    name: 'style',
    defaultValue: null,
  );
  static const flowDirectionProperty = DuiProperty<UIElement, FlowDirection>(
    name: 'flowDirection',
    defaultValue: FlowDirection.leftToRight,
    affectsMeasure: true,
    affectsArrange: true,
  );
  static const ellipsizeProperty = DuiProperty<UIElement, Ellipsize>(
    name: 'ellipsize',
    defaultValue: Ellipsize.none,
    affectsMeasure: true,
  );
  static const cursorProperty = DuiProperty<UIElement, Cursor>(
    name: 'cursor',
    defaultValue: Cursor.arrow,
  );

  /// The change of the drawing of the element.
  static const renderTransformProperty = DuiProperty<UIElement, Transform?>(
    name: 'renderTransform',
    defaultValue: null,
    affectsPaint: true,
  );

  /// The point of the plane that stays where it is when the drawing
  /// changes.
  static const renderTransformOriginProperty = DuiProperty<UIElement, Point?>(
    name: 'renderTransformOrigin',
    defaultValue: null,
    affectsPaint: true,
  );
  static const themeProperty = DuiProperty<UIElement, Theme?>(
    name: 'theme',
    defaultValue: null,
  );

  /// The id of the element in the stylesheet of CSS.
  ///
  /// The id names the element in a rule of CSS: the rule `#buyButton` reaches
  /// the element that holds this id, and no other element.
  static const styleIdProperty = DuiProperty<UIElement, String?>(
    name: 'styleId',
    defaultValue: null,
  );

  /// The classes of the element in the stylesheet of CSS.
  ///
  /// A class names a group of elements: the rule `.danger` reaches every
  /// element that holds this class.
  static const cssClassesProperty = DuiProperty<UIElement, List<String>>(
    name: 'cssClasses',
    defaultValue: <String>[],
  );

  /// The class of CSS that names an element that cannot be used.
  ///
  /// The class is the way a theme reaches the text and the icon of a control
  /// that is out of use: the rule `.is-disabled label` gives the label inside
  /// a disabled control the muted color of the theme. The state of an element
  /// belongs to the element itself, so the label inside a disabled button
  /// still holds the state of a control that can be used; the class tells the
  /// theme that the whole control is out of use.
  static const disabledCssClass = 'is-disabled';

  static const previewPointerDown = RoutedEvent<PointerEventArgs>(
    'previewPointerDown',
    RoutingStrategy.tunnel,
  );
  static const pointerDown = RoutedEvent<PointerEventArgs>(
    'pointerDown',
    RoutingStrategy.bubble,
  );
  static const pointerMove = RoutedEvent<PointerEventArgs>(
    'pointerMove',
    RoutingStrategy.bubble,
  );
  static const pointerUp = RoutedEvent<PointerEventArgs>(
    'pointerUp',
    RoutingStrategy.bubble,
  );

  /// The pointer came over the element.
  ///
  /// The event goes to the element alone: the pointer came over the element
  /// and over the way of that element to the root of the tree, so every
  /// element of the way says that the pointer is over it and each of them
  /// gets an event of its own. The state of the pointer over the control
  /// ([Control.isPointerOver]) is already true when the event comes.
  static const pointerEnter = RoutedEvent<PointerEventArgs>(
    'pointerEnter',
    RoutingStrategy.direct,
  );

  /// The pointer left the element.
  ///
  /// The event goes to the element alone, like the event of the pointer that
  /// came over the element. The state of the pointer over the control
  /// ([Control.isPointerOver]) is already false when the event comes.
  static const pointerLeave = RoutedEvent<PointerEventArgs>(
    'pointerLeave',
    RoutingStrategy.direct,
  );
  static const mouseWheel = RoutedEvent<MouseWheelEventArgs>(
    'mouseWheel',
    RoutingStrategy.bubble,
  );
  static const keyDown = RoutedEvent<KeyEventArgs>(
    'keyDown',
    RoutingStrategy.bubble,
  );
  static const textInput = RoutedEvent<TextInputEventArgs>(
    'textInput',
    RoutingStrategy.bubble,
  );
  static const textEditing = RoutedEvent<TextEditingEventArgs>(
    'textEditing',
    RoutingStrategy.bubble,
  );

  final _handlers = <RoutedEvent<dynamic>, List<Object>>{};
  final _controllers = <EventController>[];

  UIElement? _logicalParent;
  WindowHost? _window;
  Rect _bounds = Rect.zero;
  double _paintMargin = 0;
  double? _subtreePaintMargin;
  Size _desiredSize = Size.zero;
  Size _naturalSize = Size.zero;
  Size _minimumSize = Size.zero;
  Size _arrangedSize = Size.zero;
  Size? _previousAvailableSize;
  double _minWidth = 0;
  double _maxWidth = double.infinity;
  double _minHeight = 0;
  double _maxHeight = double.infinity;
  EdgeInsets _margin = EdgeInsets.zero;
  HorizontalAlignment _horizontalAlignment = HorizontalAlignment.stretch;
  VerticalAlignment _verticalAlignment = VerticalAlignment.stretch;
  bool _isMounted = false;
  bool _isDisposing = false;
  bool _isVisible = true;
  bool _isEnabled = true;
  bool _isFocusScope = false;
  bool _measureValid = false;
  bool _arrangeValid = false;
  final _implicitStyleProperties = <DuiProperty<dynamic, dynamic>>{};

  UIElement? get logicalParent => _logicalParent;
  WindowHost? get window => _window;

  /// The parent of the element for the rules of CSS.
  ///
  /// The parent is the way to the ancestors of the element, so a rule of CSS
  /// can name them.
  @override
  CssTarget? get cssParent => logicalParent;

  /// Whether the element is disposed or is being disposed right now.
  @override
  bool get isDisposed => _isDisposing || super.isDisposed;

  /// Actual control bounds, excluding margin and alignment slot space.
  ///
  /// The bounds stand in the coordinates of the window: the layout passes the
  /// place of every element down the tree, so the place of an element on the
  /// screen is read from its bounds alone. A popup that belongs to the element
  /// is placed by these bounds.
  Rect get bounds => _bounds;

  /// Size requested during measure, including margin.
  Size get desiredSize => _desiredSize;

  /// The size the element would like to have, without the margin.
  ///
  /// The natural size is the size of the element under the limits of the
  /// space it was measured in. It never drops below the minimum size.
  Size get naturalSize => _naturalSize;

  /// The smallest size the element can work with, without the margin.
  ///
  /// A parent reserves this space for the element, as long as the space it
  /// has is enough.
  Size get minimumSize => _minimumSize;

  /// The size the element got from its parent, without the margin.
  Size get allocatedSize => bounds.size;

  /// Size of the slot supplied to arrange, including margin.
  Size get arrangedSize => _arrangedSize;
  bool get isMounted => _isMounted;

  /// How far the element paints outside of its bounds because of what it draws
  /// itself.
  ///
  /// An element that draws a shadow or a halo around its own body answers
  /// with the distance that shadow or halo reaches, so a frame that repaints
  /// a part of the window keeps the whole shadow. An element that paints
  /// nothing outside of its bounds answers with zero.
  double get paintReach => 0;

  /// How far the element paints outside of its bounds.
  ///
  /// A control paints a shadow and a halo outside of its bounds, so the
  /// damaged region of the frame is a little wider than the element itself.
  /// The margin of the element adds to that width, so an element that paints
  /// far outside of its bounds names the distance here, and the reach of what
  /// the element draws itself comes on top of it.
  double get paintMargin => _paintMargin + paintReach;

  set paintMargin(double value) {
    if (_paintMargin == value) return;
    _paintMargin = value;
    _invalidateSubtreePaintMargin();
    invalidatePaint();
  }

  /// How far this element and the elements inside it paint outside of the
  /// bounds of this element.
  ///
  /// A container is not painted again while the damaged region of the frame
  /// lies outside of its bounds, so the container has to know how far the
  /// shadows of the elements inside it reach: the shadow of a child falls
  /// outside of the bounds of the parent.
  double get subtreePaintMargin {
    final known = _subtreePaintMargin;
    if (known != null) return known;
    var margin = paintMargin;
    for (final child in logicalChildren) {
      final reach = child.subtreePaintMargin;
      if (reach > margin) margin = reach;
    }
    _subtreePaintMargin = margin;
    return margin;
  }

  /// Forgets the margin of the subtree of this element and of the subtrees
  /// above it.
  ///
  /// An element that holds no margin may stand under an element that holds
  /// one, so the walk goes up to the root of the tree.
  void _invalidateSubtreePaintMargin() {
    UIElement? current = this;
    while (current != null) {
      current._subtreePaintMargin = null;
      current = current._logicalParent;
    }
  }

  double get minWidth => _minWidth;
  set minWidth(double value) {
    _validateMinimum(value, _maxWidth, 'minWidth');
    _setLayoutValue('minWidth', _minWidth, value, (value) => _minWidth = value);
  }

  double get maxWidth => _maxWidth;
  set maxWidth(double value) {
    _validateMaximum(value, _minWidth, 'maxWidth');
    _setLayoutValue('maxWidth', _maxWidth, value, (value) => _maxWidth = value);
  }

  double get minHeight => _minHeight;
  set minHeight(double value) {
    _validateMinimum(value, _maxHeight, 'minHeight');
    _setLayoutValue(
      'minHeight',
      _minHeight,
      value,
      (value) => _minHeight = value,
    );
  }

  double get maxHeight => _maxHeight;
  set maxHeight(double value) {
    _validateMaximum(value, _minHeight, 'maxHeight');
    _setLayoutValue(
      'maxHeight',
      _maxHeight,
      value,
      (value) => _maxHeight = value,
    );
  }

  EdgeInsets get margin {
    final scale = theme?.allScale;
    if (scale == null) return _margin;
    return scale.governInsets(_margin, 'margin');
  }

  set margin(EdgeInsets value) {
    for (final component in [
      value.left,
      value.top,
      value.right,
      value.bottom,
    ]) {
      if (component < 0 || !component.isFinite) {
        throw ArgumentError.value(
          value,
          'margin',
          'Must be finite and non-negative.',
        );
      }
    }
    _setLayoutValue('margin', _margin, value, (value) => _margin = value);
  }

  HorizontalAlignment get horizontalAlignment => _horizontalAlignment;
  set horizontalAlignment(HorizontalAlignment value) {
    if (_horizontalAlignment == value) return;
    final oldValue = _horizontalAlignment;
    _horizontalAlignment = value;
    invalidateArrange();
    notifyPropertyChanged('horizontalAlignment', oldValue, value);
  }

  VerticalAlignment get verticalAlignment => _verticalAlignment;
  set verticalAlignment(VerticalAlignment value) {
    if (_verticalAlignment == value) return;
    final oldValue = _verticalAlignment;
    _verticalAlignment = value;
    invalidateArrange();
    notifyPropertyChanged('verticalAlignment', oldValue, value);
  }

  bool get isVisible => _isVisible;
  set isVisible(bool value) {
    if (_isVisible == value) return;
    final oldValue = _isVisible;
    _isVisible = value;
    invalidateMeasure();
    _window?.validateFocus();
    notifyPropertyChanged('isVisible', oldValue, value);
  }

  /// Whether the element stays alive under a modal dialog.
  ///
  /// A modal dialog takes the clicks that fall outside of it, so the content
  /// under the dialog does not react to them. The buttons of the window are
  /// the exception: a user has to be able to close the window that holds the
  /// dialog, so they stay alive under it.
  ///
  /// The answer of the element says for the element itself and for everything
  /// that stands inside it.
  bool get isLiveUnderModal => false;

  bool _expandsHorizontally = false;
  bool _expandsVertically = false;

  /// Whether the element asks for the free space along the horizontal axis.
  ///
  /// The property is the `hexpand` of GTK: a container that has free space
  /// gives it to the children that ask for it. A box gives the free space
  /// along its own axis, so the child of a vertical box asks for it with
  /// [expandsVertically].
  bool get expandsHorizontally => _expandsHorizontally;
  set expandsHorizontally(bool value) {
    _setLayoutValue(
      'expandsHorizontally',
      _expandsHorizontally,
      value,
      (value) => _expandsHorizontally = value,
    );
  }

  /// Whether the element asks for the free space along the vertical axis.
  ///
  /// The property is the `vexpand` of GTK. A box gives the free space along
  /// its own axis, so the child of a horizontal box asks for it with
  /// [expandsHorizontally].
  bool get expandsVertically => _expandsVertically;
  set expandsVertically(bool value) {
    _setLayoutValue(
      'expandsVertically',
      _expandsVertically,
      value,
      (value) => _expandsVertically = value,
    );
  }

  /// Whether the element takes the leftover space of its container.
  ///
  /// The property is a shorthand for [expandsHorizontally] and
  /// [expandsVertically], the way the `hexpand` and the `vexpand` of GTK
  /// work together. A container that shares the leftover space gives it to
  /// the children that ask for it. An element that expands keeps the size it
  /// asks for and gets the free space on top of it, so a stack panel pushes
  /// the children that follow it to the far end.
  bool get isExpanding => _expandsHorizontally && _expandsVertically;
  set isExpanding(bool value) {
    if (_expandsHorizontally == value && _expandsVertically == value) return;
    expandsHorizontally = value;
    expandsVertically = value;
  }

  @override
  bool get isEnabled => _isEnabled;
  set isEnabled(bool value) {
    if (_isEnabled == value) return;
    final oldValue = _isEnabled;
    _isEnabled = value;
    invalidatePaint();
    _window?.validateFocus();
    notifyPropertyChanged('isEnabled', oldValue, value);
    applyDisabledClass();
  }

  /// Takes the class of CSS of an element that cannot be used, or takes it
  /// away.
  ///
  /// A control that takes its state from something else, like a button that
  /// follows the command of the program, calls this when that state changes,
  /// because the setter of [isEnabled] knows nothing about it.
  void applyDisabledClass() {
    if (isEnabled) {
      removeCssClass(disabledCssClass);
    } else {
      addCssClass(disabledCssClass);
    }
  }

  /// Limits Tab traversal to this element's descendants.
  bool get isFocusScope => _isFocusScope;
  set isFocusScope(bool value) {
    if (_isFocusScope == value) return;
    final oldValue = _isFocusScope;
    _isFocusScope = value;
    notifyPropertyChanged('isFocusScope', oldValue, value);
  }

  Style<dynamic>? get style => getValue(styleProperty);
  set style(Style<dynamic>? value) => setValue(styleProperty, value);

  /// The theme of this element.
  ///
  /// The theme is inherited: an element without a theme of its own follows
  /// the theme of its parent, and the root of a window follows the theme of
  /// the window. The styles of the theme are applied to the element, so a
  /// theme describes the look of a whole tree at once.
  Theme? get theme => getValue(themeProperty);

  /// Sets the theme of this element.
  ///
  /// A theme of an element covers the inherited theme of the whole subtree
  /// below it. Setting it to null takes the local theme away, so the element
  /// follows the theme of its parent again.
  set theme(Theme? value) => setValue(themeProperty, value);

  /// The scale that limits the values of this element.
  ///
  /// The scale comes from the theme of the element, so an element without a
  /// theme, or with a theme that holds no scale, limits nothing.
  ThemeScale? get themeScale => theme?.allScale;

  @override
  Object? governValue(DuiProperty<dynamic, dynamic> property, Object? value) {
    if (property.scale == ScaleKind.none) return value;
    final scale = themeScale;
    if (scale == null) return value;
    return switch (property.scale) {
      ScaleKind.spacing => switch (value) {
        final double number => scale.governSpacing(number, property.name),
        final EdgeInsets insets => scale.governInsets(insets, property.name),
        _ => value,
      },
      ScaleKind.none => value,
    };
  }

  /// Brings a spacing of this element to the scale of its theme.
  ///
  /// A spacing that a property does not hold, like the spacing of a panel, is
  /// brought to the scale here. An element without a scale keeps the value.
  double governSpacing(double value, String name) {
    final scale = themeScale;
    return scale == null ? value : scale.governSpacing(value, name);
  }

  /// Brings every side of a padding of this element to the scale of its
  /// theme.
  EdgeInsets governInsets(EdgeInsets value, String name) {
    final scale = themeScale;
    return scale == null ? value : scale.governInsets(value, name);
  }

  /// The property that holds the radius of the corners of this element.
  ///
  /// An element that draws a body with rounded corners answers with the
  /// property of its radius, so the element knows the radius of its own
  /// shape. An element without corners of its own answers with null, and the
  /// elements inside it take the radius of the nearest surface around them.
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf => null;

  /// The room this element keeps between its own edge and its content.
  ///
  /// A container answers with its padding, so the distance between the
  /// corners of the container and the corners of its content is known. The
  /// distance is what the concentric radius is made of.
  EdgeInsets get contentInsets => EdgeInsets.zero;

  /// The radius the surface around this element leaves for its corners.
  ///
  /// The value is null when no surface with rounded corners stands around
  /// the element. Otherwise it is the radius of the nearest such surface
  /// without the room that lies between that surface and this element, so
  /// the corners of the element are concentric with the corners of the
  /// surface. A card of the radius 12 with a button 4 pixels away from its
  /// edge leaves the radius 8 for the button.
  double? get ambientCornerRadius => ambientCornerRadiusAbove(0);

  /// The radius the surface around this element leaves for its corners, never
  /// below [floor].
  ///
  /// An element that stands far from the corners of its surface keeps the
  /// radius of its own, so the room that lies between the element and the
  /// surface never takes the curve away from the element.
  double? ambientCornerRadiusAbove(double floor) {
    var inset = 0.0;
    for (
      var element = logicalParent;
      element != null;
      element = element.logicalParent
    ) {
      final insets = element.contentInsets;
      // The largest side is taken, so the corners of the element never
      // stand closer to the corners of the surface than the radius allows.
      inset += math.max(
        math.max(insets.left, insets.top),
        math.max(insets.right, insets.bottom),
      );
      final property = element.cornerRadiusPropertyOf;
      if (property == null) continue;
      return Radii.concentric(
        element.resolveCornerRadius(property),
        inset,
        floor: floor,
      );
    }
    return null;
  }

  /// The radius of the corners of this element.
  ///
  /// A value that the program set itself wins: the program asked for that
  /// radius, and the element keeps it. A value that comes from a theme or
  /// from the element itself gives way to the radius of the surface around
  /// the element, so the corners of the element are concentric with the
  /// corners of that surface, but never below the radius of the element
  /// itself.
  double resolveCornerRadius(DuiProperty<dynamic, double> property) {
    final own = getValue(property);
    switch (getValueSource(property)) {
      case DuiValueSource.local:
      case DuiValueSource.style:
      case DuiValueSource.binding:
      case DuiValueSource.animation:
        return own;
      case DuiValueSource.defaultValue:
      case DuiValueSource.inherited:
      case DuiValueSource.implicit:
        return ambientCornerRadiusAbove(own) ?? own;
    }
  }

  /// The id of the element in the stylesheet of CSS.
  ///
  /// The id names the element in a rule of CSS: the rule `#buyButton` reaches
  /// the element that holds this id, and no other element. The id of an
  /// element is its own, so two elements of the same tree may hold the same
  /// id, and the rule reaches both of them.
  @override
  String? get styleId => getValue(styleIdProperty);
  set styleId(String? value) {
    if (styleId == value) return;
    setValue(styleIdProperty, value);
    _applyCssIdentity();
  }

  /// The classes of the element in the stylesheet of CSS.
  ///
  /// A class names a group of elements: the rule `.danger` reaches every
  /// element that holds this class. The list holds the classes in the order
  /// they were added.
  List<String> get cssClasses => getValue(cssClassesProperty);
  set cssClasses(List<String> value) {
    setValue(cssClassesProperty, List<String>.unmodifiable(value));
    _applyCssIdentity();
  }

  /// Adds a class to the element.
  ///
  /// The element takes the look of the rules of that class at once.
  void addCssClass(String name) {
    if (hasCssClass(name)) return;
    cssClasses = [...cssClasses, name];
  }

  /// Takes a class from the element.
  void removeCssClass(String name) {
    if (!hasCssClass(name)) return;
    cssClasses = cssClasses.where((item) => item != name).toList();
  }

  /// Whether the element holds the class.
  @override
  bool hasCssClass(String name) => cssClasses.contains(name);

  /// Takes the rules of the stylesheet of CSS again.
  ///
  /// The id and the classes of the element name the rules that reach it, so a
  /// change of them changes the look of the element. A rule may name an
  /// ancestor as well, so the descendants of the element take their rules
  /// again too.
  void _applyCssIdentity() {
    _applyThemeStyles(theme);
    for (final child in logicalChildren) {
      child._applyCssIdentity();
    }
    invalidatePaint();
  }

  /// The direction the layout of this element follows.
  ///
  /// The direction is inherited: a child without its own direction follows
  /// the direction of its parent, and the root of a window follows the
  /// direction of the window. The logical alignment (`start` and `end`), the
  /// order of the children of a panel and the side of a dock follow it.
  FlowDirection get flowDirection => getValue(flowDirectionProperty);

  set flowDirection(FlowDirection value) {
    setLocalValue(flowDirectionProperty, value);
  }

  /// Whether the layout of this element runs from right to left.
  bool get isRightToLeft => flowDirection == FlowDirection.rightToLeft;

  /// The way a text of the element is cut when it does not fit.
  ///
  /// The value is inherited: a child without a value of its own follows the
  /// value of its parent, so a button that names `Ellipsize.end` cuts the text
  /// of its label, and a label with a value of its own keeps it.
  Ellipsize get ellipsize => getValue(ellipsizeProperty);

  set ellipsize(Ellipsize value) {
    setLocalValue(ellipsizeProperty, value);
  }

  /// The shape of the pointer of the mouse over the element.
  ///
  /// The value is inherited: a child without a value of its own follows the
  /// value of its parent, so the I-beam of a field of text reaches the parts
  /// of the field, and the hand of a link reaches the text of the link.
  Cursor get cursor => getValue(cursorProperty);

  set cursor(Cursor value) {
    setLocalValue(cursorProperty, value);
  }

  /// The change of the drawing of the element.
  ///
  /// The change stands about the center of the element, so the element
  /// grows or turns around its middle. It changes the drawing of the
  /// element and of its descendants, but not the place they take in the
  /// layout: the layout of the element stays the same.
  Transform? get renderTransform => getValue(renderTransformProperty);
  set renderTransform(Transform? value) =>
      setValue(renderTransformProperty, value);

  /// The point of the plane that stays where it is when the drawing
  /// changes.
  ///
  /// The center of the element stands still when the value is empty.
  Point? get renderTransformOrigin => getValue(renderTransformOriginProperty);
  set renderTransformOrigin(Point? value) =>
      setValue(renderTransformOriginProperty, value);

  Object? get dataContext => getValue(dataContextProperty);
  set dataContext(Object? value) => setValue(dataContextProperty, value);

  /// Compatibility alias for the effective local or inherited context.
  Object? get effectiveDataContext => dataContext;

  /// Returns the context when it has type [T], otherwise returns null.
  T? dataContextAs<T>() {
    final value = dataContext;
    return value is T ? value : null;
  }

  /// Returns the context as [T] or throws when it is absent or has another type.
  T requireDataContext<T>() {
    final value = dataContext;
    if (value is! T) {
      throw StateError(
        'Expected data context of type $T, but got ${value.runtimeType}.',
      );
    }
    return value;
  }

  Size measure(Size availableSize) {
    _validateAvailableSize(availableSize);
    if (!_isVisible) {
      _desiredSize = Size.zero;
      _naturalSize = Size.zero;
      _minimumSize = Size.zero;
      _previousAvailableSize = availableSize;
      _measureValid = true;
      return _desiredSize;
    }
    if (_measureValid && _previousAvailableSize == availableSize) {
      return _desiredSize;
    }

    final innerAvailable = Size(
      (availableSize.width - margin.horizontal).clamp(0, double.infinity),
      (availableSize.height - margin.vertical).clamp(0, double.infinity),
    );
    final coreConstraints = Size(
      innerAvailable.width < maxWidth ? innerAvailable.width : maxWidth,
      innerAvailable.height < maxHeight ? innerAvailable.height : maxHeight,
    );
    final request = measureRequest(coreConstraints);
    // The natural size is limited by the space the element is measured in.
    final natural = request.natural.constrain(coreConstraints);
    // The minimum is limited by the same space: an element never asks for
    // more than it can get, it only keeps the space it needs.
    final minimum = request.minimum.constrain(coreConstraints);
    _naturalSize = Size(
      natural.width.clamp(minWidth, maxWidth),
      natural.height.clamp(minHeight, maxHeight),
    );
    _minimumSize = Size(
      minimum.width.clamp(minWidth, maxWidth),
      minimum.height.clamp(minHeight, maxHeight),
    );
    // The element asks for the natural size, but it never drops below its
    // minimum.
    final measured = Size(
      _naturalSize.width < _minimumSize.width
          ? _minimumSize.width
          : _naturalSize.width,
      _naturalSize.height < _minimumSize.height
          ? _minimumSize.height
          : _naturalSize.height,
    );
    if (!measured.width.isFinite || !measured.height.isFinite) {
      throw StateError('An element must report a finite desired size.');
    }
    _desiredSize = margin.inflateSize(measured);
    _previousAvailableSize = availableSize;
    _measureValid = true;
    return _desiredSize;
  }

  void arrange(Rect finalRect) {
    if (!finalRect.width.isFinite ||
        !finalRect.height.isFinite ||
        finalRect.width < 0 ||
        finalRect.height < 0) {
      throw ArgumentError.value(
        finalRect,
        'finalRect',
        'Must be finite and non-negative.',
      );
    }

    final contentRect = finalRect.deflate(margin);
    final desiredContent = Size(
      (desiredSize.width - margin.horizontal).clamp(0, double.infinity),
      (desiredSize.height - margin.vertical).clamp(0, double.infinity),
    );
    var width = horizontalAlignment == HorizontalAlignment.stretch
        ? contentRect.width
        : (desiredContent.width < contentRect.width
              ? desiredContent.width
              : contentRect.width);
    var height = verticalAlignment == VerticalAlignment.stretch
        ? contentRect.height
        : (desiredContent.height < contentRect.height
              ? desiredContent.height
              : contentRect.height);
    // The element keeps its minimum size as long as the slot has room for
    // it: an element that cannot work below that size is not squeezed
    // below it.
    if (width < _minimumSize.width && contentRect.width >= _minimumSize.width) {
      width = _minimumSize.width;
    }
    if (height < _minimumSize.height &&
        contentRect.height >= _minimumSize.height) {
      height = _minimumSize.height;
    }
    final left = switch (horizontalAlignment) {
      HorizontalAlignment.center =>
        contentRect.left + (contentRect.width - width) / 2,
      HorizontalAlignment.right => contentRect.right - width,
      HorizontalAlignment.start =>
        isRightToLeft ? contentRect.right - width : contentRect.left,
      HorizontalAlignment.end =>
        isRightToLeft ? contentRect.left : contentRect.right - width,
      _ => contentRect.left,
    };
    final top = switch (verticalAlignment) {
      VerticalAlignment.center =>
        contentRect.top + (contentRect.height - height) / 2,
      VerticalAlignment.bottom => contentRect.bottom - height,
      _ => contentRect.top,
    };
    final actualBounds = Rect.fromLTWH(left, top, width, height);

    if (!_arrangeValid ||
        _bounds != actualBounds ||
        _arrangedSize != finalRect.size) {
      _bounds = actualBounds;
      _arrangedSize = finalRect.size;
      arrangeCore(actualBounds);
      _arrangeValid = true;
    }
  }

  void _setLayoutValue<T>(
    String name,
    T oldValue,
    T newValue,
    void Function(T value) assign,
  ) {
    if (oldValue == newValue) return;
    assign(newValue);
    invalidateMeasure();
    notifyPropertyChanged(name, oldValue, newValue);
  }

  static void _validateAvailableSize(Size value) {
    if (value.width < 0 ||
        value.height < 0 ||
        value.width.isNaN ||
        value.height.isNaN) {
      throw ArgumentError.value(value, 'availableSize');
    }
  }

  static void _validateMinimum(double value, double maximum, String name) {
    if (value < 0 || !value.isFinite || value > maximum) {
      throw ArgumentError.value(value, name);
    }
  }

  static void _validateMaximum(double value, double minimum, String name) {
    if (value < 0 || value.isNaN || value < minimum) {
      throw ArgumentError.value(value, name);
    }
  }

  void render(DrawingContext context) {
    if (!_isVisible) return;
    final damage = _window?.frameDamage;
    if (damage != null && !_paintsInside(damage)) return;
    final transform = renderTransform;
    if (transform == null) {
      renderCore(context);
      return;
    }
    // The change of the drawing holds the whole subtree of the element,
    // so the descendants are drawn through it as well.
    context.pushTransform(transform, origin: _transformOrigin);
    try {
      renderCore(context);
    } finally {
      context.popTransform();
    }
  }

  /// The point of the plane that stays where it is when the drawing
  /// changes.
  Point get _transformOrigin {
    final origin = renderTransformOrigin;
    if (origin != null) return origin;
    final rect = bounds;
    return Point(rect.left + rect.width / 2, rect.top + rect.height / 2);
  }

  /// Whether the element paints something inside the region of the frame.
  ///
  /// The region of the frame holds the pixels of the last frame outside of
  /// it, so an element that paints nothing inside it is not painted again.
  bool _paintsInside(Rect damage) {
    final margin = damageMargin + subtreePaintMargin;
    final bounds = _bounds;
    return bounds.left - margin < damage.right &&
        bounds.right + margin > damage.left &&
        bounds.top - margin < damage.bottom &&
        bounds.bottom + margin > damage.top;
  }

  UIElement? hitTest(Point position) {
    if (!_isVisible || !_isEnabled) return null;
    final transform = renderTransform;
    if (transform != null) {
      // The element is drawn through the change, so the pointer takes the
      // change back before it looks for the element.
      position = transform.unmap(position, origin: _transformOrigin);
    }
    if (!_bounds.contains(position)) return null;
    return hitTestCore(position) ?? this;
  }

  /// The place of a point of the window in the space of this element.
  ///
  /// The changes of the drawing of the element and of its ancestors are
  /// taken back, so the place is the one that the element sees.
  Point localPositionOf(Point position) {
    final chain = <UIElement>[];
    for (
      UIElement? element = this;
      element != null;
      element = element.logicalParent
    ) {
      chain.add(element);
    }
    var point = position;
    for (final element in chain.reversed) {
      final transform = element.renderTransform;
      if (transform == null) continue;
      point = transform.unmap(point, origin: element._transformOrigin);
    }
    return point;
  }

  void addHandler<T extends RoutedEventArgs>(
    RoutedEvent<T> event,
    RoutedEventHandler<T> handler,
  ) {
    _handlers.putIfAbsent(event, () => <Object>[]).add(handler);
  }

  void removeHandler<T extends RoutedEventArgs>(
    RoutedEvent<T> event,
    RoutedEventHandler<T> handler,
  ) {
    _handlers[event]?.remove(handler);
  }

  void raiseEvent<T extends RoutedEventArgs>(RoutedEvent<T> event, T args) {
    args.originalSource ??= this;
    switch (event.strategy) {
      case RoutingStrategy.direct:
        // The event goes to the element alone, so the controllers of the
        // parents of the element do not see it.
        _deliver(event, args, this, EventPhase.target, ownHandlers: true);
        return;
      case RoutingStrategy.tunnel:
        // The event comes down the tree, from the root of the tree to the
        // element.
        for (final element in _pathToRoot().reversed) {
          if (args.handled) return;
          _deliver(event, args, element, EventPhase.capture, ownHandlers: true);
        }
        return;
      case RoutingStrategy.bubble:
        final path = _pathToRoot();
        // The event comes down the tree first, so a controller that hears the
        // event in the capture phase sees it before the target does.
        for (final element in path.reversed) {
          if (args.handled) return;
          _deliver(event, args, element, EventPhase.capture);
        }
        // The event comes to the target alone, so the handlers of the target
        // hear it and the controllers of the target hear it after them.
        if (args.handled) return;
        _deliver(event, args, this, EventPhase.target, ownHandlers: true);
        // The event goes up the tree, from the target to the root of the tree.
        // The handlers of the target have heard the event already, so they are
        // not called again, but the controllers of the bubble phase of the
        // target still hear it.
        for (final element in path) {
          if (args.handled) return;
          _deliver(
            event,
            args,
            element,
            EventPhase.bubble,
            ownHandlers: !identical(element, this),
          );
        }
        return;
    }
  }

  /// The elements from the element to the root of the tree.
  List<UIElement> _pathToRoot() {
    final path = <UIElement>[];
    UIElement? current = this;
    while (current != null) {
      path.add(current);
      current = current._logicalParent;
    }
    return path;
  }

  /// Gives the event to the element and to the controllers of the element.
  ///
  /// The handlers of the element hear the event before the controllers of the
  /// element, and the controllers hear the event in the order they were
  /// attached. The controllers of the other phases do not hear the event.
  void _deliver<T extends RoutedEventArgs>(
    RoutedEvent<T> event,
    T args,
    UIElement element,
    EventPhase phase, {
    bool ownHandlers = false,
  }) {
    args.source = element;
    if (ownHandlers) {
      final handlers = element._handlers[event];
      if (handlers != null) {
        for (final handler in List<Object>.of(handlers)) {
          (handler as RoutedEventHandler<T>)(element, args);
          if (args.handled) return;
        }
      }
    }
    for (final controller in List<EventController>.of(element._controllers)) {
      if (controller.phaseOf(event) != phase) continue;
      controller.handleEvent(event, args, element);
      if (args.handled) return;
    }
  }

  /// Attaches the controller to the element.
  ///
  /// The same controller can be attached to several elements: the controller
  /// hears the events of every element it is attached to.
  void addController(EventController controller) {
    if (_controllers.contains(controller)) return;
    _controllers.add(controller);
  }

  /// Takes the controller off the element.
  void removeController(EventController controller) {
    _controllers.remove(controller);
  }

  /// Takes the pointer, so the moves and the release come to the element.
  ///
  /// The element holds the pointer until it gives it back with
  /// [releasePointer] or until the pointer is released.
  @override
  bool capturePointer() => _window?.capturePointer(this) ?? false;

  /// Gives the pointer back.
  @override
  void releasePointer() => _window?.releasePointer(this);

  /// Whether the element holds the pointer.
  bool get hasPointerCapture => _window?.hasPointerCapture(this) ?? false;

  /// Whether the element takes the press of its children.
  ///
  /// A container that answers the press of its children — a list of choices, a
  /// tree of nodes — says this. A gesture that belongs to the element begins
  /// on a press on a child as well, and the element hears that press.
  bool get takesPressOfChildren => false;

  /// Whether the press of the source belongs to the element.
  ///
  /// The press belongs to the element itself. It belongs to the element as
  /// well when the source is a child of the element and the element takes the
  /// press of its children. The press of a child that answers the press
  /// itself — a button in a row of a list — belongs to that child and not to
  /// the element.
  @override
  bool takesPressOf(Object? source) {
    if (identical(source, this)) return true;
    if (!takesPressOfChildren) return false;
    if (source is! UIElement) return false;
    UIElement? current = source;
    while (current != null && !identical(current, this)) {
      if (current is Control && current.handlesPointerPress) return false;
      current = current.logicalParent;
    }
    return identical(current, this);
  }

  void invalidateMeasure() {
    _measureValid = false;
    _arrangeValid = false;
    _logicalParent?.invalidateMeasure();
    _window?.addFullDamage();
    _window?.requestFrame();
  }

  void invalidateArrange() {
    _arrangeValid = false;
    _logicalParent?.invalidateArrange();
    _window?.addFullDamage();
    _window?.requestFrame();
  }

  void invalidatePaint() {
    // What the element draws may reach farther than it did, so the margins of
    // the subtrees around it are forgotten.
    _invalidateSubtreePaintMargin();
    final window = _window;
    if (window == null) return;
    window.addPaintDamage(this);
    // A change that happens before the paint of the frame is taken by that
    // paint, so the frame needs no other one. The frame takes the change when
    // it paints the whole window or when the region of the frame covers the
    // element.
    if (window.isFramePaintPending) {
      final damage = window.frameDamage;
      if (damage == null || _paintsInside(damage)) return;
    }
    window.requestFrame();
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    if (property.affectsMeasure) invalidateMeasure();
    if (property.affectsArrange) invalidateArrange();
    if (property.affectsPaint) invalidatePaint();
    super.onDuiPropertyChanged(property, oldValue, newValue);
    if (identical(property, styleProperty)) {
      _updateStyle(oldValue as Style<dynamic>?, newValue as Style<dynamic>?);
    }
    if (identical(property, dataContextProperty)) {
      for (final child in logicalChildren) {
        child._inheritDataContext(dataContext);
      }
    }
    if (identical(property, flowDirectionProperty)) {
      for (final child in logicalChildren) {
        child._inheritFlowDirection(flowDirection);
      }
    }
    if (identical(property, ellipsizeProperty)) {
      for (final child in logicalChildren) {
        child._inheritEllipsize(ellipsize);
      }
    }
    if (identical(property, cursorProperty)) {
      for (final child in logicalChildren) {
        child._inheritCursor(cursor);
      }
    }
    if (identical(property, themeProperty)) {
      _applyThemeStyles(newValue as Theme?);
      for (final child in logicalChildren) {
        child._inheritTheme(theme);
      }
    }
  }

  void _updateStyle(Style<dynamic>? oldStyle, Style<dynamic>? newStyle) {
    final newProperties = <DuiProperty<dynamic, dynamic>>{
      for (final setter in newStyle?.setters ?? const []) setter.property,
    };
    for (final setter in oldStyle?.setters ?? const []) {
      if (!newProperties.contains(setter.property)) setter.clearFrom(this);
    }
    for (final setter in newStyle?.setters ?? const []) {
      setter.applyTo(this);
    }
  }

  void attachToParent(UIElement? parent) {
    if (identical(parent, this)) {
      throw ArgumentError('An element cannot be its own parent.');
    }
    if (identical(_logicalParent, parent)) return;
    // The subtree of the old parent loses the reach of this element, and the
    // subtree of the new one gains it.
    _invalidateSubtreePaintMargin();
    _logicalParent = parent;
    _invalidateSubtreePaintMargin();
    _inheritDataContext(parent?.dataContext);
    _inheritFlowDirection(parent?.flowDirection);
    _inheritEllipsize(parent?.ellipsize);
    _inheritCursor(parent?.cursor);
    _inheritTheme(parent?.theme);
  }

  void _inheritDataContext(Object? value) {
    if (value == null) {
      clearInheritedValue(dataContextProperty);
    } else {
      setInheritedValue(dataContextProperty, value);
    }
  }

  void _inheritFlowDirection(FlowDirection? value) {
    if (value == null) {
      clearInheritedValue(flowDirectionProperty);
    } else {
      setInheritedValue(flowDirectionProperty, value);
    }
  }

  void _inheritEllipsize(Ellipsize? value) {
    if (value == null) {
      clearInheritedValue(ellipsizeProperty);
    } else {
      setInheritedValue(ellipsizeProperty, value);
    }
  }

  /// The shape of the pointer of the parent reaches the child.
  void _inheritCursor(Cursor? value) {
    if (value == null) {
      clearInheritedValue(cursorProperty);
    } else {
      setInheritedValue(cursorProperty, value);
    }
  }

  void _inheritTheme(Theme? value) {
    if (value == null) {
      clearInheritedValue(themeProperty);
    } else {
      setInheritedValue(themeProperty, value);
    }
  }

  /// Applies the styles of a theme to this element.
  ///
  /// A style of a theme reaches every control of its type. The values of the
  /// styles are written into the implicit layer, so the style of the control
  /// itself and the value that the program set keep their priority. The
  /// styles of the theme are applied in the order they come: a style that
  /// comes later covers a style that came earlier.
  void _applyThemeStyles(Theme? theme) {
    for (final property in _implicitStyleProperties) {
      clearImplicitValue(property);
    }
    _implicitStyleProperties.clear();
    if (theme == null) return;
    for (final style in theme.allStyles) {
      if (!style.appliesTo(this)) continue;
      for (final setter in style.setters) {
        setter.applyImplicitTo(this);
        _implicitStyleProperties.add(setter.property);
      }
    }
    _applyCssStyles(theme);
  }

  /// Applies the rules of the stylesheet of CSS to this element.
  ///
  /// The rules that reach the element give their values to the properties of
  /// the element. The values go into the implicit layer, so the value that
  /// the program set keeps its priority, and the style of the control itself
  /// keeps its own.
  void _applyCssStyles(Theme theme) {
    final sheet = theme.allCss;
    if (sheet == null) return;
    final values = sheet.valuesFor(this);
    for (final entry in values.entries) {
      setImplicitValue(entry.key, entry.value);
      _implicitStyleProperties.add(entry.key);
    }
  }

  void mountTo(WindowHost? window) {
    if (window != null && super.isDisposed) {
      throw StateError('A disposed element cannot be mounted.');
    }
    if (_isMounted && identical(_window, window)) return;
    if (!_isMounted && window == null) return;
    final previousWindow = _window;
    _window = window;
    _isMounted = window != null;
    if (!_isMounted) {
      // The element leaves the tree, so it gives the pointer back and its
      // controllers end their gestures.
      previousWindow?.releasePointer(this);
      for (final controller in List<EventController>.of(_controllers)) {
        controller.onElementUnmounted();
      }
      previousWindow?.validateFocus();
    }
    if (_isMounted) {
      _applyThemeStyles(theme);
      onMounted();
    } else {
      onUnmounted();
    }
    for (final child in logicalChildren) {
      child.mountTo(window);
    }
  }

  /// Releases this element and its descendants.
  ///
  /// The element is detached from its parent and unmounted, its bindings are
  /// cancelled and the resources it owns are released. Descendants are
  /// disposed as well, so a disposed subtree never stays alive in the tree.
  /// Disposing is idempotent, and a disposed element cannot be mounted or
  /// mutated through [setValue] any more.
  @override
  void dispose() {
    if (isDisposed) return;
    _isDisposing = true;
    _detachFromParent();
    if (isMounted) mountTo(null);
    for (final child in List<UIElement>.of(logicalChildren)) {
      child.dispose();
    }
    super.dispose();
    onDisposed();
  }

  /// Releases the resources owned by this element itself.
  ///
  /// Called once when the element is disposed. Descendants are disposed
  /// before this hook runs.
  void onDisposed() {}

  /// Removes [child] from the children of this element.
  ///
  /// The base implementation does nothing. Elements that own children, such as
  /// panels, content controls and items controls, override it.
  void removeChild(UIElement child) {}

  void _detachFromParent() {
    final parent = _logicalParent;
    if (parent == null) return;
    parent.removeChild(this);
    attachToParent(null);
  }

  Iterable<UIElement> get logicalChildren => const [];

  /// The role of this element for assistive technologies.
  ///
  /// Elements without a role are flattened away when the semantics tree is
  /// built, so their children move up to the parent.
  SemanticsRole get semanticsRole => SemanticsRole.none;

  /// The accessible name of this element.
  String get semanticsName => '';

  /// The accessible value of this element.
  String get semanticsValue => '';

  /// The accessible state of this element.
  SemanticsState get semanticsState => const SemanticsState();

  /// The selected range of this element as start and end offsets.
  (int, int)? get semanticsSelection => null;

  Size measureCore(Size availableSize);

  /// The size the element asks for.
  ///
  /// The default implementation reports the size of [measureCore] as the
  /// natural size and no minimum, so the element can be squeezed to nothing.
  /// A widget that cannot work below a certain size overrides this and
  /// reports a minimum: the layout keeps that space for the element, as long
  /// as it has enough.
  SizeRequest measureRequest(Size availableSize) =>
      SizeRequest.natural(measureCore(availableSize));

  void arrangeCore(Rect finalRect) {}
  void renderCore(DrawingContext context) {}
  UIElement? hitTestCore(Point position) => null;
  void onMounted() {}
  void onUnmounted() {}
}

abstract class Control extends UIElement {
  static const isPointerOverProperty = DuiProperty<Control, bool>(
    name: 'isPointerOver',
    defaultValue: false,
    affectsPaint: true,
  );
  static const isPressedProperty = DuiProperty<Control, bool>(
    name: 'isPressed',
    defaultValue: false,
    affectsPaint: true,
  );

  /// The color of the ring of the focus that a control draws by default.
  static const defaultFocusRingColor = StateValue.constant(Color(0xFF356AC3));

  /// The color of the ring of the focus.
  ///
  /// The value holds the color of the ring in every state of the control, so a
  /// theme can give the ring the accent color of its own.
  static const focusRingColorProperty = DuiProperty<Control, StateValue<Color>>(
    name: 'focusRingColor',
    defaultValue: defaultFocusRingColor,
    affectsPaint: true,
  );

  /// The width of the ring of the focus.
  ///
  /// The width is the thickness of the line of the ring. A theme that draws
  /// the halo of Mac OS X leaves the line alone and gives the ring a glow
  /// instead.
  static const focusRingWidthProperty = DuiProperty<Control, double>(
    name: 'focusRingWidth',
    defaultValue: 2,
    affectsPaint: true,
  );

  /// The blur of the halo of the focus.
  ///
  /// Zero draws the solid ring inside the bounds of the control. A positive
  /// value draws the halo of Mac OS X around the control: the blurred outline
  /// of its shape, standing outside of the bounds.
  static const focusRingGlowProperty = DuiProperty<Control, double>(
    name: 'focusRingGlow',
    defaultValue: 0,
    affectsPaint: true,
  );

  /// The distance between the edge of the control and the line of the ring.
  ///
  /// Zero draws the ring inside the bounds of the control, the way a control
  /// that paints its own frame does. A positive value draws the ring outside
  /// of them: the outline of the shape of the control, pushed that many pixels
  /// away from its edge, so the ring never covers the drawing of the control.
  /// A theme that draws a crisp ring around the control, and not inside it,
  /// sets the offset here and leaves the glow at zero.
  static const focusRingOffsetProperty = DuiProperty<Control, double>(
    name: 'focusRingOffset',
    defaultValue: 0,
    affectsPaint: true,
  );

  /// Whether the ring of the focus is drawn only when the focus came from the
  /// keyboard.
  ///
  /// A control that is focused with the pointer keeps its own frame, painted
  /// in the color of the focus by the theme, and shows no ring around itself.
  /// The ring appears when the focus came from the keyboard, so the ring says
  /// where the keyboard is and a click with the mouse leaves the interface
  /// clean.
  static const focusRingKeyboardOnlyProperty = DuiProperty<Control, bool>(
    name: 'focusRingKeyboardOnly',
    defaultValue: false,
    affectsPaint: true,
  );

  /// The look of the body of a control.
  ///
  /// The look says how the body of a control is painted: the gradient of its
  /// fill, the shine on it and the shadow under it. A theme writes the look
  /// into the property of the look of the control, so every control of the
  /// type paints itself in the same way.
  ///
  /// The look holds no color of its own for the fill: the gradient replaces
  /// the color of the body of the control, and a control without a gradient
  /// keeps the color it has.
  ///
  /// A control that paints a body of its own reads the look of that body
  /// here. A control without a body has no look.
  ControlLook get resolvedLook => const ControlLook();

  Control() {
    addHandler(UIElement.pointerDown, _handlePointerDown);
    addHandler(UIElement.pointerUp, _handlePointerUp);
  }

  bool _isFocused = false;

  bool get isFocusable => true;
  bool get isFocused => _isFocused;
  bool get isPointerOver => getValue(isPointerOverProperty);
  bool get isPressed => getValue(isPressedProperty);

  /// The area the focus ring of the control is drawn in.
  ///
  /// The ring stands around the whole control by default. A control that
  /// draws its ring around a part of itself answers with the area of that
  /// part, so the ring never covers the drawing of the control.
  Rect get focusRingBounds => bounds;

  /// The shape of the focus ring of the control.
  ///
  /// A template can choose another shape; the control decides the shape of
  /// its own ring.
  FocusRingShape get defaultFocusRingShape => FocusRingShape.rectangle;

  /// The radius of the corners of the focus ring of the control.
  ///
  /// The radius is used by the rounded shape of the ring. A control that
  /// draws itself with rounded corners answers with the radius of its own
  /// corners, so the ring follows the shape of the control.
  double get focusRingRadius => 0;

  /// The width of the ring of the focus.
  double get focusRingWidth => getValue(focusRingWidthProperty);
  set focusRingWidth(double value) => setValue(focusRingWidthProperty, value);

  /// The blur of the halo of the focus.
  ///
  /// Zero draws the solid ring inside the bounds of the control, a positive
  /// value draws the halo around it.
  double get focusRingGlow => getValue(focusRingGlowProperty);
  set focusRingGlow(double value) => setValue(focusRingGlowProperty, value);

  /// The color of the ring of the focus.
  ///
  /// The value holds the color of the ring in every state of the control. Set
  /// it to a [StateValue.constant] to give the ring one color in every state.
  StateValue<Color> get focusRingColor => getValue(focusRingColorProperty);
  set focusRingColor(StateValue<Color> value) =>
      setValue(focusRingColorProperty, value);

  /// The color of the ring of the focus that fits the state of the control.
  Color get resolvedFocusRingColor =>
      focusRingColor.resolve(state) ??
      defaultFocusRingColor.resolve(state) ??
      const Color(0xFF356AC3);

  /// The distance between the edge of the control and the line of the ring.
  double get focusRingOffset => getValue(focusRingOffsetProperty);
  set focusRingOffset(double value) => setValue(focusRingOffsetProperty, value);

  /// Whether the ring of the focus is drawn only for the keyboard.
  bool get focusRingKeyboardOnly => getValue(focusRingKeyboardOnlyProperty);
  set focusRingKeyboardOnly(bool value) =>
      setValue(focusRingKeyboardOnlyProperty, value);

  /// Whether the focus of the control came from the keyboard.
  ///
  /// The window tells the control where the focus came from: a press of a key
  /// makes the focus come from the keyboard, a press of the pointer makes it
  /// come from the pointer. A control that asks for the focus itself keeps the
  /// source that was there before.
  bool get focusFromKeyboard => _focusFromKeyboard;
  bool _focusFromKeyboard = true;

  /// Whether the control draws its ring of the focus.
  ///
  /// The ring is drawn while the control is focused. A control whose ring is
  /// [focusRingKeyboardOnly] draws it only when the focus came from the
  /// keyboard.
  bool get showsFocusRing =>
      isFocused && (!focusRingKeyboardOnly || _focusFromKeyboard);

  /// Tells the control where the focus came from.
  void updateFocusSource({required bool fromKeyboard}) {
    if (_focusFromKeyboard == fromKeyboard) return;
    _focusFromKeyboard = fromKeyboard;
    if (isFocused) invalidatePaint();
  }

  /// How far the ring of the focus reaches outside of the bounds.
  ///
  /// The solid ring stands inside the bounds of the control, so it reaches
  /// nowhere. A ring with an [focusRingOffset] stands outside of them: its
  /// line is centered on the outline that is that far from the edge, so it
  /// reaches half of its width further. The halo stands outside of them too:
  /// it is the outline of the shape of the control, blurred by
  /// [focusRingGlow].
  @override
  double get paintReach {
    final offset = focusRingOffset > 0 ? focusRingOffset : 0.0;
    final width = focusRingWidth;
    var reach = offset > 0 ? offset + width / 2 : 0.0;
    final glow = focusRingGlow;
    if (glow > 0) {
      final halo =
          offset +
          glowReach(
            Glow(resolvedFocusRingColor, blurRadius: glow),
            strokeWidth: width,
          );
      if (halo > reach) reach = halo;
    }
    return reach;
  }

  /// The state of the control as a whole.
  ///
  /// The state gathers the flags that the base class keeps up to date, so a
  /// template or a style reacts to one value instead of to a set of separate
  /// properties.
  WidgetState get state => WidgetState(
    enabled: isEnabled,
    hovered: isPointerOver,
    pressed: isPressed,
    focused: isFocused,
  );

  /// Whether the control handles the press of the pointer itself.
  ///
  /// A control that declares this keeps [isPressed] up to date: the state
  /// appears with the pointer down and disappears with the pointer up or when
  /// the pointer leaves the control. Controls that only show something, like
  /// a label, leave it alone.
  ///
  /// The control also keeps the press to itself: the press belongs to the
  /// control and not to the container of it, so a container that takes the
  /// press of its children leaves this control alone.
  bool get handlesPointerPress => false;

  bool focus() => _window?.requestFocus(this) ?? false;

  void updateFocus(bool value) {
    if (_isFocused == value) return;
    _isFocused = value;
    invalidatePaint();
    onFocusChanged(value);
  }

  void onFocusChanged(bool value) {}
  void onTextInputActivated() {}

  /// Called when the control was pressed and the pointer was released on it.
  ///
  /// The base class calls it after it has cleared the pressed state, so the
  /// control can react to the release without reading [isPressed].
  void onReleased(PointerEventArgs args) {}

  void updatePointerOver(bool value) {
    setValue(isPointerOverProperty, value);
    // A pointer that leaves the control cancels the press, the way the widget
    // states of GTK drop the active state.
    if (!value && isPressed) updatePressed(false);
  }

  void updatePressed(bool value) => setValue(isPressedProperty, value);

  void _handlePointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled || !handlesPointerPress) return;
    updatePressed(true);
  }

  void _handlePointerUp(Object sender, PointerEventArgs args) {
    if (!isPressed) return;
    updatePressed(false);
    onReleased(args);
  }

  @override
  SemanticsState get semanticsState =>
      SemanticsState(focused: state.focused, disabled: !state.enabled);
}
