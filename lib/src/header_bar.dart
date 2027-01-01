import 'dart:math' as math;

import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'panel.dart';
import 'platform.dart';
import 'properties.dart';
import 'ui_element.dart';

/// Where the buttons of the window stand in the title bar.
///
/// The system of Apple keeps the buttons of the window on the left of the
/// title bar, and the rest of the systems keep them on the right.
enum WindowControlsPlacement {
  /// The buttons stand where the system keeps them: on the left on macOS and
  /// on the right on the rest of the systems.
  auto,

  /// The buttons stand on the left of the title bar.
  left,

  /// The buttons stand on the right of the title bar.
  right,

  /// The title bar has no buttons of the window.
  none,
}

/// The title bar of a window.
///
/// The bar holds three slots: the widgets at the start of it, the widget in
/// the middle of it and the widgets at the end of it. The widget of the
/// middle stands in the middle of the window, not in the middle of the room
/// that is left between the other two slots, so the title of the window does
/// not move when the menus at the start of the bar grow.
///
/// The bar draws the buttons of the window itself when the window has no
/// frame of the system, and it tells the window which parts of itself the
/// pointer takes the window with, so a person drags the window by the empty
/// room of the bar.
final class HeaderBar extends Panel {
  HeaderBar({
    Iterable<UIElement> start = const [],
    UIElement? center,
    Iterable<UIElement> end = const [],
    WindowControlsPlacement controlsPlacement = WindowControlsPlacement.auto,
    bool? showBottomBorder,
  }) : _controlsPlacement = controlsPlacement,
       _showBottomBorder = showBottomBorder {
    // The bar is a strip at the top of its place, so it keeps its own height
    // and does not stretch to the height of the window.
    verticalAlignment = VerticalAlignment.top;
    _controls = _WindowControls(this);
    children.add(_controls);
    for (final child in start) {
      _start.add(child);
      children.add(child);
    }
    if (center != null) {
      _center = center;
      children.add(center);
    }
    for (final child in end) {
      _end.add(child);
      children.add(child);
    }
  }

  /// The height of the bar.
  static const defaultHeight = 36.0;

  /// The room between the edge of the bar and the first and the last widget.
  static const defaultHorizontalPadding = 10.0;

  /// The room between the widgets of one slot.
  static const defaultItemSpacing = 6.0;

  /// The least room between the slots of the bar.
  static const defaultSectionGap = 12.0;

  /// The height of the widgets that stand in the bar.
  static const defaultControlHeight = 28.0;

  /// The height of the buttons of the window.
  static const defaultControlsHeight = 36.0;

  /// The width of one button of the window.
  static const defaultControlsButtonWidth = 46.0;

  /// The room between the widgets of the end of the bar and the buttons of the
  /// window.
  static const defaultControlsGap = 8.0;

  /// The side of a round button of the window.
  static const defaultControlsButtonSize = 26.0;

  /// The room between two round buttons of the window.
  static const defaultControlsButtonGap = 2.0;

  /// The room between the buttons of the window and the frame of the window.
  static const defaultControlsMargin = 6.0;

  /// The side of the icon of a button of the window.
  static const defaultControlsIconSize = 10.0;

  /// The thickness of the line of the icon of a button of the window.
  static const defaultControlsIconWidth = 1.2;

  /// The height of the bar.
  static const heightProperty = DuiProperty<HeaderBar, double>(
    name: 'height',
    defaultValue: defaultHeight,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between the edge of the bar and the widgets of its slots.
  static const horizontalPaddingProperty = DuiProperty<HeaderBar, double>(
    name: 'horizontalPadding',
    defaultValue: defaultHorizontalPadding,
    affectsMeasure: true,
  );

  /// The room between the widgets of one slot.
  static const itemSpacingProperty = DuiProperty<HeaderBar, double>(
    name: 'itemSpacing',
    defaultValue: defaultItemSpacing,
    affectsMeasure: true,
  );

  /// The least room between the slots of the bar.
  static const sectionGapProperty = DuiProperty<HeaderBar, double>(
    name: 'sectionGap',
    defaultValue: defaultSectionGap,
    affectsMeasure: true,
  );

  /// The height of the widgets that stand in the bar.
  static const controlHeightProperty = DuiProperty<HeaderBar, double>(
    name: 'controlHeight',
    defaultValue: defaultControlHeight,
    affectsMeasure: true,
  );

  /// The color of the background of the bar.
  ///
  /// A bar without a color of its own stands on the canvas under it.
  static const backgroundProperty = DuiProperty<HeaderBar, Color?>(
    name: 'background',
    defaultValue: null,
    affectsPaint: true,
  );

  /// The color of the line under the bar.
  static const bottomBorderColorProperty = DuiProperty<HeaderBar, Color>(
    name: 'bottomBorderColor',
    defaultValue: Color(0x14000000),
    affectsPaint: true,
  );

  /// Whether the bar draws the line under itself.
  ///
  /// A bar that stands over the tabs of a window keeps no line, because the
  /// tabs have a line of their own.
  static const showBottomBorderProperty = DuiProperty<HeaderBar, bool>(
    name: 'showBottomBorder',
    defaultValue: true,
    affectsPaint: true,
  );

  /// The thickness of the line under the bar.
  ///
  /// The line is a hairline of a pixel, so it stays thin on every screen. The
  /// line stands on the grid of the pixels: it takes the last row of the bar
  /// and it never bleeds into the row above it.
  static const bottomBorderWidthProperty = DuiProperty<HeaderBar, double>(
    name: 'bottomBorderWidth',
    defaultValue: 1.0,
    affectsPaint: true,
  );

  /// The color of the thin line between the widgets of the end of the bar and
  /// the buttons of the window.
  ///
  /// The line tells the tools of the bar from the buttons of the window, so
  /// the two groups do not read as one row of buttons. A bar without a color
  /// of its own keeps no line.
  static const controlsDividerColorProperty = DuiProperty<HeaderBar, Color>(
    name: 'controlsDividerColor',
    defaultValue: Color(0x00000000),
    affectsPaint: true,
  );

  /// The room between the widgets of the end of the bar and the line that
  /// tells them from the buttons of the window.
  static const controlsDividerOffsetProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsDividerOffset',
    defaultValue: 6.0,
    affectsPaint: true,
  );

