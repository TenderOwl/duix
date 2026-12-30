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
///
/// The window is wide and high enough for a dialog to stand in the middle of
/// it: a smaller window holds a sheet at its bottom.
Future<(Window, _Counter)> _windowWithContent({
  double width = 800,
  double height = 600,
}) async {
  final counter = _Counter(const Size(300, 200));
  final window = Window(width: width, height: height, content: counter);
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
      expect(dialog.resolvedPresentation, DialogPresentation.dialog);
      expect(dialog.bounds.left + dialog.bounds.width / 2, closeTo(400, 0.001));
      expect(dialog.bounds.top + dialog.bounds.height / 2, closeTo(300, 0.001));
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
      expect(rectangles, contains(const Rect.fromLTWH(0, 0, 800, 600)));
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
          .where((command) => command.rect.width == 800)
          .map((command) => command.paint.color)
          .toList();
      expect(veil, contains(const Color(0x40000000)));
    });

    test('the buttons of the window stay alive under the dialog', () async {
      final bar = HeaderBar();
      final window = Window(width: 800, height: 600, content: bar);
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

    test('a narrow window holds a sheet at the bottom', () async {
      final (window, _) = await _windowWithContent(width: 340, height: 600);
      final dialog = MessageBox(
        title: 'Save the file?',
        message: 'The file is not saved yet.',
      );

      window.showDialog(dialog);
      window.updateLayout();

      // The window is too narrow for the dialog, so the dialog becomes a sheet
      // at the bottom of the window and takes the whole width of it.
      expect(dialog.resolvedPresentation, DialogPresentation.bottomSheet);
      expect(dialog.bounds.left, 0);
      expect(dialog.bounds.width, 340);
      expect(dialog.bounds.bottom, 600);
    });

    test('a low window holds a sheet at the bottom', () async {
      final (window, _) = await _windowWithContent(width: 800, height: 150);
      final dialog = MessageBox(
        title: 'Save the file?',
        message: 'The file is not saved yet.',
      );

      window.showDialog(dialog);
      window.updateLayout();

      // The window is too low for the dialog, so the dialog becomes a sheet at
      // the bottom of it.
      expect(dialog.resolvedPresentation, DialogPresentation.bottomSheet);
      expect(dialog.bounds.bottom, 150);
    });

    test('the buttons of a narrow sheet stand in a stack', () async {
      final (window, _) = await _windowWithContent(width: 340, height: 600);
      final dialog = MessageBox(
        title: 'Save the file?',
        buttons: const [DialogResult.yes, DialogResult.no, DialogResult.cancel],
      );

      window.showDialog(dialog);
      window.updateLayout();

      // The sheet is narrow, so its buttons stand one under another and every
      // one of them takes the whole width of the sheet.
      final buttons = [...dialog.leadingButtons, ...dialog.buttons];
      expect(buttons.length, 3);
      for (final button in buttons) {
        expect(button.bounds.width, 340 - dialog.padding.horizontal);
      }
      for (var index = 1; index < buttons.length; index++) {
        expect(
          buttons[index].bounds.top,
          greaterThan(buttons[index - 1].bounds.bottom),
        );
      }
    });

    test('the buttons of a wide sheet stand in a row', () async {
      final (window, _) = await _windowWithContent(width: 800, height: 150);
      final dialog = MessageBox(
        title: 'Save the file?',
        buttons: const [DialogResult.yes, DialogResult.no, DialogResult.cancel],
      );

      window.showDialog(dialog);
      window.updateLayout();

      expect(dialog.resolvedPresentation, DialogPresentation.bottomSheet);
      final buttons = [...dialog.leadingButtons, ...dialog.buttons];
      // The buttons stand in one row, so they share the same upper edge.
      for (final button in buttons) {
        expect(button.bounds.top, buttons.first.bounds.top);
      }
    });

    test('a program may name the shape of the dialog', () async {
      final (window, _) = await _windowWithContent(width: 800, height: 600);
      final dialog = MessageBox(title: 'Save the file?')
        ..presentation = DialogPresentation.bottomSheet;

      window.showDialog(dialog);
      window.updateLayout();

      // The window has room for the dialog, but the program asked for a sheet.
      expect(dialog.presentation, DialogPresentation.bottomSheet);
      expect(dialog.resolvedPresentation, DialogPresentation.bottomSheet);
      expect(dialog.bounds.bottom, 600);
    });

    test('the dialog follows the window when it changes its size', () async {
      final (window, _) = await _windowWithContent(width: 800, height: 600);
      final dialog = MessageBox(
        title: 'Save the file?',
        message: 'The file is not saved yet.',
      );

      window.showDialog(dialog);
      window.updateLayout();

      // The window has room for the card of the dialog.
      expect(dialog.resolvedPresentation, DialogPresentation.dialog);

      // The window becomes too narrow for the card, so the dialog becomes a
      // sheet at the bottom of it.
      window.resize(320, 600);
      window.updateLayout();
      expect(dialog.resolvedPresentation, DialogPresentation.bottomSheet);
      expect(dialog.bounds.width, 320);
      expect(dialog.bounds.bottom, 600);

      // The window grows again, so the dialog becomes a card in the middle of
      // it.
      window.resize(800, 600);
      window.updateLayout();
      expect(dialog.resolvedPresentation, DialogPresentation.dialog);
      expect(dialog.bounds.left + dialog.bounds.width / 2, closeTo(400, 0.001));
    });

    test('the dialog follows the height of the window', () async {
      final (window, _) = await _windowWithContent(width: 800, height: 600);
      final dialog = MessageBox(
        title: 'Save the file?',
        message: 'The file is not saved yet.',
      );

      window.showDialog(dialog);
      window.updateLayout();

      expect(dialog.resolvedPresentation, DialogPresentation.dialog);

      // The window becomes too low for the card, so the dialog becomes a sheet
      // at the bottom of it.
      window.resize(800, 150);
      window.updateLayout();
      expect(dialog.resolvedPresentation, DialogPresentation.bottomSheet);
      expect(dialog.bounds.bottom, 150);

      // The window grows again, so the dialog becomes a card in the middle of
      // it.
      window.resize(800, 600);
      window.updateLayout();
      expect(dialog.resolvedPresentation, DialogPresentation.dialog);
    });

    test(
      'the shape of the dialog does not change from one measure to another',
      () async {
        final (window, _) = await _windowWithContent(width: 800, height: 600);
        final dialog = MessageBox(
          title: 'Save the file?',
          message:
              'A long question that takes more room in a card than in a '
              'sheet, so the two shapes have different heights.',
        );

        window.showDialog(dialog);
        window.updateLayout();

        // The window is low enough for the sheet and not for the card, and the
        // decision does not change from one measure to the next: the size of
        // the card does not depend on the shape the dialog has right now.
        window.resize(800, 260);
        window.updateLayout();
        final shape = dialog.resolvedPresentation;
        window.updateLayout();
        expect(dialog.resolvedPresentation, shape);
        window.updateLayout();
        expect(dialog.resolvedPresentation, shape);
      },
    );

    test('the handle of a sheet takes the sheet for a drag', () async {
      final (window, _) = await _windowWithContent(width: 340, height: 600);
      final dialog = MessageBox(title: 'Save the file?');

      window.showDialog(dialog);
      window.updateLayout();

      final handle = dialog.handleRect;
      final start = Point(
        handle.left + handle.width / 2,
        handle.top + handle.height / 2,
      );
      window.dispatchPointerDown(start);
      window.dispatchPointerMove(Point(start.x, start.y + 40));

      // The sheet follows the hand of the user.
      expect(dialog.isSheetDragging, isTrue);
      expect(dialog.sheetDragOffset, closeTo(40, 0.001));

      window.dispatchPointerUp(Point(start.x, start.y + 40));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });

    test('a sheet that has not travelled far comes back', () async {
      final (window, _) = await _windowWithContent(width: 340, height: 600);
      final dialog = MessageBox(title: 'Save the file?');

      window.showDialog(dialog);
      window.updateLayout();

      final handle = dialog.handleRect;
      final start = Point(
        handle.left + handle.width / 2,
        handle.top + handle.height / 2,
      );
      window.dispatchPointerDown(start);
      window.dispatchPointerMove(Point(start.x, start.y + 30));
      window.dispatchPointerUp(Point(start.x, start.y + 30));

      // The sheet has not travelled far enough to go away, so it comes back
      // to its place.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(dialog.sheetDragOffset, closeTo(0, 0.001));
      expect(dialog.isOpen, isTrue);
    });

    test('a sheet that has travelled far goes away', () async {
      final (window, _) = await _windowWithContent(width: 340, height: 600);
      final dialog = MessageBox(title: 'Save the file?');

      window.showDialog(dialog);
      window.updateLayout();

      final handle = dialog.handleRect;
      final start = Point(
        handle.left + handle.width / 2,
        handle.top + handle.height / 2,
      );
      window.dispatchPointerDown(start);
      window.dispatchPointerMove(Point(start.x, start.y + 140));
      window.dispatchPointerUp(Point(start.x, start.y + 140));

      // The sheet has travelled far enough, so it goes out of the window and
      // the dialog closes without an answer.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(dialog.isOpen, isFalse);
      expect(dialog.result, DialogResult.close);
    });

    test('the sheet is drawn lower while it is dragged', () async {
      final (window, _) = await _windowWithContent(width: 340, height: 600);
      final dialog = MessageBox(title: 'Save the file?');

      window.showDialog(dialog);
      window.updateLayout();

      final before = RecordingDrawingContext();
      window.renderFrame(before);
      final paths = before.commands.whereType<DrawPathCommand>().toList();
      expect(paths, isNotEmpty);

      final handle = dialog.handleRect;
      final start = Point(
        handle.left + handle.width / 2,
        handle.top + handle.height / 2,
      );
      window.dispatchPointerDown(start);
      window.dispatchPointerMove(Point(start.x, start.y + 40));

      final after = RecordingDrawingContext();
      window.renderFrame(after);
      final dragged = after.commands.whereType<DrawPathCommand>().toList();
      expect(dragged, isNotEmpty);

      // The sheet is drawn lower, by the way the hand of the user has
      // travelled.
      expect(
        dragged.last.path.bounds!.top,
        closeTo(paths.last.path.bounds!.top + 40, 0.001),
      );
      expect(
        dragged.last.path.bounds!.bottom,
        closeTo(paths.last.path.bounds!.bottom + 40, 0.001),
      );

      window.dispatchPointerUp(Point(start.x, start.y + 40));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });

    test('a press on a button of a sheet does not drag the sheet', () async {
      final (window, _) = await _windowWithContent(width: 340, height: 600);
      final dialog = MessageBox(title: 'Save the file?');

      window.showDialog(dialog);
      window.updateLayout();

      final button = dialog.buttons.first;
      final press = Point(
        button.bounds.left + button.bounds.width / 2,
        button.bounds.top + button.bounds.height / 2,
      );
      window.dispatchPointerDown(press);
      window.dispatchPointerMove(Point(press.x, press.y + 60));

      // The press belongs to the button, and not to the sheet.
      expect(dialog.isSheetDragging, isFalse);
      expect(dialog.sheetDragOffset, 0);

      window.dispatchPointerUp(press);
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
