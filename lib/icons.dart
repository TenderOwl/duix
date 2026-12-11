/// The sets of the icons that come with the toolkit.
///
/// The sets live apart from the core of the toolkit, so a program that does not
/// show icons does not carry them. A program adds the set it needs to the theme
/// of its window or to the theme of its application:
///
/// ```dart
/// import 'package:duix/dui.dart';
/// import 'package:duix/icons.dart';
///
/// void main() {
///   final window = Window(content: Button(icon: 'plus'));
///   window.iconTheme.addAll(phosphorIcons);
///   runApp(window);
/// }
/// ```
library;

export 'src/icons/phosphor.dart';
