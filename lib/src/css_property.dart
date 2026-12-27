import 'auto_complete_box.dart';
import 'badge.dart';
import 'border.dart';
import 'button.dart';
import 'checkbox.dart';
import 'color_picker.dart';
import 'combo_box.dart';
import 'control_look.dart';
import 'css.dart';
import 'data_grid.dart';
import 'date_picker.dart';
import 'dialog.dart';
import 'ellipsize.dart';
import 'expander.dart';
import 'geometry.dart';
import 'group_box.dart';
import 'hyperlink.dart';
import 'image.dart';
import 'label.dart';
import 'list_view.dart';
import 'menu.dart';
import 'menu_bar.dart';
import 'navigation_split_view.dart';
import 'number_field.dart';
import 'overlay_split_view.dart';
import 'picker_field.dart';
import 'progress_bar.dart';
import 'properties.dart';
import 'popup.dart';
import 'radio_button.dart';
import 'scroll_bar.dart';
import 'search_field.dart';
import 'separator.dart';
import 'slider.dart';
import 'split_view_base.dart';
import 'state_value.dart';
import 'status_bar.dart';
import 'surface.dart';
import 'time_picker.dart';
import 'switch.dart';
import 'tab_control.dart';
import 'tabs.dart';
import 'text_area.dart';
import 'text_box.dart';
import 'text_layout.dart';
import 'tooltip.dart';
import 'toast.dart';
import 'tree_view.dart';
import 'ui_element.dart';
import 'window.dart';

/// The state of a control that a rule of CSS names.
///
/// A rule that names no state describes the control at rest. A rule that names
/// a state describes the control in that state, and the value of the rule goes
/// to the branch of the state in the value of the property.
enum CssState {
  /// The rule names no state: it describes the control at rest.
  none,

  /// The rule describes the control under the pointer.
  hovered,

  /// The rule describes the control under a pressed pointer.
  pressed,

  /// The rule describes the control that holds the keyboard focus.
  focused,

  /// The rule describes the control that cannot be used.
  disabled,
}

/// A value of a rule of CSS with the weight of the rule that holds it.
final class CssValuePart {
  const CssValuePart(this.value, this.specificity, this.order);

  /// The value that the rule parsed.
  final Object? value;

  /// The weight of the rule.
  ///
  /// The rule with the greater weight has the last word, so the rule of an id
  /// covers the rule of a class and the rule of a class covers the rule of a
  /// type.
  final int specificity;

  /// The place of the rule in the sheet.
  ///
  /// The rules of the same weight keep the order of the sheet, so the rule
  /// that comes later has the last word.
  final int order;
}

/// A property of a control that a rule of CSS can set.
///
/// The binding names the property in CSS, holds the property of the control
/// that the rule writes, and knows how the value of the rule joins the value
/// that the property holds now.
abstract interface class CssPropertyBinding {
  /// The name of the property in CSS.
  String get name;

  /// The property of the control that the rule writes.
  DuiProperty<dynamic, dynamic> get property;

  /// Parses the text of a value of the property.
  Object? Function(String text) get parse;

  /// Whether the property holds a value for every state of the control.
  bool get hasStates;

  /// The value that the property holds after the rules are applied.
  ///
  /// The base is the value that the property holds now, and the branches hold
  /// the parts of the rules that name the property, one list for every state.
  Object? buildValue(Object? base, Map<CssState, List<CssValuePart>> branches);
}

/// A property of a control that holds one value.
final class CssValueProperty<T, V> implements CssPropertyBinding {
  const CssValueProperty({
    required this.name,
    required this.property,
    required this.parse,
    this.merge,
  });

  @override
  final String name;

  @override
  final DuiProperty<T, V> property;

  @override
  final Object? Function(String text) parse;

  /// Joins a parsed value with the value that the property holds now.
  ///
  /// Without a join the parsed value replaces the value that the property
  /// holds.
  final V? Function(V? current, Object? parsed)? merge;

  @override
  bool get hasStates => false;

  @override
  Object? buildValue(Object? base, Map<CssState, List<CssValuePart>> branches) {
    final parts = branches[CssState.none];
    if (parts == null || parts.isEmpty) return base;
    final current = (base as V?) ?? property.defaultValue;
    return _mergeCssValues<V>(current, parts, mergeValue);
  }

  /// Joins a parsed value with the value that the property holds now.
  V? mergeValue(V? current, Object? parsed) {
    final join = merge;
    if (join == null) return parsed as V?;
    return join(current, parsed);
  }
}

/// A property of a control that holds a value for every state of the control.
final class CssStateProperty<T, V> implements CssPropertyBinding {
  const CssStateProperty({
    required this.name,
    required this.property,
    required this.parse,
    this.merge,
  });

  @override
  final String name;

  @override
  final DuiProperty<T, StateValue<V>> property;

  @override
  final Object? Function(String text) parse;

  /// Joins a parsed value with the value that the property holds now.
  ///
  /// Without a join the parsed value replaces the value that the property
  /// holds.
  final V? Function(V? current, Object? parsed)? merge;

  @override
  bool get hasStates => true;

  @override
  Object? buildValue(Object? base, Map<CssState, List<CssValuePart>> branches) {
    final baseValue = (base as StateValue<V>?) ?? property.defaultValue;
    var normal = baseValue.normal;
    final resting = branches[CssState.none];
    if (resting != null && resting.isNotEmpty) {
      normal = _mergeCssValues<V>(normal, resting, mergeValue);
    }
    V? branch(CssState state) {
      final parts = branches[state];
      if (parts == null || parts.isEmpty) return null;
      // A rule of a state starts from the value of the resting state, so the
      // parts that the resting rule named are still there.
      return _mergeCssValues<V>(normal, parts, mergeValue);
    }

    return StateValue<V>(
      normal: normal,
      hovered: branch(CssState.hovered),
      pressed: branch(CssState.pressed),
      focused: branch(CssState.focused),
      disabled: branch(CssState.disabled),
    );
  }

  /// Joins a parsed value with the value that the property holds now.
  V? mergeValue(V? current, Object? parsed) {
    final join = merge;
    if (join == null) return parsed as V?;
    return join(current, parsed);
  }
}

