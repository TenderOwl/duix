import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('The command of the window', () {
    test('the hotkey of the window runs its command', () {
      var runs = 0;
      final window = Window(content: Label(text: 'text'));
      window.hotkeys.bind(
        Hotkey.parse('Ctrl+S'),
        CallbackCommand(onExecute: () => runs++),
      );

      window.dispatchKeyDown('s', controlPressed: true);

      expect(runs, 1);
    });

    test('the field of the window takes the press before the hotkey', () {
      var runs = 0;
      final field = TextBox();
      final window = Window(content: field);
      window.hotkeys.bind(
        Hotkey.parse('Ctrl+A'),
        CallbackCommand(onExecute: () => runs++),
      );
      field.focus();

      window.dispatchKeyDown('a', controlPressed: true);

      expect(runs, 0);
    });

    test('the command that cannot run takes nothing', () {
      var runs = 0;
      final window = Window(content: Label(text: 'text'));
      window.hotkeys.bind(
        Hotkey.parse('Ctrl+S'),
        CallbackCommand(canExecute: () => false, onExecute: () => runs++),
      );

      window.dispatchKeyDown('s', controlPressed: true);

      expect(runs, 0);
    });

    test('the hotkey of the window is the one of the Command key as well', () {
      var runs = 0;
      final window = Window(content: Label(text: 'text'));
      window.hotkeys.bind(
        Hotkey.parse('Ctrl+S'),
        CallbackCommand(onExecute: () => runs++),
      );

      window.dispatchKeyDown('s', metaPressed: true);

      expect(runs, 1);
    });
  });

  group('The command of the button', () {
    test('the button runs the command', () {
      var runs = 0;
      final button = Button(command: CallbackCommand(onExecute: () => runs++));
      Window(content: button);

      button.activate();

      expect(runs, 1);
    });

    test('the button of a command that cannot run is disabled', () {
      final button = Button(
        command: CallbackCommand(canExecute: () => false, onExecute: () {}),
      );
      Window(content: button);

      expect(button.isEnabled, isFalse);
    });

    test('the button follows the state of its command', () {
      var canRun = false;
      final command = CallbackCommand(
        canExecute: () => canRun,
        onExecute: () {},
      );
      final button = Button(command: command);
      Window(content: button);

      expect(button.isEnabled, isFalse);

      canRun = true;
      command.notifyChanged();

      expect(button.isEnabled, isTrue);
    });

    test('the command is the action of the button', () {
      var runs = 0;
      var clicks = 0;
      final button = Button(
        onClick: () => clicks++,
        command: CallbackCommand(onExecute: () => runs++),
      );
      Window(content: button);

      button.activate();

      expect(runs, 1);
      expect(clicks, 0);
    });

    test('the press of the pointer runs the command of the button', () {
      var runs = 0;
      final button = Button(
        content: Label(text: 'Save'),
        command: CallbackCommand(onExecute: () => runs++),
      );
      final window = Window(width: 200, height: 200, content: button);
      window.updateLayout();

      window.dispatchPointerDown(const Point(10, 10));
      window.dispatchPointerUp(const Point(10, 10));

      expect(runs, 1);
    });
  });

  group('The command of the menu item', () {
    test('the item runs the command', () {
      var runs = 0;
      final item = MenuItem(
        text: 'Save',
        command: CallbackCommand(onExecute: () => runs++),
      );

      item.activate();

      expect(runs, 1);
    });

    test('the item of a command that cannot run is disabled', () {
      final item = MenuItem(
        text: 'Save',
        command: CallbackCommand(canExecute: () => false, onExecute: () {}),
      );

      expect(item.isEnabled, isFalse);
      item.activate();
    });

    test('the item shows the hotkey of its command', () async {
      final command = CallbackCommand(onExecute: () {});
      final item = MenuItem(text: 'Save', command: command);
      final window = Window(content: Menu(items: [item]));
      await window.show();

      window.hotkeys.bind(Hotkey.parse('Ctrl+S'), command);

      expect(item.hotkey, 'Ctrl+S');
    });

    test('the text of the hotkey that the program wrote stays', () async {
      final command = CallbackCommand(onExecute: () {});
      final item = MenuItem(text: 'Save', hotkey: 'F5', command: command);
      final window = Window(content: Menu(items: [item]));
      await window.show();

      window.hotkeys.bind(Hotkey.parse('Ctrl+S'), command);

      expect(item.hotkey, 'F5');
    });
  });

  test('the button, the item and the hotkey run one command', () {
    var runs = 0;
    final command = CallbackCommand(onExecute: () => runs++);
    final button = Button(command: command);
    final item = MenuItem(text: 'Save', command: command);
    final window = Window(content: StackPanel(children: [button, item]));
    window.hotkeys.bind(Hotkey.parse('Ctrl+S'), command);

    button.activate();
    item.activate();
    window.dispatchKeyDown('s', controlPressed: true);

    expect(runs, 3);
  });
}
