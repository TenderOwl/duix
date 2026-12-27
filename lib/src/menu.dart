import 'dart:collection';
import 'dart:math' as math;

import 'command.dart';
import 'control_look.dart';
import 'control_template.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'hotkey.dart';
import 'observable.dart';
import 'path.dart';
import 'popup.dart';
import 'properties.dart';
import 'semantics.dart';
import 'state_value.dart';
import 'templated_control.dart';
import 'text_layout.dart';
import 'text_rendering.dart';
import 'ui_element.dart';

/// A row of a menu.
///
/// The row shows the text of the item, the mark of its state and the text of
/// the hotkey at its end. A separator is a row that draws a line between the
/// items and takes no action.
///
/// The row does not take the focus: the menu keeps it, so the keyboard walks
/// through the items of the menu.
final class MenuItem extends TemplatedControl with TextRendering {
  MenuItem({
    String text = '',
    String hotkey = '',
    Command? command,
    bool isCheckable = false,
    bool isChecked = false,
    bool isSeparator = false,
    double fontSize = 14,
    void Function(MenuItem item)? onClick,
    super.templateProperty,
  }) {
    // The listener of the properties comes first, so the row hears about the
    // command that it takes right away.
    addPropertyListener(_propertyChanged);
    setValue(textProperty, text);
    setValue(hotkeyProperty, hotkey);
    if (command != null) setValue(commandProperty, command);
    setValue(isCheckableProperty, isCheckable);
    setValue(isCheckedProperty, isChecked);
    setValue(isSeparatorProperty, isSeparator);
    setValue(fontSizeProperty, fontSize);
    if (onClick != null) addClickHandler(onClick);
  }

  /// The text of a row that rests.
  static const defaultText = '';

  /// The text of the hotkey of a row that rests.
  static const defaultHotkey = '';

  /// The size of the font of a row that rests.
  static const defaultFontSize = 14.0;

  /// The color of the text of a row that rests.
  static const defaultColor = StateValue.constant(Color(0xFF000000));

  /// The color of the background of the row that stands out.
  static const defaultHighlightColor = StateValue.constant(Color(0x33007AFF));

  /// The color of the line of a separator.
  static const defaultSeparatorColor = Color(0xFFC8C8CC);

  /// The room at the start and at the end of a row that rests.
  static const double defaultItemPadding = 8;

  /// The room the mark of the state of the row takes.
  static const double defaultCheckWidth = 16;

  /// The room between the mark of the state of the row and the text of it.
  static const double defaultCheckGap = 4;

  /// The room between the text of the row and the text of the hotkey.
  static const double defaultHotkeyGap = 12;

  /// The least height of a row.
  static const double rowHeight = 22;

  /// The thickness of the line of a separator.
  static const double separatorThickness = 1;

  /// The room above and below the line of a separator.
  static const double separatorMargin = 4;

