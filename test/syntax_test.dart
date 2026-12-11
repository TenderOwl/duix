import 'package:duix/dui.dart';
import 'package:test/test.dart';

const _keyword = Color(0xFFA626A4);

/// A highlighter that knows two words of its language.
final class _WordHighlighter implements SyntaxHighlighter {
  _WordHighlighter(this.language, this.words, this.color);

  @override
  final String language;

  final List<String> words;
  final Color color;

  @override
  List<TextStyleRange> highlight(String text) {
    final ranges = <TextStyleRange>[];
    for (final word in words) {
      var from = 0;
      while (true) {
        final at = text.indexOf(word, from);
        if (at < 0) break;
        ranges.add(
          TextStyleRange(
            start: at,
            end: at + word.length,
            style: TextStyle(color: color),
          ),
        );
        from = at + word.length;
      }
    }
    return ranges;
  }
}

Document _codeDocument(String text, {String language = 'dart'}) {
  final builder = DocumentBuilder();
  builder.openBlock(
    BlockTypes.code,
    attributes: <String, Object?>{'language': language},
  );
  builder.write(text);
  builder.closeBlock();
  return builder.build();
}

void main() {
  group('the registry of the highlighters', () {
    test('the highlighter of a language is found by its name', () {
      final registry = SyntaxRegistry();
      final highlighter = _WordHighlighter('dart', const ['void'], _keyword);

      registry.register(highlighter);

      expect(registry.lookup('dart'), highlighter);
      expect(registry.lookup('rust'), isNull);
      expect(registry.languages, ['dart']);
    });

    test('a highlighter of the same language replaces the old one', () {
      final registry = SyntaxRegistry();
      final first = _WordHighlighter('dart', const ['void'], _keyword);
      final second = _WordHighlighter('dart', const ['var'], _keyword);

      registry
        ..register(first)
        ..register(second);

      expect(registry.lookup('dart'), second);
      expect(registry.languages, hasLength(1));
    });

    test('the highlighter of a language goes away with its name', () {
      final registry = SyntaxRegistry()
        ..register(_WordHighlighter('dart', const ['void'], _keyword));

      expect(registry.unregister('dart'), isTrue);
      expect(registry.unregister('dart'), isFalse);
      expect(registry.lookup('dart'), isNull);
    });
  });

  group('the highlight of the syntax in the TextView', () {
    test('the code of a block takes the look of the highlighter', () async {
      final document = _codeDocument('void main() {}');
      final registry = SyntaxRegistry()
        ..register(_WordHighlighter('dart', const ['void'], _keyword));
      final view = TextView(document: document, fontSize: 10)
        ..syntaxRegistry = registry;
      final window = Window(width: 300, height: 200, content: view);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();

      expect(texts, isNotEmpty);
      expect(
        texts.any((command) => command.color.value == _keyword.value),
        isTrue,
        reason: 'the word of the language takes the color of the highlighter',
      );
    });

    test('the text without a highlighter keeps its own look', () async {
      final document = _codeDocument('void main() {}');
      final view = TextView(document: document, fontSize: 10);
      final window = Window(width: 300, height: 200, content: view);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();

      expect(texts, isNotEmpty);
      expect(
        texts.any((command) => command.color.value == _keyword.value),
        isFalse,
      );
    });

    test('the highlight never reaches the document', () async {
      final document = _codeDocument('void main() {}');
      final registry = SyntaxRegistry()
        ..register(_WordHighlighter('dart', const ['void'], _keyword));
      final view = TextView(document: document, fontSize: 10)
        ..syntaxRegistry = registry;
      final window = Window(width: 300, height: 200, content: view);
      await window.show();
      window.updateLayout();
      window.renderFrame(RecordingDrawingContext());

      expect(document.ranges, isEmpty);
      expect(document.text, 'void main() {}');
    });

    test('the markup of the document lies on top of the highlight', () async {
      final builder = DocumentBuilder();
      builder.openBlock(
        BlockTypes.code,
        attributes: <String, Object?>{'language': 'dart'},
      );
      builder.write('void main() {}');
      builder.closeBlock();
      final document = builder.build();
      document.applyTag('strong', 0, 4);
      final registry = SyntaxRegistry()
        ..register(_WordHighlighter('dart', const ['void'], _keyword));
      final view = TextView(document: document, fontSize: 10)
        ..syntaxRegistry = registry;
      final window = Window(width: 300, height: 200, content: view);
      await window.show();
      window.updateLayout();
      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final texts = renderer.commands.whereType<DrawTextCommand>().toList();

      expect(
        texts.any((command) => command.color.value == _keyword.value),
        isTrue,
        reason: 'the word of the language keeps the color of the highlighter',
      );
      expect(texts.any((command) => command.text.startsWith('void')), isTrue);
    });
  });
}