/// Joins the parts of the rules that name a property into the value that the
/// property holds now.
///
/// The parts with the lesser weight come first, so the rule with the greater
/// weight has the last word. The parts of the same weight keep the order of
/// the sheet.
V? _mergeCssValues<V>(
  V? current,
  List<CssValuePart> parts,
  V? Function(V? current, Object? parsed) merge,
) {
  final sorted = List<CssValuePart>.of(parts)
    ..sort((a, b) {
      final weight = a.specificity.compareTo(b.specificity);
      return weight != 0 ? weight : a.order.compareTo(b.order);
    });
  var value = current;
  for (final part in sorted) {
    value = merge(value, part.value);
  }
  return value;
}

/// The parts of a look that a rule of CSS names.
///
/// The look of a control holds the gradient of its body, the shine on it and
/// the shadow under it. A rule of CSS names the parts it sets, and the rest of
/// the look stays as it was.
final class CssLook {
  const CssLook({
    this.gradientTop,
    this.gradientBottom,
    this.gloss,
    this.shadowColor,
    this.shadowBlur,
    this.shadowOffsetX,
    this.shadowOffsetY,
  });

  /// The color at the top of the fill.
  final Color? gradientTop;

  /// The color at the bottom of the fill.
  final Color? gradientBottom;

  /// The share of the white that the shine adds.
  final double? gloss;

  /// The color of the shadow under the body.
  final Color? shadowColor;

  /// The softness of the shadow.
  final double? shadowBlur;

  /// The horizontal shift of the shadow.
  final double? shadowOffsetX;

  /// The vertical shift of the shadow.
  final double? shadowOffsetY;

  /// The look with the named parts and the rest of the base.
  ControlLook mergeInto(ControlLook? base) {
    final rest = base ?? const ControlLook();
    return ControlLook(
      gradientTop: gradientTop ?? rest.gradientTop,
      gradientBottom: gradientBottom ?? rest.gradientBottom,
      gloss: gloss ?? rest.gloss,
      glossColor: rest.glossColor,
      shadowColor: shadowColor ?? rest.shadowColor,
      shadowBlur: shadowBlur ?? rest.shadowBlur,
      shadowOffsetX: shadowOffsetX ?? rest.shadowOffsetX,
      shadowOffsetY: shadowOffsetY ?? rest.shadowOffsetY,
    );
  }
}

/// Parses a color of CSS.
///
/// The parser takes the forms of CSS: a color of a name, a hexadecimal color
/// of three, four, six or eight digits, and the functions `rgb` and `rgba`.
Color parseCssColor(String text) {
  final value = text.trim().toLowerCase();
  if (value.startsWith('#')) return _parseHexColor(value.substring(1), text);
  if (value.startsWith('rgb')) return _parseRgbColor(value, text);
  final named = _cssNamedColors[value];
  if (named != null) return named;
  throw FormatException('Unknown color: $text');
}

Color _parseHexColor(String digits, String text) {
  int channel(String pair) {
    final value = int.tryParse(pair, radix: 16);
    if (value == null) throw FormatException('Not a color: $text');
    return value;
  }

  String pair(String pair) => pair * 2;
  switch (digits.length) {
    case 3:
      final color =
          channel(pair(digits[0])) << 16 |
          channel(pair(digits[1])) << 8 |
          channel(pair(digits[2]));
      return Color(0xFF000000 | color);
    case 4:
      final color =
          channel(pair(digits[0])) << 16 |
          channel(pair(digits[1])) << 8 |
          channel(pair(digits[2]));
      return Color((channel(pair(digits[3])) << 24) | color);
    case 6:
      final color =
          channel(digits.substring(0, 2)) << 16 |
          channel(digits.substring(2, 4)) << 8 |
          channel(digits.substring(4, 6));
      return Color(0xFF000000 | color);
    case 8:
      final color =
          channel(digits.substring(0, 2)) << 16 |
          channel(digits.substring(2, 4)) << 8 |
          channel(digits.substring(4, 6));
      return Color((channel(digits.substring(6, 8)) << 24) | color);
    default:
      throw FormatException('Not a color: $text');
  }
}

Color _parseRgbColor(String value, String text) {
  final open = value.indexOf('(');
  final close = value.lastIndexOf(')');
  if (open < 0 || close < open) throw FormatException('Not a color: $text');
  final name = value.substring(0, open).trim();
  final parts = value
      .substring(open + 1, close)
      .split(',')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.length < 3 || parts.length > 4) {
    throw FormatException('Not a color: $text');
  }
  int channel(String part) {
    final value = int.tryParse(part);
    if (value == null || value < 0 || value > 255) {
      throw FormatException('Not a color: $text');
    }
    return value;
  }

  final red = channel(parts[0]);
  final green = channel(parts[1]);
  final blue = channel(parts[2]);
  var alpha = 255;
  if (parts.length == 4) {
    final value = double.tryParse(parts[3]);
    if (value == null) throw FormatException('Not a color: $text');
    alpha = (value * 255).round().clamp(0, 255);
  }
  if (name == 'rgba' && parts.length == 3) {
    throw FormatException('Not a color: $text');
  }
  return Color((alpha << 24) | (red << 16) | (green << 8) | blue);
}

/// Parses a number of CSS.
///
/// The number is a plain number or a number with the unit `px`, which is the
/// unit of the toolkit.
double parseCssNumber(String text) {
  final value = text.trim().toLowerCase();
  final number = value.endsWith('px')
      ? value.substring(0, value.length - 2).trim()
      : value;
  final parsed = double.tryParse(number);
  if (parsed == null) throw FormatException('Not a number: $text');
  return parsed;
}

/// Parses a time of CSS.
///
/// The time is a number of milliseconds with the unit `ms`, or a number of
/// seconds with the unit `s`. A plain number is a number of milliseconds.
Duration parseCssDuration(String text) {
  final value = text.trim().toLowerCase();
  late final double factor;
  late final String number;
  if (value.endsWith('ms')) {
    factor = 1;
    number = value.substring(0, value.length - 2).trim();
  } else if (value.endsWith('s')) {
    factor = 1000;
    number = value.substring(0, value.length - 1).trim();
  } else {
    factor = 1;
    number = value;
  }
  final parsed = double.tryParse(number);
  if (parsed == null || parsed < 0) {
    throw FormatException('Not a time: $text');
  }
  return Duration(microseconds: (parsed * factor * 1000).round());
}

