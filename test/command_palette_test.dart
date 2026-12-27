import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// A palette with three commands in it.
CommandPalette _palette({void Function(CommandPaletteItem item)? onRun}) {
  final palette = CommandPalette(
    items: [
      CommandPaletteItem(
        title: 'Save the document',
        category: 'File',
        hotkey: Hotkey.parse('Ctrl+S'),
        command: CallbackCommand(name: 'save', onExecute: () {}),
      ),
      CommandPaletteItem(
        title: 'Open the document',
        category: 'File',
        hotkey: Hotkey.parse('Ctrl+O'),
      ),
      CommandPaletteItem(title: 'Change the theme', category: 'View'),
    ],
  );
  palette.onCommandRun = onRun;
  return palette;
}

void main() {
  group('the palette of the commands', () {
    test('keeps the commands that match the query', () async {
      final palette = _palette();
      final window = Window(width: 900, height: 600, content: palette)
        ..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();

      expect(palette.matches.length, 3);

      palette.query = 'open';
      expect(palette.matches.length, 1);
      expect(palette.matches.single.title, 'Open the document');

      // The letters of the name may stand in any order.
      palette.query = 'chtheme';
      expect(palette.matches.single.title, 'Change the theme');

      // The group of the command is a part of the name of the match.
      palette.query = 'view';
      expect(palette.matches.single.title, 'Change the theme');
    });

    test('opens over the content and takes it away', () async {
      final palette = _palette();
      final window = Window(width: 900, height: 600, content: palette)
        ..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();

      expect(palette.isOpen, isFalse);
      // The palette that is closed stands back and takes no clicks.
      expect(palette.isVisible, isFalse);

      palette.open();
      window.updateLayout();

      expect(palette.isOpen, isTrue);
      expect(palette.bounds.width, 900);

      palette.close();
      expect(palette.isOpen, isFalse);
    });

    test('the arrows walk through the commands', () async {
      final palette = _palette();
      final window = Window(width: 900, height: 600, content: palette)
        ..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();
      palette.open();
      window.updateLayout();

      // The first command stands out when the palette opens.
      expect(palette.highlighted?.title, 'Save the document');

      window.dispatchKeyDown('down');
      expect(palette.highlighted?.title, 'Open the document');

      window.dispatchKeyDown('down');
      expect(palette.highlighted?.title, 'Change the theme');

      // The walk goes around: the last command leads to the first one.
      window.dispatchKeyDown('down');
      expect(palette.highlighted?.title, 'Save the document');

      window.dispatchKeyDown('up');
      expect(palette.highlighted?.title, 'Change the theme');
    });

    test('the enter key runs the command that stands out', () async {
      var ran = 0;
      final palette = _palette(onRun: (item) => ran++);
      final window = Window(width: 900, height: 600, content: palette)
        ..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();
      palette.open();
      window.updateLayout();

      window.dispatchKeyDown('down');
      window.dispatchKeyDown('enter');

      expect(ran, 1);
      // The palette takes the commands of the program and goes away.
      expect(palette.isOpen, isFalse);
    });

    test('the escape key takes the palette away', () async {
      final palette = _palette();
      final window = Window(width: 900, height: 600, content: palette)
        ..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();
      palette.open();
      window.updateLayout();

      window.dispatchKeyDown('escape');

      expect(palette.isOpen, isFalse);
    });

    test('the theme paints the veil and the row that stands out', () async {
      final palette = _palette();
      final window = Window(width: 900, height: 600, content: palette)
        ..theme = tactileDarkTheme;
      await window.show();
      window.updateLayout();

      expect(palette.scrimColor, const Color(0x73000000));
      expect(
        palette.highlightColor.resolve(const WidgetState()),
        const Color(0x3D589CF0),
      );
    });
  });
}
