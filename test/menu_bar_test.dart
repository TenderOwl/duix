import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A host that only answers what the application asks of it.
final class _SilentHost implements NativeHost {
  @override
  Future<void> showWindow(Window window) async => window.show();

  @override
  Future<void> closeWindow(Window window) async => window.close();

  @override
  Future<void> runWindow(Window window) async {}
}

/// The bar with two menus and the window that holds it.
Future<(Window, MenuBar, MenuBarItem, MenuBarItem)> _barInWindow() async {
  final file = MenuBarItem(
    text: 'File',
    menu: Menu(
      items: [
        MenuItem(text: 'Open'),
        MenuItem(text: 'Save'),
      ],
    ),
  );
  final edit = MenuBarItem(
    text: 'Edit',
    menu: Menu(items: [MenuItem(text: 'Copy')]),
  );
  final bar = MenuBar(items: [file, edit]);
  final window = Window(
    width: 320,
    height: 240,
    content: StackPanel(
      children: [
        bar,
        Label(text: 'body'),
      ],
    ),
  );
  await window.show();
  window.updateLayout();
  return (window, bar, file, edit);
}

/// The point in the middle of the title.
Point _pointOf(MenuBarItem item) =>
    Point(item.bounds.left + item.bounds.width / 2, item.bounds.top + 4);

/// The bar that holds the title alone.
MenuBar _barWith(MenuBarItem item) => MenuBar(items: [item]);

