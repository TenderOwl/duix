import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A window where the button, the row of the menu and the hotkey run one
/// command.
///
/// The window holds a counter and two commands: one of them adds to the
/// counter, the other one takes the counter back to zero. The button, the row
/// of the menu and the hotkey of the window run the same command, so the
/// program has one action instead of three.
///
/// The commands tell whether they can run: the button of the command that
/// cannot run is disabled, and the row of the menu is grey.
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final counter = ObservableValue<int>(0);
  final status = ObservableValue<String>('Счётчик: 0');

  // The command adds to the counter while the counter is below the limit.
  final add = CallbackCommand(
    name: 'add',
    canExecute: () => counter.value < 3,
    onExecute: () {
      counter.value++;
      status.value = 'Счётчик: ${counter.value}';
    },
  );

  // The command takes the counter back to zero.
  final clear = CallbackCommand(
    name: 'clear',
    canExecute: () => counter.value > 0,
    onExecute: () {
      counter.value = 0;
      status.value = 'Счётчик: 0';
    },
  );

  final menu = Menu(
    items: [
      MenuItem(text: 'Счётчик +1', command: add),
      MenuItem(text: 'Сбросить счётчик', command: clear),
    ],
  );

  final panel = StackPanel(
    spacing: 12,
    padding: const EdgeInsets.all(16),
    children: [
      Label(text: 'Дуй', fontSize: 20),
      Label()..bind(Label.textProperty, status.map((v) => v).asBinding()),
      Button(
        content: Label(text: 'Счётчик +1'),
        command: add,
      ),
      Button(
        content: Label(text: 'Сбросить счётчик'),
        command: clear,
      ),
      menu,
    ],
  );

  final window = Window(
    title: 'DUI — команды и горячие клавиши',
    width: 640,
    height: 480,
    content: panel,
  );

  // The hotkeys of the window run the same commands that the button and the
  // row of the menu run.
  window.hotkeys.bind(Hotkey.parse('Ctrl+N'), add);
  window.hotkeys.bind(Hotkey.parse('Ctrl+R'), clear);

  final application = Application(host: host);
  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      window.updateLayout();

      // The row of the menu shows the hotkey that runs its command.
      final items = menu.items.toList();
      if (items[0].hotkey != 'Ctrl+N' || items[1].hotkey != 'Ctrl+R') {
        throw StateError('The row of the menu did not show its hotkey.');
      }

      // The button of the command that cannot run is disabled.
      final addButton = panel.children[2] as Button;
      if (!addButton.isEnabled) {
        throw StateError('The button of the command was disabled too early.');
      }

      // The hotkey of the window runs the command.
      window.dispatchKeyDown('n', controlPressed: true);
      if (counter.value != 1) {
        throw StateError('The hotkey did not run the command.');
      }

      // The button runs the same command.
      addButton.activate();
      if (counter.value != 2) {
        throw StateError('The button did not run the command.');
      }

      // The row of the menu runs it as well.
      items[0].activate();
      if (counter.value != 3) {
        throw StateError('The row of the menu did not run the command.');
      }

      // The command cannot run any more, so the button is disabled.
      if (addButton.isEnabled) {
        throw StateError('The button of the command stayed enabled.');
      }

      // The other command takes the counter back, and the button comes back
      // to life with it.
      final clearButton = panel.children[3] as Button;
      clearButton.activate();
      if (counter.value != 0) {
        throw StateError('The command did not take the counter back.');
      }
      if (!addButton.isEnabled) {
        throw StateError('The button did not come back to life.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native commands smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
  } finally {
    host.dispose();
  }
}
