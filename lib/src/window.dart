import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'button.dart';
import 'clipboard.dart';
import 'controllers/event_controller.dart';
import 'css.dart';
import 'cursor.dart';
import 'dialog.dart';
import 'drawing.dart';
import 'drawable_image.dart';
import 'events.dart';
import 'file_dialog.dart';
import 'file_reader.dart';
import 'focus_manager.dart';
import 'frame_scheduler.dart';
import 'geometry.dart';
import 'headless_text_layout.dart';
import 'hotkey.dart';
import 'icon_theme.dart';
import 'observable.dart';
import 'popup.dart';
import 'platform.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'text_layout.dart';
import 'theme.dart';
import 'tooltip.dart';
import 'ui_element.dart';
import 'widget_state.dart';

export 'clipboard.dart' show ClipboardHandler, ClipboardMimeTypes;
export 'file_dialog.dart' show FileDialogFilter, FileDialogHandler;

abstract interface class NativeHost {
  Future<void> showWindow(Window window);
  Future<void> closeWindow(Window window);

  /// Shows the window and runs its event loop until the window is closed.
  ///
  /// The loop delivers the input events, paints the frames that the window
  /// has scheduled and gives the Dart event loop a chance to run, so that
  /// timers and microtasks can invalidate the window.
  Future<void> runWindow(Window window);
}

abstract interface class TextInputHandler {
  void startTextInput(Window window);
  void stopTextInput(Window window);
  void setTextInputArea(Window window, Rect area, double cursorX);
}

/// The handler that takes the frame of the window.
///
/// The host of the window sets the handler, and the window tells it every
/// change of the frame: the frame of the system comes or goes, the regions of
/// the drag move, the border of the resize changes its width.
abstract interface class WindowFrameHandler {
  /// Whether the window keeps the frame of the system.
  void setWindowBordered(Window window, bool bordered);

  /// The regions of the window that the user may drag the window by.
  void setWindowDragRegions(Window window, List<Rect> regions);

  /// The width of the border of the window that the user may resize it by.
  void setWindowResizeBorder(Window window, double thickness);

  /// The radius of the corners of the window.
  ///
  /// A window without the frame of the system rounds its corners, so the
  /// system cuts them and the desktop shows through them.
  void setWindowCornerRadius(Window window, double radius);

  /// The smoothing of the corners of the window.
  ///
  /// A window without the frame of the system draws its corners by itself,
  /// so the smoothing tells how much of a corner is a curve of its own: zero
  /// is a quarter of a circle, and one is a corner that is made of curves
  /// alone.
  void setWindowCornerSmoothing(Window window, double smoothing);

  /// Hides the window in the taskbar of the system.
  void minimizeWindow(Window window);

  /// Takes the whole screen of the display the window stands on.
  void maximizeWindow(Window window);

  /// Gives the window the size it had before it took the whole screen.
  void restoreWindow(Window window);

  /// Whether the window takes the whole screen of the display it stands on.
  bool isWindowMaximized(Window window);
}

final class Window extends PropertyOwner implements WindowHost, CssTarget {
  Window({
    String title = '',
    double width = 800,
    double height = 600,
    Color background = Color.white,
    TextLayoutFactory textLayoutFactory = const HeadlessTextLayoutFactory(),
    ImageFactory imageFactory = const UnavailableImageFactory(),
    FileReader fileReader = const UnavailableFileReader(),
    UIElement? content,
  }) : _title = title,
       _logicalSize = Size(width, height),
       _textLayoutFactory = textLayoutFactory,
       _imageFactory = imageFactory,
       _fileReader = fileReader {
    // The color of the constructor goes into the local layer of the property.
    // A color that equals the default of the property leaves no local value
    // behind, so the theme of the window paints the background of a window
    // that did not ask for a color of its own.
    setValue(backgroundProperty, StateValue.constant(background));
    overlay.mountTo(this);
    tooltipLayer.mountTo(this);
    dialogLayer.mountTo(this);
    this.content = content;
  }

  /// The background of a window that rests.
  static const defaultBackground = StateValue.constant(Color.white);

  /// The background of the window.
  ///
  /// The value holds the background of the window in every state of it, so a
  /// theme can tell how the window looks while it holds the focus.
  static const backgroundProperty = DuiProperty<Window, StateValue<Color>>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The window that owns this window.
  ///
  /// A child window stands above its parent and goes away with it. The parent
  /// is null for a window that stands alone.
  static const parentProperty = DuiProperty<Window, Window?>(
    name: 'parent',
    defaultValue: null,
  );

  /// Whether the window takes the input of its parent for itself.
  ///
  /// The flag matters for a child window: a modal child blocks the parent
  /// until it is closed.
  static const isModalProperty = DuiProperty<Window, bool>(
    name: 'isModal',
    defaultValue: false,
  );

  /// The radius of the corners of the window.
  ///
  /// A window without the frame of the system may round its corners: the
  /// drawing of the window is cut to the rounded shape, and the line around
  /// the window follows the rounding. A window that keeps the frame of the
  /// system has the corners of the system, so the radius does nothing there.
  static const cornerRadiusProperty = DuiProperty<Window, double>(
    name: 'cornerRadius',
    defaultValue: 0,
    affectsPaint: true,
  );

  /// The smoothing of the corners of the window.
  ///
  /// A corner with a radius is a quarter of a circle, and the bend of the
  /// curve jumps at the place where the curve meets the side of the window.
  /// A bigger smoothing makes the corner a curve that goes on without a break
  /// in its bend, the way the squircle of Figma does it, so the corner of the
  /// window looks softer.
  ///
  /// The value is a number from zero to one: zero keeps the quarter of a
  /// circle, and one makes the corner a curve that is made of curves alone.
  /// The smoothing of a small corner is little: the curve of a corner of a few
  /// pixels is the same with and without it.
  static const cornerSmoothingProperty = DuiProperty<Window, double>(
    name: 'cornerSmoothing',
    defaultValue: 0,
    affectsPaint: true,
  );

  /// The color of the line around the window.
  ///
  /// The line is drawn over everything the window shows, so it stands over
  /// the button that closes the window as well.
  static const borderColorProperty = DuiProperty<Window, Color?>(
    name: 'borderColor',
    defaultValue: null,
    affectsPaint: true,
  );

  /// The width of the line around the window.
  static const borderWidthProperty = DuiProperty<Window, double>(
    name: 'borderWidth',
    defaultValue: 1.0,
    affectsPaint: true,
  );

  /// The state of a window that rests.
  ///
  /// A window is neither hovered nor pressed, so only the resting value of a
  /// color fits it.
  static const WidgetState _restingState = WidgetState();

  bool _isOpen = false;

  /// The time between two clicks that make a double click.
  ///
  /// The clicks that come one after another at the same place make a double
  /// click, the way a desktop toolkit tells them apart.
  static const Duration doubleClickInterval = Duration(milliseconds: 400);

  /// The distance between two clicks that make a double click.
  static const double doubleClickDistance = 4;

