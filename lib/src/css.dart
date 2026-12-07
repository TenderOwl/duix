import 'css_property.dart';
import 'properties.dart';

/// A mistake in a stylesheet of CSS.
final class CssException implements Exception {
  const CssException(this.message);

  /// The text of the mistake.
  final String message;

  @override
  String toString() => 'CssException: $message';
}

/// A target of a rule of CSS.
///
/// A rule of CSS names its target by the type of the control, by its id and by
/// its classes. The window is a target as well, so a theme paints the page of
/// a program with the same table of styles that paints the controls.
abstract interface class CssTarget {
  /// The id of the target in the stylesheet of CSS.
  String? get styleId;

  /// Whether the target holds the class.
  bool hasCssClass(String name);

  /// The value that the implicit layer holds for the property.
  ///
  /// The layer holds the values that the styles of a theme set, so a rule of
  /// CSS starts from the value that the theme gave.
  T? getImplicitValue<T>(DuiProperty<dynamic, T> property);

  /// The parent of the target, if it has one.
  ///
  /// The parent is the way to the ancestors of the target, so a rule of CSS
  /// can name them.
  CssTarget? get cssParent;
}

/// A selector of a rule of CSS.
///
/// A selector names a control by its type, by its id and by its classes, and
/// it can name the state of the control. The type reaches the control and
/// every control that inherits from it.
///
/// A selector can name the ancestors of the control as well: the rule
/// `button.primary label` reaches the label that stands inside the button of
/// the class `primary`. The parts keep the order of the sheet, so the first
/// part is the farthest ancestor.
final class CssSelector {
  const CssSelector({
    this.type,
    this.id,
    this.classes = const [],
    this.state = CssState.none,
    this.ancestors = const [],
  });

  /// The name of the type of the control, as it is written in CSS.
  final String? type;

  /// The id of the element.
  final String? id;

  /// The classes of the element.
  final List<String> classes;

  /// The state of the control that the rule names.
  final CssState state;

  /// The parts of the selector that name the ancestors of the control.
  ///
  /// The parts hold no state: the state of the rule belongs to the control
  /// that the rule reaches.
  final List<CssSelector> ancestors;

  /// The weight of the selector.
  ///
  /// The rule with the greater weight has the last word, so the rule of an id
  /// covers the rule of a class and the rule of a class covers the rule of a
  /// type. The parts that name the ancestors add their weight as well.
  int get specificity {
    var value = 0;
    for (final part in ancestors) {
      value += part.specificity;
    }
    if (id != null) value += 100;
    value += classes.length * 10;
    if (type != null) value += 1;
    if (state != CssState.none) value += 10;
    return value;
  }

  /// Whether the selector reaches the element.
  bool matches(CssTarget element) {
    if (!_matchesSelf(element)) return false;
    if (ancestors.isEmpty) return true;
    var current = element.cssParent;
    for (var index = ancestors.length - 1; index >= 0; index--) {
      final part = ancestors[index];
      var found = false;
      while (current != null) {
        if (part._matchesSelf(current)) {
          found = true;
          current = current.cssParent;
          break;
        }
        current = current.cssParent;
      }
      if (!found) return false;
    }
    return true;
  }

  /// Whether the part of the selector reaches the element.
  bool _matchesSelf(CssTarget element) {
    final type = this.type;
    if (type != null) {
      final entry = cssTypeByName(type);
      if (entry == null) return false;
      if (!entry.matches(element)) return false;
    }
    final id = this.id;
    if (id != null && element.styleId != id) return false;
    for (final name in classes) {
      if (!element.hasCssClass(name)) return false;
    }
    return true;
  }

  @override
  String toString() {
    final parts = <String>[];
    for (final part in ancestors) {
      parts.add(part.toString());
    }
    final own = <String>[];
    if (type != null) own.add(type!);
    if (id != null) own.add('#$id');
    for (final name in classes) {
      own.add('.$name');
    }
    if (state != CssState.none) own.add(':${state.name}');
    parts.add(own.join());
    return parts.join(' ');
  }
}