/// Parses a flag of CSS.
bool parseCssFlag(String text) {
  final value = text.trim().toLowerCase();
  if (value == 'true') return true;
  if (value == 'false') return false;
  throw FormatException('Not a flag: $text');
}

/// Parses the parts of a look of CSS.
///
/// The value holds the terms of the look: `linear-gradient` with the colors of
/// the gradient, `gloss` with the share of the shine, and `shadow` with the
/// color, the softness and the shift of the shadow.
CssLook parseCssLook(String text) {
  final value = text.trim();
  Color? gradientTop;
  Color? gradientBottom;
  double? gloss;
  Color? shadowColor;
  double? shadowBlur;
  double? shadowOffsetX;
  double? shadowOffsetY;
  var position = 0;
  while (position < value.length) {
    while (position < value.length && _isSpace(value[position])) {
      position++;
    }
    if (position >= value.length) break;
    final name = _readName(value, position);
    position = name.end;
    final arguments = <String>[];
    if (position < value.length && value[position] == '(') {
      final close = value.indexOf(')', position);
      if (close < 0) throw FormatException('Not a look: $text');
      final body = value.substring(position + 1, close);
      arguments.addAll(
        body
            .split(',')
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty),
      );
      position = close + 1;
    }
    switch (name.text) {
      case 'linear-gradient':
        if (arguments.length != 2) {
          throw FormatException('The gradient needs two colors: $text');
        }
        gradientTop = parseCssColor(arguments[0]);
        gradientBottom = parseCssColor(arguments[1]);
      case 'gloss':
        if (arguments.length != 1) {
          throw FormatException('The gloss needs one number: $text');
        }
        gloss = parseCssNumber(arguments[0]);
      case 'shadow':
        if (arguments.length != 4) {
          throw FormatException(
            'The shadow needs a color, a softness and two shifts: $text',
          );
        }
        shadowColor = parseCssColor(arguments[0]);
        shadowBlur = parseCssNumber(arguments[1]);
        shadowOffsetX = parseCssNumber(arguments[2]);
        shadowOffsetY = parseCssNumber(arguments[3]);
      default:
        throw FormatException('Unknown part of a look: ${name.text}');
    }
  }
  return CssLook(
    gradientTop: gradientTop,
    gradientBottom: gradientBottom,
    gloss: gloss,
    shadowColor: shadowColor,
    shadowBlur: shadowBlur,
    shadowOffsetX: shadowOffsetX,
    shadowOffsetY: shadowOffsetY,
  );
}

bool _isSpace(String character) =>
    character == ' ' || character == '\t' || character == '\n';

/// The name of a term of a value and the place where the name ends.
typedef _CssName = ({String text, int end});

_CssName _readName(String value, int position) {
  final start = position;
  while (position < value.length &&
      (value[position].toLowerCase().codeUnitAt(0) >= 97 &&
              value[position].toLowerCase().codeUnitAt(0) <= 122 ||
          value[position] == '-' ||
          value[position] == '_')) {
    position++;
  }
  if (position == start) {
    throw FormatException('Not a name: $value');
  }
  return (text: value.substring(start, position), end: position);
}

/// The colors of CSS that the parser of the toolkit knows.
const _cssNamedColors = <String, Color>{
  'transparent': Color(0x00000000),
  'black': Color(0xFF000000),
  'white': Color(0xFFFFFFFF),
  'red': Color(0xFFFF0000),
  'green': Color(0xFF008000),
  'lime': Color(0xFF00FF00),
  'blue': Color(0xFF0000FF),
  'yellow': Color(0xFFFFFF00),
  'cyan': Color(0xFF00FFFF),
  'aqua': Color(0xFF00FFFF),
  'magenta': Color(0xFFFF00FF),
  'fuchsia': Color(0xFFFF00FF),
  'gray': Color(0xFF808080),
  'grey': Color(0xFF808080),
  'silver': Color(0xFFC0C0C0),
  'maroon': Color(0xFF800000),
  'olive': Color(0xFF808000),
  'purple': Color(0xFF800080),
  'teal': Color(0xFF008080),
  'navy': Color(0xFF000080),
  'orange': Color(0xFFFFA500),
};

/// The CSS properties of a field of a choice.
///
/// The fields of a choice share the properties: the color of the value, the
/// fill of the field, the frame of it and the room around the value.
Map<String, CssPropertyBinding> _pickerFieldProperties() => {
  'color': _cssColor('color', PickerField.colorProperty),
  'background': _cssColor('background', PickerField.backgroundProperty),
  'border-color': _cssColor('border-color', PickerField.borderColorProperty),
  'border-width': _cssNumber('border-width', PickerField.borderWidthProperty),
  'border-radius': _cssNumber(
    'border-radius',
    PickerField.cornerRadiusProperty,
  ),
  'font-size': _cssNumber('font-size', PickerField.fontSizeProperty),
  'padding': _cssInsets('padding', PickerField.paddingProperty),
  'look': _cssLook('look', PickerField.lookProperty),
  'popup-background': _cssPlainColor(
    'popup-background',
    PickerField.popupBackgroundProperty,
  ),
  'popup-border-color': _cssPlainColor(
    'popup-border-color',
    PickerField.popupBorderColorProperty,
  ),
  'popup-border-width': _cssNumber(
    'popup-border-width',
    PickerField.popupBorderWidthProperty,
  ),
  'popup-text-color': _cssPlainColor(
    'popup-text-color',
    PickerField.popupTextColorProperty,
  ),
  'popup-muted-color': _cssPlainColor(
    'popup-muted-color',
    PickerField.popupMutedColorProperty,
  ),
  'popup-chosen-color': _cssPlainColor(
    'popup-chosen-color',
    PickerField.popupChosenColorProperty,
  ),
  'popup-chosen-background': _cssPlainColor(
    'popup-chosen-background',
    PickerField.popupChosenBackgroundProperty,
  ),
};

/// The CSS properties of a type of control.
///
/// The entry names the type in CSS, tells whether an element is a control of
/// that type, and holds the properties of that type that a rule of CSS can
/// set.
final class CssType {
  const CssType({
    required this.names,
    required this.matches,
    required this.properties,
  });

  /// The names of the type in CSS.
  final List<String> names;

  /// Whether the element is a control of that type.
  ///
  /// The control and every control that inherits from it are of that type.
  final bool Function(CssTarget element) matches;

