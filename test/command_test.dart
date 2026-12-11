import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('Hotkey', () {
    test('the text of the hotkey names the key and the modifiers', () {
      final hotkey = Hotkey.parse('Ctrl+Shift+S');

      expect(hotkey.key, 's');
      expect(hotkey.primary, isTrue);
      expect(hotkey.shift, isTrue);
      expect(hotkey.alt, isFalse);
    });

    test('the names of the modifiers are known', () {
      expect(Hotkey.parse('Control+S').primary, isTrue);
      expect(Hotkey.parse('Cmd+S').primary, isTrue);
      expect(Hotkey.parse('Meta+S').primary, isTrue);
      expect(Hotkey.parse('Option+S').alt, isTrue);
      expect(Hotkey.parse('Shift+S').shift, isTrue);
      expect(Hotkey.parse('F5').key, 'f5');
      expect(Hotkey.parse('Alt+Delete').key, 'delete');
    });

    test('a hotkey without a key is refused', () {
      expect(() => Hotkey.parse('Ctrl+Shift'), throwsArgumentError);
    });

    test('the text of the hotkey reads as it is written', () {
      expect(Hotkey.parse('Ctrl+Shift+S').label, 'Ctrl+Shift+S');
      expect(Hotkey.parse('f5').label, 'F5');
      expect(Hotkey.parse('pageup').label, 'Page Up');
      expect(Hotkey.parse('Alt+Delete').label, 'Alt+Delete');
    });

    test('the hotkey finds the press of its key', () {
      final hotkey = Hotkey.parse('Ctrl+S');

      expect(hotkey.matches(KeyEventArgs('s', controlPressed: true)), isTrue);
      // The Command key of Mac OS X is the primary modifier as well.
      expect(hotkey.matches(KeyEventArgs('s', metaPressed: true)), isTrue);
      // The press without the modifier is another key.
      expect(hotkey.matches(KeyEventArgs('s')), isFalse);
      // The press of another key is another key.
      expect(hotkey.matches(KeyEventArgs('a', controlPressed: true)), isFalse);
      // The modifiers of the press must be the modifiers of the hotkey.
      expect(
        hotkey.matches(
          KeyEventArgs('s', controlPressed: true, shiftPressed: true),
        ),
        isFalse,
      );
    });

    test(
      'the hotkeys of the same key and the same modifiers are one hotkey',
      () {
        expect(Hotkey.parse('Ctrl+S'), Hotkey.parse('Ctrl+S'));
        expect(
          Hotkey.parse('Ctrl+S').hashCode,
          Hotkey.parse('Ctrl+S').hashCode,
        );
        expect(Hotkey.parse('Ctrl+S'), isNot(Hotkey.parse('Ctrl+Shift+S')));
      },
    );
  });

  group('Command', () {
    test('the command runs its action when it can run', () {
      var runs = 0;
      final command = CallbackCommand(onExecute: () => runs++);

      expect(command.canExecute, isTrue);
      command.execute();
      expect(runs, 1);
    });

    test('the command keeps quiet when it cannot run', () {
      var runs = 0;
      final command = CallbackCommand(
        canExecute: () => false,
        onExecute: () => runs++,
      );

      expect(command.canExecute, isFalse);
      command.execute();
      expect(runs, 0);
    });

    test('the command tells about its change', () {
      var changes = 0;
      void listener() => changes++;
      final command = CallbackCommand(onExecute: () {});
      command.addListener(listener);

      command.notifyChanged();
      expect(changes, 1);

      command.removeListener(listener);
      command.notifyChanged();
      expect(changes, 1);
    });
  });

  group('HotkeyRegistry', () {
    test('the registry keeps the command of every hotkey', () {
      final registry = HotkeyRegistry();
      final command = CallbackCommand(onExecute: () {});

      expect(registry.commandFor(Hotkey.parse('Ctrl+S')), isNull);
      registry.bind(Hotkey.parse('Ctrl+S'), command);
      expect(registry.commandFor(Hotkey.parse('Ctrl+S')), same(command));
      expect(registry.bindings.length, 1);

      registry.unbind(Hotkey.parse('Ctrl+S'));
      expect(registry.commandFor(Hotkey.parse('Ctrl+S')), isNull);
    });

    test('the hotkey that is bound twice keeps the last command', () {
      final registry = HotkeyRegistry();
      final first = CallbackCommand(name: 'first', onExecute: () {});
      final second = CallbackCommand(name: 'second', onExecute: () {});
      final hotkey = Hotkey.parse('Ctrl+S');

      registry.bind(hotkey, first);
      final replaced = registry.bind(hotkey, second);

      expect(replaced, same(first));
      expect(registry.commandFor(hotkey), same(second));
      expect(registry.bindings.length, 1);
    });

    test('the registry tells about the hotkey of the command', () {
      final registry = HotkeyRegistry();
      final command = CallbackCommand(onExecute: () {});
      final hotkey = Hotkey.parse('Ctrl+Shift+S');

      expect(registry.hotkeyFor(command), isNull);
      registry.bind(hotkey, command);
      expect(registry.hotkeyFor(command), hotkey);
    });

    test('the press of the hotkey runs the command', () {
      var runs = 0;
      final registry = HotkeyRegistry();
      registry.bind(
        Hotkey.parse('Ctrl+S'),
        CallbackCommand(onExecute: () => runs++),
      );

      final handled = registry.handle(KeyEventArgs('s', controlPressed: true));

      expect(handled, isTrue);
      expect(runs, 1);
    });

    test('the press of another key runs nothing', () {
      var runs = 0;
      final registry = HotkeyRegistry();
      registry.bind(
        Hotkey.parse('Ctrl+S'),
        CallbackCommand(onExecute: () => runs++),
      );

      expect(registry.handle(KeyEventArgs('a', controlPressed: true)), isFalse);
      expect(registry.handle(KeyEventArgs('s')), isFalse);
      expect(runs, 0);
    });

    test('the command that cannot run takes nothing', () {
      var runs = 0;
      final registry = HotkeyRegistry();
      registry.bind(
        Hotkey.parse('Ctrl+S'),
        CallbackCommand(canExecute: () => false, onExecute: () => runs++),
      );

      final handled = registry.handle(KeyEventArgs('s', controlPressed: true));

      expect(handled, isFalse);
      expect(runs, 0);
    });

    test('the registry tells about its changes', () {
      var changes = 0;
      final registry = HotkeyRegistry();
      registry.addListener(() => changes++);

      registry.bind(Hotkey.parse('Ctrl+S'), CallbackCommand(onExecute: () {}));
      expect(changes, 1);

      registry.unbind(Hotkey.parse('Ctrl+S'));
      expect(changes, 2);
    });
  });
}
