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
}
