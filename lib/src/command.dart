import 'observable.dart';

/// A command: the action of the program that a control runs.
///
/// A command has two parts: [canExecute] tells whether the action can run
/// right now, and [execute] runs it. A button, a menu item and a hotkey work
/// with a command the same way: they run it when it can run, and they keep
/// quiet when it cannot.
///
/// A program tells that the state of a command changed with [notifyChanged],
/// so the controls that hold the command know that they have to change their
/// state: a button of a command that cannot run is disabled.
///
/// ```dart
/// final save = Command(name: 'save') {
///   @override
///   bool get canExecute => !document.isEmpty;
///
///   @override
///   void run() => document.save();
/// };
/// ```
abstract class Command implements ObservableListenable {
  /// The command is named for the diagnostics and for the conflicts of the
  /// hotkeys.
  Command({this.name = ''});

  /// The name of the command.
  final String name;

  final _listeners = <VoidListener>[];

  /// Whether the command can run right now.
  bool get canExecute;

  /// Runs the command.
  ///
  /// The method does nothing when the command cannot run: the action of the
  /// program is not allowed then.
  void execute() {
    if (!canExecute) return;
    run();
  }

  /// The action of the command.
  ///
  /// The method runs only when the command can run.
  void run();

  @override
  void addListener(VoidListener listener) => _listeners.add(listener);

  @override
  void removeListener(VoidListener listener) => _listeners.remove(listener);

  /// Tells that the state of the command changed.
  ///
  /// A program calls the method when the value of [canExecute] changes, so the
  /// controls that hold the command change their state with it.
  void notifyChanged() {
    for (final listener in List<VoidListener>.of(_listeners)) {
      listener();
    }
  }

  @override
  String toString() => name.isEmpty ? 'Command' : 'Command($name)';
}

/// A command that a program builds from callbacks.
///
/// The command is ready when the program wants an action of its own without a
/// class of its own:
///
/// ```dart
/// final save = CallbackCommand(
///   name: 'save',
///   canExecute: () => !document.isEmpty,
///   onExecute: () => document.save(),
/// );
/// ```
final class CallbackCommand extends Command {
  /// The command runs [onExecute] when it can run.
  CallbackCommand({
    super.name,
    required void Function() onExecute,
    bool Function()? canExecute,
  }) : _onExecute = onExecute,
       _canExecute = canExecute;

  final void Function() _onExecute;
  final bool Function()? _canExecute;

  @override
  bool get canExecute => _canExecute?.call() ?? true;

  @override
  void run() => _onExecute();
}
