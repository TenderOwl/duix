import 'dart:math' as math;

import 'animation.dart';
import 'controllers/drag_controller.dart';
import 'controllers/event_controller.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'properties.dart';
import 'scale.dart';
import 'split_handle.dart';
import 'state_value.dart';
import 'ui_element.dart';

/// The machinery that the kinds of a split view share.
///
/// A split view has two parts and a border between them. The border can be
/// dragged, so the width of one of the parts follows the pointer. That part
/// may step over the other one when the window is narrow: it stands above it
/// as a panel and slides in and out.
///
/// The part that has the width stands either at the start of the direction or
/// at its end, and the border stands between the two parts. The panel that
/// steps over the other one slides out to the edge of the window on its own
/// side.
abstract class SplitViewBase extends Control {
  SplitViewBase({UIElement? first, UIElement? second, bool panelShown = false})
    : _isPanelShown = panelShown {
    _handle = SplitHandle(onDragged: _dragged)..attachToParent(this);
    // The parts belong to the split view, so the split view hears the events
    // of a part as well.
    firstPane = first;
    secondPane = second;
    // The press outside of the panel belongs to the split view itself, so the
    // panel closes before the content under it sees the press.
    addController(
      EventController(phase: EventPhase.capture)
        ..addHandler(UIElement.pointerDown, _pointerDown),
    );
  }

  /// The color of the line of the border.
  static const Color defaultHandleColor = Color(0x1F000000);

  /// The width of the band around the line that takes the pointer.
  ///
  /// The line of the border is thin, so a band of a few pixels around it
  /// takes the pointer: the band is wider than the line and it is centered on
  /// it.
  static const double defaultHandleWidth = 6;

  /// The color of the line of the border under the pointer.
  ///
  /// A color of no color keeps the line as it is under the pointer as well.
  static const Color defaultHandleHoverColor = Color(0x00000000);

  /// The time the pointer rests over the line before the line stands out.
  static const Duration defaultHandleHoverDelay = Duration(milliseconds: 120);

  /// The color of the shadow under a panel that stands over the other part.
  static const Color defaultShadowColor = Color(0x33000000);

  /// The softness of the shadow under a panel that stands over the other part.
  static const double defaultShadowBlur = 12;

  /// The color of the line of the border.
  static const handleColorProperty =
      DuiProperty<SplitViewBase, StateValue<Color>>(
        name: 'handleColor',
        defaultValue: StateValue.constant(defaultHandleColor),
        affectsPaint: true,
      );

  /// The width of the band around the line of the border that takes the
  /// pointer.
  static const handleWidthProperty = DuiProperty<SplitViewBase, double>(
    name: 'handleWidth',
    defaultValue: defaultHandleWidth,
    affectsMeasure: true,
  );

  /// The color of the line of the border under the pointer.
  static const handleHoverColorProperty = DuiProperty<SplitViewBase, Color>(
    name: 'handleHoverColor',
    defaultValue: defaultHandleHoverColor,
    affectsPaint: true,
  );

  /// The time the pointer rests over the line of the border before the line
  /// stands out.
  static const handleHoverDelayProperty = DuiProperty<SplitViewBase, Duration>(
    name: 'handleHoverDelay',
    defaultValue: defaultHandleHoverDelay,
    affectsPaint: true,
  );

  /// The color of the shadow under a panel that stands over the other part.
  static const shadowColorProperty = DuiProperty<SplitViewBase, Color>(
    name: 'shadowColor',
    defaultValue: defaultShadowColor,
    affectsPaint: true,
  );

  /// The softness of the shadow under a panel that stands over the other part.
  static const shadowBlurProperty = DuiProperty<SplitViewBase, double>(
    name: 'shadowBlur',
    defaultValue: defaultShadowBlur,
    affectsPaint: true,
  );

  UIElement? _first;
  UIElement? _second;
  late final SplitHandle _handle;
  late final ValueAnimation _reveal = ValueAnimation(
    duration: const Duration(milliseconds: 200),
    onChanged: _revealed,
  );

  Rect _area = Rect.zero;
  double _revealValue = 0;
  bool _isPanelShown;
  bool _wasFloating = false;

