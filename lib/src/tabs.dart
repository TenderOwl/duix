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

import 'animation.dart';
import 'button.dart';
import 'content_control.dart';
import 'drawing.dart';
import 'ellipsize.dart';
import 'events.dart';
import 'geometry.dart';
import 'label.dart';
import 'observable.dart';
import 'path.dart';
import 'picture.dart';
import 'properties.dart';
import 'scale.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'svg.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'tooltip.dart';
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
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.pointerLeave, _pointerLeave);
    // The handler of the button stands before the handler of the hint: the
    // button tells the hint whether the title is cut before the hint begins to
    // wait for its time.
    addHandler(UIElement.pointerEnter, _pointerEnter);
    _tooltip.attachTo(this);
  }

  /// The page of the button.
  final TabPage page;

  /// The program is told that the page was chosen.
  void Function(TabPage page)? onSelected;

  /// The program is told that the page was closed.
  void Function(TabPage page)? onClosed;

  /// The time the pointer has to rest on a button whose title is cut before
  /// the hint with the whole title comes.
  static const Duration defaultTooltipDelay = Duration(milliseconds: 400);

  /// The room between a cut title and the cross of the page.
  static const double defaultEllipsisGap = 8;

  /// The room that is taken as nothing when two widths are compared.
  static const double _epsilon = 0.01;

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

  /// The width of the line of the cross of a page that may be closed.
  static const double defaultCloseStrokeWidth = 1.5;

  /// The size of the plate that stands behind the cross under the pointer.
  ///
  /// Zero draws no plate behind the cross.
  static const double defaultCloseHoverSize = 0;

  /// The fill of the plate that stands behind the cross under the pointer.
  static const defaultCloseHoverColor = StateValue.constant(Color(0x00000000));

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
    scale: ScaleKind.spacing,
  );

  /// The room between the icon of a page and its title.
  static const gapProperty = DuiProperty<TabButton, double>(
    name: 'gap',
    defaultValue: defaultGap,
    affectsMeasure: true,
    affectsPaint: true,
    scale: ScaleKind.spacing,
  );

  /// The width of the line under the chosen page.
  static const underlineWidthProperty = DuiProperty<TabButton, double>(
    name: 'underlineWidth',
    defaultValue: defaultUnderlineWidth,
    affectsPaint: true,
  );

  /// The room between the title of the page and the cross of it.
  ///
  /// The room is empty by default: then the cross stands [gap] after the
  /// title, the way it stood before the room had a value of its own.
  static const closeGapProperty = DuiProperty<TabButton, double?>(
    name: 'closeGap',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The width of the line of the cross of a page that may be closed.
  static const closeStrokeWidthProperty = DuiProperty<TabButton, double>(
    name: 'closeStrokeWidth',
    defaultValue: defaultCloseStrokeWidth,
    affectsPaint: true,
  );

  /// The size of the plate that stands behind the cross under the pointer.
  ///
  /// The plate stands in the middle of the cross and is as wide as this value.
  /// Zero draws no plate.
  static const closeHoverSizeProperty = DuiProperty<TabButton, double>(
    name: 'closeHoverSize',
    defaultValue: defaultCloseHoverSize,
    affectsPaint: true,
  );

  /// The fill of the plate that stands behind the cross under the pointer.
  static const closeHoverColorProperty =
      DuiProperty<TabButton, StateValue<Color>>(
        name: 'closeHoverColor',
        defaultValue: defaultCloseHoverColor,
        affectsPaint: true,
      );

  /// The widest a button may become.
  ///
  /// A title that does not fit the width of the button is cut with an ellipsis
  /// that ends [ellipsisGap] before the cross, and the cross keeps its place
  /// at the end of the button. A button without a limit takes the width of
  /// its title.
  static const maxTabWidthProperty = DuiProperty<TabButton, double?>(
    name: 'maxTabWidth',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The narrowest a button of a page that rests may become.
  ///
  /// The width of a button never drops below this width, so a short title
  /// still stands in a button that can be chosen.
  static const minTabWidthProperty = DuiProperty<TabButton, double?>(
    name: 'minTabWidth',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The narrowest a button of the chosen page may become.
  ///
  /// The chosen page takes this width when the program names one, and the
  /// width of [minTabWidthProperty] when it names none.
  static const selectedMinTabWidthProperty = DuiProperty<TabButton, double?>(
    name: 'selectedMinTabWidth',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between a cut title and the cross of the page.
  ///
  /// The room is the room of a title that was cut: a title that fits keeps the
  /// room of [closeGapProperty].
  static const ellipsisGapProperty = DuiProperty<TabButton, double>(
    name: 'ellipsisGap',
    defaultValue: defaultEllipsisGap,
    affectsMeasure: true,
    affectsPaint: true,
    scale: ScaleKind.spacing,
  );

  /// The radius of the upper corners of the button.
  ///
  /// A tab that is attached to the surface under it rounds its upper corners
  /// only: the lower corners stay square, so the tab flows into the strip it
  /// stands in.
  static const cornerRadiusProperty = DuiProperty<TabButton, double>(
    name: 'cornerRadius',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  /// The radius of the lower corners of the button.
  ///
  /// Zero keeps the lower corners square, which is the tab that is attached to
  /// the strip. A radius here gives a tab that stands free in the strip.
  static const bottomCornerRadiusProperty = DuiProperty<TabButton, double>(
    name: 'bottomCornerRadius',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  /// The fill of the chosen page.
  ///
  /// The chosen tab takes the color of the surface it opens, so the tab and the
  /// surface read as one piece of the window.
  static const selectedFillProperty = DuiProperty<TabButton, StateValue<Color>>(
    name: 'selectedFill',
    defaultValue: StateValue.constant(Color(0x00000000)),
    affectsPaint: true,
  );

  /// The color of the line around the chosen page.
  ///
  /// The line stands inside the edge of the chosen tab and leaves its lower
  /// edge alone when the lower corners are square, so the tab is attached to
  /// the surface under it.
  static const borderColorProperty = DuiProperty<TabButton, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: StateValue.constant(Color(0x00000000)),
    affectsPaint: true,
  );

  /// The width of the line around the chosen page.
  static const borderWidthProperty = DuiProperty<TabButton, double>(
    name: 'borderWidth',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  final _icons = <String, _TabIcon>{};
  bool _pressedOnClose = false;
  bool _isCloseHovered = false;

  /// The hint that shows the whole title of a page whose title is cut.
  late final Tooltip _tooltip = Tooltip(
    text: page.title,
    delay: defaultTooltipDelay,
  );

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

  /// The room between the title of the page and the cross of it.
  ///
  /// The room is [gap] while the program and the theme name none.
  double get closeGap => getValue(closeGapProperty) ?? gap;
  set closeGap(double? value) => setValue(closeGapProperty, value);

  /// The width of the line of the cross of a page that may be closed.
  double get closeStrokeWidth => getValue(closeStrokeWidthProperty);
  set closeStrokeWidth(double value) =>
      setValue(closeStrokeWidthProperty, value);

  /// The size of the plate that stands behind the cross under the pointer.
  double get closeHoverSize => getValue(closeHoverSizeProperty);
  set closeHoverSize(double value) => setValue(closeHoverSizeProperty, value);

  /// The fill of the plate that stands behind the cross under the pointer.
  StateValue<Color> get closeHoverColor => getValue(closeHoverColorProperty);
  set closeHoverColor(StateValue<Color> value) =>
      setValue(closeHoverColorProperty, value);

  /// Whether the pointer stands over the cross of the page.
  bool get isCloseHovered => _isCloseHovered;

  /// The widest the button may become, or null when its title sets the width.
  double? get maxTabWidth => getValue(maxTabWidthProperty);
  set maxTabWidth(double? value) => setValue(maxTabWidthProperty, value);

  /// The narrowest a button of a page that rests may become.
  double? get minTabWidth => getValue(minTabWidthProperty);
  set minTabWidth(double? value) => setValue(minTabWidthProperty, value);

  /// The narrowest a button of the chosen page may become.
  double? get selectedMinTabWidth => getValue(selectedMinTabWidthProperty);
  set selectedMinTabWidth(double? value) =>
      setValue(selectedMinTabWidthProperty, value);

  /// The room between a cut title and the cross of the page.
  double get ellipsisGap => getValue(ellipsisGapProperty);
  set ellipsisGap(double value) => setValue(ellipsisGapProperty, value);

  /// Whether the title of the page is cut to fit the button.
  ///
  /// A title is cut when the button has a [maxTabWidth] and the title does not
  /// fit the room that is left in it. The hint of the button shows the whole
  /// title while the pointer rests on such a button.
  bool get isTruncated => _metrics().isTruncated;

  /// The radius of the upper corners of the button.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  /// The radius of the lower corners of the button.
  double get bottomCornerRadius => getValue(bottomCornerRadiusProperty);
  set bottomCornerRadius(double value) =>
      setValue(bottomCornerRadiusProperty, value);

  /// The fill of the chosen page.
  StateValue<Color> get selectedFill => getValue(selectedFillProperty);
  set selectedFill(StateValue<Color> value) =>
      setValue(selectedFillProperty, value);

  /// The color of the line around the chosen page.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The width of the line around the chosen page.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The fill of the chosen page that fits the state of the button right now.
  Color get resolvedSelectedFill =>
      selectedFill.resolve(state) ?? const Color(0x00000000);

  /// The color of the line around the chosen page that fits the state of the
  /// button right now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ?? const Color(0x00000000);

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
    final metrics = _metrics();
    final layout = _naturalTitleLayout();
    final hasIcon = page.icon.isNotEmpty;
    return Size(
      metrics.width,
      math.max(
            layout.height,
            math.max(hasIcon ? iconSize : 0, page.isClosable ? closeSize : 0),
          ) +
          padding.vertical,
    );
  }

  /// The width of the button and the room its title takes in it.
  ///
  /// The width is the width the content asks for, limited by [maxTabWidth] and
  /// lifted to the least width that fits the state of the page. The title of a
  /// button that was limited is cut, and the room of a cut title ends
  /// [ellipsisGap] before the cross of the page.
  ({double width, double titleRoom, bool isTruncated}) _metrics() {
    final title = _naturalTitleLayout();
    final iconWidth = _iconWidth;
    final closeWidth = page.isClosable ? closeSize + closeGap : 0.0;
    final natural = title.width + iconWidth + closeWidth + padding.horizontal;
    final most = maxTabWidth;
    final isLimited = most != null && natural > most + _epsilon;
    var width = isLimited ? most : natural;
    final least = page.isSelected
        ? (selectedMinTabWidth ?? minTabWidth)
        : minTabWidth;
    if (least != null && width < least) width = least;
    if (!isLimited) {
      return (width: width, titleRoom: double.infinity, isTruncated: false);
    }
    final room =
        width -
        padding.horizontal -
        iconWidth -
        (page.isClosable ? closeSize + ellipsisGap : 0.0);
    return (
      width: width,
      titleRoom: room,
      isTruncated: title.width > room + _epsilon,
    );
  }

  /// The room the icon of the page takes before its title.
  double get _iconWidth => page.icon.isNotEmpty ? iconSize + gap : 0.0;

  @override
  void renderCore(DrawingContext context) {
    final rect = bounds;
    // The chosen page takes the fill of the surface it opens, so the tab and
    // the surface under it read as one piece of the window.
    final fill = isSelected
        ? resolvedSelectedFill
        : (hoverColor.resolve(state) ?? const Color(0x00000000));
    if (fill.alpha != 0) {
      context.drawPath(_shapePath(rect), Paint(fill));
    }
    if (isSelected) {
      final border = resolvedBorderColor;
      if (borderWidth > 0 && border.alpha != 0) {
        context.drawPath(
          _borderPath(rect),
          Paint(border, strokeWidth: borderWidth),
        );
      }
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

    final layout = _titleLayout(_metrics().titleRoom);
    if (layout.width > 0) {
      layout.draw(
        context,
        Point(left, rect.top + (rect.height - layout.height) / 2),
        paint: Paint(color),
      );
    }

    if (page.isClosable) {
      _renderClose(context);
    }

    if (page.isSelected) {
      // The line of the accent stands under the chosen page.
      final underline = underlineColor;
      if (underlineWidth > 0 && underline.alpha != 0) {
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

  /// The shape of the button.
  ///
  /// The upper corners take [cornerRadius] and the lower corners take
  /// [bottomCornerRadius]: a tab that is attached to the strip keeps the lower
  /// corners square.
  Path _shapePath(Rect rect) {
    final limit = math.min(rect.width / 2, rect.height);
    final top = cornerRadius.clamp(0.0, limit);
    final bottom = bottomCornerRadius.clamp(0.0, limit);
    final path = Path()
      ..moveTo(Point(rect.left + top, rect.top))
      ..lineTo(Point(rect.right - top, rect.top));
    if (top > 0) {
      path.quadTo(
        Point(rect.right, rect.top),
        Point(rect.right, rect.top + top),
      );
    }
    path.lineTo(Point(rect.right, rect.bottom - bottom));
    if (bottom > 0) {
      path.quadTo(
        Point(rect.right, rect.bottom),
        Point(rect.right - bottom, rect.bottom),
      );
    }
    path.lineTo(Point(rect.left + bottom, rect.bottom));
    if (bottom > 0) {
      path.quadTo(
        Point(rect.left, rect.bottom),
        Point(rect.left, rect.bottom - bottom),
      );
    }
    path.lineTo(Point(rect.left, rect.top + top));
    if (top > 0) {
      path.quadTo(Point(rect.left, rect.top), Point(rect.left + top, rect.top));
    }
    path.close();
    return path;
  }

  /// The line around the chosen page.
  ///
  /// The line stands inside the edge of the button. A tab that is attached to
  /// the strip has no line along its lower edge, so the tab flows into the
  /// surface under it.
  Path _borderPath(Rect rect) {
    final inset = borderWidth / 2;
    final left = rect.left + inset;
    final right = rect.right - inset;
    final top = rect.top + inset;
    // A tab that is attached to the strip has no line along its lower edge.
    final attached = bottomCornerRadius <= 0;
    final bottom = attached ? rect.bottom : rect.bottom - inset;
    final limit = math.min((right - left) / 2, bottom - top);
    final radius = math.max(0.0, cornerRadius - inset).clamp(0.0, limit);
    final lower = attached
        ? 0.0
        : math.max(0.0, bottomCornerRadius - inset).clamp(0.0, limit);

    final path = Path()..moveTo(Point(left, bottom - lower));
    path.lineTo(Point(left, top + radius));
    if (radius > 0) {
      path.quadTo(Point(left, top), Point(left + radius, top));
    }
    path.lineTo(Point(right - radius, top));
    if (radius > 0) {
      path.quadTo(Point(right, top), Point(right, top + radius));
    }
    path.lineTo(Point(right, bottom - lower));
    if (attached) return path;
    if (lower > 0) {
      path.quadTo(Point(right, bottom), Point(right - lower, bottom));
    }
    path.lineTo(Point(left + lower, bottom));
    if (lower > 0) {
      path.quadTo(Point(left, bottom), Point(left, bottom - lower));
    }
    path.close();
    return path;
  }

  /// The cross of a page that may be closed.
  ///
  /// The cross stands in [_closeRect], and the plate of [closeHoverSize]
  /// stands behind it while the pointer is over the cross itself.
  void _renderClose(DrawingContext context) {
    final rect = _closeRect();
    if (rect.width <= 0 || rect.height <= 0) return;
    if (_isCloseHovered) {
      final plate = closeHoverSize;
      final fill =
          closeHoverColor.resolve(state) ??
          defaultCloseHoverColor.resolve(state) ??
          const Color(0x00000000);
      if (plate > 0 && fill.alpha != 0) {
        final box = Rect.fromLTWH(
          rect.left + (rect.width - plate) / 2,
          rect.top + (rect.height - plate) / 2,
          plate,
          plate,
        );
        context.drawRoundedRect(box, plate / 2, plate / 2, Paint(fill));
      }
    }
    final color =
        closeColor.resolve(state) ??
        defaultCloseColor.resolve(state) ??
        const Color(0xFF5C7080);
    final half = rect.width / 2;
    final center = Point(rect.left + half, rect.top + rect.height / 2);
    final paint = Paint(color, strokeWidth: closeStrokeWidth);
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

  /// The layout of the title of the page in the room the button gives it.
  ///
  /// A title that does not fit the room is cut with an ellipsis at its end.
  TextLayout _titleLayout(double room) => namedTextLayout(
    name: 'tab-button:${page.title}',
    text: page.title,
    fontSize: fontSize,
    maxWidth: room,
    ellipsize: Ellipsize.end,
  );

  /// The layout of the whole title of the page, whatever the room of the
  /// button is.
  TextLayout _naturalTitleLayout() => namedTextLayout(
    name: 'tab-button-title:${page.title}',
    text: page.title,
    fontSize: fontSize,
    maxWidth: double.infinity,
    ellipsize: Ellipsize.none,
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

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    _updateCloseHover(_closeRect().contains(args.position));
  }

  void _pointerLeave(Object sender, PointerEventArgs args) {
    _updateCloseHover(false);
  }

  /// The pointer came over the button.
  ///
  /// The hint of the button holds the whole title of the page, and it comes
  /// only when the title was cut to fit the button.
  void _pointerEnter(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    _tooltip
      ..text = page.title
      ..isEnabled = isTruncated;
  }

  /// The pointer came over the cross of the page or left it.
  void _updateCloseHover(bool value) {
    if (_isCloseHovered == value) return;
    _isCloseHovered = value;
    invalidatePaint();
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
      if (event.property == TabPage.titleProperty) {
        // The hint holds the whole title, so it takes the new one.
        _tooltip.text = page.title;
      }
      invalidateMeasure();
      invalidatePaint();
    }
  }

  @override
  void onUnmounted() {
    _tooltip.hide();
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    _tooltip.detach();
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
    addHandler(UIElement.mouseWheel, _mouseWheel);
  }

  TabView? _view;
  final _buttons = <TabButton>[];
  UIElement? _trailing;
  double _scrollOffset = 0;
  double _contentWidth = 0;
  Rect _stripViewport = Rect.zero;
  Rect _area = Rect.zero;
  bool _followsSelected = false;

  /// The room between the strip of the buttons and the part that is pinned to
  /// the end of the bar.
  static const double defaultTrailingGap = 8;

  /// The width of the fade that stands at an edge of the strip that cuts a
  /// button.
  static const double defaultFadeWidth = 16;

  /// The room that is kept between the chosen button and the edges of the
  /// strip when the strip scrolls to it.
  static const double defaultEnsureVisibleMargin = 16;

  /// The time the strip takes to scroll to the chosen button.
  static const Duration defaultScrollDuration = Duration(milliseconds: 180);

  /// The distance the wheel of the mouse scrolls the strip.
  static const double wheelScrollDistance = 48;

  /// The animation that moves the strip to the chosen button.
  late final ValueAnimation _scrollAnimation = ValueAnimation(
    duration: scrollDuration,
    onChanged: _applyScrollOffset,
  );

  /// The color of the line under the strip of the buttons.
  static const defaultDividerColor = Color(0x26111418);

  /// The color of the line under the strip of the buttons.
  static const dividerColorProperty = DuiProperty<TabBar, Color>(
    name: 'dividerColor',
    defaultValue: defaultDividerColor,
    affectsPaint: true,
  );

  /// The fill of the strip the buttons stand in.
  ///
  /// The strip is the chrome of a window: it takes the color of the base
  /// surface, so the chosen tab stands out of it with the color of the surface
  /// it opens.
  static const backgroundProperty = DuiProperty<TabBar, Color>(
    name: 'background',
    defaultValue: Color(0x00000000),
    affectsPaint: true,
  );

  /// The height the strip never drops below, if the theme gave it one.
  ///
  /// A strip of tabs is as high as the style of the theme says whatever the
  /// height of the titles of the pages is.
  static const minHeightProperty = DuiProperty<TabBar, double?>(
    name: 'minHeight',
    defaultValue: null,
    affectsMeasure: true,
    affectsArrange: true,
  );

  /// The room between the strip of the buttons and the part that is pinned to
  /// the end of the bar.
  ///
  /// The part stands right after the last button while the buttons fit into
  /// the bar. A strip that is wider than the bar leaves the part at the end of
  /// the bar, and this room stands between the end of the bar and the part.
  static const trailingGapProperty = DuiProperty<TabBar, double>(
    name: 'trailingGap',
    defaultValue: defaultTrailingGap,
    affectsMeasure: true,
    affectsArrange: true,
    affectsPaint: true,
    scale: ScaleKind.spacing,
  );

  /// The width of the fade that stands at an edge of the strip that cuts a
  /// button.
  ///
  /// The fade is a gradient that goes from the color of the strip to nothing,
  /// so a button that is cut by the edge of the strip fades into the strip
  /// instead of ending in a hard line. Zero draws no fade.
  static const fadeWidthProperty = DuiProperty<TabBar, double>(
    name: 'fadeWidth',
    defaultValue: defaultFadeWidth,
    affectsPaint: true,
    scale: ScaleKind.spacing,
  );

  /// The color of the fade at the edges of the strip.
  ///
  /// The fade takes the color of the strip itself when no color is named, and
  /// a strip without a color of its own gets no fade: there is nothing to fade
  /// into.
  static const fadeColorProperty = DuiProperty<TabBar, Color?>(
    name: 'fadeColor',
    defaultValue: null,
    affectsPaint: true,
  );

  /// The room that is kept between the chosen button and the edges of the
  /// strip when the strip scrolls to it.
  static const ensureVisibleMarginProperty = DuiProperty<TabBar, double>(
    name: 'ensureVisibleMargin',
    defaultValue: defaultEnsureVisibleMargin,
    affectsArrange: true,
    scale: ScaleKind.spacing,
  );

  /// The time the strip takes to scroll to the chosen button.
  ///
  /// A strip that takes no time jumps to the button at once.
  static const scrollDurationProperty = DuiProperty<TabBar, Duration>(
    name: 'scrollDuration',
    defaultValue: defaultScrollDuration,
  );

  /// The color of the line under the strip of the buttons.
  Color get dividerColor => getValue(dividerColorProperty);
  set dividerColor(Color value) => setValue(dividerColorProperty, value);

  /// The fill of the strip the buttons stand in.
  Color get background => getValue(backgroundProperty);
  set background(Color value) => setValue(backgroundProperty, value);

  /// The room between the strip of the buttons and the pinned part.
  double get trailingGap => getValue(trailingGapProperty);
  set trailingGap(double value) => setValue(trailingGapProperty, value);

  /// The width of the fade at an edge of the strip that cuts a button.
  double get fadeWidth => getValue(fadeWidthProperty);
  set fadeWidth(double value) => setValue(fadeWidthProperty, value);

  /// The color of the fade at the edges of the strip, if the strip has one.
  Color? get fadeColor => getValue(fadeColorProperty);
  set fadeColor(Color? value) => setValue(fadeColorProperty, value);

  /// The color the fades are drawn with, or null when the strip has none.
  Color? get resolvedFadeColor {
    final own = fadeColor;
    if (own != null) return own.alpha == 0 ? null : own;
    final fill = background;
    return fill.alpha == 0 ? null : fill;
  }

  /// The room that is kept between the chosen button and the edges of the
  /// strip.
  double get ensureVisibleMargin => getValue(ensureVisibleMarginProperty);
  set ensureVisibleMargin(double value) =>
      setValue(ensureVisibleMarginProperty, value);

  /// The time the strip takes to scroll to the chosen button.
  Duration get scrollDuration => getValue(scrollDurationProperty);
  set scrollDuration(Duration value) => setValue(scrollDurationProperty, value);

  /// The place the strip of the buttons is scrolled to.
  ///
  /// The strip scrolls when the buttons of the pages are wider than the room
  /// the bar has for them. The value never drops below zero and never goes
  /// beyond [maxScrollOffset].
  double get scrollOffset => _scrollOffset;

  set scrollOffset(double value) {
    _scrollAnimation.stop();
    _applyScrollOffset(value);
  }

  /// The farthest place the strip of the buttons can be scrolled to.
  double get maxScrollOffset =>
      math.max(0.0, _contentWidth - _stripViewport.width).toDouble();

  /// Whether the buttons of the pages are wider than the room of the bar.
  bool get isScrollable => maxScrollOffset > 0;

  /// The room the strip of the buttons is shown in.
  ///
  /// The buttons that stand outside of the room are cut away, so the part that
  /// is pinned to the end of the bar never stands under a button.
  Rect get stripViewport => _stripViewport;

  /// Scrolls the strip of the buttons by the given distance.
  void scrollBy(double distance) => scrollOffset = _scrollOffset + distance;

  /// Scrolls the strip so the given button stands in the room of the strip.
  ///
  /// The button stands [ensureVisibleMargin] away from the edge of the strip
  /// it came from. The strip jumps at once when [animate] is false, and takes
  /// [scrollDuration] to come to the button when it is true.
  void ensureVisible(TabButton button, {bool animate = true}) {
    if (!_buttons.contains(button)) return;
    final viewport = _stripViewport.width;
    if (viewport <= 0) return;
    final start = _contentLeftOf(button);
    final end = start + button.desiredSize.width;
    final margin = ensureVisibleMargin;
    var next = _scrollOffset;
    if (start - margin < _scrollOffset) {
      next = start - margin;
    } else if (end + margin > _scrollOffset + viewport) {
      next = end + margin - viewport;
    }
    next = next.clamp(0.0, maxScrollOffset);
    if (next == _scrollOffset) {
      _scrollAnimation.stop();
      return;
    }
    if (!animate || scrollDuration <= Duration.zero) {
      scrollOffset = next;
      return;
    }
    _scrollAnimation
      ..duration = scrollDuration
      ..animateTo(next, from: _scrollOffset);
  }

  /// Scrolls the strip so the button of the chosen page stands in the room of
  /// the strip.
  void ensureSelectedVisible({bool animate = true}) {
    final page = _view?.selectedPage;
    if (page == null) return;
    for (final button in _buttons) {
      if (!identical(button.page, page)) continue;
      ensureVisible(button, animate: animate);
      return;
    }
  }

  /// The place of the button in the strip, counted from the start of it.
  double _contentLeftOf(TabButton button) {
    var left = 0.0;
    for (final current in _buttons) {
      if (!current.isVisible) continue;
      if (identical(current, button)) return left;
      left += current.desiredSize.width;
    }
    return left;
  }

  /// Moves the strip to the given place and puts the buttons in their places.
  void _applyScrollOffset(double value) {
    final next = value.clamp(0.0, maxScrollOffset);
    if (next == _scrollOffset) return;
    _scrollOffset = next;
    _layoutButtons();
    invalidatePaint();
  }

  /// The wheel of the mouse over the bar scrolls the strip of the buttons.
  void _mouseWheel(Object sender, MouseWheelEventArgs args) {
    if (!isEnabled || !isScrollable) return;
    // The wheel of a real device gives a negative delta when it goes down, so
    // the strip moves toward its end. A wheel that turns sideways scrolls the
    // strip the way it turns.
    final distance = args.deltaX != 0
        ? args.deltaX * wheelScrollDistance
        : -args.deltaY * wheelScrollDistance;
    if (distance == 0) return;
    final before = _scrollOffset;
    scrollOffset = before + distance;
    if (_scrollOffset != before) args.handled = true;
  }

  /// The height the strip never drops below, if the theme gave it one.
  double? get themeMinHeight => getValue(minHeightProperty);
  set themeMinHeight(double? value) => setValue(minHeightProperty, value);

  /// The height the strip never drops below.
  ///
  /// The height of the theme wins over the one that the program gave the strip
  /// when it is the greater of the two, and the most the program allows wins
  /// over both: a theme never stretches a strip beyond the height the program
  /// capped it at.
  @override
  double get minHeight {
    final own = getValue(minHeightProperty);
    final base = super.minHeight;
    final wanted = own != null && own > base ? own : base;
    final most = super.maxHeight;
    return wanted > most ? most : wanted;
  }

  /// The part that stands after the buttons of the pages.
  ///
  /// A program puts the button that opens a new page there, so the button
  /// stands in the strip next to the tabs and takes the height of the strip.
  UIElement? get trailing => _trailing;

  set trailing(UIElement? value) {
    if (identical(_trailing, value)) return;
    if (value?.logicalParent != null) {
      throw StateError('The part already belongs to another parent.');
    }
    final old = _trailing;
    _trailing = value;
    old
      ?..attachToParent(null)
      ..mountTo(null);
    value
      ?..attachToParent(this)
      ..mountTo(window);
    invalidateMeasure();
  }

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
  Iterable<UIElement> get logicalChildren => [
    ..._buttons,
    if (_trailing != null) _trailing!,
  ];

  @override
  void removeChild(UIElement child) {
    if (identical(child, _trailing)) {
      _trailing = null;
      child.attachToParent(null);
      child.mountTo(null);
      invalidateMeasure();
      return;
    }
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
    final trailing = _trailing;
    if (trailing != null && trailing.isVisible) {
      final size = trailing.measure(
        Size(double.infinity, availableSize.height),
      );
      width += size.width;
      height = math.max(height, size.height);
    }
    return Size(width, height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    _area = finalRect;
    final trailing = _trailing;
    final hasTrailing = trailing != null && trailing.isVisible;
    final trailingSize = hasTrailing ? trailing.desiredSize : Size.zero;
    final trailingRoom = hasTrailing ? trailingSize.width + trailingGap : 0.0;
    var content = 0.0;
    for (final button in _buttons) {
      if (!button.isVisible) continue;
      content += button.desiredSize.width;
    }
    _contentWidth = content;
    // A horizontal bar runs from right to left in a tree with the right to
    // left direction, so the first button stands at the right edge.
    final reversed = isRightToLeft;
    // The strip of the buttons takes the room the pinned part leaves: the part
    // stands right after the last button while the buttons fit into the bar,
    // and it stays at the end of the bar when they do not.
    final fits = content + trailingSize.width <= finalRect.width + 0.01;
    final viewportWidth = fits
        ? finalRect.width
        : math.max(0.0, finalRect.width - trailingRoom);
    final viewportLeft = !fits && reversed
        ? finalRect.left + trailingRoom
        : finalRect.left;
    _stripViewport = Rect.fromLTWH(
      viewportLeft,
      finalRect.top,
      viewportWidth,
      finalRect.height,
    );
    _scrollOffset = _scrollOffset.clamp(0.0, maxScrollOffset);
    _layoutButtons();
    if (_followsSelected) {
      // The choice of the view changed, so the strip follows the button of
      // the chosen page.
      _followsSelected = false;
      ensureSelectedVisible();
    }
    if (!hasTrailing) return;
    // The part that stands after the buttons keeps its own height and stands
    // in the middle of the strip.
    final left = fits
        ? (reversed
              ? _stripViewport.right - content - trailingSize.width
              : _stripViewport.left + content)
        : (reversed
              ? finalRect.left + trailingGap
              : finalRect.right - trailingGap - trailingSize.width);
    trailing.arrange(
      Rect.fromLTWH(
        left,
        finalRect.top + (finalRect.height - trailingSize.height) / 2,
        trailingSize.width,
        trailingSize.height,
      ),
    );
  }

  /// Puts every button of a page in its place of the strip.
  ///
  /// The place of a button follows the place the strip is scrolled to, so the
  /// buttons that stand outside of [stripViewport] are cut away when they are
  /// drawn.
  void _layoutButtons() {
    final rect = _area;
    if (rect.width <= 0 || rect.height <= 0) return;
    final viewport = _stripViewport;
    final reversed = isRightToLeft;
    var offset = reversed ? viewport.right : viewport.left;
    for (final button in _buttons) {
      if (!button.isVisible) continue;
      final size = button.desiredSize;
      final left = reversed
          ? offset - size.width + _scrollOffset
          : offset - _scrollOffset;
      button.arrange(Rect.fromLTWH(left, rect.top, size.width, rect.height));
      offset += reversed ? -size.width : size.width;
    }
  }

  @override
  void renderCore(DrawingContext context) {
    final rect = bounds;
    final fill = background;
    if (fill.alpha != 0) {
      context.drawRect(rect, Paint(fill));
    }
    // The line under the strip of the buttons comes first: the chosen tab
    // takes the color of the surface it opens and covers the line under it, so
    // the tab and the surface read as one piece of the window.
    final color = dividerColor;
    if (color.alpha != 0) {
      context.drawLine(
        Point(rect.left, rect.bottom - 1),
        Point(rect.right, rect.bottom - 1),
        Paint(color),
      );
    }
    // The buttons of the pages stand in the strip, and the strip cuts away the
    // buttons that do not fit into it.
    context.pushClipRect(_stripViewport);
    try {
      for (final button in _buttons) {
        button.render(context);
      }
    } finally {
      context.popClip();
    }
    _renderFades(context);
    _trailing?.render(context);
  }

  /// The fades that stand at the edges of the strip that cut a button.
  ///
  /// A fade is a gradient of the color of the strip that goes from nothing to
  /// the color of the strip, so a button that is cut by the edge of the strip
  /// fades into the strip.
  void _renderFades(DrawingContext context) {
    final color = resolvedFadeColor;
    final width = fadeWidth;
    final viewport = _stripViewport;
    if (color == null || width <= 0) return;
    if (viewport.width <= 0 || viewport.height <= 0) return;
    if (_contentWidth - viewport.width <= 0.01) return;
    if (_scrollOffset > 0.01) {
      context.drawRect(
        Rect.fromLTWH(viewport.left, viewport.top, width, viewport.height),
        _fadePaint(
          Point(viewport.left + width, viewport.top),
          Point(viewport.left, viewport.top),
          color,
        ),
      );
    }
    if (_scrollOffset + viewport.width < _contentWidth - 0.01) {
      context.drawRect(
        Rect.fromLTWH(
          viewport.right - width,
          viewport.top,
          width,
          viewport.height,
        ),
        _fadePaint(
          Point(viewport.right - width, viewport.top),
          Point(viewport.right, viewport.top),
          color,
        ),
      );
    }
  }

  /// The paint of a fade that goes from nothing inside the strip to the color
  /// of the strip at the edge that cuts a button.
  Paint _fadePaint(Point from, Point to, Color color) => Paint(
    const Color(0x00000000),
    gradient: LinearGradient(
      from: from,
      to: to,
      colors: [color.withAlpha(0), color],
    ),
  );

  @override
  UIElement? hitTestCore(Point position) {
    final trailing = _trailing;
    final hit = trailing?.hitTest(position);
    if (hit != null) return hit;
    // A button that stands outside of the strip is cut away, so the pointer
    // does not reach it.
    if (!_stripViewport.contains(position)) return null;
    for (final button in _buttons.toList().reversed) {
      final hit = button.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  /// The choice of the view changed.
  void _viewChanged(TabView view, TabPage? oldPage, TabPage? newPage) {
    // The strip follows the button of the chosen page at the next layout.
    _followsSelected = true;
    invalidateArrange();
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

    // The buttons are new, so the strip follows the chosen page again.
    _followsSelected = true;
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
    _trailing?.mountTo(window);
    super.onMounted();
  }

  @override
  void onUnmounted() {
    _scrollAnimation.stop();
    for (final button in _buttons) {
      button.mountTo(null);
    }
    _trailing?.mountTo(null);
    super.onUnmounted();
  }

  @override
  void onDisposed() {
    _scrollAnimation.dispose();
    for (final button in _buttons) {
      button.attachToParent(null);
      button.mountTo(null);
    }
    _buttons.clear();
    _trailing
      ?..attachToParent(null)
      ..mountTo(null);
    _trailing = null;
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
