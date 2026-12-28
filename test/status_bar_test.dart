import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A factory that keeps the options of every layout it builds.
final class _RecordingTextLayoutFactory implements TextLayoutFactory {
  static const _headless = HeadlessTextLayoutFactory();

  final options = <TextLayoutOptions>[];

  @override
  TextLayout create(TextLayoutOptions options) {
    this.options.add(options);
    return _headless.create(options);
  }
}

void main() {
  test('the part at the end of the bar stands at the right end', () {
    final bar = StatusBar(text: 'Ln 1, Col 1');
    final zoom = Label(text: '100%');
    bar.trailing = zoom;
    final window = Window(width: 300, height: 100, content: bar);
    window.updateLayout();

    expect(zoom.bounds.right, bar.bounds.right - StatusBar.itemPadding);
    expect(zoom.bounds.left, greaterThan(bar.bounds.left));
    expect(zoom.bounds.height, greaterThan(0));
  });

  test('the bar measures the part at the end of it', () {
    final bar = StatusBar(text: 'Ln 1, Col 1');
    final without = bar.measure(const Size(300, 100));

    final zoom = Label(text: '100%');
    bar.trailing = zoom;
    final withPart = bar.measure(const Size(300, 100));

    expect(withPart.width, greaterThan(without.width));
    expect(
      withPart.width,
      without.width + zoom.desiredSize.width + StatusBar.iconGap,
    );
  });

  test(
    'the message of the bar keeps the room of the part at the end',
    () async {
      final factory = _RecordingTextLayoutFactory();
      final bar = StatusBar(text: 'Ln 1, Col 1');
      final zoom = Label(text: '100%');
      bar.trailing = zoom;
      final window = Window(
        width: 300,
        height: 100,
        content: bar,
        textLayoutFactory: factory,
      );
      await window.show();
      window.updateLayout();

      final message = factory.options.firstWhere(
        (options) => options.text == 'Ln 1, Col 1',
      );
      final room =
          300 -
          StatusBar.itemPadding * 2 -
          zoom.desiredSize.width -
          StatusBar.iconGap;

      expect(message.maxWidth, lessThanOrEqualTo(room));
    },
  );

  test('the bar keeps the room the program gave it at both ends', () async {
    final bar = StatusBar(text: 'Ln 1, Col 1')
      ..padding = const EdgeInsets.symmetric(horizontal: 12);
    final zoom = Label(text: '100%');
    bar.trailing = zoom;
    final window = Window(width: 300, height: 100, content: bar);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    expect(zoom.bounds.right, bar.bounds.right - 12);
    final message = renderer.commands.whereType<DrawTextCommand>().firstWhere(
      (command) => command.text == 'Ln 1, Col 1',
    );
    expect(message.position.x, bar.bounds.left + 12);
  });

  test('the message of the bar is cut when it does not fit', () async {
    final bar = StatusBar(text: 'Ln 1, Col 1');
    final zoom = Label(text: '100%');
    bar.trailing = zoom;
    final window = Window(width: 120, height: 100, content: bar);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    // The room for the message is a few pixels, so the message is one line
    // with an ellipsis in place of the part it lost, and it never stands over
    // the part at the end of the bar.
    final message = renderer.commands
        .whereType<DrawTextCommand>()
        .map((command) => command.text)
        .firstWhere((text) => text.contains('…'));
    expect(message.length, lessThan('Ln 1, Col 1'.length));
  });

  test('the part at the end of the bar stays inside the bar', () async {
    final bar = StatusBar(text: 'Ln 1, Col 1');
    final trailing = StackPanel(
      orientation: Orientation.horizontal,
      spacing: 16,
      children: [
        Label(text: '9 characters'),
        Label(text: 'UTF-8'),
      ],
    );
    bar.trailing = trailing;
    final window = Window(width: 120, height: 100, content: bar);
    await window.show();
    window.updateLayout();

    // The part at the end of the bar has no room of its own, so it takes the
    // room of the bar and nothing stands outside of it.
    expect(trailing.bounds.left, greaterThanOrEqualTo(bar.bounds.left));
    expect(trailing.bounds.right, lessThanOrEqualTo(bar.bounds.right));
  });

  test('the part at the end of the bar belongs to the bar', () {
    final bar = StatusBar();
    final zoom = Label(text: '100%');

    bar.trailing = zoom;
    expect(bar.logicalChildren, contains(zoom));

    bar.trailing = null;
    expect(bar.logicalChildren, isNot(contains(zoom)));
  });

  test('a part that belongs to another bar is not taken', () {
    final first = StatusBar();
    final second = StatusBar();
    final zoom = Label(text: '100%');
    first.trailing = zoom;

    expect(() => second.trailing = zoom, throwsStateError);
  });

  test('the bar keeps the height the program gave it', () async {
    final bar = StatusBar(text: 'Ln 1, Col 1')..themeMinHeight = 24;
    final window = Window(width: 300, height: 100, content: bar);
    await window.show();
    window.updateLayout();

    expect(bar.minHeight, 24);
    expect(bar.bounds.height, greaterThanOrEqualTo(24));
  });

  test(
    'the height the program allows wins over the height of the theme',
    () async {
      final bar = StatusBar(text: 'Ln 1, Col 1')
        ..themeMinHeight = 24
        ..maxHeight = 20;
      final window = Window(width: 300, height: 100, content: bar);
      await window.show();
      window.updateLayout();

      expect(bar.minHeight, 20);
      expect(bar.bounds.height, 20);
    },
  );

  test('the line along the top of the bar stands inside the bar', () async {
    final bar = StatusBar(text: 'Ln 1, Col 1')
      ..borderColor = const Color(0x14000000)
      ..borderWidth = 1;
    final window = Window(width: 300, height: 100, content: bar);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    final line = renderer.commands.whereType<DrawLineCommand>().single;
    expect(line.paint.color, const Color(0x14000000));
    expect(line.from.y, bar.bounds.top + 0.5);
    expect(line.to.y, bar.bounds.top + 0.5);
    expect(line.from.x, bar.bounds.left);
    expect(line.to.x, bar.bounds.right);
  });

  test('the bar stays without a line until the program gives it one', () async {
    final bar = StatusBar(text: 'Ln 1, Col 1');
    final window = Window(width: 300, height: 100, content: bar);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    expect(renderer.commands.whereType<DrawLineCommand>(), isEmpty);
  });

  test(
    'the message of the bar is laid out in the family the bar names',
    () async {
      final factory = _RecordingTextLayoutFactory();
      final bar = StatusBar(text: 'Ln 1, Col 1', fontFamily: 'Consolas');
      final window = Window(
        width: 300,
        height: 100,
        content: bar,
        textLayoutFactory: factory,
      );
      await window.show();
      window.updateLayout();

      final messages = factory.options.where(
        (options) => options.text == 'Ln 1, Col 1',
      );
      expect(messages, isNotEmpty);
      expect(messages.last.fontFamily, 'Consolas');

      bar.fontFamily = 'Menlo';
      window.updateLayout();

      final after = factory.options.lastWhere(
        (options) => options.text == 'Ln 1, Col 1',
      );
      expect(after.fontFamily, 'Menlo');
    },
  );
}