  String _title;
  Size _logicalSize;
  TextLayoutFactory _textLayoutFactory;
  ImageFactory _imageFactory;
  FileReader _fileReader;
  double _devicePixelRatio = 1;
  UIElement? _content;

  /// The controllers that hear the events of the window.
  final _controllers = <EventController>[];
  FlowDirection _flowDirection = FlowDirection.leftToRight;
  Theme? _theme;
  final _implicitStyleProperties = <DuiProperty<dynamic, dynamic>>{};

  /// The layer of the window that holds the open popup.
  ///
  /// The layer is drawn above the content of the window and takes the clicks
  /// that fall outside of the popup.
  @override
  final PopupLayer overlay = PopupLayer();

  /// The layer of the window that holds the shown hint.
  ///
  /// The layer is drawn above the content of the window and above the popup,
  /// and it takes no clicks: a hint is a text for the eye, so the content
  /// under it stays alive.
  @override
  final TooltipLayer tooltipLayer = TooltipLayer();

  /// The layer of the window that holds the open dialog.
  ///
  /// The layer is drawn above everything else of the window, and it takes the
  /// clicks that fall outside of the dialog: a dialog is modal, so the content
  /// under it does not react to them.
  @override
  final DialogLayer dialogLayer = DialogLayer();
  late final FocusManager focusManager = FocusManager(this);
  UIElement? _pointerCapture;
  Set<UIElement> _hoveredElements = <UIElement>{};
  Point _lastPointerPosition = const Point(0, 0);
  TextInputHandler? textInputHandler;
  ClipboardHandler? clipboardHandler;
  FileDialogHandler? fileDialogHandler;

  /// The handler that takes the shape of the pointer of the mouse.
  ///
  /// The host of the window sets the handler, and the window tells it the
  /// shape that fits the place where the pointer stands.
  void Function(Cursor cursor)? cursorHandler;

  /// The handler that takes the title of the window.
  ///
  /// The host of the window sets the handler, and the window tells it every
  /// title that the program gives it, so the title that the system shows
  /// follows [title] while the window is on the screen.
  void Function(String title)? titleHandler;

  /// The handler that takes the frame of the window.
  ///
  /// The host of the window sets the handler, and the window tells it every
  /// change of the frame: the frame of the system comes or goes, the regions
  /// of the drag move, the border of the resize changes its width.
  WindowFrameHandler? frameHandler;

  /// The family of the system the program runs on.
  ///
  /// The host of the window names the family, and the controls of the window
  /// take their look from it: the buttons of the window stand on the left of
  /// the title bar on macOS and on the right on Windows.
  @override
  PlatformFamily platform = PlatformFamily.other;

  bool _hasSystemFrame = true;
  List<Rect> _dragRegions = const [];
  double _resizeBorder = 0;

  /// Whether the window keeps the frame of the system.
  ///
  /// A window without the frame of the system draws its own title bar, so the
  /// program draws the buttons of the window and the border that resizes it.
  /// The frame comes or goes while the window stands.
  bool get hasSystemFrame => _hasSystemFrame;
  set hasSystemFrame(bool value) {
    if (_hasSystemFrame == value) return;
    _hasSystemFrame = value;
    frameHandler?.setWindowBordered(this, value);
    // The corners of the window belong to the frame of the system, so the
    // rounding of them comes or goes with it.
    frameHandler?.setWindowCornerRadius(this, resolvedCornerRadius);
    frameHandler?.setWindowCornerSmoothing(this, resolvedCornerSmoothing);
  }

