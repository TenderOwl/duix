/// One element of an XML tree.
///
/// The name of the element is the name without the prefix, so the element
/// `w:p` of a document of Word is the element `p`. The attributes are named
/// the same way, so the attribute `w:val` is the attribute `val`.
final class XmlElement {
  XmlElement(
    this.name, {
    Map<String, String>? attributes,
    this.text = '',
    List<XmlElement>? children,
  }) : attributes = Map<String, String>.unmodifiable(
         attributes ?? const <String, String>{},
       ),
       children = List<XmlElement>.unmodifiable(
         children ?? const <XmlElement>[],
       );

  /// The name of the element.
  final String name;

  /// The attributes of the element.
  final Map<String, String> attributes;

  /// The text of the element.
  final String text;

  /// The children of the element.
  final List<XmlElement> children;

  /// The value of the attribute, if the element has it.
  String? attribute(String name) => attributes[name];

  /// The first child with the given name, if the element has one.
  XmlElement? child(String name) {
    for (final entry in children) {
      if (entry.name == name) return entry;
    }
    return null;
  }

  /// All the children with the given name.
  Iterable<XmlElement> childrenNamed(String name) =>
      children.where((entry) => entry.name == name);

  /// The text of the element and of all its children.
  String get innerText {
    final buffer = StringBuffer(text);
    for (final entry in children) {
      buffer.write(entry.innerText);
    }
    return buffer.toString();
  }

  @override
  String toString() => 'XmlElement($name, ${attributes.length})';
}

/// The reader of the XML trees.
///
/// The reader is enough for the parts of a document of Word: the elements,
/// their attributes, their text and their children. It throws a
/// [FormatException] when the source is not well formed.
XmlElement parseXml(String source) {
  final reader = _XmlReader(source);
  reader.skipProlog();
  final root = reader.readElement();
  return root;
}

final class _XmlReader {
  _XmlReader(this.source);

  final String source;
  int _at = 0;

  /// Skips the parts that come before the root of the tree.
  void skipProlog() {
    while (true) {
      _skipSpace();
      if (source.startsWith('<?', _at)) {
        final end = source.indexOf('?>', _at);
        if (end < 0) throw const FormatException('The XML is not closed.');
        _at = end + 2;
        continue;
      }
      if (source.startsWith('<!--', _at)) {
        final end = source.indexOf('-->', _at);
        if (end < 0) throw const FormatException('The XML is not closed.');
        _at = end + 3;
        continue;
      }
      if (source.startsWith('<!', _at)) {
        final end = source.indexOf('>', _at);
        if (end < 0) throw const FormatException('The XML is not closed.');
        _at = end + 1;
        continue;
      }
      return;
    }
  }

  /// Reads the element that stands at the place.
  XmlElement readElement() {
    if (_at >= source.length || source[_at] != '<') {
      throw const FormatException('The XML has no element.');
    }
    _at++;
    final name = _readName();
    final attributes = <String, String>{};
    while (true) {
      _skipSpace();
      if (_at >= source.length) {
        throw const FormatException('The XML is not closed.');
      }
      if (source.startsWith('/>', _at)) {
        _at += 2;
        return XmlElement(name, attributes: attributes);
      }
      if (source[_at] == '>') {
        _at++;
        break;
      }
      final attribute = _readName();
      _skipSpace();
      if (_at >= source.length || source[_at] != '=') {
        throw const FormatException('The XML has a broken attribute.');
      }
      _at++;
      _skipSpace();
      attributes[attribute] = _readAttributeValue();
    }
    final children = <XmlElement>[];
    final text = StringBuffer();
    while (true) {
      if (_at >= source.length) {
        throw const FormatException('The XML is not closed.');
      }
      if (source.startsWith('</', _at)) {
        _at += 2;
        final closing = _readName();
        _skipSpace();
        if (_at >= source.length || source[_at] != '>') {
          throw const FormatException('The XML is not closed.');
        }
        _at++;
        if (closing != name) {
          throw const FormatException('The XML has a broken element.');
        }
        return XmlElement(
          name,
          attributes: attributes,
          text: text.toString(),
          children: children,
        );
      }
      if (source.startsWith('<!--', _at)) {
        final end = source.indexOf('-->', _at);
        if (end < 0) throw const FormatException('The XML is not closed.');
        _at = end + 3;
        continue;
      }
      if (source.startsWith('<![CDATA[', _at)) {
        final end = source.indexOf(']]>', _at);
        if (end < 0) throw const FormatException('The XML is not closed.');
        text.write(source.substring(_at + 9, end));
        _at = end + 3;
        continue;
      }
      if (source[_at] == '<') {
        children.add(readElement());
        continue;
      }
      final next = source.indexOf('<', _at);
      final end = next < 0 ? source.length : next;
      text.write(_decode(source.substring(_at, end)));
      _at = end;
    }
  }