  /// The properties of the type that a rule of CSS can set.
  final Map<String, CssPropertyBinding> properties;
}

/// The CSS properties of the controls of the toolkit.
///
/// The types stand in the order of the inheritance: a rule that names no type
/// uses the properties of every type that the control is, and the type that
/// comes later has the last word.
final cssTypes = <CssType>[
  CssType(
    names: const ['window'],
    matches: (element) => element is Window,
    properties: {
      'background': _cssColor('background', Window.backgroundProperty),
    },
  ),
  CssType(
    names: const ['control'],
    matches: (element) => element is Control,
    properties: {
      'focus-ring-color': _cssColor(
        'focus-ring-color',
        Control.focusRingColorProperty,
      ),
      'focus-ring-width': _cssNumber(
        'focus-ring-width',
        Control.focusRingWidthProperty,
      ),
      'focus-ring-offset': _cssNumber(
        'focus-ring-offset',
        Control.focusRingOffsetProperty,
      ),
      'ellipsize': _cssEllipsize('ellipsize', UIElement.ellipsizeProperty),
    },
  ),
  CssType(
    names: const ['label', 'text'],
    matches: (element) => element is Label,
    properties: {
      'color': _cssColor('color', Label.colorProperty),
      'font-size': _cssNumber('font-size', Label.fontSizeProperty),
      'font-weight': _cssFontWeight('font-weight', Label.fontWeightProperty),
    },
  ),
  CssType(
    names: const ['icon'],
    matches: (element) => element is Icon,
    properties: {'color': _cssColor('color', Icon.colorProperty)},
  ),
  CssType(
    names: const ['tab-control', 'tabs'],
    matches: (element) => element is TabControl,
    properties: {
      'label-color': _cssColor('label-color', TabControl.labelColorProperty),
      'selected-label-color': _cssColor(
        'selected-label-color',
        TabControl.selectedLabelColorProperty,
      ),
      'underline-color': _cssPlainColor(
        'underline-color',
        TabControl.underlineColorProperty,
      ),
      'divider-color': _cssPlainColor(
        'divider-color',
        TabControl.dividerColorProperty,
      ),
      'font-size': _cssNumber('font-size', TabControl.fontSizeProperty),
    },
  ),
  CssType(
    names: const ['tab-bar'],
    matches: (element) => element is TabBar,
    properties: {
      'divider-color': _cssPlainColor(
        'divider-color',
        TabBar.dividerColorProperty,
      ),
    },
  ),
  CssType(
    names: const ['tab-button'],
    matches: (element) => element is TabButton,
    properties: {
      'label-color': _cssColor('label-color', TabButton.labelColorProperty),
      'selected-label-color': _cssColor(
        'selected-label-color',
        TabButton.selectedLabelColorProperty,
      ),
      'hover-color': _cssColor('hover-color', TabButton.hoverColorProperty),
      'close-color': _cssColor('close-color', TabButton.closeColorProperty),
      'underline-color': _cssPlainColor(
        'underline-color',
        TabButton.underlineColorProperty,
      ),
      'font-size': _cssNumber('font-size', TabButton.fontSizeProperty),
    },
  ),
  CssType(
    names: const ['data-grid', 'table'],
    matches: (element) => element is DataGrid,
    properties: {
      'label-color': _cssColor('label-color', DataGrid.labelColorProperty),
      'header-label-color': _cssColor(
        'header-label-color',
        DataGrid.headerLabelColorProperty,
      ),
      'header-background-color': _cssPlainColor(
        'header-background-color',
        DataGrid.headerBackgroundColorProperty,
      ),
      'divider-color': _cssPlainColor(
        'divider-color',
        DataGrid.dividerColorProperty,
      ),
      'selection-color': _cssColor(
        'selection-color',
        DataGrid.selectionColorProperty,
      ),
      'hover-color': _cssColor('hover-color', DataGrid.hoverColorProperty),
      'alternating-row-color': _cssPlainColor(
        'alternating-row-color',
        DataGrid.alternatingRowColorProperty,
      ),
      'sort-indicator-color': _cssPlainColor(
        'sort-indicator-color',
        DataGrid.sortIndicatorColorProperty,
      ),
      'font-size': _cssNumber('font-size', DataGrid.fontSizeProperty),
      'row-height': _cssNumber('row-height', DataGrid.rowHeightProperty),
      'header-height': _cssNumber(
        'header-height',
        DataGrid.headerHeightProperty,
      ),
      'cell-padding': _cssNumber('cell-padding', DataGrid.cellPaddingProperty),
    },
  ),
  CssType(
    names: const ['button'],
    matches: (element) => element is Button,
    properties: {
      'background': _cssColor('background', Button.backgroundProperty),
      'border-color': _cssColor('border-color', Button.borderColorProperty),
      'border-width': _cssNumber('border-width', Button.borderWidthProperty),
      'border-radius': _cssNumber('border-radius', Button.cornerRadiusProperty),
      'padding': _cssInsets('padding', Button.paddingProperty),
      'look': _cssLook('look', Button.lookProperty),
      'is-default': _cssFlag('is-default', Button.isDefaultProperty),
    },
  ),
  CssType(
    names: const ['check-box', 'checkbutton'],
    matches: (element) => element is CheckBox,
    properties: {
      'color': _cssColor('color', CheckBox.colorProperty),
      'font-size': _cssNumber('font-size', CheckBox.fontSizeProperty),
      'box-fill-color': _cssColor(
        'box-fill-color',
        CheckBox.boxFillColorProperty,
      ),
      'box-checked-fill-color': _cssOptionalColor(
        'box-checked-fill-color',
        CheckBox.boxCheckedFillColorProperty,
      ),
      'box-border-color': _cssColor(
        'box-border-color',
        CheckBox.boxBorderColorProperty,
      ),
      'check-mark-color': _cssColor(
        'check-mark-color',
        CheckBox.checkMarkColorProperty,
      ),
      'box-radius': _cssNumber('box-radius', CheckBox.boxRadiusProperty),
      'box-border-width': _cssNumber(
        'box-border-width',
        CheckBox.boxBorderWidthProperty,
      ),
      'look': _cssLook('look', CheckBox.lookProperty),
    },
  ),
  CssType(
    names: const ['radio-button', 'radiobutton'],
    matches: (element) => element is RadioButton<dynamic>,
    properties: {
      'color': _cssColor('color', RadioButton.colorProperty),
      'font-size': _cssNumber('font-size', RadioButton.fontSizeProperty),
      'circle-fill-color': _cssColor(
        'circle-fill-color',
        RadioButton.circleFillColorProperty,
      ),
      'circle-checked-fill-color': _cssOptionalColor(
        'circle-checked-fill-color',
        RadioButton.circleCheckedFillColorProperty,
      ),
      'circle-color': _cssColor(
        'circle-color',
        RadioButton.circleColorProperty,
      ),
      'dot-color': _cssColor('dot-color', RadioButton.dotColorProperty),
      'look': _cssLook('look', RadioButton.lookProperty),
    },
  ),
  CssType(
    names: const ['switch', 'togglebutton'],
    matches: (element) => element is Switch,
    properties: {
      'color': _cssColor('color', Switch.colorProperty),
      'font-size': _cssNumber('font-size', Switch.fontSizeProperty),
      'track-on-color': _cssColor(
        'track-on-color',
        Switch.trackOnColorProperty,
      ),
      'track-off-color': _cssColor(
        'track-off-color',
        Switch.trackOffColorProperty,
      ),
      'thumb-color': _cssColor('thumb-color', Switch.thumbColorProperty),
      'look': _cssLook('look', Switch.lookProperty),
    },
  ),
  CssType(
    names: const ['slider'],
    matches: (element) => element is Slider,
    properties: {
      'track-color': _cssColor('track-color', Slider.trackColorProperty),
      'accent-color': _cssColor('accent-color', Slider.accentColorProperty),
      'thumb-color': _cssColor('thumb-color', Slider.thumbColorProperty),
      'look': _cssLook('look', Slider.lookProperty),
    },
  ),
  CssType(
    names: const ['progress-bar'],
    matches: (element) => element is ProgressBar,
    properties: {
      'track-color': _cssColor('track-color', ProgressBar.trackColorProperty),
      'accent-color': _cssColor(
        'accent-color',
        ProgressBar.accentColorProperty,
      ),
      'look': _cssLook('look', ProgressBar.lookProperty),
    },
  ),
  CssType(
    names: const ['separator'],
    matches: (element) => element is Separator,
    properties: {
      'color': _cssColor('color', Separator.colorProperty),
      'thickness': _cssNumber('thickness', Separator.thicknessProperty),
    },
  ),
  CssType(
    names: const ['border', 'frame'],
    matches: (element) => element is Border,
    properties: {
      'color': _cssColor('color', Border.colorProperty),
      'border-color': _cssColor('border-color', Border.borderColorProperty),
      'border-width': _cssNumber('border-width', Border.borderWidthProperty),
      'border-radius': _cssNumber('border-radius', Border.cornerRadiusProperty),
      'padding': _cssInsets('padding', Border.paddingProperty),
      'look': _cssLook('look', Border.lookProperty),
    },
  ),
  CssType(
    names: const ['text-box', 'entry'],
    matches: (element) => element is TextBox,
    properties: {
      'color': _cssColor('color', TextBox.colorProperty),
      'background': _cssColor('background', TextBox.backgroundProperty),
      'selection-color': _cssColor(
        'selection-color',
        TextBox.selectionColorProperty,
      ),
      'caret-color': _cssColor('caret-color', TextBox.caretColorProperty),
      'border-color': _cssColor('border-color', TextBox.borderColorProperty),
      'border-width': _cssNumber('border-width', TextBox.borderWidthProperty),
      'border-radius': _cssNumber(
        'border-radius',
        TextBox.cornerRadiusProperty,
      ),
      'font-size': _cssNumber('font-size', TextBox.fontSizeProperty),
      'font-family': _cssText('font-family', TextBox.fontFamilyProperty),
      'padding': _cssInsets('padding', TextBox.paddingProperty),
      'look': _cssLook('look', TextBox.lookProperty),
    },
  ),
  CssType(
    names: const ['search-field'],
    matches: (element) => element is SearchField,
    properties: {
      'clear-color': _cssColor('clear-color', SearchField.clearColorProperty),
    },
  ),
  CssType(
    names: const ['number-field'],
    matches: (element) => element is NumberField,
    properties: {
      'spin-color': _cssColor('spin-color', NumberField.spinColorProperty),
    },
  ),
  CssType(
    names: const ['text-area'],
    matches: (element) => element is TextArea,
    properties: {
      'color': _cssColor('color', TextArea.colorProperty),
      'background': _cssColor('background', TextArea.backgroundProperty),
      'selection-color': _cssColor(
        'selection-color',
        TextArea.selectionColorProperty,
      ),
      'caret-color': _cssColor('caret-color', TextArea.caretColorProperty),
      'border-color': _cssColor('border-color', TextArea.borderColorProperty),
      'border-width': _cssNumber('border-width', TextArea.borderWidthProperty),
      'border-radius': _cssNumber(
        'border-radius',
        TextArea.cornerRadiusProperty,
      ),
      'font-size': _cssNumber('font-size', TextArea.fontSizeProperty),
      'padding': _cssInsets('padding', TextArea.paddingProperty),
      'look': _cssLook('look', TextArea.lookProperty),
    },
  ),
  CssType(
    names: const ['combo-box'],
    matches: (element) => element is ComboBox,
    properties: {
      'color': _cssColor('color', ComboBox.colorProperty),
      'background': _cssColor('background', ComboBox.backgroundProperty),
      'border-color': _cssColor('border-color', ComboBox.borderColorProperty),
      'border-width': _cssNumber('border-width', ComboBox.borderWidthProperty),
      'border-radius': _cssNumber(
        'border-radius',
        ComboBox.cornerRadiusProperty,
      ),
      'font-size': _cssNumber('font-size', ComboBox.fontSizeProperty),
      'padding': _cssInsets('padding', ComboBox.paddingProperty),
      'look': _cssLook('look', ComboBox.lookProperty),
    },
  ),
  CssType(
    names: const ['list-view'],
    matches: (element) => element is ListView,
    properties: {
      'selection-color': _cssColor(
        'selection-color',
        ListView.selectionColorProperty,
      ),
      'hover-color': _cssColor('hover-color', ListView.hoverColorProperty),
      'row-height': _cssNumber('row-height', ListView.rowHeightProperty),
      'row-radius': _cssNumber('row-radius', ListView.rowRadiusProperty),
      'row-margin': _cssInsets('row-margin', ListView.rowMarginProperty),
      'row-padding': _cssInsets('row-padding', ListView.rowPaddingProperty),
    },
  ),
  CssType(
    names: const ['list-box', 'listbox'],
    matches: (element) => element is ListBox,
    properties: {
      'background': _cssColor('background', ListBox.backgroundColorProperty),
      'border-color': _cssColor('border-color', ListBox.borderColorProperty),
      'border-width': _cssNumber('border-width', ListBox.borderWidthProperty),
      'border-radius': _cssNumber(
        'border-radius',
        ListBox.cornerRadiusProperty,
      ),
      'look': _cssLook('look', ListBox.lookProperty),
      'separator-color': _cssColor(
        'separator-color',
        ListBox.separatorColorProperty,
      ),
      'row-margin': _cssInsets('row-margin', ListBox.rowMarginProperty),
    },
  ),
  CssType(
    names: const ['tree-view'],
    matches: (element) => element is TreeView,
    properties: {
      'selection-color': _cssColor(
        'selection-color',
        TreeView.selectionColorProperty,
      ),
      'hover-color': _cssColor('hover-color', TreeView.hoverColorProperty),
      'marker-color': _cssColor('marker-color', TreeView.markerColorProperty),
      'guide-color': _cssColor('guide-color', TreeView.guideColorProperty),
      'row-height': _cssNumber('row-height', TreeView.rowHeightProperty),
      'row-radius': _cssNumber('row-radius', TreeView.rowRadiusProperty),
      'row-margin': _cssInsets('row-margin', TreeView.rowMarginProperty),
      'row-padding': _cssInsets('row-padding', TreeView.rowPaddingProperty),
      'indent-width': _cssNumber('indent-width', TreeView.indentWidthProperty),
    },
  ),
  CssType(
    names: const ['menu'],
    matches: (element) => element is Menu,
    properties: {
      'background': _cssColor('background', Menu.backgroundProperty),
      'border-color': _cssColor('border-color', Menu.borderColorProperty),
      'border-width': _cssNumber('border-width', Menu.borderWidthProperty),
      'border-radius': _cssNumber('border-radius', Menu.cornerRadiusProperty),
      'look': _cssLook('look', Menu.lookProperty),
    },
  ),
  CssType(
    names: const ['menu-item'],
    matches: (element) => element is MenuItem,
    properties: {
      'color': _cssColor('color', MenuItem.colorProperty),
      'font-size': _cssNumber('font-size', MenuItem.fontSizeProperty),
      'highlight-color': _cssColor(
        'highlight-color',
        MenuItem.highlightColorProperty,
      ),
      'separator-color': _cssPlainColor(
        'separator-color',
        MenuItem.separatorColorProperty,
      ),
    },
  ),
  CssType(
    names: const ['menu-bar'],
    matches: (element) => element is MenuBar,
    properties: {
      'background': _cssPlainColor('background', MenuBar.backgroundProperty),
      'look': _cssLook('look', MenuBar.lookProperty),
    },
  ),
  CssType(
    names: const ['menu-bar-item'],
    matches: (element) => element is MenuBarItem,
    properties: {
      'color': _cssColor('color', MenuBarItem.colorProperty),
      'font-size': _cssNumber('font-size', MenuBarItem.fontSizeProperty),
      'highlight-color': _cssColor(
        'highlight-color',
        MenuBarItem.highlightColorProperty,
      ),
    },
  ),
  CssType(
    names: const ['toast'],
    matches: (element) => element is Toast,
    properties: {
      'background': _cssPlainColor('background', Toast.backgroundProperty),
      'border-color': _cssPlainColor('border-color', Toast.borderColorProperty),
      'border-width': _cssNumber('border-width', Toast.borderWidthProperty),
      'border-radius': _cssNumber('border-radius', Toast.cornerRadiusProperty),
      'padding': _cssInsets('padding', Toast.paddingProperty),
      'look': _cssLook('look', Toast.lookProperty),
    },
  ),
  CssType(
    names: const ['expander'],
    matches: (element) => element is Expander,
    properties: {
      'title-color': _cssColor('title-color', Expander.titleColorProperty),
      'arrow-color': _cssColor('arrow-color', Expander.arrowColorProperty),
      'header-height': _cssNumber(
        'header-height',
        Expander.headerHeightProperty,
      ),
      'header-font-size': _cssNumber(
        'header-font-size',
        Expander.headerFontSizeProperty,
      ),
    },
  ),
  CssType(
    names: const ['group-box'],
    matches: (element) => element is GroupBox,
    properties: {
      'header-color': _cssColor('header-color', GroupBox.headerColorProperty),
      'header-font-size': _cssNumber(
        'header-font-size',
        GroupBox.headerFontSizeProperty,
      ),
      'border-color': _cssColor('border-color', GroupBox.borderColorProperty),
      'border-width': _cssNumber('border-width', GroupBox.borderWidthProperty),
      'border-radius': _cssNumber(
        'border-radius',
        GroupBox.cornerRadiusProperty,
      ),
      'padding': _cssInsets('padding', GroupBox.paddingProperty),
    },
  ),
  CssType(
    names: const ['hyperlink', 'link'],
    matches: (element) => element is Hyperlink,
    properties: {
      'color': _cssColor('color', Hyperlink.colorProperty),
      'font-size': _cssNumber('font-size', Hyperlink.fontSizeProperty),
      'is-underlined': _cssFlag(
        'is-underlined',
        Hyperlink.isUnderlinedProperty,
      ),
    },
  ),
  CssType(
    names: const ['scroll-bar'],
    matches: (element) => element is ScrollBar,
    properties: {
      'track-color': _cssColor('track-color', ScrollBar.trackColorProperty),
      'thumb-color': _cssColor('thumb-color', ScrollBar.thumbColorProperty),
      'arrow-color': _cssColor('arrow-color', ScrollBar.arrowColorProperty),
      'look': _cssLook('look', ScrollBar.lookProperty),
    },
  ),
  CssType(
    names: const ['navigation-split-view', 'navigation-splitview'],
    matches: (element) => element is NavigationSplitView,
    properties: {
      'background': _cssPlainColor(
        'background',
        NavigationSplitView.sidebarBackgroundProperty,
      ),
      'handle-color': _cssColor(
        'handle-color',
        SplitViewBase.handleColorProperty,
      ),
      'shadow-color': _cssPlainColor(
        'shadow-color',
        SplitViewBase.shadowColorProperty,
      ),
      'shadow-blur': _cssNumber(
        'shadow-blur',
        SplitViewBase.shadowBlurProperty,
      ),
    },
  ),
  CssType(
    names: const ['overlay-split-view', 'overlay-splitview'],
    matches: (element) => element is OverlaySplitView,
    properties: {
      'background': _cssPlainColor(
        'background',
        OverlaySplitView.overlayBackgroundProperty,
      ),
      'handle-color': _cssColor(
        'handle-color',
        SplitViewBase.handleColorProperty,
      ),
      'shadow-color': _cssPlainColor(
        'shadow-color',
        SplitViewBase.shadowColorProperty,
      ),
      'shadow-blur': _cssNumber(
        'shadow-blur',
        SplitViewBase.shadowBlurProperty,
      ),
    },
  ),
  CssType(
    names: const ['surface'],
    matches: (element) => element is Surface,
    properties: {
      'background': _cssColor('background', Surface.backgroundProperty),
      'border-color': _cssColor('border-color', Surface.borderColorProperty),
      'border-width': _cssNumber('border-width', Surface.borderWidthProperty),
      'border-radius': _cssNumber(
        'border-radius',
        Surface.cornerRadiusProperty,
      ),
      'padding': _cssInsets('padding', Surface.paddingProperty),
      'look': _cssLook('look', Surface.lookProperty),
    },
  ),
  CssType(
    names: const ['card'],
    matches: (element) => element is Card,
    properties: {'look': _cssLook('look', Surface.lookProperty)},
  ),
  CssType(
    names: const ['badge'],
    matches: (element) => element is Badge,
    properties: {
      'background': _cssColor('background', Badge.backgroundProperty),
      'color': _cssColor('color', Badge.colorProperty),
      'font-size': _cssNumber('font-size', Badge.fontSizeProperty),
      'border-radius': _cssNumber('border-radius', Badge.cornerRadiusProperty),
      'padding': _cssInsets('padding', Badge.paddingProperty),
      'look': _cssLook('look', Badge.lookProperty),
    },
  ),
  CssType(
    names: const ['chip'],
    matches: (element) => element is Chip,
    properties: {
      'background': _cssColor('background', Chip.backgroundProperty),
      'color': _cssColor('color', Chip.colorProperty),
      'border-color': _cssColor('border-color', Chip.borderColorProperty),
      'border-width': _cssNumber('border-width', Chip.borderWidthProperty),
      'border-radius': _cssNumber('border-radius', Chip.cornerRadiusProperty),
      'padding': _cssInsets('padding', Chip.paddingProperty),
      'font-size': _cssNumber('font-size', Chip.fontSizeProperty),
      'look': _cssLook('look', Chip.lookProperty),
    },
  ),
  CssType(
    names: const ['dialog'],
    matches: (element) => element is Dialog,
    properties: {
      'background': _cssColor('background', Dialog.backgroundProperty),
      'border-color': _cssColor('border-color', Dialog.borderColorProperty),
      'border-width': _cssNumber('border-width', Dialog.borderWidthProperty),
      'border-radius': _cssNumber('border-radius', Dialog.cornerRadiusProperty),
      'padding': _cssInsets('padding', Dialog.paddingProperty),
      'look': _cssLook('look', Dialog.lookProperty),
    },
  ),
  CssType(
    names: const ['picker-field'],
    matches: (element) => element is PickerField,
    properties: _pickerFieldProperties(),
  ),
  CssType(
    names: const ['date-picker'],
    matches: (element) => element is DatePicker,
    properties: _pickerFieldProperties(),
  ),
  CssType(
    names: const ['time-picker'],
    matches: (element) => element is TimePicker,
    properties: _pickerFieldProperties(),
  ),
  CssType(
    names: const ['color-picker'],
    matches: (element) => element is ColorPicker,
    properties: {
      ..._pickerFieldProperties(),
      'selected-color': _cssPlainColor(
        'selected-color',
        ColorPicker.selectedColorProperty,
      ),
    },
  ),
  CssType(
    names: const ['auto-complete'],
    matches: (element) => element is AutoCompleteBox,
    properties: {
      'suggestion-color': _cssPlainColor(
        'suggestion-color',
        AutoCompleteBox.suggestionColorProperty,
      ),
      'chosen-suggestion-color': _cssPlainColor(
        'chosen-suggestion-color',
        AutoCompleteBox.chosenSuggestionColorProperty,
      ),
      'chosen-suggestion-background': _cssPlainColor(
        'chosen-suggestion-background',
        AutoCompleteBox.chosenSuggestionBackgroundProperty,
      ),
      'suggestion-background': _cssPlainColor(
        'suggestion-background',
        AutoCompleteBox.suggestionBackgroundProperty,
      ),
      'suggestion-border-color': _cssPlainColor(
        'suggestion-border-color',
        AutoCompleteBox.suggestionBorderColorProperty,
      ),
      'suggestion-border-width': _cssNumber(
        'suggestion-border-width',
        AutoCompleteBox.suggestionBorderWidthProperty,
      ),
    },
  ),
  CssType(
    names: const ['popup-layer'],
    matches: (element) => element is PopupLayer,
    properties: {
      'arrow-size': _cssNumber('arrow-size', PopupLayer.arrowSizeProperty),
      'arrow-color': _cssPlainColor(
        'arrow-color',
        PopupLayer.arrowColorProperty,
      ),
      'arrow-border-color': _cssPlainColor(
        'arrow-border-color',
        PopupLayer.arrowBorderColorProperty,
      ),
      'animation-duration': _cssDuration(
        'animation-duration',
        PopupLayer.animationDurationProperty,
      ),
      'animation-scale': _cssNumber(
        'animation-scale',
        PopupLayer.animationScaleProperty,
      ),
    },
  ),
  CssType(
    names: const ['status-bar'],
    matches: (element) => element is StatusBar,
    properties: {
      'color': _cssColor('color', StatusBar.colorProperty),
      'background': _cssPlainColor('background', StatusBar.backgroundProperty),
      'font-size': _cssNumber('font-size', StatusBar.fontSizeProperty),
      'look': _cssLook('look', StatusBar.lookProperty),
    },
  ),
  CssType(
    names: const ['tooltip-card'],
    matches: (element) => element is TooltipCard,
    properties: {
      'background': _cssColor('background', TooltipCard.backgroundProperty),
      'color': _cssColor('color', TooltipCard.colorProperty),
      'font-size': _cssNumber('font-size', TooltipCard.fontSizeProperty),
      'border-radius': _cssNumber(
        'border-radius',
        TooltipCard.cornerRadiusProperty,
      ),
      'padding': _cssInsets('padding', TooltipCard.paddingProperty),
      'look': _cssLook('look', TooltipCard.lookProperty),
    },
  ),
];

