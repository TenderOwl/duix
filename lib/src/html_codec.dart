import 'dart:convert';

import 'document.dart';
import 'document_block.dart';
import 'document_builder.dart';
import 'document_codec.dart';
import 'text_style.dart';

/// The format of HTML.
///
/// The reader understands the paragraphs, the headings, the lists, the quotes,
/// the pieces of code, the lines that stand between the pieces of a text, the
/// pictures and the inline marks of a text: the bold, the slanted, the code
/// and the links. The writer writes them back.
final class HtmlCodec extends DocumentCodec {
  @override
  String get format => 'html';

  @override
  bool canRead(List<int> bytes) {
    try {
      final text = utf8.decode(bytes);
      return _tag.hasMatch(text);
    } on FormatException {
      return false;
    }
  }

  @override
  Document read(List<int> bytes) {
    final builder = DocumentBuilder();
    final source = utf8.decode(bytes);
    var index = 0;
    var pendingSpace = false;
    var ordered = false;

    void writeText(String text) {
      final collapsed = text.replaceAll(_space, ' ');
      if (collapsed.isEmpty) return;
      final leading = collapsed.startsWith(' ');
      final trailing = collapsed.endsWith(' ');
      final trimmed = collapsed.trim();
      if (trimmed.isEmpty) {
        pendingSpace = pendingSpace || leading;
        return;
      }
      if (pendingSpace || leading) {
        if (builder.text.isNotEmpty && !builder.text.endsWith(' ')) {
          builder.write(' ');
        }
      }
      pendingSpace = trailing;
      builder.write(trimmed);
    }

    while (index < source.length) {
      final open = source.indexOf('<', index);
      if (open < 0) {
        writeText(source.substring(index));
        break;
      }
      if (open > index) {
        writeText(source.substring(index, open));
      }
      final close = source.indexOf('>', open);
      if (close < 0) {
        writeText(source.substring(open));
        break;
      }
      final tag = source.substring(open + 1, close);
      if (tag.startsWith('!')) {
        index = close + 1;
        continue;
      }
      if (tag.startsWith('/')) {
        final name = tag.substring(1).trim().toLowerCase();
        _closeTag(builder, name);
        if (_blocks.contains(name)) pendingSpace = false;
      } else {
        final name = _nameOf(tag);
        final attributes = _attributesOf(tag);
        if (_blocks.contains(name)) pendingSpace = false;
        if (name == 'ol') ordered = true;
        if (name == 'ul') ordered = false;
        _openTag(builder, name, attributes, ordered);
      }
      index = close + 1;
    }
    return builder.build();
  }

  @override
  List<int> write(Document document) {
    final buffer = StringBuffer();
    var index = 0;
    while (index < document.blocks.length) {
      final block = document.blocks[index];
      if (block.type == BlockTypes.listItem) {
        final ordered = block.attributes['ordered'] == true;
        buffer.write(ordered ? '<ol>\n' : '<ul>\n');
        while (index < document.blocks.length &&
            document.blocks[index].type == BlockTypes.listItem) {
          final item = document.blocks[index];
          buffer.write(
            '<li>${_inlineText(document, item.start, item.end)}</li>\n',
          );
          index++;
        }
        buffer.write(ordered ? '</ol>\n' : '</ul>\n');
        continue;
      }
      _writeBlock(buffer, document, block);
      index++;
    }
    return utf8.encode(buffer.toString());
  }

  /// One block of the document as it goes into the file.
  static void _writeBlock(
    StringBuffer buffer,
    Document document,
    DocumentBlock block,
  ) {
    final text = _inlineText(document, block.start, block.end);
    switch (block.type) {
      case BlockTypes.heading:
        final level = block.attributes['level'];
        final depth = level is int && level >= 1 && level <= 6 ? level : 1;
        buffer.write('<h$depth>$text</h$depth>\n');
      case BlockTypes.code:
        buffer.write('<pre><code>${_escape(text)}</code></pre>\n');
      case BlockTypes.quote:
        buffer.write('<blockquote>$text</blockquote>\n');
      case BlockTypes.divider:
        buffer.write('<hr>\n');
      default:
        buffer.write('<p>$text</p>\n');
    }
  }