void main() {
  group('MenuBar', () {
    test('the bar shows the titles of its menus', () async {
      final (window, _, file, edit) = await _barInWindow();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().map(
        (command) => command.text,
      );
      expect(texts, containsAll(['File', 'Edit']));
      expect(file.bounds.left, lessThan(edit.bounds.left));
    });

    test('the text of a title never leaves the title', () async {
      final file = MenuBarItem(
        text: 'Format',
        menu: Menu(items: []),
      );
      final box = _FixedBox(file, const Size(40, 26));
      final window = Window(width: 200, height: 100, content: box);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The title does not fit the room of it, so the text is cut with an
      // ellipsis in place of the part it lost, and it never runs over the
      // titles around it.
      final text = renderer.commands
          .whereType<DrawTextCommand>()
          .map((command) => command.text)
          .firstWhere((text) => text.contains('…'));
      expect(text.length, lessThan('Format'.length));
    });

    test('the bar cuts the titles that do not fit', () async {
      final file = MenuBarItem(text: 'File');
      final edit = MenuBarItem(text: 'Edit');
      final bar = MenuBar(items: [file, edit]);
      final window = Window(width: 90, height: 240, content: bar);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The bar has no room for both titles, so the last of them takes the
      // room that is left and its text is cut with an ellipsis.
      expect(edit.bounds.right, lessThanOrEqualTo(bar.bounds.right));
      final text = renderer.commands
          .whereType<DrawTextCommand>()
          .map((command) => command.text)
          .firstWhere((text) => text.contains('…'));
      expect(text.length, lessThan('Edit'.length));
    });

    test('a press on a title opens its menu under the title', () async {
      final (window, bar, file, _) = await _barInWindow();

      window.dispatchPointerDown(_pointOf(file));
      window.updateLayout();

      expect(file.isOpen, isTrue);
      expect(bar.openItem, same(file));
      expect(window.overlay.isOpen, isTrue);
      expect(window.overlay.content, same(file.menu));
      expect(file.menu.bounds.top, greaterThanOrEqualTo(file.bounds.bottom));
      expect(file.menu.bounds.left, file.bounds.left);
    });

    test('a press on the title of the open menu closes it', () async {
      final (window, bar, file, _) = await _barInWindow();
      window.dispatchPointerDown(_pointOf(file));

      window.dispatchPointerDown(_pointOf(file));

      expect(file.isOpen, isFalse);
      expect(bar.openItem, isNull);
      expect(window.overlay.isOpen, isFalse);
    });

    test(
      'a press on another title opens that menu and closes the first',
      () async {
        final (window, bar, file, edit) = await _barInWindow();
        window.dispatchPointerDown(_pointOf(file));

        window.dispatchPointerDown(_pointOf(edit));
        window.updateLayout();

        expect(file.isOpen, isFalse);
        expect(edit.isOpen, isTrue);
        expect(bar.openItem, same(edit));
        expect(window.overlay.content, same(edit.menu));
      },
    );

    test('an item of the menu runs its command', () async {
      var runs = 0;
      final command = CallbackCommand(onExecute: () => runs++);
      final item = MenuItem(text: 'Save', command: command);
      final file = MenuBarItem(
        text: 'File',
        menu: Menu(items: [item]),
      );
      final window = Window(width: 320, height: 240, content: _barWith(file));
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(_pointOf(file));
      window.updateLayout();
      final point = Point(item.bounds.left + 4, item.bounds.top + 4);
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(runs, 1);
      expect(file.isOpen, isFalse);
    });

    test('a click outside of the menu closes it', () async {
      final (window, _, file, _) = await _barInWindow();
      window.dispatchPointerDown(_pointOf(file));

      window.dispatchPointerDown(Point(300, 200));

      expect(file.isOpen, isFalse);
      expect(window.overlay.isOpen, isFalse);
    });

    test('the escape key closes the menu', () async {
      final (window, _, file, _) = await _barInWindow();
      window.dispatchPointerDown(_pointOf(file));

      window.dispatchKeyDown('escape');

      expect(file.isOpen, isFalse);
      expect(window.overlay.isOpen, isFalse);
    });

    test('the title that cannot be used does not open its menu', () async {
      final (window, _, file, _) = await _barInWindow();
      file.isEnabled = false;

      window.dispatchPointerDown(_pointOf(file));

      expect(file.isOpen, isFalse);
    });

    test('the plate of a title that stands out is a rounded plate', () async {
      final (window, header, item) = await _titleInStrip();
      item.openMenu();
      window.updateLayout();
      final renderer = RecordingDrawingContext();

      window.renderFrame(renderer);

      // The plate of the title is a rounded plate, and it keeps four pixels
      // away from the edges of the strip that holds the bar.
      final plate = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.color == const Color(0x2E3484E4))
          .toList();
      expect(plate, isNotEmpty);
      expect(plate.first.radiusX, 6);
      expect(plate.first.radiusY, 6);
      expect(plate.first.rect.top, closeTo(header.bounds.top + 4, 0.01));
      expect(plate.first.rect.bottom, closeTo(header.bounds.bottom - 4, 0.01));
      expect(plate.first.rect.left, closeTo(item.bounds.left, 0.01));
    });

    test('the menu of a title opens below the strip of the bar', () async {
      final (window, header, item) = await _titleInStrip();

      item.openMenu();
      window.updateLayout();

      // The menu opens four pixels below the strip, so it does not touch the
      // plate of the title.
      expect(item.menu.bounds.top, closeTo(header.bounds.bottom + 4, 0.01));
      expect(item.menu.bounds.left, closeTo(item.bounds.left, 0.01));
    });

    test(
      'a bar that stands in no strip opens its menu under its titles',
      () async {
        final (window, _, file, _) = await _barInWindow();

        window.dispatchPointerDown(_pointOf(file));
        window.updateLayout();

        // The bar stands in no title bar of a window, so the menu opens under
        // the title itself.
        expect(file.menu.bounds.top, closeTo(file.bounds.bottom, 0.01));
      },
    );

    test('the tree of the semantics knows the titles', () async {
      final (window, bar, file, _) = await _barInWindow();

      final tree = SemanticsTree.fromElement(bar);

      expect(tree.nodeFor(bar)!.role, SemanticsRole.group);
      expect(tree.nodeFor(file)!.role, SemanticsRole.menuItem);
      expect(tree.nodeFor(file)!.name, 'File');
      expect(window.overlay.isOpen, isFalse);
    });
  });

  group('The hotkey of the menu bar', () {
    test('the hotkey of the title opens its menu', () async {
      final file = MenuBarItem(
        text: 'File',
        menu: Menu(items: [MenuItem(text: 'Open')]),
        hotkey: Hotkey.parse('Alt+F'),
      );
      final window = Window(width: 320, height: 240, content: _barWith(file));
      await window.show();
      window.updateLayout();

      window.dispatchKeyDown('f', altPressed: true);

      expect(file.isOpen, isTrue);
      expect(window.overlay.content, same(file.menu));
    });

    test(
      'the title takes its hotkey off the window when it leaves it',
      () async {
        final file = MenuBarItem(
          text: 'File',
          menu: Menu(items: [MenuItem(text: 'Open')]),
          hotkey: Hotkey.parse('Alt+F'),
        );
        final bar = MenuBar(items: [file]);
        final window = Window(width: 320, height: 240, content: bar);
        await window.show();
        window.updateLayout();
        expect(window.hotkeys.commandFor(Hotkey.parse('Alt+F')), isNotNull);

        bar.remove(file);

        expect(window.hotkeys.commandFor(Hotkey.parse('Alt+F')), isNull);
      },
    );

    test(
      'the command of the window wins over the command of the program',
      () async {
        var windowRuns = 0;
        var programRuns = 0;
        final application = Application(host: _SilentHost());
        application.hotkeys.bind(
          Hotkey.parse('Ctrl+S'),
          CallbackCommand(onExecute: () => programRuns++),
        );
        final window = Window(content: Label(text: 'text'));
        window.hotkeys.bind(
          Hotkey.parse('Ctrl+S'),
          CallbackCommand(onExecute: () => windowRuns++),
        );
        application.attach(window);
        await window.show();

        window.dispatchKeyDown('s', controlPressed: true);

        expect(windowRuns, 1);
        expect(programRuns, 0);
      },
    );
  });

  group('The registry of the application', () {
    test('the hotkey of the program works in the window', () async {
      var runs = 0;
      final application = Application(host: _SilentHost());
      application.hotkeys.bind(
        Hotkey.parse('Ctrl+S'),
        CallbackCommand(onExecute: () => runs++),
      );
      final window = Window(content: Label(text: 'text'));
      application.attach(window);
      await window.show();

      window.dispatchKeyDown('s', controlPressed: true);

      expect(runs, 1);
    });

    test('the hotkey of the program works in every window of it', () async {
      var runs = 0;
      final application = Application(host: _SilentHost());
      application.hotkeys.bind(
        Hotkey.parse('Ctrl+S'),
        CallbackCommand(onExecute: () => runs++),
      );
      final first = Window(content: Label(text: 'first'));
      final second = Window(content: Label(text: 'second'));
      application.attach(first);
      application.attach(second);
      await first.show();
      await second.show();

      first.dispatchKeyDown('s', controlPressed: true);
      second.dispatchKeyDown('s', controlPressed: true);

      expect(runs, 2);
    });

    test('the item of the menu shows the hotkey of the program', () async {
      final command = CallbackCommand(onExecute: () {});
      final item = MenuItem(text: 'Save', command: command);
      final file = MenuBarItem(
        text: 'File',
        menu: Menu(items: [item]),
      );
      final window = Window(width: 320, height: 240, content: _barWith(file));
      final application = Application(host: _SilentHost());
      application.hotkeys.bind(Hotkey.parse('Ctrl+S'), command);
      application.attach(window);
      await window.show();
      window.updateLayout();

      window.dispatchPointerDown(_pointOf(file));

      expect(item.hotkey, 'Ctrl+S');
    });

    test('the item of the menu runs the command of the program', () async {
      var runs = 0;
      final command = CallbackCommand(onExecute: () => runs++);
      final item = MenuItem(text: 'Save', command: command);
      final file = MenuBarItem(
        text: 'File',
        menu: Menu(items: [item]),
      );
      final window = Window(width: 320, height: 240, content: _barWith(file));
      final application = Application(host: _SilentHost());
      application.hotkeys.bind(Hotkey.parse('Ctrl+S'), command);
      application.attach(window);
      await window.show();
      window.updateLayout();

      window.dispatchKeyDown('s', controlPressed: true);

      expect(runs, 1);
    });
  });
}

/// The title of a menu in the title bar of a window.
Future<(Window, HeaderBar, MenuBarItem)> _titleInStrip() async {
  final view = MenuBarItem(text: 'View');
  final header = HeaderBar(
    start: [
      MenuBar(items: [view]),
    ],
  );
  final window = Window(width: 320, height: 240, content: header)
    ..theme = tactileLightTheme;
  await window.show();
  window.updateLayout();
  return (window, header, view);
}

/// A control that holds its child in a box of its own.
final class _FixedBox extends Control {
  _FixedBox(this.child, this.size);

  final UIElement child;
  final Size size;

  @override
  Iterable<UIElement> get logicalChildren => [child];

  @override
  Size measureCore(Size availableSize) => size;

  @override
  void arrangeCore(Rect finalRect) {
    child.arrange(
      Rect.fromLTWH(finalRect.left, finalRect.top, size.width, size.height),
    );
  }

  @override
  void renderCore(DrawingContext context) {
    child.render(context);
  }
}
