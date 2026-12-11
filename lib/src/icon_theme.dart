import 'observable.dart';

/// The weight of an icon: the thickness of its lines or the fill of its shape.
///
/// A set of icons can hold the same icon in several weights, the way a family
/// of fonts holds a letter in several thicknesses. A program asks for the
/// weight it needs, and the theme gives the picture of it; a theme that has
/// no icon of that weight gives the usual one.
enum IconWeight {
  /// The thinnest lines.
  thin,

  /// The thin lines.
  light,

  /// The usual lines.
  regular,

  /// The thick lines.
  bold,

  /// The shape is filled, not drawn with lines.
  fill,

  /// The shape is filled twice: once faintly and once in full.
  duotone,
}

/// The picture of an icon of a theme.
///
/// The data holds the markup of the icon in one or more weights. The markup is
/// the markup of an SVG, so the picture keeps its sharpness at every size, and
/// the color of the picture is the color of the control that shows it.
final class IconData {
  /// The data holds the markup of the icon in every weight it has.
  const IconData(this.markups);

  /// The data of an icon that has one weight.
  IconData.single(String markup) : markups = {IconWeight.regular: markup};

  /// The markup of the icon in every weight it has.
  final Map<IconWeight, String> markups;

  /// The markup of the icon of the weight.
  ///
  /// The method gives the markup of the usual weight when the theme has no
  /// icon of the weight that was asked for, so a program that asks for a
  /// weight it does not know still gets an icon.
  String? markupFor(IconWeight weight) {
    final markup = markups[weight];
    if (markup != null) return markup;
    final regular = markups[IconWeight.regular];
    if (regular != null) return regular;
    return markups.isEmpty ? null : markups.values.first;
  }

  @override
  String toString() => 'IconData(weights: ${markups.length})';
}

/// The theme of the icons of a program.
///
/// The theme holds the named icons: a program asks for an icon by its name, and
/// the theme gives the picture of it. A window has a theme of its own and the
/// program has one too, so a program can change the icons of one window without
/// changing the icons of the others.
///
/// The theme tells about its changes, so the controls that show its icons know
/// that they have to draw them again.
///
/// ```dart
/// final theme = IconTheme();
/// theme.addAll(phosphorIcons);
/// ```
final class IconTheme implements ObservableListenable {
  /// The theme holds the icons that are given to it.
  IconTheme({Map<String, IconData> icons = const {}}) {
    for (final entry in icons.entries) {
      _icons[entry.key] = entry.value;
    }
  }

  final _icons = <String, IconData>{};
  final _listeners = <VoidListener>[];

  /// The number of the icons of the theme.
  int get length => _icons.length;

  /// Whether the theme has an icon of the name.
  bool contains(String name) => _icons.containsKey(name);

  /// The names of the icons of the theme.
  Set<String> get names => Set<String>.unmodifiable(_icons.keys);

  /// The data of the icon of the name, if the theme has it.
  IconData? lookup(String name) => _icons[name];

  /// The markup of the icon of the name and of the weight.
  ///
  /// The method gives the markup of the usual weight when the theme has no
  /// icon of the weight that was asked for.
  String? markupFor(String name, {IconWeight weight = IconWeight.regular}) =>
      _icons[name]?.markupFor(weight);

  /// Puts the icon of the name into the theme.
  ///
  /// The icon of the name replaces the icon that was there before.
  void add(String name, IconData icon) {
    _icons[name] = icon;
    notifyChanged();
  }

  /// Puts the markup of the icon of the name and of the weight into the theme.
  ///
  /// The other weights of the icon stay as they were.
  void addMarkup(
    String name,
    String markup, {
    IconWeight weight = IconWeight.regular,
  }) {
    final current = _icons[name];
    final markups = <IconWeight, String>{...?current?.markups};
    markups[weight] = markup;
    _icons[name] = IconData(markups);
    notifyChanged();
  }

  /// Puts the icons of the map into the theme.
  ///
  /// The name of an icon leads to the markup of it. The theme tells about the
  /// change once, after all the icons are in it.
  void addAll(
    Map<String, String> icons, {
    IconWeight weight = IconWeight.regular,
  }) {
    if (icons.isEmpty) return;
    for (final entry in icons.entries) {
      final current = _icons[entry.key];
      final markups = <IconWeight, String>{...?current?.markups};
      markups[weight] = entry.value;
      _icons[entry.key] = IconData(markups);
    }
    notifyChanged();
  }

  /// Puts the data of the icons into the theme.
  void addDataAll(Map<String, IconData> icons) {
    if (icons.isEmpty) return;
    for (final entry in icons.entries) {
      _icons[entry.key] = entry.value;
    }
    notifyChanged();
  }

  /// Takes the icon of the name out of the theme.
  void remove(String name) {
    if (_icons.remove(name) == null) return;
    notifyChanged();
  }

  /// Throws the icons of the theme away.
  void clear() {
    if (_icons.isEmpty) return;
    _icons.clear();
    notifyChanged();
  }

  @override
  void addListener(VoidListener listener) => _listeners.add(listener);

  @override
  void removeListener(VoidListener listener) => _listeners.remove(listener);

  /// Tells that the icons of the theme changed.
  void notifyChanged() {
    for (final listener in List<VoidListener>.of(_listeners)) {
      listener();
    }
  }

  @override
  String toString() => 'IconTheme(icons: $length)';
}
