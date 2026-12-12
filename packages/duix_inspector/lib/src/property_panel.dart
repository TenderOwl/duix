import 'package:duix/dui.dart';

import 'element_property.dart';
import 'element_tree.dart';

/// A row of the panel of the properties.
///
/// The row holds the name of the property, the editor of its value, the name
/// of the layer the value comes from and the button that takes the local value
/// away.
final class PropertyRow {
  PropertyRow({
    required this.property,
    required this.name,
    required this.editor,
    required this.source,
    required this.reset,
    this.textBox,
    this.checkBox,
    this.combo,
    this.swatch,
  });

  /// The property the row shows.
  final ElementProperty property;

  /// The label of the name of the property.
  final Label name;

  /// The editor of the value: a check box, a list, a field of text or a label
  /// of a value that cannot be edited.
  UIElement editor;

  /// The label of the layer the value comes from.
  final Label source;

  /// The button that takes the local value away.
  final Button reset;

  /// The field of the text of the value, when the row edits a text.
  TextBox? textBox;

  /// The check box of the value, when the row edits a flag.
  CheckBox? checkBox;

  /// The list of the values, when the row edits a choice.
  ComboBox<String>? combo;

  /// The square that shows the color, when the value is a color.
  ColorSwatch? swatch;

  /// The text of the editor, when the editor holds a text.
  String get text {
    final box = textBox;
    if (box != null) return box.text;
    final label = editor;
    return label is Label ? label.text : '';
  }

  /// The text that tells that the text of the row is not a value.
  static const invalidText = 'invalid';

  /// The text that tells that the value came from the last write.
  String? error;
}

/// The panel that shows the properties of the chosen element and edits them.
///
/// The panel builds a row for every property of the element: a check box for a
/// flag, a list for an enumeration, a field of text for a number, a color or a
/// text, and a label for a value that cannot be edited. A change of an editor
/// is written into the element at once, so the window of the program shows it
/// while it is typed. The column beside the editor names the layer the value
/// comes from, and the button of the row takes the local value away, so the
/// value of a style, of a theme or of a binding comes back.
final class PropertyPanel {
  PropertyPanel({this.onChanged});

  /// Runs after a value was written into the element or taken away from it.
  final void Function()? onChanged;

  /// The view of the panel: a program puts it into its tree.
  final StackPanel view = StackPanel(spacing: 6);

  UIElement? _element;
  var _rows = <PropertyRow>[];
  bool _isSyncing = false;

  /// The element the panel shows.
  UIElement? get element => _element;

  /// The rows of the panel.
  List<PropertyRow> get rows => List<PropertyRow>.unmodifiable(_rows);

  /// The row of the property with the given name.
  PropertyRow? rowOf(String name) {
    for (final row in _rows) {
      if (row.property.name == name) return row;
    }
    return null;
  }

  /// Shows the properties of an element, or nothing when the element is null.
  void show(UIElement? element) {
    _element = element;
    _rows = <PropertyRow>[];
    view.children.clear();
    if (element == null) {
      view.children.add(Label(text: 'Nothing is chosen.', fontSize: 12));
      return;
    }
    final entries = propertiesOf(element);
    final cells = <UIElement>[];
    final definitions = <RowDefinition>[];
    for (var index = 0; index < entries.length; index++) {
      final row = _buildRow(entries[index], element);
      _rows.add(row);
      definitions.add(RowDefinition());
      for (var column = 0; column < 4; column++) {
        final cell = switch (column) {
          0 => row.name,
          1 => row.editor,
          2 => row.source,
          _ => row.reset,
        };
        Grid.setRow(cell, index);
        Grid.setColumn(cell, column);
        cells.add(cell);
      }
    }
    view.children.add(
      Label(text: 'Properties of ${describeElement(element)}', fontSize: 13),
    );
    view.children.add(
      ScrollViewer(
        content: Grid(
          columns: [
            ColumnDefinition(width: GridLength.pixel(150)),
            ColumnDefinition(width: GridLength.star()),
            ColumnDefinition(width: GridLength.pixel(70)),
            ColumnDefinition(width: GridLength.pixel(36)),
          ],
          rows: definitions,
          columnSpacing: 8,
          rowSpacing: 4,
          children: cells,
        ),
      )..expandsVertically = true,
    );
    _syncAll();
  }

  /// Reads the values of the element again.
  ///
  /// A field of text that holds the focus keeps the text that is typed in it,
  /// so the panel never takes the text away from the hand of the user.
  void refresh() {
    final element = _element;
    if (element == null) return;
    if (element.isDisposed) {
      show(null);
      return;
    }
    for (final row in _rows) {
      row.error = null;
    }
    _syncAll();
  }

