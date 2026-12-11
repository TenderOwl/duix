import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  test('the text of the control is the text of the tree of the spans', () {
    final text = RichText(
      span: const TextSpan(
        text: 'Hello ',
        children: [TextSpan(text: 'world', bold: true)],
      ),
    );

    expect(text.text, 'Hello world');
    expect(text.parts.length, 2);
    expect(text.parts.first.text, 'Hello ');
    expect(text.parts.first.bold, isFalse);
    expect(text.parts.last.text, 'world');
    expect(text.parts.last.bold, isTrue);
  });

  test('the look of a span is taken from the span that holds it', () {
    final text = RichText(
      span: const TextSpan(
        bold: true,
        color: Color(0xFF0000FF),
        children: [
          TextSpan(text: 'a'),
          TextSpan(text: 'b', italic: true),
        ],
      ),
    );

    expect(text.parts.first.bold, isTrue);
    expect(text.parts.first.italic, isFalse);
    expect(text.parts.first.color, const Color(0xFF0000FF));
    expect(text.parts.last.bold, isTrue);
    expect(text.parts.last.italic, isTrue);
    expect(text.parts.last.color, const Color(0xFF0000FF));
  });

  test('a span may turn off the look of the span that holds it', () {
    final text = RichText(
      span: const TextSpan(
        bold: true,
        children: [TextSpan(text: 'a', bold: false)],
      ),
    );

    expect(text.parts.first.bold, isFalse);
  });

  test('a link under a link is a link too', () {
    final text = RichText(
      span: const TextSpan(
        href: 'root',
        children: [TextSpan(text: 'a')],
      ),
    );

    expect(text.parts.first.href, 'root');
  });

  test('the parts of the text are drawn with their colors', () {
    final text = RichText(
      span: const TextSpan(
        text: 'ab',
        children: [TextSpan(text: 'cd', color: Color(0xFFFF0000))],
      ),
      color: const Color(0xFF000000),
    );
    text.measure(const Size(400, 100));
    text.arrange(const Rect.fromLTWH(0, 0, 400, 100));

    final renderer = RecordingDrawingContext();
    text.render(renderer);

    final commands = renderer.commands.whereType<DrawTextCommand>().toList();
    expect(commands.map((command) => command.text), ['ab', 'cd']);
    expect(commands.first.color, const Color(0xFF000000));
    expect(commands.last.color, const Color(0xFFFF0000));
  });

  test('a click on a link tells the control that the link was opened', () {
    final opened = <String>[];
    final text = RichText(
      span: const TextSpan(
        text: 'ab ',
        children: [TextSpan(text: 'link', href: 'https://example.org')],
      ),
    )..onLinkActivated = opened.add;
    final window = Window(width: 400, height: 100, content: text);

    window.dispatchPointerDown(_point(4));
    window.dispatchPointerUp(_point(4));

    expect(opened, ['https://example.org']);
  });

  test('a click outside of a link opens nothing', () {
    final opened = <String>[];
    final text = RichText(
      span: const TextSpan(
        text: 'ab ',
        children: [TextSpan(text: 'link', href: 'https://example.org')],
      ),
    )..onLinkActivated = opened.add;
    final window = Window(width: 400, height: 100, content: text);

    window.dispatchPointerDown(_point(0));
    window.dispatchPointerUp(_point(0));

    expect(opened, isEmpty);
  });

  test('the pointer stands over a link as the hand', () {
    final text = RichText(
      span: const TextSpan(
        text: 'ab ',
        children: [TextSpan(text: 'link', href: 'https://example.org')],
      ),
    );
    final window = Window(width: 400, height: 100, content: text);
    window.updateLayout();

    window.dispatchPointerMove(_point(4));
    expect(text.cursor, Cursor.pointer);

    window.dispatchPointerMove(_point(0));
    expect(text.cursor, Cursor.arrow);
  });

  test('the text takes the same room as the text of a label', () {
    final text = RichText(span: const TextSpan(text: 'abcdef'));
    final plain = Label(text: 'abcdef');

    text.measure(const Size(400, 100));
    plain.measure(const Size(400, 100));

    expect(text.desiredSize, plain.desiredSize);
  });

  test('the cut text keeps the link under the pointer', () {
    final opened = <String>[];
    final text = RichText(
      span: const TextSpan(
        text: 'ab',
        children: [TextSpan(text: 'cdefgh', href: 'link')],
      ),
      ellipsize: Ellipsize.end,
    )..onLinkActivated = opened.add;
    final window = Window(width: 40, height: 100, content: text);

    window.dispatchPointerDown(_point(2));
    window.dispatchPointerUp(_point(2));

    expect(opened, ['link']);
  });

  test('the parts that stand next to each other follow one another', () {
    const span = TextSpan(
      children: [
        TextSpan(text: 'a'),
        TextSpan(text: 'b'),
        TextSpan(text: 'c'),
      ],
    );

    final parts = span.parts();

    expect(parts.length, 3);
    expect(parts[0].start, 0);
    expect(parts[0].end, 1);
    expect(parts[1].start, 1);
    expect(parts[1].end, 2);
    expect(parts[2].start, 2);
    expect(parts[2].end, 3);
  });

  test('the tree of the spans is a tree of the parts of the text', () {
    const span = TextSpan(
      text: 'a',
      children: [
        TextSpan(
          text: 'b',
          children: [TextSpan(text: 'c', bold: true)],
        ),
      ],
    );

    final parts = span.parts();

    expect(parts.length, 3);
    expect(parts[0].text, 'a');
    expect(parts[0].start, 0);
    expect(parts[0].end, 1);
    expect(parts[1].text, 'b');
    expect(parts[1].start, 1);
    expect(parts[1].end, 2);
    expect(parts[2].text, 'c');
    expect(parts[2].start, 2);
    expect(parts[2].end, 3);
    expect(parts[2].bold, isTrue);
    expect(span.plainText, 'abc');
  });
}

/// The point of the character of the text with the given offset.
///
/// The width of a character of the headless layout is 0.6 of the size of the
/// font, and the font of the control is 14 by default.
Point _point(double characterOffset) => Point(characterOffset * 8.4, 6);
