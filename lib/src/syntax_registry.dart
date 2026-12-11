import 'syntax_highlighter.dart';

/// The highlighters of the program, by the name of their language.
///
/// The registry belongs to the program, and the control of the document asks
/// it for the highlighter of the language of a block of code. The document
/// itself knows nothing about the highlighters.
final class SyntaxRegistry {
  final Map<String, SyntaxHighlighter> _highlighters =
      <String, SyntaxHighlighter>{};

  /// Puts the highlighter of its language into the registry.
  ///
  /// A highlighter of the same language is replaced by the new one.
  void register(SyntaxHighlighter highlighter) {
    _highlighters[highlighter.language] = highlighter;
  }

  /// Takes the highlighter of the language out of the registry.
  ///
  /// The method returns whether the registry had a highlighter of that
  /// language.
  bool unregister(String language) => _highlighters.remove(language) != null;

  /// The highlighter of the language, if the program has one.
  SyntaxHighlighter? lookup(String language) => _highlighters[language];

  /// The names of the languages that the program has a highlighter for.
  List<String> get languages => List<String>.unmodifiable(_highlighters.keys);
}
