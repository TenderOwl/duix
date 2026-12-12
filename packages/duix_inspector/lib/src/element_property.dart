// The mirrors read the values of every enumeration, so no table of names is
// needed. They are deprecated, but no other way reads a type at run time.
// ignore: deprecated_member_use
import 'dart:mirrors';

import 'package:duix/dui.dart';

import 'mirrored_property.dart';

/// The way the inspector edits a property.
enum ElementPropertyKind {
  /// A flag: the inspector shows a check box.
  flag,

  /// A value of a list: the inspector shows the names of the values.
  choice,

  /// A value that is written as a text: a number, a color, a text, a set of
  /// insets.
  text,

  /// A value that the inspector shows and does not edit.
  readOnly,
}

/// A property of an element as the inspector shows it.
///
/// A property comes from one of four places: from the registry of CSS, which
/// knows the look of every control and how the text of a value is parsed; from
/// the list of the properties of the content in this file — the text of a
/// label, the flag of a check box, the value of a slider; from a plain field of
/// the element, like the visibility; or from the classes of the element, which
/// the mirrors of Dart read.
final class ElementProperty {
  const ElementProperty._({
    required this.name,
    required this.kind,
    this.property,
    this.binding,
    this.parse,
    this.parseWith,
    this.choices,
    this.readField,
    this.writeField,
  });

  /// A property of the registry of CSS.
  ///
  /// The parser of the binding reads the text of a value, and a property that
  /// holds a value for every state of the control keeps the values of the
  /// other states when the resting value is edited.
  factory ElementProperty.css(CssPropertyBinding binding) {
    final choices = _choicesOf(binding.property.defaultValue, null);
    return ElementProperty._(
      name: binding.name,
      kind: _kindOf(binding.parse, choices, binding.property.defaultValue),
      property: binding.property,
      binding: binding,
      parse: binding.parse,
      choices: choices,
    );
  }

  /// A property of the content of a control.
  ///
  /// The parser is built from the type of the default value of the property
  /// when the call gives none: a flag, a whole number, a number, a text or the
  /// name of a value of an enumeration.
  factory ElementProperty.content(
    DuiProperty<dynamic, dynamic> property, {
    Object? Function(String text)? parse,
    List<Object>? choices,
  }) {
    final resolvedChoices = _choicesOf(property.defaultValue, choices);
    final resolvedParse =
        parse ??
        (resolvedChoices != null
            ? _choiceParser(resolvedChoices)
            : _parserOf(property.defaultValue));
    return ElementProperty._(
      name: property.name,
      kind: _kindOf(resolvedParse, resolvedChoices, property.defaultValue),
      property: property,
      parse: resolvedParse,
      choices: resolvedChoices,
    );
  }

  /// A plain field of the element, which is not a layered property.
  factory ElementProperty.field(
    String name, {
    required Object? Function(UIElement element) read,
    required void Function(UIElement element, Object? value) write,
  }) => ElementProperty._(
    name: name,
    kind: ElementPropertyKind.flag,
    readField: read,
    writeField: write,
    parse: _parseFlag,
  );

  /// A property that the mirrors of Dart found on the classes of an element.
  ///
  /// The parser reads the text of a value with the element at hand, so a value
  /// that holds a state of its own keeps the states that are not edited. The
  /// writer stands in for the plain write of the local layer: it goes through
  /// the setter of the element when the element has one.
  factory ElementProperty.mirrored({
    required String name,
    required ElementPropertyKind kind,
    required DuiProperty<dynamic, dynamic> property,
    required void Function(UIElement element, Object? value) write,
    Object? Function(UIElement element, String text)? parseWith,
    List<Object>? choices,
  }) => ElementProperty._(
    name: name,
    kind: kind,
    property: property,
    parseWith: parseWith,
    choices: choices,
    writeField: write,
  );

  /// The name of the property in the panel.
  final String name;

  /// The way the panel edits the property.
  final ElementPropertyKind kind;

  /// The layered property of the element, when the value has layers.
  final DuiProperty<dynamic, dynamic>? property;

  /// The binding of CSS, when the property comes from the registry of CSS.
  final CssPropertyBinding? binding;

