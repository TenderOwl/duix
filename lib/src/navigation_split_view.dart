import 'dart:math' as math;

import 'animation.dart';
import 'drawing.dart';
import 'geometry.dart';
import 'properties.dart';
import 'split_handle.dart';
import 'state_value.dart';
import 'ui_element.dart';

/// A window with a sidebar and a content area.
///
/// The split view follows `AdwNavigationSplitView` of libadwaita: the sidebar
/// stands at the start of the window and the content takes the rest of it.
/// The border between them can be dragged, so the width of the sidebar
/// follows the pointer.
///
/// A narrow window has no room for two parts: the sidebar steps over the
/// content and stands above it as a panel, and the content takes the whole
/// width. The split view collapses itself when the width of the window falls
/// below the [breakpoint], and a program can collapse it at any time with the
/// [collapsed] property. A collapsed sidebar is shown with [showSidebar] and
/// taken away with [hideSidebar]; the panel slides in and out.
///
/// The sidebar stands at the left edge of the window in a tree with the left
/// to right direction and at its right edge in a tree with the right to left
/// direction.
final class NavigationSplitView extends Control {
  NavigationSplitView({
    UIElement? sidebar,
    UIElement? content,
    double sidebarWidth = defaultSidebarWidth,
    double minSidebarWidth = defaultMinSidebarWidth,
    double maxSidebarWidth = defaultMaxSidebarWidth,
    double minContentWidth = defaultMinContentWidth,
    double breakpoint = defaultBreakpoint,
    bool collapsed = false,
  }) : _sidebar = sidebar,
       _content = content {
    setValue(sidebarWidthProperty, sidebarWidth);
    setValue(minSidebarWidthProperty, minSidebarWidth);
    setValue(maxSidebarWidthProperty, maxSidebarWidth);
    setValue(minContentWidthProperty, minContentWidth);
    setValue(breakpointProperty, breakpoint);
    setValue(collapsedProperty, collapsed);
    sidebar?.attachToParent(this);
    content?.attachToParent(this);
    _handle = SplitHandle(onDragged: _dragged)..attachToParent(this);
    paintMargin = defaultShadowBlur;
  }

  /// The width of the sidebar.
  static const double defaultSidebarWidth = 240;

  /// The smallest width of the sidebar.
  static const double defaultMinSidebarWidth = 180;

  /// The biggest width of the sidebar.
  static const double defaultMaxSidebarWidth = 320;

  /// The width the content needs at least.
  static const double defaultMinContentWidth = 360;

  /// The width of the window below which the sidebar steps over the content.
  static const double defaultBreakpoint = 400;

  /// The color of the background of the sidebar.
  static const Color defaultSidebarBackground = Color(0x00000000);

  /// The color of the line of the border.
  static const Color defaultHandleColor = Color(0x1F000000);

  /// The color of the shadow under a sidebar that stands over the content.
  static const Color defaultShadowColor = Color(0x33000000);

  /// The softness of the shadow under a sidebar that stands over the content.
  static const double defaultShadowBlur = 12;

  /// The width of the sidebar.
  static const sidebarWidthProperty = DuiProperty<NavigationSplitView, double>(
    name: 'sidebarWidth',
    defaultValue: defaultSidebarWidth,
    affectsMeasure: true,
  );

  /// The smallest width of the sidebar.
  static const minSidebarWidthProperty =
      DuiProperty<NavigationSplitView, double>(
        name: 'minSidebarWidth',
        defaultValue: defaultMinSidebarWidth,
        affectsMeasure: true,
      );

  /// The biggest width of the sidebar.
  static const maxSidebarWidthProperty =
      DuiProperty<NavigationSplitView, double>(
        name: 'maxSidebarWidth',
        defaultValue: defaultMaxSidebarWidth,
        affectsMeasure: true,
      );

  /// The width the content needs at least.
  static const minContentWidthProperty =
      DuiProperty<NavigationSplitView, double>(
        name: 'minContentWidth',
        defaultValue: defaultMinContentWidth,
        affectsMeasure: true,
      );

  /// The width of the window below which the sidebar steps over the content.
  static const breakpointProperty = DuiProperty<NavigationSplitView, double>(
    name: 'breakpoint',
    defaultValue: defaultBreakpoint,
    affectsMeasure: true,
  );