/// A rule of a stylesheet of CSS.
///
/// The rule names the controls it reaches and holds the values it gives to
/// their properties.
final class CssRule {
  const CssRule({
    required this.selector,
    required this.declarations,
    required this.order,
  });

  /// The selector of the rule.
  final CssSelector selector;

  /// The values of the rule, by the name of the property.
  final Map<String, Object?> declarations;

  /// The place of the rule in the sheet.
  ///
  /// The rules of the same weight keep the order of the sheet, so the rule
  /// that comes later has the last word.
  final int order;

  /// The weight of the rule.
  int get specificity => selector.specificity;

  @override
  String toString() => '$selector { ${declarations.keys.join(', ')} }';
}

/// A stylesheet of CSS.
///
/// The sheet holds the rules of the theme. Every control of the tree takes
/// the rules that reach it, so the sheet describes the look of the whole tree
/// at once.
final class CssStyleSheet {
  const CssStyleSheet({required this.rules});

  /// Parses a stylesheet of CSS.
  ///
  /// The parser takes the rules of the sheet, the selectors of the rules and
  /// the declarations of the rules. A comment starts with `/*` and ends with
  /// `*/`.
  factory CssStyleSheet.parse(String text) => CssParser(text).parse();

  /// The rules of the sheet.
  final List<CssRule> rules;

  /// The values that the rules write into the element.
  ///
  /// The value of a property comes from the rule with the greatest weight.
  /// The rules that name a state give their value to the branch of that state
  /// in the value of the property, and the branch starts from the value of
  /// the resting state.
  Map<DuiProperty<dynamic, dynamic>, Object?> valuesFor(CssTarget element) {
    final parts = <CssPropertyBinding, Map<CssState, List<CssValuePart>>>{};
    for (final rule in rules) {
      if (!rule.selector.matches(element)) continue;
      for (final declaration in rule.declarations.entries) {
        final binding = _bindingFor(element, declaration.key);
        if (binding == null) continue;
        if (!binding.hasStates && rule.selector.state != CssState.none) {
          continue;
        }
        final byState = parts.putIfAbsent(binding, () => {});
        final list = byState.putIfAbsent(rule.selector.state, () => []);
        list.add(CssValuePart(declaration.value, rule.specificity, rule.order));
      }
    }
    final result = <DuiProperty<dynamic, dynamic>, Object?>{};
    for (final entry in parts.entries) {
      final binding = entry.key;
      final base = element.getImplicitValue(binding.property);
      final value = binding.buildValue(base, entry.value);
      if (value == null) continue;
      result[binding.property] = value;
    }
    return result;
  }

  /// The binding of the property that a rule names for the element.
  ///
  /// The selector of the rule names the controls that the rule reaches, and
  /// the value of the rule goes to the property of the control itself. A
  /// property that the control does not have is left alone, so a rule that
  /// names a color reaches the text of a label and the fill of a button, and
  /// not the border of either of them.
  CssPropertyBinding? _bindingFor(CssTarget element, String name) {
    CssPropertyBinding? found;
    for (final entry in cssTypes) {
      if (!entry.matches(element)) continue;
      final binding = entry.properties[name];
      if (binding != null) found = binding;
    }
    return found;
  }

  @override
  String toString() => 'CssStyleSheet(${rules.length} rules)';
}

/// A parser of a stylesheet of CSS.
final class CssParser {
  CssParser(this._text);

  final String _text;
  int _position = 0;

  /// Parses the stylesheet.
  CssStyleSheet parse() {
    final rules = <CssRule>[];
    while (true) {
      _skipSpace();
      if (_position >= _text.length) break;
      final selector = _readUntil('{');
      if (_position >= _text.length) {
        throw CssException(
          'The rule "$selector" has no block of declarations.',
        );
      }
      _position++;
      final body = _readUntil('}');
      if (_position >= _text.length) {
        throw CssException('The rule "$selector" is not closed.');
      }
      _position++;
      rules.add(
        CssRule(
          selector: _parseSelector(selector),
          declarations: _parseDeclarations(body),
          order: rules.length,
        ),
      );
    }
    return CssStyleSheet(rules: rules);
  }

