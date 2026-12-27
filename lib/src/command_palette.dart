import 'dart:math' as math;

import 'command.dart';
import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'hotkey.dart';
import 'label.dart';
import 'list_model.dart';
import 'list_view.dart';
import 'observable.dart';
import 'panel.dart';
import 'properties.dart';
import 'scale.dart';
import 'scroll_viewer.dart';
import 'stack_panel.dart';
import 'state_value.dart';
import 'surface.dart';
import 'text_box.dart';
import 'ui_element.dart';

/// A command of a palette of commands.
///
/// The item names the command, the group it belongs to and the hotkey that
/// runs it. The palette keeps the items whose name or whose group matches
/// the query of the user.
final class CommandPaletteItem {
  const CommandPaletteItem({
    required this.title,
    this.category,
    this.hotkey,
    this.command,
  });

  /// The name of the command, the way the palette shows it.
  final String title;

  /// The group the command belongs to.
  final String? category;

  /// The hotkey that runs the command.
  final Hotkey? hotkey;

  /// The action of the command.
  ///
  /// The palette runs the command of the item that stands out, and it takes
  /// the text of the item out of the way of the program that runs it.
  final Command? command;

  /// Whether the item matches the query.
  ///
  /// The query matches the name of the command and the name of its group. The
  /// letters of the query stand in the name in the order they are typed, but
  /// not next to each other, so the user types the name of the command in the
  /// order that comes to the hand.
  bool matches(String query) {
    if (query.isEmpty) return true;
    final letters = query.toLowerCase().replaceAll(' ', '');
    if (letters.isEmpty) return true;
    if (_standsInOrder(title.toLowerCase(), letters)) return true;
    final group = category?.toLowerCase();
    if (group != null && _standsInOrder(group, letters)) return true;
    return false;
  }

  /// Whether the letters of the query stand in the text in their order.
  static bool _standsInOrder(String text, String letters) {
    var index = 0;
    for (final code in text.codeUnits) {
      if (index >= letters.length) break;
      if (code == letters.codeUnitAt(index)) index++;
    }
    return index == letters.length;
  }
}

/// A palette of commands that stands over the content of a window.
///
/// The palette holds a field of the query and a list of the commands that
/// match it. The user types a few letters and the list keeps the commands
/// that match; the arrows walk through the list and the enter key runs the
/// command that stands out.
///
/// The palette stands over the content of the window, so the program puts it
/// into the tree as an overlay of the content and opens it with a hotkey. The
/// palette takes the clicks that fall outside of it, so the content under it
/// does not react to them, and the escape key takes it away.
///
/// The palette is a plain value: the program gives it the commands of its own
/// and it shows them.
final class CommandPalette extends Panel {
  CommandPalette({
    Iterable<CommandPaletteItem> items = const [],
    this.width = 560,
    this.maxListHeight = 320,
    this.topMargin = 72,
  }) {
    _items.addAll(items);
    _model = ListModel<CommandPaletteItem>();
    _list = ListView<CommandPaletteItem>(
      model: _model,
      itemTemplate: _buildRow,
      onItemActivated: _run,
    );
    _viewer = ScrollViewer(content: _list);
    _field = TextBox(fontSize: 15)
      ..setLocalValue(TextBox.borderWidthProperty, 0.0)
      ..setLocalValue(
        TextBox.backgroundProperty,
        StateValue.constant(Color.transparent),
      )
      ..setLocalValue(
        TextBox.paddingProperty,
        const EdgeInsets.symmetric(
          horizontal: Spacing.s16,
          vertical: Spacing.s12,
        ),
      );
    _body = _PaletteBody(field: _field, viewer: _viewer)
      ..maxListHeight = maxListHeight;
    _card = Surface(content: _body)..padding = EdgeInsets.zero;
    children.add(_card);
    _field.addPropertyListener(_fieldChanged);
    addPropertyListener(_paletteChanged);
    addHandler(UIElement.keyDown, _keyDown);
    addHandler(UIElement.pointerDown, _pointerDown);
    _applyHighlightColor();
    _updateMatches();
    isVisible = false;
  }

  /// The width of the card of the palette.
  ///
  /// The card stands in the middle of the window, and it never takes more than
  /// the room that the window has.
  final double width;

