/// The tabs of a program.
///
/// The set answers to the design of Adwaita: a [TabView] holds the pages of a
/// program and shows one of them, a [TabBar] shows the button of every page
/// and keeps them in step with the view, a [TabButton] is the button of one
/// page in the bar, and a [TabOverview] is a page that shows all the pages at
/// once.
///
/// The look of the buttons is the look of the tabs of Blueprint: the title of
/// a page that rests is the muted text of the program, the title of the chosen
/// page is the text of the program, and the line of the accent stands under
/// the chosen page.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'button.dart';
import 'content_control.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'label.dart';
import 'observable.dart';
import 'picture.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'svg.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'ui_element.dart';
import 'wrap_panel.dart';

/// The listener that hears about the change of the chosen page.
typedef TabViewChangedListener =
    void Function(TabView view, TabPage? oldPage, TabPage? newPage);

/// A page of a tab view.
///
/// The page holds the content of the page and the data of its header: the
/// title of the header, the icon of it and whether the header may close the
/// page.
///
/// The page knows nothing about the view that holds it: the view tells the
/// page which of them is the chosen one, so the tree of the semantics tells
/// the chosen page from the others.
class TabPage extends ContentControl {
  /// Creates a page.
  TabPage({
    String title = defaultTitle,
    String icon = defaultIcon,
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

  /// Whether a page that may not be closed is closable.
  static const defaultIsClosable = false;

  /// The title of the header of the page.
  static const titleProperty = DuiProperty<TabPage, String>(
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
  static const iconProperty = DuiProperty<TabPage, String>(
    name: 'icon',
    defaultValue: defaultIcon,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// Whether the header of the page may close the page.
  static const isClosableProperty = DuiProperty<TabPage, bool>(
    name: 'isClosable',
    defaultValue: defaultIsClosable,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// Whether the page is the chosen one.
  ///
  /// The view that holds the page owns the value: it tells the page which of
  /// them is chosen, so the tree of the semantics tells the chosen page from
  /// the others.
  static const isSelectedProperty = DuiProperty<TabPage, bool>(
    name: 'isSelected',
    defaultValue: false,
    affectsPaint: true,
  );

  /// The title of the header of the page.
  String get title => getValue(titleProperty);
  set title(String value) => setValue(titleProperty, value);

  /// The name of the icon of the header of the page.
  String get icon => getValue(iconProperty);
  set icon(String value) => setValue(iconProperty, value);

  /// Whether the header of the page may close the page.
  bool get isClosable => getValue(isClosableProperty);
  set isClosable(bool value) => setValue(isClosableProperty, value);

  /// Whether the page is the chosen one.
  bool get isSelected => getValue(isSelectedProperty);
  set isSelected(bool value) => setValue(isSelectedProperty, value);

  @override
  SemanticsRole get semanticsRole => SemanticsRole.button;

  @override
  String get semanticsName => title;

  @override
  SemanticsState get semanticsState =>
      SemanticsState(selected: isSelected, disabled: !isEnabled);
}

/// The view that shows one page at a time.
///
/// The view holds the pages of a program: it shows the content of the chosen
/// page, and the bar of the buttons follows the choice. A click on the button
/// of a page chooses it, and the keyboard moves the choice with the arrows
/// and with the page up and the page down keys, the way a notebook of GTK
/// moves it.
final class TabView extends Control {
  /// Creates a view.
  TabView({Iterable<TabPage> pages = const [], TabPage? selectedPage}) {
    for (final page in pages) {
      this.pages.add(page);
    }
    final chosen =
        selectedPage ?? (this.pages.isEmpty ? null : this.pages.first);
    if (chosen != null) {
      _selectedPage = chosen;
      chosen.isSelected = true;
    }
    // The view shows a page in the whole room of the container, the way a
    // tab view of Adwaita does. A page that scrolls needs the room of the
    // view and not the room of its text: a container that shares its free
    // space gives it to a view that asks for it, and the page stretches
    // inside the view.
    expandsHorizontally = true;
    expandsVertically = true;
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The pages of the view.
  ///
  /// The list keeps the pages of the view: a page that is added to the list
  /// joins the tree of the window, and a page that leaves the list leaves the
  /// tree with it.
  late final TabPageList pages = TabPageList._(this);

  TabPage? _selectedPage;
  final _changedListeners = <TabViewChangedListener>[];
  final _pagesChangedListeners = <VoidListener>[];

  /// The program is asked before a page is closed.
  ///
  /// The callback answers whether the page may close. A page that holds
  /// changes may not be closed, so the program asks the user about them
  /// first — the callback waits for the answer. A view without the callback
  /// closes every page.
  FutureOr<bool> Function(TabPage page)? onClosePage;

  /// The chosen page.
  TabPage? get selectedPage => _selectedPage;

  set selectedPage(TabPage? value) {
    if (value != null && !pages.contains(value)) return;
    _setSelected(value);
  }

  /// The index of the chosen page.
  ///
  /// The index counts the pages of the view, and the index of a view without
  /// a chosen page is minus one.
  int get selectedIndex {
    final page = _selectedPage;
    if (page == null) return -1;
    return pages.indexOf(page);
  }

  set selectedIndex(int value) {
    final count = pages.length;
    if (count == 0) {
      _setSelected(null);
      return;
    }
    final index = value < 0 ? 0 : (value >= count ? count - 1 : value);
    _setSelected(pages[index]);
  }

  /// Adds a listener that hears about the change of the chosen page.
  void addChangedListener(TabViewChangedListener listener) =>
      _changedListeners.add(listener);

  /// Takes a listener away.
  void removeChangedListener(TabViewChangedListener listener) =>
      _changedListeners.remove(listener);

  /// Adds a listener that hears about the change of the pages of the view.
  void addPagesChangedListener(VoidListener listener) =>
      _pagesChangedListeners.add(listener);

  /// Takes a listener away.
  void removePagesChangedListener(VoidListener listener) =>
      _pagesChangedListeners.remove(listener);

  /// Adds a page to the view.
  ///
  /// The page comes to the front when [at] is not given, and it stands after
  /// the page with the given index when it is.
  void addPage(TabPage page, {int? at}) {
    if (at == null) {
      pages.add(page);
    } else {
      pages.insert(at, page);
    }
    if (_selectedPage == null) {
      _setSelected(page);
    }
  }

  /// Takes the page out of the view.
  ///
  /// The view chooses the page that stands after the one that left, or the
  /// one before it when it was the last one.
  void removePage(TabPage page) {
    final index = pages.indexOf(page);
    if (index < 0) return;
    pages.removeAt(index);
  }

  /// Closes the page.
  ///
  /// The program is asked first: a page that holds changes may not be closed,
  /// so the callback of [onClosePage] answers whether the page may go away.
  /// The method returns whether the page was closed.
  Future<bool> closePage(TabPage page) async {
    if (!pages.contains(page)) return false;
    final asked = onClosePage;
    if (asked != null && !await asked(page)) return false;
    removePage(page);
    return true;
  }

  /// Moves the page one place forward.
  void reorderForward(TabPage page) {
    final index = pages.indexOf(page);
    if (index < 0 || index == pages.length - 1) return;
    pages.moveTo(index + 1, page);
  }

  /// Moves the page one place backward.
  void reorderBackward(TabPage page) {
    final index = pages.indexOf(page);
    if (index <= 0) return;
    pages.moveTo(index - 1, page);
  }

  /// The overview of the view, if it holds one.
  TabOverview? get overview {
    for (final page in pages) {
      if (page is TabOverview) return page;
    }
    return null;
  }

  /// Chooses the page.
  void _setSelected(TabPage? page) {
    if (identical(_selectedPage, page)) return;
    final oldPage = _selectedPage;
    _selectedPage = page;
    oldPage?.isSelected = false;
    page?.isSelected = true;
    // The content of the page changes, so the view measures itself again.
    invalidateMeasure();
    invalidatePaint();
    for (final listener in List.of(_changedListeners)) {
      listener(this, oldPage, page);
    }
  }

  /// A page left the view.
  void _pageRemoved(int index, TabPage page) {
    if (identical(_selectedPage, page)) {
      // The chosen page left, so the view takes the page that stands after
      // it, or the page before it when it was the last one.
      final count = pages.length;
      if (count == 0) {
        _setSelected(null);
      } else {
        _setSelected(pages[index < count ? index : count - 1]);
      }
    }
    _pagesChanged();
  }

  /// The pages of the view changed.
  void _pagesChanged() {
    invalidateMeasure();
    invalidatePaint();
    for (final listener in List.of(_pagesChangedListeners)) {
      listener();
    }
  }

  @override
  Iterable<UIElement> get logicalChildren => pages;

  @override
  void removeChild(UIElement child) {
    if (child is! TabPage) return;
    final index = pages.indexOf(child);
    if (index >= 0) pages.removeAt(index);
  }

  @override
  SemanticsRole get semanticsRole => SemanticsRole.group;

  @override
  String get semanticsName => _selectedPage?.title ?? '';

  @override
  Size measureCore(Size availableSize) {
    final page = _selectedPage;
    if (page == null) return Size.zero;
    return page.measure(availableSize);
  }

  @override
  void arrangeCore(Rect finalRect) {
    _selectedPage?.arrange(finalRect);
  }

  @override
  void renderCore(DrawingContext context) {
    _selectedPage?.render(context);
  }

  @override
  UIElement? hitTestCore(Point position) => _selectedPage?.hitTest(position);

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
    // The arrows move the choice along the strip of the buttons.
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
    final count = pages.length;
    if (count == 0) return;
    final index = pages.indexOf(_selectedPage ?? pages.first);
    _setSelected(pages[(index + 1) % count]);
  }

  /// Chooses the page that stands before the chosen one.
  void _selectPrevious() {
    final count = pages.length;
    if (count == 0) return;
    final index = pages.indexOf(_selectedPage ?? pages.first);
    _setSelected(pages[(index - 1 + count) % count]);
  }
}

/// The pages of a tab view.
///
/// The list keeps the pages of the view: a page that is added to the list
/// joins the tree of the window, and a page that leaves the list leaves the
/// tree with it.
final class TabPageList extends ListBase<TabPage> {
  TabPageList._(this.owner);

  final TabView owner;
  final _items = <TabPage>[];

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
  TabPage operator [](int index) => _items[index];

  @override
  void operator []=(int index, TabPage value) {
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
  void add(TabPage element) {
    _prepare(element);
    _items.add(element);
    owner._pagesChanged();
    owner.invalidateMeasure();
  }

  @override
  void insert(int index, TabPage element) {
    if (index < 0 || index > _items.length) {
      throw RangeError.range(index, 0, _items.length, 'index');
    }
    _prepare(element);
    _items.insert(index, element);
    owner._pagesChanged();
    owner.invalidateMeasure();
  }

  /// Moves [element] to [index] without taking it out of the tree.
  ///
  /// The index counts the places of the list the element leaves behind, so the
  /// last index puts the element at the end. The element keeps its parent and
  /// stays mounted, so it keeps the focus and the scroll offset it holds.
  void moveTo(int index, TabPage element) {
    final from = _items.indexOf(element);
    if (from < 0) {
      throw ArgumentError.value(
        element,
        'element',
        'The page is not a page of this view.',
      );
    }
    if (index < 0 || index > _items.length - 1) {
      throw RangeError.range(index, 0, _items.length - 1, 'index');
    }
    _items.removeAt(from);
    _items.insert(index, element);
    owner._pagesChanged();
    owner.invalidateMeasure();
  }

  @override
  TabPage removeAt(int index) {
    final page = _items.removeAt(index);
    page.attachToParent(null);
    page.mountTo(null);
    if (page is TabOverview) page.view = null;
    owner._pageRemoved(index, page);
    owner.invalidateMeasure();
    return page;
  }

  @override
  void clear() {
    for (final page in _items) {
      page.attachToParent(null);
      page.mountTo(null);
      if (page is TabOverview) page.view = null;
    }
    _items.clear();
    owner._pagesChanged();
    owner.invalidateMeasure();
  }

  void _prepare(TabPage page) {
    if (page.isDisposed) {
      throw StateError('A disposed page cannot be added to the tree.');
    }
    if (page.logicalParent != null) {
      throw StateError('The page already belongs to another parent.');
    }
    page.attachToParent(owner);
    page.mountTo(owner.window);
    // The overview follows the pages of the view it belongs to.
    if (page is TabOverview) page.view = owner;
  }
}

/// The button of a page in the bar.
///
/// The button shows the title of the page and the icon of it, the way the
/// tabs of Blueprint show them: the title of a page that rests is the muted
/// text of the program, the title of the chosen page is the text of the
/// program, and the line of the accent stands under the chosen page.
///
/// A page that may be closed has a cross at its end. The cross shows under
/// the pointer, and a click on it closes the page.
final class TabButton extends Control with TextRendering {
  /// Creates the button of the page.
  TabButton({required this.page}) {
    page.addPropertyListener(_pageChanged);
    addHandler(UIElement.pointerDown, _pointerDown);
  }

  /// The page of the button.
  final TabPage page;

  /// The program is told that the page was chosen.
  void Function(TabPage page)? onSelected;

  /// The program is told that the page was closed.
  void Function(TabPage page)? onClosed;

  /// The color of the title of a page that rests.
  static const defaultLabelColor = StateValue.constant(Color(0xFF5C7080));

  /// The color of the title of the chosen page.
  static const defaultSelectedLabelColor = StateValue.constant(
    Color(0xFF1C2127),
  );

  /// The fill of the button under the pointer.
  static const defaultHoverColor = StateValue<Color>(
    normal: Color(0x00000000),
    hovered: Color(0x0D111418),
    pressed: Color(0x1A111418),
    disabled: Color(0x00000000),
  );

  /// The color of the cross of a page that may be closed.
  static const defaultCloseColor = StateValue.constant(Color(0xFF5C7080));

  /// The color of the line under the chosen page.
  static const defaultUnderlineColor = Color(0xFF2D72D2);

  /// The size of the font of the titles of the pages.
  static const double defaultFontSize = 14;

  /// The size of the icons of the pages.
  static const double defaultIconSize = 16;

  /// The size of the cross of a page that may be closed.
  static const double defaultCloseSize = 12;

  /// The room around the title of a page.
  static const EdgeInsets defaultPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 8,
  );

  /// The room between the icon of a page and its title.
  static const double defaultGap = 6;

  /// The width of the line under the chosen page.
  static const double defaultUnderlineWidth = 2;

  /// The color of the title of a page that rests.
  static const labelColorProperty = DuiProperty<TabButton, StateValue<Color>>(
    name: 'labelColor',
    defaultValue: defaultLabelColor,
    affectsPaint: true,
  );

  /// The color of the title of the chosen page.
  static const selectedLabelColorProperty =
      DuiProperty<TabButton, StateValue<Color>>(
        name: 'selectedLabelColor',
        defaultValue: defaultSelectedLabelColor,
        affectsPaint: true,
      );

  /// The fill of the button under the pointer.
  static const hoverColorProperty = DuiProperty<TabButton, StateValue<Color>>(
    name: 'hoverColor',
    defaultValue: defaultHoverColor,
    affectsPaint: true,
  );

  /// The color of the cross of a page that may be closed.
  static const closeColorProperty = DuiProperty<TabButton, StateValue<Color>>(
    name: 'closeColor',
    defaultValue: defaultCloseColor,
    affectsPaint: true,
  );

  /// The color of the line under the chosen page.
  static const underlineColorProperty = DuiProperty<TabButton, Color>(
    name: 'underlineColor',
    defaultValue: defaultUnderlineColor,
    affectsPaint: true,
  );

  /// The size of the font of the titles of the pages.
  static const fontSizeProperty = DuiProperty<TabButton, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the icons of the pages.
  static const iconSizeProperty = DuiProperty<TabButton, double>(
    name: 'iconSize',
    defaultValue: defaultIconSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the cross of a page that may be closed.
  static const closeSizeProperty = DuiProperty<TabButton, double>(
    name: 'closeSize',
    defaultValue: defaultCloseSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room around the title of a page.
  static const paddingProperty = DuiProperty<TabButton, EdgeInsets>(
    name: 'padding',
    defaultValue: defaultPadding,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between the icon of a page and its title.
  static const gapProperty = DuiProperty<TabButton, double>(
    name: 'gap',
    defaultValue: defaultGap,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The width of the line under the chosen page.
  static const underlineWidthProperty = DuiProperty<TabButton, double>(
    name: 'underlineWidth',
    defaultValue: defaultUnderlineWidth,
    affectsPaint: true,
  );

  final _icons = <String, _TabIcon>{};
  bool _pressedOnClose = false;

  /// The color of the title of a page that rests.
  StateValue<Color> get labelColor => getValue(labelColorProperty);
  set labelColor(StateValue<Color> value) =>
      setValue(labelColorProperty, value);

  /// The color of the title of the chosen page.
  StateValue<Color> get selectedLabelColor =>
      getValue(selectedLabelColorProperty);
  set selectedLabelColor(StateValue<Color> value) =>
      setValue(selectedLabelColorProperty, value);

  /// The fill of the button under the pointer.
  StateValue<Color> get hoverColor => getValue(hoverColorProperty);
  set hoverColor(StateValue<Color> value) =>
      setValue(hoverColorProperty, value);

  /// The color of the cross of a page that may be closed.
  StateValue<Color> get closeColor => getValue(closeColorProperty);
  set closeColor(StateValue<Color> value) =>
      setValue(closeColorProperty, value);

  /// The color of the line under the chosen page.
  Color get underlineColor => getValue(underlineColorProperty);
  set underlineColor(Color value) => setValue(underlineColorProperty, value);

  /// The size of the font of the titles of the pages.
  double get fontSize => getValue(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The size of the icons of the pages.
  double get iconSize => getValue(iconSizeProperty);
  set iconSize(double value) => setValue(iconSizeProperty, value);

  /// The size of the cross of a page that may be closed.
  double get closeSize => getValue(closeSizeProperty);
  set closeSize(double value) => setValue(closeSizeProperty, value);

  /// The room around the title of a page.
  EdgeInsets get padding => getValue(paddingProperty);
  set padding(EdgeInsets value) => setValue(paddingProperty, value);

  /// The room between the icon of a page and its title.
  double get gap => getValue(gapProperty);
  set gap(double value) => setValue(gapProperty, value);

  /// The width of the line under the chosen page.
  double get underlineWidth => getValue(underlineWidthProperty);
  set underlineWidth(double value) => setValue(underlineWidthProperty, value);

  /// Whether the page of the button is the chosen one.
  bool get isSelected => page.isSelected;

  @override
  bool get handlesPointerPress => true;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.button;

  @override
  String get semanticsName => page.title;

  @override
  SemanticsState get semanticsState =>
      SemanticsState(selected: page.isSelected, disabled: !isEnabled);

  @override
  Size measureCore(Size availableSize) {
    final layout = _titleLayout();
    final hasIcon = page.icon.isNotEmpty;
    final iconWidth = hasIcon ? iconSize + gap : 0.0;
    final closeWidth = page.isClosable ? closeSize + gap : 0.0;
    return Size(
      layout.width + iconWidth + closeWidth + padding.horizontal,
      math.max(
            layout.height,
            math.max(hasIcon ? iconSize : 0, page.isClosable ? closeSize : 0),
          ) +
          padding.vertical,
    );
  }

  @override
  void renderCore(DrawingContext context) {
    final rect = bounds;
    final fill = hoverColor.resolve(state);
    if (fill != null && fill.alpha != 0) {
      context.drawRect(rect, Paint(fill));
    }

    final color = _titleColor();
    var left = rect.left + padding.left;
    if (page.icon.isNotEmpty) {
      final picture = _iconPicture(color);
      if (picture != null) {
        picture.draw(
          context,
          Rect.fromLTWH(
            left,
            rect.top + (rect.height - iconSize) / 2,
            iconSize,
            iconSize,
          ),
          Paint(color),
        );
      }
      left += iconSize + gap;
    }

    final layout = _titleLayout();
    if (layout.width > 0) {
      layout.draw(
        context,
        Point(left, rect.top + (rect.height - layout.height) / 2),
        paint: Paint(color),
      );
      left += layout.width + gap;
    }

    if (page.isClosable) {
      _renderClose(context, left, rect);
    }

    if (page.isSelected) {
      // The line of the accent stands under the chosen page.
      final underline = underlineColor;
      if (underline.alpha != 0) {
        context.drawRect(
          Rect.fromLTWH(
            rect.left,
            rect.bottom - underlineWidth,
            rect.width,
            underlineWidth,
          ),
          Paint(underline),
        );
      }
    }
  }

  /// The cross of a page that may be closed.
  void _renderClose(DrawingContext context, double left, Rect rect) {
    final color =
        closeColor.resolve(state) ??
        defaultCloseColor.resolve(state) ??
        const Color(0xFF5C7080);
    final size = closeSize;
    final center = Point(left + size / 2, rect.top + rect.height / 2);
    final half = size / 2;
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

  /// The place of the cross of a page that may be closed.
  Rect _closeRect() {
    if (!page.isClosable) return Rect.zero;
    final rect = bounds;
    final left = rect.right - padding.right - closeSize;
    return Rect.fromLTWH(
      left,
      rect.top + (rect.height - closeSize) / 2,
      closeSize,
      closeSize,
    );
  }

  /// The color of the title of the page.
  Color _titleColor() {
    final value = page.isSelected ? selectedLabelColor : labelColor;
    return value.resolve(state) ??
        defaultLabelColor.resolve(state) ??
        const Color(0xFF000000);
  }

  /// The layout of the title of the page.
  TextLayout _titleLayout() => namedTextLayout(
    name: 'tab-button:${page.title}',
    text: page.title,
    fontSize: fontSize,
    maxWidth: double.infinity,
  );

  /// The picture of the icon of the page.
  Picture? _iconPicture(Color color) {
    final markup = window?.iconMarkup(page.icon);
    if (markup == null) return null;
    final cached = _icons[page.icon];
    if (cached != null && cached.markup == markup && cached.color == color) {
      return cached.picture;
    }
    Picture? picture;
    try {
      picture = parseSvg(markup, color: color);
    } catch (_) {
      picture = null;
    }
    _icons[page.icon] = _TabIcon(markup, color, picture);
    return picture;
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    _pressedOnClose = _closeRect().contains(args.position);
  }

  @override
  void onReleased(PointerEventArgs args) {
    if (!isEnabled) return;
    final onClose = _pressedOnClose;
    _pressedOnClose = false;
    if (onClose) {
      // The cross was pressed, so the click closes the page and does not
      // choose it.
      if (_closeRect().contains(args.position)) {
        onClosed?.call(page);
      }
      return;
    }
    onSelected?.call(page);
  }

  /// The data of the page changed.
  void _pageChanged(PropertyChangedEvent event) {
    if (event.property == TabPage.titleProperty ||
        event.property == TabPage.iconProperty ||
        event.property == TabPage.isClosableProperty ||
        event.property == TabPage.isSelectedProperty) {
      invalidateMeasure();
      invalidatePaint();
    }
  }

  @override
  void onUnmounted() {
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    releaseTextLayout();
    page.removePropertyListener(_pageChanged);
    _icons.clear();
    super.onDisposed();
  }
}

/// The picture of the icon of a page.
final class _TabIcon {
  const _TabIcon(this.markup, this.color, this.picture);

  final String markup;
  final Color color;
  final Picture? picture;
}

/// The bar of the buttons of the pages of a view.
///
/// The bar holds the button of every page of the view and keeps them in step
/// with it: a click on a button chooses its page, and the bar follows the
/// choice of the view. The line under the strip of the buttons is the line of
/// the divider of the theme.
final class TabBar extends Control {
  /// Creates a bar.
  TabBar({TabView? view}) {
    if (view != null) {
      this.view = view;
    }
  }

  TabView? _view;
  final _buttons = <TabButton>[];

  /// The color of the line under the strip of the buttons.
  static const defaultDividerColor = Color(0x26111418);

  /// The color of the line under the strip of the buttons.
  static const dividerColorProperty = DuiProperty<TabBar, Color>(
    name: 'dividerColor',
    defaultValue: defaultDividerColor,
    affectsPaint: true,
  );

  /// The color of the line under the strip of the buttons.
  Color get dividerColor => getValue(dividerColorProperty);
  set dividerColor(Color value) => setValue(dividerColorProperty, value);

  /// The view of the bar.
  ///
  /// The bar takes the button of every page of the view, and it follows the
  /// choice of the view. A bar without a view shows nothing.
  TabView? get view => _view;

  set view(TabView? value) {
    if (identical(_view, value)) return;
    _view?.removeChangedListener(_viewChanged);
    _view?.removePagesChangedListener(_pagesChanged);
    _view = value;
    _view?.addChangedListener(_viewChanged);
    _view?.addPagesChangedListener(_pagesChanged);
    _rebuild();
  }

  /// The buttons of the pages of the view.
  List<TabButton> get buttons => List<TabButton>.unmodifiable(_buttons);

  @override
  Iterable<UIElement> get logicalChildren => _buttons;

  @override
  void removeChild(UIElement child) {
    if (child is! TabButton) return;
    final index = _buttons.indexOf(child);
    if (index < 0) return;
    _buttons.removeAt(index);
    child.attachToParent(null);
    child.mountTo(null);
    invalidateMeasure();
  }

  @override
  Size measureCore(Size availableSize) {
    var width = 0.0;
    var height = 0.0;
    for (final button in _buttons) {
      if (!button.isVisible) continue;
      final size = button.measure(Size(double.infinity, availableSize.height));
      width += size.width;
      height = math.max(height, size.height);
    }
    return Size(width, height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    // A horizontal bar runs from right to left in a tree with the right to
    // left direction, so the first button stands at the right edge.
    final reversed = isRightToLeft;
    var offset = reversed ? finalRect.right : finalRect.left;
    for (final button in _buttons) {
      if (!button.isVisible) continue;
      final size = button.desiredSize;
      if (reversed) {
        button.arrange(
          Rect.fromLTWH(
            offset - size.width,
            finalRect.top,
            size.width,
            finalRect.height,
          ),
        );
        offset -= size.width;
      } else {
        button.arrange(
          Rect.fromLTWH(offset, finalRect.top, size.width, finalRect.height),
        );
        offset += size.width;
      }
    }
  }

  @override
  void renderCore(DrawingContext context) {
    for (final button in _buttons) {
      button.render(context);
    }
    // The line under the strip of the buttons.
    final color = dividerColor;
    if (color.alpha == 0) return;
    final rect = bounds;
    context.drawLine(
      Point(rect.left, rect.bottom - 1),
      Point(rect.right, rect.bottom - 1),
      Paint(color),
    );
  }

  @override
  UIElement? hitTestCore(Point position) {
    for (final button in _buttons.toList().reversed) {
      final hit = button.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  /// The choice of the view changed.
  void _viewChanged(TabView view, TabPage? oldPage, TabPage? newPage) {
    invalidatePaint();
  }

  /// The pages of the view changed.
  void _pagesChanged() {
    _rebuild();
  }

  /// Builds the button of every page of the view again.
  void _rebuild() {
    for (final button in _buttons) {
      button.attachToParent(null);
      button.mountTo(null);
    }
    _buttons.clear();

    final view = _view;
    if (view != null) {
      for (final page in view.pages) {
        final button = TabButton(page: page)
          ..onSelected = _pageSelected
          ..onClosed = _pageClosed;
        button.attachToParent(this);
        button.mountTo(window);
        _buttons.add(button);
      }
    }

    invalidateMeasure();
    invalidatePaint();
  }

  /// The page was chosen.
  void _pageSelected(TabPage page) {
    _view?.selectedPage = page;
  }

  /// The page was closed.
  void _pageClosed(TabPage page) {
    final view = _view;
    if (view == null) return;
    unawaited(view.closePage(page));
  }

  @override
  void onMounted() {
    for (final button in _buttons) {
      button.mountTo(window);
    }
    super.onMounted();
  }

  @override
  void onUnmounted() {
    for (final button in _buttons) {
      button.mountTo(null);
    }
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    for (final button in _buttons) {
      button.attachToParent(null);
      button.mountTo(null);
    }
    _buttons.clear();
    super.onDisposed();
  }
}

/// The page that shows the pages of a view at once.
///
/// The overview is a page of the view: when it is chosen, the view shows the
/// button of every page, and a click on one of them chooses that page.
///
/// The overview knows the view it belongs to, so it follows the pages of the
/// view.
class TabOverview extends TabPage {
  /// Creates an overview.
  TabOverview({super.title = defaultTitle, super.icon = defaultIcon});

  /// The title of an overview that has none.
  static const defaultTitle = '';

  /// The name of the icon of an overview that has none.
  static const defaultIcon = 'squares-four';

  TabView? _view;

  /// The view of the overview.
  TabView? get view => _view;

  set view(TabView? value) {
    if (identical(_view, value)) return;
    _view?.removePagesChangedListener(_pagesChanged);
    _view = value;
    _view?.addPagesChangedListener(_pagesChanged);
    _rebuild();
  }

  /// The pages of the view changed.
  void _pagesChanged() {
    _rebuild();
  }

  /// Builds the button of every page of the view again.
  void _rebuild() {
    final view = _view;
    if (view == null) {
      content = null;
      return;
    }

    final panel = WrapPanel(spacing: 12, lineSpacing: 12);
    for (final page in view.pages) {
      // The overview does not show itself.
      if (identical(page, this)) continue;
      panel.children.add(
        Button(
          content: Label(text: page.title),
          onClick: () => view.selectedPage = page,
        ),
      );
    }
    content = panel;
  }

  @override
  void onDisposed() {
    _view?.removePagesChangedListener(_pagesChanged);
    super.onDisposed();
  }
}
