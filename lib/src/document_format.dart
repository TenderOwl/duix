import 'dart:convert';

import 'document.dart';
import 'document_block.dart';
import 'document_codec.dart';
import 'geometry.dart';
import 'text_buffer.dart';
import 'text_embed.dart';
import 'text_mark.dart';
import 'text_style.dart';
import 'text_style_range.dart';
import 'text_tag.dart';

/// The format of the toolkit: the file of a document is JSON.
///
/// The file keeps the text, the blocks, the ranges of the markup, the objects
/// and the marks, and it keeps the parts it does not know: the kind of a block
/// that the toolkit does not know, the attribute that it does not know, the
/// property of a look that it does not know.
final class DocumentFormat extends DocumentCodec {
  /// Creates the format of the toolkit.
  DocumentFormat({this.format = 'duix.document', this.version = 1});

  /// The name of the format.
  @override
  final String format;

  /// The version of the format.
  final int version;

  @override
  bool canRead(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      return decoded is Map<String, Object?> && decoded['format'] == format;
    } on FormatException {
      return false;
    }
  }

  @override
  Document read(List<int> bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('The file of a document is not a map.');
    }
    final text = decoded['text'];
    if (text is! String) {
      throw const FormatException('The file of a document has no text.');
    }
    final attributes = decoded['attributes'];
    return Document(
      buffer: TextBuffer(text: text),
      tagTable: _tagsFrom(decoded['tags']),
      markTable: _marksFrom(decoded['marks']),
      blocks: _blocksFrom(decoded['blocks']),
      ranges: _rangesFrom(decoded['ranges']),
      embeds: _embedsFrom(decoded['embeds']),
      attributes: attributes is Map<String, Object?> ? attributes : null,
    );
  }

  @override
  List<int> write(Document document) {
    final map = <String, Object?>{
      'format': format,
      'version': version,
      'text': document.text,
      'tags': _tagsTo(document),
      'ranges': _rangesTo(document),
      'blocks': _blocksTo(document),
      'embeds': _embedsTo(document),
      'marks': _marksTo(document),
    };
    if (document.attributes.isNotEmpty) {
      map['attributes'] = document.attributes;
    }
    return utf8.encode(const JsonEncoder.withIndent('  ').convert(map));
  }

  /// The named looks of the document.
  static TextTagTable _tagsFrom(Object? value) {
    final table = TextTagTable();
    if (value is! Map<String, Object?>) return table;
    for (final entry in value.entries) {
      final style = entry.value;
      table.add(
        TextTag(
          entry.key,
          style is Map<String, Object?> ? _styleFrom(style) : TextStyle(),
        ),
      );
    }
    return table;
  }

  /// The named looks of the document as they go into the file.
  static Map<String, Object?> _tagsTo(Document document) {
    final map = <String, Object?>{};
    for (final tag in document.tagTable.tags) {
      map[tag.name] = _styleTo(tag.style);
    }
    return map;
  }

  /// The ranges of the markup of the document.
  static List<TextStyleRange> _rangesFrom(Object? value) {
    final ranges = <TextStyleRange>[];
    if (value is! List<Object?>) return ranges;
    for (final item in value) {
      if (item is! Map<String, Object?>) continue;
      final start = item['start'];
      final end = item['end'];
      if (start is! int || end is! int) continue;
      final tag = item['tag'];
      final style = item['style'];
      ranges.add(
        TextStyleRange(
          start: start,
          end: end,
          tag: tag is String ? tag : null,
          style: style is Map<String, Object?> ? _styleFrom(style) : null,
        ),
      );
    }
    return ranges;
  }

  /// The ranges of the markup of the document as they go into the file.
  static List<Object?> _rangesTo(Document document) {
    return document.ranges.map((range) {
      final map = <String, Object?>{'start': range.start, 'end': range.end};
      if (range.tag != null) map['tag'] = range.tag;
      if (!range.style.isEmpty) map['style'] = _styleTo(range.style);
      return map;
    }).toList();
  }

  /// The blocks of the document.
  static List<DocumentBlock> _blocksFrom(Object? value) {
    final blocks = <DocumentBlock>[];
    if (value is! List<Object?>) return blocks;
    for (final item in value) {
      final block = _blockFrom(item);
      if (block != null) blocks.add(block);
    }
    return blocks;
  }

  /// The blocks of the document as they go into the file.
  static List<Object?> _blocksTo(Document document) {
    return document.blocks.map(_blockTo).toList();
  }

  /// One block of the document.
  static DocumentBlock? _blockFrom(Object? value) {
    if (value is! Map<String, Object?>) return null;
    final type = value['type'];
    final start = value['start'];
    final end = value['end'];
    if (type is! String || start is! int || end is! int) return null;
    final attributes = value['attributes'];
    final children = value['children'];
    return DocumentBlock(
      type: type,
      start: start,
      end: end,
      attributes: attributes is Map<String, Object?> ? attributes : null,
      children: children is List<Object?> ? _blocksFrom(children) : null,
    );
  }

  /// One block of the document as it goes into the file.
  static Map<String, Object?> _blockTo(DocumentBlock block) {
    final map = <String, Object?>{
      'type': block.type,
      'start': block.start,
      'end': block.end,
    };
    if (block.attributes.isNotEmpty) map['attributes'] = block.attributes;
    if (block.children.isNotEmpty) {
      map['children'] = block.children.map(_blockTo).toList();
    }
    return map;
  }

  /// The objects inside the text of the document.
  static List<TextEmbed> _embedsFrom(Object? value) {
    final embeds = <TextEmbed>[];
    if (value is! List<Object?>) return embeds;
    for (final item in value) {
      if (item is! Map<String, Object?>) continue;
      final id = item['id'];
      final type = item['type'];
      final start = item['start'];
      final end = item['end'];
      if (id is! String || type is! String) continue;
      if (start is! int || end is! int) continue;
      final attributes = item['attributes'];
      embeds.add(
        TextEmbed(
          id: id,
          type: type,
          start: start,
          end: end,
          attributes: attributes is Map<String, Object?> ? attributes : null,
        ),
      );
    }
    return embeds;
  }

  /// The objects inside the text as they go into the file.
  static List<Object?> _embedsTo(Document document) {
    return document.embeds.map((embed) {
      final map = <String, Object?>{
        'id': embed.id,
        'type': embed.type,
        'start': embed.start,
        'end': embed.end,
      };
      if (embed.attributes.isNotEmpty) map['attributes'] = embed.attributes;
      return map;
    }).toList();
  }

  /// The named anchors of the document.
  static TextMarkTable _marksFrom(Object? value) {
    final table = TextMarkTable();
    if (value is! List<Object?>) return table;
    for (final item in value) {
      if (item is! Map<String, Object?>) continue;
      final name = item['name'];
      final offset = item['offset'];
      if (name is! String || offset is! int) continue;
      final gravity = item['leftGravity'];
      table.add(
        TextMark(name, offset, leftGravity: gravity is bool ? gravity : true),
      );
    }
    return table;
  }

  /// The named anchors of the document as they go into the file.
  static List<Object?> _marksTo(Document document) {
    return document.markTable.marks.map((mark) {
      return <String, Object?>{
        'name': mark.name,
        'offset': mark.offset,
        'leftGravity': mark.leftGravity,
      };
    }).toList();
  }

  /// The look of a piece of text from the file.
  static TextStyle _styleFrom(Map<String, Object?> map) {
    final properties = Map<String, Object?>.of(map);
    final color = properties['color'];
    if (color is String) {
      final parsed = _colorFromString(color);
      if (parsed != null) properties['color'] = parsed;
    }
    final background = properties['backgroundColor'];
    if (background is String) {
      final parsed = _colorFromString(background);
      if (parsed != null) properties['backgroundColor'] = parsed;
    }
    return TextStyle(properties: properties);
  }

  /// The look of a piece of text as it goes into the file.
  static Map<String, Object?> _styleTo(TextStyle style) {
    final map = Map<String, Object?>.of(style.properties);
    final color = style.color;
    if (color != null) map['color'] = _colorToString(color);
    final background = style.backgroundColor;
    if (background != null) {
      map['backgroundColor'] = _colorToString(background);
    }
    return map;
  }

  /// The color of a look as it goes into the file.
  static String _colorToString(Color color) {
    final value = color.value;
    final alpha = (value >> 24) & 0xFF;
    if (alpha == 0xFF) {
      return '#${(value & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    }
    return '#${value.toRadixString(16).padLeft(8, '0')}';
  }

  /// The color of a look from the file.
  static Color? _colorFromString(String value) {
    var text = value.trim();
    if (text.startsWith('#')) text = text.substring(1);
    if (text.length == 3) {
      text = text.split('').map((part) => '$part$part').join();
    }
    if (text.length == 6) text = 'FF$text';
    if (text.length != 8) return null;
    final parsed = int.tryParse(text, radix: 16);
    if (parsed == null) return null;
    return Color(parsed);
  }
}