CssStateProperty<T, Color> _cssColor<T>(
  String name,
  DuiProperty<T, StateValue<Color>> property,
) => CssStateProperty<T, Color>(
  name: name,
  property: property,
  parse: parseCssColor,
);

CssValueProperty<T, Color> _cssPlainColor<T>(
  String name,
  DuiProperty<T, Color> property,
) => CssValueProperty<T, Color>(
  name: name,
  property: property,
  parse: parseCssColor,
);

/// A binding of a property that holds a color or nothing.
///
/// The property of such a color is empty until a rule of CSS gives it a
/// color, so the control keeps its own color until then.
CssValueProperty<T, Color?> _cssOptionalColor<T>(
  String name,
  DuiProperty<T, Color?> property,
) => CssValueProperty<T, Color?>(
  name: name,
  property: property,
  parse: parseCssColor,
);

/// A binding of a property that holds a text.
///
/// The text of the rule is the value of the property, and the spaces around
/// it are cut away.
CssValueProperty<T, String?> _cssText<T>(
  String name,
  DuiProperty<T, String?> property,
) => CssValueProperty<T, String?>(
  name: name,
  property: property,
  parse: (text) => text.trim(),
);

CssValueProperty<T, double> _cssNumber<T>(
  String name,
  DuiProperty<T, double> property,
) => CssValueProperty<T, double>(
  name: name,
  property: property,
  parse: parseCssNumber,
);