  /// The biggest height of the list of the commands.
  ///
  /// A long list scrolls inside the card, and the card keeps the height of
  /// the list that fits under it.
  final double maxListHeight;

  /// The room between the top of the window and the top of the card.
  final double topMargin;

  /// The color of the veil that stands over the content of the window.
  static const Color defaultScrimColor = Color(0x73000000);

  /// The fill of the row that stands out.
  static const StateValue<Color> defaultHighlightColor = StateValue.constant(
    Color(0x2E3584E4),
  );

  /// The color of the veil that stands over the content of the window.
  ///
  /// The veil tells the user that the palette stands over the content, and it
  /// takes the clicks that fall outside of the palette.
  static const scrimColorProperty = DuiProperty<CommandPalette, Color>(
    name: 'scrimColor',
    defaultValue: defaultScrimColor,
    affectsPaint: true,
  );

  /// The fill of the row that stands out.
  static const highlightColorProperty =
      DuiProperty<CommandPalette, StateValue<Color>>(
        name: 'highlightColor',
        defaultValue: defaultHighlightColor,
        affectsPaint: true,
      );

  final List<CommandPaletteItem> _items = <CommandPaletteItem>[];
  final List<CommandPaletteItem> _matches = <CommandPaletteItem>[];

  late final ListModel<CommandPaletteItem> _model;
  late final ListView<CommandPaletteItem> _list;
  late final ScrollViewer _viewer;
  late final TextBox _field;
  late final _PaletteBody _body;
  late final Surface _card;

  Rect? _cardRect;
  int _highlightedIndex = -1;

  /// The commands of the palette.
  List<CommandPaletteItem> get items =>
      List<CommandPaletteItem>.unmodifiable(_items);

  /// The commands that match the query of the user.
  List<CommandPaletteItem> get matches =>
      List<CommandPaletteItem>.unmodifiable(_matches);

  /// The text of the query of the user.
  String get query => _field.text;
  set query(String value) => _field.text = value;

  /// The command that stands out in the list.
  CommandPaletteItem? get highlighted =>
      _highlightedIndex < 0 ? null : _matches[_highlightedIndex];

  /// Whether the palette stands open.
  bool get isOpen => isVisible;

  /// The color of the veil that stands over the content of the window.
  Color get scrimColor => getValue(scrimColorProperty);
  set scrimColor(Color value) => setValue(scrimColorProperty, value);

  /// The fill of the row that stands out.
  StateValue<Color> get highlightColor => getValue(highlightColorProperty);
  set highlightColor(StateValue<Color> value) =>
      setValue(highlightColorProperty, value);

  /// Called when the palette takes the commands of the program and runs one.
  void Function(CommandPaletteItem item)? onCommandRun;

  /// Puts the commands of the palette in place of the old ones.
  void setItems(Iterable<CommandPaletteItem> items) {
    _items
      ..clear()
      ..addAll(items);
    _updateMatches();
  }

  /// Shows the palette over the content of the window.
  ///
  /// The field of the query takes the focus, so the user can type at once.
  void open() {
    if (isOpen) return;
    isVisible = true;
    _field.text = '';
    _updateMatches();
    invalidateMeasure();
    _field.focus();
  }

  /// Takes the palette away.
  void close() {
    if (!isOpen) return;
    isVisible = false;
    invalidateMeasure();
  }

  /// The row of a command of the palette.
  ///
  /// The row holds the name of the command and the hotkey that runs it, and
  /// the name takes the room that is left over.
  UIElement _buildRow(CommandPaletteItem item) {
    final title = Label(text: item.title, fontSize: 14)
      ..expandsHorizontally = true;
    final hotkey = item.hotkey;
    if (hotkey == null) return title;
    return StackPanel(
      orientation: Orientation.horizontal,
      children: [
        title,
        Label(text: hotkey.label, fontSize: 12, color: const Color(0xFF8A9099)),
      ],
    );
  }

  /// The text of the field changed.
  void _fieldChanged(PropertyChangedEvent event) {
    if (!identical(event.property, TextBox.textProperty)) return;
    _updateMatches();
  }

  /// A property of the palette changed.
  void _paletteChanged(PropertyChangedEvent event) {
    if (!identical(event.property, highlightColorProperty)) return;
    _applyHighlightColor();
  }

