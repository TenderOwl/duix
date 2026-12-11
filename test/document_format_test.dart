import 'dart:convert';

import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('the file of a document', () {
    test('the file keeps the text and the blocks', () {
      final document = Document(
        buffer: TextBuffer(text: 'Title\nText'),
        blocks: [
          DocumentBlock(
            type: BlockTypes.heading,
            start: 0,
            end: 5,
            attributes: const <String, Object?>{'level': 1},
          ),
          DocumentBlock(type: BlockTypes.paragraph, start: 6, end: 10),
        ],
      );

      final bytes = DocumentFormat().write(document);
      final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;

      expect(decoded['format'], 'duix.document');
      expect(decoded['version'], 1);
      expect(decoded['text'], 'Title\nText');
      final blocks = decoded['blocks']! as List<Object?>;
      expect(blocks.length, 2);
      expect((blocks.first! as Map<String, Object?>)['type'], 'heading');
    });

    test('the file goes through the toolkit and comes back the same', () {
      final format = DocumentFormat();
      final document = Document(
        buffer: TextBuffer(text: 'Hello world'),
        blocks: [DocumentBlock(type: BlockTypes.paragraph, start: 0, end: 11)],
      );
      document.tagTable.add(TextTag('strong', TextStyle(bold: true)));
      document.applyTag('strong', 0, 5);
      document.applyStyle(TextStyle(color: const Color(0xFF112233)), 6, 11);
      document.markTable.add(TextMark('begin', 6));
      document.insertEmbed(
        TextEmbed(id: 'a', type: 'image', start: 11, end: 12),
      );

      final again = format.read(format.write(document));

      expect(again.text, 'Hello world');
      expect(again.blocks.length, 1);
      expect(again.blocks.first.type, BlockTypes.paragraph);
      expect(again.tagTable.contains('strong'), isTrue);
      expect(again.styleAt(0).bold, isTrue);
      expect(again.styleAt(6).color, const Color(0xFF112233));
      expect(again.markTable.lookup('begin')!.offset, 6);
      expect(again.embeds.single.id, 'a');
    });

    test('the file keeps the parts that the toolkit does not know', () {
      final format = DocumentFormat();
      final source = jsonEncode(<String, Object?>{
        'format': 'duix.document',
        'version': 1,
        'text': 'Hello',
        'blocks': [
          <String, Object?>{
            'type': 'callout',
            'start': 0,
            'end': 5,
            'attributes': <String, Object?>{'tone': 'warm'},
          },
        ],
        'ranges': [
          <String, Object?>{
            'start': 0,
            'end': 5,
            'style': <String, Object?>{'weight': 700},
          },
        ],
        'attributes': <String, Object?>{'origin': 'other'},
      });

      final document = format.read(utf8.encode(source));

      expect(document.blocks.single.type, 'callout');
      expect(document.blocks.single.attributes['tone'], 'warm');
      expect(document.styleAt(0).properties['weight'], 700);
      expect(document.attributes['origin'], 'other');

      final again = format.read(format.write(document));

      expect(again.blocks.single.type, 'callout');
      expect(again.blocks.single.attributes['tone'], 'warm');
      expect(again.styleAt(0).properties['weight'], 700);
      expect(again.attributes['origin'], 'other');
    });

    test('the reader tells the format from the bytes', () {
      final format = DocumentFormat();

      expect(
        format.canRead(utf8.encode('{"format": "duix.document"}')),
        isTrue,
      );
      expect(format.canRead(utf8.encode('{"format": "other"}')), isFalse);
      expect(format.canRead(utf8.encode('not a map')), isFalse);
    });
  });

  group('the builder of a document', () {
    test('the builder writes the blocks and the text', () {
      final builder = DocumentBuilder();
      builder.openBlock(
        BlockTypes.heading,
        attributes: const <String, Object?>{'level': 2},
      );
      builder.write('Title');
      builder.closeBlock();
      builder.openBlock(BlockTypes.paragraph);
      builder.write('Text');
      builder.closeBlock();

      final document = builder.build();

      expect(document.text, 'Title\nText');
      expect(document.blocks.length, 2);
      expect(document.blocks.first.type, BlockTypes.heading);
      expect(document.blocks.first.attributes['level'], 2);
      expect(document.blocks.first.start, 0);
      expect(document.blocks.first.end, 5);
      expect(document.blocks.last.start, 6);
      expect(document.blocks.last.end, 10);
    });

    test('the builder keeps the tag with its place in the text', () {
      final builder = DocumentBuilder();
      builder.openBlock(BlockTypes.paragraph);
      builder.write('Hello ');
      builder.pushTag('strong', TextStyle(bold: true));
      builder.write('world');
      builder.popTag();
      builder.write('!');
      builder.closeBlock();

      final document = builder.build();

      expect(document.text, 'Hello world!');
      expect(document.styleAt(0).bold, isNull);
      expect(document.styleAt(6).bold, isTrue);
      expect(document.styleAt(11).bold, isNull);
      expect(document.tagTable.contains('strong'), isTrue);
    });

    test('the builder puts the object into the text', () {
      final builder = DocumentBuilder();
      builder.openBlock(BlockTypes.paragraph);
      builder.write('a');
      builder.insertEmbed(
        type: 'image',
        attributes: const <String, Object?>{'src': 'a.png'},
      );
      builder.write('b');
      builder.closeBlock();

      final document = builder.build();

      expect(document.text, 'a${TextEmbed.objectCharacter}b');
      expect(document.embeds.single.type, 'image');
      expect(document.embeds.single.start, 1);
      expect(document.embeds.single.end, 2);
      expect(document.embeds.single.attributes['src'], 'a.png');
    });
  });

  group('the format of Markdown', () {
    test('the reader reads the blocks of the text', () {
      final codec = MarkdownCodec();
      final document = codec.read(
        utf8.encode(
          '# Title\n\nA paragraph.\n\n- one\n- two\n\n> a quote\n\n```dart\ncode\n```\n',
        ),
      );

      expect(document.blocks.map((block) => block.type), <String>[
        BlockTypes.heading,
        BlockTypes.paragraph,
        BlockTypes.listItem,
        BlockTypes.listItem,
        BlockTypes.quote,
        BlockTypes.code,
      ]);
      expect(document.blocks.first.attributes['level'], 1);
      expect(document.blocks[2].attributes['ordered'], isFalse);
      expect(document.blocks.last.attributes['language'], 'dart');
    });

    test('the reader reads the marks of the text', () {
      final codec = MarkdownCodec();
      final document = codec.read(
        utf8.encode('A **bold** and *slanted* and `code` and [link](a.html).'),
      );

      expect(document.styleAt(2).bold, isTrue);
      expect(document.styleAt(13).italic, isTrue);
      expect(document.styleAt(25).fontFamily, 'monospace');
      expect(document.styleAt(35).href, 'a.html');
    });

    test('the writer writes the blocks of the text back', () {
      final codec = MarkdownCodec();
      final builder = DocumentBuilder();
      builder.openBlock(
        BlockTypes.heading,
        attributes: const <String, Object?>{'level': 1},
      );
      builder.write('Title');
      builder.closeBlock();
      builder.openBlock(BlockTypes.paragraph);
      builder.pushTag('strong', TextStyle(bold: true));
      builder.write('bold');
      builder.popTag();
      builder.closeBlock();
      final document = builder.build();

      final text = utf8.decode(codec.write(document));

      expect(text, '# Title\n\n**bold**\n');
    });

    test('the text goes through the reader and the writer', () {
      final codec = MarkdownCodec();
      final source = '# Title\n\nA **bold** text.\n';
      final document = codec.read(utf8.encode(source));

      expect(utf8.decode(codec.write(document)), source);
    });
  });

  group('the format of HTML', () {
    test('the reader reads the blocks of the text', () {
      final codec = HtmlCodec();
      final document = codec.read(
        utf8.encode(
          '<html><body><h1>Title</h1><p>A paragraph.</p>'
          '<ul><li>one</li></ul><blockquote>a quote</blockquote></body></html>',
        ),
      );

      expect(document.blocks.map((block) => block.type), <String>[
        BlockTypes.heading,
        BlockTypes.paragraph,
        BlockTypes.listItem,
        BlockTypes.quote,
      ]);
      expect(document.blocks.first.attributes['level'], 1);
      expect(document.blocks[2].attributes['ordered'], isFalse);
    });

    test('the reader reads the marks of the text', () {
      final codec = HtmlCodec();
      final document = codec.read(
        utf8.encode(
          '<p>A <strong>bold</strong> and <em>slanted</em> and '
          '<a href="a.html">link</a>.</p>',
        ),
      );

      expect(document.styleAt(2).bold, isTrue);
      expect(document.styleAt(12).italic, isTrue);
      expect(document.styleAt(26).href, 'a.html');
    });

    test('the writer writes the blocks of the text back', () {
      final codec = HtmlCodec();
      final builder = DocumentBuilder();
      builder.openBlock(
        BlockTypes.heading,
        attributes: const <String, Object?>{'level': 1},
      );
      builder.write('Title');
      builder.closeBlock();
      builder.openBlock(BlockTypes.paragraph);
      builder.pushTag('strong', TextStyle(bold: true));
      builder.write('bold');
      builder.popTag();
      builder.closeBlock();
      final document = builder.build();

      final text = utf8.decode(codec.write(document));

      expect(text, '<h1>Title</h1>\n<p><strong>bold</strong></p>\n');
    });

    test('the reader knows the file of HTML from the bytes', () {
      final codec = HtmlCodec();

      expect(codec.canRead(utf8.encode('<p>text</p>')), isTrue);
      expect(codec.canRead(utf8.encode('plain text')), isFalse);
    });
  });
}
