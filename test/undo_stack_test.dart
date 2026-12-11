import 'package:duix/dui.dart';
import 'package:test/test.dart';

void main() {
  group('UndoStack', () {
    test('starts empty and keeps quiet', () {
      final stack = UndoStack();

      expect(stack.canUndo, isFalse);
      expect(stack.canRedo, isFalse);
      expect(stack.undoCount, 0);
      expect(stack.redoCount, 0);
      expect(stack.lastRecord, isNull);
      expect(stack.nextRecord, isNull);
      expect(stack.undo(), isFalse);
      expect(stack.redo(), isFalse);
    });

    test('undo takes the last change back and redo returns it', () {
      final stack = UndoStack();
      final counter = _Counter();
      final record = _CounterRecord(counter, 2);

      stack.push(record);
      counter.value += 2;
      expect(stack.canUndo, isTrue);
      expect(stack.canRedo, isFalse);
      expect(stack.undoCount, 1);

      expect(stack.undo(), isTrue);
      expect(counter.value, 0);
      expect(stack.canUndo, isFalse);
      expect(stack.canRedo, isTrue);
      expect(stack.redoCount, 1);

      expect(stack.redo(), isTrue);
      expect(counter.value, 2);
      expect(stack.canUndo, isTrue);
      expect(stack.canRedo, isFalse);
    });

    test('the changes come back in the order they went in', () {
      final stack = UndoStack();
      final log = <String>[];
      stack.push(_LogRecord(log, 'first'));
      stack.push(_LogRecord(log, 'second'));

      stack.undo();
      stack.undo();
      expect(log, isEmpty);

      stack.redo();
      stack.redo();
      expect(log, ['first', 'second']);
    });

    test('a new change throws the changes that could be returned away', () {
      final stack = UndoStack();
      final counter = _Counter();

      stack.push(_CounterRecord(counter, 1));
      counter.value += 1;
      stack.undo();
      expect(stack.canRedo, isTrue);

      stack.push(_CounterRecord(counter, 5));
      counter.value += 5;
      expect(stack.canRedo, isFalse);
      expect(stack.redoCount, 0);
      expect(stack.undoCount, 1);
    });

    test('neighbouring changes join into one step', () {
      final stack = UndoStack();
      final log = <String>[];
      final first = _WordRecord(log, 'a');
      final second = _WordRecord(log, 'b');

      stack.push(first);
      log.add('a');
      stack.push(second);
      log.add('b');

      expect(stack.undoCount, 1);
      expect(first.merges, 1);

      stack.undo();
      expect(log, isEmpty);

      stack.redo();
      expect(log, ['a', 'b']);
    });

    test('changes that cannot merge stay apart', () {
      final stack = UndoStack();
      final first = _WordRecord(<String>[], 'a');
      final second = _WordRecord(<String>[], 'b');

      stack.push(first);
      stack.push(second);

      expect(stack.undoCount, 2);
      expect(first.merges, 0);
    });

    test('the limit drops the oldest change', () {
      final stack = UndoStack(limit: 2);
      final counter = _Counter();

      stack.push(_CounterRecord(counter, 1));
      counter.value += 1;
      stack.push(_CounterRecord(counter, 10));
      counter.value += 10;
      stack.push(_CounterRecord(counter, 100));
      counter.value += 100;

      expect(stack.undoCount, 2);
      expect(counter.value, 111);

      stack.undo();
      stack.undo();
      expect(counter.value, 1);
      expect(stack.canUndo, isFalse);
    });

    test('clear throws the changes away', () {
      final stack = UndoStack();
      final counter = _Counter();
      stack.push(_CounterRecord(counter, 1));
      counter.value += 1;
      stack.undo();

      stack.clear();
      expect(stack.canUndo, isFalse);
      expect(stack.canRedo, isFalse);
      expect(stack.undoCount, 0);
      expect(stack.redoCount, 0);
    });

    test('the stack tells about its changes', () {
      final stack = UndoStack();
      var notifications = 0;
      stack.addListener(() => notifications++);
      final counter = _Counter();

      stack.push(_CounterRecord(counter, 1));
      expect(notifications, 1);

      stack.undo();
      expect(notifications, 2);

      stack.redo();
      expect(notifications, 3);

      stack.clear();
      expect(notifications, 4);

      // An empty stack says nothing: there is nothing to clear.
      stack.clear();
      expect(notifications, 4);
    });

    test('the stack shows the change that comes next', () {
      final stack = UndoStack();
      final counter = _Counter();
      final record = _CounterRecord(counter, 1);

      stack.push(record);
      expect(stack.lastRecord, same(record));
      expect(stack.nextRecord, isNull);

      stack.undo();
      expect(stack.lastRecord, isNull);
      expect(stack.nextRecord, same(record));
    });
  });
}

final class _Counter {
  int value = 0;
}

final class _CounterRecord extends UndoRecord {
  _CounterRecord(this.counter, this.step) : super();

  final _Counter counter;
  final int step;

  @override
  void undo() => counter.value -= step;

  @override
  void redo() => counter.value += step;
}

final class _LogRecord extends UndoRecord {
  _LogRecord(this.log, this.text) : super();

  final List<String> log;
  final String text;

  @override
  void undo() => log.remove(text);

  @override
  void redo() => log.add(text);
}

final class _WordRecord extends UndoRecord {
  _WordRecord(this.log, String word) : _words = [word], super();

  final List<String> log;
  final List<String> _words;
  int merges = 0;

  @override
  void undo() => log.removeRange(log.length - _words.length, log.length);

  @override
  void redo() => log.addAll(_words);

  @override
  bool canMergeWith(UndoRecord other) =>
      other is _WordRecord && identical(other.log, log);

  @override
  void mergeWith(UndoRecord other) {
    merges++;
    _words.addAll((other as _WordRecord)._words);
  }
}