  void _skipSpace() {
    while (_position < _text.length) {
      final character = _text[_position];
      if (character == ' ' ||
          character == '\t' ||
          character == '\n' ||
          character == '\r') {
        _position++;
        continue;
      }
      if (character == '/' &&
          _position + 1 < _text.length &&
          _text[_position + 1] == '*') {
        final end = _text.indexOf('*/', _position + 2);
        if (end < 0) {
          throw CssException('A comment of the stylesheet is not closed.');
        }
        _position = end + 2;
        continue;
      }
      return;
    }
  }

  String _readUntil(String stop) {
    final start = _position;
    while (_position < _text.length && _text[_position] != stop) {
      _position++;
    }
    return _text.substring(start, _position);
  }

  CssSelector _parseSelector(String text) {
    final value = text.trim();
    if (value.isEmpty) throw CssException('A rule has an empty selector.');
    final parts = value
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final ancestors = <CssSelector>[];
    for (var index = 0; index < parts.length - 1; index++) {
      ancestors.add(_parseSelectorPart(parts[index], value));
    }
    final target = _parseSelectorPart(parts.last, value);
    return CssSelector(
      type: target.type,
      id: target.id,
      classes: target.classes,
      state: target.state,
      ancestors: ancestors,
    );
  }

  /// Parses one part of a selector.
  ///
  /// The part names a target by its type, by its id and by its classes. The
  /// state belongs to the target of the rule, so a part that names an
  /// ancestor holds no state.
  CssSelector _parseSelectorPart(String text, String whole) {
    final value = text.trim();
    if (value.isEmpty) {
      throw CssException('The selector "$whole" has an empty part.');
    }
    var position = 0;
    String? type;
    String? id;
    final classes = <String>[];
    var state = CssState.none;
    final typeMatch = RegExp(r'^[a-zA-Z][a-zA-Z0-9_-]*').matchAsPrefix(value);
    if (typeMatch != null) {
      type = typeMatch.group(0);
      position = typeMatch.end;
    }
    while (position < value.length) {
      final mark = value[position];
      if (mark != '#' && mark != '.' && mark != ':') {
        throw CssException('Unexpected "$mark" in the selector "$whole".');
      }
      final nameMatch = RegExp(
        r'^[a-zA-Z_][a-zA-Z0-9_-]*',
      ).matchAsPrefix(value.substring(position + 1));
      if (nameMatch == null) {
        throw CssException('The selector "$whole" has an empty name.');
      }
      final name = nameMatch.group(0)!;
      position += 1 + name.length;
      if (mark == '#') {
        id = name;
      } else if (mark == '.') {
        classes.add(name);
      } else {
        if (state != CssState.none) {
          throw CssException('The selector "$whole" names two states.');
        }
        state = _parseState(name, whole);
      }
    }
    if (type != null && cssTypeByName(type) == null) {
      throw CssException('Unknown type of control: "$type".');
    }
    return CssSelector(type: type, id: id, classes: classes, state: state);
  }

  CssState _parseState(String name, String value) {
    switch (name) {
      case 'hover':
      case 'hovered':
        return CssState.hovered;
      case 'pressed':
      case 'active':
        return CssState.pressed;
      case 'focus':
      case 'focused':
        return CssState.focused;
      case 'disabled':
        return CssState.disabled;
      default:
        throw CssException(
          'Unknown state of a control: "$name" in the selector "$value".',
        );
    }
  }

  Map<String, Object?> _parseDeclarations(String body) {
    final result = <String, Object?>{};
    for (final part in body.split(';')) {
      final text = part.trim();
      if (text.isEmpty) continue;
      final colon = text.indexOf(':');
      if (colon < 0) {
        throw CssException('The declaration "$text" has no value.');
      }
      final name = text.substring(0, colon).trim();
      final value = text.substring(colon + 1).trim();
      if (name.isEmpty) throw CssException('A declaration has no name.');
      final parse = cssValueParsers[name];
      if (parse == null) {
        throw CssException('Unknown property of CSS: "$name".');
      }
      try {
        result[name] = parse(value);
      } on FormatException catch (error) {
        throw CssException(
          'The value "$value" of "$name" is not right: ${error.message}',
        );
      }
    }
    return result;
  }
}