  /// The radius of the corners of the window.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) {
    if (cornerRadius == value) return;
    // The host hears about the rounding of the corners through the change of
    // the property, so the theme and the program reach it the same way.
    setValue(cornerRadiusProperty, value);
  }

  /// The radius of the corners that the window really has.
  ///
  /// A window with the frame of the system has the corners of the system, and
  /// a window that takes the whole screen of the display keeps them as well.
  double get resolvedCornerRadius {
    if (hasSystemFrame) return 0;
    if (isMaximized) return 0;
    return cornerRadius;
  }

  /// The smoothing of the corners of the window.
  double get cornerSmoothing => getValue(cornerSmoothingProperty);
  set cornerSmoothing(double value) {
    if (cornerSmoothing == value) return;
    // The host hears about the smoothing of the corners through the change of
    // the property, so the theme and the program reach it the same way.
    setValue(cornerSmoothingProperty, value);
  }

  /// The smoothing of the corners that the window really has.
  ///
  /// A window with the frame of the system has the corners of the system, and
  /// a window that takes the whole screen of the display keeps them as well.
  /// The smoothing of a window without a radius of its own is nothing, for a
  /// corner that is not there cannot be smooth.
  double get resolvedCornerSmoothing {
    if (hasSystemFrame) return 0;
    if (isMaximized) return 0;
    if (resolvedCornerRadius <= 0) return 0;
    return cornerSmoothing.clamp(0.0, 1.0);
  }

  /// Whether the window draws into a buffer that keeps the alpha of every
  /// pixel.
  ///
  /// A window without the frame of the system draws the frame of its own, so
  /// it draws into a buffer with an alpha channel: the pixels of the frame
  /// outside of the rounded shape of the window are clear, and the desktop
  /// shows through the corners of the window. The corners are smooth and not
  /// stepped, because the frame draws them with smoothing.
  ///
  /// The system of the window needs to know it when the window is made, so a
  /// window that loses the frame of the system after it was shown keeps the
  /// frame of the system.
  bool get wantsTransparentFrame => !hasSystemFrame;

  /// The color of the line around the window.
  Color? get borderColor => getValue(borderColorProperty);
  set borderColor(Color? value) => setValue(borderColorProperty, value);

  /// The width of the line around the window.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The regions of the window that the user may drag the window by.
  ///
  /// The regions stand in the units of the content of the window, and the
  /// title bar of the program names the parts of itself that the pointer takes
  /// the window with.
  @override
  List<Rect> get dragRegions => _dragRegions;
  @override
  set dragRegions(List<Rect> value) {
    if (_dragRegions.length == value.length) {
      var same = true;
      for (var index = 0; index < value.length; index++) {
        if (_dragRegions[index] != value[index]) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    _dragRegions = List<Rect>.unmodifiable(value);
    frameHandler?.setWindowDragRegions(this, _dragRegions);
  }

  /// The width of the border of the window that the user may resize it by.
  ///
  /// The border lies at the edge of the window, and a window without the frame
  /// of the system has no border of its own, so the program names the width of
  /// the border that resizes it.
  double get resizeBorder => _resizeBorder;
  set resizeBorder(double value) {
    if (_resizeBorder == value) return;
    _resizeBorder = value;
    frameHandler?.setWindowResizeBorder(this, value);
  }

  /// Hides the window in the taskbar of the system.
  @override
  void minimize() => frameHandler?.minimizeWindow(this);

  /// Takes the whole screen of the display the window stands on.
  @override
  void maximize() => frameHandler?.maximizeWindow(this);

  /// Gives the window the size it had before it took the whole screen.
  @override
  void restore() => frameHandler?.restoreWindow(this);

  /// Whether the window takes the whole screen of the display it stands on.
  @override
  bool get isMaximized => frameHandler?.isWindowMaximized(this) ?? false;

  /// The shape of the pointer of the mouse right now.
  ///
  /// The value changes when the pointer comes over another element, so a
  /// program can show the shape or react to it.
  final ObservableValue<Cursor> cursorValue = ObservableValue<Cursor>(
    Cursor.arrow,
  );

  /// The shape of the pointer of the mouse right now.
  Cursor get cursor => cursorValue.value;

  UIElement? _cursorElement;
  final _scheduler = FrameScheduler();
  final _clickWatch = Stopwatch()..start();
  final _sizeChangedListeners = <SizeChangedListener>[];
  late final _hotkeys = HotkeyRegistry()..addListener(_hotkeysChanged);
  final _hotkeyListeners = <VoidListener>[];
  HotkeyRegistry? _applicationHotkeys;
  late final _iconTheme = IconTheme()..addListener(_iconThemeChanged);
  IconTheme? _applicationIconTheme;
  _Click? _lastClick;
  bool _isVisible = false;

  /// The theme of the icons of the window.
  ///
  /// The theme holds the named icons of the window: a control that asks for an
  /// icon by its name gets the picture of it from here. The window looks at
  /// its own theme first and at the theme of the application then, so the icons
  /// of one window can differ from the icons of the others.
  @override
  IconTheme get iconTheme => _iconTheme;

  /// The window that owns this window.
  ///
  /// A child window stands above its parent and goes away with it. The parent
  /// is null for a window that stands alone.
  Window? get parent => getValue(parentProperty);
  set parent(Window? value) => setValue(parentProperty, value);

  /// Whether the window is a child of another window.
  bool get isChild => parent != null;

  /// Whether the window takes the input of its parent for itself.
  bool get isModal => getValue(isModalProperty);
  set isModal(bool value) => setValue(isModalProperty, value);

  /// Whether the window was shown and was not closed yet.
  bool get isOpen => _isOpen;

  /// The theme of the icons of the application of the window.
  ///
  /// The theme is null when the window does not belong to an application.
  IconTheme? get applicationIconTheme => _applicationIconTheme;

  set applicationIconTheme(IconTheme? value) {
    if (identical(_applicationIconTheme, value)) return;
    _applicationIconTheme?.removeListener(_iconThemeChanged);
    _applicationIconTheme = value;
    value?.addListener(_iconThemeChanged);
    _iconThemeChanged();
  }

  /// The markup of the icon of the name and of the weight.
  ///
  /// The window looks at its own theme first and at the theme of the
  /// application then. The method gives null when neither theme has an icon of
  /// that name.
  @override
  String? iconMarkup(String name, {IconWeight weight = IconWeight.regular}) =>
      _iconTheme.markupFor(name, weight: weight) ??
      _applicationIconTheme?.markupFor(name, weight: weight);

  /// The icons of the window changed, so the whole window is damaged.
  void _iconThemeChanged() {
    addFullDamage();
    requestFrame();
  }

  /// The registry of the hotkeys of the window.
  ///
  /// A key press that nothing else handled runs the command of the hotkey: a
  /// field of the window, that holds the text, takes the press of the copy
  /// before the hotkey sees it.
  @override
  HotkeyRegistry get hotkeys => _hotkeys;

  /// The registry of the hotkeys of the application of the window.
  ///
  /// The registry is null when the window does not belong to an application.
  /// The window looks at its own registry first and at the registry of the
  /// application then: the hotkeys of the application work in every window of
  /// the program.
  @override
  HotkeyRegistry? get applicationHotkeys => _applicationHotkeys;

  set applicationHotkeys(HotkeyRegistry? value) {
    if (identical(_applicationHotkeys, value)) return;
    _applicationHotkeys?.removeListener(_hotkeysChanged);
    _applicationHotkeys = value;
    value?.addListener(_hotkeysChanged);
    _hotkeysChanged();
  }

  /// Adds a listener that hears about the change of the hotkeys of the window.
  ///
  /// The listener is called when the bindings of the registry of the window or
  /// of the registry of the application change.
  @override
  void addHotkeyListener(VoidListener listener) =>
      _hotkeyListeners.add(listener);

  /// Takes the listener off the window.
  @override
  void removeHotkeyListener(VoidListener listener) =>
      _hotkeyListeners.remove(listener);

  /// The hotkeys of the window or of the application changed.
  void _hotkeysChanged() {
    for (final listener in List<VoidListener>.of(_hotkeyListeners)) {
      listener();
    }
  }

  /// The title that the system shows for the window.
  ///
  /// A window that is already on the screen takes a new title at once: the
  /// host of the window puts it into the system.
  String get title => _title;
  set title(String value) {
    if (_title == value) return;
    final oldValue = _title;
    _title = value;
    notifyPropertyChanged('title', oldValue, value);
    titleHandler?.call(value);
  }

  /// The background of the window.
  ///
  /// The value holds the background in every state of the window. Set it to a
  /// [StateValue.constant] to give the window one background in every state.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The id of the window in the stylesheet of CSS.
  ///
  /// The window is named by its type alone, so the id of the window is
  /// always empty.
  @override
  String? get styleId => null;

  /// Whether the window holds the class.
  ///
  /// The window is named by its type alone, so it holds no class.
  @override
  bool hasCssClass(String name) => false;

  /// The parent of the window for the rules of CSS.
  ///
  /// The window stands above every element of its tree, so it has no parent.
  @override
  CssTarget? get cssParent => null;

  /// The background that fits the state of the window right now.
  Color get resolvedBackground =>
      background.resolve(_restingState) ??
      defaultBackground.resolve(_restingState) ??
      Color.white;

  @override
  Size get logicalSize => _logicalSize;
  double get devicePixelRatio => _devicePixelRatio;
  bool get isVisible => _isVisible;
  @override
  Control? get focusedElement => focusManager.focusedElement;
  bool get frameScheduled => _scheduler.frameScheduled;
  int get scheduledFrameCount => _scheduler.scheduledFrameCount;
  int get layoutPassCount => _scheduler.layoutPassCount;
  int get paintPassCount => _scheduler.paintPassCount;

  /// Whether the window keeps the pixels of the expensive drawings.
  ///
  /// A shape with a gradient, a shadow or a glow is drawn once and put back at
  /// its place on the next frames, so the cache makes the frames cheaper. The
  /// cache costs memory, and a window that changes its theme often can turn it
  /// off.
  bool get cacheEnabled => _cacheEnabled;
  bool _cacheEnabled = true;
  set cacheEnabled(bool value) {
    if (_cacheEnabled == value) return;
    _cacheEnabled = value;
    requestFrame();
  }

  /// The width that the frame adds around the bounds of a changed element.
  ///
  /// A control paints a shadow and a halo outside of its bounds, so the
  /// damaged region of the frame is wider than the element itself.
  static const double damageMargin = UIElement.damageMargin;

  Rect? _damage;
  bool _damageFull = true;
  Rect? _frameDamage;

  /// Whether the frame that is being built is laid out now.
  bool _frameBuilding = false;

  /// Whether the paint of the frame that is being built has begun.
  bool _framePainting = false;

  /// The region of the window that the frame paints.
  ///
  /// The value is null when the frame paints the whole window. An element
  /// that stands outside of the region keeps the pixels of the last frame, so
  /// the frame does not paint it again.
  @override
  Rect? get frameDamage => _frameDamage;

  /// Whether the paint of the frame that is being built is still ahead.
  ///
  /// A change that happens before the paint of the frame is taken by that
  /// paint, so the frame needs no other one. A change that happens while the
  /// frame is painted needs a frame of its own.
  @override
  bool get isFramePaintPending => _frameBuilding && !_framePainting;

  /// Adds the region of an element that changed to the damaged region.
  ///
  /// The frame repaints only the damaged region, so an animation of a small
  /// control does not repaint the whole window. The region of the element is
  /// widened by the margin of the window and by the margin of the element
  /// itself, so the shadow and the halo of the control are repainted too.
  @override
  void addPaintDamage(UIElement element) {
    if (_damageFull) return;
    final bounds = element.bounds;
    if (bounds.width <= 0 || bounds.height <= 0) {
      addFullDamage();
      return;
    }
    final margin = damageMargin + element.subtreePaintMargin;
    final rect = Rect.fromLTWH(
      bounds.left - margin,
      bounds.top - margin,
      bounds.width + margin * 2,
      bounds.height + margin * 2,
    );
    final current = _damage;
    if (current == null) {
      _damage = rect;
      return;
    }
    final left = current.left < rect.left ? current.left : rect.left;
    final top = current.top < rect.top ? current.top : rect.top;
    final right = current.right > rect.right ? current.right : rect.right;
    final bottom = current.bottom > rect.bottom ? current.bottom : rect.bottom;
    _damage = Rect.fromLTWH(left, top, right - left, bottom - top);
  }

  /// Marks the whole window as damaged.
  ///
  /// The next frame repaints the whole window. A change of the layout or of
  /// the theme moves the controls around, so the whole window is damaged.
  @override
  void addFullDamage() {
    _damageFull = true;
    _damage = null;
  }

  /// Marks the frame as a frame that paints the whole window.
  ///
  /// The backend tells the toolkit when the pixels of the window are gone, so
  /// the frame has to paint the whole window and not only the region that
  /// changed. The region of the frame is what the elements use to know if
  /// they have to paint themselves again, so a frame that paints the whole
  /// window has no region.
  void paintWholeWindow() {
    _frameDamage = null;
  }

  /// The region of the window that the next frame has to repaint.
  ///
  /// The value is null when the whole window has to be repainted. The region
  /// is taken, so a change that happens while the frame is painted belongs to
  /// the next frame.
  Rect? takePaintDamage() {
    final full = _damageFull;
    final damage = _damage;
    _damageFull = false;
    _damage = null;
    if (full) {
      _frameDamage = null;
      return null;
    }
    final region = _damageWithLayers(damage);
    _frameDamage = region;
    return region;
  }

  /// Joins the regions of the layers that stand above the content to the
  /// region of the frame.
  ///
  /// A popup, a hint or a dialog stands above the content of the window and
  /// covers a part of it. The content under such a layer has to be painted
  /// again where the layer stands over it, so the region of every layer that
  /// is open joins the region of the frame. The layers themselves stay where
  /// they are, so the rest of the window keeps the pixels of the last frame
  /// and a button of a dialog does not repaint the whole window.
  Rect? _damageWithLayers(Rect? damage) {
    var region = damage;
    void join(Rect rect, double margin) {
      final grown = Rect.fromLTWH(
        rect.left - margin,
        rect.top - margin,
        rect.width + margin * 2,
        rect.height + margin * 2,
      );
      final current = region;
      if (current == null) {
        region = grown;
        return;
      }
      final left = current.left < grown.left ? current.left : grown.left;
      final top = current.top < grown.top ? current.top : grown.top;
      final right = current.right > grown.right ? current.right : grown.right;
      final bottom = current.bottom > grown.bottom
          ? current.bottom
          : grown.bottom;
      region = Rect.fromLTWH(left, top, right - left, bottom - top);
    }

    if (overlay.isVisible) {
      // The arrow of a popup stands between the popup and the thing that
      // opened it, so the region of the popup grows by the size of the arrow,
      // and the shadow of the content of the popup falls around it.
      join(
        overlay.popupRect,
        damageMargin +
            overlay.arrowSize +
            (overlay.content?.subtreePaintMargin ?? 0),
      );
    }
    if (tooltipLayer.isVisible) {
      join(
        tooltipLayer.contentRect,
        damageMargin + (tooltipLayer.content?.subtreePaintMargin ?? 0),
      );
    }
    if (dialogLayer.isVisible) {
      join(
        dialogLayer.dialogRect,
        damageMargin + (dialogLayer.content?.subtreePaintMargin ?? 0),
      );
    }
    return region;
  }

  void setFrameRequestHandler(void Function()? handler) {
    _scheduler.setFrameRequestHandler(handler);
  }

  @override
  void startTextInput(Control control) {
    if (_isVisible && identical(focusManager.focusedElement, control)) {
      textInputHandler?.startTextInput(this);
    }
  }

  @override
  void stopTextInput(Control control) {
    textInputHandler?.stopTextInput(this);
  }

  @override
  void updateTextInputArea(Control control, Rect area, double cursorX) {
    if (_isVisible && identical(focusManager.focusedElement, control)) {
      textInputHandler?.setTextInputArea(this, area, cursorX);
    }
  }

  @override
  String? readClipboardText() => clipboardHandler?.readClipboardText();

  @override
  bool writeClipboardText(String text) =>
      clipboardHandler?.writeClipboardText(text) ?? false;

  @override
  bool hasClipboardData(String mimeType) =>
      clipboardHandler?.hasClipboardData(mimeType) ?? false;

  @override
  Uint8List? readClipboardData(String mimeType) =>
      clipboardHandler?.readClipboardData(mimeType);

  @override
  bool writeClipboardData(Map<String, List<int>> formats) =>
      clipboardHandler?.writeClipboardData(formats) ?? false;

  @override
  List<String> readClipboardMimeTypes() =>
      clipboardHandler?.readClipboardMimeTypes() ?? const <String>[];

  @override
  bool clearClipboard() => clipboardHandler?.clearClipboard() ?? false;

  @override
  Future<String?> showOpenFileDialog({
    String? title,
    String? initialDirectory,
    List<FileDialogFilter> filters = const [],
  }) =>
      fileDialogHandler?.showOpenFileDialog(
        this,
        title: title,
        initialDirectory: initialDirectory,
        filters: filters,
      ) ??
      Future<String?>.value();

  /// Shows the save-file dialog of the system over the window.
  ///
  /// The dialog returns the path of the file that the user chose, and null
  /// when the user closed it without choosing a file.
  @override
  Future<String?> showSaveFileDialog({
    String? title,
    String? initialDirectory,
    String? defaultName,
    List<FileDialogFilter> filters = const [],
  }) =>
      fileDialogHandler?.showSaveFileDialog(
        this,
        title: title,
        initialDirectory: initialDirectory,
        defaultName: defaultName,
        filters: filters,
      ) ??
      Future<String?>.value();

  @override
  double get displayScale => _devicePixelRatio;

  @override
  TextLayoutFactory get textLayoutFactory => _textLayoutFactory;
  set textLayoutFactory(TextLayoutFactory value) {
    if (identical(_textLayoutFactory, value)) return;
    _textLayoutFactory = value;
    _content?.invalidateMeasure();
    requestFrame();
  }

  /// The factory that decodes pictures for the window.
  ///
  /// The native host gives the window its factory when the window is shown,
  /// so a control that needs a picture gets it.
  @override
  ImageFactory get imageFactory => _imageFactory;
  set imageFactory(ImageFactory value) {
    if (identical(_imageFactory, value)) return;
    _imageFactory = value;
    _content?.invalidateMeasure();
    requestFrame();
  }

  /// The reader that reads the files of the window.
  ///
  /// The native host gives the window its reader when the window is shown,
  /// so a control that needs a file gets it.
  @override
  FileReader get fileReader => _fileReader;
  set fileReader(FileReader value) {
    if (identical(_fileReader, value)) return;
    _fileReader = value;
    _content?.invalidateMeasure();
    requestFrame();
  }

  void updateDevicePixelRatio(double value) {
    if (value <= 0 || value == _devicePixelRatio) return;
    final oldValue = _devicePixelRatio;
    _devicePixelRatio = value;
    _content?.invalidateMeasure();
    // The window stands on pixels of another size, so every control moved and
    // the whole window is painted again.
    addFullDamage();
    requestFrame();
    notifyPropertyChanged('devicePixelRatio', oldValue, value);
  }

  UIElement? get content => _content;

  /// The direction the layout of the window follows.
  ///
  /// The content of the window and its descendants follow the direction, so
  /// the whole tree can be laid out from right to left. The direction is
  /// inherited, so the content of the window may keep a direction of its own.
  FlowDirection get flowDirection => _flowDirection;
  set flowDirection(FlowDirection value) {
    if (_flowDirection == value) return;
    _flowDirection = value;
    _applyFlowDirection(_content);
    _applyFlowDirection(overlay);
    requestFrame();
  }

  /// Gives the direction of the window to the root of a tree.
  void _applyFlowDirection(UIElement? element) {
    element?.setInheritedValue(UIElement.flowDirectionProperty, _flowDirection);
  }

  /// The theme of the window.
  ///
  /// The content of the window and its descendants follow the theme, so the
  /// whole tree takes the look of the theme at once. The theme is inherited,
  /// so the content of the window may keep a theme of its own. The theme
  /// paints the window itself too, so the background of the window is a color
  /// of the theme like the colors of the controls.
  Theme? get theme => _theme;
  set theme(Theme? value) {
    if (identical(_theme, value)) return;
    _theme = value;
    _applyThemeStyles(value);
    _applyTheme(_content, value);
    // The layers of the window stand above its content, and they follow the
    // theme of the window as well: the popup, the hint and the dialog of the
    // window are painted by the theme too.
    _applyLayerThemes();
    // The theme paints the background of the window and the look of every
    // control, so the whole window is damaged.
    addFullDamage();
    requestFrame();
  }

  /// The theme of the layers that stand above the content of the window.
  ///
  /// The layers are not a part of the tree of the content, so they cannot
  /// inherit the theme of that tree. They take the theme of the window, and
  /// the theme of the root of the content when the window has none of its
  /// own: a program that gives the theme to the root of its tree gets its
  /// dialogs, its popups and its hints in the same theme.
  Theme? get _layerTheme => _theme ?? _content?.theme;

  /// Gives the theme of the window to the layers above its content.
  void _applyLayerThemes() {
    final theme = _layerTheme;
    _applyTheme(overlay, theme);
    _applyTheme(tooltipLayer, theme);
    _applyTheme(dialogLayer, theme);
  }

  /// The theme of the root of the content changed.
  void _contentThemeChanged(PropertyChangedEvent event) {
    if (!identical(event.property, UIElement.themeProperty)) return;
    _applyLayerThemes();
    addFullDamage();
    requestFrame();
  }

  /// Gives a theme to the root of a tree.
  void _applyTheme(UIElement? element, Theme? theme) {
    if (element == null) return;
    if (theme == null) {
      element.clearInheritedValue(UIElement.themeProperty);
    } else {
      element.setInheritedValue(UIElement.themeProperty, theme);
    }
  }

  /// Applies the styles of a theme to the window.
  ///
  /// A style of a theme reaches the window itself, so a theme paints the
  /// background of the window the same way it paints the controls. The values
  /// of the styles are written into the implicit layer, so the value that the
  /// program set keeps its priority. The styles of the theme are applied in
  /// the order they come: a style that comes later covers a style that came
  /// earlier.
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

  /// Applies the rules of the stylesheet of CSS to the window.
  ///
  /// The window is a target of the rules as well, so a theme paints the page
  /// of the program with the same table of styles that paints the controls.
  /// The values of the rules go into the implicit layer, so the value that the
  /// program set keeps its priority.
  void _applyCssStyles(Theme theme) {
    final sheet = theme.allCss;
    if (sheet == null) return;
    final values = sheet.valuesFor(this);
    for (final entry in values.entries) {
      setImplicitValue(entry.key, entry.value);
      _implicitStyleProperties.add(entry.key);
    }
  }

  @override
  void onDuiPropertyChanged<T>(
    DuiProperty<dynamic, T> property,
    T oldValue,
    T newValue,
  ) {
    if (identical(property, backgroundProperty)) {
      requestFrame();
      notifyPropertyChanged('background', oldValue, newValue);
      return;
    }
    if (identical(property, cornerRadiusProperty)) {
      // The theme may give the window its corners, so the host hears about
      // the rounding of them as well.
      frameHandler?.setWindowCornerRadius(this, resolvedCornerRadius);
      frameHandler?.setWindowCornerSmoothing(this, resolvedCornerSmoothing);
    }
    if (identical(property, cornerSmoothingProperty)) {
      // The frame of the window paints the background of the window, so the
      // host hears about the smoothing of the corners as well.
      frameHandler?.setWindowCornerSmoothing(this, resolvedCornerSmoothing);
    }
    super.onDuiPropertyChanged(property, oldValue, newValue);
  }

  /// A snapshot of the semantics of the content tree.
  ///
  /// The tree is built on demand and reads the focus and the selection at the
  /// moment of the build.
  SemanticsTree get semanticsTree {
    final content = _content;
    return content == null
        ? SemanticsTree.empty()
        : SemanticsTree.fromElement(content);
  }

  @override
  UIElement? get rootElement => _content;
  set content(UIElement? value) {
    if (identical(_content, value)) return;
    _clearHover();
    // The element under the pointer is gone, so the pointer takes the usual
    // shape again.
    _updateCursor(null);
    final old = _content;
    // The controllers of the window follow the content, so they are taken off
    // the old content and put on the new one.
    for (final controller in _controllers) {
      old?.removeController(controller);
    }
    // The layers follow the theme of the root of the content, so the window
    // stops watching the theme of the old content and watches the new one.
    old?.removePropertyListener(_contentThemeChanged);
    old?.attachToParent(null);
    old?.mountTo(null);
    _content = value;
    _content?.attachToParent(null);
    _content?.addPropertyListener(_contentThemeChanged);
    _applyFlowDirection(_content);
    _applyTheme(_content, _theme);
    _applyLayerThemes();
    _content?.mountTo(this);
    for (final controller in _controllers) {
      _content?.addController(controller);
    }
    // The content of the window changed, so the window is painted whole.
    addFullDamage();
    requestFrame();
  }

  /// Attaches the controller to the window.
  ///
  /// The controller hears the events of the whole tree of the window: the tree
  /// of the content and the tree of the layer that holds the open popups. The
  /// controller hears the events in the phase it says, so a controller in the
  /// capture phase hears the event before the element under the pointer, and a
  /// controller in the bubble phase hears it after.
  ///
  /// The controller follows the content of the window, so it keeps hearing the
  /// events when the content is replaced.
  ///
  /// The same controller can be attached to several windows and to several
  /// elements at the same time.
  void addController(EventController controller) {
    if (_controllers.contains(controller)) return;
    _controllers.add(controller);
    _content?.addController(controller);
    overlay.addController(controller);
  }

  /// Takes the controller off the window.
  void removeController(EventController controller) {
    if (!_controllers.remove(controller)) return;
    _content?.removeController(controller);
    overlay.removeController(controller);
  }

  Future<void> show() async {
    _isVisible = true;
    _isOpen = true;
    final focused = focusManager.focusedElement;
    if (focused != null) {
      startTextInput(focused);
      focused.onTextInputActivated();
    }
    requestFrame();
  }

  /// The program asks the window before it closes.
  ///
  /// The handler returns whether the window may close. A window that the
  /// program does not let close stays open, and the program closes it later
  /// when it lets it. The program asks the window when the user closes it with
  /// the cross of the system, and the window asks it when the program closes
  /// the window itself.
  bool Function(Window window)? onCloseRequested;

  /// The handler that closes the window of the system.
  ///
  /// The host of the window sets the handler, and the window calls it when
  /// the program closes the window: the window of the system goes away with
  /// the window of the program, so the loop of the program ends instead of
  /// spinning on a window that is not there any more.
  void Function(Window window)? closeHandler;

  /// Closes the window.
  ///
  /// The method returns whether the window closed: a window that the program
  /// does not let close stays open, and the method returns false. A window
  /// that is closed already stays closed, and the method returns true.
  @override
  bool close() {
    if (!_isOpen) return true;
    final requested = onCloseRequested;
    if (requested != null && !requested(this)) return false;
    _isVisible = false;
    _isOpen = false;
    _clearHover();
    _content?.mountTo(null);
    overlay.mountTo(null);
    tooltipLayer.mountTo(null);
    dialogLayer.mountTo(null);
    // The window of the system goes away with the window of the program.
    closeHandler?.call(this);
    return true;
  }

  /// Shows the dialog over the content of the window and waits for the answer.
  ///
  /// The dialog is modal: the content of the window is dimmed under it and does
  /// not react to the clicks, and the Escape key closes the dialog.
  Future<DialogResult> showDialog(Dialog dialog) => dialog.show(window: this);

  /// Releases the content tree and the resources it owns.
  ///
  /// Closing a window does not dispose the content, so a window can be closed
  /// and opened again. Call [dispose] when the window is not needed any more.
  @override
  void dispose() {
    final content = _content;
    this.content = null;
    content?.dispose();
    for (final controller in _controllers) {
      overlay.removeController(controller);
    }
    _controllers.clear();
    overlay.dispose();
    tooltipLayer.dispose();
    dialogLayer.dispose();
    super.dispose();
  }

  void resize(double width, double height) {
    final size = Size(width, height);
    if (_logicalSize == size) return;
    _logicalSize = size;
    // The listeners hear about the new size before the tree is measured again,
    // so a widget that watches the size changes its state in the same frame.
    for (final listener in List<SizeChangedListener>.of(
      _sizeChangedListeners,
    )) {
      listener(size);
    }
    _content?.invalidateMeasure();
    // The size of the window changed, so every control moved and the whole
    // window is painted again.
    addFullDamage();
    requestFrame();
  }

  /// Adds a listener that hears about the new size of the window.
  ///
  /// The listener is called when the window takes a new size. A window that was
  /// made with a size does not call the listener: the size of the window is
  /// known from the start.
  @override
  void addSizeChangedListener(SizeChangedListener listener) {
    _sizeChangedListeners.add(listener);
  }

  /// Takes the listener off the window.
  @override
  void removeSizeChangedListener(SizeChangedListener listener) {
    _sizeChangedListeners.remove(listener);
  }

  @override
  void requestFrame() => _scheduler.requestFrame();

  @override
  bool requestFocus(Control control) => focusManager.requestFocus(control);

  @override
  void validateFocus() => focusManager.validate();

  @override
  bool capturePointer(UIElement element) {
    if (!element.isMounted || !identical(element.window, this)) return false;
    // A disabled element does not take the pointer.
    if (!element.isEnabled) return false;
    _pointerCapture = element;
    return true;
  }

  @override
  void releasePointer(UIElement element) {
    if (identical(_pointerCapture, element)) _pointerCapture = null;
  }

  @override
  bool hasPointerCapture(UIElement element) =>
      identical(_pointerCapture, element);

  void dispatchPointerDown(
    Point position, {
    PointerButton button = PointerButton.primary,
    bool shiftPressed = false,
    bool controlPressed = false,
    bool metaPressed = false,
    bool altPressed = false,
  }) {
    updateLayout();
    // The focus that comes from the pointer shows no ring of the keyboard, so
    // the source is told before the press reaches the control that takes the
    // focus.
    focusManager.setFocusSource(fromKeyboard: false);
    final target = _hitTest(position);
    if (target == null) return;
    final count = _clickCount(position, button);
    final preview = PointerEventArgs(
      pointerId: 1,
      position: position,
      button: button,
      clickCount: count,
      shiftPressed: shiftPressed,
      controlPressed: controlPressed,
      metaPressed: metaPressed,
      altPressed: altPressed,
    )..originalSource = target;
    target.raiseEvent(UIElement.previewPointerDown, preview);
    if (preview.handled) return;
    target.raiseEvent(
      UIElement.pointerDown,
      PointerEventArgs(
        pointerId: 1,
        // The element sees the place in its own space, so the change of
        // the drawing of its ancestors is taken back.
        position: target.localPositionOf(position),
        button: button,
        clickCount: count,
        shiftPressed: shiftPressed,
        controlPressed: controlPressed,
        metaPressed: metaPressed,
        altPressed: altPressed,
      )..originalSource = target,
    );
  }

  /// The number of the click that the pointer makes at the position.
  ///
  /// The clicks that come one after another at the same place make a double
  /// click, so the second click of the pair counts as two.
  int _clickCount(Point position, PointerButton button) {
    final now = _clickWatch.elapsedMicroseconds;
    final last = _lastClick;
    if (last != null &&
        last.button == button &&
        now - last.time <= doubleClickInterval.inMicroseconds &&
        (last.position.x - position.x).abs() <= doubleClickDistance &&
        (last.position.y - position.y).abs() <= doubleClickDistance) {
      final count = last.count + 1;
      _lastClick = _Click(position, button, now, count);
      return count;
    }
    _lastClick = _Click(position, button, now, 1);
    return 1;
  }

  void dispatchPointerMove(
    Point position, {
    bool shiftPressed = false,
    bool controlPressed = false,
    bool metaPressed = false,
    bool altPressed = false,
  }) {
    final hit = _hitTest(position);
    final target = _pointerCapture ?? hit;
    _lastPointerPosition = position;
    _updateHover(target, position);
    // The shape of the pointer follows the element under it, and the pointer
    // that is held by a control does not change the shape of the place where
    // the pointer stands.
    _updateCursor(hit);
    target?.raiseEvent(
      UIElement.pointerMove,
      PointerEventArgs(
        pointerId: 1,
        position: target.localPositionOf(position),
        shiftPressed: shiftPressed,
        controlPressed: controlPressed,
        metaPressed: metaPressed,
        altPressed: altPressed,
      )..originalSource = target,
    );
  }

  /// Tells the controls that the pointer came over them and that it left them.
  ///
  /// The state of the pointer over a control goes with the event, so a control
  /// that the pointer left is not pressed any more. The pointer that is held
  /// by a control keeps the state of that control, so the events of the pointer
  /// follow the control that holds it.
  void _updateHover(UIElement? target, Point position) {
    // The pointer is over the element and over the way of that element to the
    // root of the tree, so every element of the way says that the pointer is
    // over it.
    final next = <UIElement>{};
    UIElement? current = target;
    while (current != null) {
      next.add(current);
      current = current.logicalParent;
    }
    for (final element in _hoveredElements.difference(next)) {
      if (element is Control) element.updatePointerOver(false);
      element.raiseEvent(UIElement.pointerLeave, _pointerArgs(position));
    }
    for (final element in next.difference(_hoveredElements)) {
      if (element is Control) element.updatePointerOver(true);
      element.raiseEvent(UIElement.pointerEnter, _pointerArgs(position));
    }
    _hoveredElements = next;
  }

  void _clearHover() {
    for (final element in _hoveredElements) {
      if (element is Control) element.updatePointerOver(false);
      element.raiseEvent(
        UIElement.pointerLeave,
        _pointerArgs(_lastPointerPosition),
      );
    }
    _hoveredElements = <UIElement>{};
  }

  /// The shape of the pointer follows the element under it.
  ///
  /// The window tells the host the shape that fits the element under the
  /// pointer, and the host shows it in the system of the window.
  void _updateCursor(UIElement? target) {
    _watchCursorElement(target);
    final cursor = target?.cursor ?? Cursor.arrow;
    if (cursor == cursorValue.value) return;
    cursorValue.value = cursor;
    cursorHandler?.call(cursor);
  }

  /// The window watches the element under the pointer, so the shape follows
  /// the change of the shape of that element.
  void _watchCursorElement(UIElement? element) {
    if (identical(_cursorElement, element)) return;
    _cursorElement?.removePropertyListener(_cursorChanged);
    _cursorElement = element;
    element?.addPropertyListener(_cursorChanged);
  }

  /// The element under the pointer took another shape.
  void _cursorChanged(PropertyChangedEvent event) {
    if (!identical(event.property, UIElement.cursorProperty)) return;
    _updateCursor(_cursorElement);
  }

  /// The arguments of the events of the pointer.
  PointerEventArgs _pointerArgs(Point position) =>
      PointerEventArgs(pointerId: 1, position: position);

  void dispatchPointerUp(
    Point position, {
    PointerButton button = PointerButton.primary,
    bool shiftPressed = false,
    bool controlPressed = false,
    bool metaPressed = false,
    bool altPressed = false,
  }) {
    final target = _pointerCapture ?? _hitTest(position);
    target?.raiseEvent(
      UIElement.pointerUp,
      PointerEventArgs(
        pointerId: 1,
        position: target.localPositionOf(position),
        button: button,
        shiftPressed: shiftPressed,
        controlPressed: controlPressed,
        metaPressed: metaPressed,
        altPressed: altPressed,
      )..originalSource = target,
    );
    if (button == PointerButton.primary) _pointerCapture = null;
  }

  void dispatchMouseWheel(
    Point position, {
    double deltaX = 0,
    double deltaY = 0,
  }) {
    if (!deltaX.isFinite || !deltaY.isFinite) {
      throw ArgumentError('Mouse wheel deltas must be finite.');
    }
    updateLayout();
    final target = _hitTest(position);
    target?.raiseEvent(
      UIElement.mouseWheel,
      MouseWheelEventArgs(position: position, deltaX: deltaX, deltaY: deltaY)
        ..originalSource = target,
    );
  }

  void dispatchTextInput(String text) {
    focusManager.focusedElement?.raiseEvent(
      UIElement.textInput,
      TextInputEventArgs(text),
    );
  }

  void dispatchTextEditing(
    String text, {
    int compositionStart = -1,
    int compositionLength = -1,
  }) {
    focusManager.focusedElement?.raiseEvent(
      UIElement.textEditing,
      TextEditingEventArgs(
        text,
        compositionStart: compositionStart,
        compositionLength: compositionLength,
      ),
    );
  }

  void dispatchKeyDown(
    String key, {
    bool shiftPressed = false,
    bool controlPressed = false,
    bool metaPressed = false,
    bool altPressed = false,
    int physicalKeyCode = 0,
    int logicalKeyCode = 0,
  }) {
    // The focus that comes from the keyboard shows the ring of the focus, so
    // the source is told before the key reaches the control that takes the
    // focus.
    focusManager.setFocusSource(fromKeyboard: true);
    final args = KeyEventArgs(
      key,
      shiftPressed: shiftPressed,
      controlPressed: controlPressed,
      metaPressed: metaPressed,
      altPressed: altPressed,
      physicalKeyCode: physicalKeyCode,
      logicalKeyCode: logicalKeyCode,
    );
    focusManager.focusedElement?.raiseEvent(UIElement.keyDown, args);
    if (!args.handled && _handleHotkey(args)) {
      // The hotkey of the window ran its command, so the press is taken.
      args.handled = true;
    }
    if (!args.handled && key == 'enter' && !controlPressed && !metaPressed) {
      // The Return key takes the default button of the window, even when the
      // focus stands somewhere else.
      final button = defaultButton;
      if (button != null) {
        button.activate();
        args.handled = true;
      }
    }
    if (!args.handled && key == 'tab' && !controlPressed && !metaPressed) {
      focusManager.moveFocus(reverse: shiftPressed);
    }
  }

  /// Runs the command of the hotkey that the press matches.
  ///
  /// The window looks at its own registry first and at the registry of the
  /// application then.
  bool _handleHotkey(KeyEventArgs args) {
    if (_hotkeys.handle(args)) return true;
    return _applicationHotkeys?.handle(args) ?? false;
  }

  /// The default button of the window, if it has one.  ///
  /// The default button is the button that the Return key of the keyboard
  /// takes, even when the focus stands somewhere else. The window looks for
  /// the first button of its content that says that it is the default one.
  Button? get defaultButton => _findDefaultButton(_content);

  /// Looks for the default button in the tree of the window.
  static Button? _findDefaultButton(UIElement? element) {
    if (element == null) return null;
    if (element is Button &&
        element.isDefault &&
        element.isEnabled &&
        element.isVisible) {
      return element;
    }
    for (final child in element.logicalChildren) {
      final found = _findDefaultButton(child);
      if (found != null) return found;
    }
    return null;
  }

  void updateLayout() {
    _scheduler.layout(() {
      final root = _content;
      if (root != null) {
        root.measure(logicalSize);
        root.arrange(
          Rect.fromLTWH(0, 0, logicalSize.width, logicalSize.height),
        );
      }
      overlay.measure(logicalSize);
      overlay.arrange(
        Rect.fromLTWH(0, 0, logicalSize.width, logicalSize.height),
      );
      tooltipLayer.measure(logicalSize);
      tooltipLayer.arrange(
        Rect.fromLTWH(0, 0, logicalSize.width, logicalSize.height),
      );
      dialogLayer.measure(logicalSize);
      dialogLayer.arrange(
        Rect.fromLTWH(0, 0, logicalSize.width, logicalSize.height),
      );
    });
  }

  void renderFrame(DrawingContext context) {
    if (!_scheduler.tryBeginFrame()) return;
    // The frame is built now: a change that happens while it is laid out is
    // taken by the paint that follows it.
    _frameBuilding = true;
    try {
      if (!_isVisible) return;
      final root = _content;
      if (root == null &&
          !overlay.isVisible &&
          !tooltipLayer.isVisible &&
          !dialogLayer.isVisible) {
        return;
      }
      updateLayout();
      final size = logicalSize;
      final radius = resolvedCornerRadius;
      final smoothing = resolvedCornerSmoothing;
      if (radius > 0) {
        // The corners of the window are round, so the drawing of the window is
        // cut to the rounded shape: the fill of the button that closes the
        // window follows the rounding of the corner. The cut of a smooth
        // corner follows the same shape as the line of the window, so no gap
        // shows between them.
        if (smoothing > 0) {
          context.pushClipSquircle(
            Rect.fromLTWH(0, 0, size.width, size.height),
            radius,
            radius,
            smoothing,
          );
        } else {
          context.pushClipRRect(
            Rect.fromLTWH(0, 0, size.width, size.height),
            radius,
            radius,
          );
        }
      }
      try {
        _framePainting = true;
        try {
          _scheduler.paint(() {
            root?.render(context);
            overlay.render(context);
            tooltipLayer.render(context);
            dialogLayer.render(context);
            _drawBorder(context, size, radius, smoothing);
          });
        } finally {
          _framePainting = false;
        }
      } finally {
        if (radius > 0) context.popClip();
      }
    } finally {
      _frameBuilding = false;
      _frameDamage = null;
    }
  }

  /// Draws the line around the window.
  ///
  /// The line is drawn over everything the window shows, so it stands over the
  /// button that closes the window as well, and it follows the rounding of
  /// the corners of the window. The line of a smooth corner is made of the
  /// same curve as the cut of the corner, so the line keeps the same distance
  /// to the edge of the window all the way round.
  void _drawBorder(
    DrawingContext context,
    Size size,
    double radius,
    double smoothing,
  ) {
    // A window with the frame of the system has the border of the system, so
    // the line of the theme is only for the window without it.
    if (hasSystemFrame) return;
    final color = borderColor;
    final width = borderWidth;
    if (color == null || color.alpha == 0 || width <= 0) return;
    if (size.width <= 0 || size.height <= 0) return;
    // The line stands at the edge of the window, and half of its width lies
    // outside of the shape, so the line is drawn half a pixel inside.
    final inset = width / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - width,
      size.height - width,
    );
    final round = math.max(0.0, radius - inset);
    final paint = Paint(color, strokeWidth: width);
    if (smoothing > 0) {
      context.drawSquircleRect(rect, round, round, smoothing, paint);
    } else {
      context.drawRoundedRect(rect, round, round, paint);
    }
  }

  /// The control under the position.
  ///
  /// The dialog of the window is above everything else and the overlay of the
  /// window is above its content, so they are checked first.
  UIElement? _hitTest(Point position) {
    if (dialogLayer.isOpen) {
      // A dialog is modal: it takes the clicks that fall outside of it, and
      // the content under the dialog does not react to them. The buttons of
      // the window are the exception: a user has to be able to close the
      // window that holds the dialog.
      final dialogTarget = dialogLayer.hitTest(position);
      if (dialogTarget != null && !identical(dialogTarget, dialogLayer)) {
        return dialogTarget;
      }
      final live = _content?.hitTest(position);
      if (live != null && _isLiveUnderModal(live)) return live;
      return dialogLayer;
    }
    final overlayTarget = overlay.hitTest(position);
    if (overlayTarget != null) return overlayTarget;
    return _content?.hitTest(position);
  }

  /// Whether the element stays alive under a modal dialog.
  ///
  /// The answer of an element says for the element itself and for everything
  /// that stands inside it, so the search walks up the tree of the element.
  static bool _isLiveUnderModal(UIElement element) {
    UIElement? current = element;
    while (current != null) {
      if (current.isLiveUnderModal) return true;
      current = current.logicalParent;
    }
    return false;
  }
}

/// A click that the pointer made.
final class _Click {
  const _Click(this.position, this.button, this.time, this.count);

  final Point position;
  final PointerButton button;

  /// The moment of the click in microseconds of the clock of the window.
  final int time;

  /// How many clicks in a row the pointer made at the place.
  final int count;
}
