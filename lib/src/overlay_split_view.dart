import 'geometry.dart';
import 'properties.dart';
import 'split_view_base.dart';
import 'ui_element.dart';

/// A content area with a panel that stands over it.
///
/// The split view follows `AdwOverlaySplitView` of libadwaita: the content
/// takes the window and the overlay stands at the end of it. When the window
/// is wide enough for both parts, the content gives the overlay its room and
/// the two stand side by side. When the window is narrow, the overlay steps
/// over the content and stands above it as a panel, and the content takes
/// the whole width.
///
/// The border between the parts can be dragged, so the width of the overlay
/// follows the pointer. A program can put the overlay over the content at
/// any time with the [collapsed] property.
///
/// The overlay stands at the right edge of the window in a tree with the left
/// to right direction and at its left edge in a tree with the right to left
/// direction.
final class OverlaySplitView extends SplitViewBase {
  OverlaySplitView({
    UIElement? content,
    UIElement? overlay,
    double overlayWidth = defaultOverlayWidth,
    double minOverlayWidth = defaultMinOverlayWidth,
    double maxOverlayWidth = defaultMaxOverlayWidth,
    double minContentWidth = defaultMinContentWidth,
    bool collapsed = false,
  }) : super(first: content, second: overlay, panelShown: true) {
    setValue(overlayWidthProperty, overlayWidth);
    setValue(minOverlayWidthProperty, minOverlayWidth);
    setValue(maxOverlayWidthProperty, maxOverlayWidth);
    setValue(minContentWidthProperty, minContentWidth);
    setValue(collapsedProperty, collapsed);
  }

  /// The width of the overlay.
  static const double defaultOverlayWidth = 320;

  /// The smallest width of the overlay.
  static const double defaultMinOverlayWidth = 200;

  /// The biggest width of the overlay.
  static const double defaultMaxOverlayWidth = 480;

  /// The width the content needs at least.
  static const double defaultMinContentWidth = 360;

  /// The color of the background of the overlay.
  static const Color defaultOverlayBackground = Color(0x00000000);

  /// The width of the overlay.
  static const overlayWidthProperty = DuiProperty<OverlaySplitView, double>(
    name: 'overlayWidth',
    defaultValue: defaultOverlayWidth,
    affectsMeasure: true,
  );

  /// The smallest width of the overlay.
  static const minOverlayWidthProperty = DuiProperty<OverlaySplitView, double>(
    name: 'minOverlayWidth',
    defaultValue: defaultMinOverlayWidth,
    affectsMeasure: true,
  );

  /// The biggest width of the overlay.
  static const maxOverlayWidthProperty = DuiProperty<OverlaySplitView, double>(
    name: 'maxOverlayWidth',
    defaultValue: defaultMaxOverlayWidth,
    affectsMeasure: true,
  );

  /// The width the content needs at least.
  ///
  /// The content keeps this room, so the overlay steps over the content
  /// instead of squeezing it.
  double get minContentWidth => getValue(minContentWidthProperty);
  set minContentWidth(double value) => setValue(minContentWidthProperty, value);

  /// The width the content needs at least.
  static const minContentWidthProperty = DuiProperty<OverlaySplitView, double>(
    name: 'minContentWidth',
    defaultValue: defaultMinContentWidth,
    affectsMeasure: true,
  );

  /// Whether the overlay stands over the content.
  static const collapsedProperty = DuiProperty<OverlaySplitView, bool>(
    name: 'collapsed',
    defaultValue: false,
    affectsMeasure: true,
  );

  /// The color of the background of the overlay.
  static const overlayBackgroundProperty = DuiProperty<OverlaySplitView, Color>(
    name: 'overlayBackground',
    defaultValue: defaultOverlayBackground,
    affectsPaint: true,
  );

  /// The content of the split view.
  ///
  /// The content takes the room that the overlay leaves, or the whole window
  /// when the overlay stands over it.
  UIElement? get content => firstPane;
  set content(UIElement? value) => firstPane = value;

  /// The overlay of the split view.
  ///
  /// The overlay stands at the end of the window and the content takes the
  /// rest of it.
  UIElement? get overlay => secondPane;
  set overlay(UIElement? value) => secondPane = value;

  /// The width of the overlay.
  double get overlayWidth => getValue(overlayWidthProperty);
  set overlayWidth(double value) => setValue(overlayWidthProperty, value);

  /// The smallest width of the overlay.
  double get minOverlayWidth => getValue(minOverlayWidthProperty);
  set minOverlayWidth(double value) => setValue(minOverlayWidthProperty, value);

  /// The biggest width of the overlay.
  double get maxOverlayWidth => getValue(maxOverlayWidthProperty);
  set maxOverlayWidth(double value) => setValue(maxOverlayWidthProperty, value);

  /// Whether the overlay stands over the content.
  ///
  /// The property puts the overlay over the content on its own. A window that
  /// is too narrow for both parts does the same, so the content is never
  /// squeezed below the room it needs.
  bool get collapsed => getValue(collapsedProperty);
  set collapsed(bool value) => setValue(collapsedProperty, value);

  /// The color of the background of the overlay.
  Color get overlayBackground => getValue(overlayBackgroundProperty);
  set overlayBackground(Color value) =>
      setValue(overlayBackgroundProperty, value);

  /// Whether the overlay is shown.
  ///
  /// An overlay that stands beside the content is always shown. An overlay
  /// that stands over the content is shown after [showOverlay] and taken
  /// away after [hideOverlay].
  bool get isOverlayShown => isPanelShown;

  /// Whether the overlay stands over the content right now.
  ///
  /// The overlay stands over the content when the program has collapsed the
  /// split view or when the window is too narrow for both parts.
  bool get isCollapsed => isFloating;

  /// Shows the overlay that stands over the content.
  ///
  /// The panel slides in from the edge of the window. The call does nothing
  /// when the overlay is already shown.
  void showOverlay() => showPanel();

  /// Takes the overlay that stands over the content away.
  ///
  /// The panel slides out to the edge of the window. The call does nothing
  /// when the overlay is already hidden.
  void hideOverlay() => hidePanel();

  @override
  bool get firstPaneHasTheWidth => false;

  @override
  bool get hidesPanelWhenFloating => false;

  @override
  double get sizedWidth => overlayWidth;

  @override
  set sizedWidth(double value) => overlayWidth = value;

  @override
  double get minSizedWidth => minOverlayWidth;

  @override
  double get maxSizedWidth => maxOverlayWidth;

  @override
  double get minOtherWidth => minContentWidth;

  @override
  Color get panelBackground => overlayBackground;

  @override
  bool isFloatingAt(double availableWidth) {
    if (collapsed) return true;
    if (availableWidth <= 0) return false;
    return availableWidth < minContentWidth + overlayWidth;
  }
}
