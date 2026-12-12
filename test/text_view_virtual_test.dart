import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The factory that keeps the layouts it makes.
///
/// The layouts of the lines that the viewport left are released, so the list
/// of the layouts tells how many lines are laid out at the moment.
final class _CountingTextLayoutFactory implements TextLayoutFactory {
  static const _headless = HeadlessTextLayoutFactory();

  final List<TextLayout> created = <TextLayout>[];

  /// The number of the layouts that are alive.
  int get liveCount => created.where((layout) => !layout.isDisposed).length;

  @override
  TextLayout create(TextLayoutOptions options) {
    final layout = _headless.create(options);
    created.add(layout);
    return layout;
  }
}

Document _documentOfLines(int count) => Document(
  buffer: TextBuffer(
    text: List.generate(count, (index) => 'Line $index').join('\n'),
  ),
);

/// The number of the line that holds the offset.
int _lineOf(String text, int offset) =>
    '\n'.allMatches(text.substring(0, offset)).length;

void main() {
  group('the virtual layout of TextView', () {
    test('lays out only the lines that the viewport shows', () {
      final factory = _CountingTextLayoutFactory();
      final view = TextView(document: _documentOfLines(500), fontSize: 10);
      final window = Window(
        width: 200,
        height: 100,
        content: view,
        textLayoutFactory: factory,
      );
      window.updateLayout();

      expect(view.contentHeight, greaterThan(0));
      // The document has 500 lines and the viewport of 100 px shows a few of
      // them, so the work of the layout is the work of a few lines.
      expect(factory.created.length, lessThan(40));
    });

    test(
      'gives the lines that are not shown the height of the lines that are',
      () {
        final small = TextView(document: _documentOfLines(500), fontSize: 10);
        final smallWindow = Window(width: 200, height: 100, content: small);
        smallWindow.updateLayout();

        final whole = TextView(document: _documentOfLines(500), fontSize: 10);
        final wholeWindow = Window(width: 200, height: 8000, content: whole);
        wholeWindow.updateLayout();

        expect(small.contentHeight, whole.contentHeight);
      },
    );

    test('keeps the height of the lines of every look apart', () {
      final builder = DocumentBuilder();
      builder.openBlock(
        BlockTypes.heading,
        attributes: const <String, Object?>{'level': 1},
      );
      builder.write('The title');
      builder.closeBlock();
      for (var index = 0; index < 300; index++) {
        builder.openBlock(BlockTypes.paragraph);
        builder.write('Line $index');
        builder.closeBlock();
      }
      final document = builder.build();

      final small = TextView(document: document, fontSize: 10);
      final smallWindow = Window(width: 300, height: 100, content: small);
      smallWindow.updateLayout();

      final whole = TextView(document: document, fontSize: 10);
      final wholeWindow = Window(width: 300, height: 100000, content: whole);
      wholeWindow.updateLayout();

      expect(small.contentHeight, whole.contentHeight);
    });

    test('releases the layouts of the lines that the viewport left', () {
      final factory = _CountingTextLayoutFactory();
      final view = TextView(document: _documentOfLines(2000), fontSize: 10);
      final window = Window(
        width: 200,
        height: 100,
        content: view,
        textLayoutFactory: factory,
      );
      window.updateLayout();
      for (var step = 1; step <= 20; step++) {
        view.scrollTo(view.contentHeight * step / 20);
        window.updateLayout();
      }

      // The document has 2000 lines, and only the lines near the viewport
      // keep their layouts.
      expect(factory.liveCount, lessThan(400));
    });

    test('places the caret in the line that stands under the pointer', () {
      final view = TextView(document: _documentOfLines(500), fontSize: 10);
      final window = Window(width: 200, height: 100, content: view);
      window.updateLayout();
      view.scrollTo(1000);
      window.updateLayout();

      window.dispatchPointerDown(const Point(10, 20));
      window.dispatchPointerUp(const Point(10, 20));

      // The pointer stands over a line that the scroll brought into the view.
      expect(_lineOf(view.document.text, view.caretOffset), greaterThan(60));
    });

    test('scrolls to the caret when the caret moves far away', () {
      final view = TextView(document: _documentOfLines(500), fontSize: 10);
      final window = Window(width: 200, height: 100, content: view);
      // The buffer of a document holds its caret at the end of the text, so
      // the test puts the caret at the start and watches the scroll follow it.
      view.buffer.moveCaret(0);
      window.updateLayout();
      expect(view.verticalOffset, 0);

      view.buffer.moveCaret(view.document.text.length);
      window.updateLayout();

      expect(view.verticalOffset, greaterThan(0));
      // The last line of the document stands inside the viewport.
      expect(
        view.verticalOffset + view.bounds.height,
        greaterThanOrEqualTo(view.contentHeight - 20),
      );
    });

    test('gives an empty line the height of a line', () {
      final withEmpty = TextView(
        document: Document(buffer: TextBuffer(text: 'one\n\ntwo')),
        fontSize: 10,
      );
      final withoutEmpty = TextView(
        document: Document(buffer: TextBuffer(text: 'one\ntwo')),
        fontSize: 10,
      );
      final first = Window(width: 200, height: 100, content: withEmpty);
      final second = Window(width: 200, height: 100, content: withoutEmpty);
      first.updateLayout();
      second.updateLayout();

      expect(withEmpty.contentHeight - withoutEmpty.contentHeight, 13);
    });

    test('gives no box to an object that is not on the screen', () {
      final builder = DocumentBuilder();
      builder.openBlock(BlockTypes.paragraph);
      for (var index = 0; index < 200; index++) {
        builder.write('Line $index\n');
      }
      builder.insertEmbed(
        type: 'image',
        attributes: const <String, Object?>{'width': 50.0, 'height': 20.0},
      );
      builder.closeBlock();
      final document = builder.build();

      final view = TextView(document: document, fontSize: 10);
      final window = Window(width: 200, height: 100, content: view);
      view.buffer.moveCaret(0);
      window.updateLayout();

      expect(view.embedRect(document.embeds.first.id), isNull);
    });

    test('lays the lines of the viewport out again when the font changes', () {
      final factory = _CountingTextLayoutFactory();
      final view = TextView(document: _documentOfLines(500), fontSize: 10);
      final window = Window(
        width: 200,
        height: 100,
        content: view,
        textLayoutFactory: factory,
      );
      window.updateLayout();
      final before = view.contentHeight;

      view.fontSize = 20;
      window.updateLayout();

      expect(view.contentHeight, greaterThan(before));
      expect(factory.liveCount, lessThan(40));
    });
  });
}