  /// Whether the sidebar stands over the content.
  static const collapsedProperty = DuiProperty<NavigationSplitView, bool>(
    name: 'collapsed',
    defaultValue: false,
    affectsMeasure: true,
  );

  /// The color of the background of the sidebar.
  static const sidebarBackgroundProperty =
      DuiProperty<NavigationSplitView, Color>(
        name: 'sidebarBackground',
        defaultValue: defaultSidebarBackground,
        affectsPaint: true,
      );

  /// The color of the line of the border.
  static const handleColorProperty =
      DuiProperty<NavigationSplitView, StateValue<Color>>(
        name: 'handleColor',
        defaultValue: StateValue.constant(defaultHandleColor),
        affectsPaint: true,
      );

  /// The color of the shadow under a sidebar that stands over the content.
  static const shadowColorProperty = DuiProperty<NavigationSplitView, Color>(
    name: 'shadowColor',
    defaultValue: defaultShadowColor,
    affectsPaint: true,
  );

  /// The softness of the shadow under a sidebar that stands over the content.
  static const shadowBlurProperty = DuiProperty<NavigationSplitView, double>(
    name: 'shadowBlur',
    defaultValue: defaultShadowBlur,
    affectsPaint: true,
  );

  UIElement? _sidebar;
  UIElement? _content;
  late final SplitHandle _handle;
  late final ValueAnimation _reveal = ValueAnimation(
    duration: const Duration(milliseconds: 200),
    onChanged: _revealed,
  );

  Rect _area = Rect.zero;
  double _revealValue = 0;
  bool _isSidebarShown = false;
  bool _wasCollapsed = false;

