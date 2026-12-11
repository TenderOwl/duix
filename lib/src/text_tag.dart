import 'observable.dart';
import 'text_style.dart';

/// A named look of a piece of text.
///
/// The tag names a look, so a program may ask about the meaning of a piece of
/// text ("is this bold?") and not only about its appearance.
final class TextTag {
  /// Creates a tag with its look.
  TextTag(this.name, this.style);

  /// The name of the tag.
  final String name;

  /// The look of the tag.
  final TextStyle style;

  @override
  bool operator ==(Object other) =>
      other is TextTag && other.name == name && other.style == style;

  @override
  int get hashCode => Object.hash(name, style);

  @override
  String toString() => 'TextTag($name)';
}

/// The table of the named looks of a document.
///
/// The table holds the names and their looks, and the document holds the
/// ranges of the text where the names apply.
final class TextTagTable extends ObservableObject {
  /// The name of the property that changes when the table changes.
  static const changedProperty = 'tags';

  final Map<String, TextTag> _tags = <String, TextTag>{};

  /// The tags of the table.
  Iterable<TextTag> get tags => _tags.values;

  /// The number of the tags of the table.
  int get length => _tags.length;

  /// Whether the table holds a tag with this name.
  bool contains(String name) => _tags.containsKey(name);

  /// The tag with this name.
  TextTag? lookup(String name) => _tags[name];

  /// Puts the tag into the table.
  ///
  /// The tag with the same name is taken away, and the table tells that it
  /// changed.
  void add(TextTag tag) {
    final old = _tags[tag.name];
    if (identical(old, tag)) return;
    _tags[tag.name] = tag;
    notifyPropertyChanged(changedProperty, old, tag);
  }

  /// Takes the tag with this name out of the table.
  ///
  /// The method returns whether a tag was taken away: the table keeps quiet
  /// when there is no tag with this name.
  bool remove(String name) {
    final old = _tags.remove(name);
    if (old == null) return false;
    notifyPropertyChanged(changedProperty, old, null);
    return true;
  }

  /// Throws the tags away.
  void clear() {
    if (_tags.isEmpty) return;
    final old = List<TextTag>.of(_tags.values);
    _tags.clear();
    notifyPropertyChanged(changedProperty, old, null);
  }
}
