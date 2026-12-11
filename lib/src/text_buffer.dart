import 'observable.dart';
import 'undo_stack.dart';

/// The kind of a change of the text of a buffer.
enum TextChangeKind {
  /// The change was made.
  applied,

  /// The change was taken back.
  undone,

  /// The change was returned.
  redone,
}

/// A change of the text of a buffer.
///
/// The change tells where the text changed, what text went away and what
/// text came in its place, so a program that keeps its own data over the
/// text may move that data along with the text.
final class TextBufferChange {
  /// Creates a change of the text.
  const TextBufferChange({
    required this.start,
    required this.end,
    required this.removed,
    required this.inserted,
    required this.kind,
  });

  /// The offset where the change began.
  final int start;

  /// The offset where the change ended, in the text before the change.
  final int end;

  /// The text that was in the range before the change.
  final String removed;

  /// The text that replaced the range.
  final String inserted;

  /// The kind of the change.
  final TextChangeKind kind;

  @override
  String toString() =>
      'TextBufferChange($start, $end, ${kind.name}, '
      '"$removed" -> "$inserted")';
}

/// A listener that hears about the changes of the text of a buffer.
typedef TextBufferChangeListener = void Function(TextBufferChange change);

/// A text selection expressed in UTF-16 code unit offsets.
final class TextSelection {
  const TextSelection({required this.baseOffset, required this.extentOffset});

  const TextSelection.collapsed(int offset)
    : this(baseOffset: offset, extentOffset: offset);

  final int baseOffset;
  final int extentOffset;

  int get start => baseOffset < extentOffset ? baseOffset : extentOffset;
  int get end => baseOffset > extentOffset ? baseOffset : extentOffset;
  bool get isCollapsed => baseOffset == extentOffset;

  @override
  bool operator ==(Object other) =>
      other is TextSelection &&
      other.baseOffset == baseOffset &&
      other.extentOffset == extentOffset;

  @override
  int get hashCode => Object.hash(baseOffset, extentOffset);

  @override
  String toString() =>
      'TextSelection(baseOffset: $baseOffset, extentOffset: $extentOffset)';
}

/// Owns editable text and selection independently from layout and rendering.
///
/// The buffer keeps the stack of the changes that can be taken back, so a
/// program can undo a change of the text and return it again. Every change of
/// the text goes to the stack, and the stack lives as long as the buffer.
final class TextBuffer extends ObservableObject {
  TextBuffer({String text = '', UndoStack? undoStack})
    : _text = text,
      _selection = TextSelection.collapsed(text.length),
      undoStack = undoStack ?? UndoStack();

  static const textProperty = 'text';
  static const selectionProperty = 'selection';

  String _text;
  TextSelection _selection;
  final List<TextBufferChangeListener> _changeListeners =
      <TextBufferChangeListener>[];

  /// The stack of the changes of the text that can be taken back.
  ///
  /// The buffer keeps a stack of its own, unless the program brings one.
  final UndoStack undoStack;

  /// Hears about the changes of the text.
  ///
  /// The listener hears where the text changed, what text went away and what
  /// text came in its place. The change that was taken back and the change
  /// that was returned come to the listener as well, so the data of a
  /// program over the text walks with the text in every direction.
  void addChangeListener(TextBufferChangeListener listener) {
    _changeListeners.add(listener);
  }

  /// Stops hearing about the changes of the text.
  void removeChangeListener(TextBufferChangeListener listener) {
    _changeListeners.remove(listener);
  }

  /// Puts a record of the undo on the stack of the changes.
  ///
  /// The record describes a change of the program that is not a change of the
  /// text: the program puts its own record here, so the change is taken back
  /// together with the changes of the text and in the same order.
  void pushUndo(UndoRecord record) {
    undoStack.push(record);
  }

  /// Whether the last change of the text can be taken back.
  bool get canUndo => undoStack.canUndo;

  /// Whether the last change that was taken back can be returned.
  bool get canRedo => undoStack.canRedo;

  /// Takes the last change of the text back.
  ///
  /// The method returns whether a change was taken back: the buffer keeps
  /// quiet when there is nothing to take back.
  bool undo() => undoStack.undo();

  /// Returns the last change of the text that was taken back.
  ///
  /// The method returns whether a change was returned: the buffer keeps quiet
  /// when there is nothing to return.
  bool redo() => undoStack.redo();

  String get text => _text;
  set text(String value) {
    if (_text == value) return;
    final oldSelection = _selection;
    final newSelection = TextSelection(
      baseOffset: oldSelection.baseOffset.clamp(0, value.length),
      extentOffset: oldSelection.extentOffset.clamp(0, value.length),
    );
    _recordChange(
      start: 0,
      end: _text.length,
      removed: _text,
      inserted: value,
      selectionBefore: oldSelection,
      selectionAfter: newSelection,
    );
  }

