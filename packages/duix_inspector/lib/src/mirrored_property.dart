// The mirrors read the properties that the classes of an element declare.
// They are deprecated, but no other way reads the members of a class at run
// time, and the inspector is a tool for a program that runs from its sources.
// ignore: deprecated_member_use
import 'dart:mirrors';

import 'package:duix/dui.dart';

import 'element_property.dart';

/// The properties of an element that the mirrors of Dart find.
///
/// The mirrors read the static fields of the classes of an element, so every
/// [DuiProperty] that a class of the element declares comes to the panel, and
/// so does every property that a class of duix attaches to an element, like the
/// row and the column of a [Grid] or the left and the top of a [Canvas]. A
/// program that declares a property on a control of its own gets it into the
/// panel as well, without a line of code in the inspector.
///
/// A value is edited when its type can be read from a text: a flag, a number, a
/// text, a color, a set of insets, a time, a list of texts, a value of an
/// enumeration, and a value that holds a color or a look for every state of a
/// control. Every other value is shown and cannot be edited.
///
/// The mirrors are not there in a program that was compiled ahead of time, so
/// the inspector belongs to a program that runs from its sources.
List<ElementProperty> mirroredPropertiesOf(UIElement element) {
  final mirror = reflectClass(element.runtimeType);
  final seen = <DuiProperty<dynamic, dynamic>>{};
  final result = <ElementProperty>[];

  for (final owner in _chainOf(mirror)) {
    for (final declared in _declaredPropertiesOf(owner)) {
      if (!seen.add(declared.property)) continue;
      result.add(_entryOf(declared));
    }
  }

  // A property that a class attaches to an element is declared by a class that
  // the element does not extend, so the properties of duix are read as well.
  final attached = <_DeclaredProperty>[
    for (final declared in _propertiesOfDuix())
      if (!seen.contains(declared.property) && _fits(mirror, declared.owner))
        declared,
  ]..sort((left, right) => left.property.name.compareTo(right.property.name));
  for (final declared in attached) {
    if (!seen.add(declared.property)) continue;
    result.add(_entryOf(declared));
  }
  return result;
}

/// A property that a class declares as a static field.
final class _DeclaredProperty {
  const _DeclaredProperty({
    required this.property,
    required this.owner,
    required this.value,
  });

  /// The property itself.
  final DuiProperty<dynamic, dynamic> property;

  /// The type of the owner of the property.
  final TypeMirror? owner;

  /// The type of the value of the property.
  final TypeMirror? value;
}

/// The classes of an element: the class itself, its mixins and its ancestors.
Iterable<ClassMirror> _chainOf(ClassMirror mirror) sync* {
  final seen = <ClassMirror>{};
  ClassMirror? current = mirror;
  while (current != null && seen.add(current)) {
    yield current;
    final mixin = current.mixin;
    if (seen.add(mixin)) yield mixin;
    current = current.superclass;
  }
}

/// The properties that a class declares.
List<_DeclaredProperty> _declaredPropertiesOf(ClassMirror mirror) {
  final result = <_DeclaredProperty>[];
  for (final entry in mirror.declarations.entries) {
    final declaration = entry.value;
    if (declaration is! VariableMirror || !declaration.isStatic) continue;
    final Object? field;
    try {
      field = mirror.getField(entry.key).reflectee;
    } on Object {
      // A field of a class that mirrors cannot read is not a property.
      continue;
    }
    if (field is! DuiProperty) continue;
    final arguments = declaration.type.typeArguments;
    result.add(
      _DeclaredProperty(
        property: field,
        owner: arguments.isEmpty ? null : arguments[0],
        value: arguments.length < 2 ? null : arguments[1],
      ),
    );
  }
  return result;
}

List<_DeclaredProperty>? _propertiesOfDuixCache;

/// Every property that the classes of duix declare.
///
/// The list is read once: the libraries of duix do not change while a program
/// runs.
List<_DeclaredProperty> _propertiesOfDuix() {
  final cached = _propertiesOfDuixCache;
  if (cached != null) return cached;
  final result = <_DeclaredProperty>[];
  for (final library in currentMirrorSystem().libraries.values) {
    if (!library.uri.toString().startsWith('package:duix/')) continue;
    for (final declaration in library.declarations.values) {
      if (declaration is! ClassMirror) continue;
      result.addAll(_declaredPropertiesOf(declaration));
    }
  }
  return _propertiesOfDuixCache = result;
}

/// Whether the property that a class attaches fits the element.
bool _fits(ClassMirror element, TypeMirror? owner) {
  if (owner == null) return false;
  try {
    return element.isSubtypeOf(owner);
  } on Object {
    return false;
  }
}

/// The type of the value of a property.
///
/// The declared type comes first, because a property may hold nothing by
/// default, and the type of the default value stands in for a type that the
/// declaration does not name, like `dynamic`.
Type? _valueTypeOf(_DeclaredProperty declared) {
  final type = declared.value;
  if (type != null && type.hasReflectedType) {
    final reflected = type.reflectedType;
    if (reflected != Object && reflected != dynamic) return reflected;
  }
  return declared.property.defaultValue?.runtimeType;
}