  /// Reads the text of a value, when the property can be edited.
  final Object? Function(String text)? parse;

  /// Reads the text of a value with the element at hand, when the property can
  /// be edited and the value depends on the value the element holds now.
  final Object? Function(UIElement element, String text)? parseWith;

  /// The values a choice offers.
  final List<Object>? choices;

  /// Reads a plain field of the element.
  final Object? Function(UIElement element)? readField;

  /// Writes a plain field of the element.
  final void Function(UIElement element, Object? value)? writeField;

  /// Whether the property can be edited.
  bool get isEditable => kind != ElementPropertyKind.readOnly;

  /// Whether the value of the property comes from the layers of the element.
  bool get isLayered => property != null;
}

/// The properties of an element in the order the panel shows them.
///
/// The plain fields come first, then the properties of the content of the
/// control, then the properties of the registry of CSS that the control has,
/// then every other property that the classes of the element declare. A
/// property that is already in the list does not come twice.
List<ElementProperty> propertiesOf(UIElement element) {
  final result = <ElementProperty>[];
  final seen = <DuiProperty<dynamic, dynamic>>{};

  void addLayered(ElementProperty entry) {
    final property = entry.property;
    if (property == null || !seen.add(property)) return;
    result.add(entry);
  }

  result.add(
    ElementProperty.field(
      'isVisible',
      read: (element) => element.isVisible,
      write: (element, value) => element.isVisible = value! as bool,
    ),
  );
  result.add(
    ElementProperty.field(
      'isEnabled',
      read: (element) => element.isEnabled,
      write: (element, value) => element.isEnabled = value! as bool,
    ),
  );

  for (final entry in _contentProperties(element)) {
    addLayered(entry);
  }

  for (final type in cssTypes) {
    if (!type.matches(element)) continue;
    for (final binding in type.properties.values) {
      addLayered(ElementProperty.css(binding));
    }
  }

  for (final entry in mirroredPropertiesOf(element)) {
    addLayered(entry);
  }
  return result;
}

/// The value that the element holds for the property right now.
Object? readProperty(UIElement element, ElementProperty entry) {
  final property = entry.property;
  if (property == null) return entry.readField!(element);
  return element.getValue<dynamic>(property);
}

/// The layer the value of the property comes from.
///
/// A plain field of the element has no layers, so the source is null.
DuiValueSource? sourceOf(UIElement element, ElementProperty entry) {
  final property = entry.property;
  if (property == null) return null;
  return element.getValueSource<dynamic>(property);
}

/// Reads the text of a value of the property.
///
/// A property that holds a value for every state of the control gets a value
/// that keeps the other states and takes the new resting value. The method
/// throws a [FormatException] when the text is not a value of the property.
Object? parseProperty(UIElement element, ElementProperty entry, String text) {
  final parseWith = entry.parseWith;
  if (parseWith != null) return parseWith(element, text);
  final parse = entry.parse;
  if (parse == null) {
    final choices = entry.choices;
    if (choices != null) return _choiceParser(choices)(text);
    throw FormatException('The property ${entry.name} cannot be edited.');
  }
  final parsed = parse(text);
  final binding = entry.binding;
  if (binding == null || !binding.hasStates) return parsed;
  // The binding of CSS builds a value from the rules of a stylesheet alone, so
  // the states that the stylesheet does not name would go away. The inspector
  // edits one state and keeps the others, so it names every state that the
  // value holds now.
  final current = readProperty(element, entry);
  final branches = <CssState, List<CssValuePart>>{
    CssState.none: [CssValuePart(parsed, 0, 0)],
  };
  if (current is StateValue) {
    void keep(CssState state, Object? value) {
      if (value != null) branches[state] = [CssValuePart(value, 0, 0)];
    }

    keep(CssState.hovered, current.hovered);
    keep(CssState.pressed, current.pressed);
    keep(CssState.focused, current.focused);
    keep(CssState.disabled, current.disabled);
  }
  return binding.buildValue(current, branches);
}