  TextSelection get selection => _selection;
  set selection(TextSelection value) {
    _validateOffset(value.baseOffset);
    _validateOffset(value.extentOffset);
    if (_selection == value) return;
    final oldValue = _selection;
    _selection = value;
    notifyPropertyChanged(selectionProperty, oldValue, value);
  }

  int get caretOffset => _selection.extentOffset;
  String get selectedText => _text.substring(_selection.start, _selection.end);

  void insertText(String value) => replaceSelection(value);

  /// Replaces the selected text with the text.
  ///
  /// The change joins the changes that came before it, unless [mergeable] is
  /// false: the text of a paste or of a cut is a step of the undo of its own.
  void replaceSelection(String replacement, {bool mergeable = true}) =>
      replaceRange(
        _selection.start,
        _selection.end,
        replacement,
        mergeable: mergeable,
      );

  /// Replaces the text in the range with the text.
  ///
  /// The change goes to the stack of the undo, so it can be taken back. The
  /// change joins the changes that came before it, unless [mergeable] is
  /// false.
  void replaceRange(
    int start,
    int end,
    String replacement, {
    bool mergeable = true,
  }) {
    _validateOffset(start);
    _validateOffset(end);
    if (start > end) {
      throw RangeError('Range start $start must not exceed end $end.');
    }

    final oldSelection = _selection;
    final removed = _text.substring(start, end);
    if (removed == replacement) {
      // The text of the range does not change, but the caret may move.
      _selection = TextSelection.collapsed(start + replacement.length);
      if (oldSelection != _selection) {
        notifyPropertyChanged(selectionProperty, oldSelection, _selection);
      }
      return;
    }

    _recordChange(
      start: start,
      end: end,
      removed: removed,
      inserted: replacement,
      selectionBefore: oldSelection,
      selectionAfter: TextSelection.collapsed(start + replacement.length),
      mergeable: mergeable,
    );
  }

  /// Puts the change into the text and puts the record of it on the stack.
  void _recordChange({
    required int start,
    required int end,
    required String removed,
    required String inserted,
    required TextSelection selectionBefore,
    required TextSelection selectionAfter,
    bool mergeable = true,
  }) {
    final oldText = _text;
    _text = _text.replaceRange(start, end, inserted);
    _selection = selectionAfter;
    _notifyChange(
      TextBufferChange(
        start: start,
        end: end,
        removed: removed,
        inserted: inserted,
        kind: TextChangeKind.applied,
      ),
    );
    if (oldText != _text) {
      notifyPropertyChanged(textProperty, oldText, _text);
    }
    if (selectionBefore != _selection) {
      notifyPropertyChanged(selectionProperty, selectionBefore, _selection);
    }
    undoStack.push(
      TextUndoRecord._(
        buffer: this,
        start: start,
        end: end,
        removed: removed,
        inserted: inserted,
        selectionBefore: selectionBefore,
        selectionAfter: selectionAfter,
        mergeable: mergeable,
      ),
    );
  }

  /// Puts the change of a record of the stack of the undo into the text.
  ///
  /// The change goes into the text as it is: it does not come to the stack
  /// again, or the undo would take itself back.
  void _applyChange({
    required int start,
    required int end,
    required String removed,
    required String inserted,
    required TextSelection selection,
    required TextChangeKind kind,
  }) {
    final oldText = _text;
    final oldSelection = _selection;
    final newText = _text.replaceRange(start, end, inserted);
    _text = newText;
    _selection = TextSelection(
      baseOffset: selection.baseOffset.clamp(0, newText.length),
      extentOffset: selection.extentOffset.clamp(0, newText.length),
    );
    _notifyChange(
      TextBufferChange(
        start: start,
        end: end,
        removed: removed,
        inserted: inserted,
        kind: kind,
      ),
    );
    if (oldText != newText) {
      notifyPropertyChanged(textProperty, oldText, newText);
    }
    if (oldSelection != _selection) {
      notifyPropertyChanged(selectionProperty, oldSelection, _selection);
    }
  }

  /// Tells the listeners that the text changed.
  void _notifyChange(TextBufferChange change) {
    if (_changeListeners.isEmpty) return;
    for (final listener in List<TextBufferChangeListener>.of(
      _changeListeners,
    )) {
      listener(change);
    }
  }