ElementProperty _entryOf(_DeclaredProperty declared) {
  final property = declared.property;
  final type = _valueTypeOf(declared);
  final nullable = property.accepts(null);
  final choices = type == null ? null : enumValuesOf(type);
  void write(UIElement element, Object? value) =>
      _write(element, property, value);

  if (choices != null && nullable) {
    // A list cannot hold nothing, so the text names a value or is empty.
    return ElementProperty.mirrored(
      name: property.name,
      kind: ElementPropertyKind.text,
      property: property,
      parseWith: (element, text) => _parseChoice(text, choices, nullable),
      write: write,
    );
  }
  if (choices != null) {
    return ElementProperty.mirrored(
      name: property.name,
      kind: ElementPropertyKind.choice,
      property: property,
      choices: choices,
      write: write,
    );
  }

  final parseWith = _parserOf(property, type, nullable);
  if (parseWith == null) {
    return ElementProperty.mirrored(
      name: property.name,
      kind: ElementPropertyKind.readOnly,
      property: property,
      write: write,
    );
  }
  return ElementProperty.mirrored(
    name: property.name,
    kind: type == bool && !nullable
        ? ElementPropertyKind.flag
        : ElementPropertyKind.text,
    property: property,
    parseWith: parseWith,
    write: write,
  );
}

/// The parser of the text of a value of the given type.
///
/// The parser is null when the inspector cannot read a value of the type from
/// a text: a command, a template, a model, a style or a transformation.
Object? Function(UIElement element, String text)? _parserOf(
  DuiProperty<dynamic, dynamic> property,
  Type? type,
  bool nullable,
) {
  if (type == null) return null;
  if (type == bool) {
    return (element, text) => _orNull(text, nullable, () => parseCssFlag(text));
  }
  if (type == int) {
    return (element, text) => _orNull(text, nullable, () => _wholeNumber(text));
  }
  if (type == double) {
    return (element, text) =>
        _orNull(text, nullable, () => parseCssNumber(text));
  }
  if (type == num) {
    return (element, text) => _orNull(text, nullable, () => _number(text));
  }
  if (type == String) {
    return (element, text) => nullable && text.isEmpty ? null : text;
  }
  if (type == Color) {
    return (element, text) =>
        _orNull(text, nullable, () => parseCssColor(text));
  }
  if (type == EdgeInsets) {
    return (element, text) =>
        _orNull(text, nullable, () => parseCssInsets(text));
  }
  if (type == Duration) {
    return (element, text) =>
        _orNull(text, nullable, () => parseCssDuration(text));
  }
  if (type == List<String>) {
    return (element, text) {
      if (nullable && text.trim().isEmpty) return null;
      return text
          .split(',')
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .toList();
    };
  }
  if (type == StateValue<Color>) {
    return (element, text) => _stateColor(element, property, text, nullable);
  }
  if (type == StateValue<ControlLook>) {
    return (element, text) => _stateLook(element, property, text, nullable);
  }
  return null;
}

Object? _orNull(String text, bool nullable, Object? Function() parse) {
  if (nullable && text.trim().isEmpty) return null;
  return parse();
}

Object? _parseChoice(String text, List<Object> choices, bool nullable) {
  final name = text.trim();
  if (nullable && name.isEmpty) return null;
  for (final choice in choices) {
    if (formatPropertyValue(choice) == name) return choice;
  }
  throw FormatException('Not a value of the list: $text');
}

/// A color for every state of a control, with the states that are not edited
/// kept as they are.
Object? _stateColor(
  UIElement element,
  DuiProperty<dynamic, dynamic> property,
  String text,
  bool nullable,
) {
  if (nullable && text.trim().isEmpty) return null;
  final color = parseCssColor(text);
  final current = element.getValue<dynamic>(property);
  if (current is! StateValue<Color>) return StateValue<Color>.constant(color);
  return StateValue<Color>(
    normal: color,
    hovered: current.hovered,
    pressed: current.pressed,
    focused: current.focused,
    disabled: current.disabled,
  );
}

/// A look for every state of a control, with the states that are not edited
/// kept as they are.
Object? _stateLook(
  UIElement element,
  DuiProperty<dynamic, dynamic> property,
  String text,
  bool nullable,
) {
  if (nullable && text.trim().isEmpty) return null;
  final parsed = parseCssLook(text);
  final current = element.getValue<dynamic>(property);
  final states = current is StateValue<ControlLook> ? current : null;
  return StateValue<ControlLook>(
    normal: parsed.mergeInto(states?.normal),
    hovered: states?.hovered,
    pressed: states?.pressed,
    focused: states?.focused,
    disabled: states?.disabled,
  );
}

/// Writes a value into the element.
///
/// The setter of the element comes first: it validates the value and takes the
/// steps that a plain write would skip, like the rules of a stylesheet that a
/// new id or class brings. A setter that drops a value that equals the default
/// leaves no local layer, so the local layer is written anyway: the inspector
/// shows what a person wrote, and the button of the row takes it away.
void _write(
  UIElement element,
  DuiProperty<dynamic, dynamic> property,
  Object? value,
) {
  if (!property.accepts(value)) {
    throw ArgumentError.value(
      value,
      property.name,
      'The value does not fit the property.',
    );
  }
  try {
    reflect(element).invoke(Symbol('${property.name}='), [value]);
  } on NoSuchMethodError {
    element.setLocalValue<dynamic>(property, value);
    return;
  }
  if (element.getValueSource<dynamic>(property) != DuiValueSource.local) {
    element.setLocalValue<dynamic>(property, value);
  }
}

int _wholeNumber(String text) {
  final value = int.tryParse(text.trim());
  if (value == null) throw FormatException('Not a whole number: $text');
  return value;
}

num _number(String text) {
  final value = num.tryParse(text.trim());
  if (value == null) throw FormatException('Not a number: $text');
  return value;
}
