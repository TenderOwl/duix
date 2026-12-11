import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A window where the change of the text can be taken back and returned.
///
/// The field of text keeps the stack of the changes, and the commands of the
/// window take the change back and return it. The menu, the buttons and the
/// keys of the keyboard run the same commands, so the program has one action
/// instead of three.
///
/// The stack tells about its changes, so the commands know whether they can
/// run, and the button of a command that cannot run is grey.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final area = TextArea(
    text: 'Пишите здесь.\nCtrl+Z отменяет правку, Ctrl+Shift+Z возвращает.',
    fontSize: 15,
  );
  final state = Label(text: 'Отмена: нет, повтор: нет', fontSize: 13);

  // The commands take the change of the text back and return it.
  final undo = CallbackCommand(
    name: 'undo',
    canExecute: () => area.canUndo,
    onExecute: () => area.undo(),
  );
  final redo = CallbackCommand(
    name: 'redo',
    canExecute: () => area.canRedo,
    onExecute: () => area.redo(),
  );

  // The stack tells about its changes, so the commands and the label follow it.
  area.undoStack.addListener(() {
    undo.notifyChanged();
    redo.notifyChanged();
    state.text =
        'Отмена: ${area.canUndo ? 'да' : 'нет'}, '
        'повтор: ${area.canRedo ? 'да' : 'нет'}';
  });

  final undoButton = Button(
    content: Label(text: 'Отменить'),
    command: undo,
  );
  final redoButton = Button(
    content: Label(text: 'Повторить'),
    command: redo,
  );

  final bar = MenuBar(
    items: [
      MenuBarItem(
        text: 'Правка',
        hotkey: Hotkey.parse('Alt+E'),
        menu: Menu(
          items: [
            MenuItem(text: 'Отменить', command: undo),
            MenuItem(text: 'Повторить', command: redo),
          ],
        ),
      ),
    ],
  );

  final panel = StackPanel(
    spacing: 12,
    padding: const EdgeInsets.all(16),
    children: [
      area,
      state,
      StackPanel(spacing: 8, children: [undoButton, redoButton]),
      Label(
        text: 'Ctrl+Z отменяет правку, Ctrl+Shift+Z возвращает её.',
        fontSize: 13,
      ),
    ],
  );

  final window = Window(
    title: 'DUI — стек отмены',
    width: 640,
    height: 480,
    content: StackPanel(children: [bar, panel]),
  );

  // The hotkeys of the window run the commands of the menu, and the rows of
  // the menu show them.
  window.hotkeys.bind(Hotkey.parse('Ctrl+Z'), undo);
  window.hotkeys.bind(Hotkey.parse('Ctrl+Shift+Z'), redo);

  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      // The press on the title opens its menu under the title.
      final title = bar.items.first;
      final press = Point(
        title.bounds.left + title.bounds.width / 2,
        title.bounds.top + 4,
      );
      window.dispatchPointerDown(press);
      window.updateLayout();
      if (!title.isOpen) {
        throw StateError('The press on the title did not open its menu.');
      }

      // The rows of the menu show the hotkeys that run the commands.
      final rows = title.menu.items.toList();
      if (rows[0].hotkey != 'Ctrl+Z' || rows[1].hotkey != 'Ctrl+Shift+Z') {
        throw StateError('The row of the menu did not show its hotkey.');
      }

      // The menu closes and the focus goes back to the field of text.
      window.dispatchKeyDown('escape');
      if (title.isOpen) {
        throw StateError('The menu of the title stayed open.');
      }

      // There is nothing to take back yet, so the button is disabled.
      if (undoButton.isEnabled || redoButton.isEnabled) {
        throw StateError('The button of the command was enabled too early.');
      }

      // The field of text keeps the change.
      area.focus();
      window.dispatchTextInput('!');
      if (!area.canUndo || !undoButton.isEnabled) {
        throw StateError('The field of text did not keep the change.');
      }

      // Ctrl+Z takes the change back.
      window.dispatchKeyDown('z', controlPressed: true);
      if (area.canUndo || !area.canRedo) {
        throw StateError('The undo did not take the change back.');
      }

      // Ctrl+Shift+Z returns the change.
      window.dispatchKeyDown('z', controlPressed: true, shiftPressed: true);
      if (!area.canUndo || area.canRedo) {
        throw StateError('The redo did not return the change.');
      }

      // The button of the command takes the change back as well.
      undoButton.activate();
      if (area.canUndo) {
        throw StateError('The button did not take the change back.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native undo stack smoke passed: 3 frames rendered.');
    } else {
      await host.runWindow(window);
    }
  } finally {
    host.dispose();
  }
}
