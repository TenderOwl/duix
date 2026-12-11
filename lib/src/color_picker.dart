import 'drawing.dart';
import 'events.dart';
import 'geometry.dart';
import 'picker_field.dart';
import 'properties.dart';
import 'ui_element.dart';

/// A field that shows a color and opens a grid to choose it.
///
/// The control follows the field of a color of GTK: the field shows the chosen
/// color, the press on it opens the grid of the colors under the field, and
/// the grid holds the palette of the program.
class ColorPicker extends PickerField {
  ColorPicker({Color? selectedColor, List<Color>? palette}) {
    setValue(paletteProperty, palette ?? defaultPalette);
    if (selectedColor != null) this.selectedColor = selectedColor;
  }

  /// The colors of the grid that the program gets by default.
  static const List<Color> defaultPalette = [
    Color(0xFF000000),
    Color(0xFF404040),
    Color(0xFF808080),
    Color(0xFFC0C0C0),
    Color(0xFFFFFFFF),
    Color(0xFFE5484D),
    Color(0xFFF76B15),
    Color(0xFFF5D90A),
    Color(0xFF30A46C),
    Color(0xFF0091FF),
    Color(0xFF3E63DD),
    Color(0xFF8E4EC6),
    Color(0xFFD6409F),
    Color(0xFF8B4513),
    Color(0xFFA0522D),
    Color(0xFF2F4F4F),
    Color(0xFF191970),
    Color(0xFF556B2F),
    Color(0xFF8B0000),
    Color(0xFF006400),
  ];

  /// The chosen color.
  static const selectedColorProperty = DuiProperty<ColorPicker, Color>(
    name: 'selectedColor',
    defaultValue: Color(0xFF3584E4),
    affectsMeasure: true,
    affectsPaint: true,
  );

  /// The colors of the grid.
  static const paletteProperty = DuiProperty<ColorPicker, List<Color>>(
    name: 'palette',
    defaultValue: defaultPalette,
    affectsMeasure: true,
  );

  late final _ColorGrid _grid = _ColorGrid(
    owner: this,
    onColorSelected: _colorSelected,
  );

  final _colorHandlers = <void Function(ColorPicker picker)>[];

  /// Adds a handler that runs when the color of the field changes.
  void addColorChangedHandler(void Function(ColorPicker picker) handler) =>
      _colorHandlers.add(handler);

  /// Removes a handler that runs when the color of the field changes.
  void removeColorChangedHandler(void Function(ColorPicker picker) handler) =>
      _colorHandlers.remove(handler);

  @override
  void raiseValueChanged() {
    super.raiseValueChanged();
    for (final handler in List<void Function(ColorPicker picker)>.of(
      _colorHandlers,
    )) {
      handler(this);
    }
  }

  /// The chosen color.
  Color get selectedColor => getValue(selectedColorProperty);
  set selectedColor(Color value) {
    if (selectedColor == value) return;
    setValue(selectedColorProperty, value);
    _grid.selected = value;
    raiseValueChanged();
  }

  /// The colors of the grid.
  List<Color> get palette => getValue(paletteProperty);
  set palette(List<Color> value) {
    if (palette == value) return;
    setValue(paletteProperty, value);
    _grid.palette = value;
    invalidateMeasure();
  }

  /// The size of the swatch of the color in the field.
  static const double swatchSize = 16;

  /// The size of a swatch of the grid.
  static const double gridSwatchSize = 24;

  /// The room between the swatches of the grid.
  static const double gridSwatchGap = 6;

  /// The number of the swatches in a row of the grid.
  static const int gridColumns = 8;

  /// The room around the content of the grid.
  static const double popupPadding = 8;

  /// The room at the start of the field that the swatch takes.
  @override
  double get leadingRoom => swatchSize;

  /// Draws the swatch of the chosen color.
  @override
  void renderLeading(DrawingContext context, Rect area) {
    context.drawRoundedRect(area, 3, 3, Paint(selectedColor));
  }

  /// The text of the value that the field shows.
  ///
  /// The text of the color is the number of it in the usual way: the red, the
  /// green and the blue of it.
  @override
  String get valueText {
    final color = selectedColor;
    final red = color.red.toRadixString(16).padLeft(2, '0');
    final green = color.green.toRadixString(16).padLeft(2, '0');
    final blue = color.blue.toRadixString(16).padLeft(2, '0');
    return '#$red$green$blue';
  }

  @override
  UIElement createPickerContent() => _grid;

  /// The color was chosen in the grid.
  void _colorSelected(Color value) {
    selectedColor = value;
    closePicker();
  }
}

/// The grid of the colors of a field of a color.
///
/// The panel holds the palette of the program in rows of swatches. The panel
/// is the content of the popup of the field of a color.
final class _ColorGrid extends Control with PickerPopupSurface {
  _ColorGrid({
    required this.owner,
    required this.onColorSelected,
    List<Color>? palette,
  }) : palette = palette ?? ColorPicker.defaultPalette {
    addHandler(UIElement.pointerDown, _pointerDown);
  }

  /// The field that owns the grid.
  ///
  /// The grid takes the colors of the field, so a theme paints the popup of
  /// the choice with the rules of the field itself.
  @override
  final PickerField owner;

  final void Function(Color color) onColorSelected;

  /// The colors of the grid.
  List<Color> palette;

  /// The chosen color.
  Color? selected;

  /// The room around the content of the panel.
  static const double _padding = ColorPicker.popupPadding;

  /// The area of the content of the panel.
  Rect get _content => bounds.deflate(const EdgeInsets.all(_padding));

  @override
  Size measureCore(Size availableSize) {
    final columns = ColorPicker.gridColumns;
    final size = ColorPicker.gridSwatchSize;
    final gap = ColorPicker.gridSwatchGap;
    final rows = (palette.length + columns - 1) ~/ columns;
    return Size(
      size * columns + gap * (columns - 1) + _padding * 2,
      size * rows + gap * (rows - 1) + _padding * 2,
    );
  }

  @override
  void renderCore(DrawingContext context) {
    drawPickerPopupSurface(context, bounds, owner);
    for (var index = 0; index < palette.length; index++) {
      final area = _swatchArea(index);
      final color = palette[index];
      context.drawRoundedRect(area, 4, 4, Paint(color));
      if (color == selected) {
        context.drawRoundedRect(
          area.deflate(const EdgeInsets.all(1)),
          3,
          3,
          Paint(owner.popupChosenBackground, strokeWidth: 2),
        );
      }
    }
  }

  /// The area of a swatch.
  Rect _swatchArea(int index) {
    final columns = ColorPicker.gridColumns;
    final size = ColorPicker.gridSwatchSize;
    final gap = ColorPicker.gridSwatchGap;
    final column = index % columns;
    final row = index ~/ columns;
    return Rect.fromLTWH(
      _content.left + column * (size + gap),
      _content.top + row * (size + gap),
      size,
      size,
    );
  }

  void _pointerDown(Object sender, PointerEventArgs args) {
    if (!isEnabled) return;
    if (args.button != PointerButton.primary) return;
    for (var index = 0; index < palette.length; index++) {
      if (!_swatchArea(index).contains(args.position)) continue;
      onColorSelected(palette[index]);
      return;
    }
  }
}
