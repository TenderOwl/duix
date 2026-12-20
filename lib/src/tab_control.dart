import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'content_control.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'picture.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'svg.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'templated_control.dart';
import 'ui_element.dart';
import 'widget_state.dart';

/// The place of the headers of the tabs.
///
/// The headers stand at the top of the control, the way the tabs of a notebook
/// of GTK and the tabs of Blueprint stand. The place can be changed, so the
/// headers stand at the bottom of the control or at its side.
enum TabPosition { top, bottom, left, right }

/// A listener that hears about the change of the chosen page.
typedef TabChangedListener =
    void Function(TabControl control, Tab? oldPage, Tab? newPage);

/// A page of a tab control.
///
/// The page holds the content of the page and the data of its header: the
/// title of the header and the name of the icon of it in the theme of the
/// icons. The control draws the headers itself, so the header of a page is
/// its title and its icon.
///
/// The page knows nothing about the control that holds it: the control tells
/// the page which of them is the chosen one.
final class Tab extends ContentControl {
  Tab({
    String title = '',
    String icon = '',
    bool isClosable = defaultIsClosable,
    super.content,
  }) {
    setValue(titleProperty, title);
    setValue(iconProperty, icon);
    setValue(isClosableProperty, isClosable);
  }

  /// The title of a page that has none.
  static const defaultTitle = '';

  /// The name of the icon of a page that has none.
  static const defaultIcon = '';

