import 'css.dart';
import 'scale.dart';
import 'styles.dart';

/// A named value of a theme.
///
/// A token is the way a program and a theme package speak to each other: the
/// package declares the token and fills it with a value, the program reads
/// the value of the token from the theme it uses. A token is a constant, so
/// the program and the package speak about the same token even though they
/// were compiled apart.
final class ThemeToken<T> {
  const ThemeToken(this.name);

  /// The name of the token.
  ///
  /// The name tells the token from other tokens of the same type and serves
  /// as the description of the value in a diagnostic message.
  final String name;

  @override
  String toString() => 'ThemeToken<$T>($name)';
}

/// A set of styles and tokens that describes the look of a program.
///
/// A theme holds the styles that are applied to the controls of a program and
/// the values of the tokens those styles and the program read. A theme can
/// continue another theme: the styles and the tokens that it does not have
/// itself come from the theme it continues.
///
/// A theme is a plain value. A theme package is an ordinary Dart package that
/// exports a theme or a function that builds one.
final class Theme {
  const Theme({
    this.name = '',
    this.styles = const [],
    this.tokens = const {},
    this.css,
    this.parent,
    this.scale,
  });

  /// The name of the theme.
  final String name;

  /// The styles of the theme.
  ///
  /// A style is applied to every control of its type that has no style of its
  /// own. A style of the theme covers a style of a parent theme that sets the
  /// same property.
  final List<Style<dynamic>> styles;

  /// The values of the tokens of the theme.
  final Map<ThemeToken<dynamic>, Object> tokens;

  /// The stylesheet of CSS of the theme.
  ///
  /// The stylesheet holds the rules that reach the controls by their type,
  /// their id and their classes. The rules give their values to the same
  /// properties that the styles of the theme give, and they cover them,
  /// because they come later.
  final CssStyleSheet? css;

  /// The theme this theme continues.
  final Theme? parent;

  /// The scale that limits the values of this theme.
  ///
  /// A theme that holds a scale limits the spacing of its controls to the
  /// steps of that scale: a padding, a gap or a margin that is not a step of
  /// the scale fails an assertion in the debug build and takes the closest
  /// step in the release build. A theme without a scale limits nothing, so
  /// the themes that were written before the scale keep every value they
  /// hold.
  final ThemeScale? scale;

  /// The scale of the theme and of the themes it continues.
  ///
  /// The scale of the theme itself wins. A theme that has no scale of its own
  /// takes the scale of the theme it continues.
  ThemeScale? get allScale => scale ?? parent?.allScale;

  /// The styles of the theme and of the themes it continues.
  ///
  /// The styles of the parents come first, so a style of the theme itself
  /// covers the style of a parent that sets the same property.
  List<Style<dynamic>> get allStyles => <Style<dynamic>>[
    ...?parent?.allStyles,
    ...styles,
  ];

  /// The rules of the stylesheet of the theme and of the themes it continues.
  ///
  /// The rules of the parents come first, so a rule of the theme itself
  /// covers a rule of a parent that sets the same property.
  CssStyleSheet? get allCss {
    final parentSheet = parent?.allCss;
    final own = css;
    if (parentSheet == null) return own;
    if (own == null) return parentSheet;
    final rules = <CssRule>[];
    var order = 0;
    for (final rule in [...parentSheet.rules, ...own.rules]) {
      rules.add(
        CssRule(
          selector: rule.selector,
          declarations: rule.declarations,
          order: order++,
        ),
      );
    }
    return CssStyleSheet(rules: rules);
  }

  /// The value of a token.
  ///
  /// The value of the theme itself wins. A token that the theme does not have
  /// is looked up in the theme it continues.
  T? token<T>(ThemeToken<T> token) {
    final value = tokens[token];
    if (value is T) return value;
    final parentTheme = parent;
    if (parentTheme == null) return null;
    return parentTheme.token<T>(token);
  }

  @override
  String toString() => 'Theme(${name.isEmpty ? 'unnamed' : name})';
}
