import 'package:duix/dui.dart';
import 'package:test/test.dart';

Document _documentOf(String text) {
  final builder = DocumentBuilder();
  builder.openBlock(BlockTypes.paragraph);
  builder.write(text);
  builder.closeBlock();
  return builder.build();
}

void main() {
  group('the objects of a document', () {
    test('the object takes a sign in the text', () {
      final document = Document();
      final name = document.insertEmbedAt(0, type: 'image');

      expect(document.text, TextEmbed.objectCharacter);
      expect(document.embeds, hasLength(1));
      expect(document.embeds.first.id, name);
      expect(document.embeds.first.type, 'image');
      expect(document.embeds.first.start, 0);
      expect(document.embeds.first.end, 1);
    });

    test('the sign of the object keeps the offsets of the text true', () {
      final document = Document();
      document.buffer.insertText('one two');
      document.insertEmbedAt(3, type: 'image');

      expect(document.text, 'one\u{FFFC} two');
      expect(document.embedAt(3), isNotNull);
      expect(document.embedAt(4), isNull);
      expect(document.embedById(document.embeds.first.id), isNotNull);
    });

    test('the object goes out with its sign', () {
      final document = Document();
      document.buffer.insertText('one two');
      final name = document.insertEmbedAt(3, type: 'image');

      expect(document.removeEmbedAt(name), isTrue);

      expect(document.text, 'one two');
      expect(document.embeds, isEmpty);
    });

    test('the undo takes the object back', () {
      final document = Document();
      document.buffer.insertText('one two');
      document.insertEmbedAt(3, type: 'image');

      document.undo();
      expect(document.embeds, isEmpty);

      document.undo();
      expect(document.text, 'one two');
    });

    test('the redo returns the object', () {
      final document = Document();
      document.buffer.insertText('one two');
      document.insertEmbedAt(3, type: 'image');

      document.undo();
      document.undo();
      document.redo();
      document.redo();

      expect(document.text, 'one\u{FFFC} two');
      expect(document.embeds, hasLength(1));
    });

    test('the name of an object is free', () {
      final document = Document();
      final first = document.insertEmbedAt(0, type: 'image');
      final second = document.insertEmbedAt(1, type: 'video');

      expect(first, isNot(second));
      expect(document.embeds.map((embed) => embed.id).toSet(), hasLength(2));
    });
  });

  group('the objects in the TextView', () {
    test('the object takes a box of its own size', () {
      final document = _documentOf('one two');
      document.insertEmbedAt(3, type: 'image');
      final view = TextView(document: document, fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();

      final rect = view.embedRect(document.embeds.first.id);

      expect(rect, isNotNull);
      expect(rect!.width, 160);
      expect(rect.height, 90);
    });

    test('the size of the object comes from its attributes', () {
      final document = _documentOf('one two');
      document.insertEmbedAt(
        3,
        type: 'image',
        attributes: const {'width': 40.0, 'height': 30.0},
      );
      final view = TextView(document: document, fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();

      final rect = view.embedRect(document.embeds.first.id);

      expect(rect, isNotNull);
      expect(rect!.width, 40);
      expect(rect.height, 30);
    });

    test('the program gives the widget of the object', () {
      final document = _documentOf('one two');
      document.insertEmbedAt(3, type: 'widget');
      final made = <String>[];
      final view = TextView(document: document, fontSize: 10)
        ..embedBuilder = (embed) {
          made.add(embed.id);
          return Label(text: 'object');
        };
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();

      expect(made, hasLength(1));
      expect(made.first, document.embeds.first.id);
      expect(view.logicalChildren.whereType<Label>(), hasLength(1));
    });

    test(
      'the widget of the object stands in the place of the object',
      () async {
        final document = _documentOf('one two');
        document.insertEmbedAt(3, type: 'widget');
        late Label widget;
        final view = TextView(document: document, fontSize: 10)
          ..embedBuilder = (embed) => widget = Label(text: 'object');
        final window = Window(width: 200, height: 200, content: view);
        await window.show();
        window.updateLayout();
        window.renderFrame(RecordingDrawingContext());

        final rect = view.embedRect(document.embeds.first.id);

        expect(rect, isNotNull);
        expect(widget.bounds.left, rect!.left);
        expect(widget.bounds.top, rect.top);
      },
    );

    test('the painter of the program draws the object', () async {
      final document = _documentOf('one two');
      document.insertEmbedAt(3, type: 'image');
      final drawn = <Rect>[];
      final view = TextView(document: document, fontSize: 10)
        ..embedPainter = (context, embed, rect) => drawn.add(rect);
      final window = Window(width: 200, height: 200, content: view);
      await window.show();
      window.updateLayout();
      window.renderFrame(RecordingDrawingContext());

      expect(drawn, hasLength(1));
      expect(drawn.first.width, 160);
    });

    test('the object goes away with its widget', () {
      final document = _documentOf('one two');
      final name = document.insertEmbedAt(3, type: 'widget');
      final view = TextView(document: document, fontSize: 10)
        ..embedBuilder = (embed) => Label(text: 'object');
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();

      expect(view.logicalChildren.whereType<Label>(), hasLength(1));

      view.removeEmbed(name);

      expect(view.logicalChildren.whereType<Label>(), isEmpty);
      expect(document.text, 'one two');
    });

    test('the view puts an object into the document', () {
      final document = _documentOf('one two');
      final view = TextView(document: document, fontSize: 10);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      document.buffer.moveCaret(3);

      final name = view.insertEmbed(type: 'image', width: 20, height: 10);

      expect(name, isNotEmpty);
      expect(document.text, 'one\u{FFFC} two');
      expect(document.embeds.first.attributes['width'], 20.0);
      expect(view.selectedEmbed, isNotNull);
    });

    test('the read only view does not take objects', () {
      final document = _documentOf('one two');
      final view = TextView(document: document, fontSize: 10, readOnly: true);
      final window = Window(width: 200, height: 200, content: view);
      window.updateLayout();
      document.buffer.moveCaret(3);

      expect(view.insertEmbed(type: 'image'), isEmpty);
      expect(document.embeds, isEmpty);
    });
  });
}