  void deleteBackward() {
    if (!_selection.isCollapsed) {
      replaceSelection('');
      return;
    }
    final offset = caretOffset;
    if (offset == 0) return;
    replaceRange(_previousCodePointOffset(offset), offset, '');
  }

  void deleteForward() {
    if (!_selection.isCollapsed) {
      replaceSelection('');
      return;
    }
    final offset = caretOffset;
    if (offset == _text.length) return;
    replaceRange(offset, _nextCodePointOffset(offset), '');
  }

  void moveCaret(int offset, {bool extendSelection = false}) {
    selection = TextSelection(
      baseOffset: extendSelection ? selection.baseOffset : offset,
      extentOffset: offset,
    );
  }

  void moveCaretLeft({bool byWord = false, bool extendSelection = false}) {
    if (!extendSelection && !selection.isCollapsed) {
      moveCaret(selection.start);
      return;
    }
    moveCaret(
      byWord
          ? _previousWordOffset(caretOffset)
          : _previousCodePointOffset(caretOffset),
      extendSelection: extendSelection,
    );
  }

  void moveCaretRight({bool byWord = false, bool extendSelection = false}) {
    if (!extendSelection && !selection.isCollapsed) {
      moveCaret(selection.end);
      return;
    }
    moveCaret(
      byWord ? _nextWordOffset(caretOffset) : _nextCodePointOffset(caretOffset),
      extendSelection: extendSelection,
    );
  }

  void moveCaretToStart({bool extendSelection = false}) =>
      moveCaret(0, extendSelection: extendSelection);

  void moveCaretToEnd({bool extendSelection = false}) =>
      moveCaret(_text.length, extendSelection: extendSelection);

  void selectAll() {
    selection = TextSelection(baseOffset: 0, extentOffset: _text.length);
  }

  void _validateOffset(int offset) {
    if (offset < 0 || offset > _text.length) {
      throw RangeError.range(offset, 0, _text.length, 'offset');
    }
  }

  int _previousCodePointOffset(int offset) {
    if (offset == 0) return 0;
    if (offset >= 2 &&
        _isLowSurrogate(_text.codeUnitAt(offset - 1)) &&
        _isHighSurrogate(_text.codeUnitAt(offset - 2))) {
      return offset - 2;
    }
    return offset - 1;
  }

  int _nextCodePointOffset(int offset) {
    if (offset == _text.length) return offset;
    if (offset + 1 < _text.length &&
        _isHighSurrogate(_text.codeUnitAt(offset)) &&
        _isLowSurrogate(_text.codeUnitAt(offset + 1))) {
      return offset + 2;
    }
    return offset + 1;
  }

  int _previousWordOffset(int offset) {
    var current = offset;
    while (current > 0) {
      final previous = _previousCodePointOffset(current);
      if (!_isWhitespace(_codePointAt(previous))) break;
      current = previous;
    }
    if (current == 0) return 0;
    final isWord = _isWordCodePoint(
      _codePointAt(_previousCodePointOffset(current)),
    );
    while (current > 0) {
      final previous = _previousCodePointOffset(current);
      final codePoint = _codePointAt(previous);
      if (_isWhitespace(codePoint) || _isWordCodePoint(codePoint) != isWord) {
        break;
      }
      current = previous;
    }
    return current;
  }

  int _nextWordOffset(int offset) {
    var current = offset;
    while (current < _text.length && _isWhitespace(_codePointAt(current))) {
      current = _nextCodePointOffset(current);
    }
    if (current == _text.length) return current;
    final isWord = _isWordCodePoint(_codePointAt(current));
    while (current < _text.length) {
      final codePoint = _codePointAt(current);
      if (_isWhitespace(codePoint) || _isWordCodePoint(codePoint) != isWord) {
        break;
      }
      current = _nextCodePointOffset(current);
    }
    return current;
  }

  int _codePointAt(int offset) {
    final first = _text.codeUnitAt(offset);
    if (_isHighSurrogate(first) &&
        offset + 1 < _text.length &&
        _isLowSurrogate(_text.codeUnitAt(offset + 1))) {
      return 0x10000 +
          ((first - 0xD800) << 10) +
          _text.codeUnitAt(offset + 1) -
          0xDC00;
    }
    return first;
  }
}

/// A record of a change of the text that the stack of the undo takes back.
///
/// The record knows the range of the text that changed, the text that was
/// there and the text that came instead. The undo puts the old text back and
/// the redo puts the new one back, and both of them bring the selection of
/// the buffer back with them.
///
/// Two changes of the same kind join into one: the letters that come one
/// after another are one step of the undo, and so are the letters that the
/// backspace key takes away.
final class TextUndoRecord extends UndoRecord {
  TextUndoRecord._({
    required TextBuffer buffer,
    required int start,
    required int end,
    required String removed,
    required String inserted,
    required TextSelection selectionBefore,
    required TextSelection selectionAfter,
    required bool mergeable,
  }) : _buffer = buffer,
       _start = start,
       _end = end,
       _removed = removed,
       _inserted = inserted,
       _selectionBefore = selectionBefore,
       _selectionAfter = selectionAfter,
       _mergeable = mergeable,
       super();

