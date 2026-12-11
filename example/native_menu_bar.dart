import 'package:duix/dui.dart';
import 'package:duix/native.dart';

/// A window with the menu bar of the program.
///
/// The bar holds the menus of the program. The commands of the rows live in
/// the registry of the hotkeys of the application, so every window of the
/// program runs them, and the rows show the hotkeys that run them.
///
/// The title of the menu can hold a hotkey of its own: `Alt+F` opens the menu
/// of the title "Файл".
Future<void> main(List<String> args) async {
  final host = await SdlSkiaHost.initialize(
    diagnosticsEnabled: args.contains('--diagnostics'),
  );

  final status = ObservableValue<String>('Готово');

  // The commands of the program. They live in the registry of the hotkeys of
  // the application, so every window of the program runs them.
  final open = CallbackCommand(
    name: 'open',
    onExecute: () => status.value = 'Файл открыт',
  );
  final save = CallbackCommand(
    name: 'save',
    onExecute: () => status.value = 'Файл сохранён',
  );
  final copy = CallbackCommand(
    name: 'copy',
    onExecute: () => status.value = 'Скопировано',
  );

  final file = MenuBarItem(
    text: 'Файл',
    hotkey: Hotkey.parse('Alt+F'),
    menu: Menu(
      items: [
        MenuItem(text: 'Открыть', command: open),
        MenuItem(text: 'Сохранить', command: save),
        MenuItem(isSeparator: true),
        MenuItem(text: 'Выход')..isEnabled = false,
      ],
    ),
  );
  final edit = MenuBarItem(
    text: 'Правка',
    menu: Menu(
      items: [MenuItem(text: 'Копировать', command: copy)],
    ),
  );

  final bar = MenuBar(items: [file, edit]);

  final panel = StackPanel(
    spacing: 12,
    padding: const EdgeInsets.all(16),
    children: [
      Label(text: 'Дуй', fontSize: 20),
      Label()..bind(Label.textProperty, status.map((v) => v).asBinding()),
      Label(
        text: 'Ctrl+O открывает, Ctrl+S сохраняет, Alt+F открывает меню.',
        fontSize: 13,
      ),
    ],
  );

  final window = Window(
    title: 'DUI — меню программы',
    width: 640,
    height: 480,
    content: StackPanel(children: [bar, panel]),
  );

  final application = Application(host: host);

  // The hotkeys of the program work in every window of it, so the commands of
  // the menus are bound once, in the registry of the application.
  application.hotkeys.bind(Hotkey.parse('Ctrl+O'), open);
  application.hotkeys.bind(Hotkey.parse('Ctrl+S'), save);

  try {
    if (args.contains('--smoke')) {
      await host.showWindow(window);
      application.attach(window);
      window.updateLayout();

      // The press on the title opens its menu under the title.
      final title = Point(
        file.bounds.left + file.bounds.width / 2,
        file.bounds.top + 4,
      );
      window.dispatchPointerDown(title);
      window.updateLayout();
      if (!file.isOpen) {
        throw StateError('The press on the title did not open its menu.');
      }

      // The row of the menu shows the hotkey of the program that runs it.
      final rows = file.menu.items.toList();
      if (rows[0].hotkey != 'Ctrl+O' || rows[1].hotkey != 'Ctrl+S') {
        throw StateError('The row of the menu did not show its hotkey.');
      }

      // The press on the title of the open menu closes it.
      window.dispatchPointerDown(title);
      if (file.isOpen) {
        throw StateError('The menu of the title stayed open.');
      }

      // The hotkey of the program runs the command in the window.
      window.dispatchKeyDown('o', controlPressed: true);
      if (status.value != 'Файл открыт') {
        throw StateError('The hotkey of the program did not run the command.');
      }

      // The hotkey of the title opens its menu.
      window.dispatchKeyDown('f', altPressed: true);
      if (!file.isOpen) {
        throw StateError('The hotkey of the title did not open its menu.');
      }

      // The row of the menu runs the same command.
      window.dispatchKeyDown('escape');
      window.dispatchPointerDown(title);
      window.updateLayout();
      rows[1].activate();
      if (status.value != 'Файл сохранён') {
        throw StateError('The row of the menu did not run the command.');
      }

      for (var frame = 0; frame < 3 && host.isOpen(window); frame++) {
        host.pumpEvents();
        host.presentWindow(window);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      print('Native menu bar smoke passed: 3 frames rendered.');
    } else {
      await application.run(window);
    }
  } finally {
    host.dispose();
  }
}