  /// Keeps the commands that match the query of the user.
  void _updateMatches() {
    _matches
      ..clear()
      ..addAll(_items.where((item) => item.matches(_field.text)));
    _model.clear();
    for (final item in _matches) {
      _model.add(item);
    }
    _highlightedIndex = _matches.isEmpty ? -1 : 0;
    _applyHighlight();
    invalidateMeasure();
  }

  /// The row that stands out takes the fill of the palette.
  void _applyHighlightColor() {
    _list.setLocalValue(ListView.selectionColorProperty, highlightColor);
  }

  /// Marks the row that stands out in the list.
  void _applyHighlight() {
    if (_highlightedIndex < 0) {
      _list.selectionModel.clear();
      return;
    }
    _list.selectionModel.select(_highlightedIndex);
  }

  /// The arrows walk through the list and the enter key runs the command.
  void _keyDown(Object sender, KeyEventArgs args) {
    if (!isOpen) return;
    switch (args.key) {
      case 'up':
        _moveHighlight(-1);
      case 'down':
        _moveHighlight(1);
      case 'enter':
        final item = highlighted;
        if (item != null) _run(item);
      case 'escape':
        close();
      default:
        return;
    }
    args.handled = true;
  }

  /// Moves the row that stands out.
  void _moveHighlight(int delta) {
    if (_matches.isEmpty) return;
    final next = (_highlightedIndex + delta) % _matches.length;
    _highlightedIndex = next < 0 ? next + _matches.length : next;
    _applyHighlight();
    invalidatePaint();
  }

  /// Runs the command of an item and takes the palette away.
  void _run(CommandPaletteItem item) {
    close();
    onCommandRun?.call(item);
    item.command?.execute();
  }

  /// The click outside of the card takes the palette away.
  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isOpen) return;
    final card = _cardRect;
    if (card != null && card.contains(args.position)) return;
    close();
    args.handled = true;
  }

  @override
  Size measureCore(Size availableSize) {
    final body = _body.measure(Size(width, double.infinity));
    return Size(width, body.height);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final cardWidth = math.max(0.0, math.min(width, finalRect.width - 32));
    final body = _body.measure(Size(cardWidth, double.infinity));
    final left = finalRect.left + (finalRect.width - cardWidth) / 2;
    final top = finalRect.top + math.min(topMargin, finalRect.height * 0.25);
    _cardRect = Rect.fromLTWH(left, top, cardWidth, body.height);
    _card.arrange(_cardRect!);
  }

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, Paint(scrimColor));
    for (final child in children) {
      child.render(context);
    }
  }

  @override
  UIElement? hitTestCore(Point position) {
    if (!isOpen) return null;
    final card = _cardRect;
    if (card != null && card.contains(position)) {
      return _card.hitTest(position);
    }
    // The palette stands over the content, so the clicks that fall outside of
    // it belong to the palette and not to the content under it.
    return this;
  }
}

/// The body of the card of the palette.
///
/// The body holds the field of the query at the top and the list of the
/// commands under it. The list takes the room that is left over, and the room
/// is never bigger than the height that the palette allows it.
final class _PaletteBody extends Panel {
  _PaletteBody({required this.field, required this.viewer}) {
    children.addAll([field, viewer]);
  }

  /// The field of the query.
  final TextBox field;

  /// The list of the commands.
  final ScrollViewer viewer;

  /// The biggest height of the list of the commands.
  double maxListHeight = 320;

  @override
  Size measureCore(Size availableSize) {
    final fieldSize = field.measure(Size(availableSize.width, double.infinity));
    final viewerSize = viewer.measure(
      Size(availableSize.width, double.infinity),
    );
    final listHeight = math.min(viewerSize.height, maxListHeight);
    return Size(availableSize.width, fieldSize.height + listHeight);
  }

  @override
  void arrangeCore(Rect finalRect) {
    final fieldSize = field.desiredSize;
    field.arrange(
      Rect.fromLTWH(
        finalRect.left,
        finalRect.top,
        finalRect.width,
        fieldSize.height,
      ),
    );
    viewer.arrange(
      Rect.fromLTWH(
        finalRect.left,
        finalRect.top + fieldSize.height,
        finalRect.width,
        finalRect.height - fieldSize.height,
      ),
    );
  }
}
