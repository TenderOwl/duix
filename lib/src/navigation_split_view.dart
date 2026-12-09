import 'geometry.dart';
import 'properties.dart';
import 'split_view_base.dart';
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
final class NavigationSplitView extends SplitViewBase {
  NavigationSplitView({
    UIElement? sidebar,
    UIElement? content,
    double sidebarWidth = defaultSidebarWidth,
    double minSidebarWidth = defaultMinSidebarWidth,
    double maxSidebarWidth = defaultMaxSidebarWidth,
    double minContentWidth = defaultMinContentWidth,
    double breakpoint = defaultBreakpoint,
    bool collapsed = false,
  }) : super(first: sidebar, second: content) {
    setValue(sidebarWidthProperty, sidebarWidth);
    setValue(minSidebarWidthProperty, minSidebarWidth);
    setValue(maxSidebarWidthProperty, maxSidebarWidth);
    setValue(minContentWidthProperty, minContentWidth);
    setValue(breakpointProperty, breakpoint);
    setValue(collapsedProperty, collapsed);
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

  /// The sidebar of the split view.
  ///
  /// The sidebar stands at the start of the window and the content takes the
  /// rest of it.
  UIElement? get sidebar => firstPane;
  set sidebar(UIElement? value) => firstPane = value;

  /// The content of the split view.
  ///
  /// The content takes the room that the sidebar leaves, or the whole window
  /// when the sidebar stands over it.
  UIElement? get content => secondPane;
  set content(UIElement? value) => secondPane = value;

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

  /// Whether the sidebar is shown.
  ///
  /// A sidebar that stands beside the content is always shown. A sidebar that
  /// stands over the content is shown after [showSidebar] and taken away
  /// after [hideSidebar].
  bool get isSidebarShown => isPanelShown;

  /// Whether the sidebar stands over the content right now.
  ///
  /// The sidebar stands over the content when the program has collapsed the
  /// split view or when the window is narrower than the [breakpoint].
  bool get isCollapsed => isFloating;

  /// Shows the sidebar that stands over the content.
  ///
  /// The panel slides in from the edge of the window. The call does nothing
  /// when the sidebar is already shown.
  void showSidebar() => showPanel();

  /// Takes the sidebar that stands over the content away.
  ///
  /// The panel slides out to the edge of the window. The call does nothing
  /// when the sidebar is already hidden.
  void hideSidebar() => hidePanel();

  @override
  bool get firstPaneHasTheWidth => true;

  @override
  double get sizedWidth => sidebarWidth;

  @override
  set sizedWidth(double value) => sidebarWidth = value;

  @override
  double get minSizedWidth => minSidebarWidth;

  @override
  double get maxSizedWidth => maxSidebarWidth;

  @override
  double get minOtherWidth => minContentWidth;

  @override
  Color get panelBackground => sidebarBackground;

  @override
  bool isFloatingAt(double availableWidth) {
    if (collapsed) return true;
    final breakpoint = this.breakpoint;
    return breakpoint > 0 && availableWidth > 0 && availableWidth < breakpoint;
  }
}
