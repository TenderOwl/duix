import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A control that counts the presses of the pointer.
final class _Counter extends Control {
  _Counter(this.size);

  final Size size;
  int clicks = 0;

  @override
  bool get isFocusable => false;

  @override
  Size measureCore(Size availableSize) => size;

  @override
  void renderCore(DrawingContext context) {
    context.drawRect(bounds, const Paint(Color(0xFF808080)));
  }

  @override
  void onMounted() {
    addHandler(UIElement.pointerDown, (sender, args) => clicks++);
  }
}

/// The window with the content that counts the presses.
Future<(Window, _Counter)> _windowWithContent() async {
  final counter = _Counter(const Size(300, 200));
  final window = Window(width: 300, height: 200, content: counter);
  await window.show();
  window.updateLayout();
  return (window, counter);
}

void main() {
  group('Dialog', () {
    test('the dialog stands in the middle of the window', () async {
      final (window, _) = await _windowWithContent();
      final dialog = MessageBox(
        title: 'Save the file?',
        message: 'The file is not saved yet.',
      );

      window.showDialog(dialog);
      window.updateLayout();

      expect(dialog.isOpen, isTrue);
      expect(window.dialogLayer.isOpen, isTrue);
      expect(dialog.bounds.left + dialog.bounds.width / 2, closeTo(150, 0.001));
      expect(dialog.bounds.top + dialog.bounds.height / 2, closeTo(100, 0.001));
    });

    test(
      'the click outside of the dialog does not reach the content',
      () async {
        final (window, counter) = await _windowWithContent();
        final dialog = MessageBox(title: 'Save the file?');

        window.showDialog(dialog);
        window.updateLayout();

        window.dispatchPointerDown(const Point(10, 10));

        expect(counter.clicks, 0);
        expect(dialog.isOpen, isTrue);
      },
    );

    test('the click on the button of the dialog closes it', () async {
      final (window, _) = await _windowWithContent();
      final dialog = MessageBox(
        title: 'Save the file?',
        buttons: const [DialogResult.ok, DialogResult.cancel],
      );
      final answer = window.showDialog(dialog);
      window.updateLayout();

      // The way out of the dialog stands apart from the answers.
      final button = dialog.leadingButtons.single;
      final point = Point(
        button.bounds.left + button.bounds.width / 2,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(await answer, DialogResult.cancel);
      expect(dialog.isOpen, isFalse);
    });

    test('the escape key closes the dialog without an answer', () async {
      final (window, _) = await _windowWithContent();
      final dialog = MessageBox(title: 'Save the file?');
      final answer = window.showDialog(dialog);

      window.dispatchKeyDown('escape');

      expect(await answer, DialogResult.close);
      expect(dialog.result, DialogResult.close);
      expect(dialog.isOpen, isFalse);
    });

    test('the dialog takes the focus and gives it back', () async {
      final (window, _) = await _windowWithContent();
      final button = Button(content: Label(text: 'Base'));
      final content = StackPanel(children: [button]);
      window.content = content;
      window.updateLayout();
      button.focus();
      expect(window.focusedElement, same(button));

      final dialog = MessageBox(title: 'Save the file?');
      window.showDialog(dialog);

      expect(window.focusedElement, same(dialog));

      dialog.close(DialogResult.ok);

      expect(window.focusedElement, same(button));
    });

    test('the dialog is drawn over the dimmed content', () async {
      final (window, _) = await _windowWithContent();
      final dialog = MessageBox(title: 'Save the file?');
      window.showDialog(dialog);
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final rectangles = renderer.commands
          .whereType<DrawRectCommand>()
          .map((command) => command.rect)
          .toList();
      expect(rectangles, contains(const Rect.fromLTWH(0, 0, 300, 200)));
    });

    test('the message box holds the buttons of the answers', () async {
      final dialog = MessageBox(
        title: 'Save the file?',
        message: 'The file is not saved yet.',
        buttons: const [DialogResult.yes, DialogResult.no],
      );

      expect(dialog.buttons.length, 2);
      expect(dialog.message, 'The file is not saved yet.');
      expect(dialog.title, 'Save the file?');
    });

    test('the answers of the question stand in one row', () async {
      final (window, _) = await _windowWithContent();
      final dialog = MessageBox(
        title: 'Save the file?',
        message: 'The file is not saved yet.',
        buttons: const [DialogResult.yes, DialogResult.no, DialogResult.cancel],
      );
      window.showDialog(dialog);
      window.updateLayout();

      // The way out of the dialog stands at the start of the row, and the
      // answers of the question stand at its end.
      expect(dialog.leadingButtons.length, 1);
      expect(dialog.buttons.length, 2);
      final wayOut = dialog.leadingButtons.single;
      final answer = dialog.buttons.first;
      expect(wayOut.bounds.right, lessThan(answer.bounds.left));
      // The room between the groups of the buttons is bigger than the room
      // between the buttons of one group.
      final gap = answer.bounds.left - wayOut.bounds.right;
      expect(gap, greaterThan(dialog.groupGap - dialog.groupGap / 2));
    });

    test(
      'the affirmative answer is the default button of the dialog',
      () async {
        final (window, _) = await _windowWithContent();
        final dialog = MessageBox(
          title: 'Save the file?',
          buttons: const [
            DialogResult.yes,
            DialogResult.no,
            DialogResult.cancel,
          ],
        );
        window.showDialog(dialog);
        window.updateLayout();

        // The answer that saves stands at the very end of the row and is the
        // default button, so the Return key of the keyboard takes it.
        final last = dialog.buttons.last;
        expect(last.isDefault, isTrue);
        expect(
          last.bounds.right,
          greaterThan(dialog.buttons.first.bounds.right),
        );
        // The refusal that throws the work away is a destructive action.
        expect(
          dialog.buttons.first.hasCssClass(Button.destructiveCssClass),
          isTrue,
        );
      },
    );

    test('the title of the dialog stands out of the text of it', () async {
      final (window, _) = await _windowWithContent();
      final dialog = MessageBox(
        title: 'Notepad',
        message: 'Do you want to save the changes to Untitled?',
      );
      window.showDialog(dialog);
      window.updateLayout();

      final title = dialog.titleLabel;
      expect(title.fontSize, 16);
      expect(title.fontWeight, 600);
      expect(title.fontSize, greaterThan(dialog.messageLabel.fontSize));
      // The title stands over the text that it names, and the buttons of the
      // answer are a group of their own.
      final body = dialog.messageLabel;
      expect(body.bounds.top - title.bounds.bottom, dialog.titleGap);
      final buttons = dialog.buttons.first;
      expect(buttons.bounds.top - body.bounds.bottom, dialog.actionsGap);
    });

    test('the veil over the window is the black at a quarter', () async {
      final (window, _) = await _windowWithContent();
      final dialog = MessageBox(title: 'Save the file?');
      window.showDialog(dialog);
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final veil = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.rect.width == 300)
          .map((command) => command.paint.color)
          .toList();
      expect(veil, contains(const Color(0x40000000)));
    });

    test('the buttons of the window stay alive under the dialog', () async {
      final bar = HeaderBar();
      final window = Window(width: 300, height: 200, content: bar);
      await window.show();
      window.updateLayout();
      final dialog = MessageBox(title: 'Save the file?');
      window.showDialog(dialog);
      window.updateLayout();

      // The button that closes the window stands at the right edge of the bar.
      final width = bar.controlsButtonWidth;
      final point = Point(bar.bounds.right - width / 2, bar.bounds.top + 10);
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(window.isOpen, isFalse);
    });

    test('the dialog follows the theme of the window', () async {
      final (window, _) = await _windowWithContent();
      window.theme = blueprintTheme(isDark: false);
      final dialog = MessageBox(title: 'Save the file?');

      window.showDialog(dialog);
      window.updateLayout();

      expect(dialog.theme?.name, 'blueprint-light');
      expect(dialog.buttons.first.theme?.name, 'blueprint-light');
      expect(dialog.buttons.first.cornerRadius, 4);
    });

    test('the dialog follows the theme of the root of the content', () async {
      final counter = _Counter(const Size(300, 200));
      final window = Window(width: 300, height: 200, content: counter);
      await window.show();
      window.updateLayout();
      counter.theme = blueprintTheme(isDark: false);
      final dialog = MessageBox(title: 'Save the file?');

      window.showDialog(dialog);
      window.updateLayout();

      expect(dialog.theme?.name, 'blueprint-light');
      expect(dialog.buttons.first.cornerRadius, 4);

      // The theme of the content changes while the dialog is open.
      counter.theme = blueprintTheme(isDark: true);
      window.updateLayout();

      expect(dialog.theme?.name, 'blueprint-dark');
      expect(dialog.buttons.first.theme?.name, 'blueprint-dark');
    });

    test('the dialog without a window throws', () {
      final dialog = MessageBox(title: 'Save the file?');

      expect(() => dialog.show(), throwsStateError);
    });
  });

  group('StatusBar', () {
    test('the bar shows the message of it', () async {
      final bar = StatusBar(text: 'The file is saved');
      final window = Window(width: 300, height: 200, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().map(
        (command) => command.text,
      );
      expect(texts, contains('The file is saved'));
      expect(bar.text, 'The file is saved');
    });

    test('the messages of the bar stand in a stack', () async {
      final bar = StatusBar();

      bar.showMessage('The first message');
      bar.showMessage('The second message');

      expect(bar.text, 'The second message');

      bar.popMessage();

      expect(bar.text, 'The first message');

      bar.clearMessages();

      expect(bar.text, '');
    });

    test('the bar stands at the bottom of the window', () async {
      final bar = StatusBar(text: 'Ready');
      final window = Window(width: 300, height: 200, content: bar);
      await window.show();
      window.updateLayout();

      expect(bar.bounds.bottom, 200);
      expect(bar.bounds.height, lessThan(200));
    });
  });
}