  /// The part of the split view that stands at the start of the direction.
  UIElement? get firstPane => _first;
  set firstPane(UIElement? value) {
    final current = _first;
    if (identical(current, value)) return;
    if (value != null && value.logicalParent != null) {
      throw StateError('The part already belongs to another parent.');
    }
    current
      ?..attachToParent(null)
      ..mountTo(null);
    _first = value;
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// The part of the split view that stands at the end of the direction.
  UIElement? get secondPane => _second;
  set secondPane(UIElement? value) {
    final current = _second;
    if (identical(current, value)) return;
    if (value != null && value.logicalParent != null) {
      throw StateError('The part already belongs to another parent.');
    }
    current
      ?..attachToParent(null)
      ..mountTo(null);
    _second = value;
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// Whether the first part has the width that the border changes.
  ///
  /// The sidebar of a navigation split view stands at the start, the overlay
  /// of an overlay split view stands at the end.
  bool get firstPaneHasTheWidth;

  /// The width of the part that the border changes.
  double get sizedWidth;
  set sizedWidth(double value);

  /// The smallest width of the part that the border changes.
  double get minSizedWidth;

  /// The biggest width of the part that the border changes.
  double get maxSizedWidth;

  /// The width the other part needs at least.
  double get minOtherWidth;

  /// Whether the part with the width stands over the other one.
  ///
  /// A window of the given width tells more than the last frame: a window
  /// that became narrow can be told before it is measured again.
  bool isFloatingAt(double availableWidth);

  /// Whether the panel is hidden when the split view stops floating.
  ///
  /// A sidebar of a navigation split view steps out of the way of the
  /// content, so it is hidden again when the window grows. An overlay of an
  /// overlay split view keeps its place and is only hidden when the program
  /// says so.
  bool get hidesPanelWhenFloating => true;

  /// Whether the part with the width stands over the other one right now.
  bool get isFloating => isFloatingAt(_area.width);

  /// The color of the background of the part that has the width.
  Color get panelBackground;

  /// The color of the line of the border.
  ///
  /// The value holds the color of the line in every state of the border.
  StateValue<Color> get handleColor => getValue(handleColorProperty);
  set handleColor(StateValue<Color> value) =>
      setValue(handleColorProperty, value);

  /// The width of the band around the line of the border that takes the
  /// pointer.
  ///
  /// The line of the border is thin, so a band of a few pixels around it takes
  /// the pointer. The band is centered on the line, so half of it stands on
  /// the one part and half on the other.
  double get handleWidth => getValue(handleWidthProperty);
  set handleWidth(double value) => setValue(handleWidthProperty, value);

  /// The color of the line of the border under the pointer.
  ///
  /// The line stands out under the pointer, but only after the pointer has
  /// rested over it for a while: the line of a border that changes the width
  /// should not blink every time the pointer passes over it on its way
  /// somewhere else.
  Color get handleHoverColor => getValue(handleHoverColorProperty);
  set handleHoverColor(Color value) =>
      setValue(handleHoverColorProperty, value);

  /// The time the pointer rests over the line of the border before the line
  /// stands out.
  Duration get handleHoverDelay => getValue(handleHoverDelayProperty);
  set handleHoverDelay(Duration value) =>
      setValue(handleHoverDelayProperty, value);

  /// The color of the shadow under a panel that stands over the other part.
  Color get shadowColor => getValue(shadowColorProperty);
  set shadowColor(Color value) => setValue(shadowColorProperty, value);

  /// The softness of the shadow under a panel that stands over the other part.
  double get shadowBlur => getValue(shadowBlurProperty);
  set shadowBlur(double value) => setValue(shadowBlurProperty, value);

  /// Whether the panel that stands over the other part is shown.
  bool get isPanelShown => !isFloating || _isPanelShown;

  /// Shows the panel that stands over the other part.
  void showPanel() {
    if (_isPanelShown) return;
    _isPanelShown = true;
    _reveal.animateTo(1);
    invalidateArrange();
  }

  /// Takes the panel that stands over the other part away.
  void hidePanel() {
    if (!_isPanelShown) return;
    _isPanelShown = false;
    _reveal.animateTo(0);
    invalidateArrange();
  }

  /// The part that the border changes.
  UIElement? get sizedPane => firstPaneHasTheWidth ? firstPane : secondPane;

  /// The part that takes the room that is left over.
  UIElement? get otherPane => firstPaneHasTheWidth ? secondPane : firstPane;

  /// The area of the part with the width right now.
  Rect get sizedRect => isFloating
      ? _floatingRect(_area, _effectiveWidth)
      : _sizedRect(_area, _effectiveWidth);

  /// The area of the other part right now.
  Rect get otherRect => isFloating ? _area : _otherRect(_area, _effectiveWidth);

  /// The border between the two parts.
  ///
  /// The border is a line that takes the pointer, and a program may read the
  /// state of it: the line stands out under the pointer that rests over it.
  SplitHandle get handle => _handle;

  @override
  bool get isFocusable => false;

  @override
  Iterable<UIElement> get logicalChildren => [
    if (_first != null) _first!,
    if (_second != null) _second!,
    _handle,
  ];

  @override
  void removeChild(UIElement child) {
    if (identical(_first, child)) firstPane = null;
    if (identical(_second, child)) secondPane = null;
  }

  @override
  void onUnmounted() {
    _reveal.stop();
  }

  @override
  Size measureCore(Size availableSize) {
    final width = availableSize.width;
    final floating = isFloatingAt(width);
    final sized = _effectiveWidthOf(width);
    final sizedRoom = floating ? _sizedWidthOnly : sized;
    final otherRoom = floating ? width : width - sized;
    final sizedSize = _measurePane(sizedPane, sizedRoom, availableSize);
    final otherSize = _measurePane(otherPane, otherRoom, availableSize);
    final desiredWidth = width.isFinite
        ? width
        : sizedSize.width + otherSize.width;
    return Size(desiredWidth, math.max(sizedSize.height, otherSize.height));
  }

  @override
  void arrangeCore(Rect finalRect) {
    _area = finalRect;
    _settleFloat();
    final width = _effectiveWidth;

    if (isFloating) {
      // The other part takes the whole window and the panel stands over it.
      otherPane?.arrange(finalRect);
      sizedPane?.arrange(_floatingRect(finalRect, width));
      _handle.arrange(Rect.zero);
      return;
    }

    otherPane?.arrange(_otherRect(finalRect, width));
    sizedPane?.arrange(_sizedRect(finalRect, width));
    // The band around the line of the border is as wide as the theme says.
    _handle
      ..width = handleWidth
      ..height = handleWidth;
    _handle.arrange(_handleRect(finalRect, width));
  }

  @override
  void renderCore(DrawingContext context) {
    final width = _effectiveWidth;

    if (isFloating) {
      otherPane?.render(context);
      final panel = sizedPane;
      if (panel != null && _revealValue > 0) {
        _drawPanel(context, _floatingRect(_area, width), shadow: true);
        panel.render(context);
      }
      return;
    }

    _drawPanel(context, _sizedRect(_area, width), shadow: false);
    sizedPane?.render(context);
    otherPane?.render(context);
    _handle.color = _resolvedHandleColor;
    _handle.hoverColor = handleHoverColor;
    _handle.hoverDelay = handleHoverDelay;
    _handle.render(context);
  }

  @override
  UIElement? hitTestCore(Point position) {
    // The border stands above the parts that it divides.
    final handle = _handle.hitTest(position);
    if (handle != null) return handle;

    if (isFloating) {
      final panel = sizedPane;
      if (panel != null && _revealValue > 0) {
        final hit = panel.hitTest(position);
        if (hit != null) return hit;
      }
      return otherPane?.hitTest(position);
    }

    final panelHit = sizedPane?.hitTest(position);
    if (panelHit != null) return panelHit;
    return otherPane?.hitTest(position);
  }

  Size _measurePane(UIElement? pane, double room, Size availableSize) {
    if (pane == null) return Size.zero;
    return pane.measure(Size(math.max(0, room), availableSize.height));
  }

  /// The width of the part with the width that fits the window.
  double get _effectiveWidth {
    if (isFloating) return _sizedWidthOnly;
    return _effectiveWidthOf(_area.width);
  }

  /// The width of the part with the width, without the room of the other part.
  double get _sizedWidthOnly {
    final width = sizedWidth.clamp(minSizedWidth, maxSizedWidth);
    return width < 0 ? 0 : width;
  }

  double _effectiveWidthOf(double availableWidth) {
    var width = sizedWidth.clamp(minSizedWidth, maxSizedWidth);
    final room = availableWidth - minOtherWidth;
    if (room > 0 && width > room) width = room;
    if (width < 0) width = 0;
    return width;
  }

  Rect _sizedRect(Rect area, double width) {
    final left = firstPaneHasTheWidth
        ? (isRightToLeft ? area.right - width : area.left)
        : (isRightToLeft ? area.left : area.right - width);
    return Rect.fromLTWH(left, area.top, width, area.height);
  }

  Rect _otherRect(Rect area, double width) {
    final left = firstPaneHasTheWidth
        ? (isRightToLeft ? area.left : area.left + width)
        : (isRightToLeft ? area.left + width : area.left);
    return Rect.fromLTWH(left, area.top, area.width - width, area.height);
  }

  Rect _floatingRect(Rect area, double width) {
    // The panel slides out to the edge of the window on its own side.
    final hidden = firstPaneHasTheWidth
        ? (isRightToLeft ? width : -width)
        : (isRightToLeft ? -width : width);
    final offset = hidden * (1 - _revealValue);
    final home = _sizedRect(area, width);
    return Rect.fromLTWH(home.left + offset, area.top, width, area.height);
  }

  Rect _handleRect(Rect area, double width) {
    final band = handleWidth;
    final sized = _sizedRect(area, width);
    final center = isRightToLeft
        ? (firstPaneHasTheWidth ? sized.left : sized.right)
        : (firstPaneHasTheWidth ? sized.right : sized.left);
    return Rect.fromLTWH(center - band / 2, area.top, band, area.height);
  }

  Color get _resolvedHandleColor =>
      handleColor.resolve(state) ?? SplitViewBase.defaultHandleColor;

  void _drawPanel(DrawingContext context, Rect rect, {required bool shadow}) {
    final color = panelBackground;
    if (!shadow) {
      context.drawRect(rect, Paint(color));
      return;
    }
    context.drawRect(rect, Paint(color, shadow: _panelShadow));
  }

  /// The shadow under the panel that stands over the other part.
  Shadow get _panelShadow =>
      Shadow(shadowColor, blurRadius: shadowBlur, offsetX: _shadowOffset);

  /// The shadow of the panel falls beside the panel, over the other part.
  @override
  double get paintReach {
    final own = super.paintReach;
    final reach = shadowReach(_panelShadow);
    return reach > own ? reach : own;
  }

  /// The shift of the shadow away from the other part.
  double get _shadowOffset {
    final awayFromTheOther = firstPaneHasTheWidth ? 1 : -1;
    return (isRightToLeft ? -1 : 1) * awayFromTheOther * 2;
  }

  /// Settles the state of the panel when the split view floats or opens.
  void _settleFloat() {
    final floating = isFloating;
    if (floating == _wasFloating) return;
    _wasFloating = floating;
    if (floating) {
      // The panel steps over the other part, so it is hidden until the
      // program shows it.
      _revealValue = _isPanelShown ? 1 : 0;
      _reveal.jumpTo(_revealValue);
      return;
    }
    if (!hidesPanelWhenFloating) return;
    // The window is wide again: the panel stands beside the other part and is
    // hidden the next time the window becomes narrow.
    _isPanelShown = false;
    _revealValue = 0;
    _reveal.jumpTo(0);
  }

  void _revealed(double value) {
    if (_revealValue == value) return;
    _revealValue = value;
    invalidateArrange();
  }

  /// Closes the panel that stands over the other part.
  ///
  /// The press outside of the panel belongs to the split view: the panel
  /// closes, and the press does not reach the content under it.
  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isFloating || !_isPanelShown) return;
    if (sizedRect.contains(args.position)) return;
    hidePanel();
    args.handled = true;
  }

  /// Moves the border with the pointer.
  void _dragged(DragEventArgs args) {
    if (args.phase != DragPhase.update) return;
    // The part with the width grows when the pointer goes to the side where
    // the other part stands.
    final grows = firstPaneHasTheWidth ? !isRightToLeft : isRightToLeft;
    final signed = grows ? args.totalDelta.x : -args.totalDelta.x;
    final base = sizedWidth.clamp(minSizedWidth, maxSizedWidth);
    final lowest = math.min(minSizedWidth, maxSizedWidth);
    final highest = math.max(minSizedWidth, maxSizedWidth);
    sizedWidth = (base + signed).clamp(lowest, highest).toDouble();
  }
}