  /// The sidebar of the split view.
  ///
  /// The sidebar stands at the start of the window and the content takes the
  /// rest of it.
  UIElement? get sidebar => _sidebar;
  set sidebar(UIElement? value) {
    final current = _sidebar;
    if (identical(current, value)) return;
    if (value != null && value.logicalParent != null) {
      throw StateError('The sidebar already belongs to another parent.');
    }
    current
      ?..attachToParent(null)
      ..mountTo(null);
    _sidebar = value;
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// The content of the split view.
  ///
  /// The content takes the room that the sidebar leaves, or the whole window
  /// when the sidebar stands over it.
  UIElement? get content => _content;
  set content(UIElement? value) {
    final current = _content;
    if (identical(current, value)) return;
    if (value != null && value.logicalParent != null) {
      throw StateError('The content already belongs to another parent.');
    }
    current
      ?..attachToParent(null)
      ..mountTo(null);
    _content = value;
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

  /// The width of the sidebar.
  double get sidebarWidth => getValue(sidebarWidthProperty);
  set sidebarWidth(double value) => setValue(sidebarWidthProperty, value);

  /// The smallest width of the sidebar.
  double get minSidebarWidth => getValue(minSidebarWidthProperty);
  set minSidebarWidth(double value) => setValue(minSidebarWidthProperty, value);

  /// The biggest width of the sidebar.
  double get maxSidebarWidth => getValue(maxSidebarWidthProperty);
  set maxSidebarWidth(double value) => setValue(maxSidebarWidthProperty, value);

  /// The width the content needs at least.
  ///
  /// The sidebar gives the content this room, so the content is never
  /// squeezed below it.
  double get minContentWidth => getValue(minContentWidthProperty);
  set minContentWidth(double value) => setValue(minContentWidthProperty, value);

  /// The width of the window below which the sidebar steps over the content.
  ///
  /// Zero keeps the sidebar beside the content at every width.
  double get breakpoint => getValue(breakpointProperty);
  set breakpoint(double value) => setValue(breakpointProperty, value);

  /// Whether the sidebar stands over the content.
  ///
  /// The property says that the sidebar stands over the content on its own.
  /// The [breakpoint] collapses the split view as well, so a narrow window
  /// has the sidebar over the content without the program saying so.
  bool get collapsed => getValue(collapsedProperty);
  set collapsed(bool value) => setValue(collapsedProperty, value);

  /// The color of the background of the sidebar.
  Color get sidebarBackground => getValue(sidebarBackgroundProperty);
  set sidebarBackground(Color value) =>
      setValue(sidebarBackgroundProperty, value);

  /// The color of the line of the border.
  ///
  /// The value holds the color of the line in every state of the border.
  StateValue<Color> get handleColor => getValue(handleColorProperty);
  set handleColor(StateValue<Color> value) =>
      setValue(handleColorProperty, value);

  /// The color of the shadow under a sidebar that stands over the content.
  Color get shadowColor => getValue(shadowColorProperty);
  set shadowColor(Color value) => setValue(shadowColorProperty, value);

  /// The softness of the shadow under a sidebar that stands over the content.
  double get shadowBlur => getValue(shadowBlurProperty);
  set shadowBlur(double value) => setValue(shadowBlurProperty, value);

  /// Whether the sidebar stands over the content right now.
  ///
  /// The sidebar stands over the content when the program has collapsed the
  /// split view or when the window is narrower than the [breakpoint].
  bool get isCollapsed {
    if (collapsed) return true;
    final width = _area.width;
    final breakpoint = this.breakpoint;
    return breakpoint > 0 && width > 0 && width < breakpoint;
  }

  /// Whether the sidebar is shown.
  ///
  /// A sidebar that stands beside the content is always shown. A sidebar that
  /// stands over the content is shown after [showSidebar] and taken away
  /// after [hideSidebar].
  bool get isSidebarShown => !isCollapsed || _isSidebarShown;

  /// Shows the sidebar that stands over the content.
  ///
  /// The panel slides in from the edge of the window. The call does nothing
  /// when the sidebar is already shown.
  void showSidebar() {
    if (_isSidebarShown) return;
    _isSidebarShown = true;
    _reveal.animateTo(1);
    invalidateArrange();
  }

  /// Takes the sidebar that stands over the content away.
  ///
  /// The panel slides out to the edge of the window. The call does nothing
  /// when the sidebar is already hidden.
  void hideSidebar() {
    if (!_isSidebarShown) return;
    _isSidebarShown = false;
    _reveal.animateTo(0);
    invalidateArrange();
  }

  /// The area of the sidebar right now.
  ///
  /// A sidebar that stands over the content has the area of the panel that
  /// slides over it.
  Rect get sidebarRect => isCollapsed
      ? _floatingSidebarRect(_area, _currentSidebarWidth)
      : _sidebarRect(_area, _currentSidebarWidth);

  /// The area of the content right now.
  ///
  /// The content takes the whole window when the sidebar stands over it.
  Rect get contentRect =>
      isCollapsed ? _area : _contentRect(_area, _currentSidebarWidth);

  @override
  bool get isFocusable => false;

  @override
  Iterable<UIElement> get logicalChildren => [
    if (_sidebar != null) _sidebar!,
    if (_content != null) _content!,
    _handle,
  ];

  @override
  void onMounted() {
    _sidebar?.mountTo(window);
    _content?.mountTo(window);
    _handle.mountTo(window);
  }

  @override
  void onUnmounted() {
    _reveal.stop();
  }

  @override
  Size measureCore(Size availableSize) {
    final width = availableSize.width;
    final sidebarWidth = _effectiveSidebarWidth(width);
    final sidebarSize =
        _sidebar?.measure(Size(sidebarWidth, availableSize.height)) ??
        Size.zero;
    final contentSize =
        _content?.measure(
          Size(math.max(0, width - sidebarWidth), availableSize.height),
        ) ??
        Size.zero;
    final desiredWidth = width.isFinite
        ? width
        : sidebarSize.width + contentSize.width;
    return Size(desiredWidth, math.max(sidebarSize.height, contentSize.height));
  }

  @override
  void arrangeCore(Rect finalRect) {
    _area = finalRect;
    _settleCollapse();
    final collapsed = isCollapsed;
    final width = _currentSidebarWidth;

    if (collapsed) {
      _content?.arrange(finalRect);
      // The panel is arranged even while it is hidden, so its place is known
      // and it does not keep the place of the last frame.
      _sidebar?.arrange(_floatingSidebarRect(finalRect, width));
      _handle.arrange(Rect.zero);
      return;
    }

    _sidebar?.arrange(_sidebarRect(finalRect, width));
    _content?.arrange(_contentRect(finalRect, width));
    _handle.arrange(_handleRect(finalRect, width));
  }

  @override
  void renderCore(DrawingContext context) {
    final collapsed = isCollapsed;
    final width = _currentSidebarWidth;

    if (collapsed) {
      _content?.render(context);
      final sidebar = _sidebar;
      if (sidebar != null && _revealValue > 0) {
        _drawSidebar(context, _floatingSidebarRect(_area, width), shadow: true);
        sidebar.render(context);
      }
      return;
    }

    _drawSidebar(context, _sidebarRect(_area, width), shadow: false);
    _sidebar?.render(context);
    _content?.render(context);
    _handle.color = _resolvedHandleColor;
    _handle.render(context);
  }

  @override
  UIElement? hitTestCore(Point position) {
    // The border stands above the parts that it divides.
    final handle = _handle.hitTest(position);
    if (handle != null) return handle;

    if (isCollapsed) {
      final sidebar = _sidebar;
      if (sidebar != null && _revealValue > 0) {
        final hit = sidebar.hitTest(position);
        if (hit != null) return hit;
      }
      return _content?.hitTest(position);
    }

    final sidebarHit = _sidebar?.hitTest(position);
    if (sidebarHit != null) return sidebarHit;
    return _content?.hitTest(position);
  }

  /// The width of the sidebar that fits the window.
  double get _currentSidebarWidth => _effectiveSidebarWidth(_area.width);

  double _effectiveSidebarWidth(double availableWidth) {
    var width = sidebarWidth.clamp(minSidebarWidth, maxSidebarWidth);
    final room = availableWidth - minContentWidth;
    if (room > 0 && width > room) width = room;
    if (width < 0) width = 0;
    return width;
  }

  Rect _sidebarRect(Rect area, double width) {
    final left = isRightToLeft ? area.right - width : area.left;
    return Rect.fromLTWH(left, area.top, width, area.height);
  }

  Rect _contentRect(Rect area, double width) {
    final left = isRightToLeft ? area.left : area.left + width;
    return Rect.fromLTWH(left, area.top, area.width - width, area.height);
  }

  Rect _floatingSidebarRect(Rect area, double width) {
    // The panel slides in from the edge of the window.
    final hidden = isRightToLeft ? width : -width;
    final offset = hidden * (1 - _revealValue);
    final left = isRightToLeft
        ? area.right - width + offset
        : area.left + offset;
    return Rect.fromLTWH(left, area.top, width, area.height);
  }

  Rect _handleRect(Rect area, double width) {
    final band = SplitHandle.defaultWidth;
    final center = isRightToLeft ? area.right - width : area.left + width;
    return Rect.fromLTWH(center - band / 2, area.top, band, area.height);
  }

  Color get _resolvedHandleColor =>
      handleColor.resolve(state) ?? NavigationSplitView.defaultHandleColor;

  void _drawSidebar(DrawingContext context, Rect rect, {required bool shadow}) {
    final color = sidebarBackground;
    if (!shadow) {
      context.drawRect(rect, Paint(color));
      return;
    }
    context.drawRect(
      rect,
      Paint(
        color,
        shadow: Shadow(
          shadowColor,
          blurRadius: shadowBlur,
          offsetX: isRightToLeft ? -2 : 2,
        ),
      ),
    );
  }

  /// Settles the state of the sidebar when the split view collapses or opens.
  void _settleCollapse() {
    final collapsed = isCollapsed;
    if (collapsed == _wasCollapsed) return;
    _wasCollapsed = collapsed;
    if (collapsed) {
      // The sidebar steps over the content, so it is hidden until the program
      // shows it.
      _reveal.jumpTo(_isSidebarShown ? 1 : 0);
      return;
    }
    // The window is wide again: the sidebar stands beside the content and is
    // hidden the next time the window becomes narrow.
    _isSidebarShown = false;
    _reveal.jumpTo(0);
  }

  void _revealed(double value) {
    if (_revealValue == value) return;
    _revealValue = value;
    invalidateArrange();
  }

  /// Moves the border with the pointer.
  void _dragged(double delta) {
    // The sidebar grows when the pointer goes to the end of the direction.
    final signed = isRightToLeft ? -delta : delta;
    final width = _currentSidebarWidth + signed;
    final lowest = math.min(minSidebarWidth, maxSidebarWidth);
    final highest = math.max(minSidebarWidth, maxSidebarWidth);
    setValue(sidebarWidthProperty, width.clamp(lowest, highest).toDouble());
  }
}
