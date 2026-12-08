import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The texts that a window drew.
List<String> _texts(RecordingDrawingContext renderer) => renderer.commands
    .whereType<DrawTextCommand>()
    .map((command) => command.text)
    .toList();

/// The text of a button that is too long for its room.
const _longText = 'A very long text of the button';

void main() {
  test('the button cuts the text of its label', () async {
    final button = Button(
      content: Label(text: _longText),
      ellipsize: Ellipsize.end,
    );
    final window = Window(width: 120, height: 60, content: button);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    final texts = _texts(renderer);
    expect(texts, hasLength(1));
    expect(texts.first, endsWith('…'));
    expect(texts.first.length, lessThan(_longText.length));
  });

  test('the ellipsis stands at the start of the text', () async {
    final button = Button(
      content: Label(text: _longText),
      ellipsize: Ellipsize.start,
    );
    final window = Window(width: 120, height: 60, content: button);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    final texts = _texts(renderer);
    expect(texts, hasLength(1));
    expect(texts.first, startsWith('…'));
    expect(texts.first.length, lessThan(_longText.length));
  });

  test('the ellipsis stands in the middle of the text', () async {
    final button = Button(
      content: Label(text: _longText),
      ellipsize: Ellipsize.middle,
    );
    final window = Window(width: 120, height: 60, content: button);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    final texts = _texts(renderer);
    expect(texts, hasLength(1));
    expect(texts.first, contains('…'));
    expect(texts.first.indexOf('…'), greaterThan(0));
    expect(texts.first.length, lessThan(_longText.length));
  });

  test('the text that fits is not cut', () async {
    final button = Button(
      content: Label(text: 'Buy'),
      ellipsize: Ellipsize.end,
    );
    final window = Window(width: 200, height: 60, content: button);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    expect(_texts(renderer), ['Buy']);
  });

  test('the label with an ellipsis of its own keeps it', () async {
    final button = Button(
      content: Label(text: _longText, ellipsize: Ellipsize.start),
      ellipsize: Ellipsize.end,
    );
    final window = Window(width: 120, height: 60, content: button);
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    final texts = _texts(renderer);
    expect(texts, hasLength(1));
    expect(texts.first, startsWith('…'));
  });

  test('the button with an ellipsis keeps the height of one line', () async {
    final plain = Button(content: Label(text: _longText));
    final plainWindow = Window(width: 120, height: 200, content: plain);
    await plainWindow.show();
    plainWindow.updateLayout();
    final plainRenderer = RecordingDrawingContext();

    plainWindow.renderFrame(plainRenderer);

    final cut = Button(
      content: Label(text: _longText),
      ellipsize: Ellipsize.end,
    );
    final cutWindow = Window(width: 120, height: 200, content: cut);
    await cutWindow.show();
    cutWindow.updateLayout();
    final cutRenderer = RecordingDrawingContext();

    cutWindow.renderFrame(cutRenderer);

    // The text without an ellipsis wraps into several lines, and the cut text
    // stands on one line.
    expect(_texts(plainRenderer).length, greaterThan(1));
    expect(_texts(cutRenderer), hasLength(1));
  });

  test('the theme cuts the text by a rule of CSS', () async {
    final theme = Theme(
      name: 'cut',
      css: CssStyleSheet.parse('label { ellipsize: end; }'),
    );
    final button = Button(content: Label(text: _longText));
    final window = Window(width: 120, height: 60, content: button)
      ..theme = theme;
    await window.show();
    window.updateLayout();
    final renderer = RecordingDrawingContext();

    window.renderFrame(renderer);

    final texts = _texts(renderer);
    expect(texts, hasLength(1));
    expect(texts.first, endsWith('…'));
  });

  test('the ellipsize of a panel reaches the controls of the tree', () {
    final label = Label(text: _longText);
    final panel = StackPanel(children: [label])..ellipsize = Ellipsize.end;

    expect(label.ellipsize, Ellipsize.end);
    expect(panel.ellipsize, Ellipsize.end);
  });
}