  /// The text of a piece of the document with the marks of HTML.
  static String _inlineText(Document document, int start, int end) {
    final text = document.text;
    final buffer = StringBuffer();
    var position = start.clamp(0, text.length);
    final limit = end.clamp(0, text.length);
    var style = position < limit ? document.styleAt(position) : null;
    var runStart = position;
    while (position < limit) {
      final current = document.styleAt(position);
      if (style == null || current != style) {
        buffer.write(_run(text.substring(runStart, position), style));
        style = current;
        runStart = position;
      }
      position++;
    }
    buffer.write(_run(text.substring(runStart, limit), style));
    return buffer.toString();
  }

  /// A piece of the text with the marks of its look.
  static String _run(String text, TextStyle? style) {
    if (style == null || text.isEmpty) return _escape(text);
    var result = _escape(text);
    if (style.fontFamily == 'monospace') result = '<code>$result</code>';
    if (style.bold == true) result = '<strong>$result</strong>';
    if (style.italic == true) result = '<em>$result</em>';
    final href = style.href;
    if (href != null) {
      result = '<a href="${_escapeAttribute(href)}">$result</a>';
    }
    return result;
  }

  /// The text with the signs that HTML keeps for itself.
  static String _escape(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  /// The value of an attribute with the signs that HTML keeps for itself.
  static String _escapeAttribute(String text) =>
      _escape(text).replaceAll('"', '&quot;');

  /// Opens a tag of the source.
  static void _openTag(
    DocumentBuilder builder,
    String name,
    Map<String, String> attributes,
    bool ordered,
  ) {
    switch (name) {
      case 'p':
        builder.openBlock(BlockTypes.paragraph);
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        builder.openBlock(
          BlockTypes.heading,
          attributes: <String, Object?>{'level': int.parse(name.substring(1))},
        );
      case 'blockquote':
        builder.openBlock(BlockTypes.quote);
      case 'pre':
        builder.openBlock(BlockTypes.code);
      case 'li':
        builder.openBlock(
          BlockTypes.listItem,
          attributes: <String, Object?>{'ordered': ordered},
        );
      case 'hr':
        builder.openBlock(BlockTypes.divider);
        builder.closeBlock();
      case 'strong':
      case 'b':
        builder.pushTag('strong', TextStyle(bold: true));
      case 'em':
      case 'i':
        builder.pushTag('emphasis', TextStyle(italic: true));
      case 'code':
        builder.pushTag('code', TextStyle(fontFamily: 'monospace'));
      case 'a':
        builder.pushTag('link', TextStyle(href: attributes['href'] ?? ''));
      case 'img':
        final source = attributes['src'];
        builder.insertEmbed(
          type: 'image',
          attributes: source == null ? null : <String, Object?>{'src': source},
        );
      case 'br':
        builder.write('\n');
    }
  }

  /// Closes a tag of the source.
  static void _closeTag(DocumentBuilder builder, String name) {
    switch (name) {
      case 'p':
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
      case 'blockquote':
      case 'pre':
      case 'li':
        builder.closeBlock();
      case 'strong':
      case 'b':
        builder.popTag();
      case 'em':
      case 'i':
        builder.popTag();
      case 'code':
        builder.popTag();
      case 'a':
        builder.popTag();
    }
  }

  /// The name of a tag of the source.
  static String _nameOf(String tag) {
    final space = tag.indexOf(' ');
    final name = space < 0 ? tag : tag.substring(0, space);
    return name.trim().toLowerCase();
  }

  /// The attributes of a tag of the source.
  static Map<String, String> _attributesOf(String tag) {
    final attributes = <String, String>{};
    for (final match in _attribute.allMatches(tag)) {
      final name = match.group(1);
      final value = match.group(2);
      if (name == null) continue;
      attributes[name.toLowerCase()] = value ?? '';
    }
    return attributes;
  }

  /// The tags that hold the blocks of a document.
  static const List<String> _blocks = <String>[
    'p',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'blockquote',
    'pre',
    'li',
  ];

  static final RegExp _space = RegExp(r'\s+');
  static final RegExp _tag = RegExp(r'<[a-zA-Z!/][^>]*>');
  static final RegExp _attribute = RegExp(
    r'([a-zA-Z_][-a-zA-Z0-9_]*)\s*=\s*"([^"]*)"',
  );
}
