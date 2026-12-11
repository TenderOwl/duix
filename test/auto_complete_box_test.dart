import 'package:duix/dui.dart';
import 'package:test/test.dart';

/// The place of a suggestion of the list under the pointer.
Point suggestionPosition(UIElement panel, int index) => Point(
  panel.bounds.left + 20,
  panel.bounds.top +
      index * AutoCompleteBox.rowHeight +
      AutoCompleteBox.rowHeight / 2,
);

void main() {
  group('AutoCompleteBox', () {
    test('the suggestions that fit the text stand in the list', () async {
      final field = AutoCompleteBox(
        suggestions: const ['Windows', 'Widgets', 'Window', 'Themes'],
      );
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();

      field.text = 'win';

      // The widgets and the themes do not fit the text.
      expect(field.matchingSuggestions, ['Windows', 'Window']);
      expect(field.isSuggestionsOpen, isTrue);
    });

    test('the rule of the fit belongs to the program', () async {
      final field = AutoCompleteBox(
        suggestions: const ['Windows', 'Widgets', 'Themes'],
        match: (suggestion, text) => suggestion.contains(text),
      );
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();

      field.text = 'dow';

      // The widgets do not hold the text of the field.
      expect(field.matchingSuggestions, ['Windows']);
    });

    test('the list closes when the text fits nothing', () async {
      final field = AutoCompleteBox(suggestions: const ['Windows']);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();

      field.text = 'win';
      expect(field.isSuggestionsOpen, isTrue);

      field.text = 'nothing';
      expect(field.isSuggestionsOpen, isFalse);
    });

    test('the arrow keys move the choice', () async {
      final field = AutoCompleteBox(
        suggestions: const ['Windows', 'Windows Server', 'Window'],
      );
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();
      field.text = 'win';
      field.focus();

      window.dispatchKeyDown('down');
      expect(field.selectedIndex, 1);

      // The choice goes around the list.
      window.dispatchKeyDown('down');
      window.dispatchKeyDown('down');
      expect(field.selectedIndex, 0);

      window.dispatchKeyDown('up');
      expect(field.selectedIndex, 2);
    });

    test('the enter key takes the chosen suggestion', () async {
      final field = AutoCompleteBox(
        suggestions: const ['Windows', 'Windows Server', 'Window'],
      );
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();
      field.text = 'win';
      field.focus();

      window.dispatchKeyDown('down');
      window.dispatchKeyDown('enter');

      expect(field.text, 'Windows Server');
      expect(field.isSuggestionsOpen, isFalse);
    });

    test('a click on a suggestion takes it', () async {
      final field = AutoCompleteBox(
        suggestions: const ['Windows', 'Windows Server', 'Window'],
      );
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();
      field.text = 'win';
      window.updateLayout();

      final panel = window.overlay.content!;
      final point = suggestionPosition(panel, 1);
      window.dispatchPointerDown(point);
      window.dispatchPointerUp(point);

      expect(field.text, 'Windows Server');
      expect(field.isSuggestionsOpen, isFalse);
    });

    test('the escape key closes the list', () async {
      final field = AutoCompleteBox(suggestions: const ['Windows']);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();
      field.text = 'win';
      field.focus();

      window.dispatchKeyDown('escape');

      expect(field.isSuggestionsOpen, isFalse);
      expect(field.text, 'win');
    });

    test(
      'the program hears about the change of the text and the choice',
      () async {
        final searches = <String>[];
        final chosen = <String>[];
        final field = AutoCompleteBox(suggestions: const ['Windows'])
          ..addSearchHandler((box) => searches.add(box.text))
          ..addSuggestionChosenHandler((box) => chosen.add(box.text));
        final window = Window(
          width: 400,
          height: 300,
          content: StackPanel(children: [field]),
        );
        await window.show();
        window.updateLayout();

        field.text = 'win';
        field.chooseSuggestion('Windows');

        expect(searches, ['win', 'Windows']);
        expect(chosen, ['Windows']);
      },
    );

    test('the focus stays in the field while the list is open', () async {
      final field = AutoCompleteBox(suggestions: const ['Windows']);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();
      field.focus();

      field.text = 'win';

      expect(field.isSuggestionsOpen, isTrue);
      expect(field.isFocused, isTrue);
    });

    test('the list holds the first suggestions that fit the text', () async {
      final field = AutoCompleteBox(
        suggestions: const ['Windows', 'Windows Server', 'Window'],
        visibleRows: 2,
      );
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();

      field.text = 'win';

      expect(field.matchingSuggestions, [
        'Windows',
        'Windows Server',
        'Window',
      ]);
      expect(field.visibleSuggestions, ['Windows', 'Windows Server']);
    });

    test('the list takes the colors of the field', () async {
      final field = AutoCompleteBox(suggestions: const ['Windows']);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      window.theme = Theme(
        name: 'test',
        css: CssStyleSheet.parse(
          'auto-complete { suggestion-color: #ff0000; '
          'suggestion-background: #00ff00; }',
        ),
      );
      await window.show();
      window.updateLayout();

      expect(field.suggestionColor, const Color(0xFFFF0000));
      expect(field.suggestionBackground, const Color(0xFF00FF00));
    });

    test('the list is painted under the field', () async {
      final field = AutoCompleteBox(suggestions: const ['Windows', 'Window'])
        ..suggestionBackground = const Color(0xFF00FF00)
        ..chosenSuggestionBackground = const Color(0xFF0000FF);
      final window = Window(
        width: 400,
        height: 300,
        content: StackPanel(children: [field]),
      );
      await window.show();
      window.updateLayout();
      field.text = 'win';
      window.updateLayout();

      final renderer = RecordingDrawingContext();
      window.renderFrame(renderer);

      final list = renderer.commands
          .whereType<DrawRoundedRectCommand>()
          .where((command) => command.paint.color.value == 0xFF00FF00)
          .single;
      expect(list.rect.top, closeTo(field.bounds.bottom, 0.0001));
      expect(list.rect.height, closeTo(AutoCompleteBox.rowHeight * 2, 0.0001));

      final chosen = renderer.commands
          .whereType<DrawRectCommand>()
          .where((command) => command.paint.color.value == 0xFF0000FF)
          .single;
      expect(chosen.rect.top, closeTo(field.bounds.bottom, 0.0001));
      expect(chosen.rect.height, closeTo(AutoCompleteBox.rowHeight, 0.0001));
    });
  });
}