  /// The title of the header of the page.
  static const titleProperty = DuiProperty<Tab, String>(
    name: 'title',
    defaultValue: defaultTitle,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The name of the icon of the header of the page.
  ///
  /// The name is the name of an icon of the theme of the icons, so the header
  /// shows the icon of the set of the program. An empty name leaves the header
  /// without an icon.
  static const iconProperty = DuiProperty<Tab, String>(
    name: 'icon',
    defaultValue: defaultIcon,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// Whether the page is the chosen one.
  ///
  /// The control that holds the page owns the value: it tells the page which
  /// of them is chosen, so the tree of the semantics tells the chosen page
  /// from the others.
  static const isSelectedProperty = DuiProperty<Tab, bool>(
    name: 'isSelected',
    defaultValue: false,
    affectsPaint: true,
  );

  /// Whether a page that may not be closed is closable.
  static const defaultIsClosable = false;

  /// Whether the header of the page may close the page.
  ///
  /// A page that may be closed has a cross at the end of its header, and a
  /// click on the cross closes the page instead of choosing it.
  static const isClosableProperty = DuiProperty<Tab, bool>(
    name: 'isClosable',
    defaultValue: defaultIsClosable,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The title of the header of the page.
  String get title => getValue(titleProperty);
  set title(String value) => setValue(titleProperty, value);

  /// The name of the icon of the header of the page.
  String get icon => getValue(iconProperty);
  set icon(String value) => setValue(iconProperty, value);

  /// Whether the page is the chosen one.
  bool get isSelected => getValue(isSelectedProperty);
  set isSelected(bool value) => setValue(isSelectedProperty, value);

  /// Whether the header of the page may close the page.
  bool get isClosable => getValue(isClosableProperty);
  set isClosable(bool value) => setValue(isClosableProperty, value);

  @override
  SemanticsRole get semanticsRole => SemanticsRole.button;

  @override
  String get semanticsName => title;

  @override
  SemanticsState get semanticsState =>
      SemanticsState(selected: isSelected, disabled: !isEnabled);
}

/// A control with pages under their headers.
///
/// The control holds the pages of a notebook: every page has a header, and
/// the control shows the content of the chosen page under the headers of all
/// of them. A click on a header chooses its page, and the keyboard moves the
/// choice with the arrows and with the page up and the page down keys, the way
/// a notebook of GTK moves it.
///
/// The headers are drawn by the control itself, so a page holds the data of
/// its header: the title and the icon. The theme paints the headers through
/// the properties of the control.
///
/// The control is the place of the headers, so the headers can stand at the
/// top of the control, at its bottom or at its side.
final class TabControl extends TemplatedControl with TextRendering {
  TabControl({
    Iterable<Tab> tabs = const [],
    int selectedIndex = 0,
    TabPosition tabPosition = TabPosition.top,
    double fontSize = defaultFontSize,
    double iconSize = defaultIconSize,
    bool showNewTabButton = false,
  }) {
    setValue(tabPositionProperty, tabPosition);
    setValue(fontSizeProperty, fontSize);
    setValue(iconSizeProperty, iconSize);
    setValue(showNewTabButtonProperty, showNewTabButton);
    for (final tab in tabs) {
      this.tabs.add(tab);
    }
    this.selectedIndex = selectedIndex;
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerUp, _pointerUp);
    addHandler(UIElement.pointerLeave, _pointerLeave);
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The size of the font of the titles of the headers.
  static const double defaultFontSize = 14;

  /// The size of the icons of the headers.
  static const double defaultIconSize = 16;

  /// The color of the titles of the headers that rest.
  static const defaultLabelColor = StateValue.constant(Color(0xFF000000));

  /// The color of the title of the chosen header.
  static const defaultSelectedLabelColor = StateValue.constant(
    Color(0xFF000000),
  );

  /// The color of the line under the chosen header.
  static const defaultUnderlineColor = Color(0xFF356AC3);

  /// The color of the line under the whole strip of the headers.
  static const defaultDividerColor = Color(0xFFC8C8CC);

  /// The size of the cross of a page that may be closed.
  static const double defaultCloseSize = 12;

  /// The color of the cross of a page that may be closed.
  static const defaultCloseColor = StateValue.constant(Color(0xFF5C7080));

  /// The color of the plus of the button of a new page.
  static const defaultNewTabColor = StateValue.constant(Color(0xFF5C7080));

  /// The room around the title of a header.
  static const EdgeInsets headerPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 8,
  );

  /// The room between the icon of a header and its title.
  static const double headerGap = 6;

  /// The width of the line under the chosen header.
  static const double underlineWidth = 2;

  /// The place of the headers of the tabs.
  static const tabPositionProperty = DuiProperty<TabControl, TabPosition>(
    name: 'tabPosition',
    defaultValue: TabPosition.top,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the titles of the headers.
  static const fontSizeProperty = DuiProperty<TabControl, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the icons of the headers.
  static const iconSizeProperty = DuiProperty<TabControl, double>(
    name: 'iconSize',
    defaultValue: defaultIconSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the titles of the headers.
  ///
  /// The value holds the color of the title in every state of the header, so a
  /// theme can tell how the title looks under the pointer.
  static const labelColorProperty = DuiProperty<TabControl, StateValue<Color>>(
    name: 'labelColor',
    defaultValue: defaultLabelColor,
    affectsPaint: true,
  );

  /// The color of the title of the chosen header.
  static const selectedLabelColorProperty =
      DuiProperty<TabControl, StateValue<Color>>(
        name: 'selectedLabelColor',
        defaultValue: defaultSelectedLabelColor,
        affectsPaint: true,
      );

  /// The color of the line under the chosen header.
  static const underlineColorProperty = DuiProperty<TabControl, Color>(
    name: 'underlineColor',
    defaultValue: defaultUnderlineColor,
    affectsPaint: true,
  );

  /// The color of the line under the whole strip of the headers.
  static const dividerColorProperty = DuiProperty<TabControl, Color>(
    name: 'dividerColor',
    defaultValue: defaultDividerColor,
    affectsPaint: true,
  );

  /// The size of the cross of a page that may be closed.
  static const closeSizeProperty = DuiProperty<TabControl, double>(
    name: 'closeSize',
    defaultValue: defaultCloseSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the cross of a page that may be closed.
  static const closeColorProperty = DuiProperty<TabControl, StateValue<Color>>(
    name: 'closeColor',
    defaultValue: defaultCloseColor,
    affectsPaint: true,
  );

  /// The color of the plus of the button of a new page.
  static const newTabColorProperty = DuiProperty<TabControl, StateValue<Color>>(
    name: 'newTabColor',
    defaultValue: defaultNewTabColor,
    affectsPaint: true,
  );

  /// Whether the strip of the headers shows the button of a new page.
  static const showNewTabButtonProperty = DuiProperty<TabControl, bool>(
    name: 'showNewTabButton',
    defaultValue: false,
    affectsMeasure: true,
    affectsPaint: true,
  );

  final _changedListeners = <TabChangedListener>[];
  final _icons = <Tab, _HeaderIcon>{};
  Tab? _selectedPage;
  List<Tab> _visiblePages = const [];
  List<Size> _headerSizes = const [];
  List<Rect> _headerRects = const [];
  Size _stripSize = Size.zero;
  int _hoveredIndex = -1;
  int _pressedIndex = -1;
  int _hoveredCloseIndex = -1;
  int _pressedCloseIndex = -1;
  bool _hoveredNewTab = false;
  bool _pressedNewTab = false;
  double _newTabSize = 0;
  Rect _newTabRect = Rect.zero;

  /// The pages of the control.
  late final TabList tabs = TabList._(this);

  /// The chosen page.
  Tab? get selectedTab => _selectedPage;
  set selectedTab(Tab? value) {
    if (value != null && !tabs.contains(value)) return;
    _setSelected(value);
  }

  /// The index of the chosen page.
  ///
  /// The index counts the pages of the control, and the index of a page that
  /// is not in the control any more is the index of the chosen page.
  int get selectedIndex {
    final page = _selectedPage;
    if (page == null) return 0;
    final index = tabs.indexOf(page);
    return index < 0 ? 0 : index;
  }

  set selectedIndex(int value) {
    final count = tabs.length;
    if (count == 0) {
      _setSelected(null);
      return;
    }
    final index = value < 0 ? 0 : (value >= count ? count - 1 : value);
    _setSelected(tabs[index]);
  }

  /// The place of the headers of the tabs.
  TabPosition get tabPosition => getValue(tabPositionProperty);
  set tabPosition(TabPosition value) => setValue(tabPositionProperty, value);

  /// The size of the font of the titles of the headers.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The size of the icons of the headers.
  double get iconSize => getValue(iconSizeProperty);
  set iconSize(double value) => setValue(iconSizeProperty, value);

  /// The color of the titles of the headers.
  StateValue<Color> get labelColor => getValue(labelColorProperty);
  set labelColor(StateValue<Color> value) =>
      setValue(labelColorProperty, value);

  /// The color of the title of the chosen header.
  StateValue<Color> get selectedLabelColor =>
      getValue(selectedLabelColorProperty);
  set selectedLabelColor(StateValue<Color> value) =>
      setValue(selectedLabelColorProperty, value);

  /// The color of the line under the chosen header.
  Color get underlineColor => getValue(underlineColorProperty);
  set underlineColor(Color value) => setValue(underlineColorProperty, value);

  /// The color of the line under the whole strip of the headers.
  Color get dividerColor => getValue(dividerColorProperty);
  set dividerColor(Color value) => setValue(dividerColorProperty, value);

  /// The size of the cross of a page that may be closed.
  double get closeSize => getValue(closeSizeProperty);
  set closeSize(double value) => setValue(closeSizeProperty, value);

  /// The color of the cross of a page that may be closed.
  StateValue<Color> get closeColor => getValue(closeColorProperty);
  set closeColor(StateValue<Color> value) =>
      setValue(closeColorProperty, value);

  /// The color of the plus of the button of a new page.
  StateValue<Color> get newTabColor => getValue(newTabColorProperty);
  set newTabColor(StateValue<Color> value) =>
      setValue(newTabColorProperty, value);

  /// Whether the strip of the headers shows the button of a new page.
  bool get showNewTabButton => getValue(showNewTabButtonProperty);
  set showNewTabButton(bool value) => setValue(showNewTabButtonProperty, value);

  /// Adds a listener that hears about the change of the chosen page.
  void addChangedListener(TabChangedListener listener) =>
      _changedListeners.add(listener);

  /// Takes a listener away.
  void removeChangedListener(TabChangedListener listener) =>
      _changedListeners.remove(listener);

  /// The program is asked before a page is closed.
  ///
  /// The callback answers whether the page may close. A page that holds
  /// changes may not be closed, so the program asks the user about them first
  /// — the callback waits for the answer. A control without the callback
  /// closes every page.
  FutureOr<bool> Function(Tab tab)? onCloseTab;

  /// The program is told that the button of a new page was pressed.
  void Function()? onNewTab;

  /// Closes the page.
  ///
  /// The program is asked first: a page that holds changes may not be closed,
  /// so the callback of [onCloseTab] answers whether the page may go away. The
  /// method returns whether the page was closed.
  Future<bool> closeTab(Tab tab) async {
    if (!tabs.contains(tab)) return false;
    final asked = onCloseTab;
    if (asked != null && !await asked(tab)) return false;
    final index = tabs.indexOf(tab);
    if (index < 0) return false;
    tabs.removeAt(index);
    return true;
  }

  /// The place of the strip of the headers.
  ///
  /// The strip is the row of the headers of the pages, the way the tab area of
  /// a notebook of GTK is the row of its tabs.
  Rect get tabArea => _stripRect(bounds);

  /// The place of the header of the page with the given index.
  ///
  /// The index counts the pages of the control. A page that is not visible has
  /// no header, so its place is empty.
  Rect headerRect(int index) {
    if (index < 0 || index >= tabs.length) return Rect.zero;
    final tab = tabs[index];
    final visible = _visiblePages.indexWhere((page) => identical(page, tab));
    if (visible < 0 || visible >= _headerRects.length) return Rect.zero;
    return _headerRects[visible];
  }

  /// The place of the cross of the header of the page with the given index.
  ///
  /// The place is empty when the page may not be closed or is not visible.
  Rect closeRect(int index) {
    if (index < 0 || index >= tabs.length) return Rect.zero;
    if (!tabs[index].isClosable) return Rect.zero;
    final visible = _visiblePages.indexWhere(
      (page) => identical(page, tabs[index]),
    );
    if (visible < 0 || visible >= _headerRects.length) return Rect.zero;
    return _closeRectOf(_headerRects[visible]);
  }

  /// The place of the button of a new page.
  ///
  /// The place is empty while the button is not shown.
  Rect get newTabButtonRect => _newTabRect;

  @override
  Iterable<UIElement> get logicalChildren => tabs;

  @override
  void removeChild(UIElement child) {
    if (child is! Tab) return;
    final index = tabs.indexOf(child);
    if (index >= 0) tabs.removeAt(index);
  }

  @override
  SemanticsRole get semanticsRole => SemanticsRole.group;

  @override
  String get semanticsName => _selectedPage?.title ?? '';

  /// The ring of the focus stands around the header of the chosen page.
  ///
  /// The headers are the parts of the control that take the choice, so the
  /// ring stands around the header of the chosen page, the way the ring of a
  /// notebook of GTK stands around its tab.
  @override
  Rect get focusRingBounds {
    final rect = headerRect(selectedIndex);
    return rect == Rect.zero ? bounds : rect;
  }

  /// The headers stand in a column when they stand at the side.
  bool get _isVerticalStrip =>
      tabPosition == TabPosition.left || tabPosition == TabPosition.right;

  /// Chooses the page.
  void _setSelected(Tab? page) {
    if (identical(_selectedPage, page)) return;
    final oldPage = _selectedPage;
    _selectedPage = page;
    oldPage?.isSelected = false;
    page?.isSelected = true;
    // The content of the page changes, so the control measures itself again.
    invalidateMeasure();
    invalidatePaint();
    for (final listener in List.of(_changedListeners)) {
      listener(this, oldPage, page);
    }
  }

  /// A page left the control.
  void _pageRemoved(int index, Tab page) {
    if (identical(_selectedPage, page)) {
      // The chosen page left, so the control takes the page that stands after
      // it, or the page before it when it was the last one.
      final count = tabs.length;
      if (count == 0) {
        _setSelected(null);
        return;
      }
      _setSelected(tabs[index < count ? index : count - 1]);
      return;
    }
    invalidateMeasure();
    invalidatePaint();
  }

  /// Every page left the control.
  void _pagesCleared() {
    _setSelected(null);
    invalidateMeasure();
    invalidatePaint();
  }

  /// The layout of the title of a header.
  TextLayout _titleLayout(Tab tab) => namedTextLayout(
    name: 'tab:${tab.title}',
    text: tab.title,
    fontSize: fontSize,
    maxWidth: double.infinity,
  );

  /// The size of the header of a page.
  Size _headerSize(Tab tab) {
    final layout = _titleLayout(tab);
    final hasIcon = tab.icon.isNotEmpty;
    final iconWidth = hasIcon ? iconSize + headerGap : 0.0;
    final iconHeight = hasIcon ? iconSize : 0.0;
    final closeWidth = tab.isClosable ? closeSize + headerGap : 0.0;
    final closeHeight = tab.isClosable ? closeSize : 0.0;
    return Size(
      layout.width + iconWidth + closeWidth + headerPadding.horizontal,
      math.max(math.max(layout.height, iconHeight), closeHeight) +
          headerPadding.vertical,
    );
  }

  @override
  Size measureContentCore(Size availableSize) {
    final pages = <Tab>[];
    final sizes = <Size>[];
    var main = 0.0;
    var cross = 0.0;
    for (final tab in tabs) {
      if (!tab.isVisible) continue;
      pages.add(tab);
      final size = _headerSize(tab);
      sizes.add(size);
      if (_isVerticalStrip) {
        main += size.height;
        cross = math.max(cross, size.width);
      } else {
        main += size.width;
        cross = math.max(cross, size.height);
      }
    }
    // The button of a new page stands behind the headers and is as large as
    // the strip is thick.
    _newTabSize = showNewTabButton ? cross : 0.0;
    main += _newTabSize;
    _visiblePages = pages;
    _headerSizes = sizes;
    _stripSize = _isVerticalStrip ? Size(cross, main) : Size(main, cross);

    final room = Size(
      (availableSize.width - _stripSize.width).clamp(0, double.infinity),
      (availableSize.height - _stripSize.height).clamp(0, double.infinity),
    );
    final page = _selectedPage;
    final contentSize = page == null ? Size.zero : page.measure(room);
    return Size(
      _stripSize.width + contentSize.width,
      _stripSize.height + contentSize.height,
    );
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    final strip = _stripRect(finalRect);
    final content = _contentRect(finalRect);
    _arrangeHeaders(strip);
    _selectedPage?.arrange(content);
  }

  /// The place of the strip of the headers.
  Rect _stripRect(Rect rect) {
    switch (tabPosition) {
      case TabPosition.top:
        return Rect.fromLTWH(
          rect.left,
          rect.top,
          rect.width,
          _stripSize.height,
        );
      case TabPosition.bottom:
        return Rect.fromLTWH(
          rect.left,
          rect.bottom - _stripSize.height,
          rect.width,
          _stripSize.height,
        );
      case TabPosition.left:
        return Rect.fromLTWH(
          rect.left,
          rect.top,
          _stripSize.width,
          _stripSize.height,
        );
      case TabPosition.right:
        return Rect.fromLTWH(
          rect.right - _stripSize.width,
          rect.top,
          _stripSize.width,
          _stripSize.height,
        );
    }
  }

  /// The place of the content of the chosen page.
  Rect _contentRect(Rect rect) {
    switch (tabPosition) {
      case TabPosition.top:
        return Rect.fromLTWH(
          rect.left,
          rect.top + _stripSize.height,
          rect.width,
          rect.height - _stripSize.height,
        );
      case TabPosition.bottom:
        return Rect.fromLTWH(
          rect.left,
          rect.top,
          rect.width,
          rect.height - _stripSize.height,
        );
      case TabPosition.left:
        return Rect.fromLTWH(
          rect.left + _stripSize.width,
          rect.top,
          rect.width - _stripSize.width,
          rect.height,
        );
      case TabPosition.right:
        return Rect.fromLTWH(
          rect.left,
          rect.top,
          rect.width - _stripSize.width,
          rect.height,
        );
    }
  }

  /// Puts every header into its place in the strip.
  void _arrangeHeaders(Rect strip) {
    final rects = <Rect>[];
    // A horizontal strip runs from right to left in a tree with the right to
    // left direction, so the first header stands at the right edge.
    final reversed = !_isVerticalStrip && isRightToLeft;
    var offset = reversed ? strip.right : strip.left;
    for (var index = 0; index < _headerSizes.length; index++) {
      final size = _headerSizes[index];
      final Rect rect;
      if (_isVerticalStrip) {
        rect = Rect.fromLTWH(strip.left, offset, size.width, size.height);
        offset += size.height;
      } else if (reversed) {
        rect = Rect.fromLTWH(
          offset - size.width,
          strip.top,
          size.width,
          size.height,
        );
        offset -= size.width;
      } else {
        rect = Rect.fromLTWH(offset, strip.top, size.width, size.height);
        offset += size.width;
      }
      rects.add(rect);
    }
    _headerRects = rects;
    if (_newTabSize <= 0) {
      _newTabRect = Rect.zero;
      return;
    }
    if (_isVerticalStrip) {
      _newTabRect = Rect.fromLTWH(strip.left, offset, strip.width, _newTabSize);
    } else if (reversed) {
      _newTabRect = Rect.fromLTWH(
        offset - _newTabSize,
        strip.top,
        _newTabSize,
        strip.height,
      );
    } else {
      _newTabRect = Rect.fromLTWH(offset, strip.top, _newTabSize, strip.height);
    }
  }

  @override
  void renderContentCore(DrawingContext context) {
    _renderDivider(context);
    for (var index = 0; index < _visiblePages.length; index++) {
      _renderHeader(context, index);
    }
    _renderNewTabButton(context);
    _renderUnderline(context);
    _selectedPage?.render(context);
  }

  /// The line under the whole strip of the headers.
  void _renderDivider(DrawingContext context) {
    final color = dividerColor;
    if (_alphaOf(color) == 0) return;
    final rect = _stripRect(bounds);
    switch (tabPosition) {
      case TabPosition.top:
        context.drawLine(
          Point(rect.left, rect.bottom),
          Point(rect.right, rect.bottom),
          Paint(color),
        );
      case TabPosition.bottom:
        context.drawLine(
          Point(rect.left, rect.top),
          Point(rect.right, rect.top),
          Paint(color),
        );
      case TabPosition.left:
        context.drawLine(
          Point(rect.right, rect.top),
          Point(rect.right, rect.bottom),
          Paint(color),
        );
      case TabPosition.right:
        context.drawLine(
          Point(rect.left, rect.top),
          Point(rect.left, rect.bottom),
          Paint(color),
        );
    }
  }

  /// The line under the chosen header.
  void _renderUnderline(DrawingContext context) {
    final page = _selectedPage;
    if (page == null) return;
    final index = _visiblePages.indexOf(page);
    if (index < 0) return;
    final rect = _headerRects[index];
    final color = underlineColor;
    if (_alphaOf(color) == 0) return;
    switch (tabPosition) {
      case TabPosition.top:
        context.drawRect(
          Rect.fromLTWH(
            rect.left,
            rect.bottom - underlineWidth,
            rect.width,
            underlineWidth,
          ),
          Paint(color),
        );
      case TabPosition.bottom:
        context.drawRect(
          Rect.fromLTWH(rect.left, rect.top, rect.width, underlineWidth),
          Paint(color),
        );
      case TabPosition.left:
        context.drawRect(
          Rect.fromLTWH(
            rect.right - underlineWidth,
            rect.top,
            underlineWidth,
            rect.height,
          ),
          Paint(color),
        );
      case TabPosition.right:
        context.drawRect(
          Rect.fromLTWH(rect.left, rect.top, underlineWidth, rect.height),
          Paint(color),
        );
    }
  }

  /// The header of a page.
  void _renderHeader(DrawingContext context, int index) {
    final tab = _visiblePages[index];
    final rect = _headerRects[index];
    final color = _headerColor(index);
    final hasIcon = tab.icon.isNotEmpty;
    final layout = _titleLayout(tab);
    var left = rect.left + headerPadding.left;
    if (hasIcon) {
      final picture = _iconPicture(tab, color);
      if (picture != null) {
        final iconRect = Rect.fromLTWH(
          left,
          rect.top + (rect.height - iconSize) / 2,
          iconSize,
          iconSize,
        );
        picture.draw(context, iconRect, Paint(color));
      }
      left += iconSize + headerGap;
    }
    if (tab.title.isNotEmpty) {
      layout.draw(
        context,
        Point(left, rect.top + (rect.height - layout.height) / 2),
        paint: Paint(color),
      );
    }
    if (tab.isClosable) {
      _renderClose(context, _closeRectOf(rect), index);
    }
  }

  /// The place of the cross in a header.
  Rect _closeRectOf(Rect header) => Rect.fromLTWH(
    header.right - headerPadding.right - closeSize,
    header.top + (header.height - closeSize) / 2,
    closeSize,
    closeSize,
  );

  /// The cross of a page that may be closed.
  void _renderClose(DrawingContext context, Rect rect, int index) {
    final state = WidgetState(
      enabled: isEnabled,
      hovered: index == _hoveredCloseIndex,
      pressed: index == _pressedCloseIndex,
    );
    final color =
        closeColor.resolve(state) ??
        defaultCloseColor.resolve(state) ??
        const Color(0xFF5C7080);
    if (_alphaOf(color) == 0) return;
    final half = rect.width / 2;
    final center = Point(rect.left + half, rect.top + rect.height / 2);
    final paint = Paint(color, strokeWidth: 1.5);
    context.drawLine(
      Point(center.x - half, center.y - half),
      Point(center.x + half, center.y + half),
      paint,
    );
    context.drawLine(
      Point(center.x + half, center.y - half),
      Point(center.x - half, center.y + half),
      paint,
    );
  }

  /// The button of a new page.
  void _renderNewTabButton(DrawingContext context) {
    final rect = _newTabRect;
    if (rect == Rect.zero) return;
    final state = WidgetState(
      enabled: isEnabled,
      hovered: _hoveredNewTab,
      pressed: _pressedNewTab,
    );
    final color =
        newTabColor.resolve(state) ??
        defaultNewTabColor.resolve(state) ??
        const Color(0xFF5C7080);
    if (_alphaOf(color) == 0) return;
    final half = closeSize / 2;
    final center = Point(
      rect.left + rect.width / 2,
      rect.top + rect.height / 2,
    );
    final paint = Paint(color, strokeWidth: 1.5);
    context.drawLine(
      Point(center.x - half, center.y),
      Point(center.x + half, center.y),
      paint,
    );
    context.drawLine(
      Point(center.x, center.y - half),
      Point(center.x, center.y + half),
      paint,
    );
  }

  /// The color of the title of the header with the given place.
  Color _headerColor(int index) {
    final page = _selectedPage;
    final isSelected = page != null && identical(_visiblePages[index], page);
    final value = isSelected ? selectedLabelColor : labelColor;
    final state = WidgetState(
      enabled: isEnabled,
      hovered: index == _hoveredIndex,
      pressed: index == _pressedIndex,
    );
    return value.resolve(state) ??
        defaultLabelColor.resolve(state) ??
        const Color(0xFF000000);
  }

  /// The transparency of a color.
  ///
  /// A line of a transparent color is not drawn at all, so a theme can take
  /// the line of the strip away.
  int _alphaOf(Color color) => (color.value >> 24) & 0xFF;

  /// The picture of the icon of a header.
  Picture? _iconPicture(Tab tab, Color color) {
    final markup = window?.iconMarkup(tab.icon);
    if (markup == null) return null;
    final cached = _icons[tab];
    if (cached != null && cached.markup == markup && cached.color == color) {
      return cached.picture;
    }
    Picture? picture;
    try {
      picture = parseSvg(markup, color: color);
    } catch (_) {
      picture = null;
    }
    _icons[tab] = _HeaderIcon(markup, color, picture);
    return picture;
  }

  /// The index of the header under the position, if there is one.
  int _headerAt(Point position) {
    for (var index = 0; index < _headerRects.length; index++) {
      if (_headerRects[index].contains(position)) return index;
    }
    return -1;
  }

  /// The index of the cross under the position, if there is one.
  int _closeAt(Point position) {
    for (var index = 0; index < _headerRects.length; index++) {
      if (index >= _visiblePages.length) break;
      if (!_visiblePages[index].isClosable) continue;
      if (_closeRectOf(_headerRects[index]).contains(position)) return index;
    }
    return -1;
  }

  /// Whether the position stands on the button of a new page.
  bool _newTabAt(Point position) =>
      _newTabRect != Rect.zero && _newTabRect.contains(position);

  void _pointerMove(Object sender, PointerEventArgs args) {
    final index = _headerAt(args.position);
    final closeIndex = _closeAt(args.position);
    final overNewTab = _newTabAt(args.position);
    if (index == _hoveredIndex &&
        closeIndex == _hoveredCloseIndex &&
        overNewTab == _hoveredNewTab) {
      return;
    }
    _hoveredIndex = index;
    _hoveredCloseIndex = closeIndex;
    _hoveredNewTab = overNewTab;
    invalidatePaint();
  }

  void _pointerLeave(Object sender, PointerEventArgs args) {
    if (_hoveredIndex < 0 &&
        _pressedIndex < 0 &&
        _hoveredCloseIndex < 0 &&
        _pressedCloseIndex < 0 &&
        !_hoveredNewTab &&
        !_pressedNewTab) {
      return;
    }
    _hoveredIndex = -1;
    _pressedIndex = -1;
    _hoveredCloseIndex = -1;
    _pressedCloseIndex = -1;
    _hoveredNewTab = false;
    _pressedNewTab = false;
    invalidatePaint();
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    final closeIndex = _closeAt(args.position);
    if (closeIndex >= 0) {
      _pressedCloseIndex = closeIndex;
      invalidatePaint();
      return;
    }
    if (_newTabAt(args.position)) {
      _pressedNewTab = true;
      invalidatePaint();
      return;
    }
    final index = _headerAt(args.position);
    if (index < 0) return;
    _pressedIndex = index;
    invalidatePaint();
  }

  void _pointerUp(Object sender, PointerEventArgs args) {
    final pressed = _pressedIndex;
    final pressedClose = _pressedCloseIndex;
    final pressedNewTab = _pressedNewTab;
    _pressedIndex = -1;
    _pressedCloseIndex = -1;
    _pressedNewTab = false;
    invalidatePaint();
    if (pressedClose >= 0) {
      // The cross was pressed, so the click closes the page and does not
      // choose it.
      if (_closeAt(args.position) == pressedClose &&
          pressedClose < _visiblePages.length) {
        unawaited(closeTab(_visiblePages[pressedClose]));
      }
      return;
    }
    if (pressedNewTab) {
      if (_newTabAt(args.position)) onNewTab?.call();
      return;
    }
    if (pressed < 0) return;
    // The page is chosen when the pointer is released on the same header that
    // was pressed, the way a click of the pointer chooses a tab.
    if (_headerAt(args.position) != pressed) return;
    final pages = _visiblePages;
    if (pressed >= pages.length) return;
    _setSelected(pages[pressed]);
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled) return;
    final key = args.key;
    if (args.primaryShortcutPressed) {
      // The page up and the page down keys move the choice, the way a
      // notebook of GTK moves it.
      if (key == 'pagedown') {
        _selectNext();
        args.handled = true;
        return;
      }
      if (key == 'pageup') {
        _selectPrevious();
        args.handled = true;
        return;
      }
    }
    if (!isFocused) return;
    // The arrows move the choice along the strip of the headers.
    if (_isVerticalStrip) {
      if (key == 'down') {
        _selectNext();
        args.handled = true;
        return;
      }
      if (key == 'up') {
        _selectPrevious();
        args.handled = true;
        return;
      }
      return;
    }
    if (key == 'right') {
      _selectNext();
      args.handled = true;
      return;
    }
    if (key == 'left') {
      _selectPrevious();
      args.handled = true;
    }
  }

  /// Chooses the page that stands after the chosen one.
  void _selectNext() {
    final pages = _visiblePages;
    if (pages.isEmpty) return;
    final index = pages.indexOf(_selectedPage ?? pages.first);
    _setSelected(pages[(index + 1) % pages.length]);
  }

  /// Chooses the page that stands before the chosen one.
  void _selectPrevious() {
    final pages = _visiblePages;
    if (pages.isEmpty) return;
    final index = pages.indexOf(_selectedPage ?? pages.first);
    _setSelected(pages[(index - 1 + pages.length) % pages.length]);
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    releaseTextLayout();
    _icons.clear();
    super.onDisposed();
  }
}

/// The picture of the icon of a header.
final class _HeaderIcon {
  const _HeaderIcon(this.markup, this.color, this.picture);

  final String markup;
  final Color color;
  final Picture? picture;
}

/// The pages of a tab control.
///
/// The list keeps the pages of the control: a page that is added to the list
/// joins the tree of the window, and a page that leaves the list leaves the
/// tree with it.
final class TabList extends ListBase<Tab> {
  TabList._(this.owner);

  final TabControl owner;
  final _items = <Tab>[];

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
    throw UnsupportedError('Add pages explicitly instead of extending length.');
  }

  @override
  Tab operator [](int index) => _items[index];

  @override
  void operator []=(int index, Tab value) {
    final oldValue = _items[index];
    if (identical(oldValue, value)) return;
    _prepare(value);
    _items[index] = value;
    oldValue.attachToParent(null);
    oldValue.mountTo(null);
    owner._pageRemoved(index, oldValue);
    owner.invalidateMeasure();
  }

  @override
  void add(Tab element) {
    _prepare(element);
    _items.add(element);
    owner.invalidateMeasure();
  }

  @override
  void insert(int index, Tab element) {
    if (index < 0 || index > _items.length) {
      throw RangeError.range(index, 0, _items.length, 'index');
    }
    _prepare(element);
    _items.insert(index, element);
    owner.invalidateMeasure();
  }

  @override
  Tab removeAt(int index) {
    final tab = _items.removeAt(index);
    tab.attachToParent(null);
    tab.mountTo(null);
    owner._pageRemoved(index, tab);
    owner.invalidateMeasure();
    return tab;
  }

  @override
  void clear() {
    for (final tab in _items) {
      tab.attachToParent(null);
      tab.mountTo(null);
    }
    _items.clear();
    owner._pagesCleared();
    owner.invalidateMeasure();
  }

  void _prepare(Tab tab) {
    if (tab.isDisposed) {
      throw StateError('A disposed page cannot be added to the tree.');
    }
    if (tab.logicalParent != null) {
      throw StateError('The page already belongs to another parent.');
    }
    tab.attachToParent(owner);
    tab.mountTo(owner.window);
  }
}