  String _readName() {
    final start = _at;
    while (_at < source.length) {
      final code = source.codeUnitAt(_at);
      final isLetter =
          (code >= 0x41 && code <= 0x5A) ||
          (code >= 0x61 && code <= 0x7A) ||
          (code >= 0x30 && code <= 0x39) ||
          code == 0x5F ||
          code == 0x2D ||
          code == 0x2E ||
          code == 0x3A;
      if (!isLetter) break;
      _at++;
    }
    if (_at == start) {
      throw const FormatException('The XML has a broken name.');
    }
    final name = source.substring(start, _at);
    final colon = name.indexOf(':');
    return colon < 0 ? name : name.substring(colon + 1);
  }

  String _readAttributeValue() {
    if (_at >= source.length) {
      throw const FormatException('The XML has a broken attribute.');
    }
    final quote = source[_at];
    if (quote != '"' && quote != "'") {
      throw const FormatException('The XML has a broken attribute.');
    }
    _at++;
    final end = source.indexOf(quote, _at);
    if (end < 0) throw const FormatException('The XML is not closed.');
    final value = source.substring(_at, end);
    _at = end + 1;
    return _decode(value);
  }

  void _skipSpace() {
    while (_at < source.length) {
      final code = source.codeUnitAt(_at);
      if (code != 0x20 && code != 0x09 && code != 0x0A && code != 0x0D) break;
      _at++;
    }
  }

  /// The text of the source with the words in it put back.
  static String _decode(String value) {
    if (!value.contains('&')) return value;
    final buffer = StringBuffer();
    var index = 0;
    while (index < value.length) {
      final start = value.indexOf('&', index);
      if (start < 0) {
        buffer.write(value.substring(index));
        break;
      }
      buffer.write(value.substring(index, start));
      final end = value.indexOf(';', start);
      if (end < 0) {
        buffer.write(value.substring(start));
        break;
      }
      final word = value.substring(start + 1, end);
      switch (word) {
        case 'amp':
          buffer.write('&');
        case 'lt':
          buffer.write('<');
        case 'gt':
          buffer.write('>');
        case 'quot':
          buffer.write('"');
        case 'apos':
          buffer.write("'");
        default:
          if (word.startsWith('#x') || word.startsWith('#X')) {
            final code = int.tryParse(word.substring(2), radix: 16);
            if (code != null) buffer.writeCharCode(code);
          } else if (word.startsWith('#')) {
            final code = int.tryParse(word.substring(1));
            if (code != null) buffer.writeCharCode(code);
          } else {
            buffer.write('&$word;');
          }
      }
      index = end + 1;
    }
    return buffer.toString();
  }
}

/// The writer of the XML trees.
///
/// The writer writes the elements with their attributes and their text, and
/// it puts the words in the text back so that the text may hold any sign.
final class XmlWriter {
  final StringBuffer _buffer = StringBuffer();
  final List<String> _open = <String>[];

  /// Opens an element.
  void open(String name, [Map<String, String>? attributes]) {
    _buffer
      ..write('<')
      ..write(name)
      ..write(_attributes(attributes))
      ..write('>');
    _open.add(name);
  }

  /// Closes the element that is open.
  void close(String name) {
    if (_open.isEmpty || _open.last != name) {
      throw StateError('The element $name is not open.');
    }
    _open.removeLast();
    _buffer
      ..write('</')
      ..write(name)
      ..write('>');
  }

  /// Writes an element without children.
  void empty(String name, [Map<String, String>? attributes]) {
    _buffer
      ..write('<')
      ..write(name)
      ..write(_attributes(attributes))
      ..write('/>');
  }

  /// Writes the text of an element.
  void text(String value) => _buffer.write(escapeXml(value));

  /// The written tree.
  String toXml() {
    if (_open.isNotEmpty) {
      throw StateError('The element ${_open.last} is not closed.');
    }
    return _buffer.toString();
  }

  static String _attributes(Map<String, String>? attributes) {
    if (attributes == null || attributes.isEmpty) return '';
    final buffer = StringBuffer();
    for (final entry in attributes.entries) {
      buffer
        ..write(' ')
        ..write(entry.key)
        ..write('="')
        ..write(escapeXml(entry.value))
        ..write('"');
    }
    return buffer.toString();
  }
}

/// The text with the words in it put back, so that it may be written in XML.
String escapeXml(String value) {
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    switch (rune) {
      case 0x26:
        buffer.write('&amp;');
      case 0x3C:
        buffer.write('&lt;');
      case 0x3E:
        buffer.write('&gt;');
      case 0x22:
        buffer.write('&quot;');
      case 0x27:
        buffer.write('&apos;');
      default:
        buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}
