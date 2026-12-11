import 'dart:convert';

import 'document.dart';
import 'document_block.dart';
import 'document_builder.dart';
import 'document_codec.dart';
import 'text_style.dart';

/// The format of Markdown.
///
/// The reader understands the headings, the paragraphs, the lists, the
/// quotes, the pieces of code, the lines that stand between the pieces of a
/// text and the inline marks of a text: the bold, the slanted, the code and
/// the links. The writer writes them back.
final class MarkdownCodec extends DocumentCodec {
  @override
  String get format => 'markdown';

  @override
  bool canRead(List<int> bytes) {
    try {
      utf8.decode(bytes);
      return true;
    } on FormatException {
      return false;
    }
  }

  @override
  Document read(List<int> bytes) {
    final builder = DocumentBuilder();
    final lines = utf8.decode(bytes).split('\n');
    var index = 0;
    while (index < lines.length) {
      final line = lines[index];
      final trimmed = line.trimLeft();

      if (trimmed.startsWith('```')) {
        final language = trimmed.substring(3).trim();
        builder.openBlock(
          BlockTypes.code,
          attributes: language.isEmpty
              ? null
              : <String, Object?>{'language': language},
        );
        index++;
        while (index < lines.length &&
            !lines[index].trimLeft().startsWith('```')) {
          builder.write(lines[index]);
          builder.write('\n');
          index++;
        }
        if (index < lines.length) index++;
        builder.closeBlock();
        continue;
      }

      final heading = _heading.firstMatch(line);
      if (heading != null) {
        builder.openBlock(
          BlockTypes.heading,
          attributes: <String, Object?>{'level': heading.group(1)!.length},
        );
        _writeInline(builder, heading.group(2)!);
        builder.closeBlock();
        index++;
        continue;
      }

      if (trimmed.startsWith('>')) {
        builder.openBlock(BlockTypes.quote);
        _writeInline(builder, trimmed.substring(1).trimLeft());
        builder.closeBlock();
        index++;
        continue;
      }

      final item = _item.firstMatch(line);
      if (item != null) {
        builder.openBlock(
          BlockTypes.listItem,
          attributes: <String, Object?>{
            'ordered': _number.firstMatch(item.group(1)!) != null,
          },
        );
        _writeInline(builder, item.group(2)!);
        builder.closeBlock();
        index++;
        continue;
      }

      if (_divider.hasMatch(line)) {
        builder.openBlock(BlockTypes.divider);
        builder.closeBlock();
        index++;
        continue;
      }

      if (line.trim().isEmpty) {
        index++;
        continue;
      }

      builder.openBlock(BlockTypes.paragraph);
      while (index < lines.length && lines[index].trim().isNotEmpty) {
        _writeInline(builder, lines[index].trim());
        index++;
      }
      builder.closeBlock();
    }
    return builder.build();
  }

  @override
  List<int> write(Document document) {
    final buffer = StringBuffer();
    for (final block in document.blocks) {
      _writeBlock(buffer, document, block);
    }
    // The file of Markdown ends with one line break, not with a blank line.
    final text = buffer.toString().replaceFirst(_end, '\n');
    return utf8.encode(text);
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
        buffer.write('${'#' * depth} $text\n\n');
      case BlockTypes.code:
        final language = block.attributes['language'];
        buffer.write('```${language is String ? language : ''}\n');
        buffer.write(text);
        if (!text.endsWith('\n')) buffer.write('\n');
        buffer.write('```\n\n');
      case BlockTypes.quote:
        for (final line in text.split('\n')) {
          buffer.write('> $line\n');
        }
        buffer.write('\n');
      case BlockTypes.listItem:
        final ordered = block.attributes['ordered'];
        buffer.write('${ordered == true ? '1.' : '-'} $text\n');
      case BlockTypes.divider:
        buffer.write('---\n\n');
      default:
        buffer.write('$text\n\n');
    }
  }

  /// The text of a piece of the document with the marks of Markdown.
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
    if (style == null || text.isEmpty) return text;
    var result = text;
    if (style.fontFamily == 'monospace') result = '`$result`';
    if (style.bold == true) result = '**$result**';
    if (style.italic == true) result = '*$result*';
    final href = style.href;
    if (href != null) result = '[$result]($href)';
    return result;
  }

  /// Writes the text of a line with the inline marks of Markdown.
  static void _writeInline(DocumentBuilder builder, String text) {
    final plain = StringBuffer();
    var index = 0;

    void flush() {
      if (plain.isEmpty) return;
      builder.write(plain.toString());
      plain.clear();
    }

    while (index < text.length) {
      final character = text[index];

      if (character == '`') {
        final end = text.indexOf('`', index + 1);
        if (end > index) {
          flush();
          builder.pushTag('code', TextStyle(fontFamily: 'monospace'));
          builder.write(text.substring(index + 1, end));
          builder.popTag();
          index = end + 1;
          continue;
        }
      }

      if (text.startsWith('**', index)) {
        final end = text.indexOf('**', index + 2);
        if (end > index) {
          flush();
          builder.pushTag('strong', TextStyle(bold: true));
          builder.write(text.substring(index + 2, end));
          builder.popTag();
          index = end + 2;
          continue;
        }
      }

      if (character == '*' || character == '_') {
        final end = text.indexOf(character, index + 1);
        if (end > index) {
          flush();
          builder.pushTag('emphasis', TextStyle(italic: true));
          builder.write(text.substring(index + 1, end));
          builder.popTag();
          index = end + 1;
          continue;
        }
      }

      if (character == '[') {
        final close = text.indexOf(']', index);
        if (close > index &&
            close + 1 < text.length &&
            text[close + 1] == '(') {
          final end = text.indexOf(')', close + 2);
          if (end > close) {
            flush();
            builder.pushTag(
              'link',
              TextStyle(href: text.substring(close + 2, end)),
            );
            builder.write(text.substring(index + 1, close));
            builder.popTag();
            index = end + 1;
            continue;
          }
        }
      }

      plain.write(character);
      index++;
    }

    flush();
  }

  static final RegExp _heading = RegExp(r'^(#{1,6})\s+(.*)$');
  static final RegExp _item = RegExp(r'^\s*([-*+]|\d+[.)])\s+(.*)$');
  static final RegExp _number = RegExp(r'^\d');
  static final RegExp _divider = RegExp(r'^\s*([-*_])(\s*\1){2,}$');
  static final RegExp _end = RegExp(r'\n+$');
}
