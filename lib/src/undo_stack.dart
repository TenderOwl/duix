import 'observable.dart';

/// A record of a change that the stack of the undo can take back.
///
/// The record knows two things: how to take the change back ([undo]) and how
/// to return it ([redo]). Two neighbouring records can join into one, so a
/// run of changes of the same kind becomes a single step of the undo.
///
/// A program writes its own record when it wants to undo its own changes.
/// The record extends [UndoRecord] and keeps the change it describes:
///
/// ```dart
/// final class _CountRecord extends UndoRecord {
///   _CountRecord(this.counter) : super();
///
///   final _Counter counter;
///
///   @override
///   void undo() => counter.value--;
///
///   @override
///   void redo() => counter.value++;
/// }
///
/// final record = _CountRecord(counter);
/// counter.value++;
/// stack.push(record);
/// ```
abstract class UndoRecord {
  /// The record starts empty: a program builds it around its own change.
  const UndoRecord();

  /// Takes the change back.
  void undo();

  /// Returns the change.
  void redo();

  /// Whether the record can join with the record that comes after it.
  ///
  /// The method answers for the record that comes first: it looks at its own
  /// change and at the change of [other].
  bool canMergeWith(UndoRecord other) => false;

  /// Joins the change of [other] with the change of the record.
  ///
  /// The method runs only when [canMergeWith] answered true for [other].
  void mergeWith(UndoRecord other) {}
}

/// The stack of the changes that can be taken back.
///
/// The stack holds two lists: the changes that can be taken back and the
/// changes that can be returned. A new change throws away the changes that
/// could be returned, as in every editor: the way back leads to the change
/// that came before it, not to the change that came after it.
///
/// The stack tells about its changes, so a program can show the state of the
/// undo in a menu or in a button:
///
/// ```dart
/// stack.addListener(() => setState(() {}));
/// ```
final class UndoStack implements ObservableListenable {
  /// The stack keeps no more than [limit] changes.
  UndoStack({this.limit = 100});

  /// The greatest number of the changes that the stack keeps.
  ///
  /// The oldest change falls away when the stack is full. A limit of zero
  /// keeps nothing: every change is taken back at once.
  final int limit;

  final _undo = <UndoRecord>[];
  final _redo = <UndoRecord>[];
  final _listeners = <VoidListener>[];

  /// Whether the stack can take a change back.
  bool get canUndo => _undo.isNotEmpty;

  /// Whether the stack can return a change.
  bool get canRedo => _redo.isNotEmpty;

  /// The number of the changes that can be taken back.
  int get undoCount => _undo.length;

  /// The number of the changes that can be returned.
  int get redoCount => _redo.length;

  /// The change that the next undo takes back.
  UndoRecord? get lastRecord => _undo.isEmpty ? null : _undo.last;

  /// The change that the next redo returns.
  UndoRecord? get nextRecord => _redo.isEmpty ? null : _redo.last;

  /// Puts the change on the stack.
  ///
  /// The change has already happened: the record only tells how to take it
  /// back and how to return it. A new change throws away the changes that
  /// could be returned.
  ///
  /// The change joins the change that came before it when the two records can
  /// merge, so a run of changes of the same kind becomes one step.
  void push(UndoRecord record) {
    _redo.clear();
    final last = _undo.isEmpty ? null : _undo.last;
    if (last != null && last.canMergeWith(record)) {
      last.mergeWith(record);
    } else {
      _undo.add(record);
      if (_undo.length > limit) {
        _undo.removeAt(0);
      }
    }
    notifyChanged();
  }

  /// Takes the last change back.
  ///
  /// The method returns whether a change was taken back: the stack keeps
  /// quiet when it is empty.
  bool undo() {
    if (_undo.isEmpty) return false;
    final record = _undo.removeLast();
    record.undo();
    _redo.add(record);
    notifyChanged();
    return true;
  }

  /// Returns the last change that was taken back.
  ///
  /// The method returns whether a change was returned: the stack keeps quiet
  /// when it is empty.
  bool redo() {
    if (_redo.isEmpty) return false;
    final record = _redo.removeLast();
    record.redo();
    _undo.add(record);
    notifyChanged();
    return true;
  }

  /// Throws the changes away.
  void clear() {
    if (_undo.isEmpty && _redo.isEmpty) return;
    _undo.clear();
    _redo.clear();
    notifyChanged();
  }

  @override
  void addListener(VoidListener listener) => _listeners.add(listener);

  @override
  void removeListener(VoidListener listener) => _listeners.remove(listener);

  /// Tells that the stack changed.
  void notifyChanged() {
    for (final listener in List<VoidListener>.of(_listeners)) {
      listener();
    }
  }

  @override
  String toString() =>
      'UndoStack(undo: $undoCount, redo: $redoCount, limit: $limit)';
}
