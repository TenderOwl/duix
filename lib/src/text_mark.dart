import 'observable.dart';

/// A named anchor in the text of a document.
///
/// The mark is the bookmark of a document, the place of a footnote and the
/// target of a link inside the document. The gravity of the mark tells where
/// it stands when the text is written at its place: a mark with the gravity
/// to the left stays before the text that comes there, and a mark with the
/// gravity to the right goes after it.
final class TextMark {
  /// Creates a mark at its place.
  TextMark(this.name, this.offset, {this.leftGravity = true});

  /// The name of the mark.
  final String name;

  /// The place of the mark in the text.
  int offset;

  /// Whether the mark stays before the text that comes at its place.
  final bool leftGravity;

  @override
  String toString() => 'TextMark($name, $offset)';
}

/// The table of the named anchors of a document.
final class TextMarkTable extends ObservableObject {
  /// The name of the property that changes when the table changes.
  static const changedProperty = 'marks';

  final Map<String, TextMark> _marks = <String, TextMark>{};

  /// The marks of the table.
  Iterable<TextMark> get marks => _marks.values;

  /// The number of the marks of the table.
  int get length => _marks.length;

  /// The mark with this name.
  TextMark? lookup(String name) => _marks[name];

  /// The mark that stands at this place.
  TextMark? markAt(int offset) {
    for (final mark in _marks.values) {
      if (mark.offset == offset) return mark;
    }
    return null;
  }

  /// Puts the mark into the table.
  void add(TextMark mark) {
    final old = _marks[mark.name];
    if (identical(old, mark)) return;
    _marks[mark.name] = mark;
    notifyPropertyChanged(changedProperty, old, mark);
  }

  /// Takes the mark with this name out of the table.
  ///
  /// The method returns whether a mark was taken away: the table keeps quiet
  /// when there is no mark with this name.
  bool remove(String name) {
    final old = _marks.remove(name);
    if (old == null) return false;
    notifyPropertyChanged(changedProperty, old, null);
    return true;
  }

  /// Throws the marks away.
  void clear() {
    if (_marks.isEmpty) return;
    final old = List<TextMark>.of(_marks.values);
    _marks.clear();
    notifyPropertyChanged(changedProperty, old, null);
  }
}