  /// The length of the line that tells the widgets of the end of the bar from
  /// the buttons of the window.
  static const controlsDividerHeightProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsDividerHeight',
    defaultValue: 14.0,
    affectsPaint: true,
  );

  /// The height of the buttons of the window.
  ///
  /// The buttons take the whole height of the bar, so they stand at the edge
  /// of it without a room above them.
  static const controlsHeightProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsHeight',
    defaultValue: defaultControlsHeight,
    affectsMeasure: true,
  );

  /// The width of one button of the window.
  static const controlsButtonWidthProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsButtonWidth',
    defaultValue: defaultControlsButtonWidth,
    affectsMeasure: true,
  );

  /// The room between the widgets of the end of the bar and the buttons of the
  /// window.
  ///
  /// The room keeps the fill of a button of the window from touching the
  /// widget that stands before it.
  static const controlsGapProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsGap',
    defaultValue: defaultControlsGap,
    affectsMeasure: true,
  );

  /// The side of a round button of the window.
  ///
  /// A round button takes the room of a circle, and the circle under the
  /// pointer tells the user which button the pointer holds.
  static const controlsButtonSizeProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsButtonSize',
    defaultValue: defaultControlsButtonSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between two round buttons of the window.
  static const controlsButtonGapProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsButtonGap',
    defaultValue: defaultControlsButtonGap,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between the buttons of the window and the frame of the window.
  ///
  /// The round buttons of GNOME stand in the bar with a room around them, so
  /// they do not touch the frame of the window the way the flat buttons of
  /// Windows do.
  static const controlsMarginProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsMargin',
    defaultValue: defaultControlsMargin,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The side of the icon of a button of the window.
  static const controlsIconSizeProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsIconSize',
    defaultValue: defaultControlsIconSize,
    affectsMeasure: true,
  );

  /// The thickness of the line of the icon of a button of the window.
  static const controlsIconWidthProperty = DuiProperty<HeaderBar, double>(
    name: 'controlsIconWidth',
    defaultValue: defaultControlsIconWidth,
    affectsMeasure: true,
  );

  /// The color of the icon of a button of the window.
  static const controlsIconColorProperty = DuiProperty<HeaderBar, Color>(
    name: 'controlsIconColor',
    defaultValue: Color(0xFF1A1A1A),
    affectsPaint: true,
  );

  /// The fill of a button of the window under the pointer.
  static const controlsHoverFillProperty = DuiProperty<HeaderBar, Color>(
    name: 'controlsHoverFill',
    defaultValue: Color(0x0F000000),
    affectsPaint: true,
  );

  /// The fill of a button of the window that the pointer holds down.
  static const controlsPressedFillProperty = DuiProperty<HeaderBar, Color>(
    name: 'controlsPressedFill',
    defaultValue: Color(0x1A000000),
    affectsPaint: true,
  );

  /// The fill of the button that closes the window under the pointer.
  static const controlsCloseHoverFillProperty = DuiProperty<HeaderBar, Color>(
    name: 'controlsCloseHoverFill',
    defaultValue: Color(0xFFC42B1C),
    affectsPaint: true,
  );

  /// The fill of the button that closes the window that the pointer holds
  /// down.
  static const controlsClosePressedFillProperty = DuiProperty<HeaderBar, Color>(
    name: 'controlsClosePressedFill',
    defaultValue: Color(0xFFB22417),
    affectsPaint: true,
  );

  /// The color of the icon of the button that closes the window under the
  /// pointer.
  static const controlsCloseIconColorProperty = DuiProperty<HeaderBar, Color>(
    name: 'controlsCloseIconColor',
    defaultValue: Color(0xFFFFFFFF),
    affectsPaint: true,
  );

  /// The height of the bar.
  double get height => getValue(heightProperty);
  set height(double value) => setValue(heightProperty, value);

  /// The room between the edge of the bar and the widgets of its slots.
  double get horizontalPadding => getValue(horizontalPaddingProperty);
  set horizontalPadding(double value) =>
      setValue(horizontalPaddingProperty, value);

  /// The room between the widgets of one slot.
  double get itemSpacing => getValue(itemSpacingProperty);
  set itemSpacing(double value) => setValue(itemSpacingProperty, value);

  /// The least room between the slots of the bar.
  double get sectionGap => getValue(sectionGapProperty);
  set sectionGap(double value) => setValue(sectionGapProperty, value);

  /// The height of the widgets that stand in the bar.
  double get controlHeight => getValue(controlHeightProperty);
  set controlHeight(double value) => setValue(controlHeightProperty, value);

  /// The color of the background of the bar.
  Color? get background => getValue(backgroundProperty);
  set background(Color? value) => setValue(backgroundProperty, value);

  /// The color of the line under the bar.
  Color get bottomBorderColor => getValue(bottomBorderColorProperty);
  set bottomBorderColor(Color value) =>
      setValue(bottomBorderColorProperty, value);

  /// Whether the bar draws the line under itself.
  bool get showBottomBorder => getValue(showBottomBorderProperty);
  set showBottomBorder(bool value) => setValue(showBottomBorderProperty, value);

  /// The thickness of the line under the bar.
  double get bottomBorderWidth => getValue(bottomBorderWidthProperty);
  set bottomBorderWidth(double value) =>
      setValue(bottomBorderWidthProperty, value);

  /// The color of the thin line between the widgets of the end of the bar and
  /// the buttons of the window.
  Color get controlsDividerColor => getValue(controlsDividerColorProperty);
  set controlsDividerColor(Color value) =>
      setValue(controlsDividerColorProperty, value);

  /// The room between the widgets of the end of the bar and the line that
  /// tells them from the buttons of the window.
  double get controlsDividerOffset => getValue(controlsDividerOffsetProperty);
  set controlsDividerOffset(double value) =>
      setValue(controlsDividerOffsetProperty, value);

  /// The length of the line that tells the widgets of the end of the bar from
  /// the buttons of the window.
  double get controlsDividerHeight => getValue(controlsDividerHeightProperty);
  set controlsDividerHeight(double value) =>
      setValue(controlsDividerHeightProperty, value);

  /// The height of the buttons of the window.
  double get controlsHeight => getValue(controlsHeightProperty);
  set controlsHeight(double value) => setValue(controlsHeightProperty, value);

  /// The width of one button of the window.
  double get controlsButtonWidth => getValue(controlsButtonWidthProperty);
  set controlsButtonWidth(double value) =>
      setValue(controlsButtonWidthProperty, value);

  /// The room between the widgets of the end of the bar and the buttons of the
  /// window.
  double get controlsGap => getValue(controlsGapProperty);
  set controlsGap(double value) => setValue(controlsGapProperty, value);

  /// The side of a round button of the window.
  double get controlsButtonSize => getValue(controlsButtonSizeProperty);
  set controlsButtonSize(double value) =>
      setValue(controlsButtonSizeProperty, value);

  /// The room between two round buttons of the window.
  double get controlsButtonGap => getValue(controlsButtonGapProperty);
  set controlsButtonGap(double value) =>
      setValue(controlsButtonGapProperty, value);

  /// The room between the buttons of the window and the frame of the window.
  double get controlsMargin => getValue(controlsMarginProperty);
  set controlsMargin(double value) => setValue(controlsMarginProperty, value);

  /// The side of the icon of a button of the window.
  double get controlsIconSize => getValue(controlsIconSizeProperty);
  set controlsIconSize(double value) =>
      setValue(controlsIconSizeProperty, value);

  /// The thickness of the line of the icon of a button of the window.
  double get controlsIconWidth => getValue(controlsIconWidthProperty);
  set controlsIconWidth(double value) =>
      setValue(controlsIconWidthProperty, value);

  /// The color of the icon of a button of the window.
  Color get controlsIconColor => getValue(controlsIconColorProperty);
  set controlsIconColor(Color value) =>
      setValue(controlsIconColorProperty, value);

  /// The fill of a button of the window under the pointer.
  Color get controlsHoverFill => getValue(controlsHoverFillProperty);
  set controlsHoverFill(Color value) =>
      setValue(controlsHoverFillProperty, value);

  /// The fill of a button of the window that the pointer holds down.
  Color get controlsPressedFill => getValue(controlsPressedFillProperty);
  set controlsPressedFill(Color value) =>
      setValue(controlsPressedFillProperty, value);

  /// The fill of the button that closes the window under the pointer.
  Color get controlsCloseHoverFill => getValue(controlsCloseHoverFillProperty);
  set controlsCloseHoverFill(Color value) =>
      setValue(controlsCloseHoverFillProperty, value);

  /// The fill of the button that closes the window that the pointer holds
  /// down.
  Color get controlsClosePressedFill =>
      getValue(controlsClosePressedFillProperty);
  set controlsClosePressedFill(Color value) =>
      setValue(controlsClosePressedFillProperty, value);

  /// The color of the icon of the button that closes the window under the
  /// pointer.
  Color get controlsCloseIconColor => getValue(controlsCloseIconColorProperty);
  set controlsCloseIconColor(Color value) =>
      setValue(controlsCloseIconColorProperty, value);

  final List<UIElement> _start = <UIElement>[];
  final List<UIElement> _end = <UIElement>[];
  UIElement? _center;
  late final _WindowControls _controls;
  WindowControlsPlacement _controlsPlacement;
  final bool? _showBottomBorder;

  /// The place of the thin line that tells the widgets of the bar from the
  /// buttons of the window.
  double? _dividerX;

  /// The widgets at the start of the bar.
  List<UIElement> get start => List<UIElement>.unmodifiable(_start);
  set start(List<UIElement> value) => _setSlot(_start, value);

  /// The widgets at the end of the bar.
  List<UIElement> get end => List<UIElement>.unmodifiable(_end);
  set end(List<UIElement> value) => _setSlot(_end, value);

  /// The widget in the middle of the bar.
  UIElement? get center => _center;
  set center(UIElement? value) {
    if (identical(_center, value)) return;
    final old = _center;
    _center = value;
    if (old != null) children.remove(old);
    if (value != null) children.add(value);
    invalidateMeasure();
  }

  /// Where the buttons of the window stand in the bar.
  WindowControlsPlacement get controlsPlacement => _controlsPlacement;
  set controlsPlacement(WindowControlsPlacement value) {
    if (_controlsPlacement == value) return;
    _controlsPlacement = value;
    _controls.invalidateMeasure();
    invalidateMeasure();
  }

  /// Whether the bar draws the line under itself.
  ///
  /// The program may name its own answer, and the theme may name another one.
  bool get resolvedShowBottomBorder => _showBottomBorder ?? showBottomBorder;

  /// The side of the bar the buttons of the window stand on.
  ///
  /// The answer follows the system the program runs on: macOS keeps the
  /// buttons on the left, and the rest of the systems keep them on the right.
  bool get areControlsOnLeft {
    if (_controlsPlacement == WindowControlsPlacement.none) return false;
    if (_controlsPlacement == WindowControlsPlacement.left) return true;
    if (_controlsPlacement == WindowControlsPlacement.right) return false;
    return window?.platform == PlatformFamily.macOS;
  }

  /// Whether the buttons of the window are the round buttons of GNOME.
  ///
  /// The shape of the buttons follows the system the program runs on: the
  /// lights of macOS stand on the left of the bar, the flat buttons of Windows
  /// stand on the right of it, and the round buttons of GNOME stand on the
  /// right of it too.
  bool get areControlsRound =>
      !areControlsOnLeft && window?.platform == PlatformFamily.linux;

  /// Whether the bar draws the buttons of the window.
  bool get showsControls => _controlsPlacement != WindowControlsPlacement.none;

  @override
  void onChildrenChanged() {
    super.onChildrenChanged();
    invalidateMeasure();
  }

  /// Puts the widgets of a slot in place of the old ones.
  ///
  /// The widgets that leave the slot leave the bar with it, and the widgets
  /// that come into the slot come into the bar with it. A program that moves
  /// a widget from one bar to another takes it out of the first bar and puts
  /// it into the second one.
  void _setSlot(List<UIElement> slot, List<UIElement> value) {
    if (identical(slot, value)) return;
    // A widget that comes into the slot may come from another bar, and then it
    // leaves the bar that holds it now. The widget leaves its old place
    // before it comes into the new one, so it never belongs to two parents at
    // the same time.
    for (final child in value) {
      final parent = child.logicalParent;
      if (parent == null) continue;
      if (identical(parent, this)) {
        // The widget is in another slot of this bar.
        _forget(child);
        children.remove(child);
      } else {
        if (parent is HeaderBar) parent._forget(child);
        parent.removeChild(child);
      }
    }
    for (final child in slot.toList()) {
      children.remove(child);
    }
    slot
      ..clear()
      ..addAll(value);
    for (final child in slot) {
      children.add(child);
    }
    invalidateMeasure();
  }

  /// Takes a widget out of the slots of the bar.
  ///
  /// The widget leaves the bar, so the slots of the bar do not keep it.
  void _forget(UIElement child) {
    _start.remove(child);
    _end.remove(child);
    if (identical(_center, child)) _center = null;
  }

  @override
  Size measureCore(Size availableSize) {
    final height = this.height;
    final padding = horizontalPadding;
    var width = padding * 2;
    for (final slot in _slots) {
      width += _widthOf(slot);
    }
    if (showsControls) {
      width += _controls.measure(Size(double.infinity, height)).width;
    }
    return Size(width, height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final padding = horizontalPadding;
    final gap = sectionGap;
    final barHeight = finalRect.height;
    final childrenHeight = controlHeight.clamp(0.0, barHeight);

    // The buttons of the window stand at the edge of the bar: they take the
    // whole height of it and touch its right edge (or its left edge on
    // macOS), so no room is left around them.
    final controlsHeight = this.controlsHeight.clamp(0.0, barHeight);
    final controlsWidth = showsControls
        ? _controls.measure(Size(double.infinity, controlsHeight)).width
        : 0.0;

    var left = finalRect.left + padding;
    var right = finalRect.right - padding;

    if (showsControls) {
      // The buttons of the window stand at the edge of the bar, so the room
      // of the bar ends where the block of them begins, and only the room
      // of the theme keeps the widgets of the bar away from them.
      if (areControlsOnLeft) {
        left = finalRect.left + controlsWidth + controlsGap;
      } else {
        right = finalRect.right - controlsWidth - controlsGap;
      }
    }

    // The slot at the end of the bar stands at the other edge of it, and it
    // keeps the room it needs: the widgets of the start of the bar give way
    // to it when the bar is too narrow for both.
    final endWidth = _widthOf(_end);
    final startLeft = left;
    final endRoom = math.max(0.0, right - left);
    final endWidthInBar = math.min(endWidth, endRoom);
    final endLeft = right - endWidthInBar;
    _arrangeSlot(
      _end,
      endLeft,
      childrenHeight,
      barHeight,
      finalRect.top,
      endWidthInBar,
    );

    // The slot at the start of the bar stands at the edge of it and takes the
    // room that is left of the slot at the end, so the slots never stand on
    // each other.
    final startRoom = math.max(0.0, endLeft - gap - startLeft);
    final startUsed = _arrangeSlot(
      _start,
      startLeft,
      childrenHeight,
      barHeight,
      finalRect.top,
      startRoom,
    );

    // The thin line that tells the widgets of the bar from the buttons of the
    // window stands in the room between them: it keeps the room the theme
    // names on the side of the widgets.
    _dividerX = showsControls
        ? (areControlsOnLeft
              ? startLeft - controlsDividerOffset - 1
              : endLeft + endWidthInBar + controlsDividerOffset)
        : null;

    // The widget of the middle stands in the middle of the window, as long as
    // the room between the slots is wide enough for it.
    final center = _center;
    if (center != null) {
      final corridorLeft = startLeft + startUsed + gap;
      final corridorRight = endLeft - gap;
      final room = corridorRight - corridorLeft;
      if (room > 0) {
        final size = center.measure(Size(room, childrenHeight));
        final ideal = finalRect.left + (finalRect.width - size.width) / 2;
        final place = ideal
            .clamp(
              corridorLeft,
              math.max(corridorLeft, corridorRight - size.width),
            )
            .toDouble();
        center.arrange(
          Rect.fromLTWH(
            place,
            finalRect.top + (barHeight - childrenHeight) / 2,
            size.width,
            childrenHeight,
          ),
        );
      } else {
        // The room between the slots is too small for the widget of the
        // middle, so it takes the room that is left and cuts its text.
        final width = math.max(0.0, endLeft - corridorLeft);
        center.measure(Size(width, childrenHeight));
        center.arrange(
          Rect.fromLTWH(
            corridorLeft,
            finalRect.top + (barHeight - childrenHeight) / 2,
            width,
            childrenHeight,
          ),
        );
      }
    }

    if (showsControls) {
      final place = areControlsOnLeft
          ? finalRect.left
          : finalRect.right - controlsWidth;
      _controls.arrange(
        Rect.fromLTWH(place, finalRect.top, controlsWidth, controlsHeight),
      );
    }

    _tellWindowAboutDragRegions(finalRect);
  }

  @override
  void renderCore(DrawingContext context) {
    final fill = background;
    if (fill != null) context.drawRect(bounds, Paint(fill));
    for (final child in children) {
      child.render(context);
    }
    // The line under the bar is a hairline: it takes the last row of the bar
    // and stands on the grid of the pixels, so it stays a thin line on every
    // screen. The line runs across the whole bar, from its left edge to its
    // right edge, and a menu that opens over the bar hides the part of the
    // line under it.
    if (resolvedShowBottomBorder) {
      final color = bottomBorderColor;
      final width = bottomBorderWidth;
      if (color.alpha != 0 && width > 0) {
        final bottom = bounds.bottom.roundToDouble();
        context.drawRect(
          Rect.fromLTWH(bounds.left, bottom - width, bounds.width, width),
          Paint(color),
        );
      }
    }
    _renderControlsDivider(context);
  }

  /// Draws the thin line that tells the widgets of the end of the bar from
  /// the buttons of the window.
  void _renderControlsDivider(DrawingContext context) {
    final x = _dividerX;
    if (x == null) return;
    final color = controlsDividerColor;
    if (color.alpha == 0) return;
    final height = controlsDividerHeight;
    if (height <= 0) return;
    context.drawRect(
      Rect.fromLTWH(x, bounds.top + (bounds.height - height) / 2, 1, height),
      Paint(color),
    );
  }

  @override
  UIElement? hitTestCore(Point position) {
    for (final child in children.toList().reversed) {
      final hit = child.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  /// The slots of the bar: the widgets at the start, the widget of the middle
  /// and the widgets at the end.
  List<List<UIElement>> get _slots => <List<UIElement>>[
    _start,
    if (_center != null) <UIElement>[_center!],
    _end,
  ];

  /// The width of the slot of the bar.
  double _widthOf(List<UIElement> slot) {
    if (slot.isEmpty) return 0;
    var width = 0.0;
    for (final child in slot) {
      width += child.measure(Size(double.infinity, controlHeight)).width;
    }
    return width + itemSpacing * (slot.length - 1);
  }

  /// Places the widgets of the slot at the given place.
  ///
  /// The widgets of the slot take the room that is left of them, and the last
  /// of them that does not fit takes the room that is left of the others. The
  /// width of the slot that the widgets took is given back, so the widget of
  /// the middle of the bar knows where the room of it begins.
  double _arrangeSlot(
    List<UIElement> slot,
    double left,
    double childrenHeight,
    double barHeight,
    double top,
    double room,
  ) {
    var place = left;
    for (final child in slot) {
      final size = child.measure(Size(double.infinity, childrenHeight));
      final rest = room - (place - left);
      final width = rest <= 0 ? 0.0 : (size.width <= rest ? size.width : rest);
      child.arrange(
        Rect.fromLTWH(
          place,
          top + (barHeight - childrenHeight) / 2,
          width,
          childrenHeight,
        ),
      );
      place += width + itemSpacing;
    }
    return math.max(0.0, place - left - (slot.isEmpty ? 0 : itemSpacing));
  }

  /// Tells the window which parts of the bar the pointer takes the window
  /// with.
  ///
  /// The empty room of the bar is the room between the widgets of it, so the
  /// person drags the window by the bar and not by a button of it.
  void _tellWindowAboutDragRegions(Rect finalRect) {
    final host = window;
    if (host == null) return;
    final blocked = <Rect>[];
    for (final child in children) {
      if (!child.isVisible) continue;
      blocked.add(child.bounds);
    }
    blocked.sort((first, second) => first.left.compareTo(second.left));

    final regions = <Rect>[];
    var place = finalRect.left;
    for (final rect in blocked) {
      if (rect.left > place) {
        regions.add(
          Rect.fromLTWH(
            place,
            finalRect.top,
            rect.left - place,
            finalRect.height,
          ),
        );
      }
      if (rect.right > place) place = rect.right;
    }
    if (place < finalRect.right) {
      regions.add(
        Rect.fromLTWH(
          place,
          finalRect.top,
          finalRect.right - place,
          finalRect.height,
        ),
      );
    }
    host.dragRegions = regions;
  }
}

/// The buttons of the window in the title bar.
///
/// The buttons look the way the system of the program looks: macOS keeps three
/// round lights on the left of the bar, and the rest of the systems keep
/// three flat buttons on the right of it. The flat buttons take the whole
/// height of the bar and stand at its edge, so they touch the frame of the
/// window without a room around them.
final class _WindowControls extends UIElement {
  _WindowControls(this._bar);

  final HeaderBar _bar;
  int _hovered = -1;
  int _pressed = -1;

  /// The buttons of the window stay alive under a modal dialog.
  ///
  /// A user has to be able to close the window that holds the dialog, so the
  /// buttons of the window take the clicks that the dialog does not.
  @override
  bool get isLiveUnderModal => true;

  /// The side of a light of the window of macOS.
  static const double _lightSize = 12;

  /// The room between the lights of the window of macOS.
  static const double _lightGap = 8;

  /// The room between the lights and the edge of the bar.
  static const double _lightMargin = 14;

  /// The colors of the lights of the window of macOS.
  static const Color _closeColor = Color(0xFFFF5F57);
  static const Color _minimizeColor = Color(0xFFFFBD2E);
  static const Color _zoomColor = Color(0xFF28C840);

  @override
  Size measureCore(Size availableSize) {
    if (!_bar.showsControls) return Size.zero;
    if (_bar.areControlsOnLeft) {
      final width = _lightMargin * 2 + _lightSize * 3 + _lightGap * 2;
      return Size(width, _lightSize);
    }
    if (_bar.areControlsRound) {
      // The round buttons of GNOME stand in the bar with a room around them,
      // so the block of them keeps the room of the edge of the window.
      final size = _bar.controlsButtonSize;
      final gap = _bar.controlsButtonGap;
      return Size(
        size * 3 + gap * 2 + _bar.controlsMargin,
        _bar.controlsHeight,
      );
    }
    // The flat buttons take the whole height of the bar and stand at its edge,
    // so the block of them touches the frame of the window.
    return Size(_bar.controlsButtonWidth * 3, _bar.controlsHeight);
  }

  @override
  void arrangeCore(Rect finalRect) {}

  @override
  void renderCore(DrawingContext context) {
    if (!_bar.showsControls) return;
    if (_bar.areControlsOnLeft) {
      _renderLights(context);
      return;
    }
    if (_bar.areControlsRound) {
      _renderRoundButtons(context);
      return;
    }
    _renderButtons(context);
  }

  @override
  UIElement? hitTestCore(Point position) {
    final index = _buttonAt(position);
    if (index < 0) return null;
    return this;
  }

  /// The three lights of the window of macOS.
  void _renderLights(DrawingContext context) {
    final rect = bounds;
    var left = rect.left + _lightMargin;
    final top = rect.top + (rect.height - _lightSize) / 2;
    final colors = <Color>[_closeColor, _minimizeColor, _zoomColor];
    for (var index = 0; index < 3; index++) {
      final light = Rect.fromLTWH(left, top, _lightSize, _lightSize);
      final hovered = index == _hovered;
      final color = hovered
          ? colors[index]
          : Color.lerp(colors[index], const Color(0xFFB9B9B9), 0.45);
      context.drawRoundedRect(
        light,
        _lightSize / 2,
        _lightSize / 2,
        Paint(color),
      );
      if (hovered) {
        final glyph = const Paint(Color(0xFF3A3A3A), strokeWidth: 1.2);
        final middle = Point(
          light.left + light.width / 2,
          light.top + light.height / 2,
        );
        switch (index) {
          case 0:
            context.drawLine(
              Point(middle.x - 3, middle.y - 3),
              Point(middle.x + 3, middle.y + 3),
              glyph,
            );
            context.drawLine(
              Point(middle.x + 3, middle.y - 3),
              Point(middle.x - 3, middle.y + 3),
              glyph,
            );
          case 1:
            context.drawLine(
              Point(middle.x - 3, middle.y),
              Point(middle.x + 3, middle.y),
              glyph,
            );
          case 2:
            context.drawRoundedRect(
              Rect.fromLTWH(middle.x - 3.5, middle.y - 3.5, 7, 7),
              1,
              1,
              glyph,
            );
        }
      }
      left += _lightSize + _lightGap;
    }
  }

  /// The three flat buttons of the window of the rest of the systems.
  ///
  /// The buttons take the whole height of the bar and stand at its edge, so
  /// the fill under the pointer reaches the frame of the window. The icon of
  /// a button is ten pixels wide, and its lines lie on half a pixel, so they
  /// cover whole pixels of the screen and stay sharp.
  void _renderButtons(DrawingContext context) {
    final rect = bounds;
    final width = _bar.controlsButtonWidth;
    final iconSize = _bar.controlsIconSize;
    final half = iconSize / 2;
    var left = rect.left;
    for (var index = 0; index < 3; index++) {
      final button = Rect.fromLTWH(left, rect.top, width, rect.height);
      final hovered = index == _hovered;
      final pressed = index == _pressed;
      final isClose = index == 2;

      // The button that closes the window takes the red of the system, and the
      // other two take the fill of the theme.
      Color? fill;
      if (pressed) {
        fill = isClose
            ? _bar.controlsClosePressedFill
            : _bar.controlsPressedFill;
      } else if (hovered) {
        fill = isClose ? _bar.controlsCloseHoverFill : _bar.controlsHoverFill;
      }
      if (fill != null && fill.alpha != 0) {
        context.drawRect(button, Paint(fill));
      }

      // The cross of the button that closes the window turns white while the
      // button is under the pointer.
      final glyph = Paint(
        isClose && (hovered || pressed)
            ? _bar.controlsCloseIconColor
            : _bar.controlsIconColor,
        strokeWidth: _bar.controlsIconWidth,
      );
      final middle = Point(
        button.left + button.width / 2,
        button.top + button.height / 2,
      );
      _drawGlyph(context, index, middle, glyph, half, iconSize);
      left += width;
    }
  }

  /// The three round buttons of the window of GNOME.
  ///
  /// The buttons stand in the bar with a room around them, and the plate of
  /// the button under the pointer is a circle, so they look the way the
  /// desktop of Linux looks. The button that closes the window takes the red
  /// of the system.
  void _renderRoundButtons(DrawingContext context) {
    final rect = bounds;
    final size = _bar.controlsButtonSize;
    final gap = _bar.controlsButtonGap;
    final iconSize = _bar.controlsIconSize;
    final half = iconSize / 2;
    final top = rect.top + (rect.height - size) / 2;
    var left = rect.left;
    for (var index = 0; index < 3; index++) {
      final plate = Rect.fromLTWH(left, top, size, size);
      final center = Point(plate.left + size / 2, plate.top + size / 2);
      final hovered = index == _hovered;
      final pressed = index == _pressed;
      final isClose = index == 2;

      // The plate under the pointer is a circle, so the button keeps the
      // shape of the desktop it comes from.
      Color? fill;
      if (pressed) {
        fill = isClose
            ? _bar.controlsClosePressedFill
            : _bar.controlsPressedFill;
      } else if (hovered) {
        fill = isClose ? _bar.controlsCloseHoverFill : _bar.controlsHoverFill;
      }
      if (fill != null && fill.alpha != 0) {
        context.drawRoundedRect(plate, size / 2, size / 2, Paint(fill));
      }

      // The cross of the button that closes the window turns white while the
      // button is under the pointer.
      final glyph = Paint(
        isClose && (hovered || pressed)
            ? _bar.controlsCloseIconColor
            : _bar.controlsIconColor,
        strokeWidth: _bar.controlsIconWidth,
      );
      _drawGlyph(context, index, center, glyph, half, iconSize);

      left += size + gap;
    }
  }

  /// Draws the icon of a button of the window.
  ///
  /// The icon of the button that hides the window is a line, the icon of the
  /// button that takes the whole screen is a frame, and the icon of the button
  /// that closes the window is a cross. The lines lie on half a pixel, so they
  /// cover whole pixels of the screen and stay sharp.
  void _drawGlyph(
    DrawingContext context,
    int index,
    Point middle,
    Paint glyph,
    double half,
    double iconSize,
  ) {
    switch (index) {
      case 0:
        // The line that hides the window lies on half a pixel, so it covers
        // a whole row of pixels of the screen.
        context.drawLine(
          Point(middle.x - half, middle.y + 0.5),
          Point(middle.x + half, middle.y + 0.5),
          glyph,
        );
      case 1:
        // The frame of the button that takes the whole screen lies on half
        // a pixel too, so its sides stay sharp.
        context.drawRect(
          Rect.fromLTWH(
            middle.x - half + 0.5,
            middle.y - half + 0.5,
            iconSize - 1,
            iconSize - 1,
          ),
          glyph,
        );
      case 2:
        context.drawLine(
          Point(middle.x - half + 0.5, middle.y - half + 0.5),
          Point(middle.x + half - 0.5, middle.y + half - 0.5),
          glyph,
        );
        context.drawLine(
          Point(middle.x + half - 0.5, middle.y - half + 0.5),
          Point(middle.x - half + 0.5, middle.y + half - 0.5),
          glyph,
        );
    }
  }

  /// The button of the window under the given place.
  int _buttonAt(Point position) {
    if (!_bar.showsControls) return -1;
    final rect = bounds;
    if (!rect.contains(position)) return -1;
    if (_bar.areControlsOnLeft) {
      var left = rect.left + _lightMargin;
      for (var index = 0; index < 3; index++) {
        final light = Rect.fromLTWH(left, rect.top, _lightSize, _lightSize);
        if (light.contains(position)) return index;
        left += _lightSize + _lightGap;
      }
      return -1;
    }
    if (_bar.areControlsRound) {
      final size = _bar.controlsButtonSize;
      final gap = _bar.controlsButtonGap;
      final top = rect.top + (rect.height - size) / 2;
      var left = rect.left;
      for (var index = 0; index < 3; index++) {
        final plate = Rect.fromLTWH(left, top, size, size);
        if (plate.contains(position)) return index;
        left += size + gap;
      }
      return -1;
    }
    final width = _bar.controlsButtonWidth;
    final index = ((position.x - rect.left) / width).floor();
    if (index < 0 || index > 2) return -1;
    return index;
  }

  @override
  void onMounted() {
    super.onMounted();
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerLeave, _pointerLeave);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerUp, _pointerUp);
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    final index = _buttonAt(args.position);
    if (index == _hovered) return;
    _hovered = index;
    invalidatePaint();
  }

  void _pointerLeave(Object sender, PointerEventArgs args) {
    if (_hovered < 0 && _pressed < 0) return;
    _hovered = -1;
    _pressed = -1;
    invalidatePaint();
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (args.button != PointerButton.primary) return;
    final index = _buttonAt(args.position);
    if (index < 0) return;
    _pressed = index;
    invalidatePaint();
    args.handled = true;
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    if (args.button != PointerButton.primary) return;
    final pressed = _pressed;
    _pressed = -1;
    invalidatePaint();
    if (pressed < 0) return;
    // The button acts only when the pointer lets it go over the same button.
    if (_buttonAt(args.position) != pressed) return;
    final host = window;
    if (host == null) return;
    switch (pressed) {
      case 0:
        host.minimize();
      case 1:
        if (host.isMaximized) {
          host.restore();
        } else {
          host.maximize();
        }
      case 2:
        host.close();
    }
    args.handled = true;
  }
}
