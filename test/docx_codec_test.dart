import 'dart:convert';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

Document _documentOf(List<String> texts, {String type = BlockTypes.paragraph}) {
  final builder = DocumentBuilder();
  for (final text in texts) {
    builder.openBlock(type);
    builder.write(text);
    builder.closeBlock();
  }
  return builder.build();
}

void main() {
  group('the format of Word', () {
    test('the file of a document is read back', () {
      final codec = DocxCodec();
      final document = _documentOf(['Hello', 'World']);

      final bytes = codec.write(document);
      final read = codec.read(bytes);

      expect(read.text.replaceAll('\n', ' '), 'Hello World');
      expect(read.blocks, hasLength(2));
      expect(read.blocks.first.type, BlockTypes.paragraph);
    });

    test('the bytes of a document are the bytes of a package', () {
      final codec = DocxCodec();

      final bytes = codec.write(_documentOf(['Hello']));

      expect(bytes.length, greaterThan(100));
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4B);
      expect(codec.canRead(bytes), isTrue);
    });

    test('the bytes of another format are not read', () {
      final codec = DocxCodec();

      expect(codec.canRead(<int>[1, 2, 3, 4]), isFalse);
      expect(codec.canRead(const <int>[]), isFalse);
    });

    test('the headings keep their level', () {
      final codec = DocxCodec();
      final builder = DocumentBuilder();
      builder.openBlock(
        BlockTypes.heading,
        attributes: const <String, Object?>{'level': 2},
      );
      builder.write('Title');
      builder.closeBlock();

      final read = codec.read(codec.write(builder.build()));

      expect(read.blocks, hasLength(1));
      expect(read.blocks.first.type, BlockTypes.heading);
      expect(read.blocks.first.attributes['level'], 2);
    });

    test('the lists keep their kind', () {
      final codec = DocxCodec();
      final builder = DocumentBuilder();
      builder.openBlock(
        BlockTypes.listItem,
        attributes: const <String, Object?>{'ordered': true},
      );
      builder.write('One');
      builder.closeBlock();
      builder.openBlock(
        BlockTypes.listItem,
        attributes: const <String, Object?>{'ordered': false},
      );
      builder.write('Two');
      builder.closeBlock();

      final read = codec.read(codec.write(builder.build()));

      expect(read.blocks, hasLength(2));
      expect(read.blocks.first.type, BlockTypes.listItem);
      expect(read.blocks.first.attributes['ordered'], isTrue);
      expect(read.blocks.last.attributes['ordered'], isFalse);
    });

    test('the quotes keep their kind', () {
      final codec = DocxCodec();
      final builder = DocumentBuilder();
      builder.openBlock(BlockTypes.quote);
      builder.write('A quote');
      builder.closeBlock();

      final read = codec.read(codec.write(builder.build()));

      expect(read.blocks.first.type, BlockTypes.quote);
    });

    test('the bold and the slanted keep their look', () {
      final codec = DocxCodec();
      final document = Document();
      document.buffer.insertText('one two');
      document.applyStyle(TextStyle(bold: true), 0, 3);
      document.applyStyle(TextStyle(italic: true), 4, 7);

      final read = codec.read(codec.write(document));

      expect(read.styleAt(0).bold, isTrue);
      expect(read.styleAt(0).italic, isNull);
      expect(read.styleAt(4).italic, isTrue);
      expect(read.styleAt(4).bold, isNull);
    });

    test('the color of the text keeps its look', () {
      final codec = DocxCodec();
      final document = Document();
      document.buffer.insertText('one');
      document.applyStyle(TextStyle(color: const Color(0xFF102030)), 0, 3);

      final read = codec.read(codec.write(document));

      expect(read.styleAt(0).color, const Color(0xFF102030));
    });

    test('the link keeps its target', () {
      final codec = DocxCodec();
      final document = Document();
      document.buffer.insertText('one two');
      document.tagTable.add(
        TextTag('link', TextStyle(href: 'https://example.org/')),
      );
      document.applyTag('link', 4, 7);

      final read = codec.read(codec.write(document));

      final tag = read.tagTable.lookup('link');
      expect(tag, isNotNull);
      expect(tag!.style.href, 'https://example.org/');
    });

    test('the object of the text keeps its picture', () {
      final codec = DocxCodec();
      final builder = DocumentBuilder();
      builder.openBlock(BlockTypes.paragraph);
      builder.write('Before ');
      builder.insertEmbed(
        type: 'image',
        attributes: <String, Object?>{
          'name': 'picture.png',
          'width': 120.0,
          'height': 80.0,
          'data': base64Encode(<int>[1, 2, 3, 4, 5]),
        },
      );
      builder.write(' after');
      builder.closeBlock();

      final read = codec.read(codec.write(builder.build()));

      expect(read.embeds, hasLength(1));
      expect(read.embeds.first.type, 'image');
      expect(read.embeds.first.attributes['name'], 'picture.png');
      expect(read.embeds.first.attributes['width'], 120.0);
      expect(
        read.embeds.first.attributes['data'],
        base64Encode(<int>[1, 2, 3, 4, 5]),
      );
      expect(read.text, contains('Before '));
    });
  });
}