  final TextBuffer _buffer;
  int _start;
  int _end;
  String _removed;
  String _inserted;
  final TextSelection _selectionBefore;
  TextSelection _selectionAfter;
  final bool _mergeable;

  /// The offset where the change began.
  int get start => _start;

  /// The offset where the change ended.
  int get end => _end;

  /// The text that was in the range before the change.
  String get removedText => _removed;

  /// The text that replaced the range.
  String get insertedText => _inserted;

  /// The selection of the buffer before the change.
  TextSelection get selectionBefore => _selectionBefore;

  /// The selection of the buffer after the change.
  TextSelection get selectionAfter => _selectionAfter;

  /// Whether the change only added the text.
  bool get isInsertion => _removed.isEmpty && _inserted.isNotEmpty;

  /// Whether the change only took the text away.
  bool get isDeletion => _removed.isNotEmpty && _inserted.isEmpty;

  @override
  void undo() {
    _buffer._applyChange(
      start: _start,
      end: _start + _inserted.length,
      removed: _inserted,
      inserted: _removed,
      selection: _selectionBefore,
      kind: TextChangeKind.undone,
    );
  }

  @override
  void redo() {
    _buffer._applyChange(
      start: _start,
      end: _end,
      removed: _removed,
      inserted: _inserted,
      selection: _selectionAfter,
      kind: TextChangeKind.redone,
    );
  }

  @override
  bool canMergeWith(UndoRecord other) {
    if (other is! TextUndoRecord) return false;
    if (!_mergeable || !other._mergeable) return false;
    if (!identical(other._buffer, _buffer)) return false;
    // The caret has to stay where it was: a move of the caret ends the run.
    if (other._selectionBefore.extentOffset != _selectionAfter.extentOffset) {
      return false;
    }
    if (isInsertion && other.isInsertion) {
      return other._start == _start + _inserted.length;
    }
    if (isDeletion && other.isDeletion) {
      return _isNextTo(other);
    }
    return false;
  }

  @override
  void mergeWith(UndoRecord other) {
    final next = other as TextUndoRecord;
    if (isInsertion && next.isInsertion) {
      _inserted = _inserted + next._inserted;
      _selectionAfter = next._selectionAfter;
      return;
    }
    if (isDeletion && next.isDeletion) {
      if (next._end == _start) {
        // The backspace key took the text before the range.
        _start = next._start;
        _removed = next._removed + _removed;
      } else if (next._start == _end) {
        // The delete key took the text after the range.
        _end = next._end;
        _removed = _removed + next._removed;
      } else {
        // The delete key took the text of the same range twice.
        _end = _end + next._removed.length;
        _removed = _removed + next._removed;
      }
      _selectionAfter = next._selectionAfter;
    }
  }

  /// Whether the change of [other] follows the change of the record.
  bool _isNextTo(TextUndoRecord other) {
    // The same range: the delete key took the text of the range twice.
    if (other._start == _start && other._end == _end) return true;
    // The text before the range: the backspace key took it.
    if (other._end == _start) return true;
    // The text after the range: the delete key took it.
    if (other._start == _end) return true;
    return false;
  }
}

bool _isHighSurrogate(int codeUnit) => codeUnit >= 0xD800 && codeUnit <= 0xDBFF;
bool _isLowSurrogate(int codeUnit) => codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;

bool _isWordCodePoint(int codePoint) =>
    codePoint > 127 ||
    codePoint == 0x5F ||
    (codePoint >= 0x30 && codePoint <= 0x39) ||
    (codePoint >= 0x41 && codePoint <= 0x5A) ||
    (codePoint >= 0x61 && codePoint <= 0x7A);

bool _isWhitespace(int codePoint) =>
    (codePoint >= 0x09 && codePoint <= 0x0D) ||
    codePoint == 0x20 ||
    codePoint == 0x85 ||
    codePoint == 0xA0 ||
    codePoint == 0x1680 ||
    (codePoint >= 0x2000 && codePoint <= 0x200A) ||
    codePoint == 0x2028 ||
    codePoint == 0x2029 ||
    codePoint == 0x202F ||
    codePoint == 0x205F ||
    codePoint == 0x3000;
