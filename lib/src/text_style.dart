import 'geometry.dart';

/// The look of a piece of text.
///
/// Every property of the style may be left out, and a property that is left
/// out says nothing about the look: the look comes from the text around, the
/// way a span under another span in `RichText` takes the look of the span
/// that holds it.
///
/// The style keeps the properties it does not know in [properties], so a file
/// that holds a property of its own does not lose it when the file is read
/// and written back.
final class TextStyle {
  /// Creates a style of the given properties.
  TextStyle({
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strikethrough,
    double? fontSize,
    String? fontFamily,
    Color? color,
    Color? backgroundColor,
    String? href,
    Map<String, Object?>? properties,
  }) : properties = Map.unmodifiable(
         _collect(
           properties,
           bold: bold,
           italic: italic,
           underline: underline,
           strikethrough: strikethrough,
           fontSize: fontSize,
           fontFamily: fontFamily,
           color: color,
           backgroundColor: backgroundColor,
           href: href,
         ),
       );

  /// The properties of the style.
  ///
  /// The map holds the known properties under their names and the unknown
  /// ones under the names they had in the file they came from.
  final Map<String, Object?> properties;

  /// Whether the text is bold.
  bool? get bold => _boolean('bold');

  /// Whether the text is slanted.
  bool? get italic => _boolean('italic');

  /// Whether the text is underlined.
  bool? get underline => _boolean('underline');

  /// Whether the text is struck through.
  bool? get strikethrough => _boolean('strikethrough');

  /// The size of the font of the text.
  double? get fontSize {
    final value = properties['fontSize'];
    return value is num ? value.toDouble() : null;
  }

  /// The family of the font of the text.
  String? get fontFamily {
    final value = properties['fontFamily'];
    return value is String ? value : null;
  }

  /// The color of the text.
  Color? get color {
    final value = properties['color'];
    return value is Color ? value : null;
  }

  /// The color behind the text.
  Color? get backgroundColor {
    final value = properties['backgroundColor'];
    return value is Color ? value : null;
  }

  /// The target of the text, when the text is a link.
  String? get href {
    final value = properties['href'];
    return value is String ? value : null;
  }

  /// The look that comes from [other] on top of this one.
  ///
  /// The properties that [other] has win, and the properties that [other] does
  /// not have stay as they are.
  TextStyle merge(TextStyle? other) {
    if (other == null || other.properties.isEmpty) return this;
    return TextStyle(
      properties: <String, Object?>{...properties, ...other.properties},
    );
  }

  /// Whether the style says nothing about the look.
  bool get isEmpty => properties.isEmpty;

  bool? _boolean(String name) {
    final value = properties[name];
    return value is bool ? value : null;
  }

  static Map<String, Object?> _collect(
    Map<String, Object?>? properties, {
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strikethrough,
    double? fontSize,
    String? fontFamily,
    Color? color,
    Color? backgroundColor,
    String? href,
  }) {
    final map = <String, Object?>{...?properties};
    if (bold != null) map['bold'] = bold;
    if (italic != null) map['italic'] = italic;
    if (underline != null) map['underline'] = underline;
    if (strikethrough != null) map['strikethrough'] = strikethrough;
    if (fontSize != null) map['fontSize'] = fontSize;
    if (fontFamily != null) map['fontFamily'] = fontFamily;
    if (color != null) map['color'] = color;
    if (backgroundColor != null) map['backgroundColor'] = backgroundColor;
    if (href != null) map['href'] = href;
    return map;
  }

  @override
  bool operator ==(Object other) {
    if (other is! TextStyle) return false;
    if (other.properties.length != properties.length) return false;
    for (final entry in properties.entries) {
      if (!other.properties.containsKey(entry.key)) return false;
      if (other.properties[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    properties.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );

  @override
  String toString() => 'TextStyle($properties)';
}
