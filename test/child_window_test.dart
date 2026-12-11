import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A host that only answers what the application asks of it.
final class _SilentHost implements NativeHost {
  final shown = <Window>[];

  @override
  Future<void> showWindow(Window window) async {
    shown.add(window);
    await window.show();
  }

  @override
  Future<void> closeWindow(Window window) async => window.close();

  @override
  Future<void> runWindow(Window window) async {}
}

/// The window of the program and the window that belongs to it.
Future<(Application, Window, Window)> _applicationWithChild() async {
  final host = _SilentHost();
  final application = Application(host: host);
  final main = Window(title: 'Main', width: 320, height: 240);
  final child = Window(title: 'Settings', width: 200, height: 160);
  await application.show(child, parent: main);
  return (application, main, child);
}

void main() {
  group('Application', () {
    test('the window of the program has no parent', () async {
      final (application, main, _) = await _applicationWithChild();

      expect(main.parent, isNull);
      expect(main.isChild, isFalse);
      expect(application.windows, isNot(contains(main)));
    });

    test('the child window knows its parent', () async {
      final (_, main, child) = await _applicationWithChild();

      expect(child.parent, same(main));
      expect(child.isChild, isTrue);
    });

    test('the child window is modal when it says so', () async {
      final (_, _, child) = await _applicationWithChild();

      expect(child.isModal, isFalse);

      child.isModal = true;

      expect(child.isModal, isTrue);
    });

    test('the application shows the window with the theme of it', () async {
      final host = _SilentHost();
      final application = Application(host: host, theme: blueprintTheme());
      final window = Window(width: 200, height: 120);

      await application.show(window);

      expect(window.theme, isNotNull);
      expect(host.shown, contains(window));
      expect(application.windows, contains(window));
    });

    test('the window of the application keeps its own theme', () async {
      final host = _SilentHost();
      final application = Application(host: host, theme: blueprintTheme());
      final window = Window(width: 200, height: 120)..theme = aquaLightTheme;

      await application.show(window);

      expect(window.theme, same(aquaLightTheme));
    });

    test('the closed window leaves the list of the windows', () async {
      final (application, _, child) = await _applicationWithChild();
      expect(application.windows, contains(child));

      child.close();

      expect(application.windows, isNot(contains(child)));
    });
  });
}