/// Writes the value of the property into the element.
///
/// The value is written into the local layer, so it stands above the value of
/// a style, of a theme and of a binding, and the element shows it at once.
void writeProperty(UIElement element, ElementProperty entry, Object? value) {
  final writeField = entry.writeField;
  if (writeField != null) {
    writeField(element, value);
    return;
  }
  final property = entry.property;
  if (property == null) return;
  if (!property.accepts(value)) {
    throw ArgumentError.value(
      value,
      entry.name,
      'The value does not fit the property.',
    );
  }
  element.setLocalValue<dynamic>(property, value);
}

/// Takes the local value of the property away.
///
/// The value of the property falls back to the layer under it: the binding,
/// the style, the theme, the inherited value or the default.
void resetProperty(UIElement element, ElementProperty entry) {
  final property = entry.property;
  if (property == null) return;
  element.clearLocalValue<dynamic>(property);
}

/// The text of a value as the panel shows it.
///
/// A color is written the way CSS writes it: `#RRGGBB`, and `#RRGGBBAA` when
/// the color is not opaque, so the text of the panel can be read by the parser
/// of CSS without a change. A set of insets is written as four numbers, a time
/// as a number of milliseconds, and a list of texts as a list with commas.
String formatPropertyValue(Object? value) {
  if (value == null) return '';
  if (value is StateValue) return formatPropertyValue(value.normal);
  if (value is Color) return _formatColor(value);
  if (value is double) return _formatNumber(value);
  if (value is String) return value;
  if (value is bool || value is num) return value.toString();
  if (value is EdgeInsets) {
    return [
      value.left,
      value.top,
      value.right,
      value.bottom,
    ].map(_formatNumber).join(' ');
  }
  if (value is Duration) return '${value.inMilliseconds}ms';
  if (value is List<String>) return value.join(', ');
  if (enumValuesOf(value.runtimeType) != null) return _nameOf(value);
  return value.toString();
}

/// The name of the layer a value comes from.
String describeValueSource(DuiValueSource source) => switch (source) {
  DuiValueSource.defaultValue => 'default',
  DuiValueSource.inherited => 'inherited',
  DuiValueSource.implicit => 'theme',
  DuiValueSource.style => 'style',
  DuiValueSource.binding => 'binding',
  DuiValueSource.local => 'local',
  DuiValueSource.animation => 'animation',
};