/// A binding of a property that holds the weight of a font.
CssValueProperty<T, int> _cssFontWeight<T>(
  String name,
  DuiProperty<T, int> property,
) => CssValueProperty<T, int>(
  name: name,
  property: property,
  parse: parseCssFontWeight,
);

/// Parses the weight of a font of CSS.
///
/// The weight is a number from 1 to 1000, or one of the names `normal` and
/// `bold`, which stand for 400 and 700.
int parseCssFontWeight(String text) {
  final value = text.trim().toLowerCase();
  if (value == 'normal') return TextLayoutOptions.normalFontWeight;
  if (value == 'bold') return TextLayoutOptions.boldFontWeight;
  final parsed = int.tryParse(value);
  if (parsed == null || parsed < 1 || parsed > 1000) {
    throw FormatException('Not a weight of a font: $text');
  }
  return parsed;
}

CssValueProperty<T, Duration> _cssDuration<T>(
  String name,
  DuiProperty<T, Duration> property,
) => CssValueProperty<T, Duration>(
  name: name,
  property: property,
  parse: parseCssDuration,
);

CssValueProperty<T, bool> _cssFlag<T>(
  String name,
  DuiProperty<T, bool> property,
) => CssValueProperty<T, bool>(
  name: name,
  property: property,
  parse: parseCssFlag,
);