  /// The text of the row.
  static const textProperty = DuiProperty<MenuItem, String>(
    name: 'text',
    defaultValue: defaultText,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The text of the hotkey of the row.
  ///
  /// The text of the hotkey stands at the end of the row, so a program writes
  /// it the way it reads on the screen.
  static const hotkeyProperty = DuiProperty<MenuItem, String>(
    name: 'hotkey',
    defaultValue: defaultHotkey,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// Whether the row shows the state of the item.
  static const isCheckableProperty = DuiProperty<MenuItem, bool>(
    name: 'isCheckable',
    defaultValue: false,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// Whether the state of the item is on.
  static const isCheckedProperty = DuiProperty<MenuItem, bool>(
    name: 'isChecked',
    defaultValue: false,
    affectsPaint: true,
  );

  /// Whether the row is a line between the items.
  static const isSeparatorProperty = DuiProperty<MenuItem, bool>(
    name: 'isSeparator',
    defaultValue: false,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The size of the font of the text of the row.
  static const fontSizeProperty = DuiProperty<MenuItem, double>(
    name: 'fontSize',
    defaultValue: defaultFontSize,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The color of the text of the row.
  ///
  /// The value holds the color of the text in every state of the row, so a
  /// theme can tell how the text looks under the pointer.
  static const colorProperty = DuiProperty<MenuItem, StateValue<Color>>(
    name: 'color',
    defaultValue: defaultColor,
    affectsPaint: true,
  );

  /// The color of the background of the row that stands out.
  ///
  /// The value holds the color of the background in every state of the row.
  static const highlightColorProperty =
      DuiProperty<MenuItem, StateValue<Color>>(
        name: 'highlightColor',
        defaultValue: defaultHighlightColor,
        affectsPaint: true,
      );

  /// The color of the line of a separator.
  static const separatorColorProperty = DuiProperty<MenuItem, Color>(
    name: 'separatorColor',
    defaultValue: defaultSeparatorColor,
    affectsPaint: true,
  );

  /// The width of the column the mark of the state of the row stands in.
  ///
  /// Every row keeps the column, whether it shows a mark or not, so the text
  /// of every row of a menu stands on one line.
  static const checkWidthProperty = DuiProperty<MenuItem, double>(
    name: 'checkWidth',
    defaultValue: defaultCheckWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between the mark of the state of the row and the text of it.
  static const checkGapProperty = DuiProperty<MenuItem, double>(
    name: 'checkGap',
    defaultValue: defaultCheckGap,
    affectsPaint: true,
  );

  /// The radius of the corners of the plate that stands behind the row under
  /// the pointer.
  ///
  /// Zero draws the plate as a plain rectangle that fills the whole row.
  static const highlightRadiusProperty = DuiProperty<MenuItem, double>(
    name: 'highlightRadius',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  /// The room between the row and the plate that stands behind it.
  ///
  /// The plate stands inside the row, so the radius of the plate and the
  /// radius of the menu stay concentric.
  static const highlightInsetProperty = DuiProperty<MenuItem, double>(
    name: 'highlightInset',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  /// The room at the start and at the end of the row.
  ///
  /// The room stands between the edge of the row and the column of the mark of
  /// its state, so the text of a row of a menu that keeps no column starts at
  /// the edge of the row plus this room.
  static const itemPaddingProperty = DuiProperty<MenuItem, double>(
    name: 'itemPadding',
    defaultValue: defaultItemPadding,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room between the text of the row and the text of the hotkey.
  ///
  /// The menu takes the widest text and the widest hotkey of its rows, so the
  /// room between them is never less than this value.
  static const hotkeyGapProperty = DuiProperty<MenuItem, double>(
    name: 'hotkeyGap',
    defaultValue: defaultHotkeyGap,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The room at the start and at the end of the line of a separator.
  ///
  /// Zero draws the line from edge to edge of the row. A theme that keeps the
  /// line inside the menu gives it the room of [itemPaddingProperty], so the
  /// line starts where the text of the rows starts.
  static const separatorInsetProperty = DuiProperty<MenuItem, double>(
    name: 'separatorInset',
    defaultValue: 0.0,
    affectsPaint: true,
  );

  final _clickHandlers = <void Function(MenuItem item)>[];
  bool _isHighlighted = false;
  double? _menuCheckColumn;
  WindowHost? _hotkeyHost;
  String? _hotkeyFromCommand;

  /// The command of the row.
  ///
  /// A row with a command runs the command when it is chosen, and it is
  /// disabled while the command cannot run. The command is the action of the
  /// row: the handlers of the click of the row do not run then.
  static const commandProperty = DuiProperty<MenuItem, Command?>(
    name: 'command',
    defaultValue: null,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The command of the row.
  ///
  /// A row with a command runs the command when it is chosen, and it is
  /// disabled while the command cannot run. The command is the action of the
  /// row: the handlers of the click of the row do not run then.
  ///
  /// The state of a row with a state belongs to the program: the command
  /// changes it, and the row shows it.
  Command? get command => getValue(commandProperty);
  set command(Command? value) => setValue(commandProperty, value);

  /// The template of the row.
  static const templateProperty =
      DuiProperty<MenuItem, ControlTemplate<MenuItem>?>(
        name: 'template',
        defaultValue: null,
        affectsMeasure: true,
        affectsPaint: true,
      );

  /// The text of the row.
  String get text => getValue<String>(textProperty);
  set text(String value) => setValue(textProperty, value);

  /// The text of the hotkey of the row.
  String get hotkey => getValue<String>(hotkeyProperty);
  set hotkey(String value) => setValue(hotkeyProperty, value);

  /// Whether the row shows the state of the item.
  bool get isCheckable => getValue<bool>(isCheckableProperty);
  set isCheckable(bool value) => setValue(isCheckableProperty, value);

  /// Whether the state of the item is on.
  bool get isChecked => getValue<bool>(isCheckedProperty);
  set isChecked(bool value) => setValue(isCheckedProperty, value);

  /// Whether the row is a line between the items.
  bool get isSeparator => getValue<bool>(isSeparatorProperty);
  set isSeparator(bool value) => setValue(isSeparatorProperty, value);

  /// The size of the font of the text of the row.
  double get fontSize => getValue<double>(fontSizeProperty);
  set fontSize(double value) => setValue(fontSizeProperty, value);

  /// The color of the text of the row.
  StateValue<Color> get color => getValue<StateValue<Color>>(colorProperty);
  set color(StateValue<Color> value) => setValue(colorProperty, value);

  /// The color of the text that fits the state of the row right now.
  Color get resolvedColor =>
      color.resolve(state) ??
      defaultColor.resolve(state) ??
      const Color(0xFF000000);

  /// The color of the background of the row that stands out.
  StateValue<Color> get highlightColor =>
      getValue<StateValue<Color>>(highlightColorProperty);
  set highlightColor(StateValue<Color> value) =>
      setValue(highlightColorProperty, value);

  /// The color of the background of the row that fits the state of the row
  /// right now.
  Color get resolvedHighlightColor =>
      highlightColor.resolve(state) ??
      defaultHighlightColor.resolve(state) ??
      const Color(0x33007AFF);

  /// The color of the line of a separator.
  Color get separatorColor => getValue<Color>(separatorColorProperty);
  set separatorColor(Color value) => setValue(separatorColorProperty, value);

  /// The width of the column the mark of the state of the row stands in.
  double get checkWidth => getValue(checkWidthProperty);
  set checkWidth(double value) => setValue(checkWidthProperty, value);

  /// The room between the mark of the state of the row and the text of it.
  double get checkGap => getValue(checkGapProperty);
  set checkGap(double value) => setValue(checkGapProperty, value);

  /// The radius of the corners of the plate that stands behind the row under
  /// the pointer.
  double get highlightRadius => getValue(highlightRadiusProperty);
  set highlightRadius(double value) => setValue(highlightRadiusProperty, value);

  /// The room between the row and the plate that stands behind it.
  double get highlightInset => getValue(highlightInsetProperty);
  set highlightInset(double value) => setValue(highlightInsetProperty, value);

  /// The room at the start and at the end of the row.
  double get itemPadding => getValue(itemPaddingProperty);
  set itemPadding(double value) => setValue(itemPaddingProperty, value);

  /// The room between the text of the row and the text of the hotkey.
  double get hotkeyGap => getValue(hotkeyGapProperty);
  set hotkeyGap(double value) => setValue(hotkeyGapProperty, value);

  /// The room at the start and at the end of the line of a separator.
  double get separatorInset => getValue(separatorInsetProperty);
  set separatorInset(double value) => setValue(separatorInsetProperty, value);

  /// The width of the column the mark of the state of the row stands in.
  ///
  /// A row that stands alone keeps [checkWidth]. A row of a menu takes the
  /// column that the menu keeps for the marks of its rows: the menu keeps no
  /// column while none of its rows shows a mark, so the text of a menu without
  /// marks stands at the edge of the row plus [itemPadding].
  double get resolvedCheckWidth => _menuCheckColumn ?? checkWidth;

  /// Takes the width of the column that the menu keeps for the marks of its
  /// rows.
  ///
  /// The menu calls it before it measures, arranges and draws its rows, so the
  /// rows of a menu agree with each other.
  void applyCheckColumn(double width) {
    if (_menuCheckColumn == width) return;
    _menuCheckColumn = width;
    invalidateMeasure();
    invalidatePaint();
  }

  /// The width of the text of the row.
  double get textWidth => _textLayoutFor(text).width;

  /// The width of the text of the hotkey of the row.
  double get hotkeyTextWidth =>
      hotkey.isEmpty ? 0.0 : _hotkeyLayoutFor(hotkey).width;

  /// Whether the row stands out.
  ///
  /// The menu marks the row that stands out: the row under the pointer or the
  /// row that the keyboard walks to.
  bool get isHighlighted => _isHighlighted;
  set isHighlighted(bool value) {
    if (_isHighlighted == value) return;
    _isHighlighted = value;
    invalidatePaint();
  }

  /// The template of the row.
  @override
  ControlTemplate<MenuItem>? get template =>
      super.template as ControlTemplate<MenuItem>?;

  /// Adds a handler that runs when the item is chosen.
  void addClickHandler(void Function(MenuItem item) handler) =>
      _clickHandlers.add(handler);

  /// Removes a handler that runs when the item is chosen.
  void removeClickHandler(void Function(MenuItem item) handler) =>
      _clickHandlers.remove(handler);

  /// Chooses the item.
  ///
  /// An item with a state changes it, and the handlers of the item run. A
  /// separator and an item that cannot be used take no action. An item with a
  /// command runs the command, and the state of it belongs to the program.
  void activate() {
    if (isSeparator || !isEnabled) return;
    final command = this.command;
    if (command != null) {
      // The command is the action of the row, and it keeps the state of the
      // row: the program changes it, and the row shows it.
      command.execute();
      return;
    }
    if (isCheckable) isChecked = !isChecked;
    for (final handler in List<void Function(MenuItem item)>.of(
      _clickHandlers,
    )) {
      handler(this);
    }
  }

  /// The row can be used while the command of it can run.
  ///
  /// A row without a command keeps the state that the program gave it.
  @override
  bool get isEnabled => super.isEnabled && (command?.canExecute ?? true);

  /// The row hears about the change of a property of it.
  void _propertyChanged(PropertyChangedEvent event) {
    if (identical(event.property, hotkeyProperty)) {
      final text = event.newValue as String?;
      if (text != _hotkeyFromCommand) {
        // The program wrote the text of the hotkey, so the row keeps its
        // hands off it.
        _hotkeyFromCommand = null;
      }
      return;
    }
    if (identical(event.property, commandProperty)) {
      _commandChanged(event.oldValue as Command?, event.newValue as Command?);
    }
  }

  /// The row took another command.
  void _commandChanged(Command? oldCommand, Command? newCommand) {
    oldCommand?.removeListener(_commandStateChanged);
    newCommand?.addListener(_commandStateChanged);
    _commandStateChanged();
    _updateHotkeyText();
  }

  /// The state of the command changed, so the row changes its state.
  void _commandStateChanged() {
    invalidatePaint();
    applyDisabledClass();
  }

  @override
  void onMounted() {
    super.onMounted();
    _watchHotkeys();
  }

  /// The row watches the hotkeys of its window.
  void _watchHotkeys() {
    final host = window;
    if (host == null) return;
    _hotkeyHost = host;
    host.addHotkeyListener(_hotkeysChanged);
    _updateHotkeyText();
  }

  /// The row stops watching the hotkeys of its window.
  void _unwatchHotkeys() {
    _hotkeyHost?.removeHotkeyListener(_hotkeysChanged);
    _hotkeyHost = null;
  }

  /// The hotkeys of the window changed, so the text of the row changes.
  void _hotkeysChanged() => _updateHotkeyText();

  /// The hotkey of the command, if the command has one.
  ///
  /// The window looks at its own registry and at the registry of the
  /// application then.
  Hotkey? _hotkeyOf(Command command) {
    final host = _hotkeyHost;
    if (host == null) return null;
    return host.hotkeys.hotkeyFor(command) ??
        host.applicationHotkeys?.hotkeyFor(command);
  }

  /// The text of the hotkey of the command, when the row shows it.
  ///
  /// The row shows the hotkey that really runs its command. A program that
  /// wrote the text of the hotkey keeps it: the row touches the text only
  /// while the text is its own.
  void _updateHotkeyText() {
    final command = this.command;
    if (command == null) {
      if (_hotkeyFromCommand != null) {
        _hotkeyFromCommand = null;
        setValue(hotkeyProperty, '');
      }
      return;
    }
    final text = _hotkeyOf(command)?.label ?? '';
    if (_hotkeyFromCommand == null) {
      // The program wrote the text of the hotkey, so the row keeps it.
      if (hotkey.isNotEmpty) return;
    }
    if (text == _hotkeyFromCommand) return;
    _hotkeyFromCommand = text;
    setValue(hotkeyProperty, text);
  }

  /// The row does not take the focus: the menu keeps it.
  @override
  bool get isFocusable => false;

  @override
  String get semanticsName => text;

  @override
  SemanticsRole get semanticsRole =>
      isSeparator ? SemanticsRole.separator : SemanticsRole.menuItem;

  @override
  SemanticsState get semanticsState => SemanticsState(
    focused: false,
    disabled: !isEnabled,
    checked: isCheckable && isChecked,
  );

  @override
  Size measureContentCore(Size availableSize) {
    if (isSeparator) {
      return Size(0, separatorThickness + separatorMargin * 2);
    }
    final textLayout = _textLayoutFor(text);
    final hotkeyLayout = _hotkeyLayoutFor(hotkey);
    final hotkeyWidth = hotkey.isEmpty ? 0.0 : hotkeyLayout.width;
    final width =
        itemPadding * 2 +
        resolvedCheckWidth +
        textLayout.width +
        (hotkeyWidth > 0 ? hotkeyGap + hotkeyWidth : 0);
    final height = math.max(textLayout.height, hotkeyLayout.height);
    return Size(width, math.max(height + itemPadding, rowHeight));
  }

  @override
  void renderContentCore(DrawingContext context) {
    if (isSeparator) {
      _renderSeparator(context);
      return;
    }
    if (isHighlighted) {
      _renderHighlight(context);
    }
    if (isCheckable && isChecked) {
      _renderCheck(context);
    }
    final textLayout = _textLayoutFor(text);
    final paint = Paint(resolvedColor);
    final textLeft = bounds.left + itemPadding + resolvedCheckWidth;
    textLayout.draw(
      context,
      Point(textLeft, bounds.top + (bounds.height - textLayout.height) / 2),
      paint: paint,
    );
    if (hotkey.isEmpty) return;
    final hotkeyLayout = _hotkeyLayoutFor(hotkey);
    hotkeyLayout.draw(
      context,
      Point(
        bounds.right - itemPadding - hotkeyLayout.width,
        bounds.top + (bounds.height - hotkeyLayout.height) / 2,
      ),
      paint: Paint(resolvedColor, opacity: 0.6),
    );
  }

  /// Draws the plate that stands behind the row under the pointer.
  ///
  /// The plate stands inside the row, so its corners stay concentric with the
  /// corners of the menu.
  void _renderHighlight(DrawingContext context) {
    final inset = highlightInset;
    final rect = Rect.fromLTWH(
      bounds.left + inset,
      bounds.top + inset,
      math.max(0.0, bounds.width - inset * 2),
      math.max(0.0, bounds.height - inset * 2),
    );
    if (rect.width <= 0 || rect.height <= 0) return;
    final radius = highlightRadius;
    final paint = Paint(resolvedHighlightColor);
    if (radius > 0) {
      context.drawRoundedRect(rect, radius, radius, paint);
      return;
    }
    context.drawRect(rect, paint);
  }

  /// Draws the mark of the state of the item.
  void _renderCheck(DrawingContext context) {
    final rect = checkRect;
    if (rect.width <= 0 || rect.height <= 0) return;
    context.drawPath(_checkMark(rect), Paint(resolvedColor, strokeWidth: 2));
  }

  /// The room the mark of the state of the item takes.
  ///
  /// The mark stands at the start of its column, and the room between the mark
  /// and the text of the row is [checkGap]. The mark takes no room while the
  /// menu keeps no column for the marks.
  Rect get checkRect {
    final column = resolvedCheckWidth;
    if (column <= 0) return Rect.zero;
    final box = math.max(0.0, column - checkGap);
    final size = math.min(box, math.max(0.0, bounds.height - 8));
    final left = bounds.left + itemPadding + (box - size) / 2;
    final top = bounds.top + (bounds.height - size) / 2;
    return Rect.fromLTWH(left, top, size, size);
  }

  /// The path of the mark of the state of the item.
  Path _checkMark(Rect box) {
    return Path()
      ..moveTo(Point(box.left + box.width * 0.24, box.top + box.height * 0.52))
      ..lineTo(Point(box.left + box.width * 0.44, box.top + box.height * 0.72))
      ..lineTo(Point(box.left + box.width * 0.78, box.top + box.height * 0.28));
  }

  /// Draws the line of a separator.
  ///
  /// The line stands [separatorMargin] below the top of the row and keeps
  /// [separatorInset] from the edges of the row.
  void _renderSeparator(DrawingContext context) {
    final inset = separatorInset;
    final left = bounds.left + inset;
    final right = bounds.right - inset;
    if (right <= left) return;
    final top = bounds.top + separatorMargin;
    context.drawLine(
      Point(left, top),
      Point(right, top),
      Paint(separatorColor, strokeWidth: separatorThickness),
    );
  }

  TextLayout _textLayoutFor(String value) =>
      textLayout(text: value, fontSize: fontSize, maxWidth: double.infinity);

  TextLayout _hotkeyLayoutFor(String value) => namedTextLayout(
    name: 'hotkey',
    text: value,
    fontSize: fontSize,
    maxWidth: double.infinity,
  );

  @override
  void onUnmounted() {
    _unwatchHotkeys();
    releaseTextLayout();
    super.onUnmounted();
  }

  @override
  void onDisposed() => releaseTextLayout();
}

/// The handler of a menu that runs when an item is chosen.
typedef MenuItemActivatedHandler = void Function(MenuItem item);

/// The handler of a menu that runs when the menu is closed.
typedef MenuClosedHandler = void Function();

/// A list of the items of a menu.
///
/// The menu shows the items one under another and walks through them with the
/// keyboard. The item that stands out is the item under the pointer or the
/// item that the keyboard came to.
final class Menu extends TemplatedControl
    with ControlLookMixin<Menu>
    implements PopupSurface {
  Menu({Iterable<MenuItem> items = const []}) {
    for (final item in items) {
      add(item);
    }
    addHandler(UIElement.pointerDown, _pointerDown);
    addHandler(UIElement.pointerMove, _pointerMove);
    addHandler(UIElement.keyDown, _keyDown);
  }

  /// The look of the panel of the menu.
  ///
  /// The look says how the theme paints the body: the gradient of the fill,
  /// the shine on it and the shadow under it.
  static const lookProperty = DuiProperty<Menu, StateValue<ControlLook>>(
    name: 'look',
    defaultValue: StateValue.constant(ControlLook()),
    affectsPaint: true,
  );

  @override
  DuiProperty<Menu, StateValue<ControlLook>> get lookPropertyOf => lookProperty;

  /// The color of the background of a menu that rests.
  static const defaultBackground = StateValue.constant(Color(0xFFFFFFFF));

  /// The color of the frame of a menu that rests.
  static const defaultBorderColor = StateValue.constant(Color(0xFFC8C8CC));

  /// The width of the frame of a menu that rests.
  static const defaultBorderWidth = 1.0;

  /// The radius of the corners of the frame of a menu that rests.
  static const defaultCornerRadius = 5.0;

  /// The smoothing of the corners of a menu that rests.
  static const defaultCornerSmoothing = 0.0;

  /// The space between the frame of the menu and its items.
  static const double innerGap = 4;

  /// The background of the menu.
  ///
  /// The value holds the background in every state of the menu, so a theme can
  /// tell how the menu looks under the pointer.
  static const backgroundProperty = DuiProperty<Menu, StateValue<Color>>(
    name: 'background',
    defaultValue: defaultBackground,
    affectsPaint: true,
  );

  /// The color of the frame of the menu.
  ///
  /// The value holds the color of the frame in every state of the menu.
  static const borderColorProperty = DuiProperty<Menu, StateValue<Color>>(
    name: 'borderColor',
    defaultValue: defaultBorderColor,
    affectsPaint: true,
  );

  /// The width of the frame of the menu.
  static const borderWidthProperty = DuiProperty<Menu, double>(
    name: 'borderWidth',
    defaultValue: defaultBorderWidth,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The radius of the corners of the frame of the menu.
  static const cornerRadiusProperty = DuiProperty<Menu, double>(
    name: 'cornerRadius',
    defaultValue: defaultCornerRadius,
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The smoothing of the corners of the frame of the menu.
  ///
  /// A corner with a radius is a quarter of a circle, and the bend of the
  /// curve jumps at the place where the curve meets the side of the menu. A
  /// bigger smoothing makes the corner a curve that goes on without a break
  /// in its bend, the way the squircle of Figma does it.
  ///
  /// The value is a number from zero to one: zero keeps the quarter of a
  /// circle, and one makes the corner a curve that is made of curves alone.
  static const cornerSmoothingProperty = DuiProperty<Menu, double>(
    name: 'cornerSmoothing',
    defaultValue: defaultCornerSmoothing,
    affectsPaint: true,
  );

  late final _items = _MenuItems(this);
  final _activatedHandlers = <MenuItemActivatedHandler>[];
  final _closedHandlers = <MenuClosedHandler>[];
  MenuItem? _highlighted;

  /// The background of the menu.
  StateValue<Color> get background => getValue(backgroundProperty);
  set background(StateValue<Color> value) =>
      setValue(backgroundProperty, value);

  /// The background of the menu that fits the state of the menu right now.
  Color get resolvedBackground =>
      background.resolve(state) ??
      defaultBackground.resolve(state) ??
      const Color(0xFFFFFFFF);

  /// The color of the frame of the menu.
  StateValue<Color> get borderColor => getValue(borderColorProperty);
  set borderColor(StateValue<Color> value) =>
      setValue(borderColorProperty, value);

  /// The color of the frame of the menu that fits the state of the menu right
  /// now.
  Color get resolvedBorderColor =>
      borderColor.resolve(state) ??
      defaultBorderColor.resolve(state) ??
      const Color(0xFFC8C8CC);

  /// The width of the frame of the menu.
  double get borderWidth => getValue(borderWidthProperty);
  set borderWidth(double value) => setValue(borderWidthProperty, value);

  /// The fill of the surface of the menu.
  @override
  Color get surfaceColor => resolvedBackground;

  /// The color of the frame of the surface of the menu.
  @override
  Color get surfaceBorderColor => resolvedBorderColor;

  /// The width of the frame of the surface of the menu.
  @override
  double get surfaceBorderWidth => borderWidth;

  /// The radius of the corners of the frame of the menu.
  double get cornerRadius => getValue(cornerRadiusProperty);
  set cornerRadius(double value) => setValue(cornerRadiusProperty, value);

  @override
  DuiProperty<dynamic, double>? get cornerRadiusPropertyOf =>
      cornerRadiusProperty;

  /// The radius of the corners of the menu that is concentric with the
  /// surface the menu stands in.
  double get resolvedCornerRadius => resolveCornerRadius(cornerRadiusProperty);

  /// The smoothing of the corners of the menu.
  double get cornerSmoothing => getValue(cornerSmoothingProperty);
  set cornerSmoothing(double value) => setValue(cornerSmoothingProperty, value);

  /// The smoothing of the corners that the menu really has.
  ///
  /// The smoothing of a menu without a radius of its own is nothing, for a
  /// corner that is not there cannot be smooth.
  double get resolvedCornerSmoothing {
    if (resolvedCornerRadius <= 0) return 0;
    return cornerSmoothing.clamp(0.0, 1.0);
  }

  @override
  EdgeInsets get contentInsets => const EdgeInsets.all(innerGap);

  /// The items of the menu.
  List<MenuItem> get items => _items;

  /// Whether the menu keeps the column of the marks of the states of its rows.
  ///
  /// The menu keeps the column while at least one of its rows shows the state
  /// of its item, so the text of every row stands on one line. A menu without
  /// such a row keeps no column: its rows start their text at the edge of the
  /// row plus the room of the row, the way a menu of a desktop does.
  bool get keepsCheckColumn => _items.any((item) => item.isCheckable);

  /// The item that stands out.
  MenuItem? get highlightedItem => _highlighted;

  /// The item under the position, if there is one.
  MenuItem? itemAt(Point position) {
    for (final item in _items) {
      if (item.bounds.contains(position)) return item;
    }
    return null;
  }

  /// Adds an item to the end of the menu.
  void add(MenuItem item) => _items.add(item);

  /// Puts an item into the menu at the given place.
  void insert(int index, MenuItem item) => _items.insert(index, item);

  /// Takes an item out of the menu.
  void remove(MenuItem item) => _items.remove(item);

  /// Takes the item at the given place out of the menu.
  void removeAt(int index) => _items.removeAt(index);

  /// Takes every item out of the menu.
  void clear() => _items.clear();

  /// Marks the item that stands out.
  ///
  /// The item under the pointer and the item that the keyboard came to stand
  /// out. An item that cannot be used and a separator never stand out.
  void highlight(MenuItem? item) {
    final next = item != null && item.isEnabled && !item.isSeparator
        ? item
        : null;
    if (identical(_highlighted, next)) return;
    _highlighted?.isHighlighted = false;
    _highlighted = next;
    next?.isHighlighted = true;
    invalidatePaint();
  }

  /// Adds a handler that runs when an item is chosen.
  void addItemActivatedHandler(MenuItemActivatedHandler handler) =>
      _activatedHandlers.add(handler);

  /// Removes a handler that runs when an item is chosen.
  void removeItemActivatedHandler(MenuItemActivatedHandler handler) =>
      _activatedHandlers.remove(handler);

  /// Adds a handler that runs when the menu is closed.
  void addClosedHandler(MenuClosedHandler handler) =>
      _closedHandlers.add(handler);

  /// Removes a handler that runs when the menu is closed.
  void removeClosedHandler(MenuClosedHandler handler) =>
      _closedHandlers.remove(handler);

  /// Closes the menu.
  ///
  /// The menu tells the owner of the menu that it is closed, so the popup
  /// layer can take the menu away.
  void close() {
    for (final handler in List<MenuClosedHandler>.of(_closedHandlers)) {
      handler();
    }
  }

  /// The menu keeps the focus, so the keyboard walks through its items.
  @override
  bool get isFocusable => true;

  /// The menu takes the press state of the pointer.
  @override
  bool get handlesPointerPress => true;

  @override
  Iterable<UIElement> get logicalChildren => _items;

  @override
  SemanticsRole get semanticsRole => SemanticsRole.menu;

  @override
  void removeChild(UIElement child) {
    for (final item in List<MenuItem>.of(_items)) {
      if (identical(item, child)) {
        _items.remove(item);
        return;
      }
    }
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    focus();
    highlight(itemAt(args.position));
  }

  void _pointerMove(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    highlight(itemAt(args.position));
  }

  @override
  void onReleased(PointerEventArgs args) {
    if (!isEnabled) return;
    final item = itemAt(args.position);
    if (item == null || !identical(item, _highlighted)) return;
    _activate(item);
    args.handled = true;
  }

  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isEnabled || args.primaryShortcutPressed) return;
    switch (args.key) {
      case 'up':
        _moveHighlight(-1);
      case 'down':
        _moveHighlight(1);
      case 'home':
        _moveHighlightToEdge(fromStart: true);
      case 'end':
        _moveHighlightToEdge(fromStart: false);
      case 'enter':
      case 'space':
        _activateHighlighted();
      default:
        return;
    }
    args.handled = true;
  }

  void _moveHighlight(int delta) {
    if (_items.isEmpty) return;
    final current = _highlighted;
    var index = current == null
        ? (delta > 0 ? -1 : 0)
        : _items.indexOf(current);
    for (var step = 0; step < _items.length; step++) {
      index = (index + delta) % _items.length;
      if (index < 0) index += _items.length;
      final item = _items[index];
      if (item.isSeparator || !item.isEnabled) continue;
      highlight(item);
      return;
    }
    highlight(null);
  }

  void _moveHighlightToEdge({required bool fromStart}) {
    final indexes = fromStart
        ? List<int>.generate(_items.length, (index) => index)
        : List<int>.generate(
            _items.length,
            (index) => _items.length - 1 - index,
          );
    for (final index in indexes) {
      final item = _items[index];
      if (item.isSeparator || !item.isEnabled) continue;
      highlight(item);
      return;
    }
    highlight(null);
  }

  void _activateHighlighted() {
    final item = _highlighted;
    if (item == null) return;
    _activate(item);
  }

  void _activate(MenuItem item) {
    if (item.isSeparator || !item.isEnabled) return;
    item.activate();
    for (final handler in List<MenuItemActivatedHandler>.of(
      _activatedHandlers,
    )) {
      handler(item);
    }
    close();
  }

  @override
  Size measureContentCore(Size availableSize) {
    _updateCheckColumns();
    var width = 0.0;
    var height = 0.0;
    var text = 0.0;
    var hotkey = 0.0;
    var gap = 0.0;
    var padding = 0.0;
    var column = 0.0;
    for (final item in _items) {
      final size = item.measure(const Size(double.infinity, double.infinity));
      width = math.max(width, size.width);
      height += size.height;
      if (item.isSeparator) continue;
      text = math.max(text, item.textWidth);
      padding = math.max(padding, item.itemPadding);
      column = math.max(column, item.resolvedCheckWidth);
      if (item.hotkey.isNotEmpty) {
        hotkey = math.max(hotkey, item.hotkeyTextWidth);
        gap = math.max(gap, item.hotkeyGap);
      }
    }
    // The widest text and the widest hotkey of the menu keep the room between
    // them whatever rows they stand in, so a hotkey never comes close to the
    // text of another row.
    if (hotkey > 0) {
      width = math.max(width, padding * 2 + column + text + gap + hotkey);
    }
    final innerPadding = _innerPadding;
    return innerPadding.inflateSize(Size(width, height));
  }

  @override
  void arrangeContentCore(Rect finalRect) {
    _updateCheckColumns();
    final content = finalRect.deflate(_innerPadding);
    var top = content.top;
    for (final item in _items) {
      final height = item.desiredSize.height;
      item.arrange(Rect.fromLTWH(content.left, top, content.width, height));
      top += height;
    }
  }

  /// Gives every row the column of the marks that the menu keeps.
  void _updateCheckColumns() {
    final keeps = keepsCheckColumn;
    for (final item in _items) {
      item.applyCheckColumn(keeps ? item.checkWidth : 0.0);
    }
  }

  /// A row of the menu changed, so the menu measures itself again.
  void _itemChanged(PropertyChangedEvent event) {
    final property = event.property;
    if (identical(property, MenuItem.textProperty) ||
        identical(property, MenuItem.hotkeyProperty) ||
        identical(property, MenuItem.isCheckableProperty) ||
        identical(property, MenuItem.fontSizeProperty) ||
        identical(property, MenuItem.itemPaddingProperty) ||
        identical(property, MenuItem.hotkeyGapProperty) ||
        identical(property, MenuItem.checkWidthProperty) ||
        identical(property, MenuItem.checkGapProperty)) {
      invalidateMeasure();
      invalidatePaint();
    }
  }

  @override
  void renderCore(DrawingContext context) {
    // The item that stands out shows where the focus is, so the menu draws no
    // ring of the focus of its own.
    renderContentCore(context);
  }

  @override
  void renderContentCore(DrawingContext context) {
    _updateCheckColumns();
    final radius = resolvedCornerRadius;
    paintControlFrame(
      context,
      bounds,
      resolvedLook,
      resolvedBackground,
      borderColor: resolvedBorderColor,
      borderWidth: borderWidth,
      radiusX: radius,
      radiusY: radius,
      smoothing: resolvedCornerSmoothing,
    );
    for (final item in _items) {
      item.render(context);
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    for (final item in _items.reversed) {
      final hit = item.hitTest(position);
      if (hit != null) return hit;
    }
    return null;
  }

  /// The room between the frame of the menu and its items.
  EdgeInsets get _innerPadding => EdgeInsets.only(
    left: borderWidth + innerGap,
    top: borderWidth + innerGap,
    right: borderWidth + innerGap,
    bottom: borderWidth + innerGap,
  );
}

/// The items of a menu.
///
/// The list keeps the items of the menu in the tree of the window: an item
/// that is added to the menu is mounted with it, and an item that is taken
/// out leaves the window.
final class _MenuItems extends ListBase<MenuItem> {
  _MenuItems(this.owner);

  final Menu owner;
  final _items = <MenuItem>[];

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
    if (newLength == _items.length) return;
    throw UnsupportedError('Add items explicitly instead of extending length.');
  }

  @override
  MenuItem operator [](int index) => _items[index];

  @override
  void operator []=(int index, MenuItem value) {
    final old = _items[index];
    if (identical(old, value)) return;
    _prepare(value);
    _items[index] = value;
    old
      ..removePropertyListener(owner._itemChanged)
      ..attachToParent(null)
      ..mountTo(null);
    owner.invalidateMeasure();
  }

  @override
  void add(MenuItem element) {
    _prepare(element);
    _items.add(element);
    owner.invalidateMeasure();
  }

  @override
  void insert(int index, MenuItem element) {
    _prepare(element);
    _items.insert(index, element);
    owner.invalidateMeasure();
  }

  @override
  MenuItem removeAt(int index) {
    final element = _items.removeAt(index);
    element
      ..removePropertyListener(owner._itemChanged)
      ..attachToParent(null)
      ..mountTo(null);
    owner.invalidateMeasure();
    return element;
  }

  @override
  void clear() {
    for (final element in _items) {
      element
        ..removePropertyListener(owner._itemChanged)
        ..attachToParent(null)
        ..mountTo(null);
    }
    _items.clear();
    owner.invalidateMeasure();
  }

  void _prepare(MenuItem element) {
    if (element.isDisposed) {
      throw StateError('A disposed item cannot be added to the menu.');
    }
    if (element.logicalParent != null) {
      throw StateError('The item already belongs to another parent.');
    }
    element
      ..addPropertyListener(owner._itemChanged)
      ..attachToParent(owner)
      ..mountTo(owner.window);
  }
}