/// The values of the enumeration of the given type.
///
/// The list is null when the type is not an enumeration. The mirrors of Dart
/// read the values, so every enumeration of duix and of a program that uses it
/// can be edited as a list, without a table of names in the inspector.
List<Object>? enumValuesOf(Type type) {
  if (_enumValues.containsKey(type)) return _enumValues[type];
  List<Object>? values;
  try {
    final mirror = reflectClass(type);
    if (mirror.isEnum) {
      final field = mirror.getField(#values).reflectee;
      if (field is List<Object>) values = List<Object>.unmodifiable(field);
    }
  } on Object {
    values = null;
  }
  return _enumValues[type] = values;
}

final _enumValues = <Type, List<Object>?>{};

/// The properties of the content of the controls that the inspector knows.
List<ElementProperty> _contentProperties(UIElement element) {
  final result = <ElementProperty>[];
  if (element is Label) {
    result.add(ElementProperty.content(Label.textProperty));
  }
  if (element is SelectableLabel) {
    result.add(ElementProperty.content(SelectableLabel.textProperty));
  }
  if (element is CheckBox) {
    result.add(ElementProperty.content(CheckBox.textProperty));
    result.add(ElementProperty.content(CheckBox.isCheckedProperty));
  }
  if (element is Switch) {
    result.add(ElementProperty.content(Switch.textProperty));
    result.add(ElementProperty.content(Switch.isCheckedProperty));
  }
  if (element is RadioButton) {
    result.add(ElementProperty.content(RadioButton.textProperty));
    result.add(ElementProperty.content(RadioButton.isCheckedProperty));
  }
  if (element is Hyperlink) {
    result.add(ElementProperty.content(Hyperlink.textProperty));
    result.add(ElementProperty.content(Hyperlink.isUnderlinedProperty));
  }
  if (element is Badge) {
    result.add(ElementProperty.content(Badge.textProperty));
  }
  if (element is TextBox) {
    result.add(ElementProperty.content(TextBox.textProperty));
  }
  if (element is TextArea) {
    result.add(ElementProperty.content(TextArea.textProperty));
  }
  if (element is Button) {
    result.add(ElementProperty.content(Button.isDefaultProperty));
  }
  if (element is Slider) {
    result.add(ElementProperty.content(Slider.valueProperty));
    result.add(ElementProperty.content(Slider.minimumProperty));
    result.add(ElementProperty.content(Slider.maximumProperty));
    result.add(ElementProperty.content(Slider.stepProperty));
    result.add(
      ElementProperty.content(
        Slider.orientationProperty,
        choices: enumValuesOf(Orientation),
      ),
    );
  }
  if (element is ProgressBar) {
    result.add(ElementProperty.content(ProgressBar.valueProperty));
    result.add(ElementProperty.content(ProgressBar.isIndeterminateProperty));
    result.add(
      ElementProperty.content(
        ProgressBar.orientationProperty,
        choices: enumValuesOf(Orientation),
      ),
    );
  }
  if (element is NumberField) {
    result.add(
      ElementProperty.content(
        NumberField.valueProperty,
        parse: _parseOptionalNumber,
      ),
    );
    result.add(ElementProperty.content(NumberField.minimumProperty));
    result.add(ElementProperty.content(NumberField.maximumProperty));
    result.add(ElementProperty.content(NumberField.stepProperty));
    result.add(ElementProperty.content(NumberField.digitsProperty));
  }
  return result;
}

ElementPropertyKind _kindOf(
  Object? Function(String text)? parse,
  List<Object>? choices,
  Object? sample,
) {
  if (parse == null) return ElementPropertyKind.readOnly;
  if (choices != null) return ElementPropertyKind.choice;
  final value = sample is StateValue ? sample.normal : sample;
  if (value is bool) return ElementPropertyKind.flag;
  return ElementPropertyKind.text;
}

/// The values a choice offers: the values the call gives, or the values of the
/// enumeration of the default value of the property.
List<Object>? _choicesOf(Object? sample, List<Object>? explicit) {
  if (explicit != null) return explicit;
  final value = sample is StateValue ? sample.normal : sample;
  if (value == null) return null;
  return enumValuesOf(value.runtimeType);
}

Object? Function(String text) _choiceParser(List<Object> choices) => (text) {
  final name = text.trim();
  for (final choice in choices) {
    if (_nameOf(choice) == name) return choice;
  }
  throw FormatException('Not a value of the list: $text');
};

Object? Function(String text)? _parserOf(Object? defaultValue) {
  if (defaultValue is bool) return _parseFlag;
  if (defaultValue is int) return _parseWholeNumber;
  if (defaultValue is double) return _parseNumber;
  if (defaultValue is String) return _parseText;
  return null;
}

bool _parseFlag(String text) {
  final value = text.trim().toLowerCase();
  if (value == 'true') return true;
  if (value == 'false') return false;
  throw FormatException('Not a flag: $text');
}

int _parseWholeNumber(String text) {
  final value = int.tryParse(text.trim());
  if (value == null) throw FormatException('Not a whole number: $text');
  return value;
}

double _parseNumber(String text) {
  final value = double.tryParse(text.trim());
  if (value == null) throw FormatException('Not a number: $text');
  return value;
}

double? _parseOptionalNumber(String text) {
  if (text.trim().isEmpty) return null;
  return _parseNumber(text);
}

String _parseText(String text) => text;

String _nameOf(Object value) => value.toString().split('.').last;

String _formatColor(Color color) {
  final digits = color.value.toRadixString(16).toUpperCase().padLeft(8, '0');
  final alpha = digits.substring(0, 2);
  final channels = digits.substring(2);
  return alpha == 'FF' ? '#$channels' : '#$channels$alpha';
}

String _formatNumber(double value) {
  if (value == value.roundToDouble() && value.abs() < 1e15) {
    return value.toInt().toString();
  }
  return value.toString();
}
