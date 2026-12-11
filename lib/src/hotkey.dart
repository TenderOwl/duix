import 'command.dart';
import 'events.dart';
import 'observable.dart';

/// A combination of keys that runs a command.
///
/// A hotkey names a key and the modifiers that go with it. The primary
/// modifier is the Control key of Windows and Linux and the Command key of
/// Mac OS X, so a hotkey with it runs on every system.
///
/// ```dart
/// final save = Hotkey.parse('Ctrl+Shift+S');
/// ```
final class Hotkey {
  /// The hotkey of the key without any modifier.
  const Hotkey(
    this.key, {
    this.primary = false,
    this.shift = false,
    this.alt = false,
  });

  /// Reads a hotkey from its text.
  ///
  /// The text names the modifiers and the key, and the parts stand apart with
  /// a plus: `Ctrl+Shift+S`, `Ctrl+S`, `F5`, `Alt+Delete`. The names of the
  /// modifiers are `Ctrl` (also `Control`, `Cmd`, `Command`, `Meta` and
  /// `Super`), `Shift` and `Alt` (also `Option`). The name of the key is the
  /// name that the keyboard of the system gives it: `s`, `f5`, `enter`,
  /// `pageup`.
  factory Hotkey.parse(String text) {
    var primary = false;
    var shift = false;
    var alt = false;
    String? key;
    for (final part in text.split('+')) {
      final token = part.trim().toLowerCase();
      if (token.isEmpty) continue;
      if (token == 'ctrl' ||
          token == 'control' ||
          token == 'cmd' ||
          token == 'command' ||
          token == 'meta' ||
          token == 'super') {
        primary = true;
        continue;
      }
      if (token == 'shift') {
        shift = true;
        continue;
      }
      if (token == 'alt' || token == 'option') {
        alt = true;
        continue;
      }
      key = token;
    }
    if (key == null) {
      throw ArgumentError.value(text, 'text', 'The hotkey needs a key.');
    }
    return Hotkey(key, primary: primary, shift: shift, alt: alt);
  }

  /// The name of the key, the way the keyboard of the system gives it.
  final String key;

  /// Whether the primary modifier goes with the key.
  ///
  /// The primary modifier is the Control key of Windows and Linux and the
  /// Command key of Mac OS X.
  final bool primary;

  /// Whether the Shift key goes with the key.
  final bool shift;

  /// Whether the Alt key goes with the key.
  final bool alt;

  /// Whether the key press matches the hotkey.
  ///
  /// The modifiers of the press must be the modifiers of the hotkey: a hotkey
  /// of `Ctrl+S` does not run when the Shift key is down with it.
  bool matches(KeyEventArgs args) {
    if (args.key != key) return false;
    if (primary != args.primaryShortcutPressed) return false;
    if (shift != args.shiftPressed) return false;
    if (alt != args.altPressed) return false;
    return true;
  }

  /// The text of the hotkey, the way it reads on the screen.
  String get label {
    final parts = <String>[];
    if (primary) parts.add('Ctrl');
    if (shift) parts.add('Shift');
    if (alt) parts.add('Alt');
    parts.add(_labelOfKey(key));
    return parts.join('+');
  }

  @override
  bool operator ==(Object other) =>
      other is Hotkey &&
      other.key == key &&
      other.primary == primary &&
      other.shift == shift &&
      other.alt == alt;

  @override
  int get hashCode => Object.hash(key, primary, shift, alt);

  @override
  String toString() => label;
}

/// The text of a key, the way it reads on the screen.
String _labelOfKey(String key) {
  if (key.length == 1) return key.toUpperCase();
  final known = _keyLabels[key];
  if (known != null) return known;
  return key[0].toUpperCase() + key.substring(1);
}

/// The texts of the keys that have more than one word in them.
const _keyLabels = <String, String>{
  'backspace': 'Backspace',
  'tab': 'Tab',
  'enter': 'Enter',
  'escape': 'Esc',
  'space': 'Space',
  'delete': 'Delete',
  'insert': 'Insert',
  'home': 'Home',
  'end': 'End',
  'pageup': 'Page Up',
  'pagedown': 'Page Down',
  'up': 'Up',
  'down': 'Down',
  'left': 'Left',
  'right': 'Right',
  'print': 'Print',
  'pause': 'Pause',
  'scrolllock': 'Scroll Lock',
  'numlock': 'Num Lock',
  'capslock': 'Caps Lock',
};

/// The registry of the hotkeys of a window.
///
/// The registry holds one command for every hotkey. A hotkey that is bound
/// twice keeps the command that was bound last: the program decides which of
/// them wins, and the binding tells about the command that it replaced.
///
/// The registry tells about its changes, so a menu item that shows the hotkey
/// of its command knows when the text of it must change.
final class HotkeyRegistry implements ObservableListenable {
  final _bindings = <Hotkey, Command>{};
  final _listeners = <VoidListener>[];

  /// Binds the command to the hotkey.
  ///
  /// The method returns the command that was bound to the hotkey before, if
  /// there was one: the new command takes the hotkey, and the old one is not
  /// run by it any more.
  Command? bind(Hotkey hotkey, Command command) {
    final previous = _bindings[hotkey];
    if (identical(previous, command)) return previous;
    _bindings[hotkey] = command;
    notifyChanged();
    return previous;
  }

  /// Takes the command off the hotkey.
  ///
  /// The method returns the command that was bound to the hotkey, if there
  /// was one.
  Command? unbind(Hotkey hotkey) {
    final previous = _bindings.remove(hotkey);
    if (previous == null) return null;
    notifyChanged();
    return previous;
  }

  /// The command of the hotkey, if there is one.
  Command? commandFor(Hotkey hotkey) => _bindings[hotkey];

  /// The hotkey of the command, if the command has one.
  ///
  /// A command with several hotkeys has the first of them.
  Hotkey? hotkeyFor(Command command) {
    for (final entry in _bindings.entries) {
      if (identical(entry.value, command)) return entry.key;
    }
    return null;
  }

  /// The bindings of the registry.
  Map<Hotkey, Command> get bindings =>
      Map<Hotkey, Command>.unmodifiable(_bindings);

  /// Runs the command of the hotkey that the key press matches.
  ///
  /// The method returns whether a command of the registry ran: the caller
  /// marks the event handled then. A command that cannot run takes nothing,
  /// so the key press goes on to the window.
  bool handle(KeyEventArgs args) {
    for (final entry in _bindings.entries) {
      if (!entry.key.matches(args)) continue;
      final command = entry.value;
      if (!command.canExecute) continue;
      command.execute();
      return true;
    }
    return false;
  }

  @override
  void addListener(VoidListener listener) => _listeners.add(listener);

  @override
  void removeListener(VoidListener listener) => _listeners.remove(listener);

  /// Tells that the bindings of the registry changed.
  void notifyChanged() {
    for (final listener in List<VoidListener>.of(_listeners)) {
      listener();
    }
  }
}