/// Parses the way a text is cut.
Ellipsize parseCssEllipsize(String text) {
  final value = text.trim().toLowerCase();
  for (final mode in Ellipsize.values) {
    if (mode.name == value) return mode;
  }
  throw FormatException('Not a way to cut a text: $text');
}

CssValueProperty<UIElement, Ellipsize> _cssEllipsize(
  String name,
  DuiProperty<UIElement, Ellipsize> property,
) => CssValueProperty<UIElement, Ellipsize>(
  name: name,
  property: property,
  parse: parseCssEllipsize,
);

CssValueProperty<T, EdgeInsets> _cssInsets<T>(
  String name,
  DuiProperty<T, EdgeInsets> property,
) => CssValueProperty<T, EdgeInsets>(
  name: name,
  property: property,
  parse: parseCssInsets,
);

CssStateProperty<T, ControlLook> _cssLook<T>(
  String name,
  DuiProperty<T, StateValue<ControlLook>> property,
) => CssStateProperty<T, ControlLook>(
  name: name,
  property: property,
  parse: parseCssLook,
  merge: (current, parsed) => (parsed as CssLook).mergeInto(current),
);

/// Parses the insets of CSS.
///
/// The value holds the sides of the insets: one number for all of them, two
/// numbers for the horizontal and the vertical sides, and four numbers for
/// every side of its own.
EdgeInsets parseCssInsets(String text) {
  final parts = text
      .split(' ')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  switch (parts.length) {
    case 1:
      return EdgeInsets.all(parseCssNumber(parts[0]));
    case 2:
      return EdgeInsets.symmetric(
        horizontal: parseCssNumber(parts[0]),
        vertical: parseCssNumber(parts[1]),
      );
    case 3:
      return EdgeInsets.only(
        left: parseCssNumber(parts[0]),
        top: parseCssNumber(parts[1]),
        right: parseCssNumber(parts[2]),
      );
    case 4:
      return EdgeInsets.only(
        left: parseCssNumber(parts[0]),
        top: parseCssNumber(parts[1]),
        right: parseCssNumber(parts[2]),
        bottom: parseCssNumber(parts[3]),
      );
    default:
      throw FormatException('Not a set of insets: $text');
  }
}

/// The entry of the types that the name of CSS names.
CssType? cssTypeByName(String name) {
  for (final type in cssTypes) {
    if (type.names.contains(name)) return type;
  }
  return null;
}

/// The parser of the value of every property that a rule of CSS can set.
Map<String, Object? Function(String)>? _cssValueParsers;

Map<String, Object? Function(String)> get cssValueParsers =>
    _cssValueParsers ??= _buildCssValueParsers();

Map<String, Object? Function(String)> _buildCssValueParsers() {
  final result = <String, Object? Function(String)>{};
  for (final type in cssTypes) {
    for (final property in type.properties.values) {
      result.putIfAbsent(property.name, () => property.parse);
    }
  }
  return result;
}