  PropertyRow _buildRow(ElementProperty entry, UIElement element) {
    final value = readProperty(element, entry);
    final row = PropertyRow(
      property: entry,
      name: Label(text: entry.name, fontSize: 12),
      editor: Label(text: ''),
      source: Label(text: '', fontSize: 11),
      reset: Button(content: Label(text: '↺')),
    );
    switch (entry.kind) {
      case ElementPropertyKind.flag:
        final box = CheckBox(
          isChecked: value == true,
          fontSize: 12,
          onChanged: (value) {
            if (_isSyncing) return;
            _write(row, value);
          },
        );
        row.checkBox = box;
        row.editor = box;
      case ElementPropertyKind.choice:
        final names = [
          for (final choice in entry.choices!) formatPropertyValue(choice),
        ];
        final combo = ComboBox<String>(
          model: ListModel<String>(names),
          itemTemplate: (item) => Label(text: item, fontSize: 12),
        );
        combo.selectionModel.addSelectionChangedListener((
          model,
          added,
          removed,
        ) {
          if (_isSyncing) return;
          final item = combo.selectedItem;
          if (item == null) return;
          _writeText(row, item);
        });
        row.combo = combo;
        row.editor = combo;
      case ElementPropertyKind.text:
        final box = TextBox(text: formatPropertyValue(value), fontSize: 12);
        box.addPropertyListener((event) {
          if (!identical(event.property, TextBox.textProperty)) return;
          if (_isSyncing) return;
          _writeText(row, box.text);
        });
        row.textBox = box;
        if (_isColor(value)) {
          final swatch = ColorSwatch(color: _colorOf(value)!)
            ..expandsHorizontally = false;
          row.swatch = swatch;
          row.editor = StackPanel(
            orientation: Orientation.horizontal,
            spacing: 6,
            children: [swatch, box..expandsHorizontally = true],
          );
        } else {
          row.editor = box;
        }
      case ElementPropertyKind.readOnly:
        row.editor = Label(text: formatPropertyValue(value), fontSize: 12);
    }
    row.reset.addClickHandler(() => _reset(row));
    return row;
  }

  void _syncAll() {
    _isSyncing = true;
    try {
      for (final row in _rows) {
        _syncRow(row);
      }
    } finally {
      _isSyncing = false;
    }
  }

  /// Reads the values of a row again.
  ///
  /// The editors are set while the panel is syncing, so a value that the panel
  /// writes itself never comes back as a change that the user made.
  void _sync(PropertyRow row) {
    _isSyncing = true;
    try {
      _syncRow(row);
    } finally {
      _isSyncing = false;
    }
  }

  void _syncRow(PropertyRow row) {
    final element = _element;
    if (element == null || element.isDisposed) return;
    final value = readProperty(element, row.property);
    final source = sourceOf(element, row.property);
    row.source.text =
        row.error ?? (source == null ? 'field' : describeValueSource(source));
    row.reset.isEnabled = source == DuiValueSource.local;

    final box = row.textBox;
    if (box != null && !box.isFocused) {
      final text = formatPropertyValue(value);
      if (box.text != text) box.text = text;
    }
    final checkBox = row.checkBox;
    if (checkBox != null && checkBox.isChecked != (value == true)) {
      checkBox.isChecked = value == true;
    }
    final combo = row.combo;
    if (combo != null) {
      final names = [
        for (final choice in row.property.choices!) formatPropertyValue(choice),
      ];
      final index = names.indexOf(formatPropertyValue(value));
      if (combo.selectionModel.selectedIndex != index) {
        if (index < 0) {
          combo.selectionModel.clear();
        } else {
          combo.selectionModel.select(index);
        }
      }
    }
    final swatch = row.swatch;
    if (swatch != null) {
      final color = _colorOf(value);
      if (color != null) swatch.color = color;
    }
  }

  void _writeText(PropertyRow row, String text) {
    final element = _element;
    if (element == null || element.isDisposed) return;
    try {
      _write(row, parseProperty(element, row.property, text));
    } on Object {
      row.error = PropertyRow.invalidText;
      _sync(row);
    }
  }

  void _write(PropertyRow row, Object? value) {
    final element = _element;
    if (element == null || element.isDisposed) return;
    try {
      writeProperty(element, row.property, value);
      row.error = null;
    } on Object {
      row.error = PropertyRow.invalidText;
    }
    _sync(row);
    onChanged?.call();
  }

  void _reset(PropertyRow row) {
    final element = _element;
    if (element == null || element.isDisposed) return;
    // A button that cannot be used takes no press, and the handler keeps the
    // same rule for the programs that call it themselves.
    if (sourceOf(element, row.property) != DuiValueSource.local) return;
    resetProperty(element, row.property);
    row.error = null;
    _sync(row);
    onChanged?.call();
  }
}

/// The square that shows a color beside the field of the color.
final class ColorSwatch extends Control {
  /// Creates a square of the given color.
  ColorSwatch({Color color = const Color(0x00000000)}) : _color = color;

  /// The size of the square.
  static const double size = 16;

  Color _color;

  /// The color of the square.
  Color get color => _color;
  set color(Color value) {
    if (_color.value == value.value) return;
    _color = value;
    invalidatePaint();
  }

  @override
  bool get isFocusable => false;

  @override
  Size measureCore(Size availableSize) => const Size(size, size);

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, Paint(_color));
    context.drawRect(bounds, Paint(const Color(0x66000000), strokeWidth: 1));
  }

  @override
  UIElement? hitTestCore(Point position) => null;
}

bool _isColor(Object? value) => _colorOf(value) != null;

Color? _colorOf(Object? value) {
  if (value is Color) return value;
  if (value is StateValue<Color>) return value.normal;
  return null;
}
