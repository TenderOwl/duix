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
  static const defaultHeight = 42.0;

  /// The room between the edge of the bar and the first and the last widget.
  static const defaultHorizontalPadding = 10.0;

  /// The room between the widgets of one slot.
  static const defaultItemSpacing = 6.0;

  /// The least room between the slots of the bar.
  static const defaultSectionGap = 12.0;

  /// The height of the widgets that stand in the bar.
  static const defaultControlHeight = 28.0;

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

  final List<UIElement> _start = <UIElement>[];
  final List<UIElement> _end = <UIElement>[];
  UIElement? _center;
  late final _WindowControls _controls;
  WindowControlsPlacement _controlsPlacement;
  final bool? _showBottomBorder;

  /// The widgets at the start of the bar.
  List<UIElement> get start => List<UIElement>.unmodifiable(_start);

  /// The widgets at the end of the bar.
  List<UIElement> get end => List<UIElement>.unmodifiable(_end);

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

  /// Whether the bar draws the buttons of the window.
  bool get showsControls => _controlsPlacement != WindowControlsPlacement.none;

  @override
  void onChildrenChanged() {
    super.onChildrenChanged();
    invalidateMeasure();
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

    var left = finalRect.left + padding;
    var right = finalRect.right - padding;

    // The buttons of the window stand at the edge of the bar that the system
    // keeps them at.
    final controlsWidth = showsControls
        ? _controls.measure(Size(double.infinity, barHeight)).width
        : 0.0;
    if (showsControls && areControlsOnLeft) {
      left += controlsWidth;
    }

    // The slot at the start of the bar stands at the edge of it.
    final startWidth = _widthOf(_start);
    final endWidth = _widthOf(_end);
    final startLeft = left;
    _arrangeSlot(_start, startLeft, childrenHeight, barHeight, finalRect.top);

    // The slot at the end of the bar stands at the other edge of it.
    final endRight =
        right - (showsControls && !areControlsOnLeft ? controlsWidth : 0);
    final endLeft = endRight - endWidth;
    _arrangeSlot(_end, endLeft, childrenHeight, barHeight, finalRect.top);

    // The widget of the middle stands in the middle of the window, as long as
    // the room between the slots is wide enough for it.
    final center = _center;
    if (center != null) {
      final corridorLeft = startLeft + startWidth + gap;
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
          ? finalRect.left + padding
          : finalRect.right - padding - controlsWidth;
      _controls.arrange(
        Rect.fromLTWH(
          place,
          finalRect.top + (barHeight - childrenHeight) / 2,
          controlsWidth,
          childrenHeight,
        ),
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
    if (resolvedShowBottomBorder) {
      final color = bottomBorderColor;
      if (color.alpha != 0) {
        context.drawLine(
          Point(bounds.left, bounds.bottom - 1),
          Point(bounds.right, bounds.bottom - 1),
          Paint(color),
        );
      }
    }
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
  void _arrangeSlot(
    List<UIElement> slot,
    double left,
    double childrenHeight,
    double barHeight,
    double top,
  ) {
    var place = left;
    for (final child in slot) {
      final size = child.measure(Size(double.infinity, childrenHeight));
      child.arrange(
        Rect.fromLTWH(
          place,
          top + (barHeight - childrenHeight) / 2,
          size.width,
          childrenHeight,
        ),
      );
      place += size.width + itemSpacing;
    }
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
/// three flat buttons on the right of it.
final class _WindowControls extends UIElement {
  _WindowControls(this._bar);

  final HeaderBar _bar;
  int _hovered = -1;

  /// The side of a button of the window.
  static const double _buttonWidth = 36;

  /// The height of a button of the window.
  static const double _buttonHeight = 28;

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
    return Size(_buttonWidth * 3, _buttonHeight);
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
  void _renderButtons(DrawingContext context) {
    final rect = bounds;
    final top = rect.top + (rect.height - _buttonHeight) / 2;
    var left = rect.left;
    for (var index = 0; index < 3; index++) {
      final button = Rect.fromLTWH(left, top, _buttonWidth, _buttonHeight);
      final hovered = index == _hovered;
      final paint = Paint(
        hovered && index == 2
            ? const Color(0xFFE81123)
            : const Color(0x00000000),
      );
      context.drawRect(button, paint);
      final glyph = Paint(
        hovered && index == 2
            ? const Color(0xFFFFFFFF)
            : const Color(0xFFB4B4B4),
        strokeWidth: 1.1,
      );
      final middle = Point(
        button.left + button.width / 2,
        button.top + button.height / 2,
      );
      switch (index) {
        case 0:
          context.drawLine(
            Point(middle.x - 5, middle.y),
            Point(middle.x + 5, middle.y),
            glyph,
          );
        case 1:
          context.drawRoundedRect(
            Rect.fromLTWH(middle.x - 5, middle.y - 5, 10, 10),
            1,
            1,
            glyph,
          );
        case 2:
          context.drawLine(
            Point(middle.x - 4.5, middle.y - 4.5),
            Point(middle.x + 4.5, middle.y + 4.5),
            glyph,
          );
          context.drawLine(
            Point(middle.x + 4.5, middle.y - 4.5),
            Point(middle.x - 4.5, middle.y + 4.5),
            glyph,
          );
      }
      left += _buttonWidth;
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
    final width = rect.width / 3;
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
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    final index = _buttonAt(args.position);
    if (index == _hovered) return;
    _hovered = index;
    invalidatePaint();
  }

  void _pointerLeave(Object sender, PointerEventArgs args) {
    if (_hovered < 0) return;
    _hovered = -1;
    invalidatePaint();
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (args.button != PointerButton.primary) return;
    final index = _buttonAt(args.position);
    if (index < 0) return;
    final host = window;
    if (host == null) return;
    switch (index) {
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
